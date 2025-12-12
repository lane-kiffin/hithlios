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

// Combined PNL + Chart view - single container
struct SimpleChartView: View {
    let pnl: Double
    let betAmount: Double
    let tradeStartTime: Date
    var overlayText: String? = nil
    var overlayType: ChartOverlayType = .buy
    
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
    
    private let maxTicks = 60
    private var isProfitable: Bool { pnl >= 0 }
    private var accentColor: Color { isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    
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
                RoundedRectangle(cornerRadius: 24)
                    .fill(accentColor)
                    .blur(radius: 30)
                    .opacity(glowIntensity * 0.25)
                    .scaleEffect(1.03)
                
                // Dark glass background with premium shadows
                ZStack {
                    // Base dark fill
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color.black.opacity(0.5))
                    
                    // Frosted glass layer
                    RoundedRectangle(cornerRadius: 24)
                        .fill(.ultraThinMaterial)
                        .opacity(0.25)
                    
                    // Inner top highlight (light catch)
                    RoundedRectangle(cornerRadius: 24)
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
                    RoundedRectangle(cornerRadius: 24)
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
                    
                    // Bottom section: Chart
                    chartSection
                        .onChange(of: timeline.date) { _ in
                            updateTick()
                        }
                }
                
                // Buy/Sell Overlay Animation
                if overlayText != nil {
                    tradeOverlay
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
        .onChange(of: pnl) { newValue in
            withAnimation(.interpolatingSpring(stiffness: 80, damping: 12)) {
                displayPNL = newValue
            }
        }
        .onChange(of: overlayText) { newValue in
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
    
    // MARK: - PNL Section (Unrealized/Live PNL)
    private var pnlSection: some View {
        HStack {
            // Left: Status
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: accentColor, radius: 4)
                    
                    Text(isProfitable ? "WINNING" : "LOSING")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .tracking(1)
                        .foregroundColor(accentColor)
                }
                
                // Timer
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.white.opacity(0.4))
                    
                    Text(formattedTime)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            
            Spacer()
            
            // Right: PNL Amount (Live/Unrealized)
            VStack(alignment: .trailing, spacing: 2) {
                // "Live" label
                Text("LIVE")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.4))
                
                // Main PNL
                HStack(spacing: 0) {
                    Text(isProfitable ? "+" : "-")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("$")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text(String(format: "%.2f", abs(displayPNL)))
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .contentTransition(.numericText())
                }
                .shadow(color: accentColor.opacity(0.8), radius: 10)
                
                // Percentage
                HStack(spacing: 4) {
                    Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 10, weight: .bold))
                    Text(String(format: "%.1f%%", abs(pnlPercent)))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                }
                .foregroundColor(accentColor)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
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
                
                // Focused dot
                focusedDot(width: width, height: height)
                    .offset(x: 16, y: 8)
            }
        }
        .padding(.bottom, 12)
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
    
    // MARK: - Chart Line
    private func tickChartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        let stepX = width / CGFloat(maxTicks - 1)
        
        return ZStack {
            // Fill
            Path { path in
                guard ticks.count > 1 else { return }
                let visibleTicks = Array(ticks.suffix(maxTicks))
                
                path.move(to: CGPoint(x: 0, y: height / 2))
                
                for (index, tick) in visibleTicks.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = (height / 2) - (tick * height * 0.4)
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                
                let lastX = CGFloat(visibleTicks.count - 1) * stepX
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
                let visibleTicks = Array(ticks.suffix(maxTicks))
                
                for (index, tick) in visibleTicks.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = (height / 2) - (tick * height * 0.4)
                    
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
        let y = (height / 2) - (currentTick * height * 0.4)
        let x = width - 10
        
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
        tickHistory = Array(repeating: 0, count: 10)
        lastPNL = 0
        microNoise = 0
        noiseVelocity = 0
        previousTick = 0
        
        withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
            glowIntensity = 1.0
        }
    }
    
    // MARK: - Update Tick
    private func updateTick() {
        elapsedTime = Date().timeIntervalSince(tradeStartTime)
        
        let normalizedPNL = CGFloat(max(-1, min(1, pnl / (betAmount * 0.5))))
        lastPNL += (normalizedPNL - lastPNL) * 0.08
        
        let randomAccel = CGFloat.random(in: -0.15...0.15)
        noiseVelocity = noiseVelocity * 0.85 + randomAccel
        noiseVelocity = max(-0.2, min(0.2, noiseVelocity))
        microNoise += noiseVelocity
        microNoise = microNoise * 0.95
        
        let newTick = lastPNL + microNoise * 0.15
        tickHistory.append(newTick)
        
        if tickHistory.count > maxTicks + 20 {
            tickHistory.removeFirst()
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        SimpleChartView(pnl: -15.5, betAmount: 100, tradeStartTime: Date().addingTimeInterval(-45))
            .frame(height: 260)
            .padding()
    }
}
