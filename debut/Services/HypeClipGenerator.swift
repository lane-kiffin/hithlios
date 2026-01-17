#if !WIDGET_EXTENSION
import SwiftUI
import AVFoundation
import Photos

// MARK: - Hypebeast Drop Style Clip
/// Supreme/Off-White product reveal aesthetic - your trade as a limited drop
struct HypeDropClipView: View {
    // Trade data
    let asset: String
    let direction: String
    let leverage: String
    let betAmount: Double
    let entryPrice: Double
    let exitPrice: Double
    let tickHistory: [CGFloat]
    let tradeDuration: TimeInterval
    let totalPnl: Double
    
    // User info
    let username: String
    let profileImage: UIImage?
    
    // Animation state (0.0 → 1.0)
    let animationProgress: CGFloat
    
    // MARK: - Computed Properties
    private var isProfitable: Bool { totalPnl >= 0 }
    
    private var pnlPercent: Double {
        guard betAmount > 0 else { return 0 }
        return (totalPnl / betAmount) * 100
    }
    
    // MARK: - Animation Phases
    // Phase 0: 0.00-0.06 - Initial strobe flash
    // Phase 1: 0.06-0.22 - Asset reveal
    // Phase 2: 0.22-0.38 - Leverage reveal  
    // Phase 3: 0.38-0.54 - Direction reveal
    // Phase 4: 0.54-0.78 - Chart replay (speed up → slow mo at close)
    // Phase 5: 0.78-1.00 - P&L count up with final reveal
    
    private var currentPhase: Int {
        if animationProgress < 0.06 { return 0 }
        if animationProgress < 0.22 { return 1 }
        if animationProgress < 0.38 { return 2 }
        if animationProgress < 0.54 { return 3 }
        if animationProgress < 0.78 { return 4 }
        return 5
    }
    
    // Strobe flash effect
    private var strobeOpacity: Double {
        // Initial flash
        if animationProgress < 0.02 { return Double(animationProgress / 0.02) }
        if animationProgress < 0.04 { return 1.0 - Double((animationProgress - 0.02) / 0.02) }
        
        // Transition flashes between phases
        let flashPoints: [CGFloat] = [0.22, 0.38, 0.54, 0.78]
        for point in flashPoints {
            if animationProgress >= point && animationProgress < point + 0.015 {
                return Double((animationProgress - point) / 0.015)
            }
            if animationProgress >= point + 0.015 && animationProgress < point + 0.03 {
                return 1.0 - Double((animationProgress - point - 0.015) / 0.015)
            }
        }
        return 0
    }
    
    // Phase-specific progress (0-1 within each phase)
    private var phaseProgress: CGFloat {
        switch currentPhase {
        case 0: return animationProgress / 0.06
        case 1: return (animationProgress - 0.06) / 0.16
        case 2: return (animationProgress - 0.22) / 0.16
        case 3: return (animationProgress - 0.38) / 0.16
        case 4: return (animationProgress - 0.54) / 0.24
        default: return (animationProgress - 0.78) / 0.22
        }
    }
    
    // Chart progress with speed ramp (fast → slow mo at end)
    private var chartProgress: CGFloat {
        guard currentPhase == 4 else { return currentPhase > 4 ? 1.0 : 0.0 }
        let t = phaseProgress
        // Ease: fast at start, dramatic slowdown at 80%+ (the "finishing move")
        if t < 0.7 {
            // Fast section - cover 90% of chart in first 70% of time
            return t / 0.7 * 0.9
        } else {
            // Slow mo section - last 10% of chart in remaining 30% of time
            let slowT = (t - 0.7) / 0.3
            return 0.9 + slowT * 0.1
        }
    }
    
    // MARK: - Body
    var body: some View {
        ZStack {
            // Pure black background
            Color.black
            
            // Main content based on phase
            Group {
                switch currentPhase {
                case 0:
                    // Opening flash - just black with strobe
                    EmptyView()
                    
                case 1:
                    // Asset reveal
                    assetReveal
                        .transition(.opacity)
                    
                case 2:
                    // Leverage reveal
                    leverageReveal
                        .transition(.opacity)
                    
                case 3:
                    // Direction reveal
                    directionReveal
                        .transition(.opacity)
                    
                case 4:
                    // Chart replay with slow-mo finish
                    chartReplay
                        .transition(.opacity)
                    
                default:
                    // P&L count up reveal
                    pnlReveal
                        .transition(.opacity)
                }
            }
            
            // Persistent header/footer
            VStack {
                headerBar
                    .opacity(currentPhase >= 1 ? 1 : 0)
                
                Spacer()
                
                footerBar
                    .opacity(currentPhase >= 1 ? 1 : 0)
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 60)
            
            // Strobe flash overlay
            if strobeOpacity > 0 {
                Color.white
                    .opacity(strobeOpacity * 0.95)
            }
            
            // Scan lines for that premium feel
            scanLines
                .opacity(0.03)
        }
        .frame(width: 720, height: 1280)
    }
    
    // MARK: - Header Bar
    private var headerBar: some View {
        HStack(alignment: .top) {
            // Logo
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 36)
            
            Spacer()
            
            // User info (moved to header)
            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(username.uppercased())
                        .font(.custom("Helvetica Neue", size: 14))
                        .fontWeight(.bold)
                        .tracking(2)
                        .foregroundColor(.white)
                    
                    Text("hit.one")
                        .font(.custom("Helvetica Neue", size: 11))
                        .foregroundColor(.white.opacity(0.4))
                }
                
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 40, height: 40)
                        .overlay(
                            Text(String(username.prefix(1)).uppercased())
                                .font(.custom("Helvetica Neue", size: 16))
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        )
                }
            }
        }
    }
    
    // MARK: - Footer Bar
    private var footerBar: some View {
        HStack(alignment: .bottom) {
            // Position size
            VStack(alignment: .leading, spacing: 2) {
                Text("POSITION")
                    .font(.custom("Helvetica Neue", size: 10))
                    .fontWeight(.medium)
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.4))
                
                Text("$\(String(format: "%.0f", betAmount))")
                    .font(.custom("Helvetica Neue", size: 14))
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            // Duration
            VStack(alignment: .trailing, spacing: 2) {
                Text("DURATION")
                    .font(.custom("Helvetica Neue", size: 10))
                    .fontWeight(.medium)
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.4))
                
                Text(formatDuration(tradeDuration))
                    .font(.custom("Helvetica Neue", size: 14))
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }
        }
    }
    
    // MARK: - Chart Replay (Speed up → Slow mo at close)
    private var chartReplay: some View {
        let accentColor = isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        
        return VStack(spacing: 20) {
            // Label
            Text("\"TRADE\"")
                .font(.custom("Helvetica Neue", size: 14))
                .fontWeight(.medium)
                .tracking(6)
                .foregroundColor(.white.opacity(0.5))
            
            // Chart container
            ZStack {
                // Glass background
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
                
                // Chart
                GeometryReader { geo in
                    chartView(width: geo.size.width - 40, height: geo.size.height - 40, accentColor: accentColor)
                        .offset(x: 20, y: 20)
                }
            }
            .frame(height: 300)
            .padding(.horizontal, 40)
            
            // "CLOSE" indicator when in slow-mo section
            if chartProgress > 0.85 {
                HStack(spacing: 8) {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                    Text("CLOSING")
                        .font(.custom("Helvetica Neue", size: 12))
                        .fontWeight(.bold)
                        .tracking(4)
                        .foregroundColor(accentColor)
                }
                .opacity(Double((chartProgress - 0.85) / 0.15))
            }
        }
    }
    
    // Chart drawing
    private func chartView(width: CGFloat, height: CGFloat, accentColor: Color) -> some View {
        guard tickHistory.count > 1 else {
            return AnyView(EmptyView())
        }
        
        let visibleCount = max(2, Int(CGFloat(tickHistory.count) * chartProgress))
        let visibleTicks = Array(tickHistory.prefix(visibleCount))
        
        let stepX = width / CGFloat(max(tickHistory.count - 1, 1))
        
        let minTick = tickHistory.min() ?? 0
        let maxTick = tickHistory.max() ?? 0
        let maxScale = height * 0.8
        let availableHeight = maxScale / 2
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return AnyView(
            ZStack {
                // Entry line
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height / 2))
                    path.addLine(to: CGPoint(x: width, y: height / 2))
                }
                .stroke(Color.white.opacity(0.1), style: StrokeStyle(lineWidth: 1, dash: [6, 6]))
                
                // Fill gradient
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height / 2))
                    for (i, tick) in visibleTicks.enumerated() {
                        let x = CGFloat(i) * stepX
                        let y = (height / 2) - (tick * scaleFactor)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    path.addLine(to: CGPoint(x: CGFloat(visibleTicks.count - 1) * stepX, y: height / 2))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [accentColor.opacity(0.4), accentColor.opacity(0.1), accentColor.opacity(0)],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                
                // Line
                Path { path in
                    for (i, tick) in visibleTicks.enumerated() {
                        let x = CGFloat(i) * stepX
                        let y = (height / 2) - (tick * scaleFactor)
                        if i == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(
                    accentColor,
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.6), radius: 6)
                
                // End dot with glow (prominent during slow-mo)
                if let lastTick = visibleTicks.last {
                    let x = CGFloat(visibleTicks.count - 1) * stepX
                    let y = (height / 2) - (lastTick * scaleFactor)
                    let isSlowMo = chartProgress > 0.85
                    
                    ZStack {
                        // Outer glow (bigger during slow-mo)
                        Circle()
                            .fill(accentColor.opacity(0.2))
                            .frame(width: isSlowMo ? 40 : 24, height: isSlowMo ? 40 : 24)
                            .blur(radius: isSlowMo ? 8 : 4)
                        
                        Circle()
                            .fill(accentColor.opacity(0.4))
                            .frame(width: isSlowMo ? 20 : 14, height: isSlowMo ? 20 : 14)
                        
                        Circle()
                            .fill(accentColor)
                            .frame(width: isSlowMo ? 12 : 8, height: isSlowMo ? 12 : 8)
                            .shadow(color: accentColor, radius: isSlowMo ? 8 : 4)
                    }
                    .position(x: x, y: y)
                }
            }
            .frame(width: width, height: height)
            .drawingGroup()
        )
    }
    
    // MARK: - Slot Machine Options
    private let assetOptions = ["BTC", "ETH", "SOL"]
    private let leverageOptions = ["500", "600", "700", "800", "900", "1000"]
    private let directionOptions = ["LONG", "SHORT"]
    
    // Spinning slot logic - spins fast then slows to land on real value
    private func spinningValue<T>(options: [T], finalValue: T, progress: CGFloat) -> T where T: Equatable {
        // Spin until 80% progress, then lock to final value
        if progress >= 0.8 {
            return finalValue
        }
        
        // Calculate spin speed (fast at start, slowing down)
        let spinSpeed = 1.0 - (progress / 0.8) // 1.0 → 0.0
        let cyclesPerSecond: CGFloat = 15 * spinSpeed + 2 // 17 → 2 cycles
        let totalCycles = progress * cyclesPerSecond * 10
        let currentIndex = Int(totalCycles) % options.count
        
        return options[currentIndex]
    }
    
    // MARK: - Asset Reveal
    private var assetReveal: some View {
        let displayAsset = spinningValue(options: assetOptions, finalValue: asset, progress: phaseProgress)
        let isLanded = phaseProgress >= 0.8
        
        return VStack(spacing: 0) {
            // Off-White style quotes
            Text("\"ASSET\"")
                .font(.custom("Helvetica Neue", size: 14))
                .fontWeight(.medium)
                .tracking(6)
                .foregroundColor(.white.opacity(0.5))
                .offset(y: 20 * (1 - min(phaseProgress * 2, 1)))
                .opacity(Double(min(phaseProgress * 2, 1)))
            
            Spacer().frame(height: 30)
            
            // Main asset name - spinning then landing
            ZStack {
                Text(displayAsset)
                    .font(.custom("Helvetica Neue", size: 120))
                    .fontWeight(.black)
                    .tracking(-2)
                    .foregroundColor(.white)
                    .blur(radius: isLanded ? 0 : 4)
                    .opacity(isLanded ? 1.0 : 0.7)
            }
            .scaleEffect(isLanded ? 1.0 : 0.95)
            // Landing bounce effect
            .scaleEffect(isLanded && phaseProgress < 0.9 ? 1.05 : 1.0)
            
            Spacer().frame(height: 20)
            
            // Decorative line - appears on land
            Rectangle()
                .fill(Color.white)
                .frame(width: isLanded ? 200 : 0, height: 2)
        }
    }
    
    // MARK: - Leverage Reveal
    private var leverageReveal: some View {
        let leverageNum = leverage.replacingOccurrences(of: "x", with: "")
        let displayLeverage = spinningValue(options: leverageOptions, finalValue: leverageNum, progress: phaseProgress)
        let isLanded = phaseProgress >= 0.8
        
        return VStack(spacing: 0) {
            Text("\"LEVERAGE\"")
                .font(.custom("Helvetica Neue", size: 14))
                .fontWeight(.medium)
                .tracking(6)
                .foregroundColor(.white.opacity(0.5))
                .offset(y: 20 * (1 - min(phaseProgress * 2, 1)))
                .opacity(Double(min(phaseProgress * 2, 1)))
            
            Spacer().frame(height: 30)
            
            // Leverage value - spinning
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                Text(displayLeverage)
                    .font(.custom("Helvetica Neue", size: 160))
                    .fontWeight(.black)
                    .foregroundColor(.white)
                    .blur(radius: isLanded ? 0 : 4)
                    .opacity(isLanded ? 1.0 : 0.7)
                    .monospacedDigit()
                
                Text("×")
                    .font(.custom("Helvetica Neue", size: 80))
                    .fontWeight(.light)
                    .foregroundColor(.white.opacity(0.6))
                    .offset(y: -20)
            }
            .scaleEffect(isLanded ? 1.0 : 0.95)
            .scaleEffect(isLanded && phaseProgress < 0.9 ? 1.05 : 1.0)
            
            Spacer().frame(height: 20)
            
            Rectangle()
                .fill(Color.white)
                .frame(width: isLanded ? 200 : 0, height: 2)
        }
    }
    
    // MARK: - Direction Reveal
    private var directionReveal: some View {
        let displayDirection = spinningValue(options: directionOptions, finalValue: direction.uppercased(), progress: phaseProgress)
        let isLanded = phaseProgress >= 0.8
        let isLong = displayDirection == "LONG"
        let directionColor = isLong ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        
        return VStack(spacing: 0) {
            Text("\"SIDE\"")
                .font(.custom("Helvetica Neue", size: 14))
                .fontWeight(.medium)
                .tracking(6)
                .foregroundColor(.white.opacity(0.5))
                .offset(y: 20 * (1 - min(phaseProgress * 2, 1)))
                .opacity(Double(min(phaseProgress * 2, 1)))
            
            Spacer().frame(height: 30)
            
            // Direction with arrow - spinning
            HStack(spacing: 20) {
                Image(systemName: isLong ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 60, weight: .bold))
                    .foregroundColor(isLanded ? directionColor : .white.opacity(0.5))
                
                Text(displayDirection)
                    .font(.custom("Helvetica Neue", size: 80))
                    .fontWeight(.black)
                    .foregroundColor(.white)
                    .blur(radius: isLanded ? 0 : 4)
                    .opacity(isLanded ? 1.0 : 0.7)
            }
            .scaleEffect(isLanded ? 1.0 : 0.95)
            .scaleEffect(isLanded && phaseProgress < 0.9 ? 1.05 : 1.0)
            
            Spacer().frame(height: 20)
            
            Rectangle()
                .fill(isLanded ? directionColor : Color.white.opacity(0.3))
                .frame(width: isLanded ? 200 : 100, height: 2)
        }
    }
    
    // MARK: - P&L Reveal (Count Up)
    private var pnlReveal: some View {
        let accentColor = isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        
        // Count up animation - fast at first, slows down at the end
        let countProgress = easeOutExpo(Double(phaseProgress))
        let displayPnl = abs(totalPnl) * countProgress
        let displayPercent = abs(pnlPercent) * countProgress
        
        return VStack(spacing: 24) {
            // Status label
            Text(isProfitable ? "\"PROFIT\"" : "\"LOSS\"")
                .font(.custom("Helvetica Neue", size: 14))
                .fontWeight(.medium)
                .tracking(6)
                .foregroundColor(accentColor.opacity(0.7))
                .opacity(Double(min(1, phaseProgress * 3)))
            
            // Main P&L number - counting up
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                Text(isProfitable ? "+" : "−")
                    .font(.custom("Helvetica Neue", size: 90))
                    .fontWeight(.bold)
                    .foregroundColor(accentColor)
                
                Text("$")
                    .font(.custom("Helvetica Neue", size: 70))
                    .fontWeight(.medium)
                    .foregroundColor(.white.opacity(0.7))
                    .offset(y: -12)
                
                Text(formatPNLAnimated(displayPnl))
                    .font(.custom("Helvetica Neue", size: 110))
                    .fontWeight(.black)
                    .foregroundColor(.white)
                    .monospacedDigit()
            }
            .shadow(color: accentColor.opacity(0.3), radius: 20)
            
            // Percentage - also counting
            HStack(spacing: 8) {
                Image(systemName: isProfitable ? "arrow.up" : "arrow.down")
                    .font(.system(size: 24, weight: .bold))
                
                Text(String(format: "%.1f%%", displayPercent))
                    .font(.custom("Helvetica Neue", size: 36))
                    .fontWeight(.bold)
                    .monospacedDigit()
            }
            .foregroundColor(accentColor)
            
            Spacer().frame(height: 40)
            
            // Trade info row (fades in after count)
            if phaseProgress > 0.6 {
                HStack(spacing: 50) {
                    VStack(spacing: 4) {
                        Text("ENTRY")
                            .font(.custom("Helvetica Neue", size: 10))
                            .fontWeight(.medium)
                            .tracking(2)
                            .foregroundColor(.white.opacity(0.4))
                        Text(formatPrice(entryPrice))
                            .font(.custom("Helvetica Neue", size: 18))
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }
                    
                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white.opacity(0.3))
                    
                    VStack(spacing: 4) {
                        Text("EXIT")
                            .font(.custom("Helvetica Neue", size: 10))
                            .fontWeight(.medium)
                            .tracking(2)
                            .foregroundColor(.white.opacity(0.4))
                        Text(formatPrice(exitPrice))
                            .font(.custom("Helvetica Neue", size: 18))
                            .fontWeight(.bold)
                            .foregroundColor(accentColor)
                    }
                }
                .opacity(Double((phaseProgress - 0.6) / 0.4))
            }
        }
    }
    
    // Exponential ease out for satisfying count-up
    private func easeOutExpo(_ t: Double) -> Double {
        return t == 1.0 ? 1.0 : 1.0 - pow(2, -10 * t)
    }
    
    // Format P&L with decimal animation
    private func formatPNLAnimated(_ value: Double) -> String {
        if value >= 1000 { return String(format: "%.0f", value) }
        return String(format: "%.2f", value)
    }
    
    // MARK: - Scan Lines Effect
    private var scanLines: some View {
        GeometryReader { geo in
            VStack(spacing: 2) {
                ForEach(0..<Int(geo.size.height / 4), id: \.self) { _ in
                    Rectangle()
                        .fill(Color.white)
                        .frame(height: 1)
                    Spacer().frame(height: 3)
                }
            }
        }
        .allowsHitTesting(false)
    }
    
    // MARK: - Helpers
    private func formatPrice(_ price: Double) -> String {
        if price < 0.01 { return String(format: "$%.6f", price) }
        if price < 1 { return String(format: "$%.4f", price) }
        return String(format: "$%.2f", price)
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        if minutes > 0 { return "\(minutes)m \(seconds)s" }
        return "\(seconds)s"
    }
}

// MARK: - Hype Clip Generator
class HypeClipGenerator {
    
    /// Generates a hypebeast-style clip from TradeRecapRecord
    @MainActor
    static func generateClip(
        trade: TradeRecapRecord,
        profileImage: UIImage?
    ) async -> URL? {
        return await generateClipInternal(
            asset: trade.asset,
            direction: trade.direction,
            leverage: "\(trade.leverage)x",
            betAmount: trade.betAmount,
            entryPrice: trade.entryPrice,
            exitPrice: trade.closePrice,
            tickHistory: trade.getTickHistory(),
            tradeDuration: trade.tradeDuration,
            totalPnl: trade.totalPnl,
            username: trade.username ?? "Trader",
            profileImage: profileImage
        )
    }
    
    /// Generates a hypebeast-style clip from MysteryTrade
    @MainActor
    static func generateClip(
        trade: MysteryTrade,
        tickHistory: [CGFloat],
        entryPrice: Double,
        exitPrice: Double,
        tradeDuration: TimeInterval,
        totalPnl: Double,
        totalBuyAmount: Double,
        username: String,
        profileImage: UIImage?
    ) async -> URL? {
        return await generateClipInternal(
            asset: trade.asset,
            direction: trade.direction,
            leverage: trade.leverage,
            betAmount: totalBuyAmount,
            entryPrice: entryPrice,
            exitPrice: exitPrice,
            tickHistory: tickHistory,
            tradeDuration: tradeDuration,
            totalPnl: totalPnl,
            username: username,
            profileImage: profileImage
        )
    }
    
    /// Internal implementation
    @MainActor
    private static func generateClipInternal(
        asset: String,
        direction: String,
        leverage: String,
        betAmount: Double,
        entryPrice: Double,
        exitPrice: Double,
        tickHistory: [CGFloat],
        tradeDuration: TimeInterval,
        totalPnl: Double,
        username: String,
        profileImage: UIImage?
    ) async -> URL? {
        let size = CGSize(width: 720, height: 1280)
        let fps: Int32 = 30
        let duration: Double = 6.0 // 6 seconds
        let totalFrames = Int(duration * Double(fps))
        
        print("🔥 Generating Hypebeast drop clip...")
        
        let tempDir = FileManager.default.temporaryDirectory
        let videoURL = tempDir.appendingPathComponent("hype_clip_\(UUID().uuidString).mp4")
        
        guard let videoWriter = try? AVAssetWriter(outputURL: videoURL, fileType: .mp4) else {
            print("❌ HypeClip: Failed to create video writer")
            return nil
        }
        
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size.width,
            AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 4_000_000, // Higher bitrate for clean blacks
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: 30
            ]
        ]
        
        let videoWriterInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoWriterInput.expectsMediaDataInRealTime = false
        
        let pixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: size.width,
            kCVPixelBufferHeightKey as String: size.height
        ]
        
        let pixelBufferAdaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoWriterInput,
            sourcePixelBufferAttributes: pixelBufferAttributes
        )
        
        guard videoWriter.canAdd(videoWriterInput) else {
            print("❌ HypeClip: Cannot add video input")
            return nil
        }
        videoWriter.add(videoWriterInput)
        guard videoWriter.startWriting() else {
            print("❌ HypeClip: Failed to start writing")
            return nil
        }
        videoWriter.startSession(atSourceTime: .zero)
        
        var frameCount: Int64 = 0
        
        for frame in 0..<totalFrames {
            autoreleasepool {
                let progress = CGFloat(frame) / CGFloat(totalFrames - 1)
                let presentationTime = CMTime(value: frameCount, timescale: fps)
                
                let clipView = HypeDropClipView(
                    asset: asset,
                    direction: direction,
                    leverage: leverage,
                    betAmount: betAmount,
                    entryPrice: entryPrice,
                    exitPrice: exitPrice,
                    tickHistory: tickHistory,
                    tradeDuration: tradeDuration,
                    totalPnl: totalPnl,
                    username: username,
                    profileImage: profileImage,
                    animationProgress: progress
                )
                
                var frameImage: UIImage?
                if #available(iOS 16.0, *) {
                    let renderer = ImageRenderer(content: clipView)
                    renderer.scale = 1.0
                    frameImage = renderer.uiImage
                }
                
                guard let image = frameImage,
                      let cgImage = image.cgImage,
                      let pixelBufferPool = pixelBufferAdaptor.pixelBufferPool else {
                    return
                }
                
                var pixelBuffer: CVPixelBuffer?
                let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pixelBufferPool, &pixelBuffer)
                guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return }
                
                CVPixelBufferLockBaseAddress(buffer, [])
                
                if let context = CGContext(
                    data: CVPixelBufferGetBaseAddress(buffer),
                    width: Int(size.width),
                    height: Int(size.height),
                    bitsPerComponent: 8,
                    bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
                ) {
                    context.draw(cgImage, in: CGRect(origin: .zero, size: size))
                }
                
                CVPixelBufferUnlockBaseAddress(buffer, [])
                
                if videoWriterInput.isReadyForMoreMediaData {
                    pixelBufferAdaptor.append(buffer, withPresentationTime: presentationTime)
                    frameCount += 1
                }
            }
            
            // Yield periodically to prevent blocking
            if frame % 30 == 0 {
                await Task.yield()
            }
        }
        
        videoWriterInput.markAsFinished()
        
        await withCheckedContinuation { continuation in
            videoWriter.finishWriting {
                continuation.resume()
            }
        }
        
        guard videoWriter.status == .completed else {
            print("❌ HypeClip: Video writing failed - \(videoWriter.error?.localizedDescription ?? "unknown")")
            try? FileManager.default.removeItem(at: videoURL)
            return nil
        }
        
        print("✅ Hypebeast clip generated: \(videoURL)")
        return videoURL
    }
}
#endif

