import SwiftUI
import Combine
import UIKit
import Photos

// MARK: - Milestone Confetti Particle for celebrations
struct MilestoneConfettiParticle: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var rotation: Double
    var scale: CGFloat
    var opacity: Double
    var color: Color
    var velocityX: CGFloat
    var velocityY: CGFloat
    var rotationSpeed: Double
}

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
    @EnvironmentObject var geoManager: GeoRestrictionManager
    @Environment(\.scenePhase) var scenePhase
    @StateObject private var gameState = SlotGameState()
    @StateObject private var priceFeed = PriceFeedManager.shared
    @State private var showMenu = false
    @State private var showGeoInfoAlert = false
    @State private var showReferrals = false
    @State private var showScreenshotFlash = false
    @State private var showProfile = false
    @State private var showWallet = false
    @State private var showLeaderboard = false
    @State private var showFeed = false
    @State private var showHistory = false
    @State private var showHowItWorks = false
    @State private var showSettings = false

    // Chart overlay animation states
    @State private var chartOverlayText: String? = nil
    @State private var chartOverlayType: ChartOverlayType = .buy
    
    // Share card modal
    @State private var showShareCard = false
    @State private var showLiveShareCard = false
    
    // Streak punch card
    @State private var showStreakPunchCard = false
    @StateObject private var streakManager = StreakManager.shared
    
    // Premium effects state
    @State private var triggerScreenShake = false
    @State private var screenShakeIntensity: CGFloat = 4
    @State private var showChartFlash = false
    @State private var chartFlashIsPositive = true
    @State private var lastPNLForFlash: Double = 0
    @StateObject private var motionManager = MotionManager.shared
    
    // Drawer expansion state (for global swipe control)
    @State private var isDrawerExpanded = false
    
    // Fullscreen action overlay (Double Down / Sell 50%)
    @State private var showActionOverlay = false
    @State private var actionOverlayAmount: String = ""
    @State private var actionOverlayType: ChartOverlayType = .buy
    @State private var actionOverlayScale: CGFloat = 0.3
    @State private var actionOverlayOpacity: Double = 0
    
    // Milestone overlays
    @State private var showMilestoneBanner = false
    @State private var milestoneBannerText: String = ""
    @State private var milestoneBannerPercent: Double = 0
    @State private var showConfetti = false
    @State private var confettiParticles: [MilestoneConfettiParticle] = []
    @State private var lastMilestoneHit: Int = 0  // Track which milestone was last hit
    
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
    
    // Pull to spin state
    @State private var pullOffset: CGFloat = 0
    @State private var isPulling: Bool = false
    
    // Announcement popup state
    @State private var showAnnouncement = false
    @State private var announcementMessage: String = ""
    @State private var announcementType: String = "info"  // "info", "warning", "urgent"
    @State private var pullTriggered: Bool = false
    @State private var lastHapticStep: Int = 0  // Track which haptic step we're at (0-10)
    private let pullThreshold: CGFloat = 120
    
    // Computed pull progress (0 to 1)
    private var pullProgress: CGFloat {
        min(pullOffset / pullThreshold, 1.0)
    }

    var body: some View {
        ZStack {
            // Background - always gradient with parallax
            PremiumBackground()
                .parallax(depth: 0.3, maxOffset: 15)  // Background moves subtly with device tilt
            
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
                    .padding(.bottom, AdaptiveLayout.fineScaled(16))
                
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
            
            // Pull indicator overlay (shows anywhere when pulling)
            if SettingsManager.shared.pullToSpinEnabled && isPulling {
                VStack {
                    pullProgressIndicator
                        .padding(.top, AdaptiveLayout.scaled(60))
                    Spacer()
                }
                .transition(.opacity)
            }
            
            // Chart flash overlay for price spikes
            if showChartFlash {
                FlashOverlay(isFlashing: showChartFlash, isPositive: chartFlashIsPositive, duration: 0.15)
                    .allowsHitTesting(false)
            }
            
            // Streak punch card popup (shows on first daily login)
            if showStreakPunchCard {
                StreakPunchCardView(onDismiss: {
                    showStreakPunchCard = false
                })
                .transition(.opacity)
                .zIndex(100)
            }
            
            // FULLSCREEN Action overlay (Double Down / Sell 50%) - PRO MODE ONLY
            // Default mode uses UnifiedTradeCard's built-in overlay instead
            if chartOverlayText != nil && gameState.hasActiveTrade && !gameState.isRevealing && SettingsManager.shared.proModeEnabled {
                fullscreenActionOverlay
                    .zIndex(200)
            }
        }
        .screenShake(trigger: $triggerScreenShake, intensity: screenShakeIntensity, duration: 0.3)
        // Pull to spin gesture - works ANYWHERE on screen when enabled
        .gesture(
            SettingsManager.shared.pullToSpinEnabled ?
            DragGesture(minimumDistance: 15)
                .onChanged { value in
                    // Only track downward drags
                    guard value.translation.height > 0 else { return }
                    guard !gameState.isSpinning && gameState.balance >= gameState.betAmount && !gameState.hasActiveTrade else { return }
                    
                    withAnimation(.interactiveSpring()) {
                        pullOffset = min(value.translation.height, pullThreshold * 1.5)
                        isPulling = true
                    }
                    
                    // Progressive haptics - fire at each 10% increment
                    let currentStep = Int(pullProgress * 10)
                    if currentStep > lastHapticStep && !pullTriggered {
                        lastHapticStep = currentStep
                        
                        if currentStep < 10 {
                            // Light haptic for each step up to 90%
                            HapticManager.shared.selectionChanged()
                        } else {
                            // Strong haptic at 100% - threshold reached!
                            HapticManager.shared.buttonPress()
                            pullTriggered = true
                        }
                    }
                }
                .onEnded { value in
                    // Check if pull threshold was met
                    if pullOffset >= pullThreshold && !gameState.isSpinning && gameState.balance >= gameState.betAmount {
                        // Trigger spin with seamless handoff - NO snap back!
                        HapticManager.shared.tradeComplete()
                        pullTriggered = true
                        
                        // Start the spin IMMEDIATELY - don't wait, don't animate pullOffset yet
                        // This preserves the spinning momentum from the pull preview
                        gameState.placeBet(userId: privyManager.userId)
                        
                        // Very gentle, slow fade of pull state AFTER spin has started
                        // This creates overlap where both pull and spin are active briefly
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            // Smooth, slow transition - much longer duration for fluid feel
                            withAnimation(.easeOut(duration: 0.6)) {
                                pullOffset = 0
                            }
                        }
                        
                        // Delay isPulling = false even more to maintain pull-spin overlay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            withAnimation(.easeOut(duration: 0.3)) {
                                isPulling = false
                            }
                        }
                        
                        // Reset haptic tracking after animation completes
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                            pullTriggered = false
                            lastHapticStep = 0
                        }
                    } else {
                        // Pull didn't meet threshold - spring back
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            pullOffset = 0
                            isPulling = false
                            pullTriggered = false
                            lastHapticStep = 0
                        }
                    }
                }
            : nil
        )
        // Sidebar menu overlay
        .overlay(
            SidebarMenu(
                isPresented: $showMenu,
                privyManager: privyManager,
                onProfile: { showProfile = true },
                onWallet: { showWallet = true },
                onLeaderboard: { showLeaderboard = true },
                onReferrals: { showReferrals = true },
                onFeed: { showFeed = true },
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
        .fullScreenCover(isPresented: $showWallet) {
            WalletView(privyManager: privyManager, gameState: gameState)
        }
        .fullScreenCover(isPresented: $showLeaderboard) {
            LeaderboardView(privyManager: privyManager)
        }
        // TODO: FeedView not yet implemented
        // .fullScreenCover(isPresented: $showFeed) {
        //     FeedView(privyManager: privyManager)
        // }
        .fullScreenCover(isPresented: $showHistory) {
            HistoryView(privyManager: privyManager)
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView()
        }
        .fullScreenCover(isPresented: $showReferrals) {
            ReferralsView(appState: appState)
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
            
            // Start motion tracking for parallax effects
            motionManager.start()
            
            // Check daily streak (shows punch card on first daily login)
            checkDailyStreak()
            
            // Check for server announcements
            Task {
                await checkForAnnouncements()
            }
            
            // Load balance immediately if authenticated (don't wait for profile)
            // This ensures balance is displayed correctly on app start
            if SlotGameState.demoMode {
                // In demo mode, load persisted demo balance
                gameState.loadDemoBalance()
            } else if privyManager.userId != nil {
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
                // Clear after delay to allow pro mode chart to react
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                // Clear the pending overlay after showing
                gameState.pendingOverlayText = nil
                }
            }
        }
        .onDisappear {
            priceFeed.disconnect()
            motionManager.stop()
            NotificationCenter.default.removeObserver(self, name: Notification.Name("positionClosed"), object: nil)
        }
        // Server announcement popup
        .alert(announcementType == "urgent" ? "⚠️ Important" : (announcementType == "warning" ? "Notice" : "Announcement"),
               isPresented: $showAnnouncement) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(announcementMessage)
        }
        // Screen shake on trade close (reveal phase)
        .onChange(of: gameState.spinProgress) { oldValue, newValue in
            // Trigger screen shake when revealing starts (trade is closing)
            if newValue == .revealing && oldValue == .complete {
                // Calculate shake intensity based on PNL percentage
                let pnlPercent = abs((gameState.displayFinalPNL / gameState.totalBuyAmount) * 100)
                if pnlPercent > 20 {
                    screenShakeIntensity = 6  // Big move
                } else if pnlPercent > 5 {
                    screenShakeIntensity = 4  // Medium move
                } else {
                    screenShakeIntensity = 2  // Small move
                }
                triggerScreenShake = true
            }
        }
        // Chart flash on significant price movement
        .onChange(of: gameState.displayPNL) { oldValue, newValue in
            // Only flash during active trade
            guard gameState.hasActiveTrade && gameState.spinProgress == .complete else { return }
            
            let pnlChange = newValue - lastPNLForFlash
            let changePercent = gameState.currentPrincipal > 0 ? abs(pnlChange / gameState.currentPrincipal) * 100 : 0
            
            // Flash if PNL jumped more than 1% in one tick
            if changePercent > 1.0 {
                chartFlashIsPositive = pnlChange > 0
                showChartFlash = true
                
                // Auto-hide flash
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    showChartFlash = false
                }
            }
            
            lastPNLForFlash = newValue
            
            // Check for milestone celebrations (only for positive PNL)
            if newValue > 0 && gameState.currentPrincipal > 0 {
                let currentPercentGain = (newValue / gameState.currentPrincipal) * 100
                let pnlString = "+$\(String(format: "%.2f", newValue))"
                checkMilestones(currentPercent: currentPercentGain, pnlAmount: pnlString)
            }
        }
        // Reset milestones when trade state changes
        .onChange(of: gameState.hasActiveTrade) { oldValue, newValue in
            if newValue && !oldValue {
                // New trade starting - reset milestone tracking
                lastMilestoneHit = 0
            }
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
            
            // Center content area - NO live indicator during spin
            VStack(spacing: AdaptiveLayout.sectionSpacing) {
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
    
    // MARK: - Active Trade View (Focus Mode - Fullscreen Chart)
    @ViewBuilder
    private func activeTradeView(trade: MysteryTrade) -> some View {
        // Check reveal states for smooth transitions
        let isRevealing = gameState.spinProgress == .revealing ||
                          gameState.spinProgress == .assetRevealed ||
                          gameState.spinProgress == .leverageRevealed ||
                          gameState.spinProgress == .directionRevealed ||
                          gameState.spinProgress == .fullyRevealed
        
        let showRecap = gameState.spinProgress == .directionRevealed || 
                        gameState.spinProgress == .fullyRevealed
        
        // Calculate fade progress for smooth transition (0 = live, 1 = fully revealed)
        let revealProgress: Double = {
            switch gameState.spinProgress {
            case .revealing: return 0.2
            case .assetRevealed: return 0.4
            case .leverageRevealed: return 0.6
            case .directionRevealed, .fullyRevealed: return 1.0
            default: return 0.0
            }
        }()
        
        // PRO MODE vs DEFAULT MODE - completely different layouts
        let isProMode = SettingsManager.shared.proModeEnabled
        
        ZStack {
            // ═══════════════════════════════════════════════════════════════
            // PRO MODE: Fullscreen chart + Floating PNL + Swipe drawer
            // ═══════════════════════════════════════════════════════════════
            if isProMode {
                let isClosingState = gameState.isClosing
                let showRecapContent = gameState.spinProgress == .directionRevealed ||
                                       gameState.spinProgress == .fullyRevealed
                
                // Fullscreen Chart Background (only during live trade, not recap)
                if !showRecapContent {
                    FullscreenChartBackground(
                        pnl: gameState.displayPNL,
                        betAmount: gameState.currentPrincipal,
                        tradeStartTime: trade.timestamp,
                        markers: gameState.chartMarkers,
                        onTickUpdate: { tickCount in
                            // Only update if not closing
                            if !gameState.isClosing {
                                gameState.chartTickCount = tickCount
                            }
                        },
                        onHistoryUpdate: { history in
                            // Only update if not closing - freeze history for recap
                            if !gameState.isClosing {
                                gameState.finalTickHistory = history
                            }
                        },
                        bottomInset: 180,
                        topInset: 280
                    )
                    .ignoresSafeArea()
                    .opacity(isClosingState ? 0.3 : 1.0)
                    .blur(radius: isClosingState ? 4 : 0)
                    .animation(.easeOut(duration: 0.5), value: isClosingState)
                }
                
                // Pro Mode UI Layer
                VStack(spacing: 0) {
                    SlotMachine(gameState: gameState)
                        .padding(.top, AdaptiveLayout.fineScaled(8))
                    
                    // CONTENT AREA - switches between live trade and recap
                    GeometryReader { geo in
                        ZStack(alignment: .top) {
                            // Live trade controls (fade out during closing)
                            if !showRecapContent {
                                VStack(spacing: 0) {
                                    Spacer()
                                        .frame(minHeight: 20, maxHeight: 60)
                                    
                                    // Floating PNL Display
                                    let pnlPercent = gameState.currentPrincipal > 0 ? (gameState.displayPNL / gameState.currentPrincipal) * 100 : 0
                                    FloatingPNLDisplay(
                                        pnl: gameState.displayPNL,
                                        pnlPercent: pnlPercent,
                                        elapsedTime: Date().timeIntervalSince(trade.timestamp),
                                        betAmount: gameState.currentPrincipal
                                    )
                                    .padding(.horizontal, AdaptiveLayout.horizontalPadding)
                                    
                                    Spacer()
                                    
                                    // Swipe controls
                                    let canDouble = gameState.backendPositionId != nil && gameState.balance >= gameState.betAmount && !gameState.isAddingToPosition && !gameState.isSellingHalf
                                    let canSellHalf = gameState.backendPositionId != nil && !gameState.subPositions.isEmpty && !gameState.isAddingToPosition && !gameState.isSellingHalf
                                    
                                    SwipeUpControlsDrawer(
                                        canBuyMore: canDouble,
                                        canSellHalf: canSellHalf,
                                        isAddingToPosition: gameState.isAddingToPosition,
                                        isSellingHalf: gameState.isSellingHalf,
                                        isClosing: gameState.isClosing,
                                        currentPNL: gameState.displayPNL,
                                        currentPrincipal: gameState.currentPrincipal,
                                        balance: gameState.balance,
                                        realizedPNL: gameState.realizedPNL,
                                        betAmount: gameState.betAmount,
                                        onBuyMore: { gameState.doubleDown() },
                                        onSellHalf: { _ = gameState.sellHalf() },
                                        onClose: {
                                            withAnimation(.easeOut(duration: 0.5)) {
                                                gameState.closePosition(userId: privyManager.userId)
                                            }
                                        },
                                        onShare: { showLiveShareCard = true },
                                        isExpanded: $isDrawerExpanded
                                    )
                                    .padding(.horizontal, 8)
                                }
                                .opacity(isClosingState ? 0.3 : 1.0)
                                .animation(.easeOut(duration: 0.5), value: isClosingState)
                                .allowsHitTesting(!isClosingState)
                            }
                            
                            // Recap - same as default mode
                            if showRecapContent {
                                priceRevealCard(trade: trade)
                                    .padding(.top, 8)
                                    .transition(.opacity.animation(.easeIn(duration: 0.3)))
                            }
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
            }
            // ═══════════════════════════════════════════════════════════════
            // DEFAULT MODE: Smooth transition
            // 1. User presses CLOSE → Chart and controls fade out smoothly
            // 2. Trade closes → Slots unlock (they stay in place at top)
            // 3. Recap fades in progressively underneath
            // ═══════════════════════════════════════════════════════════════
            else {
                let isClosingState = gameState.isClosing
                
                // Calculate smooth opacity for trade elements
                // Fade from 1.0 → 0.0 over closing period
                let tradeElementsOpacity: Double = {
                    if showRecap { return 0.0 }  // Fully hidden after recap shows
                    if isRevealing { return 0.0 }  // Hidden during reveal
                    if isClosingState { return 0.3 }  // Fading during close
                    return 1.0  // Fully visible during live trade
                }()
                
                // Only show recap after last slot starts unlocking
                let showRecapContent = gameState.spinProgress == .directionRevealed || 
                                       gameState.spinProgress == .fullyRevealed
                
                VStack(spacing: 0) {
                    // SLOTS - Fixed at top, never moves
                    SlotMachine(gameState: gameState)
                        .padding(.top, AdaptiveLayout.fineScaled(4))
                    
                    // CONTENT AREA - Fixed height container prevents layout jumps
                    GeometryReader { geo in
                        ZStack(alignment: .top) {
                            // Trade Card + Buttons - always in view tree, controlled by opacity
                            let pnlPercent = gameState.currentPrincipal > 0 ? (gameState.displayPNL / gameState.currentPrincipal) * 100 : 0
                            
                            VStack(spacing: 0) {
                                UnifiedTradeCard(
                                    pnl: gameState.displayPNL,
                                    pnlPercent: pnlPercent,
                                    elapsedTime: Date().timeIntervalSince(trade.timestamp),
                                    tradeStartTime: trade.timestamp,
                                    betAmount: gameState.currentPrincipal,
                                    markers: gameState.chartMarkers,
                                    balance: gameState.balance,
                                    positionSize: gameState.currentPrincipal,
                                    realizedPNL: gameState.realizedPNL,
                                    onTickUpdate: { tickCount in
                                        // Only update if not closing
                                        if !gameState.isClosing {
                                            gameState.chartTickCount = tickCount
                                        }
                                    },
                                    onHistoryUpdate: { history in
                                        // Only update if not closing - freeze history for recap
                                        if !gameState.isClosing {
                                            gameState.finalTickHistory = history
                                        }
                                    },
                                    isCelebratingMilestone: showMilestoneBanner,
                                    positionChangeType: chartOverlayText != nil ? chartOverlayType : nil,
                                    positionChangeAmount: chartOverlayText
                                )
                                .padding(.horizontal, 16)
                                .padding(.top, 24)
                                
                                Spacer(minLength: 12)
                                
                                let canDouble = gameState.backendPositionId != nil && gameState.balance >= gameState.betAmount && !gameState.isAddingToPosition && !gameState.isSellingHalf
                                let canSellHalf = gameState.backendPositionId != nil && !gameState.subPositions.isEmpty && !gameState.isAddingToPosition && !gameState.isSellingHalf
                                
                                InlineTradeControls(
                                    canBuyMore: canDouble,
                                    canSellHalf: canSellHalf,
                                    isAddingToPosition: gameState.isAddingToPosition,
                                    isSellingHalf: gameState.isSellingHalf,
                                    isClosing: gameState.isClosing,
                                    currentPNL: gameState.displayPNL,
                                    currentPrincipal: gameState.currentPrincipal,
                                    balance: gameState.balance,
                                    realizedPNL: gameState.realizedPNL,
                                    onBuyMore: { gameState.doubleDown() },
                                    onSellHalf: { _ = gameState.sellHalf() },
                                    onClose: {
                                        gameState.closePosition(userId: privyManager.userId)
                                    },
                                    onShare: { showLiveShareCard = true }
                                )
                                .padding(.horizontal, 8)
                            }
                            .opacity(tradeElementsOpacity)
                            .animation(.easeInOut(duration: 0.5), value: isClosingState)
                            .animation(.easeOut(duration: 0.3), value: isRevealing)
                            .allowsHitTesting(tradeElementsOpacity > 0.5)  // Disable interaction when fading
                            
                            // Recap - fades in after slots unlock
                            if showRecapContent {
                                priceRevealCard(trade: trade)
                                    .padding(.top, 8)
                                    .transition(.opacity.animation(.easeIn(duration: 0.3)))
                            }
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
            }
            
            // LAYER 3: Confetti (for big milestones)
            if showConfetti {
                confettiOverlayView
            }
            
            // LAYER 5: Milestone banner
            if showMilestoneBanner {
                milestoneBannerView
            }
        }
        .contentShape(Rectangle())  // Make entire area interactive
        .highPriorityGesture(
            // Global swipe gesture for drawer control - HIGH PRIORITY so it works over chart
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let verticalMovement = value.translation.height
                    let horizontalMovement = abs(value.translation.width)
                    let velocity = value.predictedEndTranslation.height - value.translation.height
                    
                    // Only handle if primarily vertical (not horizontal pan on chart)
                    guard abs(verticalMovement) > horizontalMovement * 0.8 else { return }
                    
                    // Swipe up = expand drawer (negative Y)
                    if verticalMovement < -50 || velocity < -200 {
                        withAnimation(.interpolatingSpring(stiffness: 500, damping: 35)) {
                            isDrawerExpanded = true
                        }
                        HapticManager.shared.impact(style: .medium, intensity: 0.7)
                    }
                    // Swipe down = collapse drawer (positive Y)
                    else if verticalMovement > 50 || velocity > 200 {
                        withAnimation(.interpolatingSpring(stiffness: 500, damping: 35)) {
                            isDrawerExpanded = false
                        }
                        HapticManager.shared.selectionChanged()
                    }
                }
        )
        .animation(.interpolatingSpring(stiffness: 350, damping: 30), value: gameState.spinProgress)
    }
    
    // MARK: - Focus Mode Footer Info
    private var focusModeFooterInfo: some View {
        HStack(spacing: 16) {
            // Balance
            HStack(spacing: 6) {
                Image(systemName: "dollarsign.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.4))
                
                Text("$\(String(format: "%.2f", gameState.balance))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.8))
            }
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(width: 1, height: 16)
            
            // Position
            HStack(spacing: 6) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.7))
                
                Text("$\(String(format: "%.2f", gameState.currentPrincipal))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                
                // Realized PNL if any
                if gameState.displayRealizedPNL != 0 {
                    let isProfit = gameState.displayRealizedPNL >= 0
                    let color: Color = isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
                    
                    Text("• \(isProfit ? "+" : "")$\(String(format: "%.2f", gameState.displayRealizedPNL))")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(color.opacity(0.7))
                }
            }
        }
        .frame(maxWidth: .infinity)  // Allow full width for centering
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black.opacity(0.5))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }
    
    // MARK: - Fullscreen Action Overlay (Double Down / Sell 50%)
    // Covers ENTIRE screen including header - used for both pro and default modes
    private var fullscreenActionOverlay: some View {
        let overlayColor = chartOverlayType == .buy ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        
        return ZStack {
            // Semi-transparent backdrop - covers ENTIRE screen
            Color.black.opacity(0.4)
                .ignoresSafeArea()
            
            // Action overlay card - centered
            VStack(spacing: 12) {
                // Action label
                Text(chartOverlayType == .buy ? "DOUBLED" : "SOLD 50%")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .tracking(3)
                    .foregroundColor(.white.opacity(0.9))
                
                // Amount with icon
                HStack(spacing: 12) {
                    Image(chartOverlayType == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 36, height: 36)
                    
                    Text(chartOverlayText ?? "")
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 28)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(overlayColor.opacity(0.25))
                    .background(
                        RoundedRectangle(cornerRadius: 24)
                            .fill(.ultraThinMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(overlayColor.opacity(0.8), lineWidth: 2)
                    )
            )
            .shadow(color: overlayColor.opacity(0.6), radius: 30)
            .scaleEffect(actionOverlayScale)
            .opacity(actionOverlayOpacity)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
        .onAppear {
            // Animate in
            withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                actionOverlayScale = 1.0
                actionOverlayOpacity = 1.0
            }
            // Auto-hide after delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                withAnimation(.easeOut(duration: 0.3)) {
                    actionOverlayOpacity = 0
                    actionOverlayScale = 0.9
                }
            }
        }
    }
    
    // MARK: - Milestone Banner (REMOVED - using P&L glow burst instead)
    private var milestoneBannerView: some View {
        EmptyView() // Removed - the P&L number celebrates itself now
    }
    
    // Legacy banner view structure kept for reference but not used
    private var _legacyMilestoneBannerView: some View {
        VStack {
            HStack(spacing: 12) {
                Text("🔥")
                    .font(.system(size: 28))
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("+\(Int(milestoneBannerPercent))% MILESTONE")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white)
                    
                    Text(milestoneBannerText)
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                }
                
                Spacer()
                
                // Streak indicator
                Text("🎯")
                    .font(.system(size: 28))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.black.opacity(0.9))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.7), lineWidth: 2)
                    )
            )
            // Simplified shadow - smaller radius for better performance
            .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.3), radius: 10, y: 4)
            .padding(.horizontal, 20)
            .padding(.top, 60)
            
            Spacer()
        }
        .transition(.asymmetric(
            insertion: .move(edge: .top).combined(with: .opacity),
            removal: .opacity
        ))
    }
    
    // MARK: - Confetti Overlay (for big milestones)
    private var confettiOverlayView: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(confettiParticles) { particle in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(particle.color)
                        .frame(width: 8, height: 14)
                        .scaleEffect(particle.scale)
                        .rotationEffect(.degrees(particle.rotation))
                        .position(x: particle.x, y: particle.y)
                        .opacity(particle.opacity)
                }
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
    
    // MARK: - Trigger Action Feedback (Double Down / Sell 50%)
    // Fullscreen overlay + Haptic feedback
    private func triggerActionOverlay(amount: String, type: ChartOverlayType) {
        actionOverlayAmount = amount
        actionOverlayType = type
        chartOverlayType = type
        
        // Reset animation state for fresh animation
        actionOverlayScale = 0.5
        actionOverlayOpacity = 0
        
        // Strong haptic pattern
        if type == .buy {
            // Double down: satisfying "cha-ching" pattern
            HapticManager.shared.impact(style: .heavy, intensity: 1.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                HapticManager.shared.impact(style: .medium, intensity: 0.7)
            }
        } else {
            // Sell half: quick confirmation
            HapticManager.shared.impact(style: .medium, intensity: 0.8)
        }
        
        // Show fullscreen overlay
        chartOverlayText = amount
        
        // Clear overlay after animation completes (show 1s + hide 0.3s + buffer)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            chartOverlayText = nil
        }
    }
    
    // MARK: - Trigger Milestone Celebration
    // New: P&L glow burst + edge flash + haptic - no banner
    private func triggerMilestoneCelebration(percent: Double, pnlAmount: String) {
        milestoneBannerPercent = percent
        milestoneBannerText = pnlAmount
        
        // Haptic pattern based on milestone size
        if percent >= 100 {
            // 100%+ = Big celebration haptic
            HapticManager.shared.impact(style: .heavy, intensity: 1.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                HapticManager.shared.impact(style: .heavy, intensity: 1.0)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                HapticManager.shared.impact(style: .medium, intensity: 0.8)
            }
            // Keep confetti for really big wins
            triggerConfetti()
        } else if percent >= 50 {
            // 50%+ = Strong double tap
            HapticManager.shared.impact(style: .heavy, intensity: 0.9)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                HapticManager.shared.impact(style: .medium, intensity: 0.7)
            }
        } else if percent >= 25 {
            // 25%+ = Medium celebration
            HapticManager.shared.impact(style: .medium, intensity: 0.8)
        } else {
            // 10%+ = Soft chime feel
            HapticManager.shared.impact(style: .light, intensity: 0.6)
        }
        
        // Trigger P&L glow burst + edge flash (state passed to UnifiedTradeCard)
        showMilestoneBanner = true
        
        // Clear milestone state after brief moment
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            showMilestoneBanner = false
        }
    }
    
    // MARK: - Trigger Confetti
    private func triggerConfetti() {
        showConfetti = true
        confettiParticles = []
        
        // Generate particles
        let colors: [Color] = [
            Color(red: 0.2, green: 0.95, blue: 0.5),  // Green
            Color(red: 1.0, green: 0.84, blue: 0.0),  // Gold
            Color(red: 1.0, green: 0.6, blue: 0.2),   // Orange
            Color(red: 0.4, green: 0.8, blue: 1.0),   // Cyan
            .white
        ]
        
        let screenWidth = UIScreen.main.bounds.width
        let screenHeight = UIScreen.main.bounds.height
        
        for _ in 0..<45 {
            let particle = MilestoneConfettiParticle(
                x: CGFloat.random(in: 0...screenWidth),
                y: -20,
                rotation: Double.random(in: 0...360),
                scale: CGFloat.random(in: 0.6...1.2),
                opacity: 1.0,
                color: colors.randomElement()!,
                velocityX: CGFloat.random(in: -3...3),
                velocityY: CGFloat.random(in: 8...15),
                rotationSpeed: Double.random(in: -10...10)
            )
            confettiParticles.append(particle)
        }
        
        // Animate particles falling
        animateConfetti()
        
        // Clean up after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
            showConfetti = false
            confettiParticles = []
        }
    }
    
    // MARK: - Animate Confetti Particles
    private func animateConfetti() {
        // 45fps is plenty smooth for falling confetti, saves CPU
        Timer.scheduledTimer(withTimeInterval: 1/45, repeats: true) { timer in
            guard showConfetti else {
                timer.invalidate()
                return
            }
            
            for i in confettiParticles.indices {
                // Physics adjusted for 45fps
                confettiParticles[i].y += confettiParticles[i].velocityY
                confettiParticles[i].x += confettiParticles[i].velocityX
                confettiParticles[i].rotation += confettiParticles[i].rotationSpeed * 1.3
                confettiParticles[i].velocityY += 0.27  // Gravity (stronger at 45fps)
                confettiParticles[i].velocityX *= 0.985  // Air resistance
                
                // Fade out at bottom
                let screenHeight = UIScreen.main.bounds.height
                if confettiParticles[i].y > screenHeight * 0.7 {
                    confettiParticles[i].opacity = max(0, confettiParticles[i].opacity - 0.027)
                }
            }
        }
    }
    
    // MARK: - Check for Milestones
    private func checkMilestones(currentPercent: Double, pnlAmount: String) {
        let milestones = [10, 25, 50, 100, 200, 500]
        
        for milestone in milestones {
            if currentPercent >= Double(milestone) && lastMilestoneHit < milestone {
                lastMilestoneHit = milestone
                triggerMilestoneCelebration(percent: Double(milestone), pnlAmount: pnlAmount)
                break
            }
        }
    }
    
    // MARK: - Position Buttons (Double / 50%) - Compact inline buttons
    @ViewBuilder
    private func positionButtons(trade: MysteryTrade) -> some View {
        // Enable Double and 50% buttons when position exists and not loading
        let canDouble = gameState.backendPositionId != nil && gameState.balance >= gameState.betAmount && !gameState.isAddingToPosition && !gameState.isSellingHalf
        let canSellHalf = gameState.backendPositionId != nil && !gameState.subPositions.isEmpty && !gameState.isAddingToPosition && !gameState.isSellingHalf
        
        // Compact button row - smaller, less visually competing with chart
        HStack(spacing: 10) {
            // Hit Button (Green) - BUY MORE - Compact style
            Button(action: {
                HapticManager.shared.buttonPress()
                gameState.doubleDown()
            }) {
                HStack(spacing: 6) {
                    if gameState.isAddingToPosition {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            .scaleEffect(0.7)
                    } else {
                        Image("green-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 18)
                    }
                    
                    Text("BUY MORE")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.black)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                )
                .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 8, x: 0, y: 3)
                .opacity(canDouble ? 1.0 : 0.4)
            }
            .disabled(!canDouble)
            
            // 50% Button (Red) - Compact secondary action
            Button(action: {
                HapticManager.shared.buttonPress()
                _ = gameState.sellHalf()
            }) {
                HStack(spacing: 4) {
                    if gameState.isSellingHalf {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.6)
                    } else {
                        Image("red-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 14)
                    }
                    
                    Text("50%")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(red: 0.6, green: 0.25, blue: 0.25).opacity(0.8))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.3), lineWidth: 1)
                )
                .opacity(canSellHalf ? 1.0 : 0.4)
            }
            .disabled(!canSellHalf)
            
            Spacer()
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
        // Use new fullscreen action overlay
        triggerActionOverlay(amount: text, type: type)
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
                // Spin again with same bet amount
                let betAmount = gameState.betAmount
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    gameState.resetForNewSpin()
                }
                // Small delay then auto-spin
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    if gameState.balance >= betAmount {
                        gameState.betAmount = betAmount
                        gameState.placeBet(userId: privyManager.userId)
                    }
                }
            },
            onHome: {
                // Just go back to idle/home
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    gameState.resetForNewSpin()
                }
            },
            canSpinAgain: gameState.balance >= gameState.betAmount,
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
    
    // MARK: - Daily Streak Check
    private func checkDailyStreak() {
        // Small delay to let the UI settle before showing popup
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            // Only show if this is the first login of the day
            if streakManager.recordLogin() {
                withAnimation(.easeOut(duration: 0.3)) {
                    showStreakPunchCard = true
                }
            }
        }
    }
    
    // MARK: - Server Announcements
    private func checkForAnnouncements() async {
        do {
            let health = try await BackendAPIManager.shared.fetchHealth()
            if let announcement = health.announcement {
                await MainActor.run {
                    announcementMessage = announcement.message
                    announcementType = announcement.type
                    showAnnouncement = true
                }
                print("📢 Server announcement (\(announcement.type)): \(announcement.message)")
            }
        } catch {
            // Non-critical - just log and continue
            print("⚠️ Failed to check for announcements: \(error.localizedDescription)")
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
        let isPullToSpinEnabled = SettingsManager.shared.pullToSpinEnabled
        
        VStack(spacing: 0) {
            Spacer()
            
            // Center content area with subtle backing
            VStack(spacing: AdaptiveLayout.sectionSpacing) {
                // Slot Machine - centered, spins based on pull progress
                SlotMachine(gameState: gameState, pullProgress: isPullToSpinEnabled ? pullProgress : 0)
                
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
            .offset(y: isPullToSpinEnabled ? pullOffset * 0.3 : 0)  // Subtle parallax when pulling
            
            Spacer()
            
            // Bet controls at bottom
            if !gameState.isSpinning {
                BetControls(gameState: gameState, userId: privyManager.userId)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, AdaptiveLayout.scaled(40))
    }
    
    // MARK: - Pull Progress Indicator
    private var pullProgressIndicator: some View {
        let progress = min(pullOffset / pullThreshold, 1.0)
        let isReady = progress >= 1.0
        
        return VStack(spacing: 8) {
            // Circular progress
            ZStack {
                // Background circle
                Circle()
                    .stroke(Color.white.opacity(0.2), lineWidth: 3)
                    .frame(width: 50, height: 50)
                
                // Progress arc
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        isReady ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color.white.opacity(0.6),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .frame(width: 50, height: 50)
                    .rotationEffect(.degrees(-90))
                
                // Icon
                Image(systemName: isReady ? "checkmark" : "arrow.down")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(isReady ? Color(red: 0.2, green: 0.95, blue: 0.5) : .white.opacity(0.8))
                    .scaleEffect(isReady ? 1.2 : 1.0)
                    .animation(.spring(response: 0.2, dampingFraction: 0.6), value: isReady)
            }
            .shadow(color: isReady ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5) : .clear, radius: 10)
            
            // Text
            Text(isReady ? "Release to spin!" : "Pull down...")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(isReady ? Color(red: 0.2, green: 0.95, blue: 0.5) : .white.opacity(0.6))
        }
        .padding(.top, 20)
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
        guard let walletAddress = privyManager.embeddedWalletAddress else {
            print("⚠️ Cannot load balance: wallet address is nil")
            return
        }
        
        print("🔄 Fetching on-chain USDM balance for \(walletAddress)...")
        
        do {
            let onChainBalance = try await WalletService.shared.fetchOnChainBalance(walletAddress: walletAddress)
            gameState.balance = onChainBalance
            print("✅ On-chain USDM balance: $\(String(format: "%.2f", onChainBalance))")
        } catch {
            print("❌ Failed to load on-chain balance: \(error)")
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
                        // Profile loaded - balance comes from on-chain USDM, not backend
                        // Profile fetch is used for stats/username/positions only
                        print("✅ Profile loaded - Positions: \(BackendAPIManager.shared.positions.count)")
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
            
            // Demo mode badge (tappable to re-show info)
            if geoManager.isRestricted {
                Button(action: {
                    HapticManager.shared.lightTap()
                    showGeoInfoAlert = true
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("DEMO")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .tracking(0.5)
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [.orange, .yellow],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                }
                .sheet(isPresented: $showGeoInfoAlert) {
                    GeoRestrictionAlertView {
                        showGeoInfoAlert = false
                    }
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
                }
            }
            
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


// MARK: - Sidebar Menu
struct SidebarMenu: View {
    @Binding var isPresented: Bool
    @ObservedObject var privyManager: PrivyManager
    var onProfile: () -> Void
    var onWallet: () -> Void
    var onLeaderboard: () -> Void
    var onReferrals: () -> Void
    var onFeed: () -> Void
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
                            
                            MenuItemButton(icon: "wallet.pass.fill", title: "Wallet") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onWallet()
                                }
                            }
                            
                            MenuItemButton(icon: "trophy.fill", title: "Leaderboard") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onLeaderboard()
                                }
                            }
                            
                            MenuItemButton(icon: "person.2.fill", title: "Referrals") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onReferrals()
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