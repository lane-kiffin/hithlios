import SwiftUI

struct BetControls: View {
    @ObservedObject var gameState: SlotGameState
    var userId: String? // For Supabase tracking
    
    @State private var buttonScale: CGFloat = 1.0
    @State private var glowPulse: CGFloat = 0.5
    @State private var sliderValue: Double = 10.0
    @State private var displayValue: Double = 10.0
    @State private var lastHapticValue: Double = 10.0

    // Presets
    private let betPresets = [10.0, 50.0, 100.0]
    private let minBet: Double = 1.0
    private let hapticStep: Double = 10.0 // Haptic every $10
    
    // Dynamic max bet based on user's balance
    private var maxBet: Double {
        max(minBet, gameState.balance)
    }

    var body: some View {
        VStack(spacing: AdaptiveLayout.sectionSpacing) {
            // Bet amount slider
            betSlider
            
            // Preset buttons
            presetButtons
            
            // Spin button
            spinButton
        }
        .onChange(of: sliderValue) { oldValue, newValue in
            gameState.betAmount = round(newValue)
            
            // Animate display value smoothly
            withAnimation(.interpolatingSpring(stiffness: 300, damping: 30)) {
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
    
    // MARK: - Bet Slider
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
                
                // Bet amount on right
                VStack(alignment: .trailing, spacing: 2) {
                    Text("BET AMOUNT")
                        .font(.system(size: AdaptiveLayout.tinyTextSize, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.4))
                    
                    RollingNumberView(value: displayValue)
                }
            }
            
            // Custom slider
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
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let progress = max(0, min(1, value.location.x / geo.size.width))
                                    let newValue = minBet + (maxBet - minBet) * Double(progress)
                                    
                                    // Haptic feedback on drag start (first movement)
                                    if abs(sliderValue - lastHapticValue) < 0.1 && abs(newValue - sliderValue) > 1.0 {
                                        HapticManager.shared.selectionChanged()
                                    }
                                    
                                    sliderValue = newValue
                                }
                                .onEnded { _ in
                                    // Haptic feedback on drag end
                                    HapticManager.shared.buttonPress()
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
            ForEach(betPresets, id: \.self) { amount in
                PresetButton(
                    amount: amount,
                    isSelected: abs(gameState.betAmount - amount) < 0.01,
                    isDisabled: gameState.balance < amount
                ) {
                    HapticManager.shared.selectionChanged()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                        gameState.betAmount = amount
                        sliderValue = amount
                    }
                }
            }
        }
        .adaptivePadding()
        .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
    }
    
    // MARK: - Spin Button
    private var spinButton: some View {
        let buttonSize = AdaptiveLayout.mainButtonSize
        let logoSize = buttonSize * 0.55
        let glowSize = buttonSize * 1.2
        
        return VStack(spacing: AdaptiveLayout.fineScaled(8)) {
            Button(action: {
                guard !gameState.isSpinning && gameState.balance >= gameState.betAmount && !gameState.hasActiveTrade else { return }
                HapticManager.shared.buttonPress()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                    gameState.placeBet(userId: userId)
                }
            }) {
                ZStack {
                    // Outer glow
                    if !gameState.isSpinning {
                        Circle()
                            .fill(Color.white)
                            .blur(radius: 35)
                            .opacity(glowPulse * 0.5)
                            .frame(width: glowSize, height: glowSize)
                    }
                    
                    // Dark glass circle
                    // Premium glass button with shadows
                    ZStack {
                        Circle()
                            .fill(Color.black.opacity(gameState.isSpinning ? 0.3 : 0.5))
                        
                        Circle()
                            .fill(.ultraThinMaterial)
                            .opacity(0.4)
                        
                        // Top highlight
                        Circle()
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(gameState.isSpinning ? 0.03 : 0.1), location: 0),
                                        .init(color: Color.clear, location: 0.5)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .frame(width: buttonSize, height: buttonSize)
                    .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                    .shadow(color: Color.black.opacity(0.4), radius: 16, x: 0, y: 8)
                    .shadow(color: Color.white.opacity(gameState.isSpinning ? 0 : 0.15), radius: 20, x: 0, y: -2)
                    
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
                .shadow(color: .black.opacity(0.5), radius: 20, y: 10)
                .scaleEffect(buttonScale)
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(gameState.isSpinning || gameState.balance < gameState.betAmount || gameState.hasActiveTrade)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !gameState.isSpinning else { return }
                        withAnimation(.easeOut(duration: 0.08)) { buttonScale = 0.92 }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { buttonScale = 1.0 }
                    }
            )
            
            // "Press ✜ to spin" text
            if !gameState.isSpinning && !gameState.hasActiveTrade {
                Text("Press ✜ to spin")
                    .font(.system(size: AdaptiveLayout.captionTextSize + 2, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                    .tracking(0.5)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                glowPulse = 1.0
            }
        }
    }
}

// MARK: - Preset Button
struct PresetButton: View {
    let amount: Double
    let isSelected: Bool
    let isDisabled: Bool
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            Text("$\(Int(amount))")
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
