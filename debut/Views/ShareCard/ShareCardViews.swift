import SwiftUI
import UIKit
import Photos

// MARK: - Share Card Renderer
struct ShareCardRenderer {
    static func generateShareImage(
        trade: MysteryTrade,
        totalPNL: Double,
        finalPNL: Double,
        realizedPNL: Double,
        entryPrice: Double,
        closePrice: Double,
        closeTime: Date,
        betAmount: Double,
        totalBuys: Int,
        totalBuyAmount: Double,
        totalSells: Int,
        totalSellAmount: Double,
        tradeDuration: TimeInterval,
        profile: UserProfile?,
        tickHistory: [CGFloat],
        chartMarkers: [ChartMarker]
    ) async -> UIImage? {
        let profileImage = await loadProfileImage(urlString: profile?.profileImageUrl)
        
        let view = ShareTradeCard(
            trade: trade,
            totalPNL: totalPNL,
            finalPNL: finalPNL,
            realizedPNL: realizedPNL,
            entryPrice: entryPrice,
            closePrice: closePrice,
            closeTime: closeTime,
            betAmount: betAmount,
            totalBuys: totalBuys,
            totalBuyAmount: totalBuyAmount,
            totalSells: totalSells,
            totalSellAmount: totalSellAmount,
            tradeDuration: tradeDuration,
            profile: profile,
            profileImage: profileImage,
            tickHistory: tickHistory,
            chartMarkers: chartMarkers
        )
        
        return await render(view: view, size: CGSize(width: 1200, height: 1200))
    }
    
    @MainActor
    static func render<V: View>(view: V, size: CGSize) async -> UIImage? {
        let controller = UIHostingController(rootView: view)
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.backgroundColor = .black
        
        // Use ImageRenderer for iOS 16+
        if #available(iOS 16.0, *) {
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3.0 // Use fixed scale for consistency
            return renderer.uiImage
        }
        
        // Fallback for older iOS
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            controller.view.layer.render(in: context.cgContext)
        }
        
        return image
    }
    
    static func loadProfileImage(urlString: String?) async -> UIImage? {
        guard let urlString = urlString, let url = URL(string: urlString) else { return nil }
        
        // Use ImageCache for efficiency
        return await ImageCache.shared.image(for: url)
    }
    
    // MARK: - Formatting Helpers
    static func formatPrice(_ price: Double) -> String {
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
    
    static func formatCurrency(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        return "\(sign)$\(String(format: "%.2f", abs(value)))"
    }
    
    static func formatPercent(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        return "\(sign)\(String(format: "%.1f", abs(value)))%"
    }
    
    static func formatDuration(_ duration: TimeInterval) -> String {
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

// MARK: - Share Trade Card View
struct ShareTradeCard: View {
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
    let profile: UserProfile?
    let profileImage: UIImage?
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    
    private var isProfit: Bool { totalPNL >= 0 }
    private var accent: Color { isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    private var percent: Double { (totalPNL / betAmount) * 100 }
    private var username: String {
        if let name = profile?.username, !name.isEmpty { return name }
        if let wallet = profile?.walletAddress {
            return String(wallet.prefix(6)) + "..." + String(wallet.suffix(4))
        }
        return "Hit Trader"
    }
    
    private var referralLink: String {
        if let name = profile?.username, !name.isEmpty {
            return "hit.one/\(name.lowercased())"
        }
        if let wallet = profile?.walletAddress {
            return "hit.one/\(String(wallet.prefix(6)).lowercased())"
        }
        return "hit.one"
    }
    
    var body: some View {
        ZStack {
            Image("pnlbg")
                .resizable()
                .scaledToFill()
                .frame(width: 1200, height: 1200)
                .clipped()
            
            LinearGradient(
                colors: [
                    Color.black.opacity(0.7),
                    Color.black.opacity(0.4),
                    Color.black.opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            
            RadialGradient(
                colors: [accent.opacity(0.15), Color.clear],
                center: .center,
                startRadius: 100,
                endRadius: 600
            )
            
            VStack(spacing: 0) {
                headerSection
                    .padding(.top, 40)
                    .padding(.horizontal, 48)
                
                Spacer()
                
                pnlSection
                    .padding(.horizontal, 48)
                
                Spacer()
                
                chartSection
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                tradeChips
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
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
            Image("logo1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 80)
            
            Spacer()
            
            HStack(spacing: 16) {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(username)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("Entry: \(ShareCardRenderer.formatPrice(entryPrice)) → Close: \(ShareCardRenderer.formatPrice(closePrice))")
                        .font(.system(size: 14, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                }
                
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
                            Text(String(username.prefix(1)).uppercased())
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        )
                        .overlay(Circle().stroke(accent.opacity(0.5), lineWidth: 2))
                }
            }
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
            
            Text(ShareCardRenderer.formatCurrency(totalPNL))
                .font(.system(size: 140, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: accent.opacity(0.8), radius: 30, x: 0, y: 10)
                .shadow(color: accent.opacity(0.5), radius: 60, x: 0, y: 20)
            
            HStack(spacing: 12) {
                Image(systemName: isProfit ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(accent)
                
                Text(ShareCardRenderer.formatPercent(percent))
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundColor(accent)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .background(
                Capsule()
                    .fill(accent.opacity(0.15))
                    .overlay(Capsule().stroke(accent.opacity(0.4), lineWidth: 2))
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
                    shareChartGrid(width: width, height: height)
                    shareEntryLine(width: width, height: height)
                    if tickHistory.count > 1 {
                        shareChartLine(width: width, height: height)
                    }
                    shareMarkers(width: width, height: height)
                }
                .offset(x: 24, y: 24)
            }
        }
        .frame(height: 280)
    }
    
    private func shareChartGrid(width: CGFloat, height: CGFloat) -> some View {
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
    
    private func shareEntryLine(width: CGFloat, height: CGFloat) -> some View {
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
    
    private func shareChartLine(width: CGFloat, height: CGFloat) -> some View {
        let ticks = tickHistory
        let pointCount = max(ticks.count, 30)
        let stepX = width / CGFloat(pointCount - 1)
        
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.75
        let availableHeight = maxScale / 2
        
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        return ZStack {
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
                path.addLine(to: CGPoint(x: 0, y: height / 2))
                path.closeSubpath()
            }
            .fill(
                LinearGradient(
                    colors: [accent.opacity(0.4), accent.opacity(0.1), accent.opacity(0)],
                    startPoint: isProfit ? .top : .bottom,
                    endPoint: isProfit ? .bottom : .top
                )
            )
            .frame(width: width, height: height)
            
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
                LinearGradient(colors: [accent.opacity(0.5), accent], startPoint: .leading, endPoint: .trailing),
                style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: accent.opacity(0.6), radius: 8)
            .frame(width: width, height: height)
            
            if let lastTick = ticks.last {
                let x = CGFloat(ticks.count - 1) * stepX
                let y = (height / 2) - (lastTick * scaleFactor)
                
                Circle()
                    .fill(accent)
                    .frame(width: 16, height: 16)
                    .shadow(color: accent.opacity(0.8), radius: 10)
                    .position(x: x, y: y)
                    .frame(width: width, height: height)
            }
        }
    }
    
    private func shareMarkers(width: CGFloat, height: CGFloat) -> some View {
        let pointCount = max(tickHistory.count, 30)
        let stepX = width / CGFloat(pointCount - 1)
        
        let ticks = tickHistory
        let minTick = ticks.min() ?? 0
        let maxTick = ticks.max() ?? 0
        let maxScale = height * 0.75
        let availableHeight = maxScale / 2
        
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
            ShareChip(title: trade.asset, icon: "bitcoinsign.circle.fill", color: Color.orange)
            ShareChip(title: trade.displayLeverage, icon: "flame.fill", color: Color.yellow)
            ShareChip(title: trade.direction, icon: trade.direction == "LONG" ? "arrow.up.right" : "arrow.down.right", color: accent)
            ShareChip(title: ShareCardRenderer.formatDuration(tradeDuration), icon: "clock.fill", color: Color.white.opacity(0.7))
        }
    }
    
    // MARK: - Footer
    private var footerSection: some View {
        HStack {
            Spacer()
            Text(referralLink)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.white.opacity(0.8))
            Spacer()
        }
    }
}

// MARK: - Share Chip Component
struct ShareChip: View {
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
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.12), lineWidth: 1))
        )
    }
}

