import SwiftUI

struct SlotMachine: View {
    @ObservedObject var gameState: SlotGameState
    var pullProgress: CGFloat = 0  // 0 to 1, for pull-to-spin preview
    
    // Show lock badges when in active trade (not spinning/revealing)
    private var showLockBadges: Bool {
        gameState.hasActiveTrade && !gameState.isSpinning && !gameState.isRevealing && gameState.spinProgress == .complete
    }
    
    // Determine if slots should spin based on pull progress
    private var isPullSpinning: Bool {
        pullProgress > 0.1  // Start spinning at 10% pull
    }

    var body: some View {
        HStack(spacing: AdaptiveLayout.standardSpacing) {
            ModernSlotContainer(
                    title: "ASSET",
                    value: gameState.currentTrade?.asset,
                    isLocked: (gameState.spinProgress == .assetLocked || 
                             gameState.spinProgress == .leverageLocked || 
                             gameState.spinProgress == .directionLocked || 
                             gameState.spinProgress == .complete) && !gameState.isRevealing,
                    isRevealed: gameState.spinProgress == .assetRevealed || 
                              gameState.spinProgress == .leverageRevealed || 
                              gameState.spinProgress == .directionRevealed || 
                              gameState.spinProgress == .fullyRevealed,
                    isSpinning: (gameState.isSpinning && 
                           (gameState.spinProgress == .idle || gameState.spinProgress == .spinning)) || isPullSpinning,
                    accentColor: Color(red: 1.0, green: 0.45, blue: 0.4),
                    showLockBadge: showLockBadges,
                    pullSpinSpeed: pullProgress,
                    idleValue: gameState.lastTrade?.asset ?? "BTC"
                )
                
            ModernSlotContainer(
                    title: "LEVERAGE",
                    value: gameState.currentTrade?.displayLeverage,  // Shows actual leverage from backend
                    isLocked: (gameState.spinProgress == .leverageLocked || 
                             gameState.spinProgress == .directionLocked || 
                             gameState.spinProgress == .complete) && !gameState.isRevealing,
                    isRevealed: gameState.spinProgress == .leverageRevealed || 
                              gameState.spinProgress == .directionRevealed || 
                              gameState.spinProgress == .fullyRevealed,
                    isSpinning: (gameState.isSpinning && 
                               (gameState.spinProgress == .idle || 
                                gameState.spinProgress == .spinning || 
                            gameState.spinProgress == .assetLocked)) || isPullSpinning,
                    accentColor: Color(red: 1.0, green: 0.75, blue: 0.3),
                    showLockBadge: showLockBadges,
                    pullSpinSpeed: pullProgress,
                    idleValue: gameState.lastTrade?.displayLeverage ?? "500x"
                )
                
            ModernSlotContainer(
                    title: "SIDE",
                    value: gameState.currentTrade?.direction,
                    isLocked: (gameState.spinProgress == .directionLocked || 
                             gameState.spinProgress == .complete) && !gameState.isRevealing,
                    isRevealed: gameState.spinProgress == .directionRevealed || 
                              gameState.spinProgress == .fullyRevealed,
                    isSpinning: (gameState.isSpinning && 
                               (gameState.spinProgress == .idle || 
                                gameState.spinProgress == .spinning || 
                                gameState.spinProgress == .assetLocked || 
                            gameState.spinProgress == .leverageLocked)) || isPullSpinning,
                    accentColor: Color(red: 0.4, green: 0.85, blue: 1.0),
                    showLockBadge: showLockBadges,
                    pullSpinSpeed: pullProgress,
                    idleValue: gameState.lastTrade?.direction ?? "LONG"
                )
        }
        .padding(.horizontal, AdaptiveLayout.standardSpacing)
        .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
    }
}

// MARK: - Compact Trade Header (Focus Mode - single line display)
struct CompactTradeHeader: View {
    @ObservedObject var gameState: SlotGameState
    
    private var trade: MysteryTrade? { gameState.currentTrade }
    private var isLive: Bool { gameState.hasActiveTrade && gameState.spinProgress == .complete }
    
    var body: some View {
        HStack(spacing: 0) {
            // Trade info pills
            if let trade = trade {
                HStack(spacing: 6) {
                    // Asset pill
                    TradePill(text: trade.asset, color: Color(red: 1.0, green: 0.45, blue: 0.4))
                    
                    Text("•")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.3))
                    
                    // Leverage pill
                    TradePill(text: trade.displayLeverage, color: Color(red: 1.0, green: 0.75, blue: 0.3))
                    
                    Text("•")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.3))
                    
                    // Direction pill
                    TradePill(text: trade.direction.uppercased(), color: trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35))
                }
                
                Spacer()
                
                // Lock indicator + LIVE badge
                if isLive {
                    HStack(spacing: 8) {
                        // Lock icon - trade is locked in
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.cyan)
                            .shadow(color: .cyan.opacity(0.5), radius: 3)
                        
                        // LIVE badge with pulsing dot
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 6, height: 6)
                                .shadow(color: .red.opacity(0.8), radius: 3)
                            
                            Text("LIVE")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .tracking(0.5)
                                .foregroundColor(.white.opacity(0.7))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.1))
                        )
                    }
                }
            }
        }
        .padding(.horizontal, AdaptiveLayout.horizontalPadding)
        .padding(.vertical, 8)
    }
}

// MARK: - Trade Info Pill
struct TradePill: View {
    let text: String
    let color: Color
    
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .black, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(color.opacity(0.25))
                    .overlay(
                        Capsule()
                            .stroke(color.opacity(0.5), lineWidth: 1)
                    )
            )
            .shadow(color: color.opacity(0.3), radius: 4)
    }
}

// MARK: - Floating PNL Display (Focus Mode - large, no container) - LEGACY

struct FloatingPNLDisplay: View {
    let pnl: Double
    let pnlPercent: Double
    let elapsedTime: TimeInterval
    var betAmount: Double = 100
    
    @ObservedObject private var settings = SettingsManager.shared
    
    // Smooth interpolated display value
    @State private var displayedPNL: Double = 0
    @State private var targetPNL: Double = 0
    @State private var pnlBounce: CGFloat = 1.0
    @State private var breathingGlow: CGFloat = 0.6
    
    // Very subtle micro-fluctuation (feels alive without being fake)
    @State private var microPhase: Double = 0
    
    private var isProfitable: Bool { displayedPNL >= 0 }
    
    // Dynamic color temperature
    private var accentColor: Color {
        let magnitude = abs(pnlPercent)
        if isProfitable {
            // Early trade → neutral green, Big win → shifts through blue to purple
            // Spectrum spans 0% → 1000%: Green (0.38) → Cyan (0.5) → Blue (0.6) → Purple (0.75)
            let hue = min(0.38 + magnitude * 0.00037, 0.75)  // Full spectrum at 1000%
            let saturation = min(0.85 + magnitude * 0.00015, 1.0)
            let brightness = min(0.9 + magnitude * 0.0001, 1.0)
            return Color(hue: hue, saturation: saturation, brightness: brightness)
        } else {
            // Loss: Red
            let saturation = max(0.9 - magnitude * 0.0005, 0.5)
            return Color(hue: 0.02, saturation: saturation, brightness: 0.95)
        }
    }
    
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
        // 30fps is smooth enough for PNL interpolation - saves CPU
        TimelineView(.animation(minimumInterval: 1/30)) { timeline in
            VStack(spacing: 4) {
                // Compact status row - WINNING/LOSING + Timer inline
                HStack(spacing: 0) {
                // Win/Lose indicator
                HStack(spacing: 4) {
                    Circle()
                        .fill(accentColor)
                            .frame(width: 6, height: 6)
                    
                    Text(isProfitable ? "WINNING" : "LOSING")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(accentColor)
                }
                
                Spacer()
                
                // Timer
                    HStack(spacing: 2) {
                    Image(systemName: "clock")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(.white.opacity(0.35))
                    
                    Text(formattedTime)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.45))
                }
            }
            
                // PNL - Friendly rounded design (blurred in Holy Fuck Mode)
                Text("\(displayedPNL >= 0 ? "+" : "-")$\(String(format: "%.2f", abs(displayedPNL)))")
                    .font(.system(size: AdaptiveLayout.prominentScaled(50), weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                    .scaleEffect(pnlBounce)
                    .shadow(color: accentColor.opacity(breathingGlow * 0.6), radius: 16)
                    .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                    .blur(radius: settings.holyFuckModeEnabled ? 15 : 0)
                    .contentTransition(.numericText())
            
            // Percentage - friendly rounded (blurred in Holy Fuck Mode)
                HStack(spacing: 4) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 14, weight: .bold))
                Text(String(format: "%.1f%%", abs(pnlPercent)))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
            }
            .foregroundColor(accentColor.opacity(0.85))
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
            .blur(radius: settings.holyFuckModeEnabled ? 15 : 0)
        }
            .onChange(of: timeline.date) { _, _ in
                updateDisplay()
            }
        }
        .onChange(of: pnl) { oldValue, newValue in
            targetPNL = newValue
            // Trigger bounce on significant change
            let change = abs(newValue - oldValue)
            if change > 0.1 {
                withAnimation(.spring(response: 0.15, dampingFraction: 0.5)) {
                    pnlBounce = 1.03
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                        pnlBounce = 1.0
                    }
                }
            }
        }
        .onAppear {
            displayedPNL = pnl
            targetPNL = pnl
            microPhase = Double.random(in: 0...(.pi * 2))
            // Start breathing glow
            let duration: Double = isProfitable ? 2.0 : 1.2
            withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
                breathingGlow = isProfitable ? 0.9 : 0.7
            }
        }
    }
    
    // MARK: - Update Display (smooth interpolation + subtle micro-fluctuation)
    private func updateDisplay() {
        // Faster interpolation at 30fps (20% per frame instead of 12%)
        let basePNL = displayedPNL + (targetPNL - displayedPNL) * 0.20
        
        // Very subtle micro-fluctuation (±0.01 cents, imperceptible but alive)
        microPhase += 0.12  // Faster phase at 30fps
        let microNoise = sin(microPhase) * 0.005 + sin(microPhase * 1.7) * 0.003
        
        displayedPNL = basePNL + microNoise
    }
}

// MARK: - Hero PNL Display (Legacy - kept for compatibility)
struct HeroPNLDisplay: View {
    let pnl: Double
    let pnlPercent: Double
    let elapsedTime: TimeInterval
    var betAmount: Double = 100
    
    var body: some View {
        // Forward to UnifiedTradeCard for new usage
        EmptyView()
    }
}

// MARK: - Unified Trade Card (PNL + Chart in ONE container)
/// Single glassmorphic card containing both the PNL display and integrated chart.
/// P&L is the HERO - chart is emotional telemetry that defers to the number.
struct UnifiedTradeCard: View {
    // Required parameters (no defaults)
    let pnl: Double
    let pnlPercent: Double
    let elapsedTime: TimeInterval
    let tradeStartTime: Date
    
    // Optional parameters (with defaults)
    var betAmount: Double = 100
    var markers: [ChartMarker] = []
    var balance: Double = 0
    var positionSize: Double = 0
    var realizedPNL: Double = 0
    var onTickUpdate: ((Int) -> Void)? = nil
    var onHistoryUpdate: (([CGFloat]) -> Void)? = nil
    
    // Celebration triggers (passed from parent)
    var isCelebratingMilestone: Bool = false
    var positionChangeType: ChartOverlayType? = nil  // .buy or .sell for card glow
    var positionChangeAmount: String? = nil  // Amount text to show on chart overlay
    
    @ObservedObject private var settings = SettingsManager.shared
    
    @State private var displayedPNL: Double = 0
    @State private var showAmountOverlay: Bool = false
    @State private var overlayScale: CGFloat = 0.5
    @State private var overlayOpacity: Double = 0
    @State private var targetPNL: Double = 0
    @State private var microPhase: Double = 0
    @State private var pulseScale: CGFloat = 1.0
    @State private var breathingGlow: CGFloat = 0.6
    
    // Milestone celebration state (edge glow only - no scale/ring to prevent expansion)
    @State private var edgeGlowIntensity: CGFloat = 0
    
    // Position change glow
    @State private var positionGlowIntensity: CGFloat = 0
    
    // Chart state
    @State private var tickHistory: [CGFloat] = []
    @State private var lastPNL: CGFloat = 0
    @State private var microNoise: CGFloat = 0
    @State private var noiseVelocity: CGFloat = 0
    @State private var lastRealPNL: Double = 0
    @State private var pnlNoisePhase: Double = 0
    @State private var pnlNoiseVelocity: Double = 0
    @State private var trimmedTickCount: Int = 0  // Track trimmed ticks for marker index offset
    
    // Liveline-style Y-axis range (lerps smoothly, snaps outward)
    @State private var displayedYAxisMax: Double = 0.10  // In dollars
    @State private var displayedYAxisMin: Double = -0.10 // In dollars
    
    // Chart scroll/pan state (matching Pro mode mechanics)
    @State private var scrollOffset: CGFloat = 0  // Tick-based offset (not pixels)
    @State private var zoomLevel: CGFloat = 1.0
    @State private var lastScrollOffset: CGFloat = 0
    @State private var lastZoomLevel: CGFloat = 1.0
    @State private var isUserInteracting: Bool = false
    @State private var isPanningHorizontally: Bool = false  // Track if current gesture is horizontal pan
    @State private var gestureDirectionLocked: Bool = false  // Lock direction once determined
    
    // PNL change animation
    @State private var pnlBounce: CGFloat = 1.0
    @State private var lastDisplayedPNLForBounce: Double = 0
    
    private var isProfitable: Bool { displayedPNL >= 0 }
    
    // Dynamic color temperature based on magnitude
    private var accentColor: Color {
        let magnitude = abs(pnlPercent)
        if isProfitable {
            // Early trade → neutral green, Big win → shifts through blue to purple
            // Spectrum spans 0% → 1000%: Green (0.38) → Cyan (0.5) → Blue (0.6) → Purple (0.75)
            let hue = min(0.38 + magnitude * 0.00037, 0.75)  // Full spectrum at 1000%
            let saturation = min(0.85 + magnitude * 0.00015, 1.0)
            let brightness = min(0.9 + magnitude * 0.0001, 1.0)
            return Color(hue: hue, saturation: saturation, brightness: brightness)
        } else {
            // Loss: Red
            let saturation = max(0.9 - magnitude * 0.0005, 0.5)
            return Color(hue: 0.02, saturation: saturation, brightness: 0.95)
        }
    }
    
    // Chart opacity based on PNL magnitude - big win = feel it, small win = analyze it
    // Increased base opacity for better readability
    private var chartEmphasis: (opacity: Double, blur: CGFloat) {
        let magnitude = abs(displayedPNL)
        if magnitude > 50 {
            return (0.6, 1)   // Big move → still readable, slightly subordinate
        } else if magnitude > 20 {
            return (0.75, 0)  // Medium move
        } else {
            return (0.9, 0)   // Small move → full visibility
        }
    }
    
    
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
            VStack(spacing: 0) {
                // TOP: Status bar (compact)
                HStack(spacing: 0) {
                    // Win/Lose status
                    HStack(spacing: 6) {
                        Circle()
                            .fill(accentColor)
                            .frame(width: 8, height: 8)
                            .shadow(color: accentColor.opacity(0.8), radius: 3)
                            .scaleEffect(pulseScale)
                        
                        Text(isProfitable ? "WINNING" : "LOSING")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .tracking(0.5)
                            .foregroundColor(accentColor)
                    }
                    
                    Spacer()
                    
                    // Timer
                    HStack(spacing: 3) {
                        Image(systemName: "clock")
                            .font(.system(size: 10, weight: .semibold))
                        Text(formattedTime)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(.white.opacity(0.5))
                    
                    Spacer()
                    
                    // LIVE badge
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 5, height: 5)
                        Text("LIVE")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.1)))
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 8)
                
                // HERO: Giant PNL Amount - Friendly rounded design (no scale effects)
                // Blurred in Holy Fuck Mode
                Text("\(displayedPNL >= 0 ? "+" : "-")$\(String(format: "%.2f", abs(displayedPNL)))")
                    .font(.system(size: AdaptiveLayout.prominentScaled(54), weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(accentColor)
                    .scaleEffect(pnlBounce)  // Only subtle bounce on value change
                    .shadow(color: accentColor.opacity(breathingGlow + edgeGlowIntensity * 0.3), radius: 16)
                    .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                    .blur(radius: settings.holyFuckModeEnabled ? 15 : 0)
                    .contentTransition(.numericText())
                
                // Percentage - friendly rounded (blurred in Holy Fuck Mode)
                HStack(spacing: 4) {
                    Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 14, weight: .bold))
                    Text(String(format: "%.1f%%", abs(pnlPercent)))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                .foregroundColor(accentColor.opacity(0.85))
                .padding(.bottom, 10)
                .blur(radius: settings.holyFuckModeEnabled ? 15 : 0)
                
                // INTEGRATED CHART - same mechanics as Pro fullscreen chart
                ZStack {
                    GeometryReader { geo in
                        integratedChart(width: geo.size.width, height: geo.size.height)
                    }
                    
                    // Amount overlay (shows when doubling/selling)
                    if showAmountOverlay, let amount = positionChangeAmount, let type = positionChangeType {
                        VStack(spacing: 6) {
                            // Action label
                            Text(type == .buy ? "DOUBLED" : "SOLD 50%")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .tracking(1)
                                .foregroundColor(.white.opacity(0.7))
                            
                            // Amount with hit button
                            HStack(spacing: 8) {
                                Image(type == .buy ? "green-hit-button" : "red-hit-button")
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 28, height: 28)
                                
                                Text(amount)
                                    .font(.system(size: 32, weight: .black, design: .rounded))
                                    .foregroundColor(type == .buy ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35))
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.black.opacity(0.85))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(
                                            (type == .buy ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)).opacity(0.5),
                                            lineWidth: 2
                                        )
                                )
                        )
                        .shadow(color: (type == .buy ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)).opacity(0.4), radius: 12)
                        .scaleEffect(overlayScale)
                        .opacity(overlayOpacity)
                    }
                }
                .frame(height: 180)
                .padding(.horizontal, 8)
                .opacity(chartEmphasis.opacity)
                .blur(radius: settings.holyFuckModeEnabled ? 20 : chartEmphasis.blur)  // Heavy blur in Holy Fuck Mode
                .contentShape(Rectangle())
                .gesture(
                    // Same gesture system as fullscreen chart - HORIZONTAL ONLY
                    // Vertical swipes pass through for drawer control
                    SimultaneousGesture(
                        // Pan gesture (scroll through time) - horizontal only
                        DragGesture(minimumDistance: 10)
                            .onChanged { value in
                                // Determine direction on first significant movement
                                if !gestureDirectionLocked {
                                    let horizontal = abs(value.translation.width)
                                    let vertical = abs(value.translation.height)
                                    
                                    // Need some movement to determine direction
                                    if horizontal > 15 || vertical > 15 {
                                        // Lock to horizontal pan only if drag is more horizontal
                                        isPanningHorizontally = horizontal > vertical * 1.2
                                        gestureDirectionLocked = true
                                    }
                                }
                                
                                // Only pan if confirmed horizontal
                                if isPanningHorizontally {
                                    isUserInteracting = true
                                    let delta = value.translation.width - lastScrollOffset
                                    lastScrollOffset = value.translation.width
                                    
                                    // Convert pixels to tick offset (same as Pro)
                                    let width = UIScreen.main.bounds.width - 32
                                    let visibleTickCount = Int(60.0 / zoomLevel)
                                    let ticksPerPixel = CGFloat(visibleTickCount) / width
                                    scrollOffset = max(0, scrollOffset + delta * ticksPerPixel)
                                    
                                    // Clamp to available history
                                    let maxScroll = CGFloat(max(0, tickHistory.count - visibleTickCount))
                                    scrollOffset = min(scrollOffset, maxScroll)
                                }
                            }
                            .onEnded { _ in
                                lastScrollOffset = 0
                                gestureDirectionLocked = false
                                isPanningHorizontally = false
                                
                                // Auto-return to latest if near edge
                                if scrollOffset < 20 {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        scrollOffset = 0
                                    }
                                }
                                
                                // Reset interaction after delay
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    if scrollOffset < 5 {
                                        isUserInteracting = false
                                    }
                                }
                            },
                        
                        // Pinch gesture (zoom time range)
                        MagnificationGesture()
                            .onChanged { value in
                                isUserInteracting = true
                                let delta = value / lastZoomLevel
                                lastZoomLevel = value
                                
                                // Apply zoom with limits (same as Pro)
                                zoomLevel = max(0.3, min(3.0, zoomLevel * delta))
                            }
                            .onEnded { _ in
                                lastZoomLevel = 1.0
                            }
                    )
                )
                .onTapGesture(count: 2) {
                    // Double-tap to reset (same as Pro)
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        scrollOffset = 0
                        zoomLevel = 1.0
                    }
                    HapticManager.shared.impact(style: .light, intensity: 0.5)
                }
                
                // BOTTOM INFO ROW - Balance | Position | Realized (inside card)
                HStack(spacing: 0) {
                    // Balance
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Balance")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.45))
                        Text("$\(String(format: "%.2f", balance))")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.9))
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    // Divider
                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 1, height: 28)
                    
                    // Position
                    VStack(spacing: 2) {
                        Text("Position")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.45))
                        Text("$\(String(format: "%.2f", positionSize))")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.9))
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity)
                    
                    // Divider
                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 1, height: 28)
                    
                    // Realized
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Realized")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.45))
                        Text("\(realizedPNL >= 0 ? "+" : "")$\(String(format: "%.2f", realizedPNL))")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(realizedPNL >= 0 ? accentColor.opacity(0.8) : Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.8))
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 14)
            }
            .background(cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(
                // Edge glow overlay - intensifies during milestone/position change
                RoundedRectangle(cornerRadius: 24)
                    .stroke(
                        positionGlowColor.opacity(0.25 + edgeGlowIntensity * 0.6 + positionGlowIntensity * 0.5),
                        lineWidth: 1.5 + edgeGlowIntensity * 2 + positionGlowIntensity * 2
                    )
            )
            .shadow(color: positionGlowColor.opacity(0.15 + edgeGlowIntensity * 0.4 + positionGlowIntensity * 0.3), radius: 24 + edgeGlowIntensity * 20, y: 8)
            .shadow(color: .black.opacity(0.3), radius: 12, y: 4)
            .onChange(of: timeline.date) { _, _ in
                updatePNLDisplay()
                updateChartTick()
            }
        }
        .onChange(of: pnl) { oldValue, newValue in
            targetPNL = newValue
            lastRealPNL = newValue
            
            // Trigger bounce on significant change
            let change = abs(newValue - oldValue)
            if change > 0.1 {
                triggerPNLBounce()
            }
        }
        .onChange(of: isCelebratingMilestone) { _, celebrating in
            if celebrating {
                triggerMilestoneGlowBurst()
            }
        }
        .onChange(of: positionChangeType) { _, changeType in
            if changeType != nil {
                triggerPositionGlow(type: changeType!)
                triggerAmountOverlay()
            }
        }
        .onAppear {
            displayedPNL = pnl
            targetPNL = pnl
            lastRealPNL = pnl
            lastDisplayedPNLForBounce = pnl
            microPhase = Double.random(in: 0...(.pi * 2))
            pnlNoisePhase = Double.random(in: 0...(.pi * 2))
            
            // Reset chart state for new trade
            tickHistory = []
            trimmedTickCount = 0
            
            // Status dot pulse
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                pulseScale = 1.25
            }
            
            // Start breathing glow
            startBreathingAnimation()
        }
        .onChange(of: isProfitable) { _, _ in
            // Restart breathing with new tempo when win/loss state changes
            startBreathingAnimation()
        }
    }
    
    // Color for position glow (green for buy, red for sell)
    private var positionGlowColor: Color {
        if positionGlowIntensity > 0, let type = positionChangeType {
            return type == .buy ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        }
        return accentColor
    }
    
    // MARK: - Milestone Glow Burst Animation
    private func triggerMilestoneGlowBurst() {
        // Edge glow only - no scale or ring animation to prevent expansion
        withAnimation(.easeOut(duration: 0.15)) {
            edgeGlowIntensity = 1.0
        }
        
        // Edge glow fades smoothly
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeOut(duration: 0.5)) {
                edgeGlowIntensity = 0
            }
        }
    }
    
    // MARK: - Position Change Glow Animation
    private func triggerPositionGlow(type: ChartOverlayType) {
        // Quick flash of edge glow in green (buy) or red (sell)
        withAnimation(.easeIn(duration: 0.1)) {
            positionGlowIntensity = 1.0
        }
        
        // Fade out
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeOut(duration: 0.4)) {
                positionGlowIntensity = 0
            }
        }
    }
    
    // MARK: - Amount Overlay Animation (shows on chart when doubling/selling)
    private func triggerAmountOverlay() {
        guard positionChangeAmount != nil else { return }
        
        // Show overlay
        showAmountOverlay = true
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
            overlayScale = 1.0
            overlayOpacity = 1.0
        }
        
        // Hide after delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut(duration: 0.3)) {
                overlayOpacity = 0
                overlayScale = 0.8
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showAmountOverlay = false
            }
        }
    }
    
    // MARK: - PNL Bounce Animation (spring on digit change)
    private func triggerPNLBounce() {
        withAnimation(.spring(response: 0.15, dampingFraction: 0.5)) {
            pnlBounce = 1.04
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                pnlBounce = 1.0
            }
        }
    }
    
    // MARK: - Breathing Glow Animation
    // Winning = slow, calm breathing | Losing = faster, anxious flicker
    private func startBreathingAnimation() {
        let duration: Double = isProfitable ? 2.0 : 1.2  // Slower when winning
        let minGlow: CGFloat = isProfitable ? 0.5 : 0.3
        let maxGlow: CGFloat = isProfitable ? 0.9 : 0.7
        
        breathingGlow = minGlow
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
            breathingGlow = maxGlow
        }
    }
    
    // MARK: - Card Background
    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.55))
            
            RoundedRectangle(cornerRadius: 24)
                .fill(.ultraThinMaterial)
                .opacity(0.35)
            
            // Top shine
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.1), Color.clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
            
            // Accent glow
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [Color.clear, accentColor.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }
    
    // MARK: - Integrated Chart (Liveline-inspired with Y-axis labels)
    private func integratedChart(width: CGFloat, height: CGFloat) -> some View {
        // Liveline-style: show 30 seconds of data at default zoom (at 60fps = 1800 ticks)
        let baseVisibleTicks: Int = 1800  // 30 seconds at 60fps
        let visibleTickCount = Int(CGFloat(baseVisibleTicks) / zoomLevel)
        let startIndex = max(0, tickHistory.count - visibleTickCount - Int(scrollOffset))
        let endIndex = min(tickHistory.count, startIndex + visibleTickCount)
        let ticks = Array(tickHistory[startIndex..<endIndex])
        
        // Right padding for Y-axis labels (Liveline-style)
        let yAxisWidth: CGFloat = 55
        let rightPadding: CGFloat = yAxisWidth + 4
        let usableWidth = width - rightPadding
        let pointCount = max(ticks.count, 1)
        let stepX = pointCount > 1 ? usableWidth / CGFloat(pointCount - 1) : usableWidth
        
        // Use Liveline-style lerped Y-axis range
        let padding: CGFloat = 0.15
        let usableHeight = height * (0.5 - padding)
        
        // Convert displayed Y-axis range (dollars) to normalized tick scale
        // Must match the normalization in updateChartTick (betAmount * 0.15)
        let yAxisRangeDollars = max(abs(displayedYAxisMin), abs(displayedYAxisMax), 0.01)
        let normalizedRange = yAxisRangeDollars / (betAmount * 0.15)
        let scaleFactor = usableHeight / CGFloat(normalizedRange)
        let centerY = height * 0.5
        
        return ZStack {
            // Y-axis grid lines (Liveline-style)
            yAxisGridLines(width: width, height: height, centerY: centerY, yAxisWidth: yAxisWidth)
            
            // Zero line (slightly more visible than other grid lines)
            Path { path in
                path.move(to: CGPoint(x: 0, y: centerY))
                path.addLine(to: CGPoint(x: width - yAxisWidth, y: centerY))
            }
            .stroke(Color.white.opacity(0.12), lineWidth: 1)
            
            // Build points for Catmull-Rom spline (Liveline-inspired smooth curves)
            let chartPoints = ChartUtils.buildChartPoints(
                ticks: ticks,
                stepX: stepX,
                centerY: centerY,
                scaleFactor: scaleFactor
            )
            
            // Gradient fill under trajectory (using smooth Catmull-Rom curve)
            if chartPoints.count > 1 {
                Path { path in
                    path.move(to: CGPoint(x: chartPoints[0].x, y: centerY))
                    let splinePath = ChartUtils.catmullRomPath(from: chartPoints, tension: 0.3)
                    path.addPath(splinePath)
                    path.addLine(to: CGPoint(x: chartPoints.last!.x, y: centerY))
                    path.addLine(to: CGPoint(x: chartPoints[0].x, y: centerY))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [accentColor.opacity(0.03), accentColor.opacity(0.2)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                
                // Main trajectory line - smooth Catmull-Rom spline
                ChartUtils.catmullRomPath(from: chartPoints, tension: 0.3)
                    .stroke(
                        LinearGradient(
                            colors: [accentColor.opacity(0.2), accentColor.opacity(0.9)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                    )
                
                // Current position dot with breathing glow
                if let lastPoint = chartPoints.last {
                    // Outer breathing glow
                    Circle()
                        .fill(accentColor)
                        .frame(width: 24, height: 24)
                        .blur(radius: 10)
                        .opacity(breathingGlow * 0.7)
                        .position(x: lastPoint.x, y: lastPoint.y)
                    
                    // Inner glow
                    Circle()
                        .fill(accentColor)
                        .frame(width: 14, height: 14)
                        .blur(radius: 5)
                        .opacity(0.8)
                        .position(x: lastPoint.x, y: lastPoint.y)
                    
                    // Core dot
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: accentColor, radius: 4)
                        .position(x: lastPoint.x, y: lastPoint.y)
                }
            }
            
            // Buy/Sell markers - green/red hit buttons like Pro mode
            ForEach(markers) { marker in
                // Map marker's global tick index to local array index
                // marker.tickIndex is global, we need to convert to local tickHistory index
                let arrayIndex = marker.tickIndex - trimmedTickCount
                let localIndex = arrayIndex - startIndex
                if localIndex >= 0 && localIndex < ticks.count && arrayIndex >= 0 {
                    let x = CGFloat(localIndex) * stepX
                    let y = centerY - (ticks[localIndex] * scaleFactor)
                    
                    // Calculate opacity based on position (newer = more visible)
                    let markerProgress = CGFloat(localIndex) / CGFloat(max(ticks.count - 1, 1))
                    let markerOpacity = 0.5 + markerProgress * 0.5
                    
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 20 + markerProgress * 4, height: 20 + markerProgress * 4)
                        .shadow(color: marker.type.color.opacity(0.6), radius: 4)
                        .opacity(markerOpacity)
                        .position(x: x, y: y - 14)  // Position above the line
                }
            }
        }
    }
    
    // MARK: - Y-Axis Grid Lines (Liveline-style)
    @ViewBuilder
    private func yAxisGridLines(width: CGFloat, height: CGFloat, centerY: CGFloat, yAxisWidth: CGFloat) -> some View {
        let maxDollarValue = max(abs(displayedYAxisMin), abs(displayedYAxisMax), 0.05)
        
        // Simple approach: show 3 labels - top, center, bottom
        let topValue = maxDollarValue
        let bottomValue = -maxDollarValue
        
        // Calculate Y positions
        let padding: CGFloat = 0.15
        let usableHeight = height * (0.5 - padding)
        
        // Top label (positive)
        Text(formatYAxisLabel(topValue))
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
            .position(x: width - yAxisWidth / 2, y: centerY - usableHeight)
        
        // Center label (zero)
        Text("$0")
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(Color.white.opacity(0.6))
            .position(x: width - yAxisWidth / 2, y: centerY)
        
        // Bottom label (negative)
        Text(formatYAxisLabel(bottomValue))
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
            .position(x: width - yAxisWidth / 2, y: centerY + usableHeight)
        
        // Grid lines
        Path { path in
            // Top grid line
            path.move(to: CGPoint(x: 0, y: centerY - usableHeight))
            path.addLine(to: CGPoint(x: width - yAxisWidth - 4, y: centerY - usableHeight))
            // Bottom grid line
            path.move(to: CGPoint(x: 0, y: centerY + usableHeight))
            path.addLine(to: CGPoint(x: width - yAxisWidth - 4, y: centerY + usableHeight))
        }
        .stroke(Color.white.opacity(0.06), lineWidth: 0.5)
    }
    
    // Format Y-axis label (Liveline-style compact)
    private func formatYAxisLabel(_ value: Double) -> String {
        if value == 0 {
            return "$0"
        } else if abs(value) >= 1 {
            return String(format: "%@$%.0f", value >= 0 ? "+" : "-", abs(value))
        } else {
            return String(format: "%@$%.2f", value >= 0 ? "+" : "-", abs(value))
        }
    }
    
    
    // MARK: - Update PNL Display
    private func updatePNLDisplay() {
        let basePNL = displayedPNL + (targetPNL - displayedPNL) * 0.20
        microPhase += 0.12
        let microNoise = sin(microPhase) * 0.005 + sin(microPhase * 1.7) * 0.003
        displayedPNL = basePNL + microNoise
    }
    
    // MARK: - Update Chart Tick (Liveline-style: smooth, story-driven)
    private func updateChartTick() {
        // Liveline approach: NO fake noise. Let the actual data tell the story.
        // The chart should show real PnL movement, not random jitter.
        
        // Normalize PnL to chart scale (wider range for better visibility)
        let normalizedPNL = CGFloat(pnl / (betAmount * 0.15))  // Wider range = less extreme swings
        
        // Smooth lerp toward actual value (Liveline uses 0.08, we use slightly faster for responsiveness)
        lastPNL = ChartUtils.lerp(lastPNL, normalizedPNL, 0.12)
        
        // Only add imperceptible breathing if completely flat (prevents dead line)
        let isFlat = abs(normalizedPNL - lastPNL) < 0.001
        var newTick = lastPNL
        if isFlat {
            pnlNoisePhase += 0.05
            let breath = sin(pnlNoisePhase) * 0.002  // Tiny, imperceptible
            newTick += CGFloat(breath)
        }
        
        tickHistory.append(newTick)
        
        // Keep last 1800 ticks (30 seconds at 60fps) for Liveline-style history
        if tickHistory.count > 1800 {
            tickHistory.removeFirst()
            trimmedTickCount += 1  // Track how many ticks we've removed
        }
        
        // Update Y-axis range (Liveline-style: snap outward, lerp inward)
        updateYAxisRange()
        
        // Report global tick count (array count + trimmed ticks)
        onTickUpdate?(tickHistory.count + trimmedTickCount)
        onHistoryUpdate?(tickHistory)
    }
    
    // MARK: - Update Y-Axis Range (Liveline-style)
    private func updateYAxisRange() {
        // Calculate actual range needed based on current PnL (with padding)
        let actualMax = max(abs(pnl) * 1.5, 0.10)  // At least $0.10 range, 50% padding
        let actualMin = -actualMax  // Symmetric around zero
        
        // Snap OUTWARD instantly (never clip the line)
        if actualMax > displayedYAxisMax {
            displayedYAxisMax = actualMax
        }
        if actualMin < displayedYAxisMin {
            displayedYAxisMin = actualMin
        }
        
        // Lerp INWARD slowly (smooth contraction) - Liveline uses slow lerp for range
        displayedYAxisMax = ChartUtils.lerp(CGFloat(displayedYAxisMax), CGFloat(actualMax), ChartAnimationConfig.rangeLerpSpeed)
        displayedYAxisMin = ChartUtils.lerp(CGFloat(displayedYAxisMin), CGFloat(actualMin), ChartAnimationConfig.rangeLerpSpeed)
        
        // Ensure minimum range to prevent tiny movements dominating
        let minRange: Double = 0.10
        if displayedYAxisMax < minRange {
            displayedYAxisMax = minRange
            displayedYAxisMin = -minRange
        }
    }
}


// MARK: - Swipe Up Controls Drawer (Clean, Minimal by Default)
struct SwipeUpControlsDrawer: View {
    let canBuyMore: Bool
    let canSellHalf: Bool
    let isAddingToPosition: Bool
    let isSellingHalf: Bool
    let isClosing: Bool
    let currentPNL: Double
    let currentPrincipal: Double
    let balance: Double
    let realizedPNL: Double  // Realized profit from partial sells
    let betAmount: Double    // Current bet amount for "Buy more"
    let onBuyMore: () -> Void
    let onSellHalf: () -> Void
    let onClose: () -> Void
    let onShare: () -> Void
    
    // External control for expansion state
    @Binding var isExpanded: Bool
    @ObservedObject private var settings = SettingsManager.shared
    @State private var dragOffset: CGFloat = 0
    @State private var isDragging: Bool = false
    @State private var lastHapticStep: Int = 0  // Track haptic steps during drag
    @State private var handlePulse: CGFloat = 1.0
    @State private var handleGlow: CGFloat = 0.5
    @State private var buttonScales: [CGFloat] = [0.8, 0.8, 0.8, 0.8]  // Staggered button animations
    
    // Cache expensive calculations
    @State private var cachedHeight: CGFloat = 105
    
    private var isProfitable: Bool { currentPNL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    private var greenColor: Color { Color(red: 0.1, green: 0.65, blue: 0.35) }
    private var redColor: Color { Color(red: 0.9, green: 0.3, blue: 0.3) }
    
    // Drawer heights - handle/hint tight to button
    private let collapsedHeight: CGFloat = 135
    private let expandedHeight: CGFloat = 310
    
    // Haptic steps - less frequent for smoother drag (every 50 points instead of 25)
    private let hapticStepSize: CGFloat = 50
    
    // Drag progress (0 to 1) for visual feedback - simplified
    private var dragProgress: CGFloat {
        min(abs(dragOffset) / (expandedHeight - collapsedHeight), 1.0)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Content area
            ZStack {
                // COLLAPSED STATE - handle, swipe hint, and close button stacked tight
                VStack(spacing: 8) {
                    // Handle
                    animatedHandle
                        .padding(.top, 10)
                    
                    // Swipe hint - right above button
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 9, weight: .bold))
                        Text("SWIPE UP FOR MORE")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .tracking(1)
                        Image(systemName: "chevron.up")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundColor(.white.opacity(0.5))
                    .opacity(isClosing ? 0 : 1)
                    
                    // Close button
                collapsedContent
                    .frame(maxWidth: .infinity)
                        .frame(height: 66)
                    .background(
                            RoundedRectangle(cornerRadius: 22)
                            .fill(accentColor)
                            .shadow(color: accentColor.opacity(0.4), radius: 12, y: 4)
                    )
                    .padding(.horizontal, 16)
                        .padding(.bottom, 14)
                }
                .opacity(isExpanded ? 0 : 1)
                .scaleEffect(isExpanded ? 0.95 : 1.0)
                
                // EXPANDED STATE - header and full controls
                VStack(spacing: 0) {
                    // Handle + header
                    VStack(spacing: 6) {
                        animatedHandle
                    .padding(.top, 10)
                        
                        Text("TRADE CONTROLS")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .padding(.bottom, 10)
                    
                    // Full controls
                expandedContent
                }
                .opacity(isExpanded ? 1 : 0)
                .offset(y: isExpanded ? 0 : 20)
            }
        }
        .frame(height: cachedHeight)
        .background(drawerBackground)
        .shadow(
            color: isExpanded ? .black.opacity(0.5) : accentColor.opacity(0.3),
            radius: isExpanded ? 25 : 15,
            y: -4
        )
        .gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { value in
                    // Disable animations during drag for 1:1 tracking
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    
                    withTransaction(transaction) {
                        isDragging = true
                        
                    if !isExpanded {
                        dragOffset = max(0, -value.translation.height)
                    } else {
                        dragOffset = max(0, value.translation.height)
                    }
                    
                        // Direct height update
                        let rubberBand: CGFloat = 0.5
                        if !isExpanded {
                            cachedHeight = min(expandedHeight, collapsedHeight + dragOffset * rubberBand)
                        } else {
                            cachedHeight = max(collapsedHeight, expandedHeight - dragOffset * rubberBand)
                        }
                    }
                    
                    // Sparse haptics
                    let step = Int(dragOffset / hapticStepSize)
                    if step > lastHapticStep && step <= 3 {
                        HapticManager.shared.selectionChanged()
                        lastHapticStep = step
                    }
                }
                .onEnded { value in
                    let velocity = value.predictedEndTranslation.height - value.translation.height
                    let shouldExpand = !isExpanded && (dragOffset > 70 || velocity < -250)
                    let shouldCollapse = isExpanded && (dragOffset > 70 || velocity > 250)
                    
                    if shouldExpand || shouldCollapse {
                                HapticManager.shared.impact(style: .medium, intensity: 0.7)
                            }
                    
                    // Single fast animation
                    withAnimation(.interpolatingSpring(stiffness: 500, damping: 35)) {
                        if shouldExpand {
                            isExpanded = true
                            cachedHeight = expandedHeight
                        } else if shouldCollapse {
                                isExpanded = false
                            cachedHeight = collapsedHeight
                        } else {
                            cachedHeight = isExpanded ? expandedHeight : collapsedHeight
                        }
                        dragOffset = 0
                        isDragging = false
                        lastHapticStep = 0
                    }
                    
                    // Trigger button reveal after animation starts
                    if shouldExpand {
                        triggerStaggeredButtonReveal()
                    } else if shouldCollapse {
                        buttonScales = [0.8, 0.8, 0.8, 0.8]
                    }
                }
        )
        .onAppear {
            cachedHeight = isExpanded ? expandedHeight : collapsedHeight
            startHandlePulse()
        }
        .onChange(of: isExpanded) { oldValue, newValue in
            withAnimation(.interpolatingSpring(stiffness: 500, damping: 35)) {
                cachedHeight = newValue ? expandedHeight : collapsedHeight
            }
            if newValue {
                triggerStaggeredButtonReveal()
            } else {
                buttonScales = [0.8, 0.8, 0.8, 0.8]
            }
        }
    }
    
    // MARK: - Drawer Background (Optimized - no conditional views, just opacity)
    private var drawerBackground: some View {
        let cornerRadius: CGFloat = 30
        let showBg = isExpanded || dragProgress > 0.1
        
        // Single shape, no conditionals - much faster
        return UnevenRoundedRectangle(
            topLeadingRadius: cornerRadius,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: cornerRadius
        )
        .fill(Color(red: 0.06, green: 0.06, blue: 0.08))
        .opacity(showBg ? 1 : 0)
        .overlay(
            UnevenRoundedRectangle(
                topLeadingRadius: cornerRadius,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: cornerRadius
            )
            .stroke(Color.white.opacity(0.12), lineWidth: 1)
            .opacity(showBg ? 1 : 0)
        )
    }
    
    // MARK: - Animated Handle with Glow (Optimized)
    private var animatedHandle: some View {
        ZStack {
            // Glow layer - only when not dragging to reduce GPU load
            if !isDragging {
        Capsule()
                    .fill(accentColor.opacity(0.4))
                    .blur(radius: 6)
                    .frame(width: 44, height: 8)
                    .scaleEffect(handlePulse)
            }
            
            // Main handle - simplified gradient
            Capsule()
                .fill(Color.white.opacity(isDragging ? 0.9 : 0.7))
                .frame(width: 40, height: 5)
                .scaleEffect(isDragging ? 1.15 : handlePulse)
        }
        .animation(.interactiveSpring(response: 0.25, dampingFraction: 0.7), value: isDragging)
    }
    
    // MARK: - Handle Pulse Animation
    private func startHandlePulse() {
        withAnimation(
            .easeInOut(duration: 2.5)
            .repeatForever(autoreverses: true)
        ) {
            handlePulse = 1.06
        }
    }
    
    // MARK: - Staggered Button Reveal (Optimized - single animation block)
    private func triggerStaggeredButtonReveal() {
        // Single haptic at start instead of multiple
        HapticManager.shared.impact(style: .light, intensity: 0.4)
        
        // Animate all buttons with staggered timing using a single animation
        withAnimation(.interpolatingSpring(stiffness: 300, damping: 22)) {
            buttonScales = [1.0, 1.0, 1.0, 1.0]
        }
    }
    
    // MARK: - Drag Handle (legacy - kept for compatibility)
    private var dragHandle: some View {
        animatedHandle
    }
    
    // MARK: - Collapsed Content (Full Close Button)
    // P&L uses sharp, mechanical typography - not rounded/playful
    private var collapsedContent: some View {
        // The entire area IS the close button - centered content
        Button(action: {
            if !isClosing {
                HapticManager.shared.buttonPress()
                onClose()
            }
        }) {
            HStack(spacing: 10) {
                if isClosing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .black))
                        .scaleEffect(1.0)
                    Text("CLOSING...")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                } else {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .opacity(0.7)
                    
                    Text("CLOSE")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .opacity(0.7)
                    
                    // P&L - Hidden in Holy Fuck Mode
                    if !settings.holyFuckModeEnabled {
                        Text("\(isProfitable ? "+" : "-")$\(String(format: "%.2f", abs(currentPNL)))")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .monospacedDigit()
                    }
                }
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .disabled(isClosing)
    }
    
    // MARK: - Expanded Content (Full Controls)
    private var expandedContent: some View {
        VStack(spacing: 14) {
            // Info row: Balance | Position | Realized - with staggered reveal
            HStack(spacing: 8) {
                // Balance
                VStack(alignment: .leading, spacing: 3) {
                    Text("BALANCE")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    Text("$\(String(format: "%.2f", balance))")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // Position
                VStack(alignment: .center, spacing: 3) {
                    Text("POSITION")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    Text("$\(String(format: "%.2f", currentPrincipal))")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity)
                
                // Realized P&L (from 50% sells)
                VStack(alignment: .trailing, spacing: 3) {
                    Text("REALIZED")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    Text("\(realizedPNL >= 0 ? "+" : "")$\(String(format: "%.2f", realizedPNL))")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(realizedPNL >= 0 ? greenColor : redColor)
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.white.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.06), lineWidth: 0.5)
            )
            )
            .scaleEffect(buttonScales.indices.contains(0) ? buttonScales[0] : 1.0)
            .opacity(buttonScales.indices.contains(0) ? Double(buttonScales[0]) : 1.0)
            
            // Action buttons: Double Down + Sell 50%
            HStack(spacing: 12) {
                // DOUBLE DOWN (Eggshell bg, green text)
                Button(action: {
                    HapticManager.shared.impact(style: .heavy, intensity: 0.8)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        HapticManager.shared.impact(style: .medium, intensity: 0.4)
                    }
                    onBuyMore()
                }) {
                    HStack(spacing: 8) {
                        if isAddingToPosition {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: greenColor))
                                .scaleEffect(0.8)
                        } else {
                            Image("green-hit-button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 22)
                        }
                        Text("DOUBLE DOWN")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                    }
                    .foregroundColor(greenColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color(red: 0.96, green: 0.95, blue: 0.93))
                            RoundedRectangle(cornerRadius: 14)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.5), Color.clear],
                                        startPoint: .top,
                                        endPoint: .center
                                    )
                                )
                        }
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(greenColor.opacity(canBuyMore ? 0.3 : 0), lineWidth: 1.5)
                    )
                    .shadow(color: greenColor.opacity(canBuyMore ? 0.25 : 0), radius: 10, y: 4)
                    .shadow(color: Color.black.opacity(0.15), radius: 6, y: 3)
                }
                .disabled(!canBuyMore || isClosing)
                .opacity(canBuyMore && !isClosing ? 1.0 : 0.4)
                .scaleEffect(buttonScales.indices.contains(1) ? buttonScales[1] : 1.0)
                .buttonStyle(BounceButtonStyle())
                
                // SELL 50% (Eggshell bg, red text)
                Button(action: {
                    HapticManager.shared.impact(style: .heavy, intensity: 0.8)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        HapticManager.shared.impact(style: .medium, intensity: 0.4)
                    }
                    onSellHalf()
                }) {
                    HStack(spacing: 8) {
                        if isSellingHalf {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: redColor))
                                .scaleEffect(0.8)
                        } else {
                            Image("red-hit-button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 22)
                        }
                        Text("SELL 50%")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                    }
                    .foregroundColor(redColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color(red: 0.96, green: 0.95, blue: 0.93))
                            RoundedRectangle(cornerRadius: 14)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.5), Color.clear],
                                        startPoint: .top,
                                        endPoint: .center
                                    )
                                )
                        }
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(redColor.opacity(canSellHalf ? 0.3 : 0), lineWidth: 1.5)
                    )
                    .shadow(color: redColor.opacity(canSellHalf ? 0.25 : 0), radius: 10, y: 4)
                    .shadow(color: Color.black.opacity(0.15), radius: 6, y: 3)
                }
                .disabled(!canSellHalf || isClosing)
                .opacity(canSellHalf && !isClosing ? 1.0 : 0.4)
                .scaleEffect(buttonScales.indices.contains(2) ? buttonScales[2] : 1.0)
                .buttonStyle(BounceButtonStyle())
            }
            
            // Bottom row: Close + Share
            HStack(spacing: 12) {
                // Close button (accent color fill)
                Button(action: {
                    if !isClosing {
                        HapticManager.shared.impact(style: .heavy, intensity: 1.0)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                            HapticManager.shared.impact(style: .medium, intensity: 0.6)
                        }
                        onClose()
                    }
                }) {
                    HStack(spacing: 10) {
                        if isClosing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .black))
                                .scaleEffect(0.9)
                            Text("CLOSING...")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                        } else {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 20, weight: .semibold))
                            
                            Text("CLOSE")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            
                            // P&L - Hidden in Holy Fuck Mode
                            if !settings.holyFuckModeEnabled {
                                Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", currentPNL))")
                                    .font(.system(size: 20, weight: .black, design: .rounded))
                                    .contentTransition(.numericText())
                            }
                        }
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(accentColor)
                            RoundedRectangle(cornerRadius: 14)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.25), Color.clear, Color.black.opacity(0.1)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        }
                    )
                    .shadow(color: accentColor.opacity(0.5), radius: 12, y: 4)
                    .shadow(color: accentColor.opacity(0.3), radius: 20, y: 8)
                }
                .disabled(isClosing)
                .scaleEffect(buttonScales.indices.contains(3) ? buttonScales[3] : 1.0)
                .buttonStyle(BounceButtonStyle())
                
                // Share button
                Button(action: {
                    HapticManager.shared.impact(style: .medium, intensity: 0.7)
                    onShare()
                }) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 58, height: 58)
                        .background(
                            ZStack {
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.white.opacity(0.08))
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color.white.opacity(0.1), Color.clear],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                            }
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.12), lineWidth: 1)
                        )
                }
                .disabled(isClosing)
                .opacity(isClosing ? 0.4 : 1)
                .scaleEffect(buttonScales.indices.contains(3) ? buttonScales[3] : 1.0)
                .buttonStyle(BounceButtonStyle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }
}

// MARK: - Game-Style Trade Controls (Default Beginner Mode)
/// Clean hierarchy: Risk actions grouped, Escape isolated.
/// Motion explains state changes, not decorates.
struct InlineTradeControls: View {
    let canBuyMore: Bool
    let canSellHalf: Bool
    let isAddingToPosition: Bool
    let isSellingHalf: Bool
    let isClosing: Bool
    let currentPNL: Double
    let currentPrincipal: Double
    let balance: Double
    let realizedPNL: Double
    let onBuyMore: () -> Void
    let onSellHalf: () -> Void
    let onClose: () -> Void
    let onShare: () -> Void
    
    @ObservedObject private var settings = SettingsManager.shared
    @State private var doublePressed = false
    @State private var halfPressed = false
    @State private var closePressed = false
    
    private var isProfitable: Bool { currentPNL >= 0 }
    
    // Dynamic color temperature based on magnitude
    private var accentColor: Color {
        let magnitude = abs((currentPNL / max(currentPrincipal, 1)) * 100)
        if isProfitable {
            // Early trade → neutral green, Big win → shifts through blue to purple
            // Spectrum spans 0% → 1000%: Green (0.38) → Cyan (0.5) → Blue (0.6) → Purple (0.75)
            let hue = min(0.38 + magnitude * 0.00037, 0.75)  // Full spectrum at 1000%
            let saturation = min(0.85 + magnitude * 0.00015, 1.0)
            let brightness = min(0.9 + magnitude * 0.0001, 1.0)
            return Color(hue: hue, saturation: saturation, brightness: brightness)
        } else {
            // Loss: Red
            let saturation = max(0.9 - magnitude * 0.0005, 0.5)
            return Color(hue: 0.02, saturation: saturation, brightness: 0.95)
        }
    }
    
    private var greenColor: Color { Color(red: 0.2, green: 0.85, blue: 0.45) }
    private var redColor: Color { Color(red: 0.95, green: 0.25, blue: 0.35) }
    
    var body: some View {
        VStack(spacing: 16) {
            // ═══════════════════════════════════════
            // RISK ACTIONS - grouped together
            // "Double" and "50%" = same decision weight
            // ═══════════════════════════════════════
            HStack(spacing: 12) {
                // Double Button (Risk More)
                Button(action: {
                    HapticManager.shared.impact(style: .heavy, intensity: 0.9)
                    onBuyMore()
                }) {
                    HStack(spacing: 8) {
                        if isAddingToPosition {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .black))
                                .scaleEffect(0.8)
                        } else {
                            Image("green-hit-button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 22)
                        }
                        
                        Text("Double")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(greenColor)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(LinearGradient(colors: [.white.opacity(0.25), .clear], startPoint: .top, endPoint: .center))
                    )
                    )
                    .shadow(color: greenColor.opacity(canBuyMore ? 0.4 : 0), radius: 10, y: 3)
                    .scaleEffect(doublePressed ? 0.95 : 1.0)
                }
                .disabled(!canBuyMore || isClosing)
                .opacity(canBuyMore && !isClosing ? 1.0 : 0.35)
                .buttonStyle(PlainButtonStyle())
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in withAnimation(.spring(response: 0.1, dampingFraction: 0.6)) { doublePressed = true } }
                        .onEnded { _ in withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { doublePressed = false } }
                )
                
                // 50% Button (De-risk)
                Button(action: {
                    HapticManager.shared.impact(style: .heavy, intensity: 0.9)
                    onSellHalf()
                }) {
                    HStack(spacing: 8) {
                        if isSellingHalf {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image("red-hit-button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 22)
                        }
                        
                        Text("50%")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(redColor)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(LinearGradient(colors: [.white.opacity(0.2), .clear], startPoint: .top, endPoint: .center))
                    )
                    )
                    .shadow(color: redColor.opacity(canSellHalf ? 0.4 : 0), radius: 10, y: 3)
                    .scaleEffect(halfPressed ? 0.95 : 1.0)
                }
                .disabled(!canSellHalf || isClosing)
                .opacity(canSellHalf && !isClosing ? 1.0 : 0.35)
                .buttonStyle(PlainButtonStyle())
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in withAnimation(.spring(response: 0.1, dampingFraction: 0.6)) { halfPressed = true } }
                        .onEnded { _ in withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { halfPressed = false } }
                )
            }
            .padding(.horizontal, 16)
            
            // ═══════════════════════════════════════
            // ESCAPE ACTION - isolated, safer feeling
            // Physically separate from risk actions
            // ═══════════════════════════════════════
                Button(action: {
                    if !isClosing {
                        HapticManager.shared.impact(style: .heavy, intensity: 1.0)
                        onClose()
                    }
                }) {
                    HStack(spacing: 10) {
                        if isClosing {
                            ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: accentColor))
                                .scaleEffect(0.9)
                            Text("CLOSING...")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                        } else {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(accentColor.opacity(0.8))
                            
                            Text("CLOSE")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                        
                        // P&L - Hidden in Holy Fuck Mode
                        if !settings.holyFuckModeEnabled {
                            Text("\(isProfitable ? "+" : "-")$\(String(format: "%.2f", abs(currentPNL)))")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(accentColor)
                                .contentTransition(.numericText())
                        }
                    }
                }
                    .frame(maxWidth: .infinity)
                .frame(height: 58)
                    .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.black.opacity(0.4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(.ultraThinMaterial).opacity(0.15)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(accentColor.opacity(0.4), lineWidth: 1.5)
                )
                .shadow(color: accentColor.opacity(0.2), radius: 12, y: 3)
                .scaleEffect(closePressed ? 0.97 : 1.0)
            }
                .disabled(isClosing)
            .buttonStyle(PlainButtonStyle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in withAnimation(.spring(response: 0.1, dampingFraction: 0.6)) { closePressed = true } }
                    .onEnded { _ in withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { closePressed = false } }
            )
            .padding(.horizontal, 16)
            
            // Screenshot hint (very subtle)
            if SettingsManager.shared.screenshotToCloseEnabled {
                HStack(spacing: 4) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 9, weight: .medium))
                    Text("or screenshot to close")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                }
                .foregroundColor(.white.opacity(0.25))
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 16)
    }
}

// MARK: - Glass Background Modifier
extension View {
    func glassBackground(cornerRadius: CGFloat = 14) -> some View {
        self.background(
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.black.opacity(0.4))
                
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)
                    .opacity(0.3)
                
                // Top highlight
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

// MARK: - Glass Button (Double Down / Sell 50%)
struct GlassButton: View {
    let icon: String
    let label: String
    let accentColor: Color
    let isEnabled: Bool
    let isLoading: Bool
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: accentColor))
                        .scaleEffect(0.8)
                } else {
                    Image(icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 20)
                }
                
                Text(label)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(isEnabled ? accentColor : .white.opacity(0.3))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .glassBackground(cornerRadius: 14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                    .stroke(
                        isEnabled ? accentColor.opacity(0.5) : Color.clear,
                        lineWidth: 1.5
                    )
            )
            .shadow(color: isEnabled ? accentColor.opacity(0.2) : .clear, radius: 8, y: 2)
            .scaleEffect(isPressed ? 0.96 : 1.0)
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.5)
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.12, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}

// MARK: - Glass Icon Button (Share)
struct GlassIconButton: View {
    let systemIcon: String
    let isEnabled: Bool
    var height: CGFloat = 60
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            Image(systemName: systemIcon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 60, height: height)
                .glassBackground(cornerRadius: 18)
                .scaleEffect(isPressed ? 0.96 : 1.0)
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.5)
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.12, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}

// MARK: - Glass Close Button
struct GlassCloseButton: View {
    let pnl: Double
    let isProfitable: Bool
    let accentColor: Color
    let isClosing: Bool
    let glowPulse: CGFloat
    let action: () -> Void
    
    @ObservedObject private var settings = SettingsManager.shared
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            ZStack {
                // Glass background
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color.black.opacity(0.4))
                
                RoundedRectangle(cornerRadius: 18)
                    .fill(.ultraThinMaterial)
                    .opacity(0.3)
                
                // Top highlight
                RoundedRectangle(cornerRadius: 18)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.15), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                
                // Accent border with glow
                RoundedRectangle(cornerRadius: 18)
                    .stroke(accentColor, lineWidth: 2)
                    .shadow(color: accentColor.opacity(glowPulse * 0.5), radius: 8)
                
                // Content
                HStack(spacing: 10) {
                    if isClosing {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: accentColor))
                            .scaleEffect(0.9)
                        Text("CLOSING...")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                    } else {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(accentColor)
                        
                        Text("CLOSE")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.8))
                        
                        // P&L - Hidden in Holy Fuck Mode
                        if !settings.holyFuckModeEnabled {
                            Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", pnl))")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundColor(accentColor)
                                .shadow(color: accentColor.opacity(0.4), radius: 6)
                                .contentTransition(.numericText())
                        }
                    }
                }
            }
            .frame(height: 60)
            .frame(maxWidth: .infinity)
            .shadow(color: accentColor.opacity(0.25), radius: 12, y: 4)
            .scaleEffect(isPressed ? 0.97 : 1.0)
                }
                .disabled(isClosing)
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.12, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}


// MARK: - Bounce Button Style (Satisfying Press Animation)
struct BounceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .brightness(configuration.isPressed ? -0.05 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct ModernSlotContainer: View {
    let title: String
    let value: String?
    let isLocked: Bool
    let isRevealed: Bool
    let isSpinning: Bool
    let accentColor: Color
    var showLockBadge: Bool = false  // Show persistent sealed state during live trade
    var pullSpinSpeed: CGFloat = 0   // 0-1, controls spin speed for pull preview
    var idleValue: String? = nil     // Value to show in idle state (e.g., last trade info)
    
    @State private var revealScale: CGFloat = 0.6
    @State private var revealOpacity: CGFloat = 0
    @State private var glowIntensity: CGFloat = 0
    @State private var lockScale: CGFloat = 0.5
    @State private var shimmerOffset: CGFloat = -1
    @State private var spinOffset: CGFloat = 0
    @State private var currentSpinIndex: Int = 0
    
    // Elastic overshoot animation state
    @State private var elasticScale: CGFloat = 1.0
    @State private var elasticRotation: Double = 0
    
    // Stable random idle value (set once on appear)
    @State private var stableIdleValue: String = ""
    
    // Ambient "alive" animations (when idle)
    @State private var breathScale: CGFloat = 1.0
    @State private var idleGlowPulse: CGFloat = 0.3
    @State private var idleShimmerOffset: CGFloat = -1.5
    @State private var isIdleShimmering: Bool = false
    
    // Idle spin-down animation
    @State private var idleSpinOffset: CGFloat = 0
    @State private var nextIdleValue: String = ""
    
    
    
    // Spinning symbols for each slot type (leverage shows actual values from backend: 10x-50x)
    private var spinSymbols: [String] {
        switch title {
        case "ASSET":
            return ["DOGE", "BTC", "ETH", "SOL", "DOGE", "BTC", "ETH", "SOL"]
        case "LEVERAGE":
            return ["10x", "15x", "20x", "25x", "30x", "40x", "50x", "100x"]
        case "SIDE":
            return ["LONG", "SHORT", "LONG", "SHORT", "LONG", "SHORT"]
        default:
            return ["???"]
        }
    }
    
    // Random idle display value for each slot type
    private var idleDisplayValue: String {
        switch title {
        case "ASSET":
            return ["BTC", "ETH", "SOL", "DOGE"].randomElement() ?? "BTC"
        case "LEVERAGE":
            return [500, 600, 700, 800, 900, 1000].map { "\($0)x" }.randomElement() ?? "750x"
        case "SIDE":
            return ["LONG", "SHORT"].randomElement() ?? "LONG"
        default:
            return "???"
        }
    }
    
    var body: some View {
        VStack(spacing: AdaptiveLayout.fineScaled(6)) {
            // Title
            Text(title)
                .font(.system(size: AdaptiveLayout.slotTitleFontSize, weight: .black, design: .rounded))
                .tracking(1.5)
                .foregroundColor(.white.opacity(0.7))
            
            // Slot container with ambient life
            ZStack {
                // Soft ambient glow when IDLE (breathing pulse)
                if !isSpinning && !isLocked && !isRevealed {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(accentColor)
                        .blur(radius: 18)
                        .opacity(idleGlowPulse * 0.4)
                        .scaleEffect(1.15)
                }
                
                // Glow when locked/revealed
                if isLocked || isRevealed {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(accentColor)
                        .blur(radius: 14)
                        .opacity(glowIntensity * 0.6)
                        .scaleEffect(1.1)
                }
                
                // Dark glass container with premium shadows
                ZStack {
                    // Base fill
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.black.opacity(0.5))
                    
                    // Frosted glass layer
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.ultraThinMaterial)
                        .opacity(0.3)
                    
                    // Inner top highlight
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity((isLocked || isRevealed) ? 0.08 : 0.04), location: 0),
                                    .init(color: Color.clear, location: 0.4)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    
                    // Accent color inner glow when active
                    if isLocked || isRevealed {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                RadialGradient(
                                    colors: [accentColor.opacity(0.15), Color.clear],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: 60
                                )
                            )
                    }
                }
                .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                .shadow(color: Color.black.opacity(0.4), radius: 12, x: 0, y: 6)
                .shadow(color: (isLocked || isRevealed) ? accentColor.opacity(0.25) : Color.clear, radius: 16, x: 0, y: 4)
                
                // Content - SINGLE CENTERED LOCK (same style for spin lock and live trade)
                VStack(spacing: 0) {
                    Spacer()
                    
                    // Symbol display with spinning effect
                    ZStack {
                        if isRevealed, let displayValue = value {
                            // Revealed value (only when trade closes and reveals) - one by one
                            Text(displayValue)
                                .font(.system(size: AdaptiveLayout.slotValueFontSize, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: accentColor, radius: 10)
                                .scaleEffect(revealScale)
                                .opacity(revealOpacity)
                        } else if isSpinning {
                            // Rolling/spinning text - speed varies with pull progress
                            SpinningText(symbols: spinSymbols, isSpinning: isSpinning, speedMultiplier: max(0.3, pullSpinSpeed > 0 ? pullSpinSpeed : 1.0))
                        } else if (isLocked && !isRevealed) || showLockBadge || value != nil {
                            // LOCKED STATE: Show lock when locked, during live trade, OR when has value but not yet revealed
                            // This prevents "HIT" from flashing during unlock animation
                            ZStack {
                                // Blurred value behind (if available)
                                if let actualValue = value {
                                    Text(actualValue)
                                        .font(.system(size: AdaptiveLayout.slotValueFontSize, weight: .black, design: .rounded))
                                        .foregroundColor(.white.opacity(0.5))
                                        .blur(radius: 10)
                                }
                                
                                // Single centered lock icon
                                Image(systemName: "lock.fill")
                                    .font(.system(size: AdaptiveLayout.fineScaled(22), weight: .bold))
                                    .foregroundColor(.cyan)
                                    .shadow(color: .cyan.opacity(0.6), radius: 6)
                                    .scaleEffect(showLockBadge ? 1.0 : lockScale)
                                    .contentTransition(.symbolEffect(.replace))
                                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: isLocked)
                            }
                            .transition(.scale.combined(with: .opacity))
                        } else {
                            // Idle state - show last trade value if available, otherwise placeholder
                            Text(idleValue ?? "???")
                                .font(.system(size: AdaptiveLayout.slotValueFontSize, weight: .black, design: .rounded))
                                .foregroundColor(.white.opacity(0.7))
                        }
                    }
                    
                    Spacer()
                }
                .padding(.vertical, AdaptiveLayout.fineScaled(8))
                
                // Shimmer effect when spinning
                if isSpinning {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0),
                                    Color.white.opacity(0.2),
                                    Color.white.opacity(0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .offset(x: shimmerOffset * 100)
                        .mask(RoundedRectangle(cornerRadius: 16))
                }
                
                // Occasional shimmer sweep when IDLE (like glass catching light)
                if !isSpinning && !isLocked && isIdleShimmering {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0),
                                    Color.white.opacity(0.12),
                                    accentColor.opacity(0.08),
                                    Color.white.opacity(0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .offset(x: idleShimmerOffset * 80)
                        .mask(RoundedRectangle(cornerRadius: 16))
                }
            }
            .frame(width: AdaptiveLayout.slotWidth, height: AdaptiveLayout.slotHeight)
            // Apply elastic scale and rotation (for lock animation)
            .scaleEffect(elasticScale * breathScale)  // Combine with breathing
            .rotationEffect(.degrees(elasticRotation))
        }
        .onChange(of: isSpinning) { oldValue, spinning in
            if spinning {
                withAnimation(.linear(duration: 0.6).repeatForever(autoreverses: false)) {
                    shimmerOffset = 1
                }
            } else {
                shimmerOffset = -1
            }
        }
        .onChange(of: isLocked) { oldValue, locked in
            if locked {
                // Use advanced haptics for slot lock
                AdvancedHaptics.shared.playSlotLockPattern(slotIndex: getSlotIndex())
                
                // Elastic overshoot animation
                performElasticLockAnimation()
                
                withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) {
                    lockScale = 1.2
                    glowIntensity = 1.0
                }
                withAnimation(.spring(response: 0.2, dampingFraction: 0.6).delay(0.08)) {
                    lockScale = 1.0
                }
            }
        }
        .onChange(of: isRevealed) { oldValue, revealed in
            if revealed {
                HapticManager.shared.slotReveal()
                withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) {
                    revealScale = 1.1
                    revealOpacity = 1.0
                    glowIntensity = 1.0
                }
                withAnimation(.spring(response: 0.2, dampingFraction: 0.6).delay(0.1)) {
                    revealScale = 1.0
                }
            } else {
                revealScale = 0.6
                revealOpacity = 0
                glowIntensity = 0
            }
        }
        .onAppear {
            startAmbientAnimations()
        }
    }
    
    // MARK: - Ambient "Alive" Animations
    private func startAmbientAnimations() {
        // All idle animations disabled for fully static display
        // The slots will show last trade info or placeholder values statically
    }
    
    private func scheduleIdleShimmer() {
        // Random delay between 4-8 seconds, staggered by slot index
        let baseDelay = Double.random(in: 4.0...8.0) + Double(getSlotIndex()) * 0.5
        
        DispatchQueue.main.asyncAfter(deadline: .now() + baseDelay) {
            // Only shimmer if still idle
            guard !isSpinning && !isLocked && !isRevealed else {
                scheduleIdleShimmer()  // Reschedule for later
                return
            }
            
            // Start shimmer
            isIdleShimmering = true
            idleShimmerOffset = -1.5
            
            withAnimation(.easeInOut(duration: 0.8)) {
                idleShimmerOffset = 1.5
            }
            
            // End shimmer and schedule next
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                isIdleShimmering = false
                idleShimmerOffset = -1.5
                scheduleIdleShimmer()  // Schedule next shimmer
            }
        }
    }
    
    private func scheduleIdleSpinDown() {
        // Random delay between 5-12 seconds, staggered by slot index
        let slotOffset = Double(getSlotIndex()) * 1.5
        let baseDelay = Double.random(in: 5.0...12.0) + slotOffset
        
        DispatchQueue.main.asyncAfter(deadline: .now() + baseDelay) {
            // Only spin if truly idle
            guard !self.isSpinning && !self.isLocked && !self.isRevealed && self.value == nil else {
                self.scheduleIdleSpinDown()
                return
            }
            
            // Pick next value (different from current)
            var newValue = self.idleDisplayValue
            var attempts = 0
            while newValue == self.stableIdleValue && attempts < 5 {
                newValue = self.idleDisplayValue
                attempts += 1
            }
            self.nextIdleValue = newValue
            
            // Haptic feedback
            HapticManager.shared.selectionChanged()
            
            // Animate scroll UP (negative offset reveals next value below)
            let scrollDistance: CGFloat = -(AdaptiveLayout.slotValueFontSize + 8)
            
            withAnimation(.interpolatingSpring(stiffness: 180, damping: 16)) {
                self.idleSpinOffset = scrollDistance
            }
            
            // After animation, swap values and reset offset instantly
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                // Swap without animation
                self.stableIdleValue = self.nextIdleValue
                self.nextIdleValue = ""
                self.idleSpinOffset = 0
                
                // Schedule next spin
                self.scheduleIdleSpinDown()
            }
        }
    }
    
    // MARK: - Elastic Lock Animation
    private func performElasticLockAnimation() {
        let overshootAmount: CGFloat = 0.12
        let bounceDecay: CGFloat = 0.55
        
        // Phase 1: Overshoot scale up
        withAnimation(.easeOut(duration: 0.08)) {
            elasticScale = 1.0 + overshootAmount
            elasticRotation = 3
        }
        
        // Phase 2: Bounce back past center
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.easeOut(duration: 0.06)) {
                elasticScale = 1.0 - overshootAmount * bounceDecay * 0.5
                elasticRotation = -2
            }
        }
        
        // Phase 3: Second smaller overshoot
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.easeOut(duration: 0.05)) {
                elasticScale = 1.0 + overshootAmount * bounceDecay * bounceDecay
                elasticRotation = 1
            }
        }
        
        // Phase 4: Settle to center
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.19) {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.8)) {
                elasticScale = 1.0
                elasticRotation = 0
            }
        }
    }
    
    // MARK: - Get Slot Index (for haptic intensity)
    private func getSlotIndex() -> Int {
        switch title {
        case "ASSET": return 0
        case "LEVERAGE": return 1
        case "SIDE": return 2
        default: return 0
        }
    }
}

// MARK: - Spinning Text Animation (with Slot Machine Physics)
struct SpinningText: View {
    let symbols: [String]
    let isSpinning: Bool
    var speedMultiplier: CGFloat = 1.0  // 0.3 (slow) to 1.0 (fast)
    var onLockComplete: (() -> Void)? = nil  // Callback when lock animation finishes
    
    @State private var currentIndex: Int = 0
    @State private var offset: CGFloat = 0
    @State private var timer: Timer?
    @State private var velocity: CGFloat = 0  // For physics-based deceleration
    @State private var isDecelerating: Bool = false
    @State private var lockBounceOffset: CGFloat = 0  // Elastic overshoot on lock
    @State private var wasSpinning: Bool = false  // Track previous spin state for seamless transitions
    @State private var hasActiveSpinTimer: Bool = false  // Prevent multiple timers
    
    private var lineHeight: CGFloat { AdaptiveLayout.fineScaled(24) }
    
    // Physics constants for realistic slot machine feel
    private let maxVelocity: CGFloat = 25  // Initial spin speed
    private let friction: CGFloat = 0.92   // Deceleration rate (lower = faster stop)
    private let bounceOvershoot: CGFloat = 0.15  // How much to overshoot (15%)
    private let bounceDamping: CGFloat = 0.6  // Bounce spring damping
    
    // Interval scales inversely with speed (faster = shorter interval)
    private var interval: TimeInterval {
        let baseInterval: TimeInterval = 0.08
        let maxInterval: TimeInterval = 0.25
        return baseInterval + (maxInterval - baseInterval) * (1 - speedMultiplier)
    }
    
    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                // Previous symbol (scrolling out)
                Text(symbols[(currentIndex - 1 + symbols.count) % symbols.count])
                    .font(.system(size: AdaptiveLayout.slotValueFontSize - 2, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.3))
                    .frame(height: lineHeight)
                
                // Current symbol
                Text(symbols[currentIndex])
                    .font(.system(size: AdaptiveLayout.slotValueFontSize, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(height: lineHeight)
                
                // Next symbol (scrolling in)
                Text(symbols[(currentIndex + 1) % symbols.count])
                    .font(.system(size: AdaptiveLayout.slotValueFontSize - 2, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.3))
                    .frame(height: lineHeight)
            }
            .offset(y: offset + lockBounceOffset)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
        }
        .frame(height: AdaptiveLayout.fineScaled(30))
        // Gradient mask for seamless fade at edges (no visible box)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white, location: 0.2),
                    .init(color: .white, location: 0.8),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .onAppear {
            if isSpinning && !hasActiveSpinTimer {
                // Randomize starting index to create illusion of continuous spinning
                // This masks any visual discontinuity when view is recreated
                currentIndex = Int.random(in: 0..<symbols.count)
                // Start immediately at full speed for seamless transition
                startSpinning()
            }
        }
        .onDisappear {
            timer?.invalidate()
            hasActiveSpinTimer = false
        }
        .onChange(of: isSpinning) { oldValue, spinning in
            if spinning {
                // Only start spinning if we don't already have an active timer
                // This prevents jarring restart when transitioning from pull-preview to actual spin
                if !hasActiveSpinTimer {
                startSpinning()
                }
                // If already spinning (from pull preview), just update the speed smoothly
                // The timer will pick up the new interval on next tick
            } else {
                // Slot is locking - start deceleration with elastic bounce
                startDeceleration()
            }
            wasSpinning = spinning
        }
        .onChange(of: speedMultiplier) { oldSpeed, newSpeed in
            // Only adjust spinning if speed is INCREASING (pull is getting faster)
            // Don't restart animation when speed decreases (transitioning to actual spin)
            // This prevents the jarring restart during pull-to-spin handoff
            if isSpinning && !isDecelerating && newSpeed > oldSpeed && !hasActiveSpinTimer {
                startSpinning()
            }
            // For decreasing speed, just let the current timer continue
            // The animation will naturally adjust on the next tick
        }
    }
    
    private func startSpinning() {
        timer?.invalidate()
        isDecelerating = false
        lockBounceOffset = 0
        hasActiveSpinTimer = true
        velocity = maxVelocity * speedMultiplier
        
        let currentInterval = interval
        timer = Timer.scheduledTimer(withTimeInterval: currentInterval, repeats: true) { _ in
            withAnimation(.linear(duration: currentInterval)) {
                offset = -lineHeight
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + currentInterval) {
                currentIndex = (currentIndex + 1) % symbols.count
                offset = 0
            }
        }
    }
    
    // MARK: - Physics-Based Deceleration with Elastic Bounce
    private func startDeceleration() {
        timer?.invalidate()
        hasActiveSpinTimer = false
        isDecelerating = true
        velocity = maxVelocity * 0.7  // Start deceleration from current speed
        
        // Deceleration phase - slow down over several frames
        var frameCount = 0
        let decelerationTimer = Timer.scheduledTimer(withTimeInterval: 1/60, repeats: true) { timer in
            frameCount += 1
            velocity *= friction
            
            // Accumulate offset
            offset -= velocity * 0.3
            
            // When velocity is low enough and offset crosses threshold, snap to next symbol
            if abs(offset) >= lineHeight {
                currentIndex = (currentIndex + 1) % symbols.count
                offset = offset.truncatingRemainder(dividingBy: lineHeight)
            }
            
            // Stop deceleration when velocity is negligible
            if velocity < 0.5 || frameCount > 60 {
                timer.invalidate()
                
                // Final snap with elastic bounce
                performElasticBounce()
            }
        }
        
        RunLoop.main.add(decelerationTimer, forMode: .common)
    }
    
    // MARK: - Elastic Bounce (overshoot and settle)
    private func performElasticBounce() {
        // Snap to nearest symbol position
        let nearestOffset = round(offset / lineHeight) * lineHeight
        offset = nearestOffset
        
        // If we need to advance to next symbol
        if abs(nearestOffset) >= lineHeight * 0.5 {
            currentIndex = (currentIndex + 1) % symbols.count
            offset = 0
        }
        
        // Overshoot animation - go past then bounce back
        let overshootAmount = lineHeight * bounceOvershoot
        
        // Phase 1: Overshoot down
        withAnimation(.easeOut(duration: 0.08)) {
            lockBounceOffset = -overshootAmount
        }
        
        // Phase 2: Bounce back up past center
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.spring(response: 0.15, dampingFraction: bounceDamping)) {
                lockBounceOffset = overshootAmount * 0.4
            }
        }
        
        // Phase 3: Settle to center
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.12, dampingFraction: 0.8)) {
                lockBounceOffset = 0
                offset = 0
            }
            
            // Notify completion
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                onLockComplete?()
            }
        }
        
        // Play spatial audio for this slot position
        // SpatialAudioManager.shared.playSlotLockSequence(slotIndex: currentSlotIndex)
    }
}


// MARK: - Live Market Indicator
struct LiveMarketIndicator: View {
    let isTradeActive: Bool
    @State private var countdown: Double = 1.5
    @State private var timerTask: Task<Void, Never>?
    @State private var dotScale: CGFloat = 1.0
    @State private var dotOpacity: CGFloat = 1.0
    
    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(Color.red).frame(width: 8, height: 8)
                Circle().fill(Color.red).frame(width: 8, height: 8)
                    .scaleEffect(dotScale).opacity(dotOpacity)
            }
            
            Text("LIVE")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .tracking(1)
                .foregroundColor(.white.opacity(0.8))
            
            Spacer()
            
            if isTradeActive {
                    Text("\(String(format: "%.1f", countdown))s")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
            }
                }
        .padding(.horizontal, 8)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                dotScale = 2.5
                dotOpacity = 0
            }
        }
        .onChange(of: isTradeActive) { oldValue, active in
            if active { startTimer() } else { stopTimer() }
        }
    }
    
    private func startTimer() {
        stopTimer()
        countdown = 1.5
        timerTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                await MainActor.run {
                    countdown -= 0.1
                    if countdown <= 0 { countdown = 1.5 }
                }
            }
        }
    }
    
    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }
}


// MARK: - How It Works Popup
struct HowItWorksPopup: View {
    @Binding var isPresented: Bool
    @State private var currentPage = 0
    
    private let pages = [
        HowItWorksPage(
            title: "The Slots",
            items: [
                HowItWorksItem(
                    icon: "🎰",
                    title: "ASSET",
                    description: "Random crypto asset (DOGE, BTC, ETH, SOL)",
                    accentColor: Color(red: 1.0, green: 0.45, blue: 0.4)
                ),
                HowItWorksItem(
                    icon: "⚡",
                    title: "LEVERAGE",
                    description: "10x to 50x multiplier on your bet",
                    accentColor: Color(red: 1.0, green: 0.75, blue: 0.3)
                ),
                HowItWorksItem(
                    icon: "📈",
                    title: "SIDE",
                    description: "LONG (price up = profit) or SHORT (price down = profit)",
                    accentColor: Color(red: 0.4, green: 0.85, blue: 1.0)
                )
            ]
        ),
        HowItWorksPage(
            title: "Playing",
            items: [
                HowItWorksItem(
                    icon: "🎯",
                    title: "SPIN",
                    description: "Tap the button to spin with your bet amount",
                    accentColor: .white
                ),
                HowItWorksItem(
                    icon: "⏱️",
                    title: "LIVE TRADE",
                    description: "Watch your position in real-time with live prices",
                    accentColor: Color(red: 0.3, green: 0.95, blue: 0.55)
                ),
                HowItWorksItem(
                    icon: "💰",
                    title: "P&L",
                    description: "Your profit or loss updates every tick",
                    accentColor: Color(red: 0.3, green: 0.95, blue: 0.55)
                )
            ]
        ),
        HowItWorksPage(
            title: "During Trade",
            items: [
                HowItWorksItem(
                    icon: "green-hit",
                    title: "ADD",
                    description: "Add more to your position at your bet amount",
                    accentColor: Color(red: 0.2, green: 0.95, blue: 0.5)
                ),
                HowItWorksItem(
                    icon: "red-hit",
                    title: "50%",
                    description: "Sell half your position to lock in partial P&L",
                    accentColor: Color(red: 1.0, green: 0.35, blue: 0.35)
                ),
                HowItWorksItem(
                    icon: "✖️",
                    title: "CLOSE",
                    description: "Tap to close and lock in your current P&L",
                    accentColor: .white
                )
            ]
        ),
        HowItWorksPage(
            title: "Share",
            items: [
                HowItWorksItem(
                    icon: "📸",
                    title: "SCREENSHOT",
                    description: "Take a screenshot to instantly close your position",
                    accentColor: .white
                ),
                HowItWorksItem(
                    icon: "🎬",
                    title: "CLIP IT",
                    description: "Record a video clip of your trade to share",
                    accentColor: Color(red: 0.4, green: 0.85, blue: 1.0)
                ),
                HowItWorksItem(
                    icon: "📊",
                    title: "SHARE P&L",
                    description: "Share an image of your trade results",
                    accentColor: Color(red: 1.0, green: 0.75, blue: 0.3)
                )
            ]
        )
    ]
    
    var body: some View {
        ZStack {
            // Dimmed background
            if isPresented {
                Color.black.opacity(0.75)
                    .ignoresSafeArea()
                    .onTapGesture {
                        HapticManager.shared.buttonPress()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            isPresented = false
                        }
                    }
                    .transition(.opacity)
            }
            
            // Popup panel
            if isPresented {
                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Text("How it works")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        
                        Spacer()
                        
                        Button(action: {
                            HapticManager.shared.buttonPress()
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                isPresented = false
                            }
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white.opacity(0.6))
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color.white.opacity(0.1)))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 16)
                    
                    // Page content with page curl style
                    TabView(selection: $currentPage) {
                        ForEach(0..<pages.count, id: \.self) { index in
                            HowItWorksPageView(page: pages[index])
                                .tag(index)
                                // Add subtle rotation effect based on index for depth
                                .rotation3DEffect(
                                    .degrees(currentPage == index ? 0 : (index < currentPage ? -5 : 5)),
                                    axis: (x: 0, y: 1, z: 0),
                                    perspective: 0.8
                                )
                                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: currentPage)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(height: 320)
                    .onChange(of: currentPage) { _, _ in
                        HapticManager.shared.selectionChanged()
                    }
                    
                    // Page dots
                    HStack(spacing: 8) {
                        ForEach(0..<pages.count, id: \.self) { index in
                            Circle()
                                .fill(currentPage == index ? Color.white : Color.white.opacity(0.3))
                                .frame(width: 8, height: 8)
                                .onTapGesture {
                                    HapticManager.shared.selectionChanged()
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        currentPage = index
                                    }
                                }
                        }
                    }
                    .padding(.vertical, 16)
                    
                    // Got it button
                    Button(action: {
                        HapticManager.shared.buttonPress()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            isPresented = false
                        }
                    }) {
                        Text("Got it")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.white)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
                .background(
                    RoundedRectangle(cornerRadius: 28)
                        .fill(Color.black.opacity(0.85))
                        .background(
                            RoundedRectangle(cornerRadius: 28)
                                .fill(.ultraThinMaterial)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 28)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )
                )
                .padding(.horizontal, 24)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isPresented)
    }
}

// MARK: - How It Works Data Structures
struct HowItWorksPage {
    let title: String
    let items: [HowItWorksItem]
}

struct HowItWorksItem {
    let icon: String
    let title: String
    let description: String
    let accentColor: Color
}

// MARK: - How It Works Page View
struct HowItWorksPageView: View {
    let page: HowItWorksPage
    
    var body: some View {
        VStack(spacing: 16) {
            // Page title
            Text(page.title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .tracking(1.5)
                .foregroundColor(.white.opacity(0.5))
                .padding(.bottom, 4)
            
            // Items
            ForEach(0..<page.items.count, id: \.self) { index in
                HowItWorksItemView(item: page.items[index])
            }
            
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - How It Works Item View
struct HowItWorksItemView: View {
    let item: HowItWorksItem
    
    var body: some View {
        HStack(spacing: 14) {
            // Icon with colored background
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(item.accentColor.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                // Check for special image icons
                if item.icon == "green-hit" {
                    Image("green-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 28, height: 28)
                } else if item.icon == "red-hit" {
                    Image("red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 28, height: 28)
                } else {
                    Text(item.icon)
                        .font(.system(size: 20))
                }
            }
            
            // Text content
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(item.accentColor)
                
                Text(item.description)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(item.accentColor.opacity(0.2), lineWidth: 1)
                )
        )
    }
}
