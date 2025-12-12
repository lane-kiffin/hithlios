import SwiftUI
import Combine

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
    @State private var showStats = false
    
    // Chart overlay animation states
    @State private var chartOverlayText: String? = nil
    @State private var chartOverlayType: ChartOverlayType = .buy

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
                onStats: { showStats = true },
                onDeposit: { showDeposit = true },
                onWithdraw: { showWithdraw = true },
                onLeaderboard: { showLeaderboard = true }
            )
        )
        // Full screen covers for menu items
        .fullScreenCover(isPresented: $showProfile) {
            ProfileView(privyManager: privyManager)
        }
        .fullScreenCover(isPresented: $showStats) {
            StatsView()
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
        // Screenshot to close trade
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            handleScreenshot()
        }
        // Connect to price feed and load profile on appear
        .onAppear {
            priceFeed.connect()
            loadUserProfile()
        }
        .onDisappear {
            priceFeed.disconnect()
        }
        // Sync balance when profile loads
        .onChange(of: SupabaseManager.shared.currentProfile?.balance) { newBalance in
            if let balance = newBalance {
                gameState.balance = balance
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
            // Show "CLOSING" status during reveal animation (not on final recap)
            if gameState.isRevealing && gameState.spinProgress != .directionRevealed {
                HStack {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.6))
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
            } else if !gameState.isRevealing {
                // COMBINED PNL + CHART (single container) - shows UNREALIZED PNL only
                SimpleChartView(
                    pnl: gameState.currentPNL,
                    betAmount: trade.betAmount * gameState.positionMultiplier,
                    tradeStartTime: trade.timestamp,
                    overlayText: chartOverlayText,
                    overlayType: chartOverlayType
                )
                .frame(height: 240)
                .padding(.horizontal, 16)
                
                // Double / 50% Buttons
                positionButtons(trade: trade)
                    .padding(.horizontal, 16)
                
                // Cashed Out section (realized profit)
                if gameState.realizedPNL != 0 {
                    cashedOutSection
                        .padding(.horizontal, 16)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            
            Spacer()
            
            // Close button at bottom (hide during reveal)
            if !gameState.isRevealing {
                ClosePositionButton {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                        gameState.closePosition(userId: privyManager.userId)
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
        let canDouble = gameState.balance >= trade.betAmount
        let canSellHalf = gameState.positionMultiplier > 1.0
        
        HStack(spacing: 12) {
            // Double Button (Green)
            Button(action: {
                let buyAmount = trade.betAmount
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    gameState.doubleDown()
                }
                // Show buy overlay on chart
                showChartOverlay(text: "+$\(String(format: "%.0f", buyAmount))", type: .buy)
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
            
            // 50% Button (Red when active, grey when disabled)
            Button(action: {
                var cashOutAmount: Double = 0
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    cashOutAmount = gameState.sellHalf()
                }
                // Show sell overlay on chart
                showChartOverlay(text: "-$\(String(format: "%.2f", cashOutAmount))", type: .sell)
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
        let isProfit = gameState.realizedPNL >= 0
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
            
            Text("\(isProfit ? "+" : "")$\(String(format: "%.2f", gameState.realizedPNL))")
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
        TradeRecapView(
            trade: trade,
            finalPNL: gameState.finalPNL,
            realizedPNL: gameState.realizedPNL,
            entryPrice: gameState.entryPrice,
            closePrice: gameState.closePrice,
            closeTime: gameState.closeTime,
            totalBuys: gameState.totalBuys,
            totalBuyAmount: gameState.totalBuyAmount,
            totalSells: gameState.totalSells,
            totalSellAmount: gameState.totalSellAmount,
            onShare: { shareTradeResult(trade: trade) },
            onSpinAgain: {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                    gameState.resetForNewSpin()
                }
            }
        )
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
        let isProfitable = gameState.finalPNL >= 0
        let pnlText = isProfitable ? "+$\(String(format: "%.2f", gameState.finalPNL))" : "-$\(String(format: "%.2f", abs(gameState.finalPNL)))"
        let percentText = String(format: "%.1f%%", abs((gameState.finalPNL / trade.betAmount) * 100))
        
        let shareText = """
        🎰 Hit Trade Result
        
        \(trade.asset) \(trade.leverage) \(trade.direction)
        
        \(isProfitable ? "🟢" : "🔴") \(pnlText) (\(percentText))
        
        Entry: \(formatPrice(gameState.entryPrice))
        Close: \(formatPrice(gameState.closePrice))
        
        Play at hit.app
        """
        
        let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            rootVC.present(activityVC, animated: true)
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
    
    // MARK: - Load User Profile
    private func loadUserProfile() {
        guard let userId = privyManager.userId else { return }
        
        Task {
            await SupabaseManager.shared.fetchOrCreateProfile(
                privyUserId: userId,
                walletAddress: privyManager.embeddedWalletAddress
            )
            
            // Sync balance from Supabase
            if let profile = SupabaseManager.shared.currentProfile {
                await MainActor.run {
                    // Only use Supabase balance if it's set (not first time user)
                    if profile.balance > 0 || profile.totalSpins > 0 {
                        gameState.balance = profile.balance
                    }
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
            
            // Logo + "Hit" branding
            HStack(spacing: 8) {
                Image("HitOne-Logo-White")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 24)
                
                Text("Hit")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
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
    var onStats: () -> Void
    var onDeposit: () -> Void
    var onWithdraw: () -> Void
    var onLeaderboard: () -> Void
    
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
                            Image("HitOne-Logo-White")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 32)
                            
                            // User info
                            if let walletAddress = privyManager.embeddedWalletAddress {
                                Text(walletAddress.prefix(6) + "..." + walletAddress.suffix(4))
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.5))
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
                            
                            MenuItemButton(icon: "chart.bar.fill", title: "Stats") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onStats()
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
                                    .font(.system(size: 18, weight: .medium))
                                Text("Logout")
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                                Spacer()
                            }
                            .foregroundColor(.red.opacity(0.9))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 40)
                    }
                    .frame(width: 280)
                    .background(
                        ZStack {
                            // Dark glass background
                            Color.black.opacity(0.85)
                            
                            // Subtle gradient
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.08),
                                    Color.white.opacity(0.02)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        }
                        .ignoresSafeArea()
                    )
                    .overlay(
                        // Right edge highlight
                        Rectangle()
                            .fill(Color.white.opacity(0.1))
                            .frame(width: 1)
                            .ignoresSafeArea(),
                        alignment: .trailing
                    )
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
            HapticManager.shared.selectionChanged()
            action()
        }) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 24)
                
                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.3))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isPressed ? Color.white.opacity(0.1) : Color.clear)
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

// MARK: - Game State
class SlotGameState: ObservableObject {
    @Published var balance: Double = 10000.0
    @Published var betAmount: Double = 10.0
    @Published var isSpinning = false
    @Published var spinProgress: SpinProgress = .idle
    @Published var currentTrade: MysteryTrade?
    @Published var currentPNL: Double = 0.0
    @Published var currentPNLPercent: Double = 0.0
    @Published var finalPNL: Double = 0.0 // Locked PNL when closing
    @Published var positionMultiplier: Double = 1.0 // Tracks current position size (1x, 2x, 3x, etc.)
    @Published var realizedPNL: Double = 0.0 // Profit/loss already cashed out via sells
    @Published var totalBuys: Int = 1 // Number of buys (initial + doubles)
    @Published var totalBuyAmount: Double = 0.0 // Total $ bought
    @Published var totalSells: Int = 0 // Number of sells
    @Published var totalSellAmount: Double = 0.0 // Total $ sold
    @Published var entryPrice: Double = 0.0
    @Published var closePrice: Double = 0.0
    @Published var closeTime: Date = Date() // When trade was closed
    @Published var activeTradeId: String? // ID for push notification monitoring
    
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
        let leverage: String
        let direction: String
    }
    
    // Get live price from Binance perp feed
    func getLivePrice(for asset: String) -> Double {
        let price = priceFeed.getPrice(for: asset)
        // Fallback if price feed not connected yet
        if price == 0 {
            return getFallbackPrice(for: asset)
        }
        return price
    }
    
    // Fallback prices if WebSocket not connected
    private func getFallbackPrice(for asset: String) -> Double {
        switch asset {
        case "BTC": return 97500
        case "ETH": return 3450
        case "SOL": return 185
        default: return 100
        }
    }

    func placeBet(userId: String? = nil) {
        guard !isSpinning && balance >= betAmount && !hasActiveTrade else { return }

        // Store userId for liquidation callbacks
        currentUserId = userId
        
        balance -= betAmount
        isSpinning = true
        spinProgress = .spinning
        finalPNL = 0
        
        // Initialize position tracking
        positionMultiplier = 1.0
        totalBuys = 1
        totalBuyAmount = betAmount
        totalSells = 0
        totalSellAmount = 0.0
        realizedPNL = 0.0
        
        // Haptic: Spin start
        HapticManager.shared.spinStart()
        
        // Only use assets with live price feeds (BTC, ETH, SOL)
        let assets = priceFeed.availableAssets // ["BTC", "ETH", "SOL"]
        let leverages = ["500x", "600x", "700x", "800x", "900x", "1000x"]
        let directions = ["LONG", "SHORT"]
        
        // Get random asset and its LIVE price from Binance Perps
        let selectedAsset = assets.randomElement() ?? "BTC"
        entryPrice = getLivePrice(for: selectedAsset)
        
        currentTrade = MysteryTrade(
            betAmount: betAmount,
            asset: selectedAsset,
            leverage: leverages.randomElement() ?? "10x",
            direction: directions.randomElement() ?? "LONG"
        )

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.spinProgress = .assetLocked
            }
            // Haptic: First slot locks
            HapticManager.shared.slotLock()
            
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.spinProgress = .leverageLocked
            }
            // Haptic: Second slot locks
            HapticManager.shared.slotLock()
            
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.spinProgress = .directionLocked
            }
            // Haptic: Third slot locks
            HapticManager.shared.slotLock()
            
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                self.spinProgress = .complete
                self.isSpinning = false
            }
            // Haptic: Trade complete
            HapticManager.shared.tradeComplete()
            
            // Create active trade for push notifications (this sets activeTradeId)
            await createActiveTradeForNotifications()
            
            // Start Live Activity
            if let trade = self.currentTrade, let tradeId = self.activeTradeId {
                if #available(iOS 16.1, *) {
                    LiveActivityManager.shared.startLiveActivity(
                        tradeId: tradeId,
                        asset: trade.asset,
                        direction: trade.direction,
                        leverage: trade.leverage,
                        betAmount: trade.betAmount,
                        entryPrice: self.entryPrice
                    )
                }
            }
            
            self.startPNLUpdates()
        }
    }
    
    // MARK: - Push Notifications
    private func createActiveTradeForNotifications() async {
        guard let trade = currentTrade,
              let userId = currentUserId,
              let deviceToken = NotificationManager.shared.deviceToken ?? NotificationManager.shared.getStoredDeviceToken() else {
            print("⚠️ Cannot create active trade: missing trade, userId, or device token")
            return
        }
        
        let tradeId = UUID().uuidString
        self.activeTradeId = tradeId
        let leverageInt = Int(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 500
        
        do {
            try await SupabaseManager.shared.createActiveTrade(
                tradeId: tradeId,
                userId: userId,
                deviceToken: deviceToken,
                asset: trade.asset,
                direction: trade.direction,
                leverage: leverageInt,
                entryPrice: entryPrice,
                betAmount: trade.betAmount,
                positionMultiplier: positionMultiplier
            )
        } catch {
            print("❌ Failed to create active trade: \(error.localizedDescription)")
        }
    }
    
    private func closeActiveTradeForNotifications() async {
        guard let tradeId = self.activeTradeId else { return }
        
        do {
            try await SupabaseManager.shared.closeActiveTrade(tradeId: tradeId)
            self.activeTradeId = nil
        } catch {
            print("❌ Failed to close active trade: \(error.localizedDescription)")
        }
    }
    
    private var pnlUpdateTask: Task<Void, Never>?
    
    private func startPNLUpdates() {
        pnlUpdateTask?.cancel()
        pnlUpdateTask = Task {
            while hasActiveTrade {
                try? await Task.sleep(for: .milliseconds(200)) // Update 5x per second
                await MainActor.run {
                    guard self.hasActiveTrade, let trade = self.currentTrade else { return }
                    
                    // Get LIVE price from Binance Perps WebSocket
                    let currentPrice = self.getLivePrice(for: trade.asset)
                    let leverage = Double(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 10
                    
                    // Calculate real PNL based on price movement
                    let priceChange = (currentPrice - self.entryPrice) / self.entryPrice
                    
                    // Apply position multiplier (1x normal, 2x if doubled)
                    let effectiveBet = trade.betAmount * self.positionMultiplier
                    
                    if trade.direction == "LONG" {
                        // Long: profit when price goes up
                        self.currentPNL = priceChange * leverage * effectiveBet
                    } else {
                        // Short: profit when price goes down
                        self.currentPNL = -priceChange * leverage * effectiveBet
                    }
                    
                    self.currentPNLPercent = (self.currentPNL / trade.betAmount) * 100
                    
                    // Update Live Activity
                    self.updateLiveActivity(
                        currentPrice: currentPrice,
                        elapsedTime: Date().timeIntervalSince(trade.timestamp)
                    )
                    
                    // Check for liquidation (100% loss)
                    if self.currentPNL <= -trade.betAmount {
                        self.liquidate()
                    }
                }
            }
        }
    }
    
    // MARK: - Live Activity Updates
    private func updateLiveActivity(currentPrice: Double, elapsedTime: TimeInterval) {
        guard let trade = currentTrade else { return }
        
        if #available(iOS 16.1, *) {
            LiveActivityManager.shared.updateLiveActivity(
                pnl: currentPNL,
                pnlPercent: currentPNLPercent,
                currentPrice: currentPrice,
                entryPrice: entryPrice,
                elapsedTime: elapsedTime
            )
        }
    }
    
    func closePosition(userId: String? = nil) {
        guard let trade = currentTrade else { return }
        pnlUpdateTask?.cancel()
        
        // Lock in the final PNL - no more changes
        finalPNL = currentPNL
        
        // Get the LIVE close price from Binance
        closePrice = getLivePrice(for: trade.asset)
        
        // Record close time for duration calculation
        closeTime = Date()
        
        // Calculate effective bet (accounting for double down)
        let effectiveBet = trade.betAmount * positionMultiplier
        
        spinProgress = .revealing
        
        // Haptic: Position closing
        HapticManager.shared.positionClosed()
        
        Task { @MainActor in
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
            
            // Update balance immediately (user won/lost)
            self.balance += effectiveBet + self.finalPNL
            
            // Total PNL = final unrealized + all realized from sells during trade
            let totalTradePNL = self.finalPNL + self.realizedPNL
            
            // Close active trade for push notifications
            await self.closeActiveTradeForNotifications()
            
            // End Live Activity
            if #available(iOS 16.1, *) {
                LiveActivityManager.shared.endLiveActivity(finalPNL: self.finalPNL)
            }
            
            // Record trade to Supabase for leaderboard
            if let userId = userId {
                let leverageValue = Int(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 500
                
                do {
                    try await SupabaseManager.shared.recordTrade(
                        userId: userId,
                        asset: trade.asset,
                        direction: trade.direction,
                        leverage: leverageValue,
                        entryPrice: self.entryPrice,
                        exitPrice: self.closePrice,
                        betAmount: self.totalBuyAmount, // Total amount bought during trade
                        pnl: totalTradePNL, // Total realized PNL (from sells + final close)
                        newBalance: self.balance
                    )
                } catch {
                    print("Failed to record trade to Supabase: \(error)")
                }
            }
            
            // Stay on recap screen - user will click "Spin Again" to continue
        }
    }
    
    func resetForNewSpin() {
        // End any active Live Activity
        if #available(iOS 16.1, *) {
            LiveActivityManager.shared.endLiveActivity()
        }
        
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            currentTrade = nil
            currentPNL = 0.0
            currentPNLPercent = 0.0
            finalPNL = 0.0
            realizedPNL = 0.0
            spinProgress = .idle
            positionMultiplier = 1.0
            totalBuys = 1
            totalBuyAmount = 0.0
            totalSells = 0
            totalSellAmount = 0.0
            activeTradeId = nil
        }
    }
    
    func doubleDown() {
        guard let trade = currentTrade, balance >= trade.betAmount else { return }
        
        // Deduct additional bet from balance
        balance -= trade.betAmount
        
        // Increase position size
        positionMultiplier += 1.0
        
        // Track buys
        totalBuys += 1
        totalBuyAmount += trade.betAmount
        
        // Haptic feedback
        HapticManager.shared.spinStart()
    }
    
    func sellHalf() -> Double {
        guard positionMultiplier > 1.0, let trade = currentTrade else { return 0 }
        
        // Calculate value of one position unit
        let unitPNL = currentPNL / positionMultiplier
        let unitBet = trade.betAmount
        let cashOutAmount = unitBet + unitPNL
        
        // Add one unit value back to balance
        balance += cashOutAmount
        
        // Track realized PNL (the profit/loss portion, not the principal)
        realizedPNL += unitPNL
        
        // Track sells
        totalSells += 1
        totalSellAmount += cashOutAmount
        
        // Reduce position size by 1
        positionMultiplier -= 1.0
        
        // Adjust current PNL to reflect remaining position
        currentPNL -= unitPNL
        
        // Haptic feedback
        HapticManager.shared.positionClosed()
        
        return cashOutAmount
    }
    
    func liquidate() { closePosition(userId: currentUserId) }
    
    // Store user ID for liquidation callbacks
    var currentUserId: String?
}
