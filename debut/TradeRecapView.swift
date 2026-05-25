import SwiftUI
import Photos
import AVFoundation
import CoreVideo

struct TradeRecapView: View {
    let trade: MysteryTrade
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
    let onShare: () -> Void           // Share PNL image
    let onSpinAgain: () -> Void       // Spin again with same bet
    let onHome: () -> Void            // Go back to home/idle
    let canSpinAgain: Bool            // Whether user has enough balance
    
    // User profile info for the clip
    var username: String = ""
    var profileImageUrl: String? = nil
    
    @State private var showPNL = false
    @State private var showPrices = false
    @State private var showDuration = false
    @State private var showButtons = false
    
    // Story-style animation states
    @State private var storyPhase: Int = 0  // 0=start, 1=chart, 2=pnl, 3=stats, 4=actions
    @State private var chartProgress: CGFloat = 0
    @State private var pnlScale: CGFloat = 0.5
    @State private var pnlOpacity: Double = 0
    @State private var statsOpacity: Double = 0
    @State private var actionsOpacity: Double = 0
    
    // Share menu state
    @State private var showShareMenu: Bool = false
    
    // Milestone celebration states
    @State private var currentMilestone: (emoji: String, text: String)? = nil
    @State private var milestoneScale: CGFloat = 0.5
    @State private var milestoneOpacity: Double = 0
    @State private var milestoneYOffset: CGFloat = 0
    @State private var shownMilestones: Set<Int> = []
    
    // Download state
    @State private var isDownloading = false
    @State private var showDownloadSuccess = false
    @State private var showComingSoon = false
    @State private var profileImage: UIImage? = nil
    
    // Total PNL = final unrealized + all realized from sells
    private var totalPNL: Double { finalPNL + realizedPNL }
    private var isProfitable: Bool { totalPNL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    private var tradeDuration: TimeInterval {
        closeTime.timeIntervalSince(trade.timestamp)
    }
    
    // Milestones for emoji popups
    private let milestones: [(percent: Int, emoji: String, text: String)] = [
        (10, "✨", "+10%"),
        (25, "💫", "+25%"),
        (50, "🔥", "+50%"),
        (75, "⚡️", "+75%"),
        (100, "💰", "2X!"),
        (150, "🚀", "+150%"),
        (200, "💎", "3X!"),
        (300, "👑", "4X!")
    ]
    
    // Computed referral link
    private var referralLink: String {
        if !username.isEmpty {
            return "hit.one/\(username.lowercased())"
        }
        return "hit.one"
    }
    
    var body: some View {
        ZStack {
            // Story-style progressive reveal - tight, cohesive spacing
            VStack(spacing: 0) {
                // Top spacing to separate from slots
                Spacer()
                    .frame(height: 20)
                
                // 1. CHART SNAPSHOT (phase 1+)
                if storyPhase >= 1 {
                    compactChartSnapshot
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.95).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
                
                Spacer().frame(height: 14)
                
                // 2. HERO PNL (phase 2+) - the big moment
                if storyPhase >= 2 {
                    compactHeroPNL
                        .scaleEffect(pnlScale)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                
                Spacer().frame(height: 12)
                
                // 3. TRADE INFO (phase 3+)
                if storyPhase >= 3 {
                    compactTradeInfo
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                
                Spacer().frame(height: 16)
                
                // 4. ACTION BUTTONS (phase 4+)
                if storyPhase >= 4 {
                    compactActionButtons
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                
                Spacer().frame(height: 4)
            }
            .padding(.horizontal, 16)
            
            // Download success overlay
            if showDownloadSuccess {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                    
                    Text("Saved to Photos!")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                .padding(32)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.black.opacity(0.8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5), lineWidth: 2)
                        )
                )
                .transition(.scale.combined(with: .opacity))
            }
            
            // Coming Soon overlay
            if showComingSoon {
                VStack(spacing: 16) {
                    Image(systemName: "video.badge.waveform.fill")
                        .font(.system(size: 48))
                        .foregroundColor(Color(red: 0.6, green: 0.4, blue: 1.0))
                    
                    Text("Coming Soon")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("Clip generation is on the way!")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.7))
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 32)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color.black.opacity(0.9))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24)
                                .stroke(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 0.6, green: 0.4, blue: 1.0).opacity(0.6),
                                            Color(red: 0.4, green: 0.2, blue: 0.8).opacity(0.3)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 2
                                )
                        )
                )
                .shadow(color: Color(red: 0.6, green: 0.4, blue: 1.0).opacity(0.3), radius: 20, x: 0, y: 10)
                .transition(.scale.combined(with: .opacity))
                .onTapGesture {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        showComingSoon = false
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            advanceStory()
        }
        .onAppear {
            loadProfileImage()
            startStoryAnimation()
        }
    }
    
    // MARK: - Story Animation Control
    private func startStoryAnimation() {
        // Smoother, streamlined animation sequence
        // Uses longer, more fluid animations to reduce choppiness
        
        // Phase 1: Chart appears smoothly (immediate)
        withAnimation(.easeOut(duration: 0.6)) {
            storyPhase = 1
            chartProgress = 1.0
        }
        HapticManager.shared.impact(style: .soft, intensity: 0.5)
        
        // Phase 2: PNL reveals with impact (0.4s delay)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                storyPhase = 2
                pnlScale = 1.1
                pnlOpacity = 1.0
            }
            HapticManager.shared.impact(style: .heavy, intensity: 0.9)
            
            // Settle PNL scale smoothly
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation(.easeOut(duration: 0.25)) {
                    pnlScale = 1.0
                }
            }
        }
        
        // Phase 3: Stats fade in (0.8s delay)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            withAnimation(.easeOut(duration: 0.35)) {
                storyPhase = 3
                statsOpacity = 1.0
            }
            HapticManager.shared.impact(style: .light, intensity: 0.4)
        }
        
        // Phase 4: Actions slide up (1.1s delay)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation(.easeOut(duration: 0.4)) {
                storyPhase = 4
                actionsOpacity = 1.0
            }
            HapticManager.shared.impact(style: .medium, intensity: 0.5)
        }
    }
    
    private func advanceStory() {
        // Allow tapping to skip ahead - reveals everything instantly
        if storyPhase < 4 {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                storyPhase = 4
                chartProgress = 1.0
                pnlScale = 1.0
                pnlOpacity = 1.0
                statsOpacity = 1.0
                actionsOpacity = 1.0
            }
            HapticManager.shared.tradeComplete()
        }
    }
    
    // MARK: - Receipt Style Components
    
    private var receiptBackground: some View {
        ZStack {
            // Main ticket shape with torn edge effect at bottom
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 0.08, green: 0.08, blue: 0.1))
            
            // Subtle inner glow
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    LinearGradient(
                        colors: [
                            accentColor.opacity(0.2),
                            Color.white.opacity(0.05)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        }
    }
    
    // MARK: - New Clean Recap Sections
    
    // 1. CHART HISTORY - Full width chart with green/red hit markers
    private var recapChartSection: some View {
        VStack(spacing: 8) {
            // Chart label
            HStack {
                Text("TRADE HISTORY")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundColor(.white.opacity(0.5))
                
                Spacer()
                
                Text(formatDuration(tradeDuration))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
            }
            
            // Chart with markers
            GeometryReader { geo in
                recapChart(width: geo.size.width, height: geo.size.height)
            }
            .frame(height: 160)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.3))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(accentColor.opacity(0.2), lineWidth: 1)
            )
        }
        .padding(.vertical, 8)
    }
    
    // Chart drawing with entry/exit markers - uses Catmull-Rom spline for smooth curves
    private func recapChart(width: CGFloat, height: CGFloat) -> some View {
        // Downsample for cleaner charts on long trades
        let ticks = downsampledTickHistory(maxPoints: 80)
        guard ticks.count > 1 else {
            return AnyView(
                Text("No chart data")
                    .foregroundColor(.white.opacity(0.3))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            )
        }
        
        let padding: CGFloat = 16
        let usableWidth = width - padding * 2
        let usableHeight = height - padding * 2
        
        // Use minimum point count for proper spacing
        let pointCount = max(ticks.count, 30)
        let stepX = usableWidth / CGFloat(pointCount - 1)
        
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = usableHeight * 0.75
        let availableHeight = maxScale / 2
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        let centerY = height / 2
        
        // Build all points with Y clamping
        var points: [CGPoint] = []
        for (index, tick) in ticks.enumerated() {
            let x = padding + CGFloat(index) * stepX
            let yOffset = tick * scaleFactor
            let y = centerY - yOffset
            // Clamp Y to prevent overflow (keep within chart bounds with padding)
            let clampedY = max(padding + 12, min(height - padding - 12, y))
            points.append(CGPoint(x: x, y: clampedY))
        }
        
        return AnyView(
            ZStack {
                // Grid lines (horizontal)
                ForEach(0..<5, id: \.self) { i in
                    Path { path in
                        let y = padding + ((height - padding * 2) * CGFloat(i) / 4)
                        path.move(to: CGPoint(x: padding, y: y))
                        path.addLine(to: CGPoint(x: width - padding, y: y))
                    }
                    .stroke(Color.white.opacity(0.04), lineWidth: 0.5)
                }
                
                // Grid lines (vertical)
                ForEach(0..<8, id: \.self) { i in
                    Path { path in
                        let x = padding + ((width - padding * 2) * CGFloat(i) / 7)
                        path.move(to: CGPoint(x: x, y: padding))
                        path.addLine(to: CGPoint(x: x, y: height - padding))
                    }
                    .stroke(Color.white.opacity(0.03), lineWidth: 0.5)
                }
                
                // Zero line (dashed)
                Path { path in
                    path.move(to: CGPoint(x: padding, y: centerY))
                    path.addLine(to: CGPoint(x: width - padding, y: centerY))
                }
                .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                
                // Gradient fill
                Path { path in
                    path.move(to: CGPoint(x: points[0].x, y: centerY))
                    for point in points {
                        path.addLine(to: point)
                    }
                    path.addLine(to: CGPoint(x: points.last!.x, y: centerY))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            accentColor.opacity(0.35),
                            accentColor.opacity(0.1),
                            accentColor.opacity(0)
                        ],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                
                // Smooth line with Catmull-Rom spline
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
                        colors: [accentColor.opacity(0.5), accentColor],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.6), radius: 6)
                
                // Entry/Exit markers with green/red hit buttons - use proportional positioning
                ForEach(chartMarkers) { marker in
                    if marker.tickIndex >= 0 && tickHistory.count > 1 {
                        // Convert original index to proportional position
                        let proportion = CGFloat(marker.tickIndex) / CGFloat(tickHistory.count - 1)
                        let x = padding + proportion * usableWidth
                        // Get Y from original tick data for accuracy
                        let originalY = marker.tickIndex < tickHistory.count ? tickHistory[marker.tickIndex] : 0
                        let yOffset = originalY * scaleFactor
                        let y = centerY - yOffset
                        let clampedY = max(padding + 12, min(height - padding - 12, y))
                        
                        Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 24, height: 24)
                            .shadow(color: marker.type.color.opacity(0.6), radius: 4)
                            .position(x: x, y: clampedY - 16)
                    }
                }
                
                // End dot with glow
                if let lastPoint = points.last {
                    ZStack {
                        Circle()
                            .fill(accentColor.opacity(0.3))
                            .frame(width: 18, height: 18)
                            .blur(radius: 5)
                        Circle()
                            .fill(accentColor)
                            .frame(width: 10, height: 10)
                            .shadow(color: accentColor.opacity(0.8), radius: 6)
                    }
                    .position(x: lastPoint.x, y: lastPoint.y)
                }
            }
            .drawingGroup() // GPU rendering for smoother performance
        )
    }
    
    // 2. HERO PNL - Big, prominent P&L display
    private var heroPNLSection: some View {
        VStack(spacing: 12) {
            // Result badge
            HStack(spacing: 8) {
                Image(isProfitable ? "green-hit-button" : "red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 28, height: 28)
                
                Text(isProfitable ? "WINNER" : "LOSS")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .tracking(1.5)
                    .foregroundColor(accentColor)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(accentColor.opacity(0.15))
                    .overlay(Capsule().stroke(accentColor.opacity(0.3), lineWidth: 1.5))
            )
            
            // Giant PNL number
            Text("\(isProfitable ? "+" : "-")$\(String(format: "%.2f", abs(totalPNL)))")
                .font(.system(size: 56, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(accentColor)
                .shadow(color: accentColor.opacity(0.5), radius: 20)
            
            // Percentage
            let pnlPercent = totalBuyAmount > 0 ? (totalPNL / totalBuyAmount) * 100 : 0
            HStack(spacing: 6) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 16, weight: .bold))
                Text(String(format: "%.1f%%", abs(pnlPercent)))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundColor(accentColor.opacity(0.85))
        }
        .padding(.vertical, 16)
    }
    
    // 3. TRADE INFO - Details about the trade
    private var tradeInfoSection: some View {
        VStack(spacing: 12) {
            // Trade specs row
            HStack(spacing: 12) {
                tradeInfoPill(trade.asset, icon: nil)
                tradeInfoPill(trade.displayLeverage, icon: nil)
                tradeInfoPill(trade.direction.uppercased(), icon: nil, color: trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35))
            }
            
            // Stats grid
            VStack(spacing: 8) {
                HStack(spacing: 16) {
                    tradeStatItem(label: "ENTRY", value: formatPrice(entryPrice))
                    tradeStatItem(label: "EXIT", value: formatPrice(closePrice))
                }
                
                HStack(spacing: 16) {
                    tradeStatItem(label: "POSITION", value: "$\(String(format: "%.2f", totalBuyAmount))")
                    tradeStatItem(label: "DURATION", value: formatDuration(tradeDuration))
                }
                
                // Buys and Sells if any
                if totalBuys > 1 || totalSells > 0 {
                    HStack(spacing: 16) {
                        if totalBuys > 1 {
                            tradeStatItem(label: "BUYS", value: "\(totalBuys) ($\(String(format: "%.0f", totalBuyAmount)))", color: Color(red: 0.2, green: 0.95, blue: 0.5))
                        }
                        if totalSells > 0 {
                            tradeStatItem(label: "SELLS", value: "\(totalSells) ($\(String(format: "%.0f", totalSellAmount)))", color: Color(red: 1.0, green: 0.35, blue: 0.35))
                        }
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.3))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
        }
    }
    
    private func tradeInfoPill(_ text: String, icon: String?, color: Color = .white) -> some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
            }
            Text(text)
                .font(.system(size: 13, weight: .bold, design: .rounded))
        }
        .foregroundColor(color)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(color.opacity(0.15))
        )
    }
    
    private func tradeStatItem(label: String, value: String, color: Color = .white) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.5)
                .foregroundColor(.white.opacity(0.4))
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(color.opacity(0.9))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // 4. ACTION BUTTONS - Share, Home, Spin Again
    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
            // Primary: Spin Again (if can afford)
            if canSpinAgain {
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onSpinAgain()
                }) {
                    HStack(spacing: 10) {
                        Image("HitOne-Logo-White")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 22)
                        Text("SPIN AGAIN")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .tracking(1)
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                    )
                    .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 12, y: 4)
                }
            }
            
            // Secondary row: Share + Home
            HStack(spacing: 12) {
                // Share button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onShare()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .bold))
                        Text("SHARE")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color.white.opacity(0.1))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                }
                
                // Home button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onHome()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 16, weight: .bold))
                        Text("HOME")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color.white.opacity(0.1))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                }
            }
        }
    }
    
    // MARK: - Compact Recap Views (Better Proportions)
    
    // Compact Chart Snapshot
    private var compactChartSnapshot: some View {
        GeometryReader { geo in
            staticRecapChart(width: geo.size.width, height: geo.size.height)
        }
        .frame(height: 160)
        .padding(.horizontal, 8)
        .background(
            ZStack {
                // Glassmorphism background
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(red: 0.1, green: 0.1, blue: 0.12).opacity(0.75))
                
                // Inner glow/highlight at top
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.08), location: 0),
                                .init(color: Color.clear, location: 0.3)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 6)
    }
    
    // Static chart drawing - no animation, proper labels
    private func staticRecapChart(width: CGFloat, height: CGFloat) -> some View {
        // Downsample for cleaner charts on long trades
        let ticks = downsampledTickHistory(maxPoints: 80)
        guard ticks.count > 1 else {
            return AnyView(
                Text("No chart data")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            )
        }
        
        // Layout constants - more space for labels at top
        let leftPadding: CGFloat = 40   // Space for ENTRY label
        let rightPadding: CGFloat = 40  // Space for EXIT label
        let topPadding: CGFloat = 35    // Space for labels above line
        let bottomPadding: CGFloat = 15
        let usableWidth = width - leftPadding - rightPadding
        let usableHeight = height - topPadding - bottomPadding
        
        // Use minimum point count for proper spacing (like old working version)
        let pointCount = max(ticks.count, 30)
        let stepX = usableWidth / CGFloat(pointCount - 1)
        
        // Scaling with proper bounds checking
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = usableHeight * 0.75
        let availableHeight = maxScale / 2
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        let centerY = topPadding + usableHeight * 0.5
        
        // Build all points with Y clamping
        var points: [CGPoint] = []
        for (index, tick) in ticks.enumerated() {
            let x = leftPadding + CGFloat(index) * stepX
            let yOffset = tick * scaleFactor
            let y = centerY - yOffset
            // Clamp Y to prevent overflow
            let clampedY = max(topPadding + 12, min(height - bottomPadding - 12, y))
            points.append(CGPoint(x: x, y: clampedY))
        }
        
        // First and last positions
        let firstY = points.first?.y ?? centerY
        let lastY = points.last?.y ?? centerY
        let lastX = points.last?.x ?? (leftPadding + usableWidth)
        
        // Calculate offset for mid-trade markers (based on original tick count)
        let maxMarkerIndex = chartMarkers.map { $0.tickIndex }.max() ?? 0
        let tickOffset = max(0, maxMarkerIndex - tickHistory.count + 1)
        
        return AnyView(
            ZStack {
                // Grid lines (horizontal)
                ForEach(0..<5, id: \.self) { i in
                    Path { path in
                        let y = topPadding + (usableHeight * CGFloat(i) / 4)
                        path.move(to: CGPoint(x: leftPadding, y: y))
                        path.addLine(to: CGPoint(x: leftPadding + usableWidth, y: y))
                    }
                    .stroke(Color.white.opacity(0.04), lineWidth: 0.5)
                }
                
                // Grid lines (vertical)
                ForEach(0..<8, id: \.self) { i in
                    Path { path in
                        let x = leftPadding + (usableWidth * CGFloat(i) / 7)
                        path.move(to: CGPoint(x: x, y: topPadding))
                        path.addLine(to: CGPoint(x: x, y: height - bottomPadding))
                    }
                    .stroke(Color.white.opacity(0.03), lineWidth: 0.5)
                }
                
                // Zero line reference (dashed)
                Path { path in
                    path.move(to: CGPoint(x: leftPadding, y: centerY))
                    path.addLine(to: CGPoint(x: lastX, y: centerY))
                }
                .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                
                // Gradient fill
                Path { path in
                    path.move(to: CGPoint(x: points[0].x, y: centerY))
                    for point in points {
                        path.addLine(to: point)
                    }
                    path.addLine(to: CGPoint(x: points.last!.x, y: centerY))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            accentColor.opacity(0.35),
                            accentColor.opacity(0.1),
                            accentColor.opacity(0)
                        ],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                
                // Smooth line with Catmull-Rom spline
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
                        colors: [accentColor.opacity(0.5), accentColor],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.6), radius: 6)
                
                // ENTRY label + marker (on chart start point)
                VStack(spacing: 1) {
                    Image("green-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 16, height: 16)
                    Text("ENTRY")
                        .font(.system(size: 7, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.9))
                }
                .position(x: leftPadding, y: max(18, firstY - 20))
                
                // Mid-trade markers (doubles/sells) - use proportional positioning
                ForEach(chartMarkers) { marker in
                    if marker.tickIndex > 0 && tickHistory.count > 1 {
                        let adjustedIndex = marker.tickIndex - tickOffset
                        // Convert original index to proportional X position
                        let proportion = CGFloat(adjustedIndex) / CGFloat(tickHistory.count - 1)
                        if proportion > 0 && proportion < 1 {
                            let x = leftPadding + proportion * usableWidth
                            // Get Y from original tick data for accuracy
                            let originalY = adjustedIndex < tickHistory.count ? tickHistory[adjustedIndex] : 0
                            let yOffset = originalY * scaleFactor
                            let y = centerY - yOffset
                            let clampedY = max(topPadding + 12, min(height - bottomPadding - 12, y))
                            
                            Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 16, height: 16)
                                .shadow(color: marker.type.color.opacity(0.5), radius: 3)
                                .position(x: x, y: clampedY - 12)
                        }
                    }
                }
                
                // EXIT label + marker (on chart end point)
                VStack(spacing: 1) {
                    Image("red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 16, height: 16)
                    Text("EXIT")
                        .font(.system(size: 7, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.9))
                }
                .position(x: lastX, y: max(18, lastY - 20))
            }
            .drawingGroup() // GPU rendering for smoother performance
        )
    }
    
    // Compact Hero PNL - Tighter spacing
    private var compactHeroPNL: some View {
        VStack(spacing: 4) {
            // Result badge - smaller
            HStack(spacing: 5) {
                Image(isProfitable ? "green-hit-button" : "red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20, height: 20)
                
                Text(isProfitable ? "WINNER" : "LOSS")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .tracking(1)
                    .foregroundColor(accentColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(accentColor.opacity(0.15))
                    .overlay(Capsule().stroke(accentColor.opacity(0.3), lineWidth: 1))
            )
            
            // PNL number - slightly smaller
            Text("\(isProfitable ? "+" : "-")$\(String(format: "%.2f", abs(totalPNL)))")
                .font(.system(size: 46, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(accentColor)
                .shadow(color: accentColor.opacity(0.5), radius: 12)
            
            // Percentage
            let pnlPercent = totalBuyAmount > 0 ? (totalPNL / totalBuyAmount) * 100 : 0
            HStack(spacing: 4) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 13, weight: .bold))
                Text(String(format: "%.1f%%", abs(pnlPercent)))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundColor(accentColor.opacity(0.8))
        }
    }
    
    // Compact Trade Info - Better proportions
    private var compactTradeInfo: some View {
        HStack(spacing: 0) {
            // Left: Duration with clock icon
            HStack(spacing: 5) {
                Image(systemName: "clock")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.6))
                Text(formatCompactDuration(tradeDuration))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            .padding(.leading, 12)
            
            Rectangle()
                .fill(Color.white.opacity(0.15))
                .frame(width: 1, height: 36)
                .padding(.horizontal, 10)
            
            // Center: Entry → Exit (all on one line)
            VStack(spacing: 2) {
                Text("ENTRY → EXIT")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .tracking(0.5)
                    .foregroundColor(.white.opacity(0.5))
                Text("$\(formatShortPrice(entryPrice)) → $\(formatShortPrice(closePrice))")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            
            Rectangle()
                .fill(Color.white.opacity(0.15))
                .frame(width: 1, height: 36)
                .padding(.horizontal, 10)
            
            // Right: Doubles info with green hit button
            HStack(spacing: 5) {
                Image("green-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20, height: 20)
                Text("\(totalBuys) × $\(String(format: "%.0f", trade.betAmount))")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                    .lineLimit(1)
            }
            .padding(.trailing, 12)
        }
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 0.06, green: 0.1, blue: 0.15).opacity(0.9))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
    
    // Format price as short string (no decimal for whole numbers)
    private func formatShortPrice(_ price: Double) -> String {
        if price >= 1000 {
            return String(format: "%.0f", price)
        } else {
            return String(format: "%.2f", price)
        }
    }
    
    // Compact Action Buttons - Better sizing
    private var compactActionButtons: some View {
        VStack(spacing: 8) {
            // Primary: Spin Again (if can afford)
            if canSpinAgain {
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onSpinAgain()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                            .font(.system(size: 18, weight: .bold))
                        Text("SPIN AGAIN")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .tracking(0.5)
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                    )
                    .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 8, y: 2)
                }
            }
            
            // Secondary row: Home (left) + Share (right)
            HStack(spacing: 8) {
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onHome()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("HOME")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                }
                
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onShare()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .bold))
                        Text("SHARE")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                }
            }
        }
    }
    
    private func formatCompactPrice(_ price: Double) -> String {
        if price >= 1000 {
            return String(format: "$%.0f", price)
        } else if price >= 1 {
            return String(format: "$%.2f", price)
        } else {
            return String(format: "$%.4f", price)
        }
    }
    
    private func formatCompactDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        }
        return "\(seconds)s"
    }
    
    // MARK: - Legacy Receipt Sections (kept for reference)
    
    private var receiptHeader: some View {
        VStack(spacing: 6) {
            // Result badge
            HStack(spacing: 6) {
                Circle()
                    .fill(accentColor)
                    .frame(width: 6, height: 6)
                
                Text(isProfitable ? "WINNING TRADE" : "LOSING TRADE")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1.5)
                    .foregroundColor(accentColor)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(accentColor.opacity(0.12))
            )
            
            // Asset & Direction
            HStack(spacing: 10) {
                Text(trade.asset.uppercased())
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                HStack(spacing: 3) {
                    Image(systemName: trade.direction.lowercased() == "long" ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 10, weight: .bold))
                    Text(trade.direction.lowercased() == "long" ? "LONG" : "SHORT")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                }
                .foregroundColor(trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill((trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)).opacity(0.15))
                )
                
                Text(trade.leverage)
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .padding(.bottom, 8)
    }
    
    private var receiptDivider: some View {
        HStack(spacing: 4) {
            ForEach(0..<30, id: \.self) { _ in
                Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 2, height: 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
    
    private var receiptPnlSection: some View {
        VStack(spacing: 6) {
            // Big PNL number
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(isProfitable ? "+" : "−")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
                Text("$")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
                Text(String(format: "%.2f", abs(totalPNL)))
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
            }
            .shadow(color: accentColor.opacity(0.5), radius: 16)
            
            // Percentage badge
            HStack(spacing: 5) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 12, weight: .bold))
                Text(String(format: "%.1f%%", abs((totalPNL / max(totalBuyAmount, 1)) * 100)))
                    .font(.system(size: 14, weight: .black, design: .rounded))
            }
            .foregroundColor(accentColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(accentColor.opacity(0.12))
            )
        }
        .padding(.vertical, 4)
    }
    
    private var receiptDetailsSection: some View {
        VStack(spacing: 8) {
            // Entry → Exit row
            receiptRow(
                label: "PRICE",
                value: "\(formatPriceShort(entryPrice)) → \(formatPriceShort(closePrice))"
            )
            
            // Stake row
            receiptRow(
                label: "STAKE",
                value: String(format: "$%.2f", totalBuyAmount)
            )
            
            // Duration row
            receiptRow(
                label: "DURATION",
                value: formatDuration(tradeDuration)
            )
            
            // Trades row (if any sells)
            if totalSells > 0 {
                receiptRow(
                    label: "ACTIONS",
                    value: "\(totalBuys) buy\(totalBuys > 1 ? "s" : "") · \(totalSells) sell\(totalSells > 1 ? "s" : "")"
                )
            }
        }
        .padding(.vertical, 4)
    }
    
    private func receiptRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1)
                .foregroundColor(.white.opacity(0.4))
            
            Spacer()
            
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.9))
        }
    }
    
    private var receiptChartSection: some View {
        ZStack {
            GeometryReader { geo in
                let width = geo.size.width
                let height = geo.size.height
                
                ZStack {
                    // Subtle grid
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: height / 2))
                        path.addLine(to: CGPoint(x: width, y: height / 2))
                    }
                    .stroke(Color.white.opacity(0.05), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    
                    // Chart line
                    miniChartLine(width: width, height: height)
                }
            }
        }
        .frame(height: 60)
        .padding(.vertical, 4)
    }
    
    private func miniChartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        guard ticks.count > 1 else { return AnyView(EmptyView()) }
        
        let stepX = width / CGFloat(ticks.count - 1)
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let range = max(abs(maxTick), abs(minTick), 0.01)
        let scaleFactor = (height * 0.4) / range
        
        return AnyView(
            ZStack {
                // Gradient fill
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height / 2))
                    for (index, tick) in ticks.enumerated() {
                        let x = CGFloat(index) * stepX
                        let y = (height / 2) - (tick * scaleFactor)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    path.addLine(to: CGPoint(x: CGFloat(ticks.count - 1) * stepX, y: height / 2))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [accentColor.opacity(0.2), accentColor.opacity(0)],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                
                // Line
                Path { path in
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
                .stroke(accentColor, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                
                // End dot
                Circle()
                    .fill(accentColor)
                    .frame(width: 6, height: 6)
                    .position(
                        x: CGFloat(ticks.count - 1) * stepX,
                        y: (height / 2) - ((ticks.last ?? 0) * scaleFactor)
                    )
            }
        )
    }
    
    private var receiptFooter: some View {
        VStack(spacing: 4) {
            // Timestamp
            Text(closeTime.formatted(date: .abbreviated, time: .shortened))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.35))
            
            // Referral
            Text(referralLink)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .tracking(0.5)
                .foregroundColor(.white.opacity(0.25))
        }
        .padding(.top, 4)
    }
    
    private var receiptActionsSection: some View {
        VStack(spacing: 8) {
            // Spin Again button (primary)
            Button(action: {
                HapticManager.shared.buttonPress()
                onSpinAgain()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                    Text("Spin Again")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(canSpinAgain ? accentColor : Color.gray.opacity(0.4))
                )
                .shadow(color: canSpinAgain ? accentColor.opacity(0.4) : .clear, radius: 12, y: 4)
            }
            .disabled(!canSpinAgain)
            .opacity(canSpinAgain ? 1.0 : 0.6)
            
            // Secondary row
            HStack(spacing: 8) {
                // Home button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onHome()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Home")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.9))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.white.opacity(0.08))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                            )
                    )
                }
                
                // Share button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        showShareMenu.toggle()
                    }
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Share")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.9))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(showShareMenu ? Color.white.opacity(0.15) : Color.white.opacity(0.08))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                            )
                    )
                }
            }
        }
        // Share popup menu overlay
        .overlay(alignment: .top) {
            if showShareMenu {
                VStack(spacing: 0) {
                    // PNL Card option
                    Button(action: {
                        HapticManager.shared.selectionChanged()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            showShareMenu = false
                        }
                        onShare()
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "rectangle.portrait.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(accentColor)
                            Text("PNL Card")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }
                    
                    Divider()
                        .background(Color.white.opacity(0.1))
                    
                    // Clip option
                    Button(action: {
                        HapticManager.shared.selectionChanged()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            showShareMenu = false
                        }
                        downloadRecapClip()
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "film.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Color(red: 0.6, green: 0.4, blue: 1.0))
                            Text("Clip")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(red: 0.12, green: 0.12, blue: 0.14))
                        .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
                )
                .offset(y: -100)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.9, anchor: .bottom).combined(with: .opacity),
                    removal: .opacity
                ))
            }
        }
    }
    
    // MARK: - Story Chart Section
    private var storyChartSection: some View {
        ZStack {
            // Chart background
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
            
            GeometryReader { geo in
                let width = geo.size.width - 32
                let height = geo.size.height - 24
                
                ZStack {
                    // Grid
                    staticGridView(width: width, height: height)
                        .offset(x: 16, y: 12)
                    
                    // Entry line
                    entryLineWithPrice(width: width, height: height)
                        .offset(x: 16, y: 12)
                    
                    // Animated chart line
                    animatedStoryChartLine(width: width, height: height, progress: chartProgress)
                        .offset(x: 16, y: 12)
                    
                    // Markers (appear as chart reaches them)
                    animatedMarkersView(width: width, height: height, progress: chartProgress)
                        .offset(x: 16, y: 12)
                }
            }
        }
        .frame(height: 180)
    }
    
    // MARK: - Animated Story Chart Line
    private func animatedStoryChartLine(width: CGFloat, height: CGFloat, progress: CGFloat) -> some View {
        let ticks = tickHistory
        let visibleCount = Int(CGFloat(ticks.count) * progress)
        let visibleTicks = Array(ticks.prefix(max(1, visibleCount)))
        
        let pointCount = max(ticks.count, 2)
        let stepX = width / CGFloat(pointCount - 1)
        
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.8
        let availableHeight = maxScale / 2
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return ZStack {
            // Gradient fill
            if visibleTicks.count > 1 {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height / 2))
                    
                    for (index, tick) in visibleTicks.enumerated() {
                        let x = CGFloat(index) * stepX
                        let y = (height / 2) - (tick * scaleFactor)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    
                    let lastX = CGFloat(visibleTicks.count - 1) * stepX
                    path.addLine(to: CGPoint(x: lastX, y: height / 2))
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
            }
            
            // Line
            if visibleTicks.count > 1 {
                Path { path in
                    for (index, tick) in visibleTicks.enumerated() {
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
            
            // Animated end dot
            if let lastTick = visibleTicks.last, visibleTicks.count > 0 {
                let lastX = CGFloat(visibleTicks.count - 1) * stepX
                let lastY = (height / 2) - (lastTick * scaleFactor)
                
                ZStack {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 16, height: 16)
                        .blur(radius: 8)
                        .opacity(0.6)
                    
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: accentColor.opacity(0.9), radius: 6)
                }
                .position(x: lastX, y: lastY)
                .frame(width: width, height: height)
            }
        }
        .frame(width: width, height: height)
        .drawingGroup()
    }
    
    // MARK: - Animated Markers (appear as chart reaches them)
    private func animatedMarkersView(width: CGFloat, height: CGFloat, progress: CGFloat) -> some View {
        let ticks = tickHistory
        let currentVisibleIndex = Int(CGFloat(ticks.count) * progress)
        
        let pointCount = max(ticks.count, 2)
        let stepX = width / CGFloat(pointCount - 1)
        
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.8
        let availableHeight = maxScale / 2
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return ZStack {
            ForEach(chartMarkers) { marker in
                if marker.tickIndex < ticks.count && marker.tickIndex >= 0 && marker.tickIndex <= currentVisibleIndex {
                    let x = CGFloat(marker.tickIndex) * stepX
                    // Use actual tick value at this index to stay on the chart line
                    let tickValue = ticks[marker.tickIndex]
                    let y = (height / 2) - (tickValue * scaleFactor)
                    
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 22, height: 22)
                        .shadow(color: marker.type.color.opacity(0.6), radius: 4)
                        .position(x: x, y: y - 14)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Story PNL Section
    private var storyPnlSection: some View {
        VStack(spacing: 6) {
            // Label
            Text("REALIZED P&L")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(2)
                .foregroundColor(.white.opacity(0.5))
            
            // Big PNL number
            HStack(spacing: 0) {
                Text(isProfitable ? "+" : "-")
                    .font(.system(size: 18, weight: .black))
                    .foregroundColor(accentColor)
                Text("$")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
                Text(String(format: "%.2f", abs(totalPNL)))
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
            }
            .shadow(color: accentColor.opacity(0.8), radius: 20)
            
            // Percentage
            HStack(spacing: 6) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 14, weight: .bold))
                Text(String(format: "%.1f%%", abs((totalPNL / totalBuyAmount) * 100)))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
            }
            .foregroundColor(accentColor)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(accentColor.opacity(0.15))
            )
        }
        .padding(.vertical, 20)
    }
    
    // MARK: - Story Stats Section
    private var storyStatsSection: some View {
        HStack(spacing: 24) {
            // Duration
            VStack(spacing: 2) {
                Image(systemName: "clock")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.5))
                Text(formatDuration(tradeDuration))
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
            }
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(width: 1, height: 30)
            
            // Entry → Exit
            VStack(spacing: 2) {
                Text("ENTRY → EXIT")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text("\(formatPriceShort(entryPrice)) → \(formatPriceShort(closePrice))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.8))
            }
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(width: 1, height: 30)
            
            // Buys
            VStack(spacing: 2) {
                Image("green-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 14, height: 14)
                Text("\(totalBuys) × $\(String(format: "%.0f", totalBuyAmount))")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.3))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
        .padding(.bottom, 12)
    }
    
    // MARK: - Story Actions Section
    private var storyActionsSection: some View {
        VStack(spacing: 10) {
            // Top row: Home + Share (with popup menu)
            HStack(spacing: 10) {
                // Home button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onHome()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Home")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.1))
                    )
                }
                
                // Share button with popup menu
                Button(action: {
                    HapticManager.shared.buttonPress()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        showShareMenu.toggle()
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Share")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        
                        Image(systemName: showShareMenu ? "chevron.down" : "chevron.up")
                            .font(.system(size: 10, weight: .bold))
                            .rotationEffect(.degrees(showShareMenu ? 180 : 0))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(showShareMenu ? Color.white.opacity(0.2) : Color.white.opacity(0.1))
                    )
                }
            }
            
            // Spin Again button (full width, prominent)
            Button(action: {
                HapticManager.shared.buttonPress()
                onSpinAgain()
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                    Text("Spin Again")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(canSpinAgain ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color.gray.opacity(0.5))
                )
                .shadow(color: canSpinAgain ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4) : .clear, radius: 12, x: 0, y: 4)
            }
            .disabled(!canSpinAgain)
            .opacity(canSpinAgain ? 1.0 : 0.6)
        }
        .padding(.bottom, 8)
        // Share popup menu overlay (floats above everything)
        .overlay(alignment: .topTrailing) {
            if showShareMenu {
                VStack(spacing: 0) {
                    // PNL Image option
                    Button(action: {
                        HapticManager.shared.selectionChanged()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            showShareMenu = false
                        }
                        onShare()
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "photo.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                            Text("PNL Image")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    
                    Divider()
                        .background(Color.white.opacity(0.1))
                    
                    // Clip option
                    Button(action: {
                        HapticManager.shared.selectionChanged()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            showShareMenu = false
                        }
                        downloadRecapClip()
                    }) {
                        HStack(spacing: 10) {
                            if isDownloading {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .tint(.white)
                            } else {
                                Image(systemName: "video.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Color(red: 1.0, green: 0.6, blue: 0.2))
                            }
                            Text(isDownloading ? "Creating..." : "Video Clip")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .disabled(isDownloading)
                }
                .frame(width: 160)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(0.95))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                )
                .shadow(color: Color.black.opacity(0.6), radius: 20, y: 10)
                .offset(x: -10, y: -60)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.8, anchor: .bottomTrailing).combined(with: .opacity),
                    removal: .scale(scale: 0.8, anchor: .bottomTrailing).combined(with: .opacity)
                ))
            }
        }
    }
    
    // MARK: - Short Price Formatter
    private func formatPriceShort(_ price: Double) -> String {
        if price >= 1000 {
            return String(format: "$%.0f", price)
        } else if price >= 1 {
            return String(format: "$%.2f", price)
        } else {
            return String(format: "$%.4f", price)
        }
    }
    
    // MARK: - Load Profile Image
    private func loadProfileImage() {
        guard let urlString = profileImageUrl,
              let url = URL(string: urlString) else { return }
        
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                await MainActor.run {
                    profileImage = UIImage(data: data)
                }
            } catch {
                print("Failed to load profile image: \(error)")
            }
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
            showButtons = true
        }
    }
    
    // MARK: - Combined PNL + Chart Card
    private var combinedPnlChartCard: some View {
        VStack(spacing: 0) {
            // Top section: PNL Display
            VStack(spacing: 4) {
                // Duration on top right
                HStack {
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                        
                        Text(formatDuration(tradeDuration))
                            .font(.system(size: 16, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                    }
                }
                
                // PNL centered
                VStack(alignment: .center, spacing: 4) {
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
                            .foregroundColor(accentColor)
                        Text(String(format: "%.2f", abs(totalPNL)))
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .foregroundColor(accentColor)
                    }
                    .shadow(color: accentColor.opacity(0.6), radius: 12)
                    
                    HStack(spacing: 4) {
                        Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 11, weight: .bold))
                        Text(String(format: "%.1f%%", abs((totalPNL / totalBuyAmount) * 100)))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(accentColor)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
                .padding(.horizontal, 16)
            
            // Bottom section: Chart with entry/exit prices
            chartWithPricesSection
                .frame(height: 160)
        }
        .background(glassBackground(color: accentColor))
    }
    
    // MARK: - Chart Section (prices shown in footer below)
    private var chartWithPricesSection: some View {
        GeometryReader { geometry in
            let width = geometry.size.width - 32
            let height = geometry.size.height - 16
            
            ZStack(alignment: .topLeading) {
                // Grid
                staticGridView(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Entry line (dashed baseline)
                entryLineWithPrice(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Static chart line
                staticChartLine(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Static markers (buy/sell)
                staticMarkersView(width: width, height: height)
                    .offset(x: 16, y: 8)
            }
        }
    }
    
    // MARK: - Entry Line (dashed baseline)
    private func entryLineWithPrice(width: CGFloat, height: CGFloat) -> some View {
        // Dashed entry line only (price shown in footer below)
        Path { path in
            path.move(to: CGPoint(x: 0, y: height / 2))
            path.addLine(to: CGPoint(x: width, y: height / 2))
        }
        .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        .frame(width: width, height: height)
    }
    
    // MARK: - Exit Price Label
    private func exitPriceLabel(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        let pointCount = max(ticks.count, 2)
        let stepX = width / CGFloat(pointCount - 1)
        
        // Calculate Y position for exit based on final tick
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.8
        let availableHeight = maxScale / 2
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        let lastTick = ticks.last ?? 0
        let lastX = CGFloat(ticks.count - 1) * stepX
        let lastY = (height / 2) - (lastTick * scaleFactor)
        
        return ZStack {
            // Exit price label near end
            Text(formatPrice(closePrice))
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(accentColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.5))
                        .overlay(
                            Capsule()
                                .stroke(accentColor.opacity(0.3), lineWidth: 1)
                        )
                )
                .position(x: min(lastX, width - 35), y: lastY - 16)
                .frame(width: width, height: height)
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Activity Card (Buys/Sells only)
    private var activityCard: some View {
        HStack(spacing: 0) {
            // Buys section
            HStack(spacing: 10) {
                Image("green-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16, height: 16)
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("BUYS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                    
                    HStack(spacing: 4) {
                        Text("\(totalBuys)")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        
                        Text("$\(String(format: "%.0f", totalBuyAmount))")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1, height: 40)
            
            // Sells section
            HStack(spacing: 10) {
                Image("red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16, height: 16)
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("SELLS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                    
                    HStack(spacing: 4) {
                        Text("\(totalSells)")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        
                        Text("$\(String(format: "%.0f", totalSellAmount))")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Chart Recap Card with PNL Overlay (kept for reference/video generation)
    private var chartRecapCard: some View {
        ZStack {
            // Static Chart Background - match live chart proportions
            staticChartRecapView
                .frame(height: 220)
                .clipped()
            
            // PNL Overlay centered in the middle of the chart
            VStack(spacing: 0) {
                // Duration on top right
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.6))
                            
                            Text(formatDuration(tradeDuration))
                                .font(.system(size: 16, weight: .black, design: .monospaced))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                }
                
                Spacer()
                
                // PNL centered in the middle
                VStack(alignment: .center, spacing: 6) {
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
                            .foregroundColor(accentColor)
                        Text(String(format: "%.2f", abs(totalPNL)))
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .foregroundColor(accentColor)
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 11, weight: .bold))
                        Text(String(format: "%.1f%%", abs((totalPNL / totalBuyAmount) * 100)))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(accentColor)
                }
                
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.3))
                    .blur(radius: 8)
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .background(glassBackground(color: accentColor))
    }
    
    // MARK: - Static Chart Recap View (rendered as image, no animation)
    private var staticChartRecapView: some View {
        GeometryReader { geometry in
            // Match the live chart's padding approach exactly
            let width = geometry.size.width - 32
            let height = geometry.size.height - 16
            
            ZStack(alignment: .topLeading) {
                // Dark background
                Rectangle()
                    .fill(Color.black.opacity(0.4))
                
                // Grid - offset individually like live chart
                staticGridView(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Entry line
                staticEntryLine(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Static chart line (full chart, no animation)
                staticChartLine(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Static markers
                staticMarkersView(width: width, height: height)
                    .offset(x: 16, y: 8)
            }
        }
    }
    
    // MARK: - Static Chart Components
    private func staticGridView(width: CGFloat, height: CGFloat) -> some View {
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
    
    private func staticEntryLine(width: CGFloat, height: CGFloat) -> some View {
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
        .frame(width: width, height: height)
    }
    
    private func staticChartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        
        // Use minimum padding like old working version
        let pointCount = max(ticks.count, 30)
        let stepX = width / CGFloat(max(pointCount - 1, 1))
        
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.75
        let availableHeight = maxScale / 2
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        // Build all points with Y clamping
        var points: [CGPoint] = []
        for (index, tick) in ticks.enumerated() {
            let x = CGFloat(index) * stepX
            let yOffset = tick * scaleFactor
            let y = (height / 2) - yOffset
            // Clamp Y to prevent overflow (keep within chart bounds with padding)
            let clampedY = max(12, min(height - 12, y))
            points.append(CGPoint(x: x, y: clampedY))
        }
        
        guard points.count > 1 else { return AnyView(EmptyView()) }
        
        return AnyView(
            ZStack {
                // Gradient fill
                Path { path in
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
                            accentColor.opacity(0.35),
                            accentColor.opacity(0.1),
                            accentColor.opacity(0)
                        ],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                .frame(width: width, height: height)
                
                // Smooth line with Catmull-Rom spline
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
                        colors: [accentColor.opacity(0.5), accentColor],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.6), radius: 6)
                .frame(width: width, height: height)
                
                // End dot - matches live chart focused dot
                if let lastTick = ticks.last {
                    let lastX = CGFloat(ticks.count - 1) * stepX
                    let lastY = (height / 2) - (lastTick * scaleFactor)
                    
                    ZStack {
                        // Outer glow
                        Circle()
                            .fill(accentColor)
                            .frame(width: 20, height: 20)
                            .blur(radius: 10)
                            .opacity(0.5)
                        
                        // Mid glow
                        Circle()
                            .fill(accentColor)
                            .frame(width: 14, height: 14)
                            .blur(radius: 6)
                            .opacity(0.7)
                        
                        // Main dot
                        Circle()
                            .fill(accentColor)
                            .frame(width: 10, height: 10)
                            .shadow(color: accentColor.opacity(0.9), radius: 8)
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                            )
                        
                        // Inner highlight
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
                    .position(x: lastX, y: lastY)
                    .frame(width: width, height: height)
                }
            }
            .frame(width: width, height: height)
            .drawingGroup()
        )
    }
    
    private func staticMarkersView(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        
        // Must match staticChartLine's scaling exactly
        let pointCount = max(ticks.count, 30)
        let stepX = width / CGFloat(max(pointCount - 1, 1))
        
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.75
        let availableHeight = maxScale / 2
        
        // Calculate scale factor to match the chart line exactly
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return ZStack {
            ForEach(chartMarkers) { marker in
                if marker.tickIndex < ticks.count && marker.tickIndex >= 0 {
                    let x = CGFloat(marker.tickIndex) * stepX
                    // Use tick value at marker index for accurate Y positioning
                    let tickValue = ticks[marker.tickIndex]
                    let yOffset = tickValue * scaleFactor
                    let y = (height / 2) - yOffset
                    // Clamp Y to match chart line clamping
                    let clampedY = max(12, min(height - 12, y))
                    
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 24, height: 24)
                        .shadow(color: marker.type.color.opacity(0.6), radius: 4)
                        .position(x: x, y: clampedY - 16) // Position above the chart line
                }
            }
        }
        .frame(width: width, height: height)
    }
    
    // MARK: - Grid View (for static chart - no longer used but kept for reference)
    private func gridView(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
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
            let chartPadding: CGFloat = 14
            Path { path in
                path.move(to: CGPoint(x: chartPadding, y: height / 2))
                path.addLine(to: CGPoint(x: width - chartPadding, y: height / 2))
            }
            .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(width: width, height: height)
            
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
    
    
    // MARK: - Activity Card (Buys/Sells)
    private var activityDurationCard: some View {
        HStack(spacing: 0) {
            // Buys section
            HStack(spacing: 12) {
                Image("green-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("BUYS")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                    
                    Text("\(totalBuys)")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("$\(String(format: "%.0f", totalBuyAmount))")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                }
            }
            .frame(maxWidth: .infinity)
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1, height: 50)
            
            // Sells section
            HStack(spacing: 12) {
                Image("red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("SELLS")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                    
                    Text("\(totalSells)")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("$\(String(format: "%.0f", totalSellAmount))")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Action Buttons
    private var actionButtons: some View {
        VStack(spacing: 12) {
            // Top row: Home and Share (with popup menu)
            HStack(spacing: 12) {
                // Home Button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    onHome()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Home")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.white.opacity(0.12))
                            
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
                
                // Share Button with popup menu
                Button(action: {
                    HapticManager.shared.buttonPress()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        showShareMenu.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Share")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        
                        Image(systemName: showShareMenu ? "chevron.down" : "chevron.up")
                            .font(.system(size: 10, weight: .bold))
                            .rotationEffect(.degrees(showShareMenu ? 180 : 0))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(showShareMenu ? Color.white.opacity(0.2) : Color.white.opacity(0.12))
                            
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
            }
            
            // Bottom row: Spin Again (full width)
            Button(action: {
                HapticManager.shared.buttonPress()
                onSpinAgain()
            }) {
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
                            .fill(canSpinAgain ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color.gray.opacity(0.5))
                        
                        if canSpinAgain {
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
                    }
                )
                .shadow(color: canSpinAgain ? Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4) : .clear, radius: 12, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
            }
            .disabled(!canSpinAgain)
            .opacity(canSpinAgain ? 1.0 : 0.6)
        }
        .padding(.top, 4)
        // Share popup menu overlay (floats above everything)
        .overlay(alignment: .topTrailing) {
            if showShareMenu {
                VStack(spacing: 0) {
                    // PNL Image option
                    Button(action: {
                        HapticManager.shared.selectionChanged()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            showShareMenu = false
                        }
                        onShare()
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: "photo.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                            Text("PNL Image")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    
                    Divider()
                        .background(Color.white.opacity(0.1))
                    
                    // Clip option
                    Button(action: {
                        HapticManager.shared.selectionChanged()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            showShareMenu = false
                        }
                        downloadRecapClip()
                    }) {
                        HStack(spacing: 10) {
                            if isDownloading {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .tint(.white)
                            } else {
                                Image(systemName: "video.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Color(red: 1.0, green: 0.6, blue: 0.2))
                            }
                            Text(isDownloading ? "Creating..." : "Video Clip")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .disabled(isDownloading)
                }
                .frame(width: 160)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(0.95))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                )
                .shadow(color: Color.black.opacity(0.6), radius: 20, y: 10)
                .offset(x: -10, y: -60)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.8, anchor: .bottomTrailing).combined(with: .opacity),
                    removal: .scale(scale: 0.8, anchor: .bottomTrailing).combined(with: .opacity)
                ))
            }
        }
    }
    
    // MARK: - Download Recap Clip (Video) - Uses HypeClipGenerator for streetwear drop style
    private func downloadRecapClip() {
        isDownloading = true
        
        Task { @MainActor in
            // Use HypeClipGenerator for hypebeast/streetwear drop style
            guard let videoURL = await HypeClipGenerator.generateClip(
                trade: trade,
                tickHistory: tickHistory,
                entryPrice: entryPrice,
                exitPrice: closePrice,
                tradeDuration: closeTime.timeIntervalSince(trade.timestamp),
                totalPnl: totalPNL,
                totalBuyAmount: totalBuyAmount,
                username: username.isEmpty ? "Trader" : username,
                profileImage: profileImage
            ) else {
                print("❌ Failed to generate hype clip")
                isDownloading = false
                return
            }
            
            print("✅ Hype clip generated successfully")
            
            // Request photo library authorization
            let authStatus = await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    continuation.resume(returning: status)
                }
            }
            
            guard authStatus == .authorized || authStatus == .limited else {
                print("❌ Photo library authorization denied: \(authStatus.rawValue)")
                isDownloading = false
                return
            }
            
            // Save video to Photos
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: videoURL)
                }
                
                // Clean up temp file
                try? FileManager.default.removeItem(at: videoURL)
                
                print("✅ Video saved to photo library successfully")
                HapticManager.shared.tradeComplete()
                
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                    showDownloadSuccess = true
                }
                
                // Hide success message after delay
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    withAnimation(.easeOut(duration: 0.3)) {
                        showDownloadSuccess = false
                    }
                }
            } catch {
                print("❌ Failed to save video to photo library: \(error.localizedDescription)")
                // Clean up temp file on error
                try? FileManager.default.removeItem(at: videoURL)
            }
            
            isDownloading = false
        }
    }
    
    // MARK: - Generate Clip Video (TikTok Native 9:16 Vertical Format)
    @MainActor
    private func generateClipVideo() async -> URL? {
        let size = CGSize(width: 1080, height: 1920) // TikTok/Reels 9:16 vertical format
        let fps: Int32 = 60 // 60fps for buttery smooth animation
        let duration: Double = 5.0 // 5 second video for dramatic reveals
        let totalFrames = Int(duration * Double(fps))
        
        // Create temporary file URL
        let tempDir = FileManager.default.temporaryDirectory
        let videoURL = tempDir.appendingPathComponent("trade_recap_\(UUID().uuidString).mp4")
        
        // Setup video writer
        guard let videoWriter = try? AVAssetWriter(outputURL: videoURL, fileType: .mp4) else {
            print("❌ Failed to create video writer")
            return nil
        }
        
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size.width,
            AVVideoHeightKey: size.height
        ]
        
        let videoWriterInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoWriterInput.expectsMediaDataInRealTime = false
        
        let sourcePixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: size.width,
            kCVPixelBufferHeightKey as String: size.height
        ]
        
        let pixelBufferAdaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoWriterInput,
            sourcePixelBufferAttributes: sourcePixelBufferAttributes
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
        
        // Render frames
        var frameCount: Int64 = 0
        
        for frame in 0..<totalFrames {
            let progress = CGFloat(frame) / CGFloat(totalFrames - 1)
            let presentationTime = CMTime(value: frameCount, timescale: fps)
            
            // Create TikTok Native vertical clip view with current progress
            let animatedClipView = TikTokClipView(
                trade: trade,
                totalPNL: totalPNL,
                finalPNL: finalPNL,
                realizedPNL: realizedPNL,
                entryPrice: entryPrice,
                closePrice: closePrice,
                closeTime: closeTime,
                betAmount: totalBuyAmount,
                totalBuys: totalBuys,
                totalBuyAmount: totalBuyAmount,
                totalSells: totalSells,
                totalSellAmount: totalSellAmount,
                tradeDuration: tradeDuration,
                username: username,
                referralLink: referralLink,
                profileImage: profileImage,
                tickHistory: tickHistory,
                chartMarkers: chartMarkers,
                animationProgress: progress
            )
            
            // Render frame using ImageRenderer (iOS 16+)
            var frameImage: UIImage?
            if #available(iOS 16.0, *) {
                let renderer = ImageRenderer(content: animatedClipView)
                renderer.scale = 1.0
                frameImage = renderer.uiImage
            } else {
                // Fallback for iOS 15
                let controller = UIHostingController(rootView: animatedClipView)
                controller.view.frame = CGRect(origin: .zero, size: size)
                controller.view.backgroundColor = .black
                
                guard let window = UIApplication.shared.connectedScenes
                    .compactMap({ $0 as? UIWindowScene })
                    .flatMap({ $0.windows })
                    .first(where: { $0.isKeyWindow }) else {
                    continue
                }
                
                window.addSubview(controller.view)
                controller.view.setNeedsLayout()
                controller.view.layoutIfNeeded()
                
                try? await Task.sleep(for: .milliseconds(50))
                
                let renderer = UIGraphicsImageRenderer(size: size)
                frameImage = renderer.image { context in
                    controller.view.layer.render(in: context.cgContext)
                }
                
                controller.view.removeFromSuperview()
            }
            
            guard let image = frameImage,
                  let pixelBufferPool = pixelBufferAdaptor.pixelBufferPool else {
                continue
            }
            
            // Convert UIImage to CVPixelBuffer
            var pixelBuffer: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pixelBufferPool, &pixelBuffer)
            
            guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
                continue
            }
            
            CVPixelBufferLockBaseAddress(buffer, [])
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            
            let context = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer),
                width: Int(size.width),
                height: Int(size.height),
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
            )
            
            if let context = context, let cgImage = image.cgImage {
                context.draw(cgImage, in: CGRect(origin: .zero, size: size))
            }
            
            // Append frame
            while !videoWriterInput.isReadyForMoreMediaData {
                try? await Task.sleep(for: .milliseconds(10))
            }
            
            pixelBufferAdaptor.append(buffer, withPresentationTime: presentationTime)
            frameCount += 1
        }
        
        // Finish writing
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
        
        return videoURL
    }
    
    // MARK: - Backgrounds
    private func glassBackground(color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(color)
                .blur(radius: 24)
                .opacity(0.25)
            
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.5))
            
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.3)
            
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
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.4))
            
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.2)
            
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
}
