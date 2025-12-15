import SwiftUI
import Combine
import UIKit
import Photos

struct MainAppView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        SlotMachineView(appState: appState)
    }
}

// MARK: - Premium Background
struct PremiumBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                
                Image("gradient-1972")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                
                // Stronger darkening for better component visibility
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.5),
                        Color.black.opacity(0.25),
                        Color.black.opacity(0.4)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                
                // Center vignette for focus
                RadialGradient(
                    gradient: Gradient(colors: [
                        Color.black.opacity(0.15),
                        Color.black.opacity(0.4)
                    ]),
                    center: .center,
                    startRadius: geo.size.height * 0.2,
                    endRadius: geo.size.height * 0.7
                )
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Main View
struct SlotMachineView: View {
    @ObservedObject var appState: AppState
    @EnvironmentObject var privyManager: PrivyManager
    @StateObject private var gameState = SlotGameState()
    @StateObject private var priceFeed = PriceFeedManager.shared
    @State private var showMenu = false
    @State private var showScreenshotFlash = false
    @State private var showProfile = false
    @State private var showDeposit = false
    @State private var showWithdraw = false
    @State private var showLeaderboard = false
    @State private var showHistory = false
    @State private var lastSyncedBalance: Double? = nil
    
    // Chart overlay animation states
    @State private var chartOverlayText: String? = nil
    @State private var chartOverlayType: ChartOverlayType = .buy
    
    // Share card modal
    @State private var showShareCard = false

    var body: some View {
        ZStack {
            // Background - always gradient
            PremiumBackground()
            
            // Screenshot flash effect
            if showScreenshotFlash {
                Color.white
                    .ignoresSafeArea()
                    .transition(.opacity)
            }

            VStack(spacing: 0) {
                // Minimal header
                minimalHeader
                    .padding(.top, 8)
                
                if gameState.hasActiveTrade, let trade = gameState.currentTrade {
                    // ACTIVE TRADE LAYOUT (after spin complete)
                    activeTradeView(trade: trade)
                } else if gameState.isSpinning || gameState.spinProgress != .idle {
                    // SPINNING LAYOUT (during spin)
                    spinningView
                } else {
                    // IDLE LAYOUT (ready to spin)
                    idleView
                }
            }
            .padding(.top, 50)
        }
        // Sidebar menu overlay
        .overlay(
            SidebarMenu(
                isPresented: $showMenu,
                privyManager: privyManager,
                onProfile: { showProfile = true },
                onDeposit: { showDeposit = true },
                onWithdraw: { showWithdraw = true },
                onLeaderboard: { showLeaderboard = true },
                onHistory: { showHistory = true }
            )
        )
        // Full screen covers for menu items
        .fullScreenCover(isPresented: $showProfile) {
            ProfileView(privyManager: privyManager)
        }
        .fullScreenCover(isPresented: $showDeposit) {
            DepositWithdrawView(transactionType: .deposit, privyManager: privyManager)
        }
        .fullScreenCover(isPresented: $showWithdraw) {
            DepositWithdrawView(transactionType: .withdraw, privyManager: privyManager)
        }
        .fullScreenCover(isPresented: $showLeaderboard) {
            LeaderboardView()
        }
        .fullScreenCover(isPresented: $showHistory) {
            HistoryView(privyManager: privyManager)
        }
        // Share card modal
        .fullScreenCover(isPresented: $showShareCard) {
            if let trade = gameState.currentTrade {
                ShareCardModal(
                    trade: trade,
                    totalPNL: gameState.displayFinalPNL + gameState.displayRealizedPNL,
                    finalPNL: gameState.displayFinalPNL,
                    realizedPNL: gameState.displayRealizedPNL,
                    entryPrice: gameState.entryPrice,
                    closePrice: gameState.closePrice,
                    closeTime: gameState.closeTime,
                    betAmount: gameState.totalBuyAmount,
                    totalBuys: gameState.totalBuys,
                    totalBuyAmount: gameState.totalBuyAmount,
                    totalSells: gameState.totalSells,
                    totalSellAmount: gameState.totalSellAmount,
                    tradeDuration: gameState.closeTime.timeIntervalSince(trade.timestamp),
                    tickHistory: gameState.finalTickHistory,
                    chartMarkers: gameState.chartMarkers,
                    onDismiss: { showShareCard = false },
                    profile: nil  // Profile not available from backend yet
                )
            }
        }
        // Screenshot to close trade
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            handleScreenshot()
        }
        // Connect to price feed and load profile on appear
        .onAppear {
            priceFeed.connect()
            
            // Load balance immediately if authenticated (don't wait for profile)
            if privyManager.userId != nil {
                Task {
                    await loadBalanceImmediately()
                }
            }
            
            loadUserProfile()
            
            // Listen for WebSocket position_closed events
            NotificationCenter.default.addObserver(
                forName: Notification.Name("positionClosed"),
                object: nil,
                queue: .main
            ) { notification in
                if let positionData = notification.userInfo as? [String: Any],
                   let positionId = positionData["positionId"] as? String,
                   let currentPositionId = gameState.backendPositionId,
                   positionId == currentPositionId {
                    // Our position was closed (e.g., stop loss, liquidation)
                    print("⚠️ Position closed via WebSocket: \(positionId)")
                    gameState.closePosition()
                }
            }
        }
        // Also load balance when authentication state changes
        .onChange(of: privyManager.isAuthenticated) { oldValue, newValue in
            if newValue && privyManager.userId != nil {
                Task {
                    await loadBalanceImmediately()
                }
            }
        }
        .onDisappear {
            priceFeed.disconnect()
            NotificationCenter.default.removeObserver(self, name: Notification.Name("positionClosed"), object: nil)
        }
        // Sync balance when backend account NAV changes
        .onChange(of: BackendAPIManager.shared.accountNav) { oldValue, newBalance in
            guard newBalance > 0 else { return }
            // Avoid multiple updates in the same frame / duplicated values
            if lastSyncedBalance != newBalance {
                lastSyncedBalance = newBalance
                gameState.balance = newBalance
            }
        }
    }
    
    // MARK: - Spinning View (during spin/lock phase)
    @ViewBuilder
    private var spinningView: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Center content area with subtle backing
            VStack(spacing: 20) {
                // Live indicator
                LiveMarketIndicator(isTradeActive: false)
                
                // Slot Machine - shows spinning/locking
                SlotMachine(gameState: gameState)
                
                // Status
                statusIndicator
            }
            .padding(.vertical, 24)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 32)
                    .fill(Color.black.opacity(0.25))
                    .background(
                        RoundedRectangle(cornerRadius: 32)
                            .fill(.ultraThinMaterial)
                            .opacity(0.3)
                    )
                    .padding(.horizontal, 8)
            )
            
            Spacer()
            Spacer()
        }
    }
    
    // MARK: - Active Trade View
    @ViewBuilder
    private func activeTradeView(trade: SlotGameState.MysteryTrade) -> some View {
        VStack(spacing: 16) {
            // Show "CLOSING" status when closing (before reveal starts)
            if gameState.isClosing && !gameState.isRevealing {
                HStack {
                    HStack(spacing: 8) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.7)
                        Text("CLOSING")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .tracking(1)
                            .foregroundColor(.white.opacity(0.6))
                    }
                    Spacer()
                }
                .padding(.horizontal, 24)
            }
            
            // 1. SLOTS ON TOP
            SlotMachine(gameState: gameState)
                .padding(.top, 40)
            
            // 2. Show prices once direction is revealed, otherwise show combined PNL + Chart
            if gameState.spinProgress == .directionRevealed {
                priceRevealCard(trade: trade)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else {
                // Keep chart visible during closing (before reveal starts)
                // COMBINED PNL + CHART (single container) - shows UNREALIZED PNL only
                // Display PNL is 10x real (matches 10x leverage display)
                // Chart stays live during closing until backend confirms
                SimpleChartView(
                    pnl: gameState.displayPNL,  // Always live PNL (keeps updating during closing)
                    betAmount: gameState.currentPrincipal,  // Use actual principal invested
                    tradeStartTime: trade.timestamp,
                    overlayText: chartOverlayText,
                    overlayType: chartOverlayType,
                    markers: gameState.chartMarkers,
                    onTickUpdate: { tickCount in
                        gameState.chartTickCount = tickCount
                    },
                    onHistoryUpdate: { history in
                        gameState.finalTickHistory = history
                    }
                )
                .frame(height: 240)
                .padding(.horizontal, 16)
                
                // Balance Display
                balanceDisplay
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                
                // Double / 50% Buttons (hide when closing)
                if !gameState.isClosing {
                    positionButtons(trade: trade)
                        .padding(.horizontal, 16)
                }
                
                // Cashed Out section (realized profit) - shows when any realized PNL
                if gameState.displayRealizedPNL != 0 {
                    cashedOutSection
                        .padding(.horizontal, 16)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            
            Spacer()
            
            // Close button at bottom (show "Closing..." when closing, hide during reveal)
            if !gameState.isRevealing {
                ClosePositionButton(isClosing: gameState.isClosing) {
                    if !gameState.isClosing {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            gameState.closePosition(userId: privyManager.userId)
                        }
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, 40)
    }
    
    // MARK: - Position Buttons (Double / 50%)
    @ViewBuilder
    private func positionButtons(trade: SlotGameState.MysteryTrade) -> some View {
        // Enable Double and 50% buttons for mock mode
        let canDouble = SlotGameState.useMockMode && gameState.balance >= gameState.betAmount
        let canSellHalf = SlotGameState.useMockMode && !gameState.subPositions.isEmpty
        
        HStack(spacing: 12) {
            // Double Button (Green)
            Button(action: {
                HapticManager.shared.buttonPress()
                // Show overlay with double amount
                let doubleAmount = gameState.betAmount
                showChartOverlay(text: "$\(String(format: "%.2f", doubleAmount))", type: .buy)
                gameState.doubleDown()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Double")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(canDouble ? .black : .white.opacity(0.4))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(canDouble ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color.black.opacity(0.3))
                        
                        if canDouble {
                            // Top shine for active state
                            RoundedRectangle(cornerRadius: 12)
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(0.25), location: 0),
                                            .init(color: Color.clear, location: 0.5)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        } else {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.ultraThinMaterial)
                                .opacity(0.15)
                        }
                    }
                )
                .shadow(color: canDouble ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4) : Color.clear, radius: 12, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.25), radius: 6, x: 0, y: 3)
            }
            .disabled(!canDouble)
            
            // 50% Button
            Button(action: {
                HapticManager.shared.buttonPress()
                // Show overlay with 50% sell amount
                let totalPrincipal = gameState.subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
                let halfAmount = totalPrincipal * 0.5
                showChartOverlay(text: "$\(String(format: "%.2f", halfAmount))", type: .sell)
                _ = gameState.sellHalf()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("50%")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(canSellHalf ? .white : .white.opacity(0.3))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(canSellHalf ? Color(red: 1.0, green: 0.35, blue: 0.35) : Color.black.opacity(0.25))
                        
                        if canSellHalf {
                            // Top shine for active state
                            RoundedRectangle(cornerRadius: 12)
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(0.2), location: 0),
                                            .init(color: Color.clear, location: 0.5)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        } else {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.ultraThinMaterial)
                                .opacity(0.1)
                        }
                    }
                )
                .shadow(color: canSellHalf ? Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.35) : Color.clear, radius: 12, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.25), radius: 6, x: 0, y: 3)
            }
            .disabled(!canSellHalf)
        }
    }
    
    // MARK: - Cashed Out Section
    private var cashedOutSection: some View {
        let isProfit = gameState.displayRealizedPNL >= 0
        let color: Color = isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        
        return HStack {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(color.opacity(0.8))
                
                Text("Cashed Out")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
            }
            
            Spacer()
            
            Text("\(isProfit ? "+" : "")$\(String(format: "%.2f", gameState.displayRealizedPNL))")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(color)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.35))
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(.ultraThinMaterial)
                    .opacity(0.15)
                
                // Subtle accent glow
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: color.opacity(0.08), location: 0),
                                .init(color: Color.clear, location: 0.5)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
        )
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
    
    // MARK: - Balance Display (with Position Size during active trade)
    private var balanceDisplay: some View {
        HStack(spacing: 0) {
            // Balance section
            HStack(spacing: 6) {
                Image(systemName: "dollarsign.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.6))
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("Balance")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    
                    Text("$\(String(format: "%.2f", gameState.balance))")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .contentTransition(.numericText())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            // Divider (only show during active trade)
            if gameState.hasActiveTrade && gameState.currentPrincipal > 0 {
                Rectangle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 1, height: 28)
                    .padding(.horizontal, 8)
                
                // Position Size section
                HStack(spacing: 6) {
                    Image(systemName: "chart.line.uptrend.xyaxis.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.8))
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Position")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                        
                        Text("$\(String(format: "%.2f", gameState.currentPrincipal))")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                            .contentTransition(.numericText())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.black.opacity(0.3))
                
                RoundedRectangle(cornerRadius: 10)
                    .fill(.ultraThinMaterial)
                    .opacity(0.2)
                
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.05), location: 0),
                                .init(color: Color.clear, location: 0.5)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
    
    // MARK: - Show Chart Overlay
    private func showChartOverlay(text: String, type: ChartOverlayType) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            chartOverlayText = text
            chartOverlayType = type
        }
        
        // Auto-hide after delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.easeOut(duration: 0.3)) {
                chartOverlayText = nil
            }
        }
    }
    
    // MARK: - Trade Recap Card
    @ViewBuilder
    private func priceRevealCard(trade: SlotGameState.MysteryTrade) -> some View {
        // Get username from Supabase profile or wallet address
        let displayUsername: String = {
            if let profile = SupabaseManager.shared.currentProfile {
                if let username = profile.username, !username.isEmpty {
                    return username
                }
                if let wallet = profile.walletAddress {
                    return String(wallet.prefix(6)) + "..." + String(wallet.suffix(4))
                }
            }
            if let wallet = privyManager.embeddedWalletAddress {
                return String(wallet.prefix(6)) + "..." + String(wallet.suffix(4))
            }
            return "Hit Trader"
        }()
        
        let profileImageUrl = SupabaseManager.shared.currentProfile?.profileImageUrl
        
        TradeRecapView(
            trade: trade,
            finalPNL: gameState.displayFinalPNL,  // 10x for display
            realizedPNL: gameState.displayRealizedPNL,  // 10x for display
            entryPrice: gameState.entryPrice,
            closePrice: gameState.closePrice,
            closeTime: gameState.closeTime,
            totalBuys: gameState.totalBuys,
            totalBuyAmount: gameState.totalBuyAmount,
            totalSells: gameState.totalSells,
            totalSellAmount: gameState.totalSellAmount,
            tickHistory: gameState.finalTickHistory,
            chartMarkers: gameState.chartMarkers,
            onShare: { showShareCard = true },
            onSpinAgain: {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    gameState.resetForNewSpin()
                }
            },
            username: displayUsername,
            profileImageUrl: profileImageUrl
        )
        .onAppear {
            // Save trade recap data to Supabase when showing the recap
            saveTradeRecap(trade: trade)
        }
    }
    
    // MARK: - Save Trade Recap to Supabase
    private func saveTradeRecap(trade: SlotGameState.MysteryTrade) {
        guard let userId = privyManager.userId else { return }
        
        Task {
            do {
                let totalPNL = gameState.displayFinalPNL + gameState.displayRealizedPNL
                let tradeDuration = gameState.closeTime.timeIntervalSince(trade.timestamp)
                let leverageInt = Int(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 500
                
                _ = try await SupabaseManager.shared.saveTradeRecap(
                    userId: userId,
                    asset: trade.asset,
                    direction: trade.direction,
                    leverage: leverageInt,
                    entryPrice: gameState.entryPrice,
                    closePrice: gameState.closePrice,
                    betAmount: gameState.totalBuyAmount,
                    totalPnl: totalPNL,
                    finalPnl: gameState.displayFinalPNL,
                    realizedPnl: gameState.displayRealizedPNL,
                    tradeDuration: tradeDuration,
                    totalBuys: gameState.totalBuys,
                    totalBuyAmount: gameState.totalBuyAmount,
                    totalSells: gameState.totalSells,
                    totalSellAmount: gameState.totalSellAmount,
                    tickHistory: gameState.finalTickHistory,
                    chartMarkers: gameState.chartMarkers
                )
                print("✅ Trade recap saved to Supabase")
            } catch {
                print("⚠️ Failed to save trade recap: \(error.localizedDescription)")
            }
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        let tenths = Int((duration.truncatingRemainder(dividingBy: 1)) * 10)
        if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%d.%ds", seconds, tenths)
        }
    }
    
    private func shareTradeResult(trade: SlotGameState.MysteryTrade) {
        Task { @MainActor in
            // Compose the share card image
            // Profile not available from backend yet - pass nil
            let totalPNL = gameState.displayFinalPNL + gameState.displayRealizedPNL  // 10x for display
            
            let image = await ShareCardRenderer.generateShareImage(
                trade: trade,
                totalPNL: totalPNL,
                finalPNL: gameState.displayFinalPNL,  // 10x for display
                realizedPNL: gameState.displayRealizedPNL,  // 10x for display
                entryPrice: gameState.entryPrice,
                closePrice: gameState.closePrice,
                closeTime: gameState.closeTime,
                betAmount: gameState.totalBuyAmount,
                totalBuys: gameState.totalBuys,
                totalBuyAmount: gameState.totalBuyAmount,
                totalSells: gameState.totalSells,
                totalSellAmount: gameState.totalSellAmount,
                tradeDuration: gameState.closeTime.timeIntervalSince(trade.timestamp),
                profile: nil,  // Profile not available from backend yet
                tickHistory: gameState.finalTickHistory,
                chartMarkers: gameState.chartMarkers
            )
            
            var items: [Any] = []
            if let image = image {
                items.append(image)
            } else {
                // Fallback to text if image generation fails
                let isProfitable = totalPNL >= 0
                let pnlText = isProfitable ? "+$\(String(format: "%.2f", totalPNL))" : "-$\(String(format: "%.2f", abs(totalPNL)))"
                let percentText = String(format: "%.1f%%", abs((totalPNL / trade.betAmount) * 100))
                let shareText = """
                
                🎰 Hit Trade Result
                
                \(trade.asset) \(trade.displayLeverage) \(trade.direction)
                
                \(isProfitable ? "🟢" : "🔴") \(pnlText) (\(percentText))
                
                Entry: \(formatPrice(gameState.entryPrice))
                Close: \(formatPrice(gameState.closePrice))
                
                Play at hit.app
                """
                items.append(shareText)
            }
            
            let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
            
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootVC = windowScene.windows.first?.rootViewController {
                rootVC.present(activityVC, animated: true)
            }
        }
    }
    
    private func formatPrice(_ price: Double) -> String {
        if price < 0.0001 {
            return String(format: "$%.8f", price)
        } else if price < 0.01 {
            return String(format: "$%.6f", price)
        } else if price < 1 {
            return String(format: "$%.4f", price)
        } else if price < 100 {
            return String(format: "$%.2f", price)
        } else {
            return String(format: "$%.2f", price)
        }
    }
    
    // MARK: - Idle View
    @ViewBuilder
    private var idleView: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Center content area with subtle backing
            VStack(spacing: 20) {
                // Live indicator
                LiveMarketIndicator(isTradeActive: false)
                
                // Slot Machine - centered
                SlotMachine(gameState: gameState)
                
                // Status
                statusIndicator
            }
            .padding(.vertical, 24)
            .padding(.horizontal, 16)
            .background(
                // Subtle dark frosted panel for visibility
                RoundedRectangle(cornerRadius: 32)
                    .fill(Color.black.opacity(0.25))
                    .background(
                        RoundedRectangle(cornerRadius: 32)
                            .fill(.ultraThinMaterial)
                            .opacity(0.3)
                    )
                    .padding(.horizontal, 8)
            )
            
            Spacer()
            
            // Bet controls at bottom
            if !gameState.isSpinning {
                BetControls(gameState: gameState, userId: privyManager.userId)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, 40)
    }
    
    // MARK: - Screenshot Handler
    private func handleScreenshot() {
        // Only close if there's an active trade and not already revealing
        guard gameState.hasActiveTrade && !gameState.isRevealing else { return }
        
        // Flash effect
        withAnimation(.easeIn(duration: 0.1)) {
            showScreenshotFlash = true
        }
        
        // Haptic feedback
        HapticManager.shared.positionClosed()
        
        // Close the position
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
            gameState.closePosition(userId: privyManager.userId)
        }
        
        // Remove flash
        withAnimation(.easeOut(duration: 0.3).delay(0.1)) {
            showScreenshotFlash = false
        }
    }
    
    // MARK: - Load Balance Immediately
    @MainActor
    private func loadBalanceImmediately() async {
        guard privyManager.userId != nil else {
            print("⚠️ Cannot load balance: userId is nil")
            return
        }
        
        if SlotGameState.useMockMode {
            // MOCK MODE: Use Supabase profile for balance
            if let profile = SupabaseManager.shared.currentProfile {
                gameState.balance = profile.balance
                print("✅ Balance loaded from Supabase: $\(String(format: "%.2f", profile.balance))")
            } else {
                // Default balance if profile not loaded yet
                gameState.balance = 10000.0
                print("✅ Using default balance: $10000.00")
            }
        } else {
            // BACKEND MODE: Fetch balance from backend
            do {
                // Fetch balance immediately on app start
                let balanceResponse = try await BackendAPIManager.shared.fetchBalance()
                // Use available balance for display (what user can bet with)
                gameState.balance = balanceResponse.balance.available
                print("✅ Balance loaded immediately: Available=$\(String(format: "%.2f", balanceResponse.balance.available)), Total=$\(String(format: "%.2f", balanceResponse.balance.total)), Locked=$\(String(format: "%.2f", balanceResponse.balance.locked)), UnrealizedPnl=$\(String(format: "%.2f", balanceResponse.balance.unrealizedPnl))")
            } catch {
                print("⚠️ Failed to load balance: \(error.localizedDescription)")
                // Don't set balance to 0 on error - keep existing value
                // But if balance is still 0, try again after a short delay
                if gameState.balance == 0.0 {
                    print("🔄 Balance is 0, retrying in 1 second...")
                    try? await Task.sleep(for: .seconds(1))
                    if privyManager.userId != nil {
                        if let balanceResponse = try? await BackendAPIManager.shared.fetchBalance() {
                            gameState.balance = balanceResponse.balance.available
                            print("✅ Balance loaded on retry: $\(String(format: "%.2f", balanceResponse.balance.available))")
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Load User Profile
    private func loadUserProfile() {
        guard let userId = privyManager.userId else { return }
        
        if SlotGameState.useMockMode {
            // MOCK MODE: Use Supabase profile
            Task {
                await SupabaseManager.shared.fetchOrCreateProfile(
                    privyUserId: userId,
                    walletAddress: privyManager.embeddedWalletAddress
                )
                await MainActor.run {
                    if let profile = SupabaseManager.shared.currentProfile {
                        gameState.balance = profile.balance
                        print("✅ Profile loaded from Supabase - Balance: $\(String(format: "%.2f", profile.balance))")
                    }
                }
            }
        } else {
            // BACKEND MODE: Fetch profile from backend AND sync Supabase
            Task {
                // Fetch backend profile for balance
                do {
                    // Fetch profile for stats/username
                    let profileResponse = try await BackendAPIManager.shared.fetchProfile()
                    
                    // Also fetch positions (for PNL updates)
                    _ = try? await BackendAPIManager.shared.fetchPositions()
                    
                    await MainActor.run {
                        // Update balance from profile (in case it changed)
                        // Use available balance for display (what user can bet with)
                        gameState.balance = profileResponse.balance.available
                        print("✅ Profile loaded - Balance: Available=$\(profileResponse.balance.available), Total=$\(profileResponse.balance.total), Positions: \(BackendAPIManager.shared.positions.count)")
                    }
                } catch {
                    print("⚠️ Backend profile fetch failed: \(error.localizedDescription)")
                }
                
                // Also sync Supabase profile for stats, leaderboard, and profile image
                await SupabaseManager.shared.fetchOrCreateProfile(
                    privyUserId: userId,
                    walletAddress: privyManager.embeddedWalletAddress
                )
                
                if let supabaseProfile = SupabaseManager.shared.currentProfile {
                    print("✅ Supabase profile synced - Username: \(supabaseProfile.username ?? "none"), Spins: \(supabaseProfile.totalSpins), P&L: $\(String(format: "%.2f", supabaseProfile.totalPnl))")
                }
            }
        }
    }
    
    // MARK: - Minimal Header
    private var minimalHeader: some View {
        HStack {
            // Menu button
            Button(action: { 
                HapticManager.shared.buttonPress()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    showMenu = true 
                }
            }) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
            }
            .frame(width: 44, height: 44)
            
            Spacer()
            
            // Logo branding
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 24)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.3))
                    .background(
                        Capsule()
                            .fill(.ultraThinMaterial)
                            .opacity(0.4)
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
            )
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Status
    @ViewBuilder
    private var statusIndicator: some View {
        if gameState.isSpinning {
            HStack(spacing: 8) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(0.7)
                Text("LOCKING POSITION")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.7))
            }
            .transition(.opacity)
        } else if gameState.isRevealing {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12))
                Text("REVEALING")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1)
            }
            .foregroundColor(.white.opacity(0.8))
            .transition(.opacity)
        }
    }
    
}

// MARK: - Sidebar Menu
struct SidebarMenu: View {
    @Binding var isPresented: Bool
    @ObservedObject var privyManager: PrivyManager
    var onProfile: () -> Void
    var onDeposit: () -> Void
    var onWithdraw: () -> Void
    var onLeaderboard: () -> Void
    var onHistory: () -> Void
    
    var body: some View {
        ZStack {
            // Dimmed background
            if isPresented {
                Color.black.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture {
                        HapticManager.shared.buttonPress()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            isPresented = false
                        }
                    }
                    .transition(.opacity)
            }
            
            // Sidebar panel
            HStack(spacing: 0) {
                if isPresented {
                    VStack(alignment: .leading, spacing: 0) {
                        // Header
                        VStack(alignment: .leading, spacing: 8) {
                            // Logo
                            Image("logo1")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 32)
                            
                            // User info
                            if let walletAddress = privyManager.embeddedWalletAddress {
                                Text(walletAddress.prefix(6) + "..." + walletAddress.suffix(4))
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.7))
                                    .textSelection(.enabled)
                                    .onTapGesture {
                                        UIPasteboard.general.string = walletAddress
                                        HapticManager.shared.selectionChanged()
                                    }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 70)
                        .padding(.bottom, 32)
                        
                        // Menu items
                        VStack(spacing: 4) {
                            MenuItemButton(icon: "person.fill", title: "Profile") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onProfile()
                                }
                            }
                            
                            MenuItemButton(icon: "arrow.down.circle.fill", title: "Deposit") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onDeposit()
                                }
                            }
                            
                            MenuItemButton(icon: "arrow.up.circle.fill", title: "Withdraw") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onWithdraw()
                                }
                            }
                            
                            MenuItemButton(icon: "trophy.fill", title: "Leaderboard") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onLeaderboard()
                                }
                            }
                            
                            MenuItemButton(icon: "clock.arrow.circlepath", title: "History") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onHistory()
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        
                        Spacer()
                        
                        // Logout button
                        Button(action: {
                            HapticManager.shared.buttonPress()
                            privyManager.logout()
                            closeMenu()
                        }) {
                            HStack(spacing: 12) {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                                    .font(.system(size: 20, weight: .semibold))
                                Text("Logout")
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                Spacer()
                            }
                            .foregroundColor(.red)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 40)
                    }
                    .frame(width: 280)
                    .background(
                        ZStack {
                            // Premium dark glass background
                            Color.black.opacity(0.95)
                            
                            // Ultra-thin material blur
                            RoundedRectangle(cornerRadius: 0)
                                .fill(.ultraThinMaterial)
                                .opacity(0.3)
                            
                            // Subtle inner glow
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.12),
                                    Color.white.opacity(0.03),
                                    Color.white.opacity(0.01)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            
                            // Accent glow on left edge
                            LinearGradient(
                                colors: [
                                    Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.15),
                                    Color.clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        }
                        .ignoresSafeArea()
                    )
                    .overlay(
                        // Stronger right edge highlight
                        Rectangle()
                            .fill(Color.white.opacity(0.2))
                            .frame(width: 2)
                            .ignoresSafeArea(),
                        alignment: .trailing
                    )
                    .shadow(color: Color.black.opacity(0.5), radius: 20, x: 5, y: 0)
                    .transition(.move(edge: .leading))
                }
                
                Spacer()
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isPresented)
    }
    
    private func closeMenu() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            isPresented = false
        }
    }
}

// MARK: - Menu Item Button
struct MenuItemButton: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            HapticManager.shared.buttonPress()
            action()
        }) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 24)
                
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isPressed ? Color.white.opacity(0.15) : Color.clear)
                    
                    // Subtle left accent bar when pressed
                    if isPressed {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.2),
                                        Color.clear
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    }
                }
            )
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.easeOut(duration: 0.1)) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.15)) { isPressed = false }
                }
        )
    }
}

// MARK: - Sub-Position (for tracking individual entries from Double)
struct SubPosition: Identifiable {
    let id = UUID()
    let principal: Double      // Amount invested in this sub-position
    let entryPrice: Double     // Entry price for this sub-position
    let timestamp: Date        // When this sub-position was opened
    let coin: String           // Backend coin/market identifier for closing
    var sizeMultiplier: Double // Current size (1.0 = full, 0.5 = half closed, etc.)
}

// MARK: - Game State
class SlotGameState: ObservableObject {
    @Published var balance: Double = 0.0 // Will be loaded from backend
    @Published var betAmount: Double = 10.0
    @Published var isSpinning = false
    @Published var isClosing = false  // Track when close is in progress
    @Published var spinProgress: SpinProgress = .idle
    @Published var currentTrade: MysteryTrade?
    @Published var currentPNL: Double = 0.0
    @Published var currentPNLPercent: Double = 0.0
    @Published var finalPNL: Double = 0.0 // Locked PNL when closing
    @Published var currentPrincipal: Double = 0.0 // Current principal invested (sum of all sub-positions)
    @Published var subPositions: [SubPosition] = [] // Track each entry separately
    @Published var realizedPNL: Double = 0.0 // Profit/loss already cashed out via sells
    
    // Display PNL
    // Mock mode: Use actual PNL (no multiplier) since we use real high leverage (500x, 750x, 1000x)
    // Backend mode: Multiply by 10 to match displayed leverage (backend uses 20x but displays as 200x)
    var displayPNL: Double {
        SlotGameState.useMockMode ? currentPNL : currentPNL * 10
    }
    var displayFinalPNL: Double {
        SlotGameState.useMockMode ? finalPNL : finalPNL * 10
    }
    var displayRealizedPNL: Double {
        SlotGameState.useMockMode ? realizedPNL : realizedPNL * 10
    }
    var displayPNLPercent: Double {
        SlotGameState.useMockMode ? currentPNLPercent : currentPNLPercent * 10
    }
    @Published var realizedPrincipal: Double = 0.0 // Principal already cashed out via sells
    @Published var totalBuys: Int = 1 // Number of buys (initial + doubles)
    @Published var totalBuyAmount: Double = 0.0 // Total $ bought
    @Published var totalSells: Int = 0 // Number of sells
    @Published var totalSellAmount: Double = 0.0 // Total $ sold
    @Published var entryPrice: Double = 0.0 // First entry price (for display)
    @Published var closePrice: Double = 0.0
    @Published var closeTime: Date = Date() // When trade was closed
    @Published var activeTradeId: String? // ID for push notification monitoring
    @Published var backendPositionId: String? // Backend position ID for closing
    @Published var tradeError: String? // Error message from backend
    
    // Chart markers for buy/sell events
    @Published var chartMarkers: [ChartMarker] = []
    @Published var chartTickCount: Int = 0 // Current tick count from chart
    @Published var finalTickHistory: [CGFloat] = [] // Captured tick history for share card
    @Published var priceHistory: [Double] = [] // Price history for live activity widget
    
    // Backend API manager
    private var backend: BackendAPIManager { BackendAPIManager.shared }
    
    // Reference to price feed
    private var priceFeed: PriceFeedManager { PriceFeedManager.shared }
    
    var hasActiveTrade: Bool {
        currentTrade != nil && 
        (spinProgress == .complete || spinProgress == .revealing || 
         spinProgress == .assetRevealed || spinProgress == .leverageRevealed || 
         spinProgress == .directionRevealed)
    }
    
    var isRevealing: Bool {
        spinProgress == .revealing || spinProgress == .assetRevealed || 
        spinProgress == .leverageRevealed || spinProgress == .directionRevealed
    }

    enum SpinProgress {
        case idle, spinning, assetLocked, leverageLocked, directionLocked
        case complete, revealing, assetRevealed, leverageRevealed, directionRevealed, fullyRevealed
    }

    struct MysteryTrade {
        let id = UUID()
        let betAmount: Double
        let timestamp = Date()
        let asset: String
        let leverage: String  // Leverage stored (e.g., "500x" in mock, "20x" in backend)
        let direction: String
        var backendPositionId: String? // Store backend position ID
        
        // MOCK MODE: Display leverage directly (500x, 750x, 1000x)
        // BACKEND MODE: Was 10x the real leverage (20x → 200x)
        var displayLeverage: String {
            if SlotGameState.useMockMode {
                return leverage  // Show actual high leverage in mock mode
            }
            // Backend mode: multiply by 10 for display
            let realLev = Int(leverage.replacingOccurrences(of: "x", with: "")) ?? 10
            return "\(realLev * 10)x"
        }
    }
    
    // Get live price from backend price feed
    func getLivePrice(for asset: String) -> Double {
        let price = priceFeed.getPrice(for: asset)
        // Fallback if price feed not connected yet
        if price == 0 {
            let fallback = getFallbackPrice(for: asset)
            print("⚠️ No live price for \(asset), using fallback: $\(fallback)")
            return fallback
        }
        return price
    }
    
    // Fallback prices if WebSocket not connected
    private func getFallbackPrice(for asset: String) -> Double {
        switch asset {
        case "FART": return 0.0001
        case "BONK": return 0.00002
        case "WIF": return 2.5
        default: return 100
        }
    }

    // Use mock mode + Supabase + Binance price feeds until backend Redis is fixed
    static let useMockMode = true
    
    func placeBet(userId: String? = nil) {
        guard !isSpinning && !hasActiveTrade else { return }
        
        if SlotGameState.useMockMode {
            // Mock mode: Use local balance check and proceed directly
            guard balance >= betAmount else {
                tradeError = "Insufficient balance. Available: $\(String(format: "%.2f", balance))"
                return
            }
            proceedWithBet(userId: userId)
        } else {
            // Backend mode: Validate balance from backend before placing bet
            Task {
                do {
                    let balanceResponse = try await backend.fetchBalance()
                    let availableBalance = balanceResponse.balance.available
                    guard availableBalance >= betAmount else {
                        await MainActor.run {
                            tradeError = "Insufficient balance. Available: $\(String(format: "%.2f", availableBalance))"
                        }
                        return
                    }
                    await MainActor.run {
                        balance = balanceResponse.balance.available
                        proceedWithBet(userId: userId)
                    }
                } catch {
                    await MainActor.run {
                        tradeError = "Failed to check balance: \(error.localizedDescription)"
                    }
                }
            }
        }
    }
    
    private func proceedWithBet(userId: String? = nil) {

        // Store userId for liquidation callbacks
        currentUserId = userId
        
        isSpinning = true
        spinProgress = .spinning
        finalPNL = 0
        tradeError = nil
        
        // Initialize position tracking
        currentPrincipal = betAmount  // Start with initial bet as principal
        subPositions = []  // Will add first sub-position after we get entry price
        totalBuys = 1
        totalBuyAmount = betAmount
        totalSells = 0
        totalSellAmount = 0.0
        realizedPNL = 0.0
        realizedPrincipal = 0.0
        
        // Haptic: Spin start
        HapticManager.shared.spinStart()

        Task { @MainActor in
            if SlotGameState.useMockMode {
                // MOCK MODE: Generate random trade locally
                let assets = ["FART", "BONK", "WIF"]
                let leverages = ["500x", "750x", "1000x"]
                let directions = ["LONG", "SHORT"]
                
                let asset = assets.randomElement() ?? "FART"
                let leverage = leverages.randomElement() ?? "500x"
                let direction = directions.randomElement() ?? "LONG"
                let entryPrice = getLivePrice(for: asset)
                
                // Create mock trade
                let mysteryTrade = MysteryTrade(
                    betAmount: self.betAmount,
                    asset: asset,
                    leverage: leverage,
                    direction: direction
                )
                self.currentTrade = mysteryTrade
                self.entryPrice = entryPrice
                self.backendPositionId = nil
                
                // Create first sub-position
                let firstPosition = SubPosition(
                    principal: self.betAmount,
                    entryPrice: entryPrice,
                    timestamp: Date(),
                    coin: asset,
                    sizeMultiplier: 1.0
                )
                self.subPositions = [firstPosition]
                self.currentPrincipal = self.betAmount
                self.totalBuyAmount = self.betAmount
                
                // Add initial buy marker
                self.chartMarkers = [ChartMarker(type: .buy, tickIndex: 0, pnlValue: 0)]
                
                // Deduct bet from balance
                self.balance -= self.betAmount
                
                print("✅ Mock SPIN: \(direction) \(asset) @ $\(entryPrice) with \(leverage) leverage")
                
            } else {
                // BACKEND MODE: Call backend to open random trade (SPIN)
                do {
                    // Send collateral (betAmount) to backend
                    let response = try await backend.spin(collateral: self.betAmount)
                
                // Handle both new (position) and legacy (trade) response formats
                let tradeData = response.tradeOrPosition
                if response.success, let trade = tradeData {
                    // Update with real backend data
                    // Market comes as "ETH-PERP" or "ETH", extract just "ETH"
                    let asset = trade.market.replacingOccurrences(of: "-PERP", with: "")
                    self.entryPrice = trade.price
                    // Use positionId if available, otherwise use asset name
                    self.backendPositionId = response.position?.positionId ?? asset
                    
                    // Create trade with backend values
                    let leverageInt = Int(trade.userLeverage.rounded())
                    var mysteryTrade = MysteryTrade(
                        betAmount: self.betAmount,
                        asset: asset,
                        leverage: "\(leverageInt)x",
                        direction: trade.direction
                    )
                    mysteryTrade.backendPositionId = response.position?.positionId ?? asset
                    self.currentTrade = mysteryTrade
                    
                    // Create first sub-position with backend data
                    let firstPosition = SubPosition(
                        principal: self.betAmount,
                        entryPrice: trade.price,
                        timestamp: Date(),
                        coin: asset,
                        sizeMultiplier: 1.0
                    )
                    self.subPositions = [firstPosition]
                    self.currentPrincipal = self.betAmount
                    self.totalBuyAmount = self.betAmount
                    
                    // Add initial buy marker
                    self.chartMarkers = [ChartMarker(type: .buy, tickIndex: 0, pnlValue: 0)]
                    
                    // Update balance from backend after opening trade
                    if let balanceResponse = try? await backend.fetchBalance() {
                        self.balance = balanceResponse.balance.available
                        print("✅ Balance updated from backend: $\(balanceResponse.balance.available)")
                    }
                    
                    print("✅ Backend SPIN: \(trade.direction) \(asset) @ $\(trade.price) with \(leverageInt)x leverage")
                    
                } else {
                    throw BackendError.validationError(response.error ?? "Spin failed")
                }
                
                } catch {
                    print("❌ Backend trade failed: \(error.localizedDescription)")
                    self.tradeError = error.localizedDescription
                    self.isSpinning = false
                    self.spinProgress = .idle
                    HapticManager.shared.positionClosed()
                    return
                }
            }
            
            // Animation sequence (runs for both mock and backend mode)
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.spinProgress = .assetLocked
            }
            HapticManager.shared.slotLock()
            
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.spinProgress = .leverageLocked
            }
            HapticManager.shared.slotLock()
            
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.spinProgress = .directionLocked
            }
            HapticManager.shared.slotLock()
            
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                self.spinProgress = .complete
                self.isSpinning = false
            }
            HapticManager.shared.tradeComplete()
            
            // Create active trade for push notifications
            await self.createActiveTradeForNotifications()
            
            // Start Live Activity
            if let trade = self.currentTrade, let tradeId = self.activeTradeId ?? self.backendPositionId {
                LiveActivityManager.shared.startLiveActivity(
                    tradeId: tradeId,
                    asset: trade.asset,
                    direction: trade.direction,
                    leverage: trade.leverage,
                    betAmount: trade.betAmount,
                    entryPrice: self.entryPrice
                )
            }
            
            self.startPNLUpdates()
            
            // Immediately fetch PNL (backend mode only)
            if !SlotGameState.useMockMode, let trade = self.currentTrade {
                Task {
                    await self.updatePNLFromBackend(trade: trade)
                }
            }
        }
    }
    
    // MARK: - Push Notifications (placeholder - not using Supabase)
    private func createActiveTradeForNotifications() async {
        // Push notifications disabled - backend handles this
        guard let trade = currentTrade else { return }
        self.activeTradeId = trade.backendPositionId ?? UUID().uuidString
    }
    
    private func closeActiveTradeForNotifications() async {
        // Push notifications disabled - backend handles this
        self.activeTradeId = nil
    }
    
    private var pnlUpdateTask: Task<Void, Never>?
    private var backendPNLTask: Task<Void, Never>?
    private var balanceUpdateTask: Task<Void, Never>?
    @Published var lastBackendPNLUpdate: Date?
    private var lastBalanceUpdate: Date = Date.distantPast
    
    private var lastPriceLogTime: Date = Date.distantPast
    
    // Circuit breaker for backend errors
    private var consecutiveBackendErrors: Int = 0
    private var backendCircuitBreakerOpen: Bool = false
    private var backendCircuitBreakerOpenTime: Date?
    private let maxConsecutiveErrors = 3
    private let circuitBreakerCooldown: TimeInterval = 30 // 30 seconds
    
    private func startPNLUpdates() {
        pnlUpdateTask?.cancel()
        backendPNLTask?.cancel()
        balanceUpdateTask?.cancel()
        
        // Start backend PNL fetch task (every 1 second) - only fetches positions, not profile
        // Uses exponential backoff when errors occur
        backendPNLTask = Task {
            var retryDelay: TimeInterval = 1.0
            while hasActiveTrade && !isClosing {
                try? await Task.sleep(for: .seconds(retryDelay))
                await MainActor.run {
                    guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { return }
                    
                    // Check circuit breaker
                    if self.backendCircuitBreakerOpen {
                        if let openTime = self.backendCircuitBreakerOpenTime,
                           Date().timeIntervalSince(openTime) < self.circuitBreakerCooldown {
                            // Still in cooldown, skip this request
                            return
                        } else {
                            // Cooldown expired, reset circuit breaker
                            self.backendCircuitBreakerOpen = false
                            self.backendCircuitBreakerOpenTime = nil
                            self.consecutiveBackendErrors = 0
                            retryDelay = 1.0
                        }
                    }
                    
                    Task {
                        let success = await self.updatePNLFromBackend(trade: trade)
                        if success {
                            // Reset retry delay on success
                            retryDelay = 1.0
                        } else {
                            // Exponential backoff: 1s, 2s, 4s, 8s, max 10s
                            retryDelay = min(retryDelay * 2, 10.0)
                        }
                    }
                }
            }
        }
        
        // Start balance update task (every 5 seconds) - separate from PNL updates
        // Uses exponential backoff when errors occur
        balanceUpdateTask = Task {
            var retryDelay: TimeInterval = 5.0
            while hasActiveTrade && !isClosing {
                try? await Task.sleep(for: .seconds(retryDelay))
                await MainActor.run {
                    guard self.hasActiveTrade && !self.isClosing else { return }
                    
                    // Check circuit breaker
                    if self.backendCircuitBreakerOpen {
                        if let openTime = self.backendCircuitBreakerOpenTime,
                           Date().timeIntervalSince(openTime) < self.circuitBreakerCooldown {
                            // Still in cooldown, skip this request
                            return
                        } else {
                            // Cooldown expired, reset circuit breaker
                            self.backendCircuitBreakerOpen = false
                            self.backendCircuitBreakerOpenTime = nil
                            self.consecutiveBackendErrors = 0
                            retryDelay = 5.0
                        }
                    }
                    
                    Task {
                        let success = await self.updateBalanceFromBackend()
                        if success {
                            // Reset retry delay on success
                            retryDelay = 5.0
                        } else {
                            // Exponential backoff: 5s, 10s, 20s, max 30s
                            retryDelay = min(retryDelay * 2, 30.0)
                        }
                    }
                }
            }
        }
        
            // Start local price/UI update task (every 200ms for smooth UI)
            pnlUpdateTask = Task {
                while hasActiveTrade && !isClosing {
                    try? await Task.sleep(for: .milliseconds(200)) // Update 5x per second
                    await MainActor.run {
                        guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { return }
                    
                    // Get LIVE price from backend WebSocket
                    let currentPrice = self.getLivePrice(for: trade.asset)
                    
                    // Calculate PNL for mock mode
                    if SlotGameState.useMockMode {
                        self.calculateMockPNL(currentPrice: currentPrice, trade: trade)
                    }
                    
                    // Log price every 2 seconds for debugging
                    if Date().timeIntervalSince(self.lastPriceLogTime) >= 2.0 {
                        self.lastPriceLogTime = Date()
                        let realLeverage = Double(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 10
                        let source = SlotGameState.useMockMode ? "MOCK" : (self.lastBackendPNLUpdate != nil ? "BACKEND" : "WAITING")
                        print("📊 \(trade.asset): \(Int(realLeverage))x | Current $\(String(format: "%.2f", currentPrice)) | Principal: $\(String(format: "%.2f", self.currentPrincipal)) | PNL: $\(String(format: "%.2f", self.currentPNL)) [\(source)]")
                    }
                    
                    // Track price history for live activity widget (keep last 50 points)
                    self.priceHistory.append(currentPrice)
                    if self.priceHistory.count > 50 {
                        self.priceHistory.removeFirst()
                    }
                    
                    // Update Live Activity
                    self.updateLiveActivity(
                        currentPrice: currentPrice,
                        elapsedTime: Date().timeIntervalSince(trade.timestamp)
                    )
                    
                    // Check for liquidation (100% loss of principal)
                    if self.currentPNL <= -self.currentPrincipal {
                        self.liquidate()
                    }
                }
            }
        }
    }
    
    // MARK: - Calculate Mock PNL
    @MainActor
    private func calculateMockPNL(currentPrice: Double, trade: MysteryTrade) {
        guard !subPositions.isEmpty else { return }
        
        // Extract leverage as Double
        let leverage = Double(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 500.0
        
        // Calculate total unrealized PNL from all sub-positions
        var totalUnrealizedPNL: Double = 0.0
        
        for position in subPositions {
            let priceChange = (currentPrice - position.entryPrice) / position.entryPrice
            let positionPNL: Double
            
            if trade.direction == "LONG" {
                positionPNL = priceChange * leverage * position.principal
            } else {
                // SHORT: profit when price goes down
                positionPNL = -priceChange * leverage * position.principal
            }
            
            totalUnrealizedPNL += positionPNL * position.sizeMultiplier
        }
        
        // Update PNL
        self.currentPNL = totalUnrealizedPNL
        
        // Calculate PNL percentage based on total principal
        let totalPrincipal = subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
        if totalPrincipal > 0 {
            self.currentPNLPercent = (totalUnrealizedPNL / totalPrincipal) * 100.0
        } else {
            self.currentPNLPercent = 0.0
        }
        
        // Debug logging (every 2 seconds)
        if Date().timeIntervalSince(self.lastPriceLogTime) >= 2.0 {
            if let firstPos = subPositions.first {
                let priceChange = ((currentPrice - firstPos.entryPrice) / firstPos.entryPrice) * 100.0
                print("💰 Mock PNL: Entry=$\(String(format: "%.6f", firstPos.entryPrice)), Current=$\(String(format: "%.6f", currentPrice)), Change=\(String(format: "%.2f", priceChange))%, Leverage=\(leverage)x, PNL=$\(String(format: "%.2f", totalUnrealizedPNL))")
            }
        }
    }
    
    // MARK: - Update PNL from Backend
    @MainActor
    private func updatePNLFromBackend(trade: MysteryTrade) async -> Bool {
        // Don't fetch if closing or no active trade
        guard !isClosing, hasActiveTrade, currentTrade != nil else {
            return false
        }
        
        do {
            // Fetch positions from backend (does NOT fetch profile - much faster)
            let positionsResponse = try await backend.fetchPositions()
            
            // Reset error counter on success
            self.consecutiveBackendErrors = 0
            self.backendCircuitBreakerOpen = false
            self.backendCircuitBreakerOpenTime = nil
            
            // Find matching position by coin/market or positionId
            let asset = trade.asset
            let positionId = trade.backendPositionId ?? self.backendPositionId
            
            let matchingPosition = positionsResponse.positions.first(where: { pos in
                // Match by positionId if available
                if let posId = positionId, let posPositionId = pos.positionId {
                    return posPositionId == posId
                }
                // Fallback: match by market/coin
                return pos.market == asset || pos.coin == asset || pos.market == "\(asset)-PERP"
            })
            
            if let position = matchingPosition {
                // Use backend's unrealized PNL (this is the REAL PNL from backend)
                self.currentPNL = position.unrealizedPnl
                
                // Calculate principal from collateral (notional / leverage) or use collateral directly
                let principal = position.collateral ?? (position.notional ?? 0) / position.leverage
                self.currentPrincipal = principal
                
                // Use backend's unrealized PNL percent
                self.currentPNLPercent = position.unrealizedPnlPercent
                
                // Mark that we got backend data
                self.lastBackendPNLUpdate = Date()
                
                print("✅ PNL from backend: $\(String(format: "%.2f", position.unrealizedPnl)) | Principal: $\(String(format: "%.2f", principal)) | %: \(String(format: "%.2f", position.unrealizedPnlPercent))%")
            } else {
                // Position not found - might have been closed
                print("⚠️ Position not found in backend for \(asset) (positionId: \(positionId ?? "nil"))")
            }
            
            return true
        } catch {
            self.consecutiveBackendErrors += 1
            
            // Check if we should open circuit breaker
            if self.consecutiveBackendErrors >= self.maxConsecutiveErrors {
                if !self.backendCircuitBreakerOpen {
                    self.backendCircuitBreakerOpen = true
                    self.backendCircuitBreakerOpenTime = Date()
                    print("🔴 Circuit breaker OPENED - Backend appears down. Will retry in \(Int(self.circuitBreakerCooldown)) seconds.")
                }
            }
            
            // Only log error if not in circuit breaker mode (to reduce spam)
            if !self.backendCircuitBreakerOpen || self.consecutiveBackendErrors == self.maxConsecutiveErrors {
                print("⚠️ Failed to fetch PNL from backend: \(error.localizedDescription) (Errors: \(self.consecutiveBackendErrors)/\(self.maxConsecutiveErrors))")
            }
            
            // PNL will remain at last known value until next successful fetch
            return false
        }
    }
    
    // MARK: - Update Balance from Backend (separate, less frequent)
    @MainActor
    private func updateBalanceFromBackend() async -> Bool {
        // Only update if it's been at least 4 seconds since last update
        guard Date().timeIntervalSince(lastBalanceUpdate) >= 4.0 else { return false }
        
        do {
            let balanceResponse = try await backend.fetchBalance()
            self.balance = balanceResponse.balance.available
            self.lastBalanceUpdate = Date()
            
            // Reset error counter on success
            self.consecutiveBackendErrors = 0
            self.backendCircuitBreakerOpen = false
            self.backendCircuitBreakerOpenTime = nil
            
            print("💰 Balance updated: $\(String(format: "%.2f", balanceResponse.balance.available))")
            return true
        } catch {
            self.consecutiveBackendErrors += 1
            
            // Check if we should open circuit breaker
            if self.consecutiveBackendErrors >= self.maxConsecutiveErrors {
                if !self.backendCircuitBreakerOpen {
                    self.backendCircuitBreakerOpen = true
                    self.backendCircuitBreakerOpenTime = Date()
                    print("🔴 Circuit breaker OPENED - Backend appears down. Will retry in \(Int(self.circuitBreakerCooldown)) seconds.")
                }
            }
            
            // Only log error if not in circuit breaker mode (to reduce spam)
            if !self.backendCircuitBreakerOpen || self.consecutiveBackendErrors == self.maxConsecutiveErrors {
                print("⚠️ Failed to fetch balance: \(error.localizedDescription) (Errors: \(self.consecutiveBackendErrors)/\(self.maxConsecutiveErrors))")
            }
            
            return false
        }
    }
    
    // MARK: - Live Activity Updates
    private func updateLiveActivity(currentPrice: Double, elapsedTime: TimeInterval) {
        guard currentTrade != nil else { return }
        
        // Convert CGFloat tick history to Double for live activity
        let tickHist = finalTickHistory.map { Double($0) }
        
        LiveActivityManager.shared.updateLiveActivity(
            pnl: displayPNL,  // Use 10x display PNL to match leverage display
            pnlPercent: displayPNLPercent,  // Use 10x display percent
            currentPrice: currentPrice,
            entryPrice: entryPrice,
            elapsedTime: elapsedTime,
            priceHistory: priceHistory,
            tickHistory: tickHist,
            markers: chartMarkers
        )
    }
    
    func closePosition(userId: String? = nil) {
        guard let trade = currentTrade, !isClosing else { return }
        
        // IMMEDIATELY cancel all update tasks to prevent API spam
        pnlUpdateTask?.cancel()
        backendPNLTask?.cancel()
        balanceUpdateTask?.cancel()
        
        // Set closing state - chart stays live, PNL keeps updating
        isClosing = true
        
        // Haptic: Position closing
        HapticManager.shared.positionClosed()
        
        Task { @MainActor in
            if SlotGameState.useMockMode {
                // MOCK MODE: Close position locally
                self.closePrice = self.getLivePrice(for: trade.asset)
                self.finalPNL = self.currentPNL
                
                // Add final PNL back to balance
                self.balance += self.betAmount + self.finalPNL
                print("✅ Mock position closed @ $\(self.closePrice) | PNL: $\(self.finalPNL) | New balance: $\(self.balance)")
                
                // Record trade to Supabase (for stats, leaderboard, etc.)
                if let userId = userId {
                    Task {
                        do {
                            // Extract leverage as Int (remove "x" suffix)
                            let leverageStr = trade.leverage.replacingOccurrences(of: "x", with: "")
                            let leverage = Int(leverageStr) ?? 500
                            
                            // Calculate total PNL (final unrealized + all realized from sells)
                            let totalPNL = self.finalPNL + self.realizedPNL
                            
                            try await SupabaseManager.shared.recordTrade(
                                userId: userId,
                                asset: trade.asset,
                                direction: trade.direction,
                                leverage: leverage,
                                entryPrice: self.entryPrice,
                                exitPrice: self.closePrice,
                                betAmount: self.betAmount,
                                pnl: totalPNL,
                                newBalance: self.balance
                            )
                            print("✅ Trade recorded to Supabase")
                        } catch {
                            print("⚠️ Failed to record trade to Supabase: \(error.localizedDescription)")
                        }
                    }
                }
            } else {
                // BACKEND MODE: Close position on backend
                let positionId = self.backendPositionId ?? trade.backendPositionId
                print("🔄 Attempting to close position - positionId: \(positionId ?? "nil")")
                
                if let posId = positionId {
                    do {
                        print("📤 Calling backend.closePosition(positionId: \"\(posId)\")")
                        let response = try await self.backend.closePosition(positionId: posId)
                        
                        if response.success {
                            if let closedPosition = response.closedPosition {
                                self.closePrice = closedPosition.closePrice ?? self.getLivePrice(for: trade.asset)
                                // Use realized PNL from backend
                                if let realizedPnl = closedPosition.realizedPnl {
                                    self.finalPNL = realizedPnl
                                } else {
                                    self.finalPNL = self.currentPNL
                                }
                                print("✅ Backend position closed: \(posId) @ $\(closedPosition.closePrice ?? 0) | PNL: $\(self.finalPNL)")
                            } else if let data = response.data {
                                self.closePrice = data.price
                                self.finalPNL = self.currentPNL
                                print("✅ Backend position closed: \(posId) @ $\(data.price)")
                            } else {
                                self.closePrice = self.getLivePrice(for: trade.asset)
                                self.finalPNL = self.currentPNL
                            }
                        } else {
                            print("⚠️ Backend close returned: \(response.error ?? response.message ?? "Unknown error")")
                            self.closePrice = self.getLivePrice(for: trade.asset)
                            self.finalPNL = self.currentPNL
                        }
                        
                        // Always update balance from backend after close (use balance endpoint, not positions)
                        if let balanceResponse = try? await self.backend.fetchBalance() {
                            self.balance = balanceResponse.balance.available
                            print("💰 Updated balance from backend: $\(balanceResponse.balance.available)")
                        }
                        
                    } catch {
                        print("❌ Backend close failed: \(error.localizedDescription)")
                        self.closePrice = self.getLivePrice(for: trade.asset)
                        self.finalPNL = self.currentPNL
                        // Try to update balance anyway
                        if let balanceResponse = try? await self.backend.fetchBalance() {
                            self.balance = balanceResponse.balance.available
                        }
                    }
                } else {
                    print("⚠️ No positionId available to close")
                    self.closePrice = self.getLivePrice(for: trade.asset)
                    self.finalPNL = self.currentPNL
                }
            }
            
            // Tasks already cancelled at start of closePosition, but ensure they're stopped
            self.pnlUpdateTask?.cancel()
            self.backendPNLTask?.cancel()
            self.balanceUpdateTask?.cancel()
            self.finalPNL = self.currentPNL  // Lock at current live PNL from backend
            self.closeTime = Date()
            
            // NOW transition to recap with staggered reveal
            self.spinProgress = .revealing
            
            // Progressive reveal of slots
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                self.spinProgress = .assetRevealed
            }
            HapticManager.shared.slotReveal()
            
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                self.spinProgress = .leverageRevealed
            }
            HapticManager.shared.slotReveal()
            
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                self.spinProgress = .directionRevealed
            }
            HapticManager.shared.slotReveal()
            
            // Haptic: Reveal complete
            HapticManager.shared.revealComplete()
            
            // Close active trade for push notifications
            await self.closeActiveTradeForNotifications()
            
            // End Live Activity
            LiveActivityManager.shared.endLiveActivity(finalPNL: self.finalPNL)
            
            // Stay on recap screen - user will click "Spin Again" to continue
        }
    }
    
    func resetForNewSpin() {
        // Cancel any running PNL update tasks
        pnlUpdateTask?.cancel()
        backendPNLTask?.cancel()
        balanceUpdateTask?.cancel()
        // End any active Live Activity
        LiveActivityManager.shared.endLiveActivity()
        
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            currentTrade = nil
            currentPNL = 0.0
            currentPNLPercent = 0.0
            finalPNL = 0.0
            currentPrincipal = 0.0
            subPositions = []
            chartMarkers = []
            chartTickCount = 0
            finalTickHistory = []
            priceHistory = []
            realizedPNL = 0.0
            realizedPrincipal = 0.0
            isClosing = false
            spinProgress = .idle
            totalBuys = 1
            totalBuyAmount = 0.0
            totalSells = 0
            totalSellAmount = 0.0
            activeTradeId = nil
            backendPositionId = nil
            tradeError = nil
        }
    }
    
    func doubleDown() {
        guard let trade = currentTrade else { return }
        guard balance >= betAmount else {
            tradeError = "Insufficient balance for double"
            return
        }
        
        // Haptic feedback immediately
        HapticManager.shared.spinStart()
        
        if SlotGameState.useMockMode {
            // MOCK MODE: Add new position at current price
            let currentPrice = getLivePrice(for: trade.asset)
            let principalAdded = betAmount
            
            // Deduct from balance
            balance -= principalAdded
            
            // Create new sub-position at current price with same leverage and direction
            let newPosition = SubPosition(
                principal: principalAdded,
                entryPrice: currentPrice,
                timestamp: Date(),
                coin: trade.asset,
                sizeMultiplier: 1.0
            )
            subPositions.append(newPosition)
            
            // Update totals
            currentPrincipal += principalAdded
            totalBuys += 1
            totalBuyAmount += principalAdded
            
            // Add chart marker
            let normalizedPNL = CGFloat(max(-1, min(1, currentPNL / max(currentPrincipal * 0.25, 1))))
            let marker = ChartMarker(
                type: .buy,
                tickIndex: chartTickCount,
                pnlValue: normalizedPNL
            )
            chartMarkers.append(marker)
            
            print("📈 Double: +$\(String(format: "%.2f", principalAdded)) @ $\(String(format: "%.6f", currentPrice))")
        } else {
            // BACKEND MODE: Call backend API
            Task { @MainActor in
                do {
                    let leverage = Int(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 500
                    let currentPrice = self.getLivePrice(for: trade.asset)
                    let notional = trade.betAmount * Double(leverage)
                    let size = notional / currentPrice
                    
                    let response = try await backend.openTrade(
                        market: trade.asset,
                        side: trade.direction,
                        leverage: leverage,
                        size: size
                    )
                    
                    let tradeData = response.tradeOrPosition
                    if response.success, let newTrade = tradeData {
                        let entryPriceForNew = newTrade.price
                        let coin = newTrade.market.replacingOccurrences(of: "-PERP", with: "")
                        let principalAdded = trade.betAmount
                        
                        let newPosition = SubPosition(
                            principal: principalAdded,
                            entryPrice: entryPriceForNew,
                            timestamp: Date(),
                            coin: coin,
                            sizeMultiplier: 1.0
                        )
                        self.subPositions.append(newPosition)
                        
                        let normalizedPNL = CGFloat(max(-1, min(1, self.currentPNL / max(self.currentPrincipal * 0.25, 1))))
                        let marker = ChartMarker(
                            type: .buy,
                            tickIndex: self.chartTickCount,
                            pnlValue: normalizedPNL
                        )
                        self.chartMarkers.append(marker)
                        
                        self.currentPrincipal += principalAdded
                        self.totalBuys += 1
                        self.totalBuyAmount += principalAdded
                        
                        // Fetch updated PNL from backend
                        if let _ = try? await self.backend.fetchPositions() {
                            if let trade = self.currentTrade,
                               let matchingPos = BackendAPIManager.shared.positions.first(where: { $0.market == trade.asset || $0.coin == trade.asset }) {
                                self.currentPNL = matchingPos.unrealizedPnl
                                self.currentPNLPercent = matchingPos.unrealizedPnlPercent
                                self.currentPrincipal = matchingPos.collateral ?? (matchingPos.notional ?? 0) / matchingPos.leverage
                            }
                        }
                        
                        if let balanceResponse = try? await self.backend.fetchBalance() {
                            self.balance = balanceResponse.balance.available
                        }
                        
                        print("📈 Double: +$\(String(format: "%.0f", newTrade.isolatedCollateral)) @ $\(String(format: "%.2f", entryPriceForNew))")
                    } else {
                        print("❌ Double failed: \(response.error ?? "Unknown error")")
                        HapticManager.shared.positionClosed()
                    }
                } catch {
                    print("❌ Double backend error: \(error.localizedDescription)")
                    HapticManager.shared.positionClosed()
                }
            }
        }
    }
    
    func sellHalf() -> Double {
        guard let trade = currentTrade, !subPositions.isEmpty else { return 0 }
        
        // Haptic feedback immediately
        HapticManager.shared.positionClosed()
        
        let currentPrice = getLivePrice(for: trade.asset)
        let leverage = Double(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 500.0
        
        // Calculate total active principal (sum of all positions)
        let totalActivePrincipal = subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
        let halfPrincipal = totalActivePrincipal * 0.5 // 50% of total position
        
        if SlotGameState.useMockMode {
            // MOCK MODE: Calculate realized PNL for 50% of position
            var realizedPNLFromSell: Double = 0.0
            var remainingPrincipal: Double = 0.0
            var newSubPositions: [SubPosition] = []
            
            // Distribute the sell across positions proportionally
            for position in subPositions {
                let positionValue = position.principal * position.sizeMultiplier
                let sellRatio = min(1.0, halfPrincipal / totalActivePrincipal)
                let sellAmount = positionValue * sellRatio
                let keepAmount = positionValue - sellAmount
                
                if sellAmount > 0 {
                    // Calculate PNL for this portion
                    let priceChange = (currentPrice - position.entryPrice) / position.entryPrice
                    let positionPNL: Double
                    
                    if trade.direction == "LONG" {
                        positionPNL = priceChange * leverage * sellAmount
                    } else {
                        positionPNL = -priceChange * leverage * sellAmount
                    }
                    
                    realizedPNLFromSell += positionPNL
                }
                
                // Keep remaining portion
                if keepAmount > 0 {
                    let newMultiplier = (keepAmount / position.principal)
                    let updatedPosition = SubPosition(
                        principal: position.principal,
                        entryPrice: position.entryPrice,
                        timestamp: position.timestamp,
                        coin: position.coin,
                        sizeMultiplier: newMultiplier
                    )
                    newSubPositions.append(updatedPosition)
                    remainingPrincipal += keepAmount
                }
            }
            
            // Update state
            subPositions = newSubPositions
            currentPrincipal = remainingPrincipal
            realizedPNL += realizedPNLFromSell
            realizedPrincipal += halfPrincipal
            totalSells += 1
            totalSellAmount += halfPrincipal
            
            // Add principal + realized PNL back to balance
            balance += halfPrincipal + realizedPNLFromSell
            
            // Add chart marker
            let normalizedPNL = CGFloat(max(-1, min(1, currentPNL / max(currentPrincipal * 0.25, 1))))
            let marker = ChartMarker(
                type: .sell,
                tickIndex: chartTickCount,
                pnlValue: normalizedPNL
            )
            chartMarkers.append(marker)
            
            print("📉 50% Sell: Realized $\(String(format: "%.2f", realizedPNLFromSell)) | Remaining principal: $\(String(format: "%.2f", remainingPrincipal))")
            
            return realizedPNLFromSell
        } else {
            // BACKEND MODE: Not implemented yet
            return 0
        }
    }
    
    func liquidate() { closePosition(userId: currentUserId) }
    
    // Store user ID for liquidation callbacks
    var currentUserId: String?
}

// MARK: - Share Card Rendering
struct ShareCardRenderer {
    static func generateShareImage(
        trade: SlotGameState.MysteryTrade,
        totalPNL: Double,
        finalPNL: Double,
        realizedPNL: Double,
        entryPrice: Double,
        closePrice: Double,
        closeTime: Date,
        betAmount: Double,
        totalBuys: Int,
        totalBuyAmount: Double,
        totalSells: Int,
        totalSellAmount: Double,
        tradeDuration: TimeInterval,
        profile: UserProfile?,
        tickHistory: [CGFloat],
        chartMarkers: [ChartMarker]
    ) async -> UIImage? {
        let profileImage = await loadProfileImage(urlString: profile?.profileImageUrl)
        
        let view = ShareTradeCard(
            trade: trade,
            totalPNL: totalPNL,
            finalPNL: finalPNL,
            realizedPNL: realizedPNL,
            entryPrice: entryPrice,
            closePrice: closePrice,
            closeTime: closeTime,
            betAmount: betAmount,
            totalBuys: totalBuys,
            totalBuyAmount: totalBuyAmount,
            totalSells: totalSells,
            totalSellAmount: totalSellAmount,
            tradeDuration: tradeDuration,
            profile: profile,
            profileImage: profileImage,
            tickHistory: tickHistory,
            chartMarkers: chartMarkers
        )
        
        return await render(view: view, size: CGSize(width: 1200, height: 1200))
    }
    
    @MainActor
    static func render<V: View>(view: V, size: CGSize) async -> UIImage? {
        let controller = UIHostingController(rootView: view)
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.backgroundColor = .black // Use black background for better rendering
        
        // Use ImageRenderer for iOS 16+ (more reliable)
        if #available(iOS 16.0, *) {
            let renderer = ImageRenderer(content: view)
            renderer.scale = UIScreen.main.scale
            return renderer.uiImage
        }
        
        // Fallback for iOS 15: Use window-based rendering
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow }) else {
            return nil
        }
        
        // Add to window hierarchy
        controller.view.alpha = 0
        window.addSubview(controller.view)
        
        // Force layout
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        
        // Wait for layout and image loading
        try? await Task.sleep(for: .milliseconds(300))
        
        // Render the view
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            controller.view.alpha = 1
            controller.view.layer.render(in: context.cgContext)
        }
        
        controller.view.removeFromSuperview()
        return image
    }
    
    static func loadProfileImage(urlString: String?) async -> UIImage? {
        guard
            let urlString = urlString,
            let url = URL(string: urlString)
        else { return nil }
        
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return UIImage(data: data)
        } catch {
            return nil
        }
    }
    
    // MARK: - Formatting Helpers
    static func formatPrice(_ price: Double) -> String {
        if price < 0.0001 {
            return String(format: "$%.8f", price)
        } else if price < 0.01 {
            return String(format: "$%.6f", price)
        } else if price < 1 {
            return String(format: "$%.4f", price)
        } else {
            return String(format: "$%.2f", price)
        }
    }
    
    static func formatCurrency(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        return "\(sign)$\(String(format: "%.2f", abs(value)))"
    }
    
    static func formatPercent(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        return "\(sign)\(String(format: "%.1f", abs(value)))%"
    }
    
    static func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        let tenths = Int((duration.truncatingRemainder(dividingBy: 1)) * 10)
        if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%d.%ds", seconds, tenths)
        }
    }
}

// MARK: - Share Card View
struct ShareTradeCard: View {
    let trade: SlotGameState.MysteryTrade
    let totalPNL: Double
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let betAmount: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tradeDuration: TimeInterval
    let profile: UserProfile?
    let profileImage: UIImage?
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    
    private var isProfit: Bool { totalPNL >= 0 }
    private var accent: Color { isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    private var percent: Double { (totalPNL / betAmount) * 100 }
    private var username: String {
        if let name = profile?.username, !name.isEmpty { return name }
        if let wallet = profile?.walletAddress {
            return String(wallet.prefix(6)) + "..." + String(wallet.suffix(4))
        }
        return "Hit Trader"
    }
    
    private var referralLink: String {
        if let name = profile?.username, !name.isEmpty {
            return "hit.one/\(name.lowercased())"
        }
        if let wallet = profile?.walletAddress {
            return "hit.one/\(String(wallet.prefix(6)).lowercased())"
        }
        return "hit.one"
    }
    
    var body: some View {
        ZStack {
            // Background image
            Image("pnlbg")
                .resizable()
                .scaledToFill()
                .frame(width: 1200, height: 1200)
                .clipped()
            
            // Dark overlay for readability
            LinearGradient(
                colors: [
                    Color.black.opacity(0.7),
                    Color.black.opacity(0.4),
                    Color.black.opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            
            // Accent color glow overlay
            RadialGradient(
                colors: [
                    accent.opacity(0.15),
                    Color.clear
                ],
                center: .center,
                startRadius: 100,
                endRadius: 600
            )
            
            VStack(spacing: 0) {
                // Header
                headerSection
                    .padding(.top, 40)
                    .padding(.horizontal, 48)
                
                Spacer()
                
                // Main PNL Display - HUGE and exciting
                pnlSection
                    .padding(.horizontal, 48)
                
                Spacer()
                
                // Chart with markers
                chartSection
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                // Trade info chips
                tradeChips
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                // Footer with branding
                footerSection
                    .padding(.horizontal, 48)
                    .padding(.bottom, 40)
            }
        }
        .frame(width: 1200, height: 1200)
    }
    
    // MARK: - Header
    private var headerSection: some View {
        HStack {
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 48)
            
            Spacer()
            
            // Live trade badge
            HStack(spacing: 12) {
                Circle()
                    .fill(accent)
                    .frame(width: 12, height: 12)
                    .shadow(color: accent, radius: 8)
                
                Text("TRADE COMPLETE")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.9))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        Capsule()
                            .stroke(accent.opacity(0.3), lineWidth: 2)
                    )
            )
        }
    }
    
    // MARK: - PNL Section (HUGE and exciting)
    private var pnlSection: some View {
        VStack(spacing: 16) {
            // Result label with hit marker
            HStack(spacing: 16) {
                Image(isProfit ? "green-hit-button" : "red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 64, height: 64)
                    .shadow(color: accent.opacity(0.6), radius: 8)
                
                Text(isProfit ? "WIN" : "LOSS")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .tracking(4)
                    .foregroundColor(accent)
            }
            
            // MASSIVE PNL amount
            Text(ShareCardRenderer.formatCurrency(totalPNL))
                .font(.system(size: 140, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: accent.opacity(0.8), radius: 30, x: 0, y: 10)
                .shadow(color: accent.opacity(0.5), radius: 60, x: 0, y: 20)
            
            // Percentage with arrow
            HStack(spacing: 12) {
                Image(systemName: isProfit ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(accent)
                
                Text(ShareCardRenderer.formatPercent(percent))
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundColor(accent)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .background(
                Capsule()
                    .fill(accent.opacity(0.15))
                    .overlay(
                        Capsule()
                            .stroke(accent.opacity(0.4), lineWidth: 2)
                    )
            )
        }
    }
    
    // MARK: - Chart Section
    private var chartSection: some View {
        ZStack {
            // Chart background
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
            
            // Chart content
            GeometryReader { geo in
                let width = geo.size.width - 48
                let height = geo.size.height - 48
                
                ZStack {
                    // Grid lines
                    shareChartGrid(width: width, height: height)
                    
                    // Entry line (zero line)
                    shareEntryLine(width: width, height: height)
                    
                    // Chart line with fill
                    if tickHistory.count > 1 {
                        shareChartLine(width: width, height: height)
                    }
                    
                    // Buy/Sell markers
                    shareMarkers(width: width, height: height)
                }
                .offset(x: 24, y: 24)
            }
        }
        .frame(height: 280)
    }
    
    // MARK: - Chart Grid
    private func shareChartGrid(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            // Horizontal lines
            for i in 0..<5 {
                let y = height * CGFloat(i) / 4
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.06)), lineWidth: 1)
            }
            
            // Vertical lines
            for i in 0..<8 {
                let x = width * CGFloat(i) / 7
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: height))
                context.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 1)
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Entry Line
    private func shareEntryLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 0, y: height / 2))
                path.addLine(to: CGPoint(x: width, y: height / 2))
            }
            .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 2, dash: [8, 8]))
            .frame(width: width, height: height)
            
            Text("ENTRY")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
                .position(x: 40, y: height / 2 - 14)
                .frame(width: width, height: height)
        }
    }
    
    // MARK: - Chart Line
    private func shareChartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        let pointCount = max(ticks.count, 30)
        let stepX = width / CGFloat(pointCount - 1)
        
        // Calculate dynamic scaling to ensure chart stays within bounds
        // Find min/max tick values
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let tickRange = max(abs(minTick), abs(maxTick), 0.01) // Ensure we have a range
        
        // Use 50% of height for scaling (more conservative for share card to prevent overflow)
        // Scale based on actual data range to ensure it fits
        let maxScale = height * 0.5 // Use 50% of height max
        let scaleFactor = min(maxScale / tickRange, maxScale) // Scale to fit, but cap at 50%
        
        return ZStack {
            // Fill gradient
            Path { path in
                guard ticks.count > 1 else { return }
                
                path.move(to: CGPoint(x: 0, y: height / 2))
                
                for (index, tick) in ticks.enumerated() {
                    let x = CGFloat(index) * stepX
                    // Scale dynamically to fit within container bounds
                    let y = (height / 2) - (tick * scaleFactor)
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                
                let lastX = CGFloat(ticks.count - 1) * stepX
                path.addLine(to: CGPoint(x: lastX, y: height / 2))
                path.addLine(to: CGPoint(x: 0, y: height / 2))
                path.closeSubpath()
            }
            .fill(
                LinearGradient(
                    colors: [
                        accent.opacity(0.4),
                        accent.opacity(0.1),
                        accent.opacity(0)
                    ],
                    startPoint: isProfit ? .top : .bottom,
                    endPoint: isProfit ? .bottom : .top
                )
            )
            .frame(width: width, height: height)
            
            // Line stroke
            Path { path in
                guard ticks.count > 1 else { return }
                
                for (index, tick) in ticks.enumerated() {
                    let x = CGFloat(index) * stepX
                    // Scale dynamically to fit within container bounds
                    let y = (height / 2) - (tick * scaleFactor)
                    
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(
                LinearGradient(
                    colors: [accent.opacity(0.5), accent],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: accent.opacity(0.6), radius: 8)
            .frame(width: width, height: height)
            
            // End dot
            if let lastTick = ticks.last {
                let x = CGFloat(ticks.count - 1) * stepX
                // Scale dynamically to fit within container bounds
                let y = (height / 2) - (lastTick * scaleFactor)
                
                Circle()
                    .fill(accent)
                    .frame(width: 16, height: 16)
                    .shadow(color: accent.opacity(0.8), radius: 10)
                    .position(x: x, y: y)
                    .frame(width: width, height: height)
            }
        }
    }
    
    // MARK: - Buy/Sell Markers
    private func shareMarkers(width: CGFloat, height: CGFloat) -> some View {
        let pointCount = max(tickHistory.count, 30)
        let stepX = width / CGFloat(pointCount - 1)
        
        // Calculate dynamic scaling to match chart line scaling
        let ticks = tickHistory
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let tickRange = max(abs(minTick), abs(maxTick), 0.01)
        let maxScale = height * 0.5
        let scaleFactor = min(maxScale / tickRange, maxScale)
        
        // Calculate normalized PNL for final close position
        // Use same normalization as chart markers (betAmount * 0.25)
        let normalizedFinalPNL = CGFloat(max(-1, min(1, finalPNL / max(betAmount * 0.25, 1))))
        let finalTickIndex = tickHistory.count > 0 ? tickHistory.count - 1 : 0
        
        return ZStack {
            // Existing buy/sell markers
            ForEach(chartMarkers) { marker in
                if marker.tickIndex < tickHistory.count && marker.tickIndex >= 0 {
                    let x = CGFloat(marker.tickIndex) * stepX
                    // Scale dynamically to match chart line and fit within container bounds
                    let y = (height / 2) - (marker.pnlValue * scaleFactor)
                    
                    // Marker with custom images
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 40, height: 40)
                        .shadow(color: marker.type.color.opacity(0.8), radius: 8)
                        .position(x: x, y: y - 28)
                }
            }
            
            // Final close marker (red hit marker at the end)
            if tickHistory.count > 0 {
                let x = CGFloat(finalTickIndex) * stepX
                let y = (height / 2) - (normalizedFinalPNL * scaleFactor)
                
                Image("red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 40, height: 40)
                    .shadow(color: Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.8), radius: 8)
                    .position(x: x, y: y - 28) // Position above the chart line
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Trade Chips
    private var tradeChips: some View {
        HStack(spacing: 20) {
            ShareChip(title: trade.asset, icon: "bitcoinsign.circle.fill", color: Color.orange)
            ShareChip(title: trade.displayLeverage, icon: "flame.fill", color: Color.yellow)
            ShareChip(title: trade.direction, icon: trade.direction == "LONG" ? "arrow.up.right" : "arrow.down.right", color: accent)
            ShareChip(title: ShareCardRenderer.formatDuration(tradeDuration), icon: "clock.fill", color: Color.white.opacity(0.7))
        }
    }
    
    // MARK: - Footer
    private var footerSection: some View {
        HStack {
            // User info
            HStack(spacing: 16) {
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 2))
                        .shadow(color: .black.opacity(0.4), radius: 8)
                } else {
                    Circle()
                        .fill(accent.opacity(0.2))
                        .frame(width: 56, height: 56)
                        .overlay(
                            Text(String(username.prefix(1)).uppercased())
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        )
                        .overlay(Circle().stroke(accent.opacity(0.5), lineWidth: 2))
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(username)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("Entry: \(ShareCardRenderer.formatPrice(entryPrice)) → Close: \(ShareCardRenderer.formatPrice(closePrice))")
                        .font(.system(size: 14, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            
            Spacer()
            
            // Referral Link
            Text(referralLink)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundColor(.white)
        }
    }
}

// MARK: - Share Chip Component
private struct ShareChip: View {
    let title: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(color)
            
            Text(title)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }
}

// MARK: - Share Card Modal
struct ShareCardModal: View {
    let trade: SlotGameState.MysteryTrade
    let totalPNL: Double
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let betAmount: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tradeDuration: TimeInterval
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    let onDismiss: () -> Void
    let profile: UserProfile?
    
    @State private var cardImage: UIImage? = nil
    @State private var isRendering = true
    @State private var profileImage: UIImage? = nil
    
    private var isProfit: Bool { totalPNL >= 0 }
    private var accent: Color { isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Header with close button
                HStack {
                    Button(action: {
                        HapticManager.shared.buttonPress()
                        onDismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    
                    Spacer()
                    
                    Text("Share Trade")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Placeholder for symmetry
                    Color.clear.frame(width: 36, height: 36)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                
                Spacer()
                
                // Card Preview (scaled to fit screen)
                GeometryReader { geo in
                    let cardAspect: CGFloat = 1.0 // Square card 1200x1200
                    let availableWidth = geo.size.width - 40
                    let availableHeight = geo.size.height
                    let cardWidth = min(availableWidth, availableHeight * cardAspect)
                    let cardHeight = cardWidth / cardAspect
                    
                    ShareTradeCard(
                        trade: trade,
                        totalPNL: totalPNL,
                        finalPNL: finalPNL,
                        realizedPNL: realizedPNL,
                        entryPrice: entryPrice,
                        closePrice: closePrice,
                        closeTime: closeTime,
                        betAmount: betAmount,
                        totalBuys: totalBuys,
                        totalBuyAmount: totalBuyAmount,
                        totalSells: totalSells,
                        totalSellAmount: totalSellAmount,
                        tradeDuration: tradeDuration,
                        profile: profile,
                        profileImage: profileImage,
                        tickHistory: tickHistory,
                        chartMarkers: chartMarkers
                    )
                    .frame(width: 1200, height: 1200)
                    .scaleEffect(cardWidth / 1200)
                    .frame(width: cardWidth, height: cardHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: accent.opacity(0.3), radius: 20, x: 0, y: 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                
                Spacer()
                
                // Share Button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    shareCard()
                }) {
                    HStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Share to...")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                    )
                    .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 12, x: 0, y: 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
        }
        .task {
            if profileImage == nil {
                profileImage = await ShareCardRenderer.loadProfileImage(urlString: profile?.profileImageUrl)
            }
        }
    }
    
    private func shareCard() {
        // Download the card image to Photos
        Task { @MainActor in
            if profileImage == nil {
                profileImage = await ShareCardRenderer.loadProfileImage(urlString: profile?.profileImageUrl)
            }
            
            guard let image = await renderCardToImage() else {
                print("❌ Failed to generate share card image")
                return
            }
            
            // Request photo library authorization
            let authStatus = await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    continuation.resume(returning: status)
                }
            }
            
            guard authStatus == .authorized || authStatus == .limited else {
                print("❌ Photo library authorization denied: \(authStatus.rawValue)")
                return
            }
            
            // Save to Photos
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetCreationRequest.creationRequestForAsset(from: image)
                }
                
                print("✅ Share card image saved to photo library successfully")
                HapticManager.shared.tradeComplete()
            } catch {
                print("❌ Failed to save image to photo library: \(error.localizedDescription)")
            }
        }
    }
    
    @MainActor
    private func renderCardToImage() async -> UIImage? {
        // Ensure we have the profile image before rendering
        let resolvedProfileImage: UIImage?
        if let existing = profileImage {
            resolvedProfileImage = existing
        } else {
            let loaded = await ShareCardRenderer.loadProfileImage(urlString: profile?.profileImageUrl)
            resolvedProfileImage = loaded
            profileImage = loaded
        }
        
        let view = ShareTradeCard(
            trade: trade,
            totalPNL: totalPNL,
            finalPNL: finalPNL,
            realizedPNL: realizedPNL,
            entryPrice: entryPrice,
            closePrice: closePrice,
            closeTime: closeTime,
            betAmount: betAmount,
            totalBuys: totalBuys,
            totalBuyAmount: totalBuyAmount,
            totalSells: totalSells,
            totalSellAmount: totalSellAmount,
            tradeDuration: tradeDuration,
            profile: profile,
            profileImage: resolvedProfileImage,
            tickHistory: tickHistory,
            chartMarkers: chartMarkers
        )
        
        return await ShareCardRenderer.render(view: view, size: CGSize(width: 1200, height: 1200))
    }
}