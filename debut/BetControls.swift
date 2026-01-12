import SwiftUI

struct BetControls: View {
    @ObservedObject var gameState: SlotGameState
    var userId: String? // For Supabase tracking
    
    @State private var buttonScale: CGFloat = 1.0
    @State private var glowPulse: CGFloat = 0.5
    @State private var sliderValue: Double = 10.0
    @State private var displayValue: Double = 10.0
    @State private var lastHapticValue: Double = 10.0
    
    // Pull to spin state
    @State private var pullOffset: CGFloat = 0
    @State private var isPulling: Bool = false
    @State private var pullProgress: CGFloat = 0
    @State private var arrowBounce: CGFloat = 0
    
    private let pullThreshold: CGFloat = 120  // How far to pull before triggering
    
    @ObservedObject private var settings = SettingsManager.shared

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
            
            // Spin button OR Pull to spin indicator
            if settings.pullToSpinEnabled {
                pullToSpinIndicator
            } else {
                spinButton
            }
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
    
    // Magnetic detent values (snap points)
    private let magneticDetents: [Double] = [10, 25, 50, 75, 100, 150, 200, 250, 500]
    private let magneticSnapRange: Double = 0.08  // 8% of range triggers snap
    private let magneticResistance: CGFloat = 0.4  // Resistance when near detent
    
    // MARK: - Bet Slider (with Magnetic Detents)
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
            
            // Custom slider with magnetic detents
            GeometryReader { geo in
                let thumbSize: CGFloat = AdaptiveLayout.scaled(24)
                let trackHeight: CGFloat = AdaptiveLayout.fineScaled(8)
                
                ZStack(alignment: .leading) {
                    // Track background
                    Capsule()
                        .fill(Color.white.opacity(0.1))
                        .frame(height: trackHeight)
                    
                    // Detent markers (subtle dots at snap points)
                    ForEach(magneticDetents.filter { $0 <= maxBet }, id: \.self) { detent in
                        let detentProgress = CGFloat((detent - minBet) / (maxBet - minBet))
                        Circle()
                            .fill(Color.white.opacity(isNearDetent(detent) ? 0.5 : 0.15))
                            .frame(width: isNearDetent(detent) ? 6 : 4, height: isNearDetent(detent) ? 6 : 4)
                            .position(x: detentProgress * geo.size.width, y: trackHeight / 2)
                            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isNearDetent(detent))
                    }
                    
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
                    
                    // Thumb with glow when on detent
                    ZStack {
                        // Glow ring when on a detent
                        if isOnDetent() {
                            Circle()
                                .stroke(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.6), lineWidth: 2)
                                .frame(width: thumbSize + 8, height: thumbSize + 8)
                                .blur(radius: 2)
                        }
                        
                        Circle()
                            .fill(Color.white)
                            .frame(width: thumbSize, height: thumbSize)
                            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                            .shadow(color: isOnDetent() ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4) : .clear, radius: 8)
                    }
                    .offset(x: max(0, min(geo.size.width - thumbSize, (geo.size.width - thumbSize) * sliderProgress)))
                    .animation(.spring(response: 0.15, dampingFraction: 0.7), value: sliderProgress)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let rawProgress = max(0, min(1, value.location.x / geo.size.width))
                                var newValue = minBet + (maxBet - minBet) * Double(rawProgress)
                                
                                // Apply magnetic resistance near detents
                                let (nearestDetent, distance) = findNearestDetent(to: newValue)
                                let snapThreshold = (maxBet - minBet) * magneticSnapRange
                                
                                if distance < snapThreshold {
                                    // Apply magnetic pull - the closer we are, the stronger the pull
                                    let pullStrength = 1.0 - (distance / snapThreshold)
                                    let magneticPull = (nearestDetent - newValue) * pullStrength * Double(magneticResistance)
                                    newValue += magneticPull
                                    
                                    // Trigger haptic when crossing into snap range
                                    if !isNearDetent(nearestDetent) {
                                        HapticManager.shared.selectionChanged()
                                    }
                                }
                                
                                // Haptic feedback on drag start (first movement)
                                if abs(sliderValue - lastHapticValue) < 0.1 && abs(newValue - sliderValue) > 1.0 {
                                    HapticManager.shared.selectionChanged()
                                }
                                
                                sliderValue = newValue
                            }
                            .onEnded { _ in
                                // Snap to nearest detent if within range
                                let (nearestDetent, distance) = findNearestDetent(to: sliderValue)
                                let snapThreshold = (maxBet - minBet) * magneticSnapRange * 1.5  // Slightly wider on release
                                
                                if distance < snapThreshold && nearestDetent <= maxBet {
                                    withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                                        sliderValue = nearestDetent
                                    }
                                    HapticManager.shared.buttonPress()
                                } else {
                                    HapticManager.shared.lightTap()
                                }
                            }
                    )
                }
            }
            .frame(height: AdaptiveLayout.scaled(24))
        }
        .adaptivePadding()
        .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
    }
    
    // MARK: - Magnetic Slider Helpers
    private func findNearestDetent(to value: Double) -> (detent: Double, distance: Double) {
        var nearest = magneticDetents.first ?? minBet
        var minDistance = abs(value - nearest)
        
        for detent in magneticDetents where detent <= maxBet {
            let distance = abs(value - detent)
            if distance < minDistance {
                minDistance = distance
                nearest = detent
            }
        }
        
        return (nearest, minDistance)
    }
    
    private func isNearDetent(_ detent: Double) -> Bool {
        let distance = abs(sliderValue - detent)
        let snapThreshold = (maxBet - minBet) * magneticSnapRange
        return distance < snapThreshold
    }
    
    private func isOnDetent() -> Bool {
        let (_, distance) = findNearestDetent(to: sliderValue)
        return distance < 1.0  // Within $1 of a detent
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
    
    // MARK: - Spin Button (Primary CTA - Maximum Visual Weight)
    private var spinButton: some View {
        let buttonSize = AdaptiveLayout.mainButtonSize
        let logoSize = buttonSize * 0.55
        let glowSize = buttonSize * 1.5  // Larger glow radius
        
        return VStack(spacing: AdaptiveLayout.fineScaled(12)) {
            Button(action: {
                guard !gameState.isSpinning && gameState.balance >= gameState.betAmount && !gameState.hasActiveTrade else { return }
                HapticManager.shared.buttonPress()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
                    gameState.placeBet(userId: userId)
                }
            }) {
                ZStack {
                    // Multiple layered glows for prominence
                    if !gameState.isSpinning {
                        // Outer soft glow
                        Circle()
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                            .blur(radius: 50)
                            .opacity(glowPulse * 0.4)
                            .frame(width: glowSize * 1.3, height: glowSize * 1.3)
                        
                        // Inner bright glow
                        Circle()
                            .fill(Color.white)
                            .blur(radius: 25)
                            .opacity(glowPulse * 0.6)
                            .frame(width: glowSize, height: glowSize)
                    }
                    
                    // Premium glass button with enhanced shadows
                    ZStack {
                        // Green accent ring
                        if !gameState.isSpinning {
                            Circle()
                                .stroke(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5), lineWidth: 3)
                                .frame(width: buttonSize + 8, height: buttonSize + 8)
                        }
                        
                        Circle()
                            .fill(Color.black.opacity(gameState.isSpinning ? 0.3 : 0.6))
                        
                        Circle()
                            .fill(.ultraThinMaterial)
                            .opacity(0.5)
                        
                        // Top highlight - more pronounced
                        Circle()
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(gameState.isSpinning ? 0.03 : 0.15), location: 0),
                                        .init(color: Color.clear, location: 0.5)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .frame(width: buttonSize, height: buttonSize)
                    .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                    .shadow(color: Color.black.opacity(0.5), radius: 20, x: 0, y: 10)
                    .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(gameState.isSpinning ? 0 : 0.4), radius: 25, x: 0, y: 0)
                    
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
                .frame(width: buttonSize + 20, height: buttonSize + 20)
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
            
            // "Press ✜ to spin" - more prominent call to action
            if !gameState.isSpinning && !gameState.hasActiveTrade {
                Text("Press ✜ to spin")
                    .font(.system(size: AdaptiveLayout.captionTextSize + 3, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
                    .tracking(0.5)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                glowPulse = 1.0
            }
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
