import SwiftUI

// MARK: - Sparkline Candle Cache

@MainActor
final class SparklineCandleCache {
    static let shared = SparklineCandleCache()
    
    private var cache: [String: [Double]] = [:]
    private var loadingAssets: Set<String> = []
    
    private init() {}
    
    func getCloses(for hlName: String) -> [Double]? {
        cache[hlName]
    }
    
    func isLoading(_ hlName: String) -> Bool {
        loadingAssets.contains(hlName)
    }
    
    func loadIfNeeded(_ hlName: String) async {
        guard cache[hlName] == nil, !loadingAssets.contains(hlName) else { return }
        
        loadingAssets.insert(hlName)
        defer { loadingAssets.remove(hlName) }
        
        do {
            let candles = try await HyperliquidClient.shared.fetchCandles(
                coin: hlName,
                interval: "15m",
                lookbackDays: 1
            )
            let closes = candles.sorted { $0.t < $1.t }.map(\.closePrice)
            if closes.count >= 2 {
                cache[hlName] = closes
            }
        } catch {
            print("⚠️ Sparkline fetch failed for \(hlName): \(error.localizedDescription)")
        }
    }
}

// MARK: - Asset Sparkline

struct AssetSparkline: View {
    let hlName: String
    let isPositive: Bool
    
    @State private var closes: [Double] = []
    
    private var lineColor: Color {
        isPositive ? AppTheme.profitGreen : AppTheme.lossRed
    }
    
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            
            if closes.count >= 2 {
                let minPrice = closes.min() ?? 0
                let maxPrice = closes.max() ?? 1
                let range = max(maxPrice - minPrice, maxPrice * 0.002)
                let stepX = width / CGFloat(closes.count - 1)
                
                let points: [CGPoint] = closes.enumerated().map { index, price in
                    let x = CGFloat(index) * stepX
                    let normalized = (price - minPrice) / range
                    let y = height - (CGFloat(normalized) * height * 0.85) - height * 0.075
                    return CGPoint(x: x, y: y)
                }
                
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first)
                    for point in points.dropFirst() {
                        path.addLine(to: point)
                    }
                }
                .stroke(
                    LinearGradient(
                        colors: [lineColor.opacity(0.4), lineColor],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                )
            } else {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(0.1))
            }
        }
        .onAppear {
            let cache = SparklineCandleCache.shared
            if let cached = cache.getCloses(for: hlName) {
                closes = cached
            } else {
                Task {
                    await cache.loadIfNeeded(hlName)
                    if let cached = cache.getCloses(for: hlName) {
                        withAnimation(.easeIn(duration: 0.2)) {
                            closes = cached
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Interactive Slot Container Wrapper

struct InteractiveSlotContainer: View {
    let title: String
    let displayValue: String?
    let selectedValue: String
    let isLocked: Bool
    let isRevealed: Bool
    let isSpinning: Bool
    let accentColor: Color
    var showLockBadge: Bool = false
    var pullSpinSpeed: CGFloat = 0
    var allowSelection: Bool = false
    var onTap: () -> Void = {}
    
    @State private var pressScale: CGFloat = 1.0
    
    var body: some View {
        ModernSlotContainer(
            title: title,
            value: displayValue,
            isLocked: isLocked,
            isRevealed: isRevealed,
            isSpinning: isSpinning,
            accentColor: accentColor,
            showLockBadge: showLockBadge,
            pullSpinSpeed: pullSpinSpeed,
            idleValue: selectedValue,
            isSelectable: allowSelection
        )
        .scaleEffect(pressScale)
        .overlay {
            if allowSelection {
                VStack {
                    Spacer()
                    HStack(spacing: 3) {
                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: 10, weight: .semibold))
                        Text("TAP")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .foregroundColor(accentColor)
                    .padding(.bottom, 4)
                }
            }
        }
        .onTapGesture {
            if allowSelection {
                withAnimation(.spring(response: 0.15, dampingFraction: 0.5)) {
                    pressScale = 0.96
                }
                withAnimation(.spring(response: 0.2, dampingFraction: 0.6).delay(0.08)) {
                    pressScale = 1.0
                }
                HapticManager.shared.lightTap()
                onTap()
            }
        }
    }
}

// MARK: - Asset Picker Sheet

struct AssetPickerSheet: View {
    @Binding var selectedAsset: String
    @Environment(\.dismiss) private var dismiss
    
    @ObservedObject private var priceFeed = PriceFeedManager.shared
    @ObservedObject private var catalog = HyperliquidAssetCatalog.shared
    @State private var searchText = ""
    @State private var chartPreviewAsset: HLTradeableAsset?
    @State private var expandedSections: Set<HLAssetCategory> = []
    
    private let collapsedLimit = 6
    
    private var visibleSections: [HLAssetSection] {
        catalog.sections(matching: searchText)
    }
    
    private func visibleAssets(for section: HLAssetSection) -> [HLTradeableAsset] {
        if expandedSections.contains(section.category) || section.assets.count <= collapsedLimit {
            return section.assets
        }
        return Array(section.assets.prefix(collapsedLimit))
    }
    
    private func shouldShowSeeAll(for section: HLAssetSection) -> Bool {
        section.assets.count > collapsedLimit && !expandedSections.contains(section.category)
    }
    
    var body: some View {
        NavigationStack {
            mainContent
            .background(Color.black.opacity(0.95))
            .searchable(text: $searchText, prompt: "Search assets")
            .navigationTitle("Select Asset")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .sheet(item: $chartPreviewAsset) { asset in
            AssetChartPreviewSheet(asset: asset)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            priceFeed.ensureConnected()
            Task {
                await catalog.loadIfNeeded()
                await priceFeed.refreshMarketData()
            }
        }
    }
    
    @ViewBuilder
    private var mainContent: some View {
        if catalog.isLoaded {
            loadedContent
        } else {
            loadingContent
        }
    }
    
    private var loadingContent: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(.white)
            Text("Loading markets…")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var loadedContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20, pinnedViews: [.sectionHeaders]) {
                AssetPickerHintBanner()
                    .padding(.top, 4)
                
                ForEach(visibleSections) { section in
                    sectionContent(for: section)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
    }
    
    @ViewBuilder
    private func sectionContent(for section: HLAssetSection) -> some View {
        Section {
            assetGrid(for: section)
            seeAllButton(for: section)
        } header: {
            AssetSectionHeader(title: section.category.rawValue)
        }
    }
    
    private func assetGrid(for section: HLAssetSection) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 104), spacing: 10)],
            spacing: 10
        ) {
            ForEach(visibleAssets(for: section)) { asset in
                assetItem(for: asset)
            }
        }
    }
    
    private func assetItem(for asset: HLTradeableAsset) -> some View {
        AssetPickerItem(
            asset: asset,
            isSelected: selectedAsset == asset.hlName,
            onSelect: {
                selectedAsset = asset.hlName
                catalog.markAsRecent(asset.hlName)
                HapticManager.shared.lightTap()
                dismiss()
            },
            onPreviewChart: {
                chartPreviewAsset = asset
            }
        )
    }
    
    @ViewBuilder
    private func seeAllButton(for section: HLAssetSection) -> some View {
        if shouldShowSeeAll(for: section) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    _ = expandedSections.insert(section.category)
                }
            } label: {
                seeAllLabel(count: section.assets.count)
            }
            .buttonStyle(.plain)
        }
    }
    
    private func seeAllLabel(count: Int) -> some View {
        HStack {
            Text("See all \(count)")
                .font(.system(size: 13, weight: .semibold))
            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundColor(.white.opacity(0.6))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.06))
        )
    }
}

private struct AssetPickerHintBanner: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.tap.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(AppTheme.assetAccent)
            
            Text("Tap to select")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.85))
            
            Text("·")
                .foregroundColor(.white.opacity(0.35))
            
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(AppTheme.profitGreen.opacity(0.9))
            
            Text("Hold for chart")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }
}

private struct AssetSectionHeader: View {
    let title: String
    
    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white.opacity(0.45))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
            .padding(.bottom, 4)
    }
}

struct AssetPickerItem: View {
    let asset: HLTradeableAsset
    let isSelected: Bool
    let onSelect: () -> Void
    let onPreviewChart: () -> Void
    
    @ObservedObject private var priceFeed = PriceFeedManager.shared
    
    private var price: Double? {
        let value = priceFeed.getPrice(for: asset.hlName)
        return value > 0 ? value : nil
    }
    
    private var dayChange: Double? {
        priceFeed.dayChange(for: asset.hlName)
    }
    
    private var isGainer: Bool {
        (dayChange ?? asset.dayChangePercent) >= 0
    }
    
    private var glowColor: Color {
        isGainer ? AppTheme.profitGreen : AppTheme.lossRed
    }
    
    var body: some View {
        VStack(spacing: 5) {
            Text(asset.displayName)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
            AssetSparkline(hlName: asset.hlName, isPositive: isGainer)
                .frame(height: 20)
                .padding(.horizontal, 8)
            
            HStack(spacing: 4) {
                if let price {
                    Text(TradeFormatters.formatMarkPrice(price))
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                
                if let dayChange {
                    Text(TradeFormatters.formatPercent(dayChange))
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(isGainer ? AppTheme.profitGreen : AppTheme.lossRed)
                }
            }
            
            if asset.hasHighOI || asset.longsAreDominant || asset.shortsAreDominant {
                HStack(spacing: 3) {
                    if asset.hasHighOI {
                        SignalBadge(text: "High OI", color: .blue)
                    }
                    if asset.longsAreDominant {
                        SignalBadge(text: "Longs", color: AppTheme.profitGreen)
                    } else if asset.shortsAreDominant {
                        SignalBadge(text: "Shorts", color: AppTheme.lossRed)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 112)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(glowColor.opacity(0.08))
                
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? AppTheme.assetAccent.opacity(0.25) : Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? AppTheme.assetAccent : glowColor.opacity(0.25), lineWidth: isSelected ? 2 : 1)
                    )
            }
        )
        .shadow(color: glowColor.opacity(0.15), radius: 8, x: 0, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture {
            onSelect()
        }
        .onLongPressGesture(minimumDuration: 0.45) {
            HapticManager.shared.impact(style: .medium, intensity: 0.85)
            onPreviewChart()
        }
    }
}

private struct SignalBadge: View {
    let text: String
    let color: Color
    
    var body: some View {
        Text(text)
            .font(.system(size: 7, weight: .bold))
            .foregroundColor(color)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(color.opacity(0.2))
            )
    }
}

// MARK: - Asset Chart Preview

struct AssetChartPreviewSheet: View {
    let asset: HLTradeableAsset
    @Environment(\.dismiss) private var dismiss
    
    @ObservedObject private var priceFeed = PriceFeedManager.shared
    @State private var candles: [HLCandle] = []
    @State private var isLoading = true
    @State private var loadError: String?
    
    private var price: Double {
        priceFeed.getPrice(for: asset.hlName)
    }
    
    private var dayChange: Double? {
        priceFeed.dayChange(for: asset.hlName)
    }
    
    private var periodChange: Double? {
        guard let first = candles.first?.openPrice,
              let last = candles.last?.closePrice,
              first > 0 else { return nil }
        return ((last - first) / first) * 100
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text(asset.displayName)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    if price > 0 {
                        Text(TradeFormatters.formatMarkPrice(price))
                            .font(.system(size: 20, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.9))
                            .contentTransition(.numericText())
                    }
                    
                    HStack(spacing: 12) {
                        if let dayChange {
                            changeBadge(label: "24h", value: dayChange)
                        }
                        if let periodChange {
                            changeBadge(label: "7d", value: periodChange)
                        }
                    }
                }
                .padding(.top, 8)
                
                Group {
                    if isLoading {
                        VStack(spacing: 10) {
                            ProgressView().tint(.white)
                            Text("Loading chart…")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.55))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if let loadError {
                        VStack(spacing: 8) {
                            Image(systemName: "chart.line.downtrend.xyaxis")
                                .font(.system(size: 28))
                                .foregroundColor(.white.opacity(0.35))
                            Text(loadError)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.55))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        AssetPriceLineChart(
                            closes: candles.map(\.closePrice),
                            isPositive: (periodChange ?? dayChange ?? 0) >= 0
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, 4)
                    }
                }
                .frame(height: 220)
                .padding(.horizontal)
                
                Text("7-day · 1h candles from Hyperliquid")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.4))
                    .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.96))
            .navigationTitle("Chart")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task {
            await loadCandles()
        }
    }
    
    @ViewBuilder
    private func changeBadge(label: String, value: Double) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.45))
            Text(TradeFormatters.formatPercent(value))
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(value >= 0 ? AppTheme.profitGreen : AppTheme.lossRed)
        }
    }
    
    private func loadCandles() async {
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        
        do {
            let fetched = try await HyperliquidClient.shared.fetchCandles(coin: asset.hlName)
            candles = fetched.sorted { $0.t < $1.t }
            if candles.isEmpty {
                loadError = "No chart data for \(asset.displayName)"
            }
        } catch {
            loadError = "Couldn't load chart"
            print("⚠️ Candle fetch failed for \(asset.hlName): \(error.localizedDescription)")
        }
    }
}

private struct AssetPriceLineChart: View {
    let closes: [Double]
    let isPositive: Bool
    
    private var lineColor: Color {
        isPositive ? AppTheme.profitGreen : AppTheme.lossRed
    }
    
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let minPrice = closes.min() ?? 0
            let maxPrice = closes.max() ?? 1
            let range = max(maxPrice - minPrice, maxPrice * 0.002)
            let stepX = width / CGFloat(max(closes.count - 1, 1))
            
            let points: [CGPoint] = closes.enumerated().map { index, price in
                let x = CGFloat(index) * stepX
                let normalized = (price - minPrice) / range
                let y = height - (CGFloat(normalized) * height * 0.88) - height * 0.06
                return CGPoint(x: x, y: y)
            }
            
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.04))
                
                if points.count > 1 {
                    ChartUtils.catmullRomPath(from: points, tension: 0.25)
                        .stroke(
                            LinearGradient(
                                colors: [lineColor.opacity(0.55), lineColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                        )
                    
                    if let last = points.last {
                        Circle()
                            .fill(lineColor)
                            .frame(width: 8, height: 8)
                            .position(last)
                            .shadow(color: lineColor.opacity(0.5), radius: 6)
                    }
                }
            }
        }
    }
}

// MARK: - Leverage Slider Popover

struct LeverageSliderPopover: View {
    @Binding var selectedLeverage: Int
    let leverageOptions: [Int]
    var maxLeverage: Int?
    var onDismiss: () -> Void = {}
    
    @State private var sliderIndex: Double = 0
    
    private var riskColor: Color {
        if selectedLeverage <= 5 { return .green }
        if selectedLeverage <= 20 { return AppTheme.leverageAccent }
        return AppTheme.assetAccent
    }
    
    private var riskLabel: String {
        if selectedLeverage <= 5 { return "LOW RISK" }
        if selectedLeverage <= 20 { return "MEDIUM RISK" }
        return "HIGH RISK"
    }
    
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("LEVERAGE")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(AppTheme.leverageAccent.opacity(0.9))
                
                Spacer()
                
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.white.opacity(0.35))
                }
                .buttonStyle(.plain)
            }
            
            Text("\(selectedLeverage)x")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.25, dampingFraction: 0.9), value: selectedLeverage)
            
            Text(riskLabel)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(riskColor.opacity(0.95))
            
            if leverageOptions.count > 1 {
                Slider(
                    value: $sliderIndex,
                    in: 0...Double(leverageOptions.count - 1),
                    step: 1
                )
                .tint(AppTheme.leverageAccent)
                .onChange(of: sliderIndex) { _, newValue in
                    let index = min(max(Int(newValue.rounded()), 0), leverageOptions.count - 1)
                    let next = leverageOptions[index]
                    if next != selectedLeverage {
                        selectedLeverage = next
                        HapticManager.shared.selectionChanged()
                    }
                }
            }
            
            HStack {
                Text("\(leverageOptions.first ?? 1)x")
                Spacer()
                if let maxLeverage {
                    Text("\(maxLeverage)x max")
                } else {
                    Text("\(leverageOptions.last ?? selectedLeverage)x max")
                }
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundColor(.white.opacity(0.45))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Color.black.opacity(0.55))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(AppTheme.leverageAccent.opacity(0.35), lineWidth: 1)
                )
        )
        .shadow(color: AppTheme.leverageAccent.opacity(0.2), radius: 20, y: 10)
        .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
        .onAppear {
            syncSliderIndex()
        }
        .onChange(of: selectedLeverage) { _, _ in
            syncSliderIndex()
        }
        .onChange(of: leverageOptions) { _, _ in
            syncSliderIndex()
        }
    }
    
    private func syncSliderIndex() {
        if let index = leverageOptions.firstIndex(of: selectedLeverage) {
            sliderIndex = Double(index)
        } else if let nearest = leverageOptions.last(where: { $0 <= selectedLeverage }) {
            selectedLeverage = nearest
            sliderIndex = Double(leverageOptions.firstIndex(of: nearest) ?? 0)
        } else if let first = leverageOptions.first {
            selectedLeverage = first
            sliderIndex = 0
        }
    }
}
