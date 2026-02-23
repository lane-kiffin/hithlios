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

// Chart marker for buy/sell events
struct ChartMarker: Identifiable {
    let id = UUID()
    let type: ChartOverlayType  // .buy or .sell
    let tickIndex: Int          // Position in tick history
    let pnlValue: CGFloat       // PNL value at time of marker (for Y position)
}


// MARK: - Comet Trail Particle Model (for fullscreen chart)
struct CometTrailParticle: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var opacity: Double
}

// MARK: - Fullscreen Chart Background (Focus Mode - no container)
struct FullscreenChartBackground: View {
    let pnl: Double
    let betAmount: Double
    let tradeStartTime: Date
    var markers: [ChartMarker] = []
    var onTickUpdate: ((Int) -> Void)? = nil
    var onHistoryUpdate: (([CGFloat]) -> Void)? = nil
    
    // Control the chart area (avoid overlapping bottom UI)
    var bottomInset: CGFloat = 200  // Space for buttons at bottom
    var topInset: CGFloat = 120     // Space for header at top
    
    // Position change overlay (Double Down / Sell 50%)
    var positionChangeType: ChartOverlayType? = nil
    var positionChangeAmount: String? = nil
    
    @ObservedObject private var settings = SettingsManager.shared
    
    @State private var tickHistory: [CGFloat] = []
    @State private var lastPNL: CGFloat = 0
    @State private var microNoise: CGFloat = 0
    @State private var noiseVelocity: CGFloat = 0
    @State private var glowIntensity: CGFloat = 0.5
    
    // Liveline-inspired Y-axis range lerping (snap outward, lerp inward)
    @State private var displayedMinTick: CGFloat = -0.1
    @State private var displayedMaxTick: CGFloat = 0.1
    
    // Momentum tracking (Liveline-inspired directional awareness)
    @State private var displayedMomentum: CGFloat = 0
    
    // Micro PNL fluctuation between price updates
    @State private var displayedPNL: Double = 0
    @State private var pnlNoisePhase: Double = 0
    @State private var pnlNoiseVelocity: Double = 0
    @State private var lastRealPNL: Double = 0
    
    // Scrollable/Pannable chart with pinch-to-zoom
    
    // Particle trail for focused dot
    @State private var cometTrailParticles: [CometTrailParticle] = []
    @State private var lastCometY: CGFloat = 0
    @State private var cometParticleId: Int = 0
    
    // Scroll/Zoom state
    @State private var scrollOffset: CGFloat = 0  // How far scrolled back (0 = latest)
    @State private var zoomLevel: CGFloat = 1.0   // 1.0 = default, 0.5 = zoomed out 2x, 2.0 = zoomed in 2x
    @State private var lastScrollOffset: CGFloat = 0
    @State private var lastZoomLevel: CGFloat = 1.0
    @State private var isUserInteracting: Bool = false
    @State private var autoScrollTimer: Timer? = nil
    
    // Position change overlay animation state
    @State private var showAmountOverlay: Bool = false
    @State private var overlayScale: CGFloat = 0.5
    @State private var overlayOpacity: Double = 0
    @State private var lastOverlayAmount: String? = nil
    
    // Visible window config
    private let baseVisibleTicks: Int = 180  // ~3 seconds at 60fps (default view)
    private let minVisibleTicks: Int = 60    // Most zoomed in
    private let maxVisibleTicks: Int = 600   // Most zoomed out
    
    private var visibleTickCount: Int {
        Int(CGFloat(baseVisibleTicks) / zoomLevel)
    }
    
    private let minTicksForDisplay = 30
    private var isProfitable: Bool { pnl >= 0 }
    private var accentColor: Color { 
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) 
    }
    
    var body: some View {
        // Full 60fps for smooth animation
        TimelineView(.animation(minimumInterval: 1/60)) { timeline in
            GeometryReader { geo in
                let width = geo.size.width
                // Chart only renders in the middle zone, avoiding top and bottom UI
                let chartHeight = geo.size.height - topInset - bottomInset
                let chartTop = topInset
                
                // Chart container with scroll/zoom gestures
                ZStack {
                    // Grid (subtle)
                    fullscreenGrid(width: width, height: chartHeight)
                    
                    // Entry line
                    fullscreenEntryLine(width: width, height: chartHeight)
                    
                    // Chart line
                    if tickHistory.count > 1 {
                        fullscreenChartLine(width: width, height: chartHeight)
                    }
                    
                    // Buy/Sell markers
                    fullscreenMarkers(width: width, height: chartHeight)
                    
                    // Focused dot at current price (only if viewing latest)
                    if tickHistory.count > 0 && scrollOffset < 10 {
                        fullscreenFocusedDot(width: width, height: chartHeight)
                    }
                    
                    // Scroll indicator (when scrolled back)
                    if scrollOffset > 10 {
                        scrollBackIndicator
                    }
                    
                    // Zoom level indicator
                    if isUserInteracting || zoomLevel != 1.0 {
                        zoomIndicator
                    }
                    
                    // Time position indicator (when scrolled back)
                    if scrollOffset > 10 {
                        timePositionIndicator
                    }
                    
                    // Position change overlay (Double Down / Sell 50%)
                    if showAmountOverlay, let amount = positionChangeAmount, let type = positionChangeType {
                        actionOverlayView(amount: amount, type: type)
                            .position(x: width / 2, y: chartHeight / 2)
                    }
                }
                .frame(width: width, height: chartHeight)
                .offset(y: chartTop)
                .blur(radius: settings.holyFuckModeEnabled ? 20 : 0)  // Heavy blur in Holy Fuck Mode
                // Only pinch-to-zoom - no drag gestures to allow swipe-up for drawer
                .simultaneousGesture(
                    MagnificationGesture()
                        .onChanged { value in
                            isUserInteracting = true
                            let delta = value / lastZoomLevel
                            lastZoomLevel = value
                            
                            // Apply zoom with limits
                            zoomLevel = max(0.3, min(3.0, zoomLevel * delta))
                        }
                        .onEnded { _ in
                            lastZoomLevel = 1.0
                            startAutoScrollTimer()
                        }
                )
                // Double tap to reset view - simultaneousGesture to not block other touches
                .simultaneousGesture(
                    TapGesture(count: 2)
                        .onEnded {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                scrollOffset = 0
                                zoomLevel = 1.0
                            }
                            HapticManager.shared.impact(style: .light, intensity: 0.5)
                        }
                )
                .onChange(of: timeline.date) {
                    updateTick()
                    
                    // Auto-scroll to latest if not user interacting
                    if !isUserInteracting && scrollOffset == 0 {
                        // Already at latest, nothing to do
                    }
                }
            }
        }
        .onAppear {
            startAnimations()
        }
        .onChange(of: pnl) { oldValue, newValue in
            lastRealPNL = newValue
        }
        .onChange(of: positionChangeAmount) { oldValue, newValue in
            // Trigger overlay when position changes (double down / sell half)
            if let amount = newValue, amount != lastOverlayAmount {
                lastOverlayAmount = amount
                triggerAmountOverlay()
            }
        }
    }
    
    // MARK: - Action Overlay View (Double Down / Sell 50%)
    private func actionOverlayView(amount: String, type: ChartOverlayType) -> some View {
        let overlayColor = type == .buy ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        
        return VStack(spacing: 8) {
            // Action label
            Text(type == .buy ? "DOUBLED" : "SOLD 50%")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .tracking(2)
                .foregroundColor(.white.opacity(0.9))
            
            // Amount with icon
            HStack(spacing: 8) {
                Image(type == .buy ? "green-hit-button" : "red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 28, height: 28)
                
                Text(amount)
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(overlayColor.opacity(0.25))
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(
                            overlayColor.opacity(0.6),
                            lineWidth: 2
                        )
                )
        )
        .shadow(color: overlayColor.opacity(0.5), radius: 20)
        .scaleEffect(overlayScale)
        .opacity(overlayOpacity)
    }
    
    // MARK: - Trigger Amount Overlay Animation
    private func triggerAmountOverlay() {
        guard positionChangeAmount != nil else { return }
        
        // Reset and show overlay
        overlayScale = 0.5
        overlayOpacity = 0
        showAmountOverlay = true
        
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) {
            overlayScale = 1.0
            overlayOpacity = 1.0
        }
        
        // Hide after delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeOut(duration: 0.3)) {
                overlayOpacity = 0
                overlayScale = 0.8
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showAmountOverlay = false
            }
        }
    }
    
    // MARK: - Scroll Back Indicator
    private var scrollBackIndicator: some View {
        VStack {
            Spacer()
            
            Button(action: {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    scrollOffset = 0
                }
                HapticManager.shared.impact(style: .light, intensity: 0.5)
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.right.to.line")
                        .font(.system(size: 12, weight: .semibold))
                    Text("LIVE")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(accentColor.opacity(0.8))
                        .shadow(color: accentColor.opacity(0.5), radius: 8)
                )
            }
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Zoom Indicator
    private var zoomIndicator: some View {
        VStack {
            HStack {
                Spacer()
                
                Text(zoomLevel > 1 ? "\(String(format: "%.1f", zoomLevel))x" : "\(String(format: "%.0f", 100/zoomLevel))%")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.5))
                    )
                    .padding(.trailing, 12)
                    .padding(.top, 8)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Time Position Indicator
    private var timePositionIndicator: some View {
        VStack {
            HStack {
                // Show how many seconds back we're scrolled
                let secondsBack = Int(scrollOffset / 60)  // Assuming ~60 ticks per second
                
                HStack(spacing: 4) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 10, weight: .semibold))
                    Text("-\(secondsBack)s")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                }
                .foregroundColor(.white.opacity(0.6))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.5))
                )
                .padding(.leading, 12)
                .padding(.top, 8)
                
                Spacer()
            }
            
            Spacer()
        }
    }
    
    // MARK: - Auto Scroll Timer
    private func startAutoScrollTimer() {
        autoScrollTimer?.invalidate()
        
        autoScrollTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { _ in
            isUserInteracting = false
            
            // Smoothly return to latest
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                scrollOffset = 0
            }
        }
    }
    
    // MARK: - Get Visible Ticks (windowed view)
    private func getVisibleTicks() -> (ticks: [CGFloat], startIndex: Int) {
        let totalTicks = tickHistory.count
        guard totalTicks > 0 else { return ([], 0) }
        
        // Calculate visible window
        let windowSize = min(visibleTickCount, totalTicks)
        let endIndex = max(0, totalTicks - Int(scrollOffset))
        let startIndex = max(0, endIndex - windowSize)
        
        let visibleTicks = Array(tickHistory[startIndex..<min(endIndex, totalTicks)])
        return (visibleTicks, startIndex)
    }
    
    // MARK: - Grid
    private func fullscreenGrid(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            // Horizontal lines
            for i in 0..<7 {
                let y = height * CGFloat(i) / 6
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.03)), lineWidth: 0.5)
            }
            
            // Vertical lines
            for i in 0..<10 {
                let x = width * CGFloat(i) / 9
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: height))
                context.stroke(path, with: .color(.white.opacity(0.02)), lineWidth: 0.5)
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Zero Line (Entry reference, no label - emotional telemetry)
    private func fullscreenEntryLine(width: CGFloat, height: CGFloat) -> some View {
        // Subtle zero reference line - no label needed, just a faint guide
        Path { path in
            path.move(to: CGPoint(x: 0, y: height * 0.5))
            path.addLine(to: CGPoint(x: width, y: height * 0.5))
        }
        .stroke(Color.white.opacity(0.08), lineWidth: 1)
        .frame(width: width, height: height)
    }
    
    // MARK: - Chart Line (Enhanced with downsampling, gradient thickness, opacity fade, volatility glow)
    private func fullscreenChartLine(width: CGFloat, height: CGFloat) -> some View {
        // Get visible window of ticks based on scroll/zoom
        let (visibleTicks, _) = getVisibleTicks()
        let ticks = visibleTicks
        
        // Right padding so dot isn't cut off at edge
        let rightPadding: CGFloat = 25
        let usableWidth = width - rightPadding
        
        // Dynamic spacing based on visible tick count
        let pointCount = max(ticks.count, minTicksForDisplay)
        let stepX = usableWidth / CGFloat(pointCount - 1)
        
        // Use Liveline-style lerped Y-axis range (smooth scaling transitions)
        let padding: CGFloat = 0.15
        let usableHeight = height * (0.5 - padding)
        let maxAbsTick = max(abs(displayedMinTick), abs(displayedMaxTick), 0.01)
        let scaleFactor = usableHeight / maxAbsTick
        
        // Center Y is the entry line (0 point)
        let centerY = height * 0.5
        
        // Calculate volatility for dynamic glow (std dev of visible ticks)
        let volatility = ChartUtils.calculateVolatility(Array(ticks.suffix(30)))
        let normalizedVolatility = min(volatility / 0.3, 1.0)
        
        // Build points for Catmull-Rom spline (Liveline-inspired smooth curves)
        let chartPoints = ChartUtils.buildChartPoints(
            ticks: ticks,
            stepX: stepX,
            centerY: centerY,
            scaleFactor: scaleFactor
        )
        
        return ZStack {
            // Gradient fill under line (using smooth Catmull-Rom curve)
            if chartPoints.count > 1 {
                Path { path in
                    path.move(to: CGPoint(x: chartPoints[0].x, y: centerY))
                    
                    // Use Catmull-Rom spline for smooth fill edge
                    let splinePath = ChartUtils.catmullRomPath(from: chartPoints, tension: 0.3)
                    path.addPath(splinePath)
                    
                    path.addLine(to: CGPoint(x: chartPoints.last!.x, y: centerY))
                    path.addLine(to: CGPoint(x: chartPoints[0].x, y: centerY))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            accentColor.opacity(0.05),
                            accentColor.opacity(0.15),
                            accentColor.opacity(0.35 + normalizedVolatility * 0.15)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: width, height: height)
            }
            
            // Main smooth line (Catmull-Rom spline with gradient stroke)
            if chartPoints.count > 1 {
                ChartUtils.catmullRomPath(from: chartPoints, tension: 0.3)
                    .stroke(
                        LinearGradient(
                            colors: [accentColor.opacity(0.25), accentColor],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: width, height: height)
            }
            
            // Enhanced trailing glow (thicker at end for emphasis)
            if chartPoints.count > 20 {
                let trailPoints = Array(chartPoints.suffix(20))
                ChartUtils.catmullRomPath(from: trailPoints, tension: 0.3)
                    .stroke(
                        accentColor,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .blur(radius: 4)
                    .opacity(0.6)
                    .frame(width: width, height: height)
            }
            
            // Dynamic volatility glow (stronger when volatile, using smooth spline)
            if normalizedVolatility > 0.2 && chartPoints.count > 40 {
                let glowPoints = Array(chartPoints.suffix(40))
                ChartUtils.catmullRomPath(from: glowPoints, tension: 0.3)
                    .stroke(
                        accentColor,
                        style: StrokeStyle(lineWidth: 6 + normalizedVolatility * 4, lineCap: .round)
                    )
                    .blur(radius: 8 + normalizedVolatility * 8)
                    .opacity(normalizedVolatility * 0.6)
                    .frame(width: width, height: height)
            }
        }
    }
    
    // MARK: - Markers (uses downsampled data for positioning)
    private func fullscreenMarkers(width: CGFloat, height: CGFloat) -> some View {
        // Use visible window
        let (visibleTicks, startIndex) = getVisibleTicks()
        let ticks = visibleTicks
        let endIndex = startIndex + ticks.count
        
        let rightPadding: CGFloat = 25
        let usableWidth = width - rightPadding
        let pointCount = max(ticks.count, minTicksForDisplay)
        let stepX = usableWidth / CGFloat(pointCount - 1)
        
        // Use Liveline-style lerped Y-axis range (same as chart line)
        let padding: CGFloat = 0.15
        let usableHeight = height * (0.5 - padding)
        let maxAbsTick = max(abs(displayedMinTick), abs(displayedMaxTick), 0.01)
        let scaleFactor = usableHeight / maxAbsTick
        let centerY = height * 0.5
        
        // Calculate volatility for marker glow
        let volatility = ChartUtils.calculateVolatility(Array(ticks.suffix(30)))
        let normalizedVolatility = min(volatility / 0.3, 1.0)
        
        return ZStack {
            ForEach(markers) { marker in
                // Only show markers within the visible window
                if marker.tickIndex >= startIndex && marker.tickIndex < endIndex {
                    let localIndex = marker.tickIndex - startIndex
                    let x = CGFloat(localIndex) * stepX
                    
                    // Use the actual tick value from history at this index to stay on the chart line
                    // This ensures the marker moves with the chart scaling, not independently
                    let tickValue = (localIndex >= 0 && localIndex < ticks.count) ? ticks[localIndex] : marker.pnlValue
                    let y = centerY - (tickValue * scaleFactor)
                    
                    // Fade based on position in visible window
                    let markerProgress = CGFloat(localIndex) / CGFloat(max(ticks.count - 1, 1))
                    let markerOpacity = 0.4 + markerProgress * 0.6
                    
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 24 + markerProgress * 6, height: 24 + markerProgress * 6)
                        .shadow(color: marker.type.color.opacity(0.5 + normalizedVolatility * 0.3), radius: 4 + normalizedVolatility * 4)
                        .opacity(markerOpacity)
                        .position(x: x, y: y - 18)
                }
            }
        }
        .frame(width: width, height: height)
    }
    
    
    // MARK: - Focused Dot (at current price) with Particle Trail & Volatility Glow
    private func fullscreenFocusedDot(width: CGFloat, height: CGFloat) -> some View {
        // Use visible ticks for consistent scaling
        let (visibleTicks, _) = getVisibleTicks()
        let ticks = visibleTicks
        let currentTick = ticks.last ?? 0  // Last visible tick
        
        // Same spacing as chart line (with right padding)
        let rightPadding: CGFloat = 25
        let usableWidth = width - rightPadding
        let pointCount = max(ticks.count, minTicksForDisplay)
        let stepX = usableWidth / CGFloat(pointCount - 1)
        
        // Use Liveline-style lerped Y-axis range (same as chart line)
        let padding: CGFloat = 0.15
        let usableHeight = height * (0.5 - padding)
        let maxAbsTick = max(abs(displayedMinTick), abs(displayedMaxTick), 0.01)
        let scaleFactor = usableHeight / maxAbsTick
        
        let centerY = height * 0.5
        
        // Calculate volatility for dynamic glow
        let volatility = ChartUtils.calculateVolatility(Array(ticks.suffix(30)))
        let normalizedVolatility = min(volatility / 0.3, 1.0)
        
        // Normalize momentum for visual effects (-1 to 1 range)
        let normalizedMomentum = max(-1, min(1, displayedMomentum * 5))
        
        // Momentum-based colors (Liveline-inspired directional awareness)
        let upColor = Color(red: 0.2, green: 0.95, blue: 0.5)    // Green
        let downColor = Color(red: 1.0, green: 0.35, blue: 0.35)  // Red
        let momentumColor = normalizedMomentum > 0 ? upColor : downColor
        let momentumIntensity = abs(normalizedMomentum) * 0.3  // Subtle blend
        
        // Dot at end of visible line (current position)
        let x = CGFloat(ticks.count - 1) * stepX
        let y = centerY - (currentTick * scaleFactor)
        
        // Dynamic glow size based on volatility + momentum boost
        let momentumBoost = abs(normalizedMomentum) * 4
        let baseGlowSize: CGFloat = 16 + normalizedVolatility * 12 + momentumBoost
        let glowOpacity = 0.4 + normalizedVolatility * 0.4 + abs(normalizedMomentum) * 0.15
        
        return ZStack {
            // Momentum directional streak (Liveline-inspired)
            if abs(normalizedMomentum) > 0.2 {
                Capsule()
                    .fill(momentumColor.opacity(momentumIntensity))
                    .frame(width: 3, height: 8 + abs(normalizedMomentum) * 12)
                    .blur(radius: 2)
                    .offset(y: normalizedMomentum > 0 ? -10 : 10)  // Arrow direction
                    .position(x: x, y: y)
            }
            
            // Particle trail (more particles when volatile)
            ForEach(cometTrailParticles) { particle in
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [accentColor, accentColor.opacity(0)],
                            center: .center,
                            startRadius: 0,
                            endRadius: particle.size
                        )
                    )
                    .frame(width: particle.size * 2, height: particle.size * 2)
                    .position(x: particle.x, y: particle.y)
                    .opacity(particle.opacity)
                    .blur(radius: particle.size * 0.2)
            }
            
            // Momentum-tinted outer glow (subtle directional hint)
            if momentumIntensity > 0.05 {
                Circle()
                    .fill(momentumColor)
                    .frame(width: baseGlowSize * 1.8, height: baseGlowSize * 1.8)
                    .blur(radius: 12)
                    .opacity(momentumIntensity * 0.5)
                    .position(x: x, y: y)
            }
            
            // Volatility-based outer glow (bigger when volatile)
            Circle()
                .fill(accentColor)
                .frame(width: baseGlowSize * 1.5, height: baseGlowSize * 1.5)
                .blur(radius: 10 + normalizedVolatility * 6)
                .opacity(glowOpacity * 0.5)
                .position(x: x, y: y)
            
            // Mid glow
            Circle()
                .fill(accentColor)
                .frame(width: baseGlowSize, height: baseGlowSize)
                .blur(radius: 6 + normalizedVolatility * 4)
                .opacity(glowOpacity * 0.7)
                .position(x: x, y: y)
            
            // Main dot (slightly larger when volatile)
            Circle()
                .fill(accentColor)
                .frame(width: 10 + normalizedVolatility * 4, height: 10 + normalizedVolatility * 4)
                .shadow(color: accentColor, radius: 6 + normalizedVolatility * 6)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.3), lineWidth: 1.5)
                )
                .position(x: x, y: y)
            
            // Inner highlight
            Circle()
                .fill(Color.white.opacity(0.5))
                .frame(width: 3 + normalizedVolatility * 2, height: 3 + normalizedVolatility * 2)
        .position(x: x, y: y)
        }
        .frame(width: width, height: height)
        .animation(.easeOut(duration: 0.08), value: currentTick)
        .onChange(of: y) { oldY, newY in
            // Spawn more particles when volatile
            let particleChance = 0.3 + normalizedVolatility * 0.5
            if Double.random(in: 0...1) < particleChance {
                spawnCometTrailParticle(x: x - 15, oldY: oldY, newY: newY)
            }
        }
    }
    
    // MARK: - Spawn Comet Trail Particle
    private func spawnCometTrailParticle(x: CGFloat, oldY: CGFloat, newY: CGFloat) {
        // Only spawn if Y changed significantly
        let distance = abs(newY - oldY)
        guard distance > 0.5 else { return }
        
        cometParticleId += 1
        let id = cometParticleId
        
        let particle = CometTrailParticle(
            id: id,
            x: x + CGFloat.random(in: -3...3),
            y: oldY + CGFloat.random(in: -2...2),
            size: CGFloat.random(in: 5...9),
            opacity: 0.6
        )
        
        cometTrailParticles.append(particle)
        
        // Animate fade out
        withAnimation(.easeOut(duration: 0.4)) {
            if let index = cometTrailParticles.firstIndex(where: { $0.id == id }) {
                cometTrailParticles[index].opacity = 0
                cometTrailParticles[index].size *= 1.4
                cometTrailParticles[index].x -= 20  // Trail behind
            }
        }
        
        // Remove after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            cometTrailParticles.removeAll { $0.id == id }
        }
        
        // Limit particle count (keep it lean for performance)
        if cometTrailParticles.count > 8 {
            cometTrailParticles.removeFirst()
        }
    }
    
    // MARK: - Animations
    private func startAnimations() {
        // Start with minimal history
        tickHistory = []
        lastPNL = 0
        microNoise = 0
        noiseVelocity = 0
        displayedPNL = pnl
        lastRealPNL = pnl
        pnlNoisePhase = Double.random(in: 0...(.pi * 2))
        pnlNoiseVelocity = 0
        
        withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
            glowIntensity = 1.0
        }
    }
    
    // MARK: - Update Y-Axis Range (snap outward, lerp inward - Liveline-style)
    private func updateYAxisRange() {
        guard !tickHistory.isEmpty else { return }
        
        let actualMin = tickHistory.min() ?? -0.1
        let actualMax = tickHistory.max() ?? 0.1
        
        // Snap OUTWARD instantly (never clip the line)
        if actualMin < displayedMinTick {
            displayedMinTick = actualMin
        }
        if actualMax > displayedMaxTick {
            displayedMaxTick = actualMax
        }
        
        // Lerp INWARD slowly using ChartAnimationConfig
        displayedMinTick = ChartUtils.lerp(displayedMinTick, actualMin, ChartAnimationConfig.rangeLerpSpeed)
        displayedMaxTick = ChartUtils.lerp(displayedMaxTick, actualMax, ChartAnimationConfig.rangeLerpSpeed)
        
        // Ensure minimum range to prevent division issues
        let minRange: CGFloat = 0.05
        if displayedMaxTick - displayedMinTick < minRange {
            let center = (displayedMaxTick + displayedMinTick) / 2
            displayedMinTick = center - minRange / 2
            displayedMaxTick = center + minRange / 2
        }
    }
    
    // MARK: - Update Tick
    private func updateTick() {
        // Detect if we got a new real price point (PNL changed significantly)
        let pnlChanged = abs(pnl - lastRealPNL) > 0.001
        if pnlChanged {
            lastRealPNL = pnl
        }
        
        // Fluid PNL micro-fluctuation between price updates (±0.12% of bet)
        // Use smooth sine-wave based oscillation with random drift for dramatic movements
        let fluctuationAmount = betAmount * 0.0012 // 0.12% of bet - more visible fluctuation
        
        // Add random acceleration to phase velocity for organic movement
        let phaseAccel = Double.random(in: -0.35...0.35)
        pnlNoiseVelocity = pnlNoiseVelocity * 0.90 + phaseAccel
        pnlNoiseVelocity = max(-0.55, min(0.55, pnlNoiseVelocity))
        pnlNoisePhase += 0.12 + pnlNoiseVelocity * 0.08
        
        // Combine sine waves for more organic fluctuation (enhanced amplitudes)
        let primaryWave = sin(pnlNoisePhase)
        let secondaryWave = sin(pnlNoisePhase * 1.7 + 0.5) * 0.5
        let tertiaryWave = sin(pnlNoisePhase * 2.3 + 1.2) * 0.25
        let combinedNoise = (primaryWave + secondaryWave + tertiaryWave) / 1.75
        
        // Apply fluctuation to displayed PNL
        let pnlNoise = combinedNoise * fluctuationAmount
        displayedPNL = pnl + pnlNoise
        
        // Normalize for chart (use displayedPNL with noise)
        // Reduced divisor (0.12 instead of 0.2) to make movements more visible in larger vertical space
        let normalizedPNL = CGFloat(max(-1, min(1, displayedPNL / (betAmount * 0.12))))
        lastPNL = ChartUtils.lerp(lastPNL, normalizedPNL, ChartAnimationConfig.valueLerpSpeed)
        
        // Additional chart micro-noise for visual texture (enhanced for larger vertical space)
        let randomAccel = CGFloat.random(in: -0.15...0.15)
        noiseVelocity = noiseVelocity * 0.86 + randomAccel
        noiseVelocity = max(-0.18, min(0.18, noiseVelocity))
        microNoise += noiseVelocity
        microNoise = microNoise * 0.90
        
        let newTick = lastPNL + microNoise * 0.18
        tickHistory.append(newTick)
        
        // Update Y-axis range with Liveline-style lerping
        updateYAxisRange()
        
        // Update momentum with smooth lerping (Liveline-inspired directional awareness)
        let rawMomentum = ChartUtils.calculateMomentum(tickHistory, lookback: 15)
        displayedMomentum = ChartUtils.lerp(displayedMomentum, rawMomentum, ChartAnimationConfig.lerpSpeed)
        
        // Static camera shows ALL history (no tail limiting)
        // Scaling is calculated per-frame in chart line to fit all data
        onTickUpdate?(tickHistory.count)
        onHistoryUpdate?(tickHistory)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        FullscreenChartBackground(pnl: -15.5, betAmount: 100, tradeStartTime: Date().addingTimeInterval(-45))
    }
}
