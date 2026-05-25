import SwiftUI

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
    
    private var visibleSections: [HLAssetSection] {
        catalog.sections(matching: searchText)
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if catalog.isLoaded {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 20, pinnedViews: [.sectionHeaders]) {
                            AssetPickerHintBanner()
                                .padding(.top, 4)
                            
                            ForEach(visibleSections) { section in
                                Section {
                                    LazyVGrid(
                                        columns: [GridItem(.adaptive(minimum: 104), spacing: 10)],
                                        spacing: 10
                                    ) {
                                        ForEach(section.assets) { asset in
                                            AssetPickerItem(
                                                asset: asset,
                                                isSelected: selectedAsset == asset.hlName,
                                                onSelect: {
                                                    selectedAsset = asset.hlName
                                                    HapticManager.shared.lightTap()
                                                    dismiss()
                                                },
                                                onPreviewChart: {
                                                    chartPreviewAsset = asset
                                                }
                                            )
                                        }
                                    }
                                } header: {
                                    AssetSectionHeader(title: section.category.rawValue)
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 24)
                    }
                } else {
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(.white)
                        Text("Loading markets…")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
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
    
    var body: some View {
        VStack(spacing: 4) {
            Text(asset.displayName)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
            if let price {
                Text(TradeFormatters.formatMarkPrice(price))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.2), value: price)
            } else {
                Text("—")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.35))
            }
            
            if let dayChange {
                Text(TradeFormatters.formatPercent(dayChange))
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(dayChange >= 0 ? AppTheme.profitGreen : AppTheme.lossRed)
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.2), value: dayChange)
            } else {
                Text(" ")
                    .font(.system(size: 10))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 88)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? AppTheme.assetAccent.opacity(0.3) : Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isSelected ? AppTheme.assetAccent : Color.white.opacity(0.08), lineWidth: isSelected ? 2 : 1)
                )
        )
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
