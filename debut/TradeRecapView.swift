import SwiftUI

struct TradeRecapView: View {
    let trade: SlotGameState.MysteryTrade
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    let onShare: () -> Void
    let onSpinAgain: () -> Void
    
    @State private var showPNL = false
    @State private var showPrices = false
    @State private var showDuration = false
    @State private var showActivity = false
    @State private var showButtons = false
    
    // Total PNL = final unrealized + all realized from sells
    private var totalPNL: Double { finalPNL + realizedPNL }
    private var isProfitable: Bool { totalPNL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    private var tradeDuration: TimeInterval {
        closeTime.timeIntervalSince(trade.timestamp)
    }
    
    var body: some View {
        ZStack {
            // Particle effects overlay (behind content)
            if showPNL {
                ParticleEffectView(
                    isWin: isProfitable,
                    intensity: min(1.0, max(0.3, abs(totalPNL / max(totalBuyAmount, 1)))), // Scale intensity based on PNL percentage (min 0.3, max 1.0)
                    duration: 2.5
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
            }
            
            VStack(spacing: 12) {
                // Chart Recap with PNL Overlay
                if showPNL {
                    chartRecapCard
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.8).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
                
                // Entry / Close Prices
                if showPrices {
                    pricesCard
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.8).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
                
                // Trade Duration
                if showDuration {
                    durationCard
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.8).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
                
                // Trade Activity (Buys/Sells)
                if showActivity {
                    activityCard
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.8).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
                
                // Action Buttons
                if showButtons {
                    actionButtons
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
            }
        }
        .padding(.horizontal, 16)
        .onAppear {
            animateIn()
        }
    }
    
    // MARK: - Staggered Animation
    private func animateIn() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.1)) {
            showPNL = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.3)) {
            showPrices = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.5)) {
            showDuration = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.7)) {
            showActivity = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.9)) {
            showButtons = true
        }
    }
    
    // MARK: - Chart Recap Card with PNL Overlay
    private var chartRecapCard: some View {
        ZStack(alignment: .top) {
            // Chart Background
            chartRecapView
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            
            // PNL Overlay on top (centered horizontally, positioned at top)
            VStack(spacing: 8) {
                // "REALIZED P&L" label
                Text("REALIZED P&L")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.5))
                
                HStack(spacing: 0) {
                    Text(isProfitable ? "+" : "-")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(accentColor)
                    Text("$")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text(String(format: "%.2f", abs(totalPNL)))
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                
                HStack(spacing: 4) {
                    Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                    Text(String(format: "%.1f%%", abs((totalPNL / totalBuyAmount) * 100)))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(accentColor)
            }
            .padding(.top, 16)
            .frame(maxWidth: .infinity)
            .background(
                // Subtle background blur for readability
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.3))
                    .blur(radius: 8)
            )
        }
        .background(glassBackground(color: accentColor))
    }
    
    // MARK: - Chart Recap View
    private var chartRecapView: some View {
        GeometryReader { geometry in
            // Add vertical padding to prevent marker cutoff at top/bottom
            let verticalPadding: CGFloat = 20
            let width = geometry.size.width
            let height = geometry.size.height - (verticalPadding * 2)
            
            ZStack {
                // Dark background
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.4))
                
                // Grid (with vertical padding)
                gridView(width: width, height: height)
                    .offset(y: verticalPadding)
                
                // Entry line (with vertical padding)
                entryLine(width: width, height: height)
                    .offset(y: verticalPadding)
                
                // Chart line (with vertical padding)
                chartLine(width: width, height: height)
                    .offset(y: verticalPadding)
                
                // Markers (green/red hit buttons) (with vertical padding)
                markersView(width: width, height: height)
                    .offset(y: verticalPadding)
            }
        }
    }
    
    // MARK: - Chart Line
    private func chartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        let pointCount = max(ticks.count, 30)
        // Minimal padding just for markers - chart spans almost full width
        let chartPadding: CGFloat = 14
        let chartWidth = width - (chartPadding * 2)
        let stepX = chartWidth / CGFloat(max(pointCount - 1, 1))
        
        // Calculate dynamic scaling
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let tickRange = max(abs(minTick), abs(maxTick), 0.01)
        let maxScale = height * 0.45
        let scaleFactor = min(maxScale / tickRange, maxScale)
        
        return ZStack {
            // Chart line with smooth rendering - spans full width
            Path { path in
                guard ticks.count > 1 else { return }
                
                // Use Catmull-Rom spline for smoother curves
                var points: [CGPoint] = []
                for (index, tick) in ticks.enumerated() {
                    // Minimal padding for markers
                    let x = chartPadding + CGFloat(index) * stepX
                    let y = (height / 2) - (tick * scaleFactor)
                    points.append(CGPoint(x: x, y: y))
                }
                
                // Draw smooth curve
                if points.count > 1 {
                    path.move(to: points[0])
                    
                    if points.count == 2 {
                        path.addLine(to: points[1])
                    } else {
                        // Use quadratic curves for smoother appearance
                        for i in 1..<points.count {
                            let prevPoint = points[i - 1]
                            let currentPoint = points[i]
                            
                            if i == 1 {
                                path.addLine(to: currentPoint)
                            } else {
                                // Control point for smooth curve
                                let controlX = (prevPoint.x + currentPoint.x) / 2
                                let controlY = (prevPoint.y + currentPoint.y) / 2
                                path.addQuadCurve(to: currentPoint, control: CGPoint(x: controlX, y: controlY))
                            }
                        }
                    }
                }
            }
            .stroke(
                LinearGradient(
                    colors: [accentColor.opacity(0.5), accentColor],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: accentColor.opacity(0.6), radius: 8)
            .drawingGroup() // Enable hardware acceleration for smoother rendering
            .frame(width: width, height: height)
            
            // End dot with glow
            if let lastTick = ticks.last {
                let x = chartPadding + CGFloat(ticks.count - 1) * stepX
                let y = (height / 2) - (lastTick * scaleFactor)
                
                ZStack {
                    // Outer glow
                    Circle()
                        .fill(accentColor.opacity(0.3))
                        .frame(width: 16, height: 16)
                        .blur(radius: 4)
                    
                    // Main dot
                    Circle()
                        .fill(accentColor)
                        .frame(width: 10, height: 10)
                        .shadow(color: accentColor.opacity(0.9), radius: 6)
                    
                    // Inner highlight
                    Circle()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 4, height: 4)
                }
                .position(x: x, y: y)
                .frame(width: width, height: height)
            }
        }
    }
    
    // MARK: - Markers View
    private func markersView(width: CGFloat, height: CGFloat) -> some View {
        let pointCount = max(tickHistory.count, 30)
        // Match chart line padding - minimal for full width
        let chartPadding: CGFloat = 14
        let chartWidth = width - (chartPadding * 2)
        let stepX = chartWidth / CGFloat(max(pointCount - 1, 1))
        
        // Calculate dynamic scaling to match chart line
        let ticks = tickHistory
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let tickRange = max(abs(minTick), abs(maxTick), 0.01)
        let maxScale = height * 0.45 // Match chart line scaling
        let scaleFactor = min(maxScale / tickRange, maxScale)
        
        // Calculate normalized PNL for final close position
        let normalizedFinalPNL = CGFloat(max(-1, min(1, finalPNL / max(totalBuyAmount * 0.25, 1))))
        let finalTickIndex = tickHistory.count > 0 ? tickHistory.count - 1 : 0
        
        // Marker size and safe positioning
        let markerSize: CGFloat = 28
        let markerSafeMargin: CGFloat = markerSize / 2 + 4
        let markerVerticalOffset: CGFloat = 20 // Distance above chart line
        let topSafeMargin: CGFloat = markerSize / 2 + markerVerticalOffset + 4 // Prevent top cutoff
        let bottomSafeMargin: CGFloat = markerSize / 2 + markerVerticalOffset + 4 // Prevent bottom cutoff
        
        // Filter out duplicate entry marker - exclude chartMarkers at tickIndex 0 since we have dedicated entry marker
        let filteredMarkers = chartMarkers.filter { $0.tickIndex != 0 }
        
        return ZStack {
            // Entry marker (green + at start) - only show if no buy marker at tickIndex 0
            let hasEntryBuyMarker = chartMarkers.contains { $0.tickIndex == 0 && $0.type == .buy }
            if tickHistory.count > 0 && !hasEntryBuyMarker {
                // Position at chart start with minimal padding
                let entryX = chartPadding + (0 * stepX)
                let entryY = height / 2
                
                ZStack {
                    // Glow background
                    Circle()
                        .fill(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.2))
                        .frame(width: markerSize + 8, height: markerSize + 8)
                        .blur(radius: 4)
                    
                    // Green hit button
                    Image("green-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: markerSize, height: markerSize)
                        .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.8), radius: 6)
                }
                .position(x: entryX, y: max(topSafeMargin, entryY - markerVerticalOffset))
            }
            
            // Buy/Sell markers (from chartMarkers) - filtered to exclude tickIndex 0
            ForEach(filteredMarkers) { marker in
                if marker.tickIndex < tickHistory.count && marker.tickIndex >= 0 {
                    // Position matches chart line with padding
                    let rawX = chartPadding + CGFloat(marker.tickIndex) * stepX
                    // Clamp to safe area but allow closer to edges
                    let x = max(markerSafeMargin, min(width - markerSafeMargin, rawX))
                    let rawY = (height / 2) - (marker.pnlValue * scaleFactor)
                    // Clamp Y to prevent top/bottom cutoff
                    let y = max(topSafeMargin, min(height - bottomSafeMargin, rawY - markerVerticalOffset))
                    
                    ZStack {
                        // Glow background
                        Circle()
                            .fill(marker.type.color.opacity(0.2))
                            .frame(width: markerSize + 8, height: markerSize + 8)
                            .blur(radius: 4)
                        
                        // Hit button
                        Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: markerSize, height: markerSize)
                            .shadow(color: marker.type.color.opacity(0.8), radius: 6)
                    }
                    .position(x: x, y: y)
                }
            }
            
            // Final close marker (red X at the end)
            if tickHistory.count > 0 {
                // Position matches chart line end with padding
                let rawX = chartPadding + CGFloat(finalTickIndex) * stepX
                // Clamp to safe area but allow closer to edges
                let x = max(markerSafeMargin, min(width - markerSafeMargin, rawX))
                let rawY = (height / 2) - (normalizedFinalPNL * scaleFactor)
                // Clamp Y to prevent top cutoff - this is the key fix
                let y = max(topSafeMargin, min(height - bottomSafeMargin, rawY - markerVerticalOffset))
                
                ZStack {
                    // Glow background
                    Circle()
                        .fill(Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.2))
                        .frame(width: markerSize + 8, height: markerSize + 8)
                        .blur(radius: 4)
                    
                    // Red hit button
                    Image("red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: markerSize, height: markerSize)
                        .shadow(color: Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.8), radius: 6)
                }
                .position(x: x, y: y)
            }
        }
        .frame(width: width, height: height)
        .drawingGroup() // Enable hardware acceleration for smoother rendering
    }
    
    // MARK: - Grid View
    private func gridView(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            // Grid lines span almost full width with minimal padding
            let chartPadding: CGFloat = 14
            let chartWidth = width - (chartPadding * 2)
            
            for i in 0..<5 {
                let y = height * CGFloat(i) / 4
                var path = Path()
                path.move(to: CGPoint(x: chartPadding, y: y))
                path.addLine(to: CGPoint(x: width - chartPadding, y: y))
                context.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 0.5)
            }
            
            for i in 0..<8 {
                let x = chartPadding + (chartWidth * CGFloat(i) / 7)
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
            // Entry line spans almost full width with minimal padding
            let chartPadding: CGFloat = 14
            Path { path in
                path.move(to: CGPoint(x: chartPadding, y: height / 2))
                path.addLine(to: CGPoint(x: width - chartPadding, y: height / 2))
            }
            .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(width: width, height: height)
            
            // Entry label positioned next to the green marker
            Text("ENTRY")
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.7))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.4))
                        .blur(radius: 2)
                )
                .position(x: chartPadding + 24, y: height / 2 - 20)
                .frame(width: width, height: height)
        }
    }
    
    // MARK: - Prices Card
    private var pricesCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("ENTRY")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text(formatPrice(entryPrice))
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            Image(systemName: "arrow.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white.opacity(0.3))
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("CLOSE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text(formatPrice(closePrice))
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(accentColor)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Duration Card
    private var durationCard: some View {
        HStack {
            Image(systemName: "clock")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
            
            Text("DURATION")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
            
            Spacer()
            
            Text(formatDuration(tradeDuration))
                .font(.system(size: 16, weight: .black, design: .monospaced))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Activity Card (Buys/Sells)
    private var activityCard: some View {
        HStack(spacing: 0) {
            // Buys
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Image("green-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 16, height: 16)
                    Text("BUYS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                }
                
                Text("\(totalBuys)")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text("$\(String(format: "%.0f", totalBuyAmount))")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.8))
            }
            .frame(maxWidth: .infinity)
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1, height: 50)
            
            // Sells
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Image("red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 16, height: 16)
                    Text("SELLS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                }
                
                Text("\(totalSells)")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text("$\(String(format: "%.0f", totalSellAmount))")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.8))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Action Buttons (shadow-based)
    private var actionButtons: some View {
        HStack(spacing: 12) {
            // Share Button
            Button(action: onShare) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Share")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.12))
                        
                        // Top highlight
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(0.08), location: 0),
                                        .init(color: Color.clear, location: 0.5)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                )
                .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            
            // Spin Again Button (always green)
            Button(action: onSpinAgain) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Spin Again")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                        
                        // Top shine
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(0.25), location: 0),
                                        .init(color: Color.clear, location: 0.5)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                )
                .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 12, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
            }
        }
        .padding(.top, 4)
    }
    
    // MARK: - Backgrounds (shadow-based, no borders)
    private func glassBackground(color: Color) -> some View {
        ZStack {
            // Ambient color glow
            RoundedRectangle(cornerRadius: 16)
                .fill(color)
                .blur(radius: 24)
                .opacity(0.25)
                .scaleEffect(1.05)
            
            // Base dark fill
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.5))
            
            // Frosted glass layer
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.3)
            
            // Inner color glow
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    RadialGradient(
                        colors: [
                            color.opacity(0.12),
                            Color.clear
                        ],
                        center: .top,
                        startRadius: 0,
                        endRadius: 120
                    )
                )
        }
        .shadow(color: color.opacity(0.3), radius: 20, x: 0, y: 6)
        .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
    }
    
    private var glassBackgroundSubtle: some View {
        ZStack {
            // Base dark fill
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.4))
            
            // Frosted glass layer
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.2)
            
            // Inner top highlight
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.04), location: 0),
                            .init(color: Color.clear, location: 0.3)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 6)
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
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        let tenths = Int((duration.truncatingRemainder(dividingBy: 1)) * 10)
        if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%d.%ds", seconds, tenths)
        }
    }
}
