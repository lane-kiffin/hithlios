#if !WIDGET_EXTENSION
import SwiftUI
import AVFoundation
import Photos

// MARK: - Slot Machine Vegas Style Clip
/// Premium casino/Vegas aesthetic with dramatic reel reveals and jackpot animations
struct SlotMachineClipView: View {
    // Trade data
    let asset: String
    let direction: String
    let leverage: String
    let betAmount: Double
    let entryPrice: Double
    let exitPrice: Double
    let tickHistory: [CGFloat]
    let markers: [ChartMarker]
    let tradeDuration: TimeInterval
    let totalPnl: Double
    
    // User info
    let username: String
    let profileImage: UIImage?
    
    // Animation state (0.0 → 1.0)
    let animationProgress: CGFloat
    
    // MARK: - Computed Properties
    private var isProfitable: Bool { totalPnl >= 0 }
    
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private var pnlPercent: Double {
        guard betAmount > 0 else { return 0 }
        return (totalPnl / betAmount) * 100
    }
    
    // MARK: - Animation Phases (timeline-based)
    // Phase 0: 0.00-0.05 - Intro flash
    // Phase 1: 0.05-0.25 - Slot reels spinning
    // Phase 2: 0.25-0.40 - Reels stop one by one
    // Phase 3: 0.40-0.55 - JACKPOT flash + chart burst
    // Phase 4: 0.55-0.85 - Chart animates with PNL
    // Phase 5: 0.85-1.00 - Final reveal + confetti
    
    private var introFlashOpacity: Double {
        if animationProgress < 0.02 { return Double(animationProgress / 0.02) }
        if animationProgress < 0.05 { return 1.0 - Double((animationProgress - 0.02) / 0.03) }
        return 0
    }
    
    private var reelSpinProgress: CGFloat {
        if animationProgress < 0.05 { return 0 }
        if animationProgress < 0.25 { return (animationProgress - 0.05) / 0.20 }
        return 1.0
    }
    
    // Each reel stops at different times
    private var reel1Stopped: Bool { animationProgress >= 0.28 }
    private var reel2Stopped: Bool { animationProgress >= 0.33 }
    private var reel3Stopped: Bool { animationProgress >= 0.38 }
    
    private var jackpotFlashOpacity: Double {
        if animationProgress < 0.40 { return 0 }
        if animationProgress < 0.42 { return Double((animationProgress - 0.40) / 0.02) }
        if animationProgress < 0.48 { return 1.0 }
        if animationProgress < 0.52 { return 1.0 - Double((animationProgress - 0.48) / 0.04) }
        return 0
    }
    
    private var chartBurstScale: CGFloat {
        if animationProgress < 0.40 { return 0.0 }
        if animationProgress < 0.55 {
            let t = (animationProgress - 0.40) / 0.15
            // Overshoot bounce
            return 1.0 + 0.15 * sin(t * .pi)
        }
        return 1.0
    }
    
    private var chartProgress: CGFloat {
        if animationProgress < 0.55 { return 0 }
        if animationProgress < 0.85 { return (animationProgress - 0.55) / 0.30 }
        return 1.0
    }
    
    private var pnlRevealProgress: Double {
        if animationProgress < 0.75 { return 0 }
        if animationProgress < 0.85 { return Double((animationProgress - 0.75) / 0.10) }
        return 1.0
    }
    
    private var showConfetti: Bool { animationProgress >= 0.85 && isProfitable }
    private var showSkulls: Bool { animationProgress >= 0.85 && !isProfitable }
    
    private var finalCardOpacity: Double {
        if animationProgress < 0.88 { return 0 }
        return min(1.0, Double((animationProgress - 0.88) / 0.07))
    }
    
    // MARK: - Body
    var body: some View {
        ZStack {
            // Casino background
            casinoBackground
            
            // Main content
            VStack(spacing: 0) {
                // Header with logo and user
                headerSection
                    .padding(.top, 50)
                    .padding(.horizontal, 32)
                
                Spacer()
                
                // Slot machine section
                if animationProgress < 0.55 {
                    slotMachineSection
                        .transition(.scale.combined(with: .opacity))
                }
                
                // Chart section (bursts in after slots)
                if animationProgress >= 0.40 {
                    chartSection
                        .scaleEffect(chartBurstScale)
                        .opacity(animationProgress >= 0.40 ? 1 : 0)
                        .padding(.horizontal, 24)
                }
                
                Spacer()
                
                // PNL reveal section
                if pnlRevealProgress > 0 {
                    pnlRevealSection
                        .opacity(pnlRevealProgress)
                        .scaleEffect(0.8 + 0.2 * pnlRevealProgress)
                }
                
                // Footer
                footerSection
                    .padding(.horizontal, 32)
                    .padding(.bottom, 50)
                    .opacity(finalCardOpacity)
            }
            
            // Jackpot flash overlay
            if jackpotFlashOpacity > 0 {
                jackpotFlash
                    .opacity(jackpotFlashOpacity)
            }
            
            // Intro flash
            if introFlashOpacity > 0 {
                Color.white
                    .opacity(introFlashOpacity * 0.8)
                    .ignoresSafeArea()
            }
            
            // Confetti/particles overlay
            if showConfetti {
                confettiOverlay
            }
            
            if showSkulls {
                skullOverlay
            }
        }
        .frame(width: 720, height: 1280)
    }
    
    // MARK: - Casino Background
    private var casinoBackground: some View {
        ZStack {
            // Deep purple/black casino gradient
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.02, blue: 0.15),
                    Color(red: 0.02, green: 0.02, blue: 0.08),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            
            // Neon glow strips (casino lights effect)
            VStack(spacing: 0) {
                // Top neon bar
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.2, blue: 0.6).opacity(0.6),
                                Color(red: 0.6, green: 0.2, blue: 1.0).opacity(0.4),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 120)
                    .blur(radius: 30)
                
                Spacer()
                
                // Bottom neon bar
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.clear,
                                accentColor.opacity(0.3),
                                accentColor.opacity(0.5)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 150)
                    .blur(radius: 40)
            }
            
            // Subtle grid pattern (casino floor feel)
            GeometryReader { geo in
                Path { path in
                    let spacing: CGFloat = 60
                    for x in stride(from: 0, to: geo.size.width, by: spacing) {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: geo.size.height))
                    }
                    for y in stride(from: 0, to: geo.size.height, by: spacing) {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                }
                .stroke(Color.white.opacity(0.03), lineWidth: 1)
            }
            
            // Center spotlight
            RadialGradient(
                colors: [
                    Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.08),
                    Color.clear
                ],
                center: .center,
                startRadius: 50,
                endRadius: 400
            )
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        HStack {
            // Logo
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 44)
            
            Spacer()
            
            // User info
            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(username)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("hit.one")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                }
                
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 44, height: 44)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 2))
                } else {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [accentColor.opacity(0.6), accentColor.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 44, height: 44)
                        .overlay(
                            Text(String(username.prefix(1)).uppercased())
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        )
                }
            }
        }
    }
    
    // MARK: - Slot Machine Section
    private var slotMachineSection: some View {
        VStack(spacing: 24) {
            // "SPIN TO WIN" header
            Text("🎰 TRADE REVEAL 🎰")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .tracking(3)
                .foregroundColor(Color(red: 1.0, green: 0.85, blue: 0.3))
                .shadow(color: Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.8), radius: 10)
            
            // Slot machine frame
            HStack(spacing: 16) {
                slotReel(
                    title: "ASSET",
                    value: asset,
                    isStopped: reel1Stopped,
                    spinOffset: reelSpinProgress * 2000,
                    color: Color(red: 1.0, green: 0.45, blue: 0.4)
                )
                
                slotReel(
                    title: "LEVERAGE",
                    value: leverage,
                    isStopped: reel2Stopped,
                    spinOffset: reelSpinProgress * 2500,
                    color: Color(red: 1.0, green: 0.75, blue: 0.3)
                )
                
                slotReel(
                    title: "SIDE",
                    value: direction.uppercased(),
                    isStopped: reel3Stopped,
                    spinOffset: reelSpinProgress * 3000,
                    color: Color(red: 0.4, green: 0.85, blue: 1.0)
                )
            }
            .padding(24)
            .background(slotMachineFrame)
        }
        .padding(.horizontal, 32)
    }
    
    // Individual slot reel
    private func slotReel(title: String, value: String, isStopped: Bool, spinOffset: CGFloat, color: Color) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .tracking(2)
                .foregroundColor(.white.opacity(0.7))
            
            ZStack {
                // Reel window
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(color.opacity(0.6), lineWidth: 2)
                    )
                
                // Spinning symbols or final value
                if isStopped {
                    // Final value with glow
                    Text(value)
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: color, radius: 8)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    // Spinning blur effect
                    VStack(spacing: 4) {
                        ForEach(0..<5) { i in
                            Text(spinSymbol(for: title, index: i, offset: spinOffset))
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.3))
                        }
                    }
                    .offset(y: spinOffset.truncatingRemainder(dividingBy: 100) - 50)
                    .blur(radius: 3)
                }
            }
            .frame(width: 100, height: 60)
            .clipped()
        }
    }
    
    // Generate spinning symbols
    private func spinSymbol(for title: String, index: Int, offset: CGFloat) -> String {
        let symbols: [String]
        switch title {
        case "ASSET":
            symbols = ["BTC", "ETH", "SOL", "DOGE", "PEPE", "WIF"]
        case "LEVERAGE":
            symbols = ["10x", "25x", "50x", "100x", "200x"]
        default:
            symbols = ["LONG", "SHORT"]
        }
        let idx = (index + Int(offset / 50)) % symbols.count
        return symbols[idx]
    }
    
    // Slot machine frame styling
    private var slotMachineFrame: some View {
        ZStack {
            // Outer glow
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.6, green: 0.3, blue: 0.0).opacity(0.4),
                            Color(red: 0.4, green: 0.2, blue: 0.0).opacity(0.3)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            
            // Inner dark
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.6))
                .padding(4)
            
            // Gold border
            RoundedRectangle(cornerRadius: 24)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color(red: 1.0, green: 0.85, blue: 0.3),
                            Color(red: 0.8, green: 0.6, blue: 0.2),
                            Color(red: 1.0, green: 0.85, blue: 0.3)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 3
                )
        }
        .shadow(color: Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.3), radius: 20)
    }
    
    // MARK: - Chart Section
    private var chartSection: some View {
        ZStack {
            // Glass container
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.5))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(accentColor.opacity(0.4), lineWidth: 2)
                )
                .shadow(color: accentColor.opacity(0.3), radius: 16)
            
            VStack(spacing: 12) {
                // Live indicator
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 8, height: 8)
                            .shadow(color: .red, radius: 4)
                        Text("LIVE TRADE")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .tracking(1)
                            .foregroundColor(.white.opacity(0.6))
                    }
                    
                    Spacer()
                    
                    Text(formatDuration(tradeDuration))
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                
                // Chart
                GeometryReader { geo in
                    chartView(width: geo.size.width - 24, height: geo.size.height - 8)
                        .offset(x: 12, y: 4)
                }
                .padding(.bottom, 12)
            }
        }
        .frame(height: 280)
    }
    
    // Chart drawing
    private func chartView(width: CGFloat, height: CGFloat) -> some View {
        let visibleCount = max(1, Int(CGFloat(tickHistory.count) * chartProgress))
        let visibleTicks = Array(tickHistory.prefix(visibleCount))
        
        guard visibleTicks.count > 1 else {
            return AnyView(EmptyView())
        }
        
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
                .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [6, 6]))
                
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
                        colors: [accentColor.opacity(0.5), accentColor.opacity(0.1), accentColor.opacity(0)],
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
                    LinearGradient(colors: [accentColor.opacity(0.5), accentColor], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.7), radius: 8)
                
                // End dot
                if let lastTick = visibleTicks.last {
                    let x = CGFloat(visibleTicks.count - 1) * stepX
                    let y = (height / 2) - (lastTick * scaleFactor)
                    
                    ZStack {
                        Circle().fill(accentColor.opacity(0.2)).frame(width: 32, height: 32)
                        Circle().fill(accentColor.opacity(0.4)).frame(width: 20, height: 20)
                        Circle().fill(accentColor).frame(width: 12, height: 12).shadow(color: accentColor, radius: 6)
                    }
                    .position(x: x, y: y)
                }
            }
            .frame(width: width, height: height)
        )
    }
    
    // MARK: - PNL Reveal Section
    private var pnlRevealSection: some View {
        VStack(spacing: 12) {
            // Status
            Text(isProfitable ? "🎉 JACKPOT! 🎉" : "💀 REKT 💀")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(isProfitable ? Color(red: 1.0, green: 0.85, blue: 0.3) : Color.red)
                .shadow(color: (isProfitable ? Color(red: 1.0, green: 0.85, blue: 0.3) : Color.red).opacity(0.8), radius: 12)
            
            // Main PNL
            HStack(spacing: 0) {
                Text(isProfitable ? "+" : "-")
                    .font(.system(size: 72, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
                Text("$")
                    .font(.system(size: 72, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(String(format: "%.2f", abs(totalPnl * pnlRevealProgress)))
                    .font(.system(size: 72, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .contentTransition(.numericText())
            }
            .shadow(color: accentColor.opacity(0.5), radius: 16)
            
            // Percentage
            HStack(spacing: 6) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 20, weight: .bold))
                Text(String(format: "%.1f%%", abs(pnlPercent * pnlRevealProgress)))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
            }
            .foregroundColor(accentColor)
        }
        .padding(.horizontal, 32)
    }
    
    // MARK: - Footer Section
    private var footerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("POSITION")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text("$\(String(format: "%.2f", betAmount))")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            VStack(spacing: 4) {
                Text("ENTRY")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text(formatPrice(entryPrice))
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("EXIT")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text(formatPrice(exitPrice))
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
            }
        }
    }
    
    // MARK: - Jackpot Flash
    private var jackpotFlash: some View {
        ZStack {
            // Gold flash
            Color(red: 1.0, green: 0.85, blue: 0.3)
                .opacity(0.3)
            
            // Center burst
            RadialGradient(
                colors: [
                    Color.white.opacity(0.8),
                    Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.5),
                    Color.clear
                ],
                center: .center,
                startRadius: 0,
                endRadius: 500
            )
            
            // JACKPOT text
            if isProfitable {
                Text("💰 WINNER! 💰")
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: Color(red: 1.0, green: 0.85, blue: 0.3), radius: 20)
            }
        }
        .ignoresSafeArea()
    }
    
    // MARK: - Confetti Overlay
    private var confettiOverlay: some View {
        let yProgress = (animationProgress - 0.85) / 0.15
        let frameWidth: CGFloat = 720
        let frameHeight: CGFloat = 1280
        
        return ZStack {
            ForEach(0..<20, id: \.self) { i in
                confettiParticle(index: i, yProgress: yProgress, width: frameWidth, height: frameHeight)
            }
        }
        .frame(width: frameWidth, height: frameHeight)
        .allowsHitTesting(false)
    }
    
    private func confettiParticle(index: Int, yProgress: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        let seed = Double(index)
        let x = (sin(seed * 0.7) * 0.5 + 0.5) * width
        let y = -50 + (height + 100) * yProgress + sin(seed * 2) * 30
        let emojis = ["💰", "🪙", "💵", "💎", "⭐️", "✨", "🎉", "🎊", "💸", "🤑"]
        
        return Text(emojis[index % emojis.count])
            .font(.system(size: 28 + CGFloat(index % 3) * 8))
            .position(x: x, y: y)
            .rotationEffect(.degrees(Double(index) * 25 + Double(yProgress) * 360))
            .opacity(yProgress < 1.0 ? 1.0 : 0.0)
    }
    
    // MARK: - Skull Overlay (for losses)
    private var skullOverlay: some View {
        let yProgress = (animationProgress - 0.85) / 0.15
        let frameWidth: CGFloat = 720
        let frameHeight: CGFloat = 1280
        
        return ZStack {
            ForEach(0..<12, id: \.self) { i in
                skullParticle(index: i, yProgress: yProgress, width: frameWidth, height: frameHeight)
            }
        }
        .frame(width: frameWidth, height: frameHeight)
        .allowsHitTesting(false)
    }
    
    private func skullParticle(index: Int, yProgress: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        let seed = Double(index)
        let x = (sin(seed * 0.9) * 0.5 + 0.5) * width
        let y = -30 + (height + 60) * yProgress * 0.7
        let skulls = ["💀", "☠️", "👻", "😵", "📉"]
        
        return Text(skulls[index % skulls.count])
            .font(.system(size: 24 + CGFloat(index % 2) * 12))
            .position(x: x, y: y)
            .opacity(0.7)
            .rotationEffect(.degrees(Double(index) * 15))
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

// MARK: - Slot Machine Clip Generator
class SlotMachineClipGenerator {
    
    /// Generates a Vegas-style slot machine clip from TradeRecapRecord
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
            markers: trade.getChartMarkers(),
            tradeDuration: trade.tradeDuration,
            totalPnl: trade.totalPnl,
            username: trade.username ?? "Trader",
            profileImage: profileImage
        )
    }
    
    /// Generates a Vegas-style slot machine clip from MysteryTrade
    @MainActor
    static func generateClip(
        trade: MysteryTrade,
        tickHistory: [CGFloat],
        chartMarkers: [ChartMarker],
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
            markers: chartMarkers,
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
        markers: [ChartMarker],
        tradeDuration: TimeInterval,
        totalPnl: Double,
        username: String,
        profileImage: UIImage?
    ) async -> URL? {
        let size = CGSize(width: 720, height: 1280)
        let fps: Int32 = 30
        let duration: Double = 6.0 // 6 seconds for dramatic reveal
        let totalFrames = Int(duration * Double(fps))
        
        guard tickHistory.count >= 2 else {
            print("❌ SlotMachine: Not enough tick history")
            return nil
        }
        
        print("🎰 Generating Vegas slot machine clip...")
        
        let tempDir = FileManager.default.temporaryDirectory
        let videoURL = tempDir.appendingPathComponent("slot_clip_\(UUID().uuidString).mp4")
        
        guard let videoWriter = try? AVAssetWriter(outputURL: videoURL, fileType: .mp4) else {
            return nil
        }
        
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size.width,
            AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 3_000_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264BaselineAutoLevel,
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
        
        guard videoWriter.canAdd(videoWriterInput) else { return nil }
        videoWriter.add(videoWriterInput)
        guard videoWriter.startWriting() else { return nil }
        videoWriter.startSession(atSourceTime: .zero)
        
        var frameCount: Int64 = 0
        
        for frame in 0..<totalFrames {
            autoreleasepool {
                let progress = CGFloat(frame) / CGFloat(totalFrames - 1)
                let presentationTime = CMTime(value: frameCount, timescale: fps)
                
                let clipView = SlotMachineClipView(
                    asset: asset,
                    direction: direction,
                    leverage: leverage,
                    betAmount: betAmount,
                    entryPrice: entryPrice,
                    exitPrice: exitPrice,
                    tickHistory: tickHistory,
                    markers: markers,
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
            print("❌ SlotMachine: Video writing failed")
            try? FileManager.default.removeItem(at: videoURL)
            return nil
        }
        
        print("✅ SlotMachine clip generated: \(videoURL)")
        return videoURL
    }
}
#endif

