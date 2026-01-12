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
                    pullSpinSpeed: pullProgress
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
                    pullSpinSpeed: pullProgress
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
                    pullSpinSpeed: pullProgress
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
                        // Lock icon
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10, weight: .bold))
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

// MARK: - Floating PNL Display (Focus Mode - large, no container)
struct FloatingPNLDisplay: View {
    let pnl: Double
    let pnlPercent: Double
    let elapsedTime: TimeInterval
    var betAmount: Double = 100
    
    // Smooth interpolated display value
    @State private var displayedPNL: Double = 0
    @State private var targetPNL: Double = 0
    
    // Very subtle micro-fluctuation (feels alive without being fake)
    @State private var microPhase: Double = 0
    
    private var isProfitable: Bool { displayedPNL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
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
        // 60fps smooth interpolation
        TimelineView(.animation(minimumInterval: 1/60)) { timeline in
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
            
                // PNL - smooth fluid interpolation with subtle micro-movement
            HStack(spacing: 0) {
                Text(displayedPNL >= 0 ? "+" : "-")
                        .font(.system(size: AdaptiveLayout.prominentScaled(46), weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text("$")
                        .font(.system(size: AdaptiveLayout.prominentScaled(46), weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(String(format: "%.2f", abs(displayedPNL)))
                        .font(.system(size: AdaptiveLayout.prominentScaled(46), weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .contentTransition(.numericText())
            }
                // Light drop shadow only
                .shadow(color: .black.opacity(0.5), radius: 3, y: 2)
            
            // Percentage
                HStack(spacing: 3) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 14, weight: .bold))
                Text(String(format: "%.1f%%", abs(pnlPercent)))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
            }
            .foregroundColor(accentColor)
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
        }
            .onChange(of: timeline.date) { _, _ in
                updateDisplay()
            }
        }
        .onChange(of: pnl) { oldValue, newValue in
            targetPNL = newValue
        }
        .onAppear {
            displayedPNL = pnl
            targetPNL = pnl
            microPhase = Double.random(in: 0...(.pi * 2))
        }
    }
    
    // MARK: - Update Display (smooth interpolation + subtle micro-fluctuation)
    private func updateDisplay() {
        // Smooth interpolation towards target (12% per frame)
        let basePNL = displayedPNL + (targetPNL - displayedPNL) * 0.12
        
        // Very subtle micro-fluctuation (±0.01 cents, imperceptible but alive)
        // Only adds movement in the last decimal place
        microPhase += 0.08
        let microNoise = sin(microPhase) * 0.005 + sin(microPhase * 1.7) * 0.003
        
        displayedPNL = basePNL + microNoise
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
    let onBuyMore: () -> Void
    let onSellHalf: () -> Void
    let onClose: () -> Void
    let onShare: () -> Void
    
    // External control for expansion state
    @Binding var isExpanded: Bool
    @State private var dragOffset: CGFloat = 0
    @State private var lastDragValue: CGFloat = 0
    @State private var isDragging: Bool = false
    @State private var lastHapticStep: Int = 0  // Track haptic steps during drag
    @State private var handlePulse: CGFloat = 1.0
    @State private var handleGlow: CGFloat = 0.5
    @State private var contentRevealProgress: CGFloat = 0  // 0 = collapsed, 1 = expanded
    @State private var buttonScales: [CGFloat] = [0.8, 0.8, 0.8, 0.8]  // Staggered button animations
    
    private var isProfitable: Bool { currentPNL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    private var greenColor: Color { Color(red: 0.1, green: 0.65, blue: 0.35) }
    private var redColor: Color { Color(red: 0.9, green: 0.3, blue: 0.3) }
    
    // Drawer heights
    private let collapsedHeight: CGFloat = 105
    private let expandedHeight: CGFloat = 290
    
    // Haptic steps - creates satisfying "clicking" feel during drag
    private let hapticStepSize: CGFloat = 25  // Fire haptic every 25 points
    
    // Drag progress (0 to 1) for visual feedback
    private var dragProgress: CGFloat {
        let maxDrag: CGFloat = expandedHeight - collapsedHeight
        return min(dragOffset / maxDrag, 1.0)
    }
    
    private var currentHeight: CGFloat {
        let baseHeight = isExpanded ? expandedHeight : collapsedHeight
        // Add rubber-banding effect with diminishing returns
        let rubberBandFactor: CGFloat = 0.4
        if !isExpanded {
            // Expanding: height increases as we drag up
            let expandAmount = dragOffset * rubberBandFactor
            return min(expandedHeight, baseHeight + expandAmount)
        } else {
            // Collapsing: height decreases as we drag down
            let collapseAmount = dragOffset * rubberBandFactor
            return max(collapsedHeight, baseHeight - collapseAmount)
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Unified content with crossfade
            ZStack {
                // COLLAPSED STATE
                VStack(spacing: 12) {
                    // Animated drag handle with glow
                    animatedHandle
                    
                    // Swipe hint with fade
                    if !isClosing {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 10, weight: .bold))
                                .offset(y: isDragging ? -2 : 0)
                            Text("SWIPE UP FOR MORE")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .tracking(1.5)
                            Image(systemName: "chevron.up")
                                .font(.system(size: 10, weight: .bold))
                                .offset(y: isDragging ? -2 : 0)
                        }
                        .foregroundColor(.white.opacity(isDragging ? 1.0 : 0.6))
                        .shadow(color: .black.opacity(0.4), radius: 2, y: 1)
                        .animation(.easeOut(duration: 0.2), value: isDragging)
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 12)
                .opacity(isExpanded ? 0.0 : Double(1.0 - dragProgress * 0.5))
                .offset(y: isExpanded ? -20 : 0)
                
                // EXPANDED STATE handle
                if isExpanded || dragProgress > 0.3 {
                    VStack {
                        animatedHandle
                            .padding(.top, 10)
                        Spacer()
                    }
                    .opacity(isExpanded ? 1 : dragProgress)
                }
            }
            .frame(height: 45)
            
            // Content area
            ZStack {
                // Collapsed content (close button)
                if !isExpanded {
                    collapsedContent
                        .frame(maxWidth: .infinity)
                        .frame(height: 70)
                        .background(
                            RoundedRectangle(cornerRadius: 24)
                                .fill(accentColor)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 24)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.2), Color.clear, Color.black.opacity(0.15)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                )
                                .shadow(color: accentColor.opacity(0.5), radius: 16 + dragProgress * 8, y: 4)
                        )
                        .scaleEffect(1.0 - dragProgress * 0.05)
                        .opacity(1.0 - dragProgress * 0.8)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                }
                
                // Expanded content with staggered reveal
                if isExpanded || dragProgress > 0.2 {
                    expandedContent
                        .opacity(isExpanded ? 1 : max(0, (dragProgress - 0.2) / 0.8))
                        .offset(y: isExpanded ? 0 : 30 * (1 - dragProgress))
                }
            }
        }
        .frame(height: currentHeight)
        .background(
            // Animated background with smooth morph
            ZStack {
                // Dark glass background - always present, opacity changes
                UnevenRoundedRectangle(
                    topLeadingRadius: 28 + dragProgress * 4,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 28 + dragProgress * 4
                )
                .fill(Color(red: 0.06, green: 0.06, blue: 0.08).opacity(isExpanded || dragProgress > 0.1 ? 1 : 0))
                
                // Frosted glass overlay
                UnevenRoundedRectangle(
                    topLeadingRadius: 28 + dragProgress * 4,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 28 + dragProgress * 4
                )
                .fill(.ultraThinMaterial)
                .opacity((isExpanded ? 0.15 : dragProgress * 0.15))
                
                // Top edge highlight (premium feel)
                UnevenRoundedRectangle(
                    topLeadingRadius: 28 + dragProgress * 4,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 28 + dragProgress * 4
                )
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.2 + dragProgress * 0.1),
                            Color.white.opacity(0.05),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .opacity(isExpanded || dragProgress > 0.1 ? 1 : 0)
            }
        )
        // Dynamic shadow that responds to state
        .shadow(
            color: isExpanded ? .black.opacity(0.6) : accentColor.opacity(0.3 + dragProgress * 0.2),
            radius: isExpanded ? 30 : 15 + dragProgress * 15,
            y: -5 - dragProgress * 5
        )
        .gesture(
            DragGesture(minimumDistance: 5)
                .onChanged { value in
                    isDragging = true
                    let delta = value.translation.height - lastDragValue
                    lastDragValue = value.translation.height
                    
                    // Calculate drag offset with direction awareness
                    if !isExpanded {
                        // When collapsed, dragging up should expand
                        dragOffset = max(0, -value.translation.height)
                    } else {
                        // When expanded, dragging down should collapse
                        dragOffset = max(0, value.translation.height)
                    }
                    
                    // Progressive haptic feedback - clicks at each step
                    let currentStep = Int(dragOffset / hapticStepSize)
                    if currentStep > lastHapticStep {
                        // Going up in steps - progressively stronger haptics
                        let intensity = min(1.0, 0.3 + Double(currentStep) * 0.15)
                        HapticManager.shared.impact(style: currentStep > 3 ? .medium : .light, intensity: intensity)
                        lastHapticStep = currentStep
                    } else if currentStep < lastHapticStep {
                        // Going back down - lighter haptics
                        HapticManager.shared.impact(style: .soft, intensity: 0.2)
                        lastHapticStep = currentStep
                    }
                    
                    // Animate handle glow based on drag
                    withAnimation(.easeOut(duration: 0.1)) {
                        handleGlow = 0.5 + dragProgress * 0.5
                    }
                }
                .onEnded { value in
                    isDragging = false
                    lastDragValue = 0
                    lastHapticStep = 0
                    
                    let velocity = value.predictedEndTranslation.height - value.translation.height
                    let shouldExpand = !isExpanded && (dragOffset > 50 || velocity < -150)
                    let shouldCollapse = isExpanded && (dragOffset > 50 || velocity > 150)
                    
                    // Satisfying completion haptic
                    if shouldExpand || shouldCollapse {
                        // Strong "thunk" haptic for state change
                        HapticManager.shared.impact(style: .heavy, intensity: 0.9)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            HapticManager.shared.impact(style: .medium, intensity: 0.5)
                        }
                    } else {
                        // Soft bounce-back haptic
                        HapticManager.shared.impact(style: .soft, intensity: 0.3)
                    }
                    
                    // Smooth spring animation for state change
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75, blendDuration: 0.1)) {
                        if shouldExpand {
                            isExpanded = true
                            triggerStaggeredButtonReveal()
                        } else if shouldCollapse {
                            isExpanded = false
                        }
                        dragOffset = 0
                        handleGlow = 0.5
                    }
                }
        )
        // Handle pulse animation on appear
        .onAppear {
            startHandlePulse()
        }
        .onChange(of: isExpanded) { oldValue, newValue in
            if newValue {
                // Expanding - trigger staggered animations
                triggerStaggeredButtonReveal()
            } else {
                // Collapsing - reset button scales
                buttonScales = [0.8, 0.8, 0.8, 0.8]
            }
        }
    }
    
    // MARK: - Animated Handle with Glow
    private var animatedHandle: some View {
        ZStack {
            // Glow layer
            Capsule()
                .fill(accentColor.opacity(handleGlow * 0.6))
                .blur(radius: 8)
                .frame(width: 44, height: 8)
                .scaleEffect(handlePulse)
            
            // Main handle
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.7 + handleGlow * 0.3),
                            Color.white.opacity(0.4 + handleGlow * 0.2)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 40, height: 5)
                .scaleEffect(handlePulse)
                .shadow(color: .white.opacity(0.3), radius: 2, y: 0)
        }
        .scaleEffect(isDragging ? 1.2 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isDragging)
    }
    
    // MARK: - Handle Pulse Animation
    private func startHandlePulse() {
        withAnimation(
            .easeInOut(duration: 2.0)
            .repeatForever(autoreverses: true)
        ) {
            handlePulse = 1.08
        }
    }
    
    // MARK: - Staggered Button Reveal
    private func triggerStaggeredButtonReveal() {
        let delays: [Double] = [0.05, 0.12, 0.19, 0.26]
        for (index, delay) in delays.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.65)) {
                    if index < buttonScales.count {
                        buttonScales[index] = 1.0
                    }
                }
                // Subtle haptic for each button pop
                HapticManager.shared.impact(style: .soft, intensity: 0.15 + Double(index) * 0.05)
            }
        }
    }
    
    // MARK: - Drag Handle (legacy - kept for compatibility)
    private var dragHandle: some View {
        animatedHandle
    }
    
    // MARK: - Collapsed Content (Full Close Button)
    private var collapsedContent: some View {
        // The entire area IS the close button - centered content
        Button(action: {
            if !isClosing {
                HapticManager.shared.buttonPress()
                onClose()
            }
        }) {
            HStack(spacing: 12) {
                if isClosing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .black))
                        .scaleEffect(1.0)
                    Text("CLOSING...")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                } else {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 24, weight: .semibold))
                    
                    Text("CLOSE")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    
                    Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", currentPNL))")
                        .font(.system(size: 26, weight: .black, design: .rounded))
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
                    // Strong satisfying press haptic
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
                            // Subtle inner glow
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
                // Close button (matches collapsed accent color)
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
                            
                            Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", currentPNL))")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .contentTransition(.numericText())
                        }
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(accentColor)
                            // Premium inner gradient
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
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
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
    var showLockBadge: Bool = false  // Show persistent lock badge during live trade
    var pullSpinSpeed: CGFloat = 0   // 0-1, controls spin speed for pull preview
    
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
    
    // 3D parallax
    @ObservedObject private var motion = MotionManager.shared
    
    // Spinning symbols for each slot type (leverage shows actual values from backend: 10x-50x)
    private var spinSymbols: [String] {
        switch title {
        case "ASSET":
            return ["DOGE", "BTC", "ETH", "SOL", "DOGE", "BTC", "ETH", "SOL"]
        case "LEVERAGE":
            return ["10x", "15x", "20x", "25x", "30x", "40x", "50x", "HIT"]
        case "SIDE":
            return ["LONG", "SHORT", "HIT", "LONG", "SHORT", "HIT"]
        default:
            return ["HIT"]
        }
    }
    
    var body: some View {
        VStack(spacing: AdaptiveLayout.fineScaled(6)) {
            // Title
            Text(title)
                .font(.system(size: AdaptiveLayout.slotTitleFontSize, weight: .black, design: .rounded))
                .tracking(1.5)
                .foregroundColor(.white.opacity(0.7))
            
            // Slot container with 3D parallax
            ZStack {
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
                // Volumetric shadow that responds to device tilt
                .shadow(
                    color: Color.black.opacity(0.25),
                    radius: 8,
                    x: CGFloat(motion.smoothRoll) * 8,
                    y: CGFloat(motion.smoothPitch) * 8 + 4
                )
                
                // Content
                VStack(spacing: AdaptiveLayout.fineScaled(4)) {
                    // Lock icon at top when locked (during spin) or persistent badge during live trade
                    // Uses SF Symbol morphing animation (lock.open -> lock.fill)
                    if (isLocked && !isRevealed) || showLockBadge {
                        Image(systemName: isLocked ? "lock.fill" : "lock.open")
                            .font(.system(size: AdaptiveLayout.fineScaled(showLockBadge ? 12 : 10), weight: .bold))
                            .foregroundColor(showLockBadge ? .cyan.opacity(0.9) : accentColor)
                            .scaleEffect(showLockBadge ? 1.0 : lockScale)
                            .shadow(color: showLockBadge ? .cyan.opacity(0.5) : Color.clear, radius: 4)
                            .contentTransition(.symbolEffect(.replace))  // Morphing symbol animation
                            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: isLocked)
                            .transition(.scale.combined(with: .opacity))
                    }
                    
                    Spacer()
                    
                    // Symbol display with spinning effect
                    ZStack {
                        if isRevealed, let displayValue = value {
                            // Revealed value (only when trade closes and reveals)
                            Text(displayValue)
                                .font(.system(size: AdaptiveLayout.slotValueFontSize, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: accentColor, radius: 10)
                                .scaleEffect(revealScale)
                                .opacity(revealOpacity)
                        } else if isSpinning {
                            // Rolling/spinning text - speed varies with pull progress
                            SpinningText(symbols: spinSymbols, isSpinning: isSpinning, speedMultiplier: max(0.3, pullSpinSpeed > 0 ? pullSpinSpeed : 1.0))
                        } else {
                            // Static "HIT" - shown during idle AND during active trade (mystery!)
                            Text("HIT")
                                .font(.system(size: AdaptiveLayout.slotValueFontSize + 2, weight: .black, design: .rounded))
                                .foregroundColor(.white.opacity(0.9))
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
            }
            .frame(width: AdaptiveLayout.slotWidth, height: AdaptiveLayout.slotHeight)
            // Apply elastic scale and rotation
            .scaleEffect(elasticScale)
            .rotationEffect(.degrees(elasticRotation))
            // Apply subtle 3D parallax rotation
            .rotation3DEffect(
                .degrees(motion.smoothRoll * 5),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.6
            )
            .rotation3DEffect(
                .degrees(-motion.smoothPitch * 5),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.6
            )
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
            .clipped()
        }
        .frame(height: AdaptiveLayout.fineScaled(30))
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
