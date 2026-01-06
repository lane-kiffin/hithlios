#if !WIDGET_EXTENSION
import SwiftUI
import AVFoundation
import Photos

// MARK: - Highlight Detection
/// Detects exciting moments in tick history for dynamic clip timing
struct ClipHighlight: Identifiable {
    let id = UUID()
    let tickIndex: Int
    let type: HighlightType
    let intensity: Double // 0.0 - 1.0, affects how long we linger
    
    enum HighlightType {
        case tradeStart       // Slot spin reveal
        case milestone        // +25%, +50%, 2X, etc.
        case bigSwing         // Large PNL change
        case recovery         // Near loss then recovery
        case tradeEnd         // Final close
    }
}

struct HighlightDetector {
    let tickHistory: [CGFloat]
    let betAmount: Double
    let markers: [ChartMarker]
    
    // Milestones to detect
    private let milestones: [Double] = [0.25, 0.50, 0.75, 1.0, 1.5, 2.0, 3.0] // 25%, 50%, etc.
    
    func detectHighlights() -> [ClipHighlight] {
        var highlights: [ClipHighlight] = []
        
        // Need at least 2 ticks for meaningful highlights
        guard tickHistory.count >= 2 else { return highlights }
        
        // 1. Trade Start (first few ticks)
        highlights.append(ClipHighlight(tickIndex: 0, type: .tradeStart, intensity: 1.0))
        
        // 2. Detect milestones crossed (only if betAmount is valid)
        if betAmount > 0 {
            var crossedMilestones: Set<Double> = []
            for (index, tick) in tickHistory.enumerated() {
                let pnlPercent = Double(tick) * 0.25 // Simplified PNL %
                
                for milestone in milestones {
                    if pnlPercent >= milestone && !crossedMilestones.contains(milestone) {
                        crossedMilestones.insert(milestone)
                        highlights.append(ClipHighlight(
                            tickIndex: index,
                            type: .milestone,
                            intensity: min(1.0, milestone / 2.0) // Higher milestones = more intensity
                        ))
                    }
                }
            }
        }
        
        // 3. Detect big swings (>15% change in short window)
        let windowSize = max(5, tickHistory.count / 20)
        if windowSize < tickHistory.count {
            for i in windowSize..<tickHistory.count {
                let currentTick = tickHistory[i]
                let previousTick = tickHistory[i - windowSize]
                let change = abs(currentTick - previousTick)
                
                if change > 0.3 { // Significant swing
                    highlights.append(ClipHighlight(
                        tickIndex: i,
                        type: .bigSwing,
                        intensity: min(1.0, Double(change) / 0.5)
                    ))
                }
            }
        }
        
        // 4. Add buy/sell marker moments
        for marker in markers {
            if marker.tickIndex > 0 && marker.tickIndex < tickHistory.count {
                highlights.append(ClipHighlight(
                    tickIndex: marker.tickIndex,
                    type: marker.type == .buy ? .milestone : .bigSwing,
                    intensity: 0.8
                ))
            }
        }
        
        // 5. Trade End (last ticks)
        let lastTickIndex = max(0, tickHistory.count - 1)
        highlights.append(ClipHighlight(
            tickIndex: lastTickIndex,
            type: .tradeEnd,
            intensity: 1.0
        ))
        
        // Sort by tick index and remove duplicates that are too close
        let sorted = highlights.sorted { $0.tickIndex < $1.tickIndex }
        var filtered: [ClipHighlight] = []
        var lastIndex = -10
        
        for highlight in sorted {
            if highlight.tickIndex - lastIndex > 5 || highlight.type == .tradeStart || highlight.type == .tradeEnd {
                filtered.append(highlight)
                lastIndex = highlight.tickIndex
            }
        }
        
        return filtered
    }
    
    /// Generates timing curve based on highlights
    /// Returns array of (tickIndex, duration) - slower during highlights
    func generateTimingCurve(totalDuration: Double) -> [(tickIndex: Int, cumulativeTime: Double)] {
        let highlights = detectHighlights()
        guard tickHistory.count >= 2, totalDuration > 0 else { return [] }
        
        var timingCurve: [(tickIndex: Int, cumulativeTime: Double)] = []
        let tickCount = tickHistory.count
        
        // Base time per tick
        let baseTimePerTick = totalDuration / Double(tickCount)
        
        // Create highlight intensity map
        var intensityMap: [Int: Double] = [:]
        for highlight in highlights {
            // Spread intensity around highlight point
            let spreadRadius = 3
            for offset in -spreadRadius...spreadRadius {
                let idx = highlight.tickIndex + offset
                if idx >= 0 && idx < tickCount {
                    let falloff = 1.0 - (Double(abs(offset)) / Double(spreadRadius + 1))
                    intensityMap[idx] = max(intensityMap[idx] ?? 0, highlight.intensity * falloff)
                }
            }
        }
        
        // Calculate cumulative time with variable speed
        var cumulativeTime: Double = 0
        for i in 0..<tickCount {
            let intensity = intensityMap[i] ?? 0
            // Slow down during highlights (up to 2x slower)
            let speedMultiplier = 1.0 + intensity
            let tickDuration = baseTimePerTick * speedMultiplier
            cumulativeTime += tickDuration
            timingCurve.append((tickIndex: i, cumulativeTime: cumulativeTime))
        }
        
        // Normalize to total duration
        let actualTotal = cumulativeTime
        return timingCurve.map { (tickIndex: $0.tickIndex, cumulativeTime: $0.cumulativeTime * totalDuration / actualTotal) }
    }
}

// MARK: - Game View Clip (Actual Game View Recreation)
/// Renders the actual game view as it appeared during the trade
struct GameViewClip: View {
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
    
    // User info
    let username: String
    let profileImage: UIImage?
    
    // Animation state
    let animationProgress: CGFloat  // 0.0 → 1.0
    
    // Milestones for celebrations (matches TradingChart.swift)
    private let milestones: [(percent: Int, emoji: String, text: String)] = [
        (25, "💫", "+25%"),
        (50, "🔥", "+50%"),
        (75, "⚡️", "+75%"),
        (100, "💰", "2X!"),
        (150, "🚀", "+150%"),
        (200, "💎", "3X!"),
        (300, "👑", "4X!")
    ]
    
    // Computed states based on progress
    private var currentTickIndex: Int {
        guard tickHistory.count >= 2 else { return 0 }
        let maxIndex = tickHistory.count - 1
        return min(max(0, Int(animationProgress * CGFloat(maxIndex))), maxIndex)
    }
    
    private var currentPNL: Double {
        guard currentTickIndex >= 0, currentTickIndex < tickHistory.count else { return 0 }
        // Denormalize from tick value to actual PNL
        return Double(tickHistory[currentTickIndex]) * betAmount * 0.25
    }
    
    private var currentPNLPercent: Double {
        guard betAmount > 0 else { return 0 }
        return (currentPNL / betAmount) * 100
    }
    
    private var isProfitable: Bool { currentPNL >= 0 }
    
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private var elapsedTime: TimeInterval {
        tradeDuration * Double(animationProgress)
    }
    
    private var formattedTime: String {
        let totalSeconds = Int(elapsedTime)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        let tenths = Int((elapsedTime.truncatingRemainder(dividingBy: 1)) * 10)
        if minutes > 0 {
            return String(format: "%d:%02d.%d", minutes, seconds, tenths)
        } else {
            return String(format: "%d.%ds", seconds, tenths)
        }
    }
    
    // Visible markers up to current tick
    private var visibleMarkers: [ChartMarker] {
        markers.filter { $0.tickIndex <= currentTickIndex }
    }
    
    // Visible tick history up to current point
    private var visibleTickHistory: [CGFloat] {
        guard currentTickIndex >= 0, !tickHistory.isEmpty else { return [] }
        let prefixCount = min(currentTickIndex + 1, tickHistory.count)
        return Array(tickHistory.prefix(prefixCount))
    }
    
    // Check if we should show an overlay (marker was just hit)
    private var activeOverlay: (type: ChartOverlayType, amount: Double)? {
        // Show overlay for 15 frames (~0.25 seconds) after hitting a marker
        let overlayDuration = 15
        for marker in markers {
            if marker.tickIndex > 0 { // Skip initial buy marker
                let ticksSinceMarker = currentTickIndex - marker.tickIndex
                if ticksSinceMarker >= 0 && ticksSinceMarker < overlayDuration {
                    // Estimate amount based on bet (simplified)
                    let amount = marker.type == .buy ? betAmount : betAmount * 0.5
                    return (type: marker.type, amount: amount)
                }
            }
        }
        return nil
    }
    
    // Check if we should show a milestone celebration
    private var activeMilestone: (emoji: String, text: String)? {
        guard currentPNLPercent > 0, betAmount > 0, tickHistory.count >= 2 else { return nil }
        
        // Find if we just crossed a milestone (within 15 ticks = ~0.25 seconds at 60fps)
        for milestone in milestones {
            let milestonePercent = Double(milestone.percent)
            if currentPNLPercent >= milestonePercent {
                // Check if we just crossed it
                let previousTickIndex = max(0, currentTickIndex - 15)
                if previousTickIndex >= 0 && previousTickIndex < tickHistory.count && previousTickIndex != currentTickIndex {
                    let previousPNL = Double(tickHistory[previousTickIndex]) * betAmount * 0.25
                    let previousPercent = (previousPNL / betAmount) * 100
                    if previousPercent < milestonePercent {
                        return (emoji: milestone.emoji, text: milestone.text)
                    }
                }
            }
        }
        return nil
    }
    
    var body: some View {
        ZStack {
            // Background - Premium gradient
            clipBackground
            
            VStack(spacing: 0) {
                // Top: Logo + User Info
                clipHeader
                    .padding(.top, 50)
                    .padding(.horizontal, 32)
                
                Spacer().frame(height: 32)
                
                // Slot Machine Display
                slotMachineDisplay
                    .padding(.horizontal, 24)
                
                Spacer().frame(height: 20)
                
                // MAIN: Chart + PNL - takes most of the screen
                chartSection
                    .padding(.horizontal, 20)
                
                Spacer().frame(height: 20)
                
                // Bottom: Trade info footer
                tradeInfoFooter
                    .padding(.horizontal, 32)
                    .padding(.bottom, 50)
            }
            
            // Buy/Sell Overlay (appears when adding or selling) - CENTERED ON SCREEN
            if let overlay = activeOverlay {
                tradeOverlayView(type: overlay.type, amount: overlay.amount)
            }
            
            // Milestone Celebration Overlay - BIG AND CENTERED
            if let milestone = activeMilestone {
                milestoneOverlayView(emoji: milestone.emoji, text: milestone.text)
            }
        }
        .frame(width: 720, height: 1280) // 720p for device memory
    }
    
    // MARK: - Trade Overlay (Buy/Sell animation)
    private func tradeOverlayView(type: ChartOverlayType, amount: Double) -> some View {
        VStack(spacing: 16) {
            // Icon
            Image(systemName: type == .buy ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                .font(.system(size: 64, weight: .bold))
                .foregroundColor(type.color)
            
            // Action text
            Text(type == .buy ? "BUYING" : "SOLD")
                .font(.system(size: 24, weight: .black, design: .rounded))
                .tracking(3)
                .foregroundColor(.white.opacity(0.9))
            
            // Amount
            Text("$\(String(format: "%.2f", amount))")
                .font(.system(size: 52, weight: .black, design: .rounded))
                .foregroundColor(type.color)
        }
        .padding(36)
        .background(
            RoundedRectangle(cornerRadius: 32)
                .fill(Color.black.opacity(0.85))
                .overlay(
                    RoundedRectangle(cornerRadius: 32)
                        .stroke(type.color.opacity(0.6), lineWidth: 3)
                )
                .shadow(color: type.color.opacity(0.5), radius: 24)
        )
    }
    
    // MARK: - Milestone Celebration Overlay
    private func milestoneOverlayView(emoji: String, text: String) -> some View {
        VStack(spacing: 12) {
            Text(emoji)
                .font(.system(size: 90))
            
            Text(text)
                .font(.system(size: 52, weight: .black, design: .rounded))
                .foregroundColor(Color(red: 1.0, green: 0.85, blue: 0.3))
                .shadow(color: Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.9), radius: 20)
        }
    }
    
    // MARK: - Background
    private var clipBackground: some View {
        ZStack {
            // Fallback gradient in case image fails
            LinearGradient(
                colors: [
                    Color(red: 0.1, green: 0.05, blue: 0.2),
                    Color(red: 0.05, green: 0.1, blue: 0.15),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            
            // Use gradient background image if available
            Image("gradient-1972")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 720, height: 1280)
            
            // Darkening overlay
            LinearGradient(
                colors: [
                    Color.black.opacity(0.6),
                    Color.black.opacity(0.3),
                    Color.black.opacity(0.5)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
    
    // MARK: - Header
    private var clipHeader: some View {
        HStack {
            // Logo
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 40)
            
            Spacer()
            
            // User info
            HStack(spacing: 10) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(username)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("hit.one")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
                
                // Profile image
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 40, height: 40)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
                } else {
                    Circle()
                        .fill(accentColor.opacity(0.3))
                        .frame(width: 40, height: 40)
                        .overlay(
                            Text(String(username.prefix(1)).uppercased())
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        )
                }
            }
        }
    }
    
    // MARK: - Slot Machine Display
    private var slotMachineDisplay: some View {
        HStack(spacing: 12) {
            slotContainer(title: "ASSET", value: asset, color: Color(red: 1.0, green: 0.45, blue: 0.4))
            slotContainer(title: "LEVERAGE", value: leverage, color: Color(red: 1.0, green: 0.75, blue: 0.3))
            slotContainer(title: "SIDE", value: direction.uppercased(), color: Color(red: 0.4, green: 0.85, blue: 1.0))
        }
    }
    
    private func slotContainer(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 6) {
            // Title
            Text(title)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .tracking(1.5)
                .foregroundColor(.white.opacity(0.7))
            
            // Slot container (no materials for ImageRenderer compatibility)
            ZStack {
                // Glow effect
                RoundedRectangle(cornerRadius: 16)
                    .fill(color.opacity(0.4))
                    .scaleEffect(1.05)
                
                // Base container with solid colors
                ZStack {
                    // Dark fill
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.black.opacity(0.7))
                    
                    // Top highlight
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(0.08), location: 0),
                                    .init(color: Color.clear, location: 0.4)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    
                    // Accent color inner glow
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            RadialGradient(
                                colors: [color.opacity(0.2), Color.clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: 60
                            )
                        )
                }
                .shadow(color: Color.black.opacity(0.3), radius: 2, x: 0, y: 1)
                .shadow(color: color.opacity(0.2), radius: 8, x: 0, y: 2)
                
                // Value
                Text(value)
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: color, radius: 6)
            }
            .frame(width: 110, height: 70)
        }
    }
    
    // MARK: - Chart Section
    private var chartSection: some View {
        ZStack {
            // Glass background (no materials for ImageRenderer compatibility)
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.5))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(accentColor.opacity(0.3), lineWidth: 2)
                )
                .shadow(color: accentColor.opacity(0.2), radius: 16)
            
            VStack(spacing: 0) {
                // Status row at top
                HStack {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 10, height: 10)
                            .shadow(color: .red, radius: 4)
                        Text("LIVE")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .tracking(1.5)
                            .foregroundColor(.white.opacity(0.6))
                    }
                    
                    Spacer()
                    
                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.system(size: 14, weight: .semibold))
                        Text(formattedTime)
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(.white.opacity(0.6))
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                
                // PNL Display
                pnlDisplay
                    .padding(.top, 8)
                    .padding(.horizontal, 20)
                
                // Divider
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(height: 1)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                
                // Chart - fills remaining space
                GeometryReader { geo in
                    chartView(width: geo.size.width - 32, height: geo.size.height - 16)
                        .offset(x: 16, y: 8)
                }
                .padding(.bottom, 16)
            }
        }
        .frame(maxHeight: .infinity) // Fill available space
    }
    
    // MARK: - PNL Display
    private var pnlDisplay: some View {
        VStack(spacing: 4) {
            // Status badge
            HStack(spacing: 6) {
                Circle()
                    .fill(accentColor)
                    .frame(width: 10, height: 10)
                    .shadow(color: accentColor, radius: 3)
                Text(isProfitable ? "WINNING" : "LOSING")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .tracking(1)
                    .foregroundColor(accentColor)
            }
            
            // Main PNL
            HStack(spacing: 0) {
                Text(currentPNL >= 0 ? "" : "-")
                    .font(.system(size: 56, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text("$")
                    .font(.system(size: 56, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(String(format: "%.2f", abs(currentPNL)))
                    .font(.system(size: 56, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
            }
            .shadow(color: accentColor.opacity(0.5), radius: 10)
            
            // Percentage
            HStack(spacing: 6) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 18, weight: .bold))
                Text(String(format: "%.1f%%", abs(currentPNLPercent)))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
            }
            .foregroundColor(accentColor)
        }
    }
    
    // MARK: - Chart View (FULL SIZE)
    private func chartView(width: CGFloat, height: CGFloat) -> some View {
        let ticks = visibleTickHistory
        guard ticks.count > 1 else {
            return AnyView(EmptyView())
        }
        
        // Scale to fit all visible history
        let pointCount = max(ticks.count, 30)
        let stepX = width / CGFloat(pointCount - 1)
        
        // Calculate dynamic scaling - use more of the height
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.85 // Use more vertical space
        let availableHeight = maxScale / 2
        
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return AnyView(
            ZStack {
                // Grid lines (subtle)
                ForEach(0..<5) { i in
                    let y = height * CGFloat(i) / 4
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: width, y: y))
                    }
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
                }
                
                // Entry line
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height / 2))
                    path.addLine(to: CGPoint(x: width, y: height / 2))
                }
                .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [8, 8]))
                
                // "ENTRY" label
                Text("ENTRY")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.4))
                    .position(x: 36, y: height / 2 - 12)
                
                // Fill gradient - more prominent
                Path { path in
                    guard ticks.count > 1 else { return }
                    path.move(to: CGPoint(x: 0, y: height / 2))
                    for (index, tick) in ticks.enumerated() {
                        let x = CGFloat(index) * stepX
                        let y = (height / 2) - (tick * scaleFactor)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    let lastX = CGFloat(ticks.count - 1) * stepX
                    path.addLine(to: CGPoint(x: lastX, y: height / 2))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [accentColor.opacity(0.5), accentColor.opacity(0.2), accentColor.opacity(0)],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                
                // Chart line
                Path { path in
                    guard ticks.count > 1 else { return }
                    for (index, tick) in ticks.enumerated() {
                        let x = CGFloat(index) * stepX
                        let y = (height / 2) - (tick * scaleFactor)
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(
                    LinearGradient(colors: [accentColor.opacity(0.6), accentColor], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.6), radius: 8)
                
                // End dot with glow (no blur for ImageRenderer stability)
                if let lastTick = ticks.last {
                    let x = CGFloat(ticks.count - 1) * stepX
                    let y = (height / 2) - (lastTick * scaleFactor)
                    
                    ZStack {
                        // Outer glow (solid circle)
                        Circle()
                            .fill(accentColor.opacity(0.15))
                            .frame(width: 40, height: 40)
                        // Mid glow
                        Circle()
                            .fill(accentColor.opacity(0.3))
                            .frame(width: 24, height: 24)
                        // Main dot
                        Circle()
                            .fill(accentColor)
                            .frame(width: 14, height: 14)
                            .shadow(color: accentColor, radius: 4)
                        // Inner highlight
                        Circle()
                            .fill(Color.white.opacity(0.6))
                            .frame(width: 6, height: 6)
                    }
                    .position(x: x, y: y)
                }
                
                // Buy/Sell markers
                ForEach(visibleMarkers) { marker in
                    if marker.tickIndex < ticks.count && marker.tickIndex > 0 { // Skip first marker
                        let x = CGFloat(marker.tickIndex) * stepX
                        let tickValue = ticks[marker.tickIndex]
                        let y = (height / 2) - (tickValue * scaleFactor) - 24
                        
                        Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 36, height: 36)
                            .shadow(color: marker.type.color.opacity(0.6), radius: 6)
                            .position(x: x, y: y)
                    }
                }
            }
            .frame(width: width, height: height)
            // Note: removed drawingGroup() for ImageRenderer compatibility
        )
    }
    
    // MARK: - Trade Info Footer
    private var tradeInfoFooter: some View {
        HStack(spacing: 0) {
            // Left: Position info
            VStack(alignment: .leading, spacing: 4) {
                Text("POSITION")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.5))
                
                Text("$\(String(format: "%.2f", betAmount))")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            // Center: Entry price
            VStack(spacing: 4) {
                Text("ENTRY")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.5))
                
                Text(formatPrice(entryPrice))
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            // Right: Exit price
            VStack(alignment: .trailing, spacing: 4) {
                Text("EXIT")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.5))
                
                Text(formatPrice(exitPrice))
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
            }
        }
    }
    
    private func formatPrice(_ price: Double) -> String {
        if price < 0.01 {
            return String(format: "$%.6f", price)
        } else if price < 1 {
            return String(format: "$%.4f", price)
        } else {
            return String(format: "$%.2f", price)
        }
    }
}

// MARK: - Game View Clip Generator
class GameViewClipGenerator {
    
    /// Generates a video clip from TradeRecapRecord (used in TradeReplayView/HistoryView)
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
            username: trade.username ?? "Trader",
            profileImage: profileImage
        )
    }
    
    /// Generates a video clip from MysteryTrade + parameters (used in TradeRecapView)
    @MainActor
    static func generateClip(
        trade: MysteryTrade,
        tickHistory: [CGFloat],
        chartMarkers: [ChartMarker],
        entryPrice: Double,
        exitPrice: Double,
        tradeDuration: TimeInterval,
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
            username: username,
            profileImage: profileImage
        )
    }
    
    /// Internal implementation for clip generation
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
        username: String,
        profileImage: UIImage?
    ) async -> URL? {
        // REDUCED for device memory: 720p instead of 1080p, 30fps instead of 60fps
        let size = CGSize(width: 720, height: 1280) // 720p 9:16 - much less memory
        let fps: Int32 = 30 // 30fps - half the frames
        
        // Shorter durations to reduce memory pressure on device
        let duration: Double = {
            let tickCount = tickHistory.count
            if tickCount < 100 {
                return 4.0 // Short trade
            } else if tickCount < 300 {
                return 6.0 // Medium trade
            } else if tickCount < 600 {
                return 8.0 // Long trade
            } else {
                return 10.0 // Very long trade (capped at 10s for device stability)
            }
        }()
        
        let totalFrames = Int(duration * Double(fps))
        
        guard tickHistory.count >= 2 else {
            print("❌ Not enough tick history for clip (need at least 2, got \(tickHistory.count))")
            return nil
        }
        
        print("📹 Generating clip: \(tickHistory.count) ticks → \(duration)s video (\(totalFrames) frames)")
        print("📹 Trade: \(asset) \(direction) \(leverage), bet: $\(betAmount)")
        
        // Create highlight-aware timing
        let detector = HighlightDetector(
            tickHistory: tickHistory,
            betAmount: betAmount,
            markers: markers
        )
        let timingCurve = detector.generateTimingCurve(totalDuration: duration)
        
        // Setup video writer
        let tempDir = FileManager.default.temporaryDirectory
        let videoURL = tempDir.appendingPathComponent("game_clip_\(UUID().uuidString).mp4")
        
        guard let videoWriter = try? AVAssetWriter(outputURL: videoURL, fileType: .mp4) else {
            print("❌ Failed to create video writer")
            return nil
        }
        
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size.width,
            AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 2_000_000, // 2 Mbps - reduced for device stability
                AVVideoProfileLevelKey: AVVideoProfileLevelH264BaselineAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: 30 // Keyframe every 1 second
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
            print("❌ Cannot add video writer input")
            return nil
        }
        
        videoWriter.add(videoWriterInput)
        guard videoWriter.startWriting() else {
            print("❌ Failed to start writing: \(videoWriter.error?.localizedDescription ?? "Unknown")")
            return nil
        }
        videoWriter.startSession(atSourceTime: .zero)
        
        // Render frames with memory management
        var frameCount: Int64 = 0
        
        // Pre-calculate all progress values to avoid complex calculations in tight loop
        var progressValues: [CGFloat] = []
        for frame in 0..<totalFrames {
            let frameTime = Double(frame) / Double(fps)
            
            // Find progress based on timing curve (for highlight-aware speed)
            let progress: CGFloat
            if let curvePoint = timingCurve.last(where: { $0.cumulativeTime <= frameTime }) {
                let idx = timingCurve.firstIndex(where: { $0.tickIndex == curvePoint.tickIndex }) ?? 0
                if idx < timingCurve.count - 1 {
                    let current = timingCurve[idx]
                    let next = timingCurve[idx + 1]
                    let timeDiff = next.cumulativeTime - current.cumulativeTime
                    let segmentProgress = timeDiff > 0.0001 ? (frameTime - current.cumulativeTime) / timeDiff : 0.0
                    let tickProgress = (CGFloat(current.tickIndex) + CGFloat(segmentProgress)) / CGFloat(max(1, tickHistory.count - 1))
                    progress = min(1.0, max(0.0, tickProgress))
                } else {
                    progress = 1.0
                }
            } else {
                progress = CGFloat(frame) / CGFloat(max(1, totalFrames - 1))
            }
            progressValues.append(progress)
        }
        
        for frame in 0..<totalFrames {
            // Use autoreleasepool to manage memory during long render loop
            autoreleasepool {
                let progress = progressValues[frame]
                let presentationTime = CMTime(value: frameCount, timescale: fps)
                
                // Create game view clip frame
                let clipView = GameViewClip(
                    asset: asset,
                    direction: direction,
                    leverage: leverage,
                    betAmount: betAmount,
                    entryPrice: entryPrice,
                    exitPrice: exitPrice,
                    tickHistory: tickHistory,
                    markers: markers,
                    tradeDuration: tradeDuration,
                    username: username,
                    profileImage: profileImage,
                    animationProgress: progress
                )
                
                // Render frame with safety check
                var frameImage: UIImage?
                if #available(iOS 16.0, *) {
                    let renderer = ImageRenderer(content: clipView)
                    renderer.scale = 1.0
                    frameImage = renderer.uiImage
                }
                
                guard let image = frameImage,
                      let cgImage = image.cgImage,
                      let pixelBufferPool = pixelBufferAdaptor.pixelBufferPool else {
                    return // Skip this frame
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
                
                // Check if writer is ready (non-blocking)
                if videoWriterInput.isReadyForMoreMediaData {
                    pixelBufferAdaptor.append(buffer, withPresentationTime: presentationTime)
                    frameCount += 1
                }
            }
            
            // Yield to allow other tasks to run (prevents blocking main thread too long)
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
            print("❌ Video writing failed: \(videoWriter.error?.localizedDescription ?? "Unknown")")
            try? FileManager.default.removeItem(at: videoURL)
            return nil
        }
        
        print("✅ Game view clip generated: \(videoURL)")
        return videoURL
    }
}
#endif

