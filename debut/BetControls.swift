import SwiftUI

struct BetControls: View {
    @ObservedObject var gameState: SlotGameState
    var userId: String?
    /// When true, spin is allowed while other positions remain open (multi-position new trade).
    var allowWhileActive: Bool = false
    
    @State private var buttonScale: CGFloat = 1.0
    @State private var glowPulse: CGFloat = 0.5
    @State private var sliderValue: Double = 10.0
    @State private var displayValue: Double = 10.0
    @State private var lastHapticValue: Double = 10.0
    
    // Shimmer animation
    @State private var shimmerOffset: CGFloat = -1.5
    
    // Pull to spin state (legacy)
    @State private var arrowBounce: CGFloat = 0
    
    @ObservedObject private var settings = SettingsManager.shared

    // Presets - from settings (either % of balance or fixed amounts)
    private var betPresets: [(value: Double, display: String)] {
        let balance = gameState.balance
        let presetValues = [settings.betPreset1, settings.betPreset2, settings.betPreset3]
        
        if settings.betPresetsUsePercent {
            // Percentage mode: calculate actual amounts from percentages
            return presetValues.map { percent in
                let amount = floor(balance * percent / 100.0)
                return (max(1.0, amount), "\(Int(percent))%")
            }
        } else {
            // Fixed amount mode
            return presetValues.map { amount in
                (amount, "$\(Int(amount))")
            }
        }
    }
    private let minBet: Double = 1.0
    private let hapticStep: Double = 10.0 // Haptic every $10
    
    // Dynamic max bet based on user's balance
    private var maxBet: Double {
        max(minBet, gameState.balance)
    }

    private var canSpin: Bool {
        guard !gameState.isSpinning, gameState.balance >= gameState.betAmount else { return false }
        return allowWhileActive ? gameState.canOpenNewPosition : !gameState.hasActiveTrade
    }
    

    var body: some View {
        VStack(spacing: AdaptiveLayout.sectionSpacing) {
            // Bet amount slider
            betSlider
            
            // Preset buttons
            presetButtons
            
            // Spin button OR Pull to spin indicator
            if settings.pullToSpinEnabled {
                pullToSpinIndicator
            } else {
                spinButton
            }
        }
        .onChange(of: sliderValue) { oldValue, newValue in
            gameState.betAmount = round(newValue)
            
            // Animate display value smoothly - critically damped for no bounce
            withAnimation(.spring(response: 0.25, dampingFraction: 1.0)) {
                displayValue = round(newValue)
            }
            
            // Haptic at meaningful steps
            let roundedNew = round(newValue / hapticStep) * hapticStep
            let roundedLast = round(lastHapticValue / hapticStep) * hapticStep
            if roundedNew != roundedLast {
                HapticManager.shared.selectionChanged()
                lastHapticValue = newValue
            }
        }
        .onAppear {
            sliderValue = min(gameState.betAmount, maxBet)
            displayValue = sliderValue
            lastHapticValue = sliderValue
        }
        .onChange(of: gameState.balance) { _, newBalance in
            // Clamp slider value when balance changes
            let clampedMax = max(minBet, newBalance)
            if sliderValue > clampedMax {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    sliderValue = clampedMax
                    displayValue = clampedMax
                    gameState.betAmount = clampedMax
                }
            }
        }
    }
    
    // MARK: - Bet Slider (Clean)
    private var betSlider: some View {
        VStack(spacing: AdaptiveLayout.standardSpacing) {
            // Balance display on left, bet amount on right
            HStack {
                // Balance on left
                VStack(alignment: .leading, spacing: 2) {
                    Text("BALANCE")
                        .font(.system(size: AdaptiveLayout.tinyTextSize, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.4))
                    
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(red: 0.3, green: 0.95, blue: 0.5))
                            .frame(width: AdaptiveLayout.fineScaled(6), height: AdaptiveLayout.fineScaled(6))
                        Text("$\(String(format: "%.0f", gameState.balance))")
                            .font(.system(size: AdaptiveLayout.sectionTitleSize, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    }
                }
                
                Spacer()
                
                // Trade amount on right
                VStack(alignment: .trailing, spacing: 2) {
                    Text("TRADE AMOUNT")
                        .font(.system(size: AdaptiveLayout.tinyTextSize, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.4))
                    
                    RollingNumberView(value: displayValue)
                }
            }
            
            // Custom slider (clean, no magnets)
            GeometryReader { geo in
                let thumbSize: CGFloat = AdaptiveLayout.scaled(24)
                let trackHeight: CGFloat = AdaptiveLayout.fineScaled(8)
                
                ZStack(alignment: .leading) {
                    // Track background
                    Capsule()
                        .fill(Color.white.opacity(0.1))
                        .frame(height: trackHeight)
                    
                    // Filled track
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.6),
                                    Color.white.opacity(0.4)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(0, geo.size.width * sliderProgress), height: trackHeight)
                    
                    // Thumb
                    Circle()
                        .fill(Color.white)
                        .frame(width: thumbSize, height: thumbSize)
                        .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                        .offset(x: max(0, min(geo.size.width - thumbSize, (geo.size.width - thumbSize) * sliderProgress)))
                        .animation(.spring(response: 0.15, dampingFraction: 0.7), value: sliderProgress)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let rawProgress = max(0, min(1, value.location.x / geo.size.width))
                                    let newValue = minBet + (maxBet - minBet) * Double(rawProgress)
                                    sliderValue = newValue
                                }
                                .onEnded { _ in
                                    HapticManager.shared.lightTap()
                                }
                        )
                }
            }
            .frame(height: AdaptiveLayout.scaled(24))
        }
        .adaptivePadding()
        .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
    }
    
    private var sliderProgress: CGFloat {
        CGFloat((sliderValue - minBet) / (maxBet - minBet))
    }
    
    // MARK: - Preset Buttons
    private var presetButtons: some View {
        HStack(spacing: AdaptiveLayout.standardSpacing) {
            ForEach(Array(betPresets.enumerated()), id: \.offset) { index, preset in
                PresetButton(
                    displayText: preset.display,
                    amount: preset.value,
                    isSelected: abs(gameState.betAmount - preset.value) < 0.01,
                    isDisabled: gameState.balance < preset.value
                ) {
                    HapticManager.shared.selectionChanged()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                        gameState.betAmount = preset.value
                        sliderValue = preset.value
                    }
                }
            }
        }
        .adaptivePadding()
        .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
    }
    
    // MARK: - Simple Spin Button
    private var spinButton: some View {
        let buttonSize = AdaptiveLayout.mainButtonSize
        let logoSize = buttonSize * 0.55
        let glowSize = buttonSize * 1.5
        
        return VStack(spacing: 12) {
            // Main spin button
            ZStack {
                // Glow effect
                if !gameState.isSpinning {
                    Circle()
                        .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                        .blur(radius: 40)
                        .opacity(0.3 * glowPulse)
                        .frame(width: glowSize, height: glowSize)
                }
                
                // Button
                Button(action: {
                    guard canSpin else { return }
                    HapticManager.shared.buttonPress()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                        buttonScale = 0.95
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            buttonScale = 1.0
                        }
                        gameState.placeBet(userId: userId)
                    }
                }) {
                    ZStack {
                        // Pulsing ring
                        if !gameState.isSpinning {
                            Circle()
                                .stroke(
                                    Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5 * glowPulse),
                                    lineWidth: 2
                                )
                                .frame(width: buttonSize + 8, height: buttonSize + 8)
                        }
                        
                        // Button base
                        Circle()
                            .fill(Color.black.opacity(0.6))
                        
                        Circle()
                            .fill(.ultraThinMaterial)
                            .opacity(0.4)
                        
                        // Top highlight
                        Circle()
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(0.12), location: 0),
                                        .init(color: Color.clear, location: 0.5)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        
                        // Shimmer sweep
                        if !gameState.isSpinning {
                            GeometryReader { geo in
                                LinearGradient(
                                    stops: [
                                        .init(color: .clear, location: 0),
                                        .init(color: .white.opacity(0.15), location: 0.45),
                                        .init(color: .white.opacity(0.25), location: 0.5),
                                        .init(color: .white.opacity(0.15), location: 0.55),
                                        .init(color: .clear, location: 1)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                .frame(width: geo.size.width * 0.6)
                                .offset(x: shimmerOffset * geo.size.width)
                            }
                            .clipShape(Circle())
                        }
                        
                        // Content
                        if gameState.isSpinning {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(DeviceIdiom.isIPad ? 2.0 : 1.5)
                        } else {
                            Image("HitOne-Logo-White 1")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: logoSize, height: logoSize)
                        }
                    }
                    .frame(width: buttonSize, height: buttonSize)
                    .scaleEffect(buttonScale)
                    .shadow(color: Color.black.opacity(0.3), radius: 10, y: 5)
                    .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(gameState.isSpinning ? 0 : 0.3), radius: 20)
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(!canSpin)
                .opacity(canSpin ? 1.0 : 0.5)
            }
            
            // Press to spin text
            if !gameState.isSpinning && canSpin {
                Text("Press ✜ to spin")
                    .font(.system(size: AdaptiveLayout.bodyTextSize, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                    .tracking(1)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                glowPulse = 1.0
            }
            startShimmerAnimation()
        }
    }
    
    private func startShimmerAnimation() {
        shimmerOffset = -1.5
        withAnimation(.easeInOut(duration: 0.8).delay(0.5)) {
            shimmerOffset = 1.5
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            startShimmerAnimation()
        }
    }
    
    // MARK: - Pull to Spin Indicator
    private var pullToSpinIndicator: some View {
        VStack(spacing: AdaptiveLayout.fineScaled(16)) {
            // Animated arrow
            VStack(spacing: 4) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                
                Image(systemName: "chevron.down")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.6))
                
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.3))
            }
            .offset(y: arrowBounce)
            .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5), radius: 8)
            
            // Pull instruction text
            Text("Pull down to spin")
                .font(.system(size: AdaptiveLayout.bodyTextSize + 2, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.8))
                .tracking(0.5)
            
            // Subtle hint
            Text("Swipe down anywhere on the screen")
                .font(.system(size: AdaptiveLayout.captionTextSize, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
        }
        .padding(.vertical, AdaptiveLayout.scaled(20))
        .onAppear {
            // Bouncing arrow animation
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                arrowBounce = 10
            }
        }
    }
}

// MARK: - Preset Button
struct PresetButton: View {
    let displayText: String
    let amount: Double
    let isSelected: Bool
    let isDisabled: Bool
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            Text(displayText)
                .font(.system(size: AdaptiveLayout.bodyTextSize, weight: isSelected ? .black : .bold, design: .rounded))
                .foregroundColor(
                    isDisabled ? .white.opacity(0.3) :
                    isSelected ? .white : .white.opacity(0.7)
                )
                .frame(maxWidth: .infinity)
                .frame(height: AdaptiveLayout.buttonHeight)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.black.opacity(isSelected ? 0.5 : 0.35))
                        
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.ultraThinMaterial)
                            .opacity(isSelected ? 0.35 : 0.2)
                        
                        // Top highlight when selected
                        if isSelected {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: Color.white.opacity(0.12), location: 0),
                                            .init(color: Color.clear, location: 0.4)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        }
                    }
                )
                .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
                .shadow(color: Color.black.opacity(isSelected ? 0.35 : 0.2), radius: isSelected ? 12 : 6, x: 0, y: isSelected ? 6 : 3)
                .scaleEffect(isPressed ? 0.95 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isDisabled)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.easeOut(duration: 0.08)) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { isPressed = false }
                }
        )
    }
}

// MARK: - Rolling Number View
struct RollingNumberView: View {
    let value: Double
    
    private var fontSize: CGFloat { AdaptiveLayout.headerTitleSize }
    
    var body: some View {
        HStack(spacing: 0) {
            Text("$")
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .foregroundColor(.white)
            
            // Animate each digit
            let intValue = Int(value)
            let digits = String(intValue)
            
            ForEach(Array(digits.enumerated()), id: \.offset) { index, digit in
                RollingDigit(digit: Int(String(digit)) ?? 0, fontSize: fontSize)
            }
        }
    }
}

// MARK: - Rolling Digit
struct RollingDigit: View {
    let digit: Int
    var fontSize: CGFloat = 18
    
    private var digitWidth: CGFloat { fontSize * 0.78 }
    private var digitHeight: CGFloat { fontSize * 1.22 }
    
    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { num in
                    Text("\(num)")
                        .font(.system(size: fontSize, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .offset(y: -CGFloat(digit) * geo.size.height)
            .animation(.interpolatingSpring(stiffness: 200, damping: 20), value: digit)
            }
        .frame(width: digitWidth, height: digitHeight)
        .clipped()
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        BetControls(gameState: SlotGameState())
    }
}

