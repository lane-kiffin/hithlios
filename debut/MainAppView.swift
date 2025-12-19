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
    @Environment(\.scenePhase) var scenePhase
    @StateObject private var gameState = SlotGameState()
    @StateObject private var priceFeed = PriceFeedManager.shared
    @State private var showMenu = false
    @State private var showScreenshotFlash = false
    @State private var showProfile = false
    @State private var showDeposit = false
    @State private var showWithdraw = false
    @State private var showLeaderboard = false
    @State private var showHistory = false
    @State private var showHowItWorks = false

    // Chart overlay animation states
    @State private var chartOverlayText: String? = nil
    @State private var chartOverlayType: ChartOverlayType = .buy
    
    // Share card modal
    @State private var showShareCard = false
    
    // User profile info for clips/sharing
    @State private var userProfileImageUrl: String? = nil
    @State private var userUsername: String? = nil
    
    // Rotating spin phrases
    @State private var spinPhraseIndex: Int = 0
    private let spinPhrases = [
        "Letting Fate decide",
        "One hit can change your life",
        "This could be the one",
        "Locking position"
    ]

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
        // How it works popup overlay
        .overlay(
            HowItWorksPopup(isPresented: $showHowItWorks)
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
            LeaderboardView(privyManager: privyManager)
        }
        .fullScreenCover(isPresented: $showHistory) {
            HistoryView(privyManager: privyManager)
        }
        // Share card modal - new TradePnLCardView with custom backgrounds
        .fullScreenCover(isPresented: $showShareCard) {
            if let trade = gameState.currentTrade {
                let totalPNL = gameState.displayFinalPNL + gameState.displayRealizedPNL
                let pnlPercent = gameState.totalBuyAmount > 0 ? (totalPNL / gameState.totalBuyAmount) * 100 : 0
                
                // Get username for share card
                let shareUsername: String = {
                    if let username = userUsername, !username.isEmpty {
                        return username.hasPrefix("@") ? username : "@\(username)"
                    }
                    if let wallet = privyManager.embeddedWalletAddress {
                        return "@" + String(wallet.prefix(6)) + "..." + String(wallet.suffix(4))
                    }
                    return "@User"
                }()
                
                TradePnLCardView(
                    asset: trade.asset,
                    direction: trade.direction.uppercased(),
                    leverage: trade.leverage,  // Already includes "x" (e.g., "20x")
                    entryPrice: gameState.entryPrice,
                    exitPrice: gameState.closePrice,
                    positionSize: gameState.totalBuyAmount,
                    pnlAmount: totalPNL,
                    pnlPercent: pnlPercent,
                    duration: gameState.closeTime.timeIntervalSince(trade.timestamp),
                    username: shareUsername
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
            // This ensures balance is displayed correctly on app start
            if privyManager.userId != nil {
                Task { @MainActor in
                    await loadBalanceImmediately()
                    
                    // Check for and restore any open positions (handles force quit/swipe away)
                    // This ensures users can see and close their positions after app restart
                    await gameState.restoreOpenPosition()
                }
            }
            
            loadUserProfile()
            
            // Load profile image and username from Supabase for clips
            Task {
                await loadUserProfileFromSupabase()
            }
            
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
                Task { @MainActor in
                    await loadBalanceImmediately()
                }
            }
        }
        .onChange(of: gameState.pendingOverlayText) { oldValue, newValue in
            // Trigger overlay when gameState sets pending overlay text (after backend confirmation)
            if let overlayText = newValue {
                showChartOverlay(text: overlayText, type: gameState.pendingOverlayType)
                // Clear the pending overlay after showing
                gameState.pendingOverlayText = nil
            }
        }
        .onDisappear {
            priceFeed.disconnect()
            NotificationCenter.default.removeObserver(self, name: Notification.Name("positionClosed"), object: nil)
        }
        // Handle app coming back from background - check for position updates
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .active && oldPhase != .active {
                // App became active - check if we need to restore a position
                // This handles cases where the app was backgrounded for a long time
                if privyManager.userId != nil && !gameState.hasActiveTrade && !gameState.isSpinning {
                    Task { @MainActor in
                        await gameState.restoreOpenPosition()
                    }
                }
            }
        }
        // REMOVED: accountNav onChange handler
        // accountNav is calculated as principal + PnL, which is incorrect for available balance
        // Balance should always come from backend's balance.available via updateBalanceFromBackend()
        // which runs every 10 seconds during active trades
    }
    
    // MARK: - Spinning View (during spin/lock phase) - Full Screen Immersive Experience
    @ViewBuilder
    private var spinningView: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Bet amount prominently displayed at top
            VStack(spacing: 4) {
                Text("STAKE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.5))
                
                Text("$\(String(format: "%.2f", gameState.betAmount))")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .white.opacity(0.3), radius: 10)
            }
            .padding(.bottom, 32)
            
            // Center content area
            VStack(spacing: 24) {
                // Live indicator
                LiveMarketIndicator(isTradeActive: false)
                
                // Slot Machine - shows spinning/locking (scaled up)
                SlotMachine(gameState: gameState)
                    .scaleEffect(1.15)
                    .padding(.vertical, 8)
                
                // Status
                statusIndicator
                    .padding(.top, 8)
            }
            .padding(.vertical, 32)
            .padding(.horizontal, 20)
            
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
                // COMBINED PNL + CHART + BALANCE (single container) - shows UNREALIZED PNL only
                // Display PNL matches real leverage from backend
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
                    },
                    balance: gameState.balance,
                    positionSize: gameState.currentPrincipal,
                    realizedPNL: gameState.displayRealizedPNL
                )
                .frame(height: 280)  // Slightly taller to accommodate footer
                .padding(.horizontal, 16)
                
                // Double / 50% Buttons (hide when closing)
                if !gameState.isClosing {
                    positionButtons(trade: trade)
                        .padding(.horizontal, 16)
                }
                
                // Cashed Out is now shown next to Position Size in balanceDisplay
            }
            
            Spacer()
            
            // Close button at bottom with outcome preview (show "Closing..." when closing, hide during reveal)
            if !gameState.isRevealing {
                ClosePositionButton(
                    isClosing: gameState.isClosing,
                    currentPNL: gameState.displayPNL,
                    currentPrincipal: gameState.currentPrincipal
                ) {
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
        // Enable Double and 50% buttons when position exists and not loading
        let canDouble = gameState.backendPositionId != nil && gameState.balance >= gameState.betAmount && !gameState.isAddingToPosition && !gameState.isSellingHalf
        let canSellHalf = gameState.backendPositionId != nil && !gameState.subPositions.isEmpty && !gameState.isAddingToPosition && !gameState.isSellingHalf
        
        HStack(spacing: 12) {
            // Hit Button (Green) - Shows green hit button image + $ amount
            Button(action: {
                HapticManager.shared.buttonPress()
                // Don't show overlay immediately - wait for backend confirmation
                gameState.doubleDown()
            }) {
                HStack(spacing: 6) {
                    if gameState.isAddingToPosition {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            .scaleEffect(0.8)
                    } else {
                        Image("green-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 20)
                    }
                    
                    Text("$\(String(format: "%.2f", gameState.betAmount))")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.black)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5)) // Always green
                        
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
                    }
                )
                .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 12, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.25), radius: 6, x: 0, y: 3)
                .opacity(canDouble ? 1.0 : 0.6) // Slightly dimmed when disabled
            }
            .disabled(!canDouble)
            
            // 50% Button (Red) - Shows red hit button image + "50%" text
            Button(action: {
                HapticManager.shared.buttonPress()
                // Don't show overlay immediately - wait for backend confirmation
                _ = gameState.sellHalf()
            }) {
                HStack(spacing: 6) {
                    if gameState.isSellingHalf {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.8)
                    } else {
                        Image("red-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 20)
                    }
                    
                    Text("50%")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 1.0, green: 0.35, blue: 0.35)) // Always red
                        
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
                    }
                )
                .shadow(color: Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.35), radius: 12, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.25), radius: 6, x: 0, y: 3)
                .opacity(canSellHalf ? 1.0 : 0.6) // Slightly dimmed when disabled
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
                        
                        HStack(spacing: 4) {
                            Text("$\(String(format: "%.2f", gameState.currentPrincipal))")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                                .contentTransition(.numericText())
                            
                            // Closed Amount (Cashed Out) - show next to Position Size
                            if gameState.displayRealizedPNL != 0 {
                                let isProfit = gameState.displayRealizedPNL >= 0
                                let color: Color = isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
                                
                                Text("• \(isProfit ? "+" : "")$\(String(format: "%.2f", gameState.displayRealizedPNL))")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundColor(color.opacity(0.8))
                            }
                        }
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
        // Get username - prefer stored username, fallback to truncated wallet
        let displayUsername: String = {
            if let username = userUsername, !username.isEmpty {
                return username
            }
            if let wallet = privyManager.embeddedWalletAddress {
                return String(wallet.prefix(6)) + "..." + String(wallet.suffix(4))
            }
            return "Hit Trader"
        }()
        
        TradeRecapView(
            trade: trade,
            finalPNL: gameState.displayFinalPNL,
            realizedPNL: gameState.displayRealizedPNL,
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
            profileImageUrl: userProfileImageUrl
        )
        // Trade recap is handled by backend - no need to save separately
    }
    
    // Trade recap is automatically handled by backend when position closes
    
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
            let totalPNL = gameState.displayFinalPNL + gameState.displayRealizedPNL
            
            let image = await ShareCardRenderer.generateShareImage(
                trade: trade,
                totalPNL: totalPNL,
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
                
                // How it works button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        showHowItWorks = true
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 12, weight: .medium))
                        Text("How it works")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(PlainButtonStyle())
                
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
        
        // Fetch balance from backend
        do {
            // Fetch balance immediately on app start
            let balanceResponse = try await BackendAPIManager.shared.fetchBalance()
            // Use available balance for display (what user can bet with)
            // Function is already @MainActor, so this update happens on main thread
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
    
    // MARK: - Load User Profile
    private func loadUserProfile() {
        guard let userId = privyManager.userId else { return }
        
        // Fetch profile from backend AND sync Supabase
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
                
                // Backend handles all profile data - no Supabase sync needed
            }
    }
    
    // MARK: - Load User Profile from Supabase (for clips)
    private func loadUserProfileFromSupabase() async {
        guard let walletAddress = privyManager.embeddedWalletAddress else { return }
        
        do {
            // Fetch profile image URL from Supabase
            let profileImages = try await SupabaseManager.shared.fetchProfileImages(walletAddresses: [walletAddress.lowercased()])
            
            await MainActor.run {
                if let imageUrl = profileImages[walletAddress.lowercased()] {
                    userProfileImageUrl = imageUrl
                    print("✅ Loaded profile image URL from Supabase for clips")
                }
            }
            
            // Also get username from backend profile if not already set
            if userUsername == nil {
                if let profile = try? await BackendAPIManager.shared.fetchProfile(),
                   let username = profile.user.username, !username.isEmpty {
                    await MainActor.run {
                        userUsername = username
                    }
                }
            }
        } catch {
            print("⚠️ Failed to load profile from Supabase: \(error)")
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
                Text(spinPhrases[spinPhraseIndex].uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.7))
            }
            .transition(.opacity)
            .onAppear {
                // Pick next phrase in rotation for this spin
                spinPhraseIndex = (spinPhraseIndex + 1) % spinPhrases.count
            }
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

// MARK: - Spin Progress Indicator (Horizontal Steps)
struct SpinProgressIndicator: View {
    let spinProgress: SlotGameState.SpinProgress
    
    // Helper to check if a step is complete based on progress
    private func isStepComplete(_ step: Int) -> Bool {
        switch step {
        case 0: // ASSET
            return spinProgress == .assetLocked || spinProgress == .leverageLocked || 
                   spinProgress == .directionLocked || spinProgress == .complete ||
                   spinProgress == .revealing || spinProgress == .assetRevealed ||
                   spinProgress == .leverageRevealed || spinProgress == .directionRevealed || spinProgress == .fullyRevealed
        case 1: // LEVERAGE
            return spinProgress == .leverageLocked || spinProgress == .directionLocked || 
                   spinProgress == .complete || spinProgress == .revealing ||
                   spinProgress == .assetRevealed || spinProgress == .leverageRevealed ||
                   spinProgress == .directionRevealed || spinProgress == .fullyRevealed
        case 2: // SIDE
            return spinProgress == .directionLocked || spinProgress == .complete ||
                   spinProgress == .revealing || spinProgress == .assetRevealed ||
                   spinProgress == .leverageRevealed || spinProgress == .directionRevealed || spinProgress == .fullyRevealed
        case 3: // LIVE
            return spinProgress == .complete || spinProgress == .revealing ||
                   spinProgress == .assetRevealed || spinProgress == .leverageRevealed ||
                   spinProgress == .directionRevealed || spinProgress == .fullyRevealed
        default:
            return false
        }
    }
    
    // Helper to check if a step is currently active
    private func isStepActive(_ step: Int) -> Bool {
        switch step {
        case 0: return spinProgress == .spinning
        case 1: return spinProgress == .assetLocked
        case 2: return spinProgress == .leverageLocked
        case 3: return spinProgress == .directionLocked
        default: return false
        }
    }
    
    private var steps: [(label: String, isComplete: Bool, isActive: Bool)] {
        return [
            ("ASSET", isStepComplete(0), isStepActive(0)),
            ("LEVERAGE", isStepComplete(1), isStepActive(1)),
            ("SIDE", isStepComplete(2), isStepActive(2)),
            ("LIVE", isStepComplete(3), isStepActive(3))
        ]
    }
    
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                // Step indicator
                HStack(spacing: 6) {
                    // Circle
                    ZStack {
                        Circle()
                            .fill(step.isComplete ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color.white.opacity(0.2))
                            .frame(width: 20, height: 20)
                        
                        if step.isComplete {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.black)
                        } else if step.isActive {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 8, height: 8)
                        }
                    }
                    .shadow(color: step.isComplete ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5) : Color.clear, radius: 6)
                    
                    // Label
                    Text(step.label)
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(step.isComplete ? .white : (step.isActive ? .white.opacity(0.8) : .white.opacity(0.4)))
                }
                
                // Connector line (not after last step)
                if index < steps.count - 1 {
                    Rectangle()
                        .fill(steps[index].isComplete ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.6) : Color.white.opacity(0.15))
                        .frame(height: 2)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 4)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black.opacity(0.3))
        )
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
    
    // Display PNL - matches real leverage from backend
    var displayPNL: Double {
        currentPNL
    }
    var displayFinalPNL: Double {
        finalPNL
    }
    var displayRealizedPNL: Double {
        realizedPNL
    }
    var displayPNLPercent: Double {
        currentPNLPercent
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
    
    // Loading states for position actions
    @Published var isAddingToPosition: Bool = false
    @Published var isSellingHalf: Bool = false
    
    // Overlay trigger (set by gameState, observed by view)
    @Published var pendingOverlayText: String? = nil
    @Published var pendingOverlayType: ChartOverlayType = .buy
    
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
        let timestamp: Date
        let asset: String
        let leverage: String  // Display leverage (e.g., "20x")
        let actualLeverage: Double  // Actual leverage from backend (e.g., 19.962...)
        let direction: String
        var backendPositionId: String? // Store backend position ID
        
        // Display leverage - shows rounded value for UI
        var displayLeverage: String {
            leverage
        }
        
        // Initialize with default timestamp (now)
        init(betAmount: Double, asset: String, leverage: String, actualLeverage: Double, direction: String, backendPositionId: String? = nil) {
            self.betAmount = betAmount
            self.timestamp = Date()
            self.asset = asset
            self.leverage = leverage
            self.actualLeverage = actualLeverage
            self.direction = direction
            self.backendPositionId = backendPositionId
        }
        
        // Initialize with custom timestamp (for restoring from backend)
        init(betAmount: Double, timestamp: Date, asset: String, leverage: String, actualLeverage: Double, direction: String, backendPositionId: String? = nil) {
            self.betAmount = betAmount
            self.timestamp = timestamp
            self.asset = asset
            self.leverage = leverage
            self.actualLeverage = actualLeverage
            self.direction = direction
            self.backendPositionId = backendPositionId
        }
    }
    
    // MARK: - Position Restoration (after force quit)
    /// Checks for open positions on backend and restores trade UI if found
    /// Called on app appear to handle force quit/swipe away scenarios
    @MainActor
    func restoreOpenPosition() async {
        // Don't restore if already have an active trade or currently spinning
        guard currentTrade == nil && !isSpinning && spinProgress == .idle else {
            print("⏭️ Skip position restore - already have active trade or spinning")
            return
        }
        
        do {
            let positionsResponse = try await backend.fetchPositions()
            
            // Check if there are any open positions
            guard let position = positionsResponse.positions.first else {
                print("✅ No open positions to restore")
                return
            }
            
            print("🔄 Restoring open position: \(position.market) \(position.side)")
            
            // Extract asset from market (remove -PERP suffix if present)
            let asset = position.market.replacingOccurrences(of: "-PERP", with: "")
            
            // Format leverage for display
            let leverageInt = Int(position.leverage)
            let leverageDisplay = "\(leverageInt)x"
            
            // Get collateral as bet amount
            let betAmount = position.collateral ?? (position.notional ?? 0) / position.leverage
            
            // Get timestamp from openedAt or use now
            let timestamp: Date
            if let openedAt = position.openedAt {
                timestamp = Date(timeIntervalSince1970: Double(openedAt) / 1000.0)
            } else {
                timestamp = Date()
            }
            
            // Create MysteryTrade from position
            var restoredTrade = MysteryTrade(
                betAmount: betAmount,
                timestamp: timestamp,
                asset: asset,
                leverage: leverageDisplay,
                actualLeverage: position.leverage,
                direction: position.side,
                backendPositionId: position.positionId
            )
            
            // Restore all trade state
            self.currentTrade = restoredTrade
            self.backendPositionId = position.positionId
            self.activeTradeId = position.positionId
            self.entryPrice = position.entryPrice
            self.currentPNL = position.unrealizedPnl
            self.currentPNLPercent = position.pnlPercent ?? 0
            self.currentPrincipal = betAmount
            self.betAmount = betAmount
            self.totalBuyAmount = betAmount
            
            // Create initial sub-position
            self.subPositions = [SubPosition(
                principal: betAmount,
                entryPrice: position.entryPrice,
                timestamp: timestamp,
                coin: asset,
                sizeMultiplier: 1.0
            )]
            
            // Set spin progress to complete (trade is active)
            withAnimation(.easeInOut(duration: 0.3)) {
                self.spinProgress = .complete
            }
            
            // Start Live Activity for restored position
            if let tradeId = position.positionId {
                LiveActivityManager.shared.startLiveActivity(
                    tradeId: tradeId,
                    asset: asset,
                    direction: position.side,
                    leverage: leverageDisplay,
                    betAmount: betAmount,
                    entryPrice: position.entryPrice
                )
            }
            
            // Start PNL update loops
            self.startPNLUpdates()
            
            print("✅ Position restored: \(asset) \(position.side) @ $\(String(format: "%.2f", position.entryPrice))")
            print("   PNL: $\(String(format: "%.2f", position.unrealizedPnl)) | Collateral: $\(String(format: "%.2f", betAmount))")
            
        } catch {
            print("⚠️ Failed to check for open positions: \(error.localizedDescription)")
        }
    }
    
    // Get live price from backend price feed
    func getLivePrice(for asset: String) -> Double {
        let price = priceFeed.getPrice(for: asset)
        // If no price available, return 0 - caller should handle this
        // Do NOT use fake fallback prices as they cause incorrect PNL calculations
        if price == 0 {
            print("⚠️ No live price for \(asset) from backend WebSocket")
        }
        return price
    }

    // Backend-only mode - all trades go through the backend API
    
    func placeBet(userId: String? = nil) {
        guard !isSpinning && !hasActiveTrade else { return }
        
        // Validate balance from backend before placing bet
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
            // Call backend to open random trade (SPIN)
            do {
                // Send collateral (betAmount) to backend
                let response = try await backend.spin(collateral: self.betAmount)
            
            // Handle both new (position) and legacy (trade) response formats
            let tradeData = response.tradeOrPosition
            if response.success, let trade = tradeData {
                // Update with real backend data
                // Market comes as "ETH-PERP" or "ETH", extract just "ETH"
                let asset = trade.market.replacingOccurrences(of: "-PERP", with: "")
                
                // Use entry price from position response if available (more accurate), otherwise use trade.price
                let entryPrice = response.position?.entryPrice ?? trade.price
                self.entryPrice = entryPrice
                
                // Use positionId if available, otherwise use asset name
                self.backendPositionId = response.position?.positionId ?? asset
                
                // Create trade with backend values
                // Store both display leverage (rounded for UI) and actual leverage (for PnL calculation)
                let leverageInt = Int(trade.userLeverage.rounded())
                var mysteryTrade = MysteryTrade(
                    betAmount: self.betAmount,
                    asset: asset,
                    leverage: "\(leverageInt)x",
                    actualLeverage: trade.userLeverage,  // Store actual leverage for accurate PnL
                    direction: trade.direction
                )
                mysteryTrade.backendPositionId = response.position?.positionId ?? asset
                self.currentTrade = mysteryTrade
                
                // Create first sub-position with backend data
                // ALWAYS use backend collateral - calculate from notional/leverage if not provided
                // This ensures PnL calculation uses the exact collateral amount from backend
                let backendCollateral: Double
                if let positionCollateral = response.position?.collateral {
                    backendCollateral = positionCollateral
                } else if let notional = response.position?.notional {
                    // Calculate collateral from notional and leverage
                    backendCollateral = notional / trade.userLeverage
                } else {
                    // Fallback to betAmount only if backend provides no position data
                    backendCollateral = self.betAmount
                    print("⚠️ No backend collateral/notional found, using betAmount as fallback")
                }
                
                let firstPosition = SubPosition(
                    principal: backendCollateral,
                    entryPrice: entryPrice,
                    timestamp: Date(),
                    coin: asset,
                    sizeMultiplier: 1.0
                )
                self.subPositions = [firstPosition]
                self.currentPrincipal = backendCollateral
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
            
            // Animation sequence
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
            
            // PnL is now calculated client-side from WebSocket prices immediately
            // No need for initial backend fetch - spin response already has entry price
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
        
        // Backend sync task - syncs every 3 seconds for accurate PNL
        // Backend's unrealizedPnl is the source of truth - keeps live PNL aligned with what will be realized
        backendPNLTask = Task {
            var retryDelay: TimeInterval = 3.0  // Sync every 3 seconds for accurate live PNL
            
            // IMMEDIATE first sync - don't wait 3 seconds
            if let trade = await MainActor.run(body: { self.currentTrade }) {
                let _ = await self.syncPositionFromBackend(trade: trade)
                print("🔄 Initial PNL sync completed")
            }
            
            while hasActiveTrade && !isClosing {
                try? await Task.sleep(for: .seconds(retryDelay))
                await MainActor.run {
                    guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { return }
                    
                    // Check circuit breaker
                    if self.backendCircuitBreakerOpen {
                        if let openTime = self.backendCircuitBreakerOpenTime,
                           Date().timeIntervalSince(openTime) < self.circuitBreakerCooldown {
                            return
                        } else {
                            self.backendCircuitBreakerOpen = false
                            self.backendCircuitBreakerOpenTime = nil
                            self.consecutiveBackendErrors = 0
                            retryDelay = 3.0
                        }
                    }
                    
                    Task {
                        let success = await self.syncPositionFromBackend(trade: trade)
                        if success {
                            retryDelay = 3.0  // Reset to 3 seconds on success
                        } else {
                            // Exponential backoff: 3s, 6s, 12s, max 15s
                            retryDelay = min(retryDelay * 2, 15.0)
                        }
                    }
                }
            }
        }
        
        // Balance update task - every 10 seconds
        balanceUpdateTask = Task {
            var retryDelay: TimeInterval = 10.0
            while hasActiveTrade && !isClosing {
                try? await Task.sleep(for: .seconds(retryDelay))
                await MainActor.run {
                    guard self.hasActiveTrade && !self.isClosing else { return }
                    
                    if self.backendCircuitBreakerOpen {
                        if let openTime = self.backendCircuitBreakerOpenTime,
                           Date().timeIntervalSince(openTime) < self.circuitBreakerCooldown {
                            return
                        } else {
                            self.backendCircuitBreakerOpen = false
                            self.backendCircuitBreakerOpenTime = nil
                            self.consecutiveBackendErrors = 0
                            retryDelay = 10.0
                        }
                    }
                    
                    Task {
                        let success = await self.updateBalanceFromBackend()
                        if success {
                            retryDelay = 10.0
                        } else {
                            retryDelay = min(retryDelay * 2, 30.0)
                        }
                    }
                }
            }
        }
        
        // UI update task - updates chart/live activity every 200ms using backend-synced PNL
        // NO local PNL calculation - backend sync (every 3s) is the only source of truth
        // This prevents local calculation from overwriting accurate backend values
        pnlUpdateTask = Task {
            while hasActiveTrade && !isClosing {
                try? await Task.sleep(for: .milliseconds(200)) // Update UI 5x per second
                await MainActor.run {
                    guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { return }
                    
                    // Get LIVE price from WebSocket (for chart display only, NOT for PNL calculation)
                    let currentPrice = self.getLivePrice(for: trade.asset)
                    
                    // Track price history for live activity widget (keep last 50 points)
                    if currentPrice > 0 {
                        self.priceHistory.append(currentPrice)
                        if self.priceHistory.count > 50 {
                            self.priceHistory.removeFirst()
                        }
                    }
                    
                    // Update Live Activity (uses currentPNL from backend sync - NOT local calculation)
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
    
    // MARK: - Calculate PNL from WebSocket Price
    // Uses WebSocket prices for instant PNL updates between backend syncs
    // Backend syncs every 3 seconds to ensure accuracy - this is just for smooth UI interpolation
    @MainActor
    private func calculatePNLFromPrice(currentPrice: Double, trade: MysteryTrade) {
        guard !subPositions.isEmpty, currentPrice > 0 else { return }
        
        // Use ACTUAL leverage from backend (not parsed from display string)
        // This ensures PnL calculation matches backend exactly
        let realLeverage = trade.actualLeverage
        
        // CRITICAL: Use currentPrincipal directly (synced from backend) - this is the collateral
        // NEVER use notional - if currentPrincipal seems wrong (too high), something is broken
        // Collateral should be small (typically $10-$100), notional is huge (thousands)
        let effectivePrincipal: Double
        if self.currentPrincipal > 0 && self.currentPrincipal < 10000 {
            // currentPrincipal looks reasonable (collateral range)
            effectivePrincipal = self.currentPrincipal
        } else if self.currentPrincipal >= 10000 {
            // currentPrincipal is suspiciously high - likely notional, not collateral
            print("🚨 CRITICAL ERROR: currentPrincipal ($\(String(format: "%.2f", self.currentPrincipal))) looks like notional, not collateral!")
            print("   This will cause massive PnL errors. Using fallback calculation.")
            // Try to calculate from subPositions, but validate it's reasonable
            let calculatedPrincipal = subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
            if calculatedPrincipal > 0 && calculatedPrincipal < 10000 {
                effectivePrincipal = calculatedPrincipal
                print("   Using calculatedPrincipal from subPositions: $\(String(format: "%.2f", calculatedPrincipal))")
            } else {
                // Last resort: estimate from betAmount (should be close to collateral)
                effectivePrincipal = self.betAmount
                print("   Using betAmount as last resort: $\(String(format: "%.2f", self.betAmount))")
            }
        } else {
            // currentPrincipal is 0 or negative - calculate from subPositions
            let calculatedPrincipal = subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
            if calculatedPrincipal > 0 && calculatedPrincipal < 10000 {
                effectivePrincipal = calculatedPrincipal
            } else {
                effectivePrincipal = self.betAmount
                print("⚠️ currentPrincipal is 0, using betAmount: $\(String(format: "%.2f", self.betAmount))")
            }
        }
        
        guard effectivePrincipal > 0 && effectivePrincipal < 10000 else {
            print("🚨 CRITICAL: effectivePrincipal ($\(String(format: "%.2f", effectivePrincipal))) is invalid!")
            print("   currentPrincipal: $\(String(format: "%.2f", self.currentPrincipal))")
            print("   betAmount: $\(String(format: "%.2f", self.betAmount))")
            print("   subPositions count: \(subPositions.count)")
            if !subPositions.isEmpty {
                print("   subPositions[0].principal: $\(String(format: "%.2f", subPositions[0].principal))")
            }
            return
        }
        
        // Calculate totalPrincipal from subPositions for weighted entry price calculation
        let totalPrincipal = subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
        guard totalPrincipal > 0 else {
            print("⚠️ calculatePNLFromPrice: totalPrincipal is 0 or negative")
            return
        }
        
        let weightedEntryPrice = subPositions.reduce(0.0) { sum, pos in
            sum + (pos.entryPrice * pos.principal * pos.sizeMultiplier)
        } / totalPrincipal
        
        // VALIDATION: Entry price must be reasonable (not 0, not stale/wrong)
        // If entry price is wildly different from current price, something is wrong
        guard weightedEntryPrice > 0 else {
            print("🚨 CRITICAL: weightedEntryPrice is 0 or negative!")
            return
        }
        
        // Calculate price change ratio - should be small (typically <10% even with leverage)
        let priceChange = (currentPrice - weightedEntryPrice) / weightedEntryPrice
        
        // SANITY CHECK: If price change is > 50%, something is likely wrong
        // (This would mean 2500%+ PNL at 50x leverage, which is unrealistic)
        if abs(priceChange) > 0.5 {
            print("🚨 SUSPICIOUS: Price change of \(String(format: "%.1f%%", priceChange * 100)) detected!")
            print("   Entry: $\(String(format: "%.2f", weightedEntryPrice))")
            print("   Current: $\(String(format: "%.2f", currentPrice))")
            print("   Asset: \(trade.asset)")
            print("   This may indicate a price feed issue - skipping PNL update")
            return
        }
        
        // Calculate PNL using weighted average entry price and real leverage
        // Formula matches backend: PnL = priceChange * leverage * collateral
        let totalPNL: Double
        
        if trade.direction == "LONG" {
            // LONG: profit when price goes up
            totalPNL = priceChange * realLeverage * effectivePrincipal
        } else {
            // SHORT: profit when price goes down (priceChange is negative)
            totalPNL = -priceChange * realLeverage * effectivePrincipal
        }
        
        // Store PNL (calculated with real leverage, matching backend)
        self.currentPNL = totalPNL
        
        // Calculate PNL percentage based on effective principal
        self.currentPNLPercent = (totalPNL / effectivePrincipal) * 100.0
    }
    
    // MARK: - Sync Position from Backend
    // Gets PNL directly from backend - no client-side calculation
    @MainActor
    private func syncPositionFromBackend(trade: MysteryTrade) async -> Bool {
        guard !isClosing, hasActiveTrade, currentTrade != nil else {
            return false
        }
        
        do {
            let positionsResponse = try await backend.fetchPositions()
            
            // Reset error counter on success
            self.consecutiveBackendErrors = 0
            self.backendCircuitBreakerOpen = false
            self.backendCircuitBreakerOpenTime = nil
            
            // Find matching position
            let asset = trade.asset
            let positionId = trade.backendPositionId ?? self.backendPositionId
            
            let matchingPosition = positionsResponse.positions.first(where: { pos in
                if let posId = positionId, let posPositionId = pos.positionId {
                    return posPositionId == posId
                }
                return pos.market == asset || pos.coin == asset || pos.market == "\(asset)-PERP"
            })
            
            if let position = matchingPosition {
                // CRITICAL: Use backend's unrealizedPnl as the source of truth for live PNL
                // This ensures consistency with history and trade recap
                self.currentPNL = position.unrealizedPnl
                
                // Calculate PNL percentage if we have collateral
                if let collateral = position.collateral, collateral > 0 {
                    self.currentPNLPercent = (position.unrealizedPnl / collateral) * 100.0
                } else if let notional = position.notional, position.leverage > 0 {
                    let calculatedCollateral = notional / position.leverage
                    if calculatedCollateral > 0 {
                        self.currentPNLPercent = (position.unrealizedPnl / calculatedCollateral) * 100.0
                    }
                }
                
                // Sync principal/collateral from backend (for fallback calculations)
                // CRITICAL: Always prefer collateral, never use notional directly
                let principal: Double
                if let collateral = position.collateral {
                    principal = collateral
                } else if let notional = position.notional, position.leverage > 0 {
                    // Calculate collateral from notional/leverage
                    principal = notional / position.leverage
                    print("⚠️ Backend didn't provide collateral, calculated from notional: $\(String(format: "%.2f", principal))")
                } else {
                    // Fallback: keep current value if backend doesn't provide data
                    principal = self.currentPrincipal
                    print("⚠️ Backend position has no collateral/notional, keeping currentPrincipal: $\(String(format: "%.2f", principal))")
                }
                
                // CRITICAL VALIDATION: Principal should be collateral (small, <$1000), not notional (thousands)
                if principal >= 1000 {
                    print("🚨 CRITICAL ERROR: Calculated principal ($\(String(format: "%.2f", principal))) looks like notional, not collateral!")
                    print("   Position notional: \(position.notional != nil ? "$\(String(format: "%.2f", position.notional!))" : "nil")")
                    print("   Position leverage: \(position.leverage)x")
                    if let notional = position.notional, position.leverage > 0 {
                        let correctCollateral = notional / position.leverage
                        print("   Correct collateral should be: $\(String(format: "%.2f", correctCollateral))")
                        // Use the correctly calculated collateral
                        self.currentPrincipal = correctCollateral
                        print("   ✅ Fixed: Set currentPrincipal to correct collateral: $\(String(format: "%.2f", correctCollateral))")
                    } else {
                        // Don't update currentPrincipal if we can't calculate it correctly
                        print("   ⚠️ Cannot calculate correct collateral, keeping existing currentPrincipal: $\(String(format: "%.2f", self.currentPrincipal))")
                    }
                } else {
                    self.currentPrincipal = principal
                }
                
                // Update subPositions with correct principal and entry price from backend
                // This ensures fallback PnL calculation uses accurate values
                if !self.subPositions.isEmpty {
                    let backendEntryPrice = position.entryPrice
                    var updatedSubPositions = self.subPositions
                    // Update the first (main) position with backend values
                    if updatedSubPositions.count > 0 {
                        updatedSubPositions[0] = SubPosition(
                            principal: principal,
                            entryPrice: backendEntryPrice,
                            timestamp: updatedSubPositions[0].timestamp,
                            coin: updatedSubPositions[0].coin,
                            sizeMultiplier: updatedSubPositions[0].sizeMultiplier
                        )
                        self.subPositions = updatedSubPositions
                    }
                }
                
                self.lastBackendPNLUpdate = Date()
                print("🔄 Backend sync: Position exists | PNL: $\(String(format: "%.2f", position.unrealizedPnl)) | Collateral: $\(String(format: "%.2f", principal)) | Entry: $\(String(format: "%.2f", position.entryPrice))")
            } else {
                // Position not found - might have been closed (stop loss, liquidation)
                print("⚠️ Position not found in backend - may have been closed externally")
                // Don't auto-close here, let user handle it or WebSocket will notify
            }
            
            return true
        } catch {
            self.consecutiveBackendErrors += 1
            
            if self.consecutiveBackendErrors >= self.maxConsecutiveErrors {
                if !self.backendCircuitBreakerOpen {
                    self.backendCircuitBreakerOpen = true
                    self.backendCircuitBreakerOpenTime = Date()
                    print("🔴 Circuit breaker OPENED - Will retry in \(Int(self.circuitBreakerCooldown))s")
                }
            }
            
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
            pnl: displayPNL,
            pnlPercent: displayPNLPercent,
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
        // Close position on backend
        let positionId = self.backendPositionId ?? trade.backendPositionId
        print("🔄 Attempting to close position - positionId: \(positionId ?? "nil")")
        
        if let posId = positionId {
            do {
                print("📤 Calling backend.closePosition(positionId: \"\(posId)\")")
                let response = try await self.backend.closePosition(positionId: posId)
                
                if response.success {
                    if let closedPosition = response.closedPosition {
                        self.closePrice = closedPosition.closePrice ?? self.getLivePrice(for: trade.asset)
                        // Use backend PnL instead of client-calculated
                        if let backendPnL = closedPosition.realizedPnl {
                            self.finalPNL = backendPnL
                            print("✅ Backend position closed: \(posId) @ $\(closedPosition.closePrice ?? 0) | Backend PNL: $\(backendPnL)")
                        } else {
                            // Fallback to client-calculated if backend doesn't provide PnL
                            self.finalPNL = self.currentPNL
                            print("⚠️ Backend didn't provide PnL, using client-calculated: $\(self.currentPNL)")
                        }
                    } else if let data = response.data {
                        self.closePrice = data.price
                        // Fallback to client-calculated if no closedPosition
                        self.finalPNL = self.currentPNL
                        print("✅ Backend position closed: \(posId) @ $\(data.price) | Using client PNL: $\(self.currentPNL)")
                    } else {
                        self.closePrice = self.getLivePrice(for: trade.asset)
                        self.finalPNL = self.currentPNL
                        print("⚠️ No close data from backend, using client PNL: $\(self.currentPNL)")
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
            
            // Tasks already cancelled at start of closePosition, but ensure they're stopped
            self.pnlUpdateTask?.cancel()
            self.backendPNLTask?.cancel()
            self.balanceUpdateTask?.cancel()
            // finalPNL was already set from backend response above (or fallback to currentPNL)
            // Don't overwrite it here - backend PNL is the source of truth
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
            
            // Save trade recap to Supabase for replay/clips
            await self.saveTradeRecapToSupabase(trade: trade, userId: userId)
            
            // End Live Activity
            LiveActivityManager.shared.endLiveActivity(finalPNL: self.finalPNL)
            
            // Stay on recap screen - user will click "Spin Again" to continue
        }
    }
    
    // MARK: - Save Trade Recap to Supabase
    private func saveTradeRecapToSupabase(trade: MysteryTrade, userId: String?) async {
        guard let userId = userId else {
            print("⚠️ No userId for trade recap save")
            return
        }
        
        print("📝 Saving trade recap for userId: \(userId)")
        print("📝 Trade details: \(trade.asset) \(trade.direction) \(trade.leverage)")
        print("📝 Tick history count: \(self.finalTickHistory.count), Markers count: \(self.chartMarkers.count)")
        
        // Get username and wallet address from backend profile
        let (username, profileImageUrl) = await fetchProfileDataForRecap(userId: userId)
        
        // Parse leverage from string (e.g., "20x" -> 20)
        let leverageInt = Int(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 1
        
        do {
            let recapId = try await SupabaseManager.shared.saveTradeRecap(
                userId: userId,
                username: username,
                profileImageUrl: profileImageUrl,
                asset: trade.asset,
                direction: trade.direction,
                leverage: leverageInt,
                entryPrice: self.entryPrice,
                closePrice: self.closePrice,
                betAmount: self.totalBuyAmount,
                totalPnl: self.finalPNL + self.realizedPNL,
                finalPnl: self.finalPNL,
                realizedPnl: self.realizedPNL,
                tradeDuration: self.closeTime.timeIntervalSince(trade.timestamp),
                totalBuys: self.totalBuys,
                totalBuyAmount: self.totalBuyAmount,
                totalSells: self.totalSells,
                totalSellAmount: self.totalSellAmount,
                tickHistory: self.finalTickHistory,
                chartMarkers: self.chartMarkers,
                tradeOpenedAt: trade.timestamp,
                tradeClosedAt: self.closeTime
            )
            print("✅ Trade recap saved to Supabase! ID: \(recapId)")
        } catch {
            print("❌ Failed to save trade recap: \(error)")
            print("❌ Error details: \(String(describing: error))")
        }
    }
    
    private func fetchProfileDataForRecap(userId: String) async -> (username: String?, profileImageUrl: String?) {
        // Try to get username and wallet address from backend
        do {
            let profile = try await backend.fetchProfile()
            let username = profile.user.username
            let walletAddress = profile.user.walletAddress
            
            // Fetch profile image URL from Supabase users table
            var profileImageUrl: String? = nil
            if !walletAddress.isEmpty {
                let profileImages = try await SupabaseManager.shared.fetchProfileImages(walletAddresses: [walletAddress.lowercased()])
                profileImageUrl = profileImages[walletAddress.lowercased()]
            }
            
            return (username, profileImageUrl)
        } catch {
            print("⚠️ Failed to fetch profile data for recap: \(error)")
            return (nil, nil)
        }
    }
    
    func resetForNewSpin() {
        // Cancel any running PNL update tasks
        pnlUpdateTask?.cancel()
        backendPNLTask?.cancel()
        balanceUpdateTask?.cancel()
        // End any active Live Activity
        LiveActivityManager.shared.endLiveActivity()
        
        // Refresh balance from backend when returning to idle view
        Task { @MainActor in
            if let balanceResponse = try? await self.backend.fetchBalance() {
                self.balance = balanceResponse.balance.available
                print("💰 Balance refreshed for new spin: $\(String(format: "%.2f", balanceResponse.balance.available))")
            }
        }
        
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
        guard let trade = currentTrade, let positionId = backendPositionId else { return }
        guard balance >= betAmount else {
            tradeError = "Insufficient balance for double"
            return
        }
        
        // Set loading state
        isAddingToPosition = true
        
        // Haptic feedback immediately
        HapticManager.shared.spinStart()
        
        // Call backend to add same principal at same leverage
        Task { @MainActor in
            do {
                // Add same collateral (betAmount) to existing position
                let response = try await backend.addToPosition(positionId: positionId, collateral: self.betAmount)
                
                if response.success, let updatedPosition = response.position {
                    // Show overlay after confirmation
                    let doubleAmount = self.betAmount
                    self.pendingOverlayText = "$\(String(format: "%.2f", doubleAmount))"
                    self.pendingOverlayType = .buy
                    // Update position data from backend response
                    let asset = updatedPosition.market.replacingOccurrences(of: "-PERP", with: "")
                    
                    // Update backend position ID if it changed
                    if let newPositionId = updatedPosition.positionId {
                        self.backendPositionId = newPositionId
                    }
                    
                    // The backend returns the updated position with weighted average entry price
                    // We need to replace all sub-positions with a single one using the weighted average
                    // This ensures PNL calculation matches backend exactly
                    
                    // Get the new weighted average entry price and total collateral from backend
                    let newEntryPrice = updatedPosition.entryPrice
                    let totalCollateral = updatedPosition.collateral ?? (updatedPosition.notional ?? 0) / updatedPosition.leverage
                    
                    // Calculate how much principal was added (should be betAmount)
                    let principalAdded = self.betAmount
                    
                    // Replace all sub-positions with a single position using weighted average entry price
                    // This matches how backend calculates PNL (single position with weighted avg entry)
                    let consolidatedPosition = SubPosition(
                        principal: totalCollateral,
                        entryPrice: newEntryPrice,
                        timestamp: Date(),
                        coin: asset,
                        sizeMultiplier: 1.0
                    )
                    self.subPositions = [consolidatedPosition]
                    
                    // Update totals
                    self.currentPrincipal = totalCollateral
                    self.totalBuys += 1
                    self.totalBuyAmount += principalAdded
                    
                    // Update entry price for display
                    self.entryPrice = newEntryPrice
                    
                    // Add chart marker
                    let normalizedPNL = CGFloat(max(-1, min(1, self.currentPNL / max(self.currentPrincipal * 0.25, 1))))
                    let marker = ChartMarker(
                        type: .buy,
                        tickIndex: self.chartTickCount,
                        pnlValue: normalizedPNL
                    )
                    self.chartMarkers.append(marker)
                    
                    // Update balance from backend
                    if let balanceResponse = try? await self.backend.fetchBalance() {
                        self.balance = balanceResponse.balance.available
                    }
                    
                    print("📈 Added to position: +$\(String(format: "%.2f", principalAdded)) @ $\(String(format: "%.2f", newEntryPrice))")
                } else {
                    print("❌ Add to position failed: \(response.error ?? "Unknown error")")
                    self.tradeError = response.error ?? "Failed to add to position"
                    HapticManager.shared.positionClosed()
                }
            } catch {
                print("❌ Add to position error: \(error.localizedDescription)")
                self.tradeError = error.localizedDescription
                HapticManager.shared.positionClosed()
            }
            
            // Clear loading state
            self.isAddingToPosition = false
        }
    }
    
    func sellHalf() -> Double {
        guard let trade = currentTrade, let positionId = backendPositionId else { return 0 }
        
        // Set loading state
        isSellingHalf = true
        
        // Haptic feedback immediately
        HapticManager.shared.positionClosed()
        
        // Call backend to sell 50% of position
        Task { @MainActor in
            do {
                let response = try await backend.sellHalf(positionId: positionId)
                
                if response.success {
                    // Show overlay after confirmation
                    let totalPrincipal = self.subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
                    let halfAmount = totalPrincipal * 0.5
                    self.pendingOverlayText = "$\(String(format: "%.2f", halfAmount))"
                    self.pendingOverlayType = .sell
                    // Update position data from backend response
                    if let remainingPosition = response.remainingPosition {
                        let asset = remainingPosition.market.replacingOccurrences(of: "-PERP", with: "")
                        
                        // Update backend position ID if it changed
                        if let newPositionId = remainingPosition.positionId {
                            self.backendPositionId = newPositionId
                        }
                        
                        // Update sub-positions to reflect remaining 50%
                        // Backend has already closed 50%, so we need to reduce our sub-positions proportionally
                        let totalActivePrincipal = self.subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
                        let remainingPrincipal = totalActivePrincipal * 0.5
                        
                        // Reduce each sub-position by 50%
                        var newSubPositions: [SubPosition] = []
                        for position in self.subPositions {
                            let newMultiplier = position.sizeMultiplier * 0.5
                            let updatedPosition = SubPosition(
                                principal: position.principal,
                                entryPrice: position.entryPrice, // Entry price stays same
                                timestamp: position.timestamp,
                                coin: position.coin,
                                sizeMultiplier: newMultiplier
                            )
                            newSubPositions.append(updatedPosition)
                        }
                        self.subPositions = newSubPositions
                        self.currentPrincipal = remainingPrincipal
                        
                        // Update realized PNL from closed portion
                        if let closedPortion = response.closedPortion {
                            self.realizedPNL += closedPortion.realizedPnl
                            self.realizedPrincipal += closedPortion.releasedCollateral
                            self.totalSells += 1
                            self.totalSellAmount += closedPortion.releasedCollateral
                            
                            // Add chart marker
                            let normalizedPNL = CGFloat(max(-1, min(1, self.currentPNL / max(self.currentPrincipal * 0.25, 1))))
                            let marker = ChartMarker(
                                type: .sell,
                                tickIndex: self.chartTickCount,
                                pnlValue: normalizedPNL
                            )
                            self.chartMarkers.append(marker)
                            
                            print("📉 50% Sell: Realized $\(String(format: "%.2f", closedPortion.realizedPnl)) | Remaining principal: $\(String(format: "%.2f", remainingPrincipal))")
                        }
                        
                        // Update balance from backend
                        if let balanceResponse = try? await self.backend.fetchBalance() {
                            self.balance = balanceResponse.balance.available
                        }
                    }
                } else {
                    print("❌ Sell half failed: \(response.error ?? "Unknown error")")
                    self.tradeError = response.error ?? "Failed to sell half"
                    HapticManager.shared.positionClosed()
                }
            } catch {
                print("❌ Sell half error: \(error.localizedDescription)")
                self.tradeError = error.localizedDescription
                HapticManager.shared.positionClosed()
            }
            
            // Clear loading state
            self.isSellingHalf = false
        }
        
        // Return 0 for now - actual PNL will be updated from backend response
        return 0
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
            // Logo on left (bigger)
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 80)
            
            Spacer()
            
            // User info on right
            HStack(spacing: 16) {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(username)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("Entry: \(ShareCardRenderer.formatPrice(entryPrice)) → Close: \(ShareCardRenderer.formatPrice(closePrice))")
                        .font(.system(size: 14, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                }
                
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
            }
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
        
        // Use 75% of height for scaling (increased for more exciting/exaggerated movements)
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxScale = height * 0.75 // Use 75% of height max for more dramatic movements
        let availableHeight = maxScale / 2 // Half of maxScale above and below center
        
        // Calculate scale factor based on the maximum deviation from center
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return ZStack {
            // Fill gradient
            Path { path in
                guard ticks.count > 1 else { return }
                
                path.move(to: CGPoint(x: 0, y: height / 2))
                
                for (index, tick) in ticks.enumerated() {
                    let x = CGFloat(index) * stepX
                    // Scale dynamically to fit within container bounds, clamp to prevent overflow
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
                    // Scale dynamically to fit within container bounds, clamp to prevent overflow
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
                // Scale dynamically to fit within container bounds, clamp to prevent overflow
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
        let maxScale = height * 0.75 // Increased for more exciting movements
        let availableHeight = maxScale / 2 // Half of maxScale above and below center
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        // Calculate normalized PNL for final close position
        // Use same normalization as chart markers (betAmount * 0.25)
        let normalizedFinalPNL = CGFloat(max(-1, min(1, finalPNL / max(betAmount * 0.25, 1))))
        let finalTickIndex = tickHistory.count > 0 ? tickHistory.count - 1 : 0
        
        return ZStack {
            // Existing buy/sell markers
            ForEach(chartMarkers) { marker in
                if marker.tickIndex < tickHistory.count && marker.tickIndex >= 0 {
                    let x = CGFloat(marker.tickIndex) * stepX
                    // Scale dynamically to match chart line and fit within container bounds, clamp to prevent overflow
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
                // Clamp Y to prevent overflow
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
            Spacer()
            
            // Referral Link (centered)
            Text(referralLink)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.white.opacity(0.8))
            
            Spacer()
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