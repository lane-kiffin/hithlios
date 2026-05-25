import SwiftUI

// MARK: - Animated Clip View (for video generation)
struct AnimatedClipViewWithProgress: View {
    let trade: MysteryTrade
    let totalPNL: Double
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let betAmount: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tradeDuration: TimeInterval
    let username: String
    let referralLink: String
    let profileImage: UIImage?
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    let animationProgress: CGFloat
    
    private var isProfit: Bool { totalPNL >= 0 }
    private var accent: Color { isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    private var percent: Double { (totalPNL / betAmount) * 100 }
    
    var body: some View {
        ZStack {
            // Background
            Image("pnlbg")
                .resizable()
                .scaledToFill()
                .frame(width: 1080, height: 1080)
                .clipped()
            
            // Dark overlay
            LinearGradient(
                colors: [
                    Color.black.opacity(0.7),
                    Color.black.opacity(0.4),
                    Color.black.opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            
            // Accent glow
            RadialGradient(
                colors: [
                    accent.opacity(0.15),
                    Color.clear
                ],
                center: .center,
                startRadius: 100,
                endRadius: 600
            )
            
            VStack(spacing: 0) {
                // Header
                headerSection
                    .padding(.top, 40)
                    .padding(.horizontal, 48)
                
                Spacer()
                
                // PNL Display
                pnlSection
                    .padding(.horizontal, 48)
                
                Spacer()
                
                // Animated Chart
                animatedChartSection
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                // Trade chips
                tradeChips
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                // Footer with user info
                footerSection
                    .padding(.horizontal, 48)
                    .padding(.bottom, 40)
            }
        }
        .frame(width: 1080, height: 1080)
    }
    
    private var headerSection: some View {
        HStack {
            Image("logo2")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 80)
            
            Spacer()
            
            HStack(spacing: 12) {
                Circle()
                    .fill(accent)
                    .frame(width: 12, height: 12)
                    .shadow(color: accent, radius: 8)
                
                Text("TRADE COMPLETE")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.9))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        Capsule()
                            .stroke(accent.opacity(0.3), lineWidth: 2)
                    )
            )
        }
    }
    
    private var pnlSection: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                Image(isProfit ? "green-hit-button" : "red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 48, height: 48)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("REALIZED P&L")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.6))
                    
                    HStack(spacing: 0) {
                        Text(isProfit ? "+" : "-")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(accent)
                        Text("$")
                            .font(.system(size: 48, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(String(format: "%.2f", abs(totalPNL)))
                            .font(.system(size: 48, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: isProfit ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 14, weight: .bold))
                        Text(String(format: "%.1f%%", abs(percent)))
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(accent)
                }
            }
        }
    }
    
    private var animatedChartSection: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
            
            GeometryReader { geo in
                let width = geo.size.width - 48
                let height = geo.size.height - 48
                
                ZStack {
                    animatedClipChartGrid(width: width, height: height)
                    animatedClipEntryLine(width: width, height: height)
                    
                    // Animated chart line based on progress
                    if tickHistory.count > 1 {
                        animatedClipChartLine(width: width, height: height)
                    }
                    
                    // Show markers that have been reached (buy/sell overlays)
                    animatedClipMarkers(width: width, height: height)
                    
                    // Show milestone celebrations (% change overlays)
                    animatedClipMilestones(width: width, height: height)
                }
                .offset(x: 24, y: 24)
            }
        }
        .frame(height: 280)
    }
    
    // Pre-interpolate tick history for ultra-smooth animation
    private func interpolatedTickHistory(targetCount: Int = 300) -> [CGFloat] {
        guard tickHistory.count > 1 else { return tickHistory }
        
        var result: [CGFloat] = []
        let sourceCount = tickHistory.count
        
        for i in 0..<targetCount {
            let t = CGFloat(i) / CGFloat(targetCount - 1)
            let sourceIndex = t * CGFloat(sourceCount - 1)
            let lowerIndex = Int(floor(sourceIndex))
            let upperIndex = min(lowerIndex + 1, sourceCount - 1)
            let fraction = sourceIndex - CGFloat(lowerIndex)
            
            // Smooth interpolation using smoothstep
            let smoothFraction = fraction * fraction * (3 - 2 * fraction)
            let value = tickHistory[lowerIndex] + (tickHistory[upperIndex] - tickHistory[lowerIndex]) * smoothFraction
            result.append(value)
        }
        
        return result
    }
    
    /// Downsample tick history for cleaner charts on long trades
    /// Uses LTTB-inspired algorithm to preserve visual shape while reducing points
    private func downsampledTickHistory(maxPoints: Int = 80) -> [CGFloat] {
        guard tickHistory.count > maxPoints else { return tickHistory }
        
        var result: [CGFloat] = []
        let bucketSize = CGFloat(tickHistory.count - 2) / CGFloat(maxPoints - 2)
        
        // Always keep first point
        result.append(tickHistory.first!)
        
        // Process middle points using bucket averaging with peak preservation
        for i in 0..<(maxPoints - 2) {
            let bucketStart = Int(CGFloat(i) * bucketSize) + 1
            let bucketEnd = min(Int(CGFloat(i + 1) * bucketSize) + 1, tickHistory.count - 1)
            
            guard bucketStart < bucketEnd else { continue }
            
            // Find the point with maximum deviation from average (preserves peaks/valleys)
            var sum: CGFloat = 0
            var maxDeviation: CGFloat = 0
            var selectedValue: CGFloat = tickHistory[bucketStart]
            
            for j in bucketStart..<bucketEnd {
                sum += tickHistory[j]
            }
            let avg = sum / CGFloat(bucketEnd - bucketStart)
            
            for j in bucketStart..<bucketEnd {
                let deviation = abs(tickHistory[j] - avg)
                if deviation > maxDeviation {
                    maxDeviation = deviation
                    selectedValue = tickHistory[j]
                }
            }
            
            // If all points are similar, use the average for smoothness
            if maxDeviation < 0.001 {
                selectedValue = avg
            }
            
            result.append(selectedValue)
        }
        
        // Always keep last point
        result.append(tickHistory.last!)
        
        return result
    }
    
    private func animatedClipChartLine(width: CGFloat, height: CGFloat) -> some View {
        guard tickHistory.count > 1 else { return AnyView(EmptyView()) }
        
        // Use pre-interpolated smooth data
        let smoothTicks = interpolatedTickHistory(targetCount: 300)
        let totalPoints = smoothTicks.count
        let stepX = width / CGFloat(totalPoints - 1)
        
        let minTick = smoothTicks.min() ?? 0
        let maxTick = smoothTicks.max() ?? 0
        let maxScale = height * 0.75
        let availableHeight = maxScale / 2
        
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        // Apply easing for smooth acceleration/deceleration
        let easedProgress = easeInOutCubic(Double(animationProgress))
        
        // Calculate exact position with eased progress
        let exactPosition = CGFloat(easedProgress) * CGFloat(totalPoints - 1)
        let currentIndex = Int(floor(exactPosition))
        let fraction = exactPosition - CGFloat(currentIndex)
        
        var points: [CGPoint] = []
        
        // Add all points up to current index
        for i in 0...min(currentIndex, totalPoints - 1) {
            let x = CGFloat(i) * stepX
            let y = (height / 2) - (smoothTicks[i] * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        // Add interpolated point for smooth animation between ticks
        if currentIndex < totalPoints - 1 && fraction > 0 {
            let currentTick = smoothTicks[currentIndex]
            let nextTick = smoothTicks[currentIndex + 1]
            let interpolatedTick = currentTick + (nextTick - currentTick) * fraction
            
            let x = exactPosition * stepX
            let y = (height / 2) - (interpolatedTick * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        guard points.count > 1 else { return AnyView(EmptyView()) }
        
        return AnyView(
            ZStack {
                // Fill gradient
                Path { path in
                    guard points.count > 1 else { return }
                    path.move(to: CGPoint(x: points[0].x, y: height / 2))
                    for point in points {
                        path.addLine(to: point)
                    }
                    path.addLine(to: CGPoint(x: points.last!.x, y: height / 2))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            accent.opacity(0.4),
                            accent.opacity(0.1),
                            accent.opacity(0)
                        ],
                        startPoint: isProfit ? .top : .bottom,
                        endPoint: isProfit ? .bottom : .top
                    )
                )
                .frame(width: width, height: height)
                
                // Smooth line with Catmull-Rom
                Path { path in
                    guard points.count > 1 else { return }
                    path.move(to: points[0])
                    
                    if points.count == 2 {
                        path.addLine(to: points[1])
                    } else {
                        for i in 0..<points.count {
                            let p0 = points[max(0, i - 1)]
                            let p1 = points[i]
                            let p2 = points[min(points.count - 1, i + 1)]
                            let p3 = points[min(points.count - 1, i + 2)]
                            
                            if i == 0 {
                                path.move(to: p1)
                            }
                            
                            if i < points.count - 1 {
                                let tension: CGFloat = 0.3
                                let cp1x = p1.x + (p2.x - p0.x) * tension
                                let cp1y = p1.y + (p2.y - p0.y) * tension
                                let cp2x = p2.x - (p3.x - p1.x) * tension
                                let cp2y = p2.y - (p3.y - p1.y) * tension
                                
                                path.addCurve(
                                    to: p2,
                                    control1: CGPoint(x: cp1x, y: cp1y),
                                    control2: CGPoint(x: cp2x, y: cp2y)
                                )
                            }
                        }
                    }
                }
                .stroke(
                    LinearGradient(
                        colors: [accent.opacity(0.5), accent],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accent.opacity(0.6), radius: 6)
                .frame(width: width, height: height)
                
                // Animated end dot
                if let lastPoint = points.last {
                    ZStack {
                        Circle()
                            .fill(accent.opacity(0.3))
                            .frame(width: 18, height: 18)
                            .blur(radius: 5)
                        Circle()
                            .fill(accent)
                            .frame(width: 10, height: 10)
                            .shadow(color: accent.opacity(0.8), radius: 6)
                    }
                    .position(x: lastPoint.x, y: lastPoint.y)
                    .frame(width: width, height: height)
                }
            }
            .drawingGroup()
        )
    }
    
    // Easing function for smooth animation acceleration/deceleration
    private func easeInOutCubic(_ t: Double) -> Double {
        return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }
    
    private func animatedClipMarkers(width: CGFloat, height: CGFloat) -> some View {
        let pointCount = max(tickHistory.count, 30)
        let stepX = width / CGFloat(max(pointCount - 1, 1))
        
        let minTick = tickHistory.min() ?? 0
        let maxTick = tickHistory.max() ?? 0
        let maxScale = height * 0.75 // Increased for more exciting movements
        let availableHeight = maxScale / 2 // Half of maxScale above and below center
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        let currentTickIndex = Int(animationProgress * CGFloat(tickHistory.count - 1))
        
        return ZStack {
            ForEach(chartMarkers) { marker in
                if marker.tickIndex <= currentTickIndex && marker.tickIndex < tickHistory.count && marker.tickIndex >= 0 {
                    let tickValue = tickHistory[marker.tickIndex]
                    let x = CGFloat(marker.tickIndex) * stepX
                    // Clamp Y to prevent overflow
                    let y = (height / 2) - (tickValue * scaleFactor)
                    
                    ZStack {
                        // Glow effect
                        Circle()
                            .fill(marker.type.color.opacity(0.3))
                            .frame(width: 36, height: 36)
                            .blur(radius: 6)
                        
                        // Marker image
                        Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 32, height: 32)
                            .shadow(color: marker.type.color.opacity(0.9), radius: 8)
                    }
                    .position(x: x, y: y - 24)
                }
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Milestone Celebrations (% change overlays)
    private func animatedClipMilestones(width: CGFloat, height: CGFloat) -> some View {
        let milestones: [(percent: Int, emoji: String, text: String)] = [
            (10, "✨", "+10%"),
            (25, "💫", "+25%"),
            (50, "🔥", "+50%"),
            (75, "⚡️", "+75%"),
            (100, "💰", "2X!"),
            (150, "🚀", "+150%"),
            (200, "💎", "3X!"),
            (300, "👑", "4X!")
        ]
        
        let pointCount = max(tickHistory.count, 30)
        let stepX = width / CGFloat(max(pointCount - 1, 1))
        
        // Find which milestones should be visible at current progress
        var visibleMilestones: [(emoji: String, text: String, x: CGFloat, y: CGFloat, scale: CGFloat)] = []
        
        for milestone in milestones {
            // Find the tick index where this milestone was first reached
            if let milestoneTickIndex = findMilestoneTickIndex(milestone.percent) {
                let milestoneProgress = CGFloat(milestoneTickIndex) / CGFloat(max(tickHistory.count - 1, 1))
                
                // Show milestone for ~1 second after reaching it
                let showDuration: CGFloat = 1.0 / 3.0 // 1 second out of 3 second video
                let shouldShow = animationProgress >= milestoneProgress && 
                                animationProgress <= milestoneProgress + showDuration
                
                if shouldShow {
                    let x = CGFloat(milestoneTickIndex) * stepX
                    let tickValue = tickHistory[min(milestoneTickIndex, tickHistory.count - 1)]
                    
                    let minTick = tickHistory.min() ?? 0
                    let maxTick = tickHistory.max() ?? 0
                    let tickRange = max(abs(minTick), abs(maxTick), 0.01)
                    let maxScale = height * 0.75 // Increased for more exciting movements
                    let scaleFactor = min(maxScale / tickRange, maxScale)
                    
                    // Clamp Y to prevent overflow
                    let y = (height / 2) - (tickValue * scaleFactor)
                    
                    // Animate scale - bounce in, then fade out
                    let timeSinceMilestone = animationProgress - milestoneProgress
                    let scale: CGFloat
                    if timeSinceMilestone < 0.1 {
                        // Bounce in
                        scale = 1.0 + sin(timeSinceMilestone * 10 * .pi) * 0.2
                    } else {
                        // Fade out
                        scale = 1.0 - min(1.0, (timeSinceMilestone - 0.1) / showDuration) * 0.3
                    }
                    
                    visibleMilestones.append((milestone.emoji, milestone.text, x, y - 70, scale))
                }
            }
        }
        
        return AnyView(
            ZStack {
                ForEach(Array(visibleMilestones.enumerated()), id: \.offset) { index, milestone in
                    VStack(spacing: 10) {
                        Text(milestone.emoji)
                            .font(.system(size: 56))
                        
                        Text(milestone.text)
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .foregroundColor(Color(red: 1.0, green: 0.85, blue: 0.3))
                            .shadow(color: Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.9), radius: 16)
                    }
                    .scaleEffect(milestone.scale)
                    .position(x: milestone.x, y: milestone.y)
                    .frame(width: width, height: height)
                }
            }
            .frame(width: width, height: height)
        )
    }
    
    private func findMilestoneTickIndex(_ targetPercent: Int) -> Int? {
        guard betAmount > 0 else { return nil }
        
        for (index, tick) in tickHistory.enumerated() {
            let pnlAtTick = Double(tick) * betAmount * 0.25 // Reverse normalization
            let percentAtTick = Int((pnlAtTick / betAmount) * 100)
            
            if percentAtTick >= targetPercent {
                return index
            }
        }
        
        return nil
    }
    
    private func animatedClipChartGrid(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            for i in 0..<5 {
                let y = height * CGFloat(i) / 4
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.06)), lineWidth: 1)
            }
            
            for i in 0..<8 {
                let x = width * CGFloat(i) / 7
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: height))
                context.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 1)
            }
        }
        .frame(width: width, height: height)
    }
    
    private func animatedClipEntryLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 0, y: height / 2))
                path.addLine(to: CGPoint(x: width, y: height / 2))
            }
            .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 2, dash: [8, 8]))
            .frame(width: width, height: height)
            
            Text("ENTRY")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
                .position(x: 40, y: height / 2 - 14)
                .frame(width: width, height: height)
        }
    }
    
    private var tradeChips: some View {
        HStack(spacing: 12) {
            ClipChip(title: trade.asset, icon: "bitcoinsign.circle.fill", color: accent)
            ClipChip(title: "\(trade.leverage)", icon: "bolt.fill", color: accent)
            ClipChip(title: trade.direction, icon: trade.direction == "LONG" ? "arrow.up" : "arrow.down", color: accent)
        }
    }
    
    private var footerSection: some View {
        HStack(spacing: 16) {
            // Profile picture
            if let profileImage = profileImage {
                Image(uiImage: profileImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 60, height: 60)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 2))
            } else {
                Circle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 60, height: 60)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.white.opacity(0.5))
                    )
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(username.isEmpty ? "Hit Trader" : username)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Text(referralLink)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(accent)
            }
            
            Spacer()
        }
    }
}

// MARK: - Trade Recap Clip View (for download)
struct TradeRecapClipView: View {
    let trade: MysteryTrade
    let totalPNL: Double
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let betAmount: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tradeDuration: TimeInterval
    let username: String
    let referralLink: String
    let profileImage: UIImage?
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    
    private var isProfit: Bool { totalPNL >= 0 }
    private var accent: Color { isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    private var percent: Double { (totalPNL / betAmount) * 100 }
    
    var body: some View {
        ZStack {
            // Background
            Image("pnlbg")
                .resizable()
                .scaledToFill()
                .frame(width: 1200, height: 1200)
                .clipped()
            
            // Dark overlay
            LinearGradient(
                colors: [
                    Color.black.opacity(0.7),
                    Color.black.opacity(0.4),
                    Color.black.opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            
            // Accent glow
            RadialGradient(
                colors: [
                    accent.opacity(0.15),
                    Color.clear
                ],
                center: .center,
                startRadius: 100,
                endRadius: 600
            )
            
            VStack(spacing: 0) {
                // Header
                headerSection
                    .padding(.top, 40)
                    .padding(.horizontal, 48)
                
                Spacer()
                
                // PNL Display
                pnlSection
                    .padding(.horizontal, 48)
                
                Spacer()
                
                // Chart
                chartSection
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                // Trade chips
                tradeChips
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                // Footer with user info
                footerSection
                    .padding(.horizontal, 48)
                    .padding(.bottom, 40)
            }
        }
        .frame(width: 1200, height: 1200)
    }
    
    // MARK: - Header
    private var headerSection: some View {
        HStack {
            Image("logo2")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 80)
            
            Spacer()
            
            HStack(spacing: 12) {
                Circle()
                    .fill(accent)
                    .frame(width: 12, height: 12)
                    .shadow(color: accent, radius: 8)
                
                Text("TRADE COMPLETE")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.9))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        Capsule()
                            .stroke(accent.opacity(0.3), lineWidth: 2)
                    )
            )
        }
    }
    
    // MARK: - PNL Section
    private var pnlSection: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                Image(isProfit ? "green-hit-button" : "red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 64, height: 64)
                    .shadow(color: accent.opacity(0.6), radius: 8)
                
                Text(isProfit ? "WIN" : "LOSS")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .tracking(4)
                    .foregroundColor(accent)
            }
            
            // MASSIVE PNL
            Text(formatCurrency(totalPNL))
                .font(.system(size: 140, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: accent.opacity(0.8), radius: 30, x: 0, y: 10)
                .shadow(color: accent.opacity(0.5), radius: 60, x: 0, y: 20)
            
            // Percentage
            HStack(spacing: 12) {
                Image(systemName: isProfit ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(accent)
                
                Text(formatPercent(percent))
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundColor(accent)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .background(
                Capsule()
                    .fill(accent.opacity(0.15))
                    .overlay(
                        Capsule()
                            .stroke(accent.opacity(0.4), lineWidth: 2)
                    )
            )
        }
    }
    
    // MARK: - Chart Section
    private var chartSection: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
            
            GeometryReader { geo in
                let width = geo.size.width - 48
                let height = geo.size.height - 48
                
                ZStack {
                    clipChartGrid(width: width, height: height)
                    clipEntryLine(width: width, height: height)
                    
                    if tickHistory.count > 1 {
                        clipChartLine(width: width, height: height)
                    }
                    
                    clipMarkers(width: width, height: height)
                }
                .offset(x: 24, y: 24)
            }
        }
        .frame(height: 280)
    }
    
    // MARK: - Chart Grid
    private func clipChartGrid(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            for i in 0..<5 {
                let y = height * CGFloat(i) / 4
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.06)), lineWidth: 1)
            }
            
            for i in 0..<8 {
                let x = width * CGFloat(i) / 7
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: height))
                context.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 1)
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Entry Line
    private func clipEntryLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 0, y: height / 2))
                path.addLine(to: CGPoint(x: width, y: height / 2))
            }
            .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 2, dash: [8, 8]))
            .frame(width: width, height: height)
            
            Text("ENTRY")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
                .position(x: 40, y: height / 2 - 14)
                .frame(width: width, height: height)
        }
    }
    
    // MARK: - Chart Line (Smooth Catmull-Rom)
    private func clipChartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        let pointCount = max(ticks.count, 30)
        let stepX = width / CGFloat(pointCount - 1)
        
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let tickRange = max(abs(minTick), abs(maxTick), 0.01)
        let maxScale = height * 0.75 // Increased for more exciting movements
        let scaleFactor = min(maxScale / tickRange, maxScale)
        
        // Build points
        var points: [CGPoint] = []
        for (index, tick) in ticks.enumerated() {
            let x = CGFloat(index) * stepX
            // Clamp Y to prevent overflow
            let y = (height / 2) - (tick * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        return ZStack {
            // Fill gradient
            Path { path in
                guard points.count > 1 else { return }
                
                path.move(to: CGPoint(x: points[0].x, y: height / 2))
                for point in points {
                    path.addLine(to: point)
                }
                path.addLine(to: CGPoint(x: points.last!.x, y: height / 2))
                path.closeSubpath()
            }
            .fill(
                LinearGradient(
                    colors: [
                        accent.opacity(0.4),
                        accent.opacity(0.1),
                        accent.opacity(0)
                    ],
                    startPoint: isProfit ? .top : .bottom,
                    endPoint: isProfit ? .bottom : .top
                )
            )
            .frame(width: width, height: height)
            
            // Smooth line with Catmull-Rom
            Path { path in
                guard points.count > 1 else { return }
                
                path.move(to: points[0])
                
                for i in 0..<points.count {
                    let p0 = points[max(0, i - 1)]
                    let p1 = points[i]
                    let p2 = points[min(points.count - 1, i + 1)]
                    let p3 = points[min(points.count - 1, i + 2)]
                    
                    if i == 0 {
                        path.move(to: p1)
                    }
                    
                    if i < points.count - 1 {
                        let tension: CGFloat = 0.3
                        let cp1x = p1.x + (p2.x - p0.x) * tension
                        let cp1y = p1.y + (p2.y - p0.y) * tension
                        let cp2x = p2.x - (p3.x - p1.x) * tension
                        let cp2y = p2.y - (p3.y - p1.y) * tension
                        
                        path.addCurve(
                            to: p2,
                            control1: CGPoint(x: cp1x, y: cp1y),
                            control2: CGPoint(x: cp2x, y: cp2y)
                        )
                    }
                }
            }
            .stroke(
                LinearGradient(
                    colors: [accent.opacity(0.5), accent],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: accent.opacity(0.6), radius: 8)
            .frame(width: width, height: height)
            
            // End dot
            if let lastPoint = points.last {
                Circle()
                    .fill(accent)
                    .frame(width: 16, height: 16)
                    .shadow(color: accent.opacity(0.8), radius: 10)
                    .position(x: lastPoint.x, y: lastPoint.y)
                    .frame(width: width, height: height)
            }
        }
    }
    
    // MARK: - Markers
    private func clipMarkers(width: CGFloat, height: CGFloat) -> some View {
        let pointCount = max(tickHistory.count, 30)
        let stepX = width / CGFloat(pointCount - 1)
        
        let ticks = tickHistory
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.75 // Increased for more exciting movements
        let availableHeight = maxScale / 2 // Half of maxScale above and below center
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        let finalTickIndex = tickHistory.count > 0 ? tickHistory.count - 1 : 0
        
        return ZStack {
            ForEach(chartMarkers) { marker in
                if marker.tickIndex < tickHistory.count && marker.tickIndex >= 0 {
                    let x = CGFloat(marker.tickIndex) * stepX
                    // Use actual tick value at this index to stay on the chart line
                    let tickValue = ticks[marker.tickIndex]
                    let y = (height / 2) - (tickValue * scaleFactor)
                    
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 40, height: 40)
                        .shadow(color: marker.type.color.opacity(0.8), radius: 8)
                        .position(x: x, y: y - 28)
                }
            }
            
            // Final close marker - use the actual last tick value
            if tickHistory.count > 0 {
                let x = CGFloat(finalTickIndex) * stepX
                let finalTickValue = ticks[finalTickIndex]
                let y = (height / 2) - (finalTickValue * scaleFactor)
                
                Image("red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 40, height: 40)
                    .shadow(color: Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.8), radius: 8)
                    .position(x: x, y: y - 28)
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Trade Chips
    private var tradeChips: some View {
        HStack(spacing: 20) {
            ClipChip(title: trade.asset, icon: "bitcoinsign.circle.fill", color: Color.orange)
            ClipChip(title: trade.displayLeverage, icon: "flame.fill", color: Color.yellow)
            ClipChip(title: trade.direction, icon: trade.direction == "LONG" ? "arrow.up.right" : "arrow.down.right", color: accent)
            ClipChip(title: formatDuration(tradeDuration), icon: "clock.fill", color: Color.white.opacity(0.7))
        }
    }
    
    // MARK: - Footer with User Info
    private var footerSection: some View {
        HStack {
            // User info
            HStack(spacing: 16) {
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 2))
                        .shadow(color: .black.opacity(0.4), radius: 8)
                } else {
                    Circle()
                        .fill(accent.opacity(0.2))
                        .frame(width: 56, height: 56)
                        .overlay(
                            Text(String(username.isEmpty ? "?" : String(username.prefix(1))).uppercased())
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        )
                        .overlay(Circle().stroke(accent.opacity(0.5), lineWidth: 2))
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(username.isEmpty ? "Hit Trader" : username)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("Entry: \(formatPrice(entryPrice)) → Close: \(formatPrice(closePrice))")
                        .font(.system(size: 14, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            
            Spacer()
            
            // Referral Link
            Text(referralLink)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundColor(.white)
        }
    }
    
    // MARK: - Formatters
    private func formatPrice(_ price: Double) -> String {
        if price < 0.0001 {
            return String(format: "$%.8f", price)
        } else if price < 0.01 {
            return String(format: "$%.6f", price)
        } else if price < 1 {
            return String(format: "$%.4f", price)
        } else {
            return String(format: "$%.2f", price)
        }
    }
    
    private func formatCurrency(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        return "\(sign)$\(String(format: "%.2f", abs(value)))"
    }
    
    private func formatPercent(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        return "\(sign)\(String(format: "%.1f", abs(value)))%"
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%ds", seconds)
        }
    }
}

// MARK: - Clip Chip Component
private struct ClipChip: View {
    let title: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(color)
            
            Text(title)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }
}

// MARK: - TikTok Native Vertical Clip View (9:16 format) - Clean Gradient Style
struct TikTokClipView: View {
    let trade: MysteryTrade
    let totalPNL: Double
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let betAmount: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tradeDuration: TimeInterval
    let username: String
    let referralLink: String
    let profileImage: UIImage?
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    let animationProgress: CGFloat // 0.0 to 1.0
    
    private var isProfit: Bool { totalPNL >= 0 }
    
    // Accent color based on win/loss
    private var accentColor: Color {
        isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private var percent: Double { (totalPNL / max(betAmount, 1)) * 100 }
    
    // Animation phases
    private var introProgress: Double {
        if animationProgress < 0.20 { return easeOutCubic(animationProgress / 0.20) }
        return 1.0
    }
    
    private var numberProgress: Double {
        if animationProgress < 0.20 { return 0 }
        if animationProgress < 0.50 { return easeOutCubic((animationProgress - 0.20) / 0.30) }
        return 1.0
    }
    
    private var footerProgress: Double {
        if animationProgress < 0.60 { return 0 }
        return easeOutCubic((animationProgress - 0.60) / 0.40)
    }
    
    // Animated PNL value (counts up)
    private var displayPNL: Double {
        return totalPNL * numberProgress
    }
    
    var body: some View {
        ZStack {
            // Premium gradient background
            Color.black
            
            Image("gradient-1972")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 1080, height: 1920)
                .clipped()
            
            // Darkening overlay for depth
            LinearGradient(
                colors: [
                    Color.black.opacity(0.5),
                    Color.black.opacity(0.2),
                    Color.black.opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            
            VStack(spacing: 0) {
                // Header: Logo + User
                HStack {
                    Image("logo1")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 70)
                    
                    Spacer()
                    
                    HStack(spacing: 16) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(username.isEmpty ? "Hit Trader" : username)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            
                            Text(referralLink.isEmpty ? "hit.one" : referralLink)
                                .font(.system(size: 18, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        
                        if let image = profileImage {
                            Image(uiImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 2))
                        } else {
                            Circle()
                                .fill(Color.white.opacity(0.15))
                                .frame(width: 60, height: 60)
                                .overlay(
                                    Text(String((username.isEmpty ? "Hit Trader" : username).prefix(1)).uppercased())
                                        .font(.system(size: 24, weight: .black, design: .rounded))
                                        .foregroundColor(.white)
                                )
                        }
                    }
                }
                .padding(.horizontal, 48)
                .padding(.top, 80)
                .opacity(introProgress)
                
                Spacer()
                
                // PNL Display - upper center
                pnlDisplay
                    .opacity(numberProgress > 0 ? 1 : 0)
                    .scaleEffect(0.6 + 0.4 * numberProgress)
                
                // Chart - below PNL, no overlap
                if numberProgress > 0 && tickHistory.count > 1 {
                    chartSection
                        .frame(height: 350)
                        .padding(.horizontal, 32)
                        .padding(.top, 40)
                        .opacity(0.7 + 0.3 * numberProgress)
                }
                
                Spacer()
                
                // Trade info at bottom - creative design
                if footerProgress > 0 {
                    tradeInfoFooter
                        .padding(.horizontal, 48)
                        .padding(.bottom, 100)
                        .opacity(footerProgress)
                        .offset(y: 30 * (1 - footerProgress))
                }
            }
        }
        .frame(width: 1080, height: 1920)
    }
    
    // MARK: - Chart Section
    private var chartSection: some View {
        GeometryReader { geo in
            smoothChartLine(width: geo.size.width, height: geo.size.height)
        }
    }
    
    private func smoothChartLine(width: CGFloat, height: CGFloat) -> some View {
        let smoothTicks = interpolatedTicks(targetCount: 150)
        guard smoothTicks.count > 1 else { return AnyView(EmptyView()) }
        
        let totalPoints = smoothTicks.count
        let padding: CGFloat = 20
        let chartWidth = width - (padding * 2)
        let stepX = chartWidth / CGFloat(totalPoints - 1)
        
        let minTick = smoothTicks.min() ?? 0
        let maxTick = smoothTicks.max() ?? 0
        let maxScale = height * 0.7
        let availableHeight = maxScale / 2
        
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        let exactPosition = CGFloat(numberProgress) * CGFloat(totalPoints - 1)
        let currentIndex = Int(floor(exactPosition))
        let fraction = exactPosition - CGFloat(currentIndex)
        
        var points: [CGPoint] = []
        for i in 0...min(currentIndex, totalPoints - 1) {
            let x = padding + CGFloat(i) * stepX
            let y = (height / 2) - (smoothTicks[i] * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        if currentIndex < totalPoints - 1 && fraction > 0 {
            let currentTick = smoothTicks[currentIndex]
            let nextTick = smoothTicks[currentIndex + 1]
            let interpolatedTick = currentTick + (nextTick - currentTick) * fraction
            let x = padding + exactPosition * stepX
            let y = (height / 2) - (interpolatedTick * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        guard points.count > 1 else { return AnyView(EmptyView()) }
        
        return AnyView(
            ZStack {
                // Strong white glow
                Path { path in
                    path.move(to: points[0])
                    if points.count == 2 {
                        path.addLine(to: points[1])
                    } else {
                        for i in 0..<points.count {
                            let p0 = points[max(0, i - 1)]
                            let p1 = points[i]
                            let p2 = points[min(points.count - 1, i + 1)]
                            let p3 = points[min(points.count - 1, i + 2)]
                            if i == 0 { path.move(to: p1) }
                            if i < points.count - 1 {
                                let tension: CGFloat = 0.3
                                path.addCurve(
                                    to: p2,
                                    control1: CGPoint(x: p1.x + (p2.x - p0.x) * tension, y: p1.y + (p2.y - p0.y) * tension),
                                    control2: CGPoint(x: p2.x - (p3.x - p1.x) * tension, y: p2.y - (p3.y - p1.y) * tension)
                                )
                            }
                        }
                    }
                }
                .stroke(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
                .blur(radius: 15)
                
                // Main thick white line
                Path { path in
                    path.move(to: points[0])
                    if points.count == 2 {
                        path.addLine(to: points[1])
                    } else {
                        for i in 0..<points.count {
                            let p0 = points[max(0, i - 1)]
                            let p1 = points[i]
                            let p2 = points[min(points.count - 1, i + 1)]
                            let p3 = points[min(points.count - 1, i + 2)]
                            if i == 0 { path.move(to: p1) }
                            if i < points.count - 1 {
                                let tension: CGFloat = 0.3
                                path.addCurve(
                                    to: p2,
                                    control1: CGPoint(x: p1.x + (p2.x - p0.x) * tension, y: p1.y + (p2.y - p0.y) * tension),
                                    control2: CGPoint(x: p2.x - (p3.x - p1.x) * tension, y: p2.y - (p3.y - p1.y) * tension)
                                )
                            }
                        }
                    }
                }
                .stroke(Color.white, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                
                // End dot
                if let lastPoint = points.last {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.6))
                            .frame(width: 32, height: 32)
                            .blur(radius: 8)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 16, height: 16)
                    }
                    .position(x: lastPoint.x, y: lastPoint.y)
                }
            }
            .drawingGroup()
        )
    }
    
    private func interpolatedTicks(targetCount: Int) -> [CGFloat] {
        guard tickHistory.count > 1 else { return tickHistory }
        var result: [CGFloat] = []
        let sourceCount = tickHistory.count
        for i in 0..<targetCount {
            let t = CGFloat(i) / CGFloat(targetCount - 1)
            let sourceIndex = t * CGFloat(sourceCount - 1)
            let lowerIndex = Int(floor(sourceIndex))
            let upperIndex = min(lowerIndex + 1, sourceCount - 1)
            let fraction = sourceIndex - CGFloat(lowerIndex)
            let smoothFraction = fraction * fraction * (3 - 2 * fraction)
            let value = tickHistory[lowerIndex] + (tickHistory[upperIndex] - tickHistory[lowerIndex]) * smoothFraction
            result.append(value)
        }
        return result
    }
    
    // MARK: - PNL Display
    private var pnlDisplay: some View {
        VStack(spacing: 16) {
            Text(isProfit ? "YOU WON" : "YOU LOST")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .tracking(4)
                .foregroundColor(.white.opacity(0.7))
            
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                Text(isProfit ? "+" : "-")
                    .font(.system(size: 160, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
                Text("$")
                    .font(.system(size: 160, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text(formatPNLAnimated(displayPNL))
                    .font(.system(size: 160, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
            }
            .shadow(color: Color.black.opacity(0.5), radius: 20)
            .shadow(color: accentColor.opacity(0.3), radius: 30)
            
            Text(String(format: "%@%.1f%%", isProfit ? "+" : "", percent * numberProgress))
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundColor(accentColor)
                .shadow(color: accentColor.opacity(0.5), radius: 8)
        }
        .padding(.horizontal, 48)
    }
    
    // MARK: - Creative Trade Info Footer
    private var tradeInfoFooter: some View {
        HStack(spacing: 0) {
            // Asset - Large and prominent
            VStack(alignment: .leading, spacing: 8) {
                Text(trade.asset)
                    .font(.system(size: 56, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                // Direction badge
                Text(trade.direction.uppercased())
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill((trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)).opacity(0.15))
                    )
            }
            
            Spacer()
            
            // Right side - leverage and duration stacked
            VStack(alignment: .trailing, spacing: 12) {
                // Leverage
                HStack(spacing: 8) {
                    Text("LEVERAGE")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    Text("\(trade.leverage)x")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                
                // Duration
                HStack(spacing: 8) {
                    Text("DURATION")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    Text(formatDuration(tradeDuration))
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
            }
        }
    }
    
    // MARK: - Helpers
    private func easeOutCubic(_ t: Double) -> Double {
        return 1 - pow(1 - t, 3)
    }
    
    private func formatPNLAnimated(_ value: Double) -> String {
        let absValue = abs(value)
        if absValue >= 1000 { return String(format: "%.0f", absValue) }
        else if absValue >= 100 { return String(format: "%.0f", absValue) }
        else { return String(format: "%.2f", absValue) }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let totalSeconds = Int(duration)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
}
