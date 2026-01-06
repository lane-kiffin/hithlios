import SwiftUI

// Overlay type enum (must match MainAppView)
enum ChartOverlayType {
    case buy, sell
    var color: Color {
        switch self {
        case .buy: return Color(red: 0.2, green: 0.95, blue: 0.5)
        case .sell: return Color(red: 1.0, green: 0.35, blue: 0.35)
        }
    }
}

// Chart marker for buy/sell events
struct ChartMarker: Identifiable {
    let id = UUID()
    let type: ChartOverlayType  // .buy or .sell
    let tickIndex: Int          // Position in tick history
    let pnlValue: CGFloat       // PNL value at time of marker (for Y position)
}

// Combined PNL + Chart view - single container
struct SimpleChartView: View {
    let pnl: Double
    let betAmount: Double
    let tradeStartTime: Date
    var overlayText: String? = nil
    var overlayType: ChartOverlayType = .buy
    var markers: [ChartMarker] = []  // Buy/Sell markers to display
    var onTickUpdate: ((Int) -> Void)? = nil  // Callback with current tick count
    var onHistoryUpdate: (([CGFloat]) -> Void)? = nil  // Callback with tick history for share card
    
    // Balance & Position info (integrated into chart card)
    var balance: Double = 0
    var positionSize: Double = 0
    var realizedPNL: Double = 0
    
    // Adaptive sizing helpers
    private var pnlFontSize: CGFloat { AdaptiveLayout.pnlFontSize }
    private var percentFontSize: CGFloat { AdaptiveLayout.pnlPercentFontSize }
    private var cornerRadius: CGFloat { AdaptiveLayout.cardCornerRadius }
    
    @State private var glowIntensity: CGFloat = 0.5
    @State private var tickHistory: [CGFloat] = []
    @State private var opacity: Double = 0
    @State private var lastPNL: CGFloat = 0
    @State private var microNoise: CGFloat = 0
    @State private var noiseVelocity: CGFloat = 0
    @State private var elapsedTime: TimeInterval = 0
    @State private var displayPNL: Double = 0
    @State private var overlayScale: CGFloat = 0.5
    @State private var overlayOpacity: Double = 0
    @State private var previousTick: CGFloat = 0
    
    // Micro PNL fluctuation between price updates
    @State private var displayedPNL: Double = 0
    @State private var pnlNoisePhase: Double = 0
    @State private var pnlNoiseVelocity: Double = 0
    @State private var lastRealPNL: Double = 0
    
    // Milestone celebration
    @State private var milestoneText: String? = nil
    @State private var milestoneEmoji: String = "🔥"
    @State private var milestoneScale: CGFloat = 0.5
    @State private var milestoneOpacity: Double = 0
    @State private var milestoneYOffset: CGFloat = 0
    @State private var crossedMilestones: Set<Int> = []
    @State private var showConfetti: Bool = false
    @State private var confettiParticles: [ConfettiParticle] = []
    
    // Show entire trade history (no limit)
    private let minTicksForDisplay = 30 // Minimum points before we start compressing
    private var isProfitable: Bool { pnl >= 0 }
    private var accentColor: Color { isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    
    // Milestones to celebrate
    private let milestones: [(percent: Int, emoji: String, text: String)] = [
        (25, "💫", "+25%"),
        (50, "🔥", "+50%"),
        (75, "⚡️", "+75%"),
        (100, "💰", "2X!"),
        (150, "🚀", "+150%"),
        (200, "💎", "3X!"),
        (300, "👑", "4X!")
    ]
    
    private var pnlPercent: Double { (pnl / betAmount) * 100 }
    
    private var formattedTime: String {
        let minutes = Int(elapsedTime) / 60
        let seconds = Int(elapsedTime) % 60
        let tenths = Int((elapsedTime.truncatingRemainder(dividingBy: 1)) * 10)
        if minutes > 0 {
            return String(format: "%d:%02d.%d", minutes, seconds, tenths)
        } else {
            return String(format: "%d.%ds", seconds, tenths)
        }
    }
    
    var body: some View {
        TimelineView(.animation(minimumInterval: 1/60)) { timeline in
            ZStack {
                // Ambient glow (behind container)
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(accentColor)
                    .blur(radius: 30)
                    .opacity(glowIntensity * 0.25)
                    .scaleEffect(1.03)
                
                // Dark glass background with premium shadows
                ZStack {
                    // Base dark fill
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color.black.opacity(0.5))
                    
                    // Frosted glass layer
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.ultraThinMaterial)
                        .opacity(0.25)
                    
                    // Inner top highlight (light catch)
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(0.06), location: 0),
                                    .init(color: Color.clear, location: 0.3)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    
                    // Inner accent glow
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            RadialGradient(
                                colors: [
                                    accentColor.opacity(glowIntensity * 0.1),
                                    Color.clear
                                ],
                                center: .top,
                                startRadius: 0,
                                endRadius: 200
                            )
                        )
                }
                .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
                .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 8)
                .shadow(color: accentColor.opacity(glowIntensity * 0.2), radius: 20, x: 0, y: 4)
                
                VStack(spacing: 0) {
                    // Top section: PNL Display (shows UNREALIZED PNL)
                    pnlSection
                    
                    // Divider
                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                        .frame(height: 1)
                        .padding(.horizontal, 16)
                    
                    // Middle section: Chart
                    chartSection
                        .onChange(of: timeline.date) {
                            updateTick()
                        }
                    
                    // Bottom section: Balance & Position (if provided)
                    if balance > 0 || positionSize > 0 {
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 1)
                            .padding(.horizontal, 16)
                        
                        balancePositionFooter
                    }
                }
                
                // Buy/Sell Overlay Animation
                if overlayText != nil {
                    tradeOverlay
                }
                
                // Milestone Celebration Overlay
                if milestoneText != nil {
                    milestoneOverlay
                }
                
                // Confetti Particles
                if showConfetti {
                    confettiView
                }
            }
        }
        .opacity(opacity)
        .onAppear {
            startAnimations()
            displayPNL = pnl
            withAnimation(.easeIn(duration: 0.3)) {
                opacity = 1
            }
        }
        .onChange(of: pnl) { oldValue, newValue in
            withAnimation(.interpolatingSpring(stiffness: 80, damping: 12)) {
                displayPNL = newValue
            }
            checkMilestones(newPNLPercent: (newValue / betAmount) * 100)
        }
        .onChange(of: overlayText) { oldValue, newValue in
            if newValue != nil {
                // Animate overlay in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    overlayScale = 1.0
                    overlayOpacity = 1.0
                }
                // Animate overlay out after delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    withAnimation(.easeOut(duration: 0.3)) {
                        overlayScale = 1.2
                        overlayOpacity = 0
                    }
                }
            } else {
                overlayScale = 0.5
                overlayOpacity = 0
            }
        }
    }
    
    // MARK: - Trade Overlay (Buy/Sell animation)
    private var tradeOverlay: some View {
        ZStack {
            // Blur backdrop
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.4))
                .blur(radius: 10)
            
            // Overlay content
            VStack(spacing: 8) {
                // Icon
                Image(systemName: overlayType == .buy ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(overlayType.color)
                
                // Action text
                Text(overlayType == .buy ? "BUYING" : "SOLD")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.7))
                
                // Amount
                if let text = overlayText {
                    Text(text)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(overlayType.color)
                }
            }
            .scaleEffect(overlayScale)
            .opacity(overlayOpacity)
        }
    }
    
    // MARK: - Milestone Celebration Overlay
    private var milestoneOverlay: some View {
        VStack(spacing: 4) {
            Text(milestoneEmoji)
                .font(.system(size: 48))
            
            if let text = milestoneText {
                Text(text)
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.85, blue: 0.3))
                    .shadow(color: Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.8), radius: 12)
            }
        }
        .scaleEffect(milestoneScale)
        .opacity(milestoneOpacity)
        .offset(y: milestoneYOffset)
    }
    
    // MARK: - Confetti View
    private var confettiView: some View {
        GeometryReader { geo in
            ForEach(confettiParticles) { particle in
                Circle()
                    .fill(particle.color)
                    .frame(width: particle.size, height: particle.size)
                    .position(x: particle.x, y: particle.y)
                    .opacity(particle.opacity)
                    .blur(radius: particle.size > 6 ? 0 : 0.5)
            }
        }
        .allowsHitTesting(false)
    }
    
    // MARK: - Milestone Checking
    private func checkMilestones(newPNLPercent: Double) {
        guard newPNLPercent > 0 else { return }
        
        for milestone in milestones {
            let milestonePercent = milestone.percent
            
            // Check if we crossed this milestone and haven't celebrated it yet
            if Int(newPNLPercent) >= milestonePercent && !crossedMilestones.contains(milestonePercent) {
                crossedMilestones.insert(milestonePercent)
                triggerMilestoneCelebration(emoji: milestone.emoji, text: milestone.text)
                break // Only trigger one milestone at a time
            }
        }
    }
    
    // MARK: - Trigger Milestone Celebration
    private func triggerMilestoneCelebration(emoji: String, text: String) {
        milestoneEmoji = emoji
        milestoneText = text
        milestoneYOffset = 0
        
        // Haptic feedback
        HapticManager.shared.tradeComplete()
        
        // Spawn confetti
        spawnConfetti()
        
        // Animate in with bounce
        withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
            milestoneScale = 1.2
            milestoneOpacity = 1.0
        }
        
        // Settle to normal size
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                milestoneScale = 1.0
            }
        }
        
        // Float up and fade out
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            withAnimation(.easeOut(duration: 0.8)) {
                milestoneOpacity = 0
                milestoneYOffset = -50
                milestoneScale = 0.8
            }
        }
        
        // Clear milestone text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            milestoneText = nil
            showConfetti = false
            confettiParticles.removeAll()
        }
    }
    
    // MARK: - Confetti Spawning
    private func spawnConfetti() {
        showConfetti = true
        confettiParticles.removeAll()
        
        let colors: [Color] = [
            Color(red: 1.0, green: 0.85, blue: 0.3), // Gold
            Color(red: 0.2, green: 0.95, blue: 0.5), // Green
            Color(red: 1.0, green: 0.4, blue: 0.4),  // Red
            Color(red: 0.4, green: 0.8, blue: 1.0),  // Blue
            Color.white
        ]
        
        // Create initial particles at center
        for i in 0..<20 {
            let particle = ConfettiParticle(
                id: i,
                x: 180 + CGFloat.random(in: -20...20),
                y: 120,
                size: CGFloat.random(in: 4...10),
                color: colors.randomElement() ?? .white,
                opacity: 1.0,
                velocityX: CGFloat.random(in: -8...8),
                velocityY: CGFloat.random(in: (-12)...(-4))
            )
            confettiParticles.append(particle)
        }
        
        // Animate particles outward
        animateConfetti()
    }
    
    // MARK: - Confetti Animation Loop
    private func animateConfetti() {
        // Run animation for ~1.5 seconds
        var frameCount = 0
        let maxFrames = 90 // ~1.5s at 60fps
        
        Timer.scheduledTimer(withTimeInterval: 1/60, repeats: true) { timer in
            frameCount += 1
            
            if frameCount >= maxFrames || confettiParticles.isEmpty {
                timer.invalidate()
                return
            }
            
            for i in 0..<confettiParticles.count {
                // Apply physics
                confettiParticles[i].x += confettiParticles[i].velocityX
                confettiParticles[i].y += confettiParticles[i].velocityY
                confettiParticles[i].velocityY += 0.3 // Gravity
                confettiParticles[i].velocityX *= 0.98 // Air resistance
                confettiParticles[i].opacity -= 0.015 // Fade out
            }
        }
    }
    
    // Dynamic color based on displayed PNL (with fluctuation)
    private var liveAccentColor: Color {
        displayedPNL >= 0 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    // MARK: - PNL Section (Unrealized/Live PNL) - DOMINANT DESIGN
    private var pnlSection: some View {
        VStack(spacing: AdaptiveLayout.standardSpacing) {
            // Top row: Status and Timer
            HStack {
                // Left: Status
                HStack(spacing: AdaptiveLayout.fineScaled(6)) {
                    Circle()
                        .fill(liveAccentColor)
                        .frame(width: AdaptiveLayout.fineScaled(8), height: AdaptiveLayout.fineScaled(8))
                        .shadow(color: liveAccentColor, radius: 4)
                    
                    Text(displayedPNL >= 0 ? "WINNING" : "LOSING")
                        .font(.system(size: AdaptiveLayout.tinyTextSize, weight: .black, design: .rounded))
                        .tracking(1)
                        .foregroundColor(liveAccentColor)
                }
                
                Spacer()
                
                // Right: "LIVE" badge and Timer
                HStack(spacing: AdaptiveLayout.fineScaled(8)) {
                    Text("LIVE")
                        .font(.system(size: AdaptiveLayout.tinyTextSize - 1, weight: .black, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.5))
                        .padding(.horizontal, AdaptiveLayout.fineScaled(6))
                        .padding(.vertical, AdaptiveLayout.fineScaled(3))
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.1))
                        )
                    
                    HStack(spacing: AdaptiveLayout.fineScaled(4)) {
                        Image(systemName: "clock")
                            .font(.system(size: AdaptiveLayout.tinyTextSize, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                        
                        Text(formattedTime)
                            .font(.system(size: AdaptiveLayout.captionTextSize, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
            }
            
            // DOMINANT PNL - Much larger, centered
            HStack(spacing: 0) {
                Spacer()
                
                // Main PNL (MASSIVE)
                HStack(spacing: 0) {
                    Text(displayedPNL >= 0 ? "+" : "-")
                        .font(.system(size: pnlFontSize, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("$")
                        .font(.system(size: pnlFontSize, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text(String(format: "%.2f", abs(displayedPNL)))
                        .font(.system(size: pnlFontSize, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .contentTransition(.numericText())
                }
                .shadow(color: accentColor.opacity(0.6), radius: 15)
                .shadow(color: accentColor.opacity(0.3), radius: 30)
                
                Spacer()
            }
            
            // Percentage below (prominent but secondary)
            HStack(spacing: AdaptiveLayout.fineScaled(6)) {
                Image(systemName: displayedPNL >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: percentFontSize - 4, weight: .bold))
                Text(String(format: "%.1f%%", abs((displayedPNL / betAmount) * 100)))
                    .font(.system(size: percentFontSize, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
            }
            .foregroundColor(liveAccentColor)
        }
        .adaptivePadding()
        .padding(.vertical, AdaptiveLayout.sectionSpacing)
    }
    
    // MARK: - Chart Section
    private var chartSection: some View {
        GeometryReader { geo in
            let width = geo.size.width - 32
            let height = geo.size.height - 16
            
            ZStack {
                // Grid
                gridView(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Entry line
                entryLine(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Chart line
                if tickHistory.count > 1 {
                    tickChartLine(width: width, height: height)
                        .offset(x: 16, y: 8)
                }
                
                // Buy/Sell markers
                markersView(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Focused dot
                focusedDot(width: width, height: height)
                    .offset(x: 16, y: 8)
            }
        }
        .padding(.bottom, 12)
    }
    
    // MARK: - Balance & Position Footer
    private var balancePositionFooter: some View {
        HStack(spacing: 0) {
            // Balance
            HStack(spacing: AdaptiveLayout.fineScaled(6)) {
                Image(systemName: "dollarsign.circle.fill")
                    .font(.system(size: AdaptiveLayout.captionTextSize, weight: .semibold))
                    .foregroundColor(.white.opacity(0.5))
                
                VStack(alignment: .leading, spacing: 0) {
                    Text("Balance")
                        .font(.system(size: AdaptiveLayout.tinyTextSize - 1, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    
                    Text("$\(String(format: "%.2f", balance))")
                        .font(.system(size: AdaptiveLayout.captionTextSize + 2, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            // Divider
            if positionSize > 0 {
                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 1, height: AdaptiveLayout.scaled(24))
                    .padding(.horizontal, AdaptiveLayout.fineScaled(8))
                
                // Position
                HStack(spacing: AdaptiveLayout.fineScaled(6)) {
                    Image(systemName: "chart.line.uptrend.xyaxis.circle.fill")
                        .font(.system(size: AdaptiveLayout.captionTextSize, weight: .semibold))
                        .foregroundColor(accentColor.opacity(0.7))
                    
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Position")
                            .font(.system(size: AdaptiveLayout.tinyTextSize - 1, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.4))
                        
                        HStack(spacing: AdaptiveLayout.fineScaled(4)) {
                            Text("$\(String(format: "%.2f", positionSize))")
                                .font(.system(size: AdaptiveLayout.captionTextSize + 2, weight: .bold, design: .rounded))
                                .foregroundColor(accentColor)
                            
                            // Realized PNL if any
                            if realizedPNL != 0 {
                                let isProfit = realizedPNL >= 0
                                Text("• \(isProfit ? "+" : "")$\(String(format: "%.2f", realizedPNL))")
                                    .font(.system(size: AdaptiveLayout.captionTextSize - 1, weight: .semibold, design: .rounded))
                                    .foregroundColor(isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.7) : Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.7))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, AdaptiveLayout.sectionSpacing)
        .padding(.vertical, AdaptiveLayout.fineScaled(10))
    }
    
    // MARK: - Buy/Sell Markers
    private func markersView(width: CGFloat, height: CGFloat) -> some View {
        let pointCount = max(tickHistory.count, minTicksForDisplay)
        let stepX = width / CGFloat(pointCount - 1)
        
        // Calculate dynamic scaling to match chart line scaling
        let ticks = tickHistory
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.8 // Increased for more exciting movements
        let availableHeight = height / 2
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return ZStack {
            ForEach(markers) { marker in
                // Only show if marker is within current tick history
                if marker.tickIndex < tickHistory.count && marker.tickIndex >= 0 {
                    let x = CGFloat(marker.tickIndex) * stepX
                    // Scale dynamically to match chart line and fit within container bounds
                    let y = (height / 2) - (marker.pnlValue * scaleFactor)
                    
                    // Marker image
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 24, height: 24)
                        .shadow(color: marker.type.color.opacity(0.6), radius: 4)
                        .position(x: x, y: y - 16) // Position above the chart line
                }
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Grid
    private func gridView(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            for i in 0..<5 {
                let y = height * CGFloat(i) / 4
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 0.5)
            }
            
            for i in 0..<8 {
                let x = width * CGFloat(i) / 7
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: height))
                context.stroke(path, with: .color(.white.opacity(0.03)), lineWidth: 0.5)
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Entry Line
    private func entryLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 0, y: height / 2))
                path.addLine(to: CGPoint(x: width, y: height / 2))
            }
            .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(width: width, height: height)
            
            Text("ENTRY")
                .font(.system(size: 7, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.25))
                .position(x: 24, y: height / 2 - 8)
                .frame(width: width, height: height)
        }
    }
    
    // MARK: - Chart Line (shows entire history)
    private func tickChartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        // Scale to fit all history - use max of actual count or minimum for smooth start
        let pointCount = max(ticks.count, minTicksForDisplay)
        let stepX = width / CGFloat(pointCount - 1)
        
        // Calculate dynamic scaling to ensure chart stays within bounds
        // Find min/max tick values
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        
        // Use 80% of height for scaling (increased for more exciting/exaggerated movements)
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxScale = height * 0.8 // Use 80% of height max for more dramatic movements
        let availableHeight = maxScale / 2 // Half of maxScale above and below center (40% each direction)
        
        // Calculate scale factor based on the maximum deviation from center
        // Ensure both positive and negative ticks fit within available space
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return ZStack {
            // Fill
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
                        accentColor.opacity(0.3),
                        accentColor.opacity(0.05),
                        accentColor.opacity(0)
                    ],
                    startPoint: isProfitable ? .top : .bottom,
                    endPoint: isProfitable ? .bottom : .top
                )
            )
            .frame(width: width, height: height)
            
            // Line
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
                    colors: [accentColor.opacity(0.4), accentColor],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: accentColor.opacity(0.6), radius: 5)
            .frame(width: width, height: height)
        }
    }
    
    // MARK: - Focused Price Indicator (Dot Indicator)
    private func focusedDot(width: CGFloat, height: CGFloat) -> some View {
        let currentTick = tickHistory.last ?? 0
        
        // Calculate dynamic scaling to match chart line scaling
        let ticks = tickHistory
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.8 // Increased for more exciting movements
        let availableHeight = height / 2
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        // Scale dynamically to match chart line and fit within container bounds
        let y = (height / 2) - (currentTick * scaleFactor)
        // Position dot at the end of the chart line
        let pointCount = max(tickHistory.count, minTicksForDisplay)
        let stepX = width / CGFloat(pointCount - 1)
        let x = CGFloat(tickHistory.count - 1) * stepX
        
        return ZStack {
            // Outer glow pulse (largest, most diffused)
            Circle()
                .fill(accentColor)
                .frame(width: 20, height: 20)
                .blur(radius: 10)
                .opacity(Double(glowIntensity * 0.5))
                .scaleEffect(1.3 + glowIntensity * 0.2)
            
            // Mid glow layer
            Circle()
                .fill(accentColor)
                .frame(width: 14, height: 14)
                .blur(radius: 6)
                .opacity(Double(glowIntensity * 0.7))
            
            // Main dot with shadow
            Circle()
                .fill(accentColor)
                .frame(width: 10, height: 10)
                .shadow(color: accentColor.opacity(0.9), radius: 8, x: 0, y: 0)
                .overlay(
                    // Border for definition
                    Circle()
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
            
            // Inner highlight (white center)
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.4),
                            Color.white.opacity(0.1)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 4, height: 4)
        }
        .position(x: x, y: y)
        .frame(width: width, height: height)
        .animation(.easeOut(duration: 0.05), value: currentTick)
    }
    
    // MARK: - Animations
    private func startAnimations() {
        // Start with more history points for smoother initial chart
        tickHistory = Array(repeating: 0, count: 20)
        lastPNL = 0
        microNoise = 0
        noiseVelocity = 0
        previousTick = 0
        
        // Initialize PNL noise state
        displayedPNL = pnl
        lastRealPNL = pnl
        pnlNoisePhase = Double.random(in: 0...(.pi * 2)) // Random start phase
        pnlNoiseVelocity = 0
        
        withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
            glowIntensity = 1.0
        }
    }
    
    // MARK: - Update Tick
    private func updateTick() {
        elapsedTime = Date().timeIntervalSince(tradeStartTime)
        
        // Detect if we got a new real price point (PNL changed significantly)
        let pnlChanged = abs(pnl - lastRealPNL) > 0.001
        if pnlChanged {
            lastRealPNL = pnl
        }
        
        // Fluid PNL micro-fluctuation between price updates (±0.05% of bet)
        // Use smooth sine-wave based oscillation with random drift
        let fluctuationAmount = betAmount * 0.0005 // 0.05% of bet
        
        // Add random acceleration to phase velocity for organic movement
        let phaseAccel = Double.random(in: -0.3...0.3)
        pnlNoiseVelocity = pnlNoiseVelocity * 0.92 + phaseAccel
        pnlNoiseVelocity = max(-0.5, min(0.5, pnlNoiseVelocity))
        pnlNoisePhase += 0.15 + pnlNoiseVelocity * 0.1
        
        // Combine sine waves for more organic fluctuation
        let primaryWave = sin(pnlNoisePhase)
        let secondaryWave = sin(pnlNoisePhase * 1.7 + 0.5) * 0.4
        let tertiaryWave = sin(pnlNoisePhase * 2.3 + 1.2) * 0.2
        let combinedNoise = (primaryWave + secondaryWave + tertiaryWave) / 1.6
        
        // Apply fluctuation to displayed PNL
        let pnlNoise = combinedNoise * fluctuationAmount
        displayedPNL = pnl + pnlNoise
        
        // Normalize for chart (use displayedPNL with noise)
        // Reduced divisor (0.2 instead of 0.25) to make smaller movements more visible and exciting
        let normalizedPNL = CGFloat(max(-1, min(1, displayedPNL / (betAmount * 0.2))))
        lastPNL += (normalizedPNL - lastPNL) * 0.12 // Slightly faster tracking
        
        // Additional chart micro-noise for visual texture
        let randomAccel = CGFloat.random(in: -0.12...0.12)
        noiseVelocity = noiseVelocity * 0.88 + randomAccel
        noiseVelocity = max(-0.15, min(0.15, noiseVelocity))
        microNoise += noiseVelocity
        microNoise = microNoise * 0.92
        
        let newTick = lastPNL + microNoise * 0.12
        tickHistory.append(newTick)
        
        // Notify parent of current tick count and history
        onTickUpdate?(tickHistory.count)
        onHistoryUpdate?(tickHistory)
    }
}

// MARK: - Confetti Particle Model
struct ConfettiParticle: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var color: Color
    var opacity: Double
    var velocityX: CGFloat
    var velocityY: CGFloat
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        SimpleChartView(pnl: -15.5, betAmount: 100, tradeStartTime: Date().addingTimeInterval(-45))
            .frame(height: 260)
            .padding()
    }
}
