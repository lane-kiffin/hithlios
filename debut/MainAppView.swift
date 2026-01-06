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

// MARK: - Main View
// PremiumBackground is now in Views/Components/PremiumBackground.swift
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
    @State private var showSettings = false

    // Chart overlay animation states
    @State private var chartOverlayText: String? = nil
    @State private var chartOverlayType: ChartOverlayType = .buy
    
    // Share card modal
    @State private var showShareCard = false
    @State private var showLiveShareCard = false
    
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
                    .padding(.top, AdaptiveLayout.fineScaled(8))
                
                if gameState.hasActiveTrade, let trade = gameState.currentTrade {
                    // ACTIVE TRADE LAYOUT (after spin complete)
                    activeTradeView(trade: trade)
                        .adaptiveFrame(maxWidth: AdaptiveLayout.maxContentWidth)
                } else if gameState.isSpinning || gameState.spinProgress != .idle {
                    // SPINNING LAYOUT (during spin)
                    spinningView
                        .adaptiveFrame(maxWidth: AdaptiveLayout.maxContentWidth)
                } else {
                    // IDLE LAYOUT (ready to spin)
                    idleView
                        .adaptiveFrame(maxWidth: AdaptiveLayout.maxContentWidth)
                }
            }
            .padding(.top, AdaptiveLayout.scaled(50))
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
                onHistory: { showHistory = true },
                onSettings: { showSettings = true }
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
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView()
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
        // Live share card modal - share unrealized PNL during active trade
        .fullScreenCover(isPresented: $showLiveShareCard) {
            if let trade = gameState.currentTrade {
                let livePNL = gameState.displayPNL
                let pnlPercent = gameState.totalBuyAmount > 0 ? (livePNL / gameState.totalBuyAmount) * 100 : 0
                let currentPrice = priceFeed.getPrice(for: trade.asset)
                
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
                    leverage: trade.leverage,
                    entryPrice: gameState.entryPrice,
                    exitPrice: currentPrice,  // Show current market price for live trades
                    positionSize: gameState.totalBuyAmount,
                    pnlAmount: livePNL,
                    pnlPercent: pnlPercent,
                    duration: Date().timeIntervalSince(trade.timestamp),
                    username: shareUsername,
                    isLive: true  // Indicate this is a live trade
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
                    let reason = positionData["reason"] as? String ?? "UNKNOWN"
                    print("⚠️ Position closed via WebSocket: \(positionId) (reason: \(reason))")
                    gameState.closePosition(userId: privyManager.userId)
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
            VStack(spacing: AdaptiveLayout.fineScaled(4)) {
                Text("STAKE")
                    .font(.system(size: AdaptiveLayout.slotTitleFontSize, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.5))
                
                Text("$\(String(format: "%.2f", gameState.betAmount))")
                    .font(.system(size: AdaptiveLayout.prominentScaled(32), weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .white.opacity(0.3), radius: 10)
            }
            .padding(.bottom, AdaptiveLayout.scaled(32))
            
            // Center content area
            VStack(spacing: AdaptiveLayout.sectionSpacing) {
                // Live indicator
                LiveMarketIndicator(isTradeActive: false)
                
                // Slot Machine - shows spinning/locking (scaled up slightly more on iPad)
                SlotMachine(gameState: gameState)
                    .scaleEffect(DeviceIdiom.isIPad ? 1.1 : 1.15)
                    .padding(.vertical, AdaptiveLayout.fineScaled(8))
                
                // Status
                statusIndicator
                    .padding(.top, AdaptiveLayout.fineScaled(8))
            }
            .padding(.vertical, AdaptiveLayout.scaled(32))
            .adaptivePadding()
            
            Spacer()
            Spacer()
        }
    }
    
    // MARK: - Active Trade View
    @ViewBuilder
    private func activeTradeView(trade: MysteryTrade) -> some View {
        VStack(spacing: AdaptiveLayout.sectionSpacing) {
            // Show "CLOSING" status when closing (before reveal starts)
            if gameState.isClosing && !gameState.isRevealing {
                HStack {
                    HStack(spacing: AdaptiveLayout.fineScaled(8)) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(DeviceIdiom.isIPad ? 0.9 : 0.7)
                        Text("CLOSING")
                            .font(.system(size: AdaptiveLayout.captionTextSize, weight: .black, design: .rounded))
                            .tracking(1)
                            .foregroundColor(.white.opacity(0.6))
                    }
                    Spacer()
                }
                .adaptivePadding()
            }
            
            // 1. SLOTS ON TOP
            SlotMachine(gameState: gameState)
                .padding(.top, AdaptiveLayout.scaled(40))
            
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
                .frame(height: AdaptiveLayout.chartHeight)
                .frame(maxWidth: AdaptiveLayout.maxChartWidth)
                .padding(.horizontal, AdaptiveLayout.sectionSpacing)
                
                // Double / 50% Buttons (hide when closing)
                if !gameState.isClosing {
                    positionButtons(trade: trade)
                        .padding(.horizontal, AdaptiveLayout.sectionSpacing)
                        .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
                }
                
                // Cashed Out is now shown next to Position Size in balanceDisplay
            }
            
            Spacer()
            
            // Close button at bottom with outcome preview (show "Closing..." when closing, hide during reveal)
            if !gameState.isRevealing {
                HStack(alignment: .top, spacing: AdaptiveLayout.standardSpacing) {
                    // Close button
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
                    
                    // Share button (right side)
                    Button(action: {
                        HapticManager.shared.buttonPress()
                        showLiveShareCard = true
                    }) {
                        let buttonSize = AdaptiveLayout.scaled(58)
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: AdaptiveLayout.headerTitleSize, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: buttonSize, height: buttonSize)
                            .background(
                                ZStack {
                                    RoundedRectangle(cornerRadius: AdaptiveLayout.buttonCornerRadius)
                                        .fill(Color.black.opacity(0.35))
                                        .background(
                                            RoundedRectangle(cornerRadius: AdaptiveLayout.buttonCornerRadius)
                                                .fill(.ultraThinMaterial)
                                                .opacity(0.5)
                                        )
                                    RoundedRectangle(cornerRadius: AdaptiveLayout.buttonCornerRadius)
                                        .stroke(Color.white.opacity(0.3), lineWidth: 1.5)
                                }
                            )
                    }
                    .disabled(gameState.isClosing)
                    .opacity(gameState.isClosing ? 0.5 : 1)
                }
                .adaptivePadding()
                .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, AdaptiveLayout.scaled(40))
    }
    
    // MARK: - Position Buttons (Double / 50%)
    @ViewBuilder
    private func positionButtons(trade: MysteryTrade) -> some View {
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
    private func priceRevealCard(trade: MysteryTrade) -> some View {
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
    
    private func shareTradeResult(trade: MysteryTrade) {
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
            VStack(spacing: AdaptiveLayout.sectionSpacing) {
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
                    HStack(spacing: AdaptiveLayout.fineScaled(6)) {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: AdaptiveLayout.captionTextSize + 1, weight: .medium))
                        Text("How it works")
                            .font(.system(size: AdaptiveLayout.captionTextSize + 1, weight: .medium, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(PlainButtonStyle())
                
                // Status
                statusIndicator
            }
            .padding(.vertical, AdaptiveLayout.cardPadding)
            .padding(.horizontal, AdaptiveLayout.sectionSpacing)
            .background(
                // Subtle dark frosted panel for visibility
                RoundedRectangle(cornerRadius: AdaptiveLayout.cardCornerRadius + 8)
                    .fill(Color.black.opacity(0.25))
                    .background(
                        RoundedRectangle(cornerRadius: AdaptiveLayout.cardCornerRadius + 8)
                            .fill(.ultraThinMaterial)
                            .opacity(0.3)
                    )
                    .padding(.horizontal, AdaptiveLayout.fineScaled(8))
            )
            .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
            
            Spacer()
            
            // Bet controls at bottom
            if !gameState.isSpinning {
                BetControls(gameState: gameState, userId: privyManager.userId)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, AdaptiveLayout.scaled(40))
    }
    
    // MARK: - Screenshot Handler
    private func handleScreenshot() {
        // Check if screenshot to close is enabled in settings
        guard SettingsManager.shared.screenshotToCloseEnabled else { return }
        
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
        let buttonSize = AdaptiveLayout.buttonHeight
        
        return HStack {
            // Menu button
            Button(action: { 
                HapticManager.shared.buttonPress()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    showMenu = true 
                }
            }) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: AdaptiveLayout.headerTitleSize + 2, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
            }
            .frame(width: buttonSize, height: buttonSize)
            
            Spacer()
            
            // Logo branding
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: AdaptiveLayout.scaled(24))
            .padding(.horizontal, AdaptiveLayout.sectionSpacing)
            .padding(.vertical, AdaptiveLayout.fineScaled(10))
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
        .adaptivePadding()
    }
    
    // MARK: - Status
    @ViewBuilder
    private var statusIndicator: some View {
        if gameState.isSpinning {
            HStack(spacing: AdaptiveLayout.fineScaled(8)) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(DeviceIdiom.isIPad ? 0.9 : 0.7)
                Text(spinPhrases[spinPhraseIndex].uppercased())
                    .font(.system(size: AdaptiveLayout.captionTextSize, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.7))
            }
            .transition(.opacity)
            .onAppear {
                // Pick next phrase in rotation for this spin
                spinPhraseIndex = (spinPhraseIndex + 1) % spinPhrases.count
            }
        } else if gameState.isRevealing {
            HStack(spacing: AdaptiveLayout.fineScaled(8)) {
                Image(systemName: "sparkles")
                    .font(.system(size: AdaptiveLayout.captionTextSize + 1))
                Text("REVEALING")
                    .font(.system(size: AdaptiveLayout.captionTextSize, weight: .bold, design: .rounded))
                    .tracking(1)
            }
            .foregroundColor(.white.opacity(0.8))
            .transition(.opacity)
        }
    }
}

// MARK: - Spin Progress Indicator (Horizontal Steps)
struct SpinProgressIndicator: View {
    let spinProgress: SpinProgress
    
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
    var onSettings: () -> Void
    
    // Sidebar width - slightly wider on iPad but not too wide
    private var sidebarWidth: CGFloat {
        DeviceIdiom.isIPad ? 340 : 280
    }
    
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
                        VStack(alignment: .leading, spacing: AdaptiveLayout.fineScaled(8)) {
                            // Logo
                            Image("logo1")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: AdaptiveLayout.scaled(32))
                            
                            // User info with copy button
                            if let walletAddress = privyManager.embeddedWalletAddress {
                                Button(action: {
                                    UIPasteboard.general.string = walletAddress
                                    HapticManager.shared.selectionChanged()
                                }) {
                                    HStack(spacing: AdaptiveLayout.fineScaled(6)) {
                                        Text(walletAddress.prefix(6) + "..." + walletAddress.suffix(4))
                                            .font(.system(size: AdaptiveLayout.captionTextSize + 2, weight: .semibold, design: .monospaced))
                                            .foregroundColor(.white.opacity(0.7))
                                        
                                        Image(systemName: "doc.on.doc")
                                            .font(.system(size: AdaptiveLayout.captionTextSize, weight: .medium))
                                            .foregroundColor(.white.opacity(0.5))
                                    }
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(.horizontal, AdaptiveLayout.cardPadding)
                        .padding(.top, AdaptiveLayout.scaled(70))
                        .padding(.bottom, AdaptiveLayout.scaled(32))
                        
                        // Menu items
                        VStack(spacing: AdaptiveLayout.fineScaled(4)) {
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
                        .padding(.horizontal, AdaptiveLayout.standardSpacing)
                        
                        Spacer()
                        
                        // Bottom row: Logout on left, Settings gear on right
                        HStack {
                            // Logout button (left)
                            Button(action: {
                                HapticManager.shared.buttonPress()
                                privyManager.logout()
                                closeMenu()
                            }) {
                                HStack(spacing: AdaptiveLayout.fineScaled(8)) {
                                    Image(systemName: "rectangle.portrait.and.arrow.right")
                                        .font(.system(size: AdaptiveLayout.headerTitleSize, weight: .semibold))
                                    Text("Logout")
                                        .font(.system(size: AdaptiveLayout.bodyTextSize + 1, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(.red)
                            }
                            
                            Spacer()
                            
                            // Settings gear (right)
                            Button(action: {
                                HapticManager.shared.buttonPress()
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onSettings()
                                }
                            }) {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: AdaptiveLayout.headerTitleSize + 4, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                        .padding(.horizontal, AdaptiveLayout.cardPadding)
                        .padding(.bottom, AdaptiveLayout.scaled(40))
                    }
                    .frame(width: sidebarWidth)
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

// MARK: - Share Card Modal
// ShareCardRenderer, ShareTradeCard, and ShareChip are now in Views/ShareCard/ShareCardViews.swift
struct ShareCardModal: View {
    let trade: MysteryTrade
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