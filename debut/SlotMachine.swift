import SwiftUI

struct SlotMachine: View {
    @ObservedObject var gameState: SlotGameState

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
                    isSpinning: gameState.isSpinning && 
                           (gameState.spinProgress == .idle || gameState.spinProgress == .spinning),
                accentColor: Color(red: 1.0, green: 0.45, blue: 0.4)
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
                    isSpinning: gameState.isSpinning && 
                               (gameState.spinProgress == .idle || 
                                gameState.spinProgress == .spinning || 
                            gameState.spinProgress == .assetLocked),
                accentColor: Color(red: 1.0, green: 0.75, blue: 0.3)
                )
                
            ModernSlotContainer(
                    title: "SIDE",
                    value: gameState.currentTrade?.direction,
                    isLocked: (gameState.spinProgress == .directionLocked || 
                             gameState.spinProgress == .complete) && !gameState.isRevealing,
                    isRevealed: gameState.spinProgress == .directionRevealed || 
                              gameState.spinProgress == .fullyRevealed,
                    isSpinning: gameState.isSpinning && 
                               (gameState.spinProgress == .idle || 
                                gameState.spinProgress == .spinning || 
                                gameState.spinProgress == .assetLocked || 
                            gameState.spinProgress == .leverageLocked),
                accentColor: Color(red: 0.4, green: 0.85, blue: 1.0)
                )
        }
        .padding(.horizontal, AdaptiveLayout.standardSpacing)
        .frame(maxWidth: AdaptiveLayout.maxCompactWidth)
    }
}

struct ModernSlotContainer: View {
    let title: String
    let value: String?
    let isLocked: Bool
    let isRevealed: Bool
    let isSpinning: Bool
    let accentColor: Color
    
    @State private var revealScale: CGFloat = 0.6
    @State private var revealOpacity: CGFloat = 0
    @State private var glowIntensity: CGFloat = 0
    @State private var lockScale: CGFloat = 0.5
    @State private var shimmerOffset: CGFloat = -1
    @State private var spinOffset: CGFloat = 0
    @State private var currentSpinIndex: Int = 0
    
    // Spinning symbols for each slot type (leverage shows actual values from backend: 10x-50x)
    private var spinSymbols: [String] {
        switch title {
        case "ASSET":
            return ["DOGE", "BTC", "ETH", "SOL", "DOGE", "BTC", "ETH", "SOL"]
        case "LEVERAGE":
            return ["10x", "15x", "20x", "25x", "30x", "40x", "50x", "???"]
        case "SIDE":
            return ["LONG", "SHORT", "???", "LONG", "SHORT", "???"]
        default:
            return ["???"]
        }
    }
    
    var body: some View {
        VStack(spacing: AdaptiveLayout.fineScaled(6)) {
            // Title
            Text(title)
                .font(.system(size: AdaptiveLayout.slotTitleFontSize, weight: .black, design: .rounded))
                .tracking(1.5)
                .foregroundColor(.white.opacity(0.7))
            
            // Slot container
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
                
                // Content
                VStack(spacing: AdaptiveLayout.fineScaled(4)) {
                    // Lock icon at top when locked
                    if isLocked && !isRevealed {
                        Image(systemName: "lock.fill")
                            .font(.system(size: AdaptiveLayout.fineScaled(10), weight: .bold))
                            .foregroundColor(accentColor)
                            .scaleEffect(lockScale)
                            .transition(.scale.combined(with: .opacity))
                    }
                    
                    Spacer()
                    
                    // Symbol display with spinning effect
                    ZStack {
                        if isRevealed, let displayValue = value {
                            // Revealed value
                            Text(displayValue)
                                .font(.system(size: AdaptiveLayout.slotValueFontSize, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: accentColor, radius: 10)
                                .scaleEffect(revealScale)
                                .opacity(revealOpacity)
                        } else if isSpinning {
                            // Rolling/spinning text
                            SpinningText(symbols: spinSymbols, isSpinning: isSpinning)
                        } else {
                            // Static "???"
                            Text("???")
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
                HapticManager.shared.slotLock()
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
}

// MARK: - Spinning Text Animation
struct SpinningText: View {
    let symbols: [String]
    let isSpinning: Bool
    
    @State private var currentIndex: Int = 0
    @State private var offset: CGFloat = 0
    @State private var timer: Timer?
    
    private var lineHeight: CGFloat { AdaptiveLayout.fineScaled(24) }
    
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
            .offset(y: offset)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            .clipped()
        }
        .frame(height: AdaptiveLayout.fineScaled(30))
        .onAppear {
            startSpinning()
        }
        .onDisappear {
            timer?.invalidate()
        }
        .onChange(of: isSpinning) { oldValue, spinning in
            if spinning {
                startSpinning()
            } else {
                timer?.invalidate()
            }
        }
    }
    
    private func startSpinning() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { _ in
            withAnimation(.linear(duration: 0.08)) {
                offset = -lineHeight
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                currentIndex = (currentIndex + 1) % symbols.count
                offset = 0
            }
        }
    }
}

// MARK: - PNL Card
struct PNLCard: View {
    let pnl: Double
    let pnlPercent: Double
    
    private var isPositive: Bool { pnl >= 0 }
    private var accentColor: Color {
        isPositive ? Color(red: 0.3, green: 0.95, blue: 0.55) : Color(red: 1.0, green: 0.4, blue: 0.4)
    }
    
    var body: some View {
        ZStack {
            // Glow
            RoundedRectangle(cornerRadius: 20)
                .fill(accentColor)
                .blur(radius: 25)
                .opacity(0.4)
            
            // Dark glass card
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.3))
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(.ultraThinMaterial)
                        .opacity(0.35)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(accentColor.opacity(0.6), lineWidth: 1.5)
                )
            
            VStack(spacing: 4) {
                // Rolling PNL display
                RollingPNLView(value: pnl, accentColor: accentColor)
                
                HStack(spacing: 4) {
                    Image(systemName: isPositive ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                    RollingPercentView(value: pnlPercent, accentColor: accentColor)
                }
                .foregroundColor(accentColor)
            }
        }
        .frame(height: 95)
        .padding(.horizontal, 8)
    }
}

// MARK: - Rolling PNL Display (fluid number scrolling)
struct RollingPNLView: View {
    let value: Double
    let accentColor: Color
    
    @State private var displayValue: Double = 0
    
    private var isPositive: Bool { value >= 0 }
    
    var body: some View {
        HStack(spacing: 0) {
            // Sign
            Text(isPositive ? "+" : "-")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.white)
            
            // Dollar sign
            Text("$")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.white)
            
            // Rolling digits
            RollingDigitsView(value: abs(displayValue), fontSize: 30, decimals: 2)
        }
        .shadow(color: accentColor.opacity(0.8), radius: 12)
        .onChange(of: value) { oldValue, newValue in
            withAnimation(.interpolatingSpring(stiffness: 80, damping: 12)) {
                displayValue = newValue
            }
        }
        .onAppear {
            displayValue = value
        }
    }
}

// MARK: - Rolling Percent Display
struct RollingPercentView: View {
    let value: Double
    let accentColor: Color
    
    @State private var displayValue: Double = 0
    
    var body: some View {
        HStack(spacing: 0) {
            RollingDigitsView(value: abs(displayValue), fontSize: 14, decimals: 1)
            Text("%")
                .font(.system(size: 14, weight: .bold, design: .rounded))
        }
        .onChange(of: value) { oldValue, newValue in
            withAnimation(.interpolatingSpring(stiffness: 80, damping: 12)) {
                displayValue = newValue
            }
        }
        .onAppear {
            displayValue = value
        }
    }
}

// MARK: - Rolling Digits View (handles any number with decimals)
struct RollingDigitsView: View {
    let value: Double
    let fontSize: CGFloat
    let decimals: Int
    
    private var formattedParts: (whole: String, decimal: String) {
        let absValue = abs(value)
        let formatted = String(format: "%.\(decimals)f", absValue)
        let parts = formatted.split(separator: ".")
        let whole = String(parts[0])
        let decimal = parts.count > 1 ? String(parts[1]) : String(repeating: "0", count: decimals)
        return (whole, decimal)
    }
    
    var body: some View {
        let parts = formattedParts
        
        HStack(spacing: 0) {
            // Whole number part (right-aligned, rolls)
            ForEach(Array(parts.whole.enumerated()), id: \.offset) { index, char in
                SingleRollingDigit(digit: char, fontSize: fontSize)
            }
            
            // Decimal point
            Text(".")
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .foregroundColor(.white)
            
            // Decimal part
            ForEach(Array(parts.decimal.enumerated()), id: \.offset) { index, char in
                SingleRollingDigit(digit: char, fontSize: fontSize)
            }
        }
    }
}

// MARK: - Single Rolling Digit
struct SingleRollingDigit: View {
    let digit: Character
    let fontSize: CGFloat
    
    @State private var offset: CGFloat = 0
    
    private var digitValue: Int {
        Int(String(digit)) ?? 0
    }
    
    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { num in
                    Text("\(num)")
                        .font(.system(size: fontSize, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .frame(height: geo.size.height)
                }
            }
            .offset(y: -CGFloat(digitValue) * geo.size.height + offset)
        }
        .frame(width: fontSize * 0.65, height: fontSize * 1.2)
        .clipped()
        .onChange(of: digit) { oldValue, newDigit in
            // Smooth scroll to new digit
            withAnimation(.interpolatingSpring(stiffness: 100, damping: 15)) {
                offset = 0
            }
        }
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

// MARK: - Close Button with Outcome Preview
struct ClosePositionButton: View {
    let isClosing: Bool
    var currentPNL: Double = 0
    var currentPrincipal: Double = 0
    let action: () -> Void
    @State private var isPressed = false
    
    private var isProfitable: Bool { currentPNL >= 0 }
    private var returnAmount: Double { currentPrincipal + currentPNL }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    var body: some View {
        VStack(spacing: 12) {
            Button(action: {
                if !isClosing {
                    HapticManager.shared.buttonPress()
                    action()
                }
            }) {
                VStack(spacing: 4) {
                    // Main action row
                    HStack(spacing: 8) {
                        if isClosing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                            Text("CLOSING...")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .tracking(0.5)
                        } else {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .black))
                            
                            // Show outcome preview
                            if currentPrincipal > 0 {
                                HStack(spacing: 4) {
                                    Text("CLOSE FOR")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .tracking(0.5)
                                    
                                    Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", currentPNL))")
                                        .font(.system(size: 14, weight: .black, design: .rounded))
                                        .foregroundColor(accentColor)
                                }
                            } else {
                                Text("CLOSE POSITION")
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .tracking(0.5)
                            }
                        }
                    }
                    .foregroundColor(.white)
                    
                    // Return amount subtitle (only when not closing and we have data)
                    if !isClosing && currentPrincipal > 0 {
                        Text("(return $\(String(format: "%.2f", returnAmount)))")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: currentPrincipal > 0 && !isClosing ? 58 : 54)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.black.opacity(isClosing ? 0.5 : 0.35))
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(.ultraThinMaterial)
                                    .opacity(isClosing ? 0.3 : 0.5)
                            )
                        
                        // Subtle color tint based on PNL
                        if !isClosing && currentPrincipal > 0 {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(
                                    LinearGradient(
                                        stops: [
                                            .init(color: accentColor.opacity(0.15), location: 0),
                                            .init(color: Color.clear, location: 0.5)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        }
                        
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        isClosing ? Color.white.opacity(0.3) : accentColor.opacity(0.6),
                                        isClosing ? Color.white.opacity(0.1) : accentColor.opacity(0.2)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                    }
                )
                .shadow(color: isClosing ? .black.opacity(0.3) : accentColor.opacity(0.2), radius: 10, y: 5)
                .scaleEffect(isPressed && !isClosing ? 0.97 : 1.0)
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(isClosing)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in 
                        if !isClosing {
                            withAnimation(.easeOut(duration: 0.08)) { isPressed = true } 
                        }
                    }
                    .onEnded { _ in 
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { isPressed = false } 
                    }
            )
            
            // Screenshot hint (hide when closing)
            if !isClosing {
                HStack(spacing: 6) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 10))
                    Text("or screenshot to close")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                }
                .foregroundColor(.white.opacity(0.4))
            }
        }
    }
}

// MARK: - Bet Amount Display
struct BetAmountDisplay: View {
    let amount: Double
    
    var body: some View {
        Text("$\(String(format: "%.0f", amount))")
            .font(.system(size: 14, weight: .black, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.3))
                    .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
            )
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
                    
                    // Page content
                    TabView(selection: $currentPage) {
                        ForEach(0..<pages.count, id: \.self) { index in
                            HowItWorksPageView(page: pages[index])
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(height: 320)
                    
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
