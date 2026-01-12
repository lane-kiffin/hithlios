import SwiftUI

// MARK: - Liquid Metal Number Morphing
// Organic, blob-like transitions between number states using metaball-inspired effects

struct LiquidMetalDigit: View {
    let digit: Int
    let fontSize: CGFloat
    let color: Color
    
    @State private var morphPhase: CGFloat = 0
    @State private var blobOffsets: [CGSize] = Array(repeating: .zero, count: 5)
    @State private var previousDigit: Int = 0
    @State private var isTransitioning: Bool = false
    
    var body: some View {
        TimelineView(.animation(minimumInterval: 1/60)) { timeline in
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                
                // Draw liquid metal blob background
                if isTransitioning {
                    drawLiquidBlob(context: context, size: size, center: center)
                }
                
                // Draw the digit with liquid distortion
                let resolvedText = context.resolve(
                    Text("\(digit)")
                        .font(.system(size: fontSize, weight: .black, design: .rounded))
                        .foregroundColor(color)
                )
                
                let textSize = resolvedText.measure(in: size)
                let textOrigin = CGPoint(
                    x: center.x - textSize.width / 2,
                    y: center.y - textSize.height / 2
                )
                
                context.draw(resolvedText, at: CGPoint(
                    x: textOrigin.x + textSize.width / 2,
                    y: textOrigin.y + textSize.height / 2
                ))
            }
        }
        .frame(width: fontSize * 0.7, height: fontSize * 1.3)
        .onChange(of: digit) { oldValue, newValue in
            triggerMorphTransition(from: oldValue, to: newValue)
        }
        .onAppear {
            previousDigit = digit
            startSubtleAnimation()
        }
    }
    
    private func drawLiquidBlob(context: GraphicsContext, size: CGSize, center: CGPoint) {
        var path = Path()
        let blobRadius = fontSize * 0.4
        
        // Create organic blob shape using sine waves
        let points = 32
        for i in 0...points {
            let angle = CGFloat(i) * (2 * .pi / CGFloat(points))
            let wobble = sin(morphPhase * 4 + angle * 3) * 0.15
            let radius = blobRadius * (1 + wobble)
            
            let point = CGPoint(
                x: center.x + cos(angle) * radius,
                y: center.y + sin(angle) * radius
            )
            
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        
        // Draw with gradient and blur for liquid metal effect
        var blurContext = context
        blurContext.addFilter(.blur(radius: 3))
        blurContext.fill(
            path,
            with: .linearGradient(
                Gradient(colors: [
                    color.opacity(0.3),
                    color.opacity(0.1)
                ]),
                startPoint: CGPoint(x: 0, y: 0),
                endPoint: CGPoint(x: size.width, y: size.height)
            )
        )
    }
    
    private func triggerMorphTransition(from oldDigit: Int, to newDigit: Int) {
        previousDigit = oldDigit
        isTransitioning = true
        morphPhase = 0
        
        // Animate morph phase
        withAnimation(.easeInOut(duration: 0.3)) {
            morphPhase = 1
        }
        
        // End transition
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            isTransitioning = false
        }
    }
    
    private func startSubtleAnimation() {
        // Continuous subtle wobble for living feel
        withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
            for i in 0..<blobOffsets.count {
                blobOffsets[i] = CGSize(
                    width: CGFloat.random(in: -2...2),
                    height: CGFloat.random(in: -2...2)
                )
            }
        }
    }
}

// MARK: - Liquid Metal PNL Display
struct LiquidMetalPNL: View {
    let value: Double
    let fontSize: CGFloat
    
    @State private var displayValue: Double = 0
    @State private var glowIntensity: CGFloat = 0.5
    
    private var isPositive: Bool { value >= 0 }
    private var accentColor: Color {
        isPositive ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // Sign
            Text(isPositive ? "+" : "-")
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .foregroundColor(.white)
            
            // Dollar sign
            Text("$")
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .foregroundColor(.white)
            
            // Animated digits
            LiquidMetalNumber(value: abs(displayValue), fontSize: fontSize, color: .white)
        }
        .shadow(color: accentColor.opacity(glowIntensity * 0.6), radius: 15)
        .shadow(color: accentColor.opacity(glowIntensity * 0.3), radius: 30)
        .onChange(of: value) { _, newValue in
            withAnimation(.interpolatingSpring(stiffness: 80, damping: 12)) {
                displayValue = newValue
            }
        }
        .onAppear {
            displayValue = value
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                glowIntensity = 1.0
            }
        }
    }
}

// MARK: - Liquid Metal Number (Multiple Digits)
struct LiquidMetalNumber: View {
    let value: Double
    let fontSize: CGFloat
    let color: Color
    var decimals: Int = 2
    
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
            // Whole number part
            ForEach(Array(parts.whole.enumerated()), id: \.offset) { index, char in
                LiquidMetalDigit(
                    digit: Int(String(char)) ?? 0,
                    fontSize: fontSize,
                    color: color
                )
            }
            
            // Decimal point
            Text(".")
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .foregroundColor(color)
            
            // Decimal part
            ForEach(Array(parts.decimal.enumerated()), id: \.offset) { index, char in
                LiquidMetalDigit(
                    digit: Int(String(char)) ?? 0,
                    fontSize: fontSize,
                    color: color
                )
            }
        }
    }
}

// MARK: - SF Symbol Variable Value Display
/// Uses SF Symbols with variable values for smooth icon animations
struct VariableSymbolView: View {
    let symbolName: String
    let value: Double  // 0.0 to 1.0
    let colors: [Color]
    let size: CGFloat
    
    var body: some View {
        Image(systemName: symbolName, variableValue: value)
            .font(.system(size: size, weight: .bold))
            .symbolRenderingMode(.palette)
            .foregroundStyle(colors[0], colors.count > 1 ? colors[1] : colors[0].opacity(0.3))
            .contentTransition(.symbolEffect(.automatic))
    }
}

// MARK: - Position Strength Indicator (Using SF Symbol Variable Values)
struct PositionStrengthIndicator: View {
    let pnlPercent: Double  // Current PNL percentage
    
    private var normalizedStrength: Double {
        min(1.0, abs(pnlPercent) / 100.0)  // Full at 100%
    }
    
    private var isPositive: Bool { pnlPercent >= 0 }
    
    private var symbolName: String {
        if isPositive {
            return "chart.line.uptrend.xyaxis"
        } else {
            return "chart.line.downtrend.xyaxis"
        }
    }
    
    private var colors: [Color] {
        if isPositive {
            return [Color(red: 0.2, green: 0.95, blue: 0.5), Color.gray.opacity(0.3)]
        } else {
            return [Color(red: 1.0, green: 0.35, blue: 0.35), Color.gray.opacity(0.3)]
        }
    }
    
    var body: some View {
        HStack(spacing: 8) {
            // Variable symbol
            VariableSymbolView(
                symbolName: symbolName,
                value: normalizedStrength,
                colors: colors,
                size: 20
            )
            
            // Strength bars
            HStack(spacing: 3) {
                ForEach(0..<5) { index in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(
                            index < Int(normalizedStrength * 5) ?
                            colors[0] : Color.white.opacity(0.15)
                        )
                        .frame(width: 4, height: 12 + CGFloat(index) * 2)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7).delay(Double(index) * 0.05), value: normalizedStrength)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.4))
                .overlay(
                    Capsule()
                        .stroke(colors[0].opacity(0.3), lineWidth: 1)
                )
        )
    }
}

// MARK: - Animated Battery-Style Progress
struct LiquidProgressIndicator: View {
    let progress: Double  // 0.0 to 1.0
    let color: Color
    
    @State private var wavePhase: CGFloat = 0
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Background
                Capsule()
                    .fill(Color.white.opacity(0.1))
                
                // Liquid fill with wave animation
                Canvas { context, size in
                    let fillWidth = size.width * CGFloat(progress)
                    
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: size.height))
                    
                    // Bottom edge
                    path.addLine(to: CGPoint(x: fillWidth, y: size.height))
                    
                    // Right edge with wave
                    let waveHeight: CGFloat = 4
                    for y in stride(from: size.height, through: 0, by: -2) {
                        let normalizedY = y / size.height
                        let wave = sin(wavePhase + normalizedY * 4) * waveHeight
                        path.addLine(to: CGPoint(x: fillWidth + wave, y: y))
                    }
                    
                    // Top edge
                    path.addLine(to: CGPoint(x: 0, y: 0))
                    path.closeSubpath()
                    
                    // Clip to capsule
                    let capsulePath = Capsule().path(in: CGRect(origin: .zero, size: size))
                    var clipContext = context
                    clipContext.clip(to: capsulePath)
                    
                    // Draw fill
                    clipContext.fill(path, with: .linearGradient(
                        Gradient(colors: [color, color.opacity(0.7)]),
                        startPoint: CGPoint(x: 0, y: size.height / 2),
                        endPoint: CGPoint(x: size.width, y: size.height / 2)
                    ))
                }
                
                // Border
                Capsule()
                    .stroke(color.opacity(0.5), lineWidth: 1)
            }
        }
        .frame(height: 20)
        .onAppear {
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                wavePhase = .pi * 2
            }
        }
    }
}

// MARK: - Preview
#Preview("Liquid Metal Numbers") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack(spacing: 40) {
            // Liquid Metal PNL
            LiquidMetalPNL(value: 157.35, fontSize: 42)
            
            // Position Strength Indicator
            PositionStrengthIndicator(pnlPercent: 45)
            
            PositionStrengthIndicator(pnlPercent: -23)
            
            // Liquid Progress
            LiquidProgressIndicator(
                progress: 0.65,
                color: Color(red: 0.2, green: 0.95, blue: 0.5)
            )
            .frame(width: 200)
        }
        .padding()
    }
}

