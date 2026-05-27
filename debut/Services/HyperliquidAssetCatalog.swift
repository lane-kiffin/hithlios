import Foundation
import Combine

// MARK: - Category (Data-Driven)

enum HLAssetCategory: String, CaseIterable, Identifiable, Comparable {
    case hotRightNow = "Hot Right Now"
    case topGainers = "Top Gainers"
    case topLosers = "Top Losers"
    case popular = "Popular"
    case yourRecents = "Your Recents"
    case allAssets = "All Assets"
    
    var id: String { rawValue }
    
    var sortOrder: Int {
        switch self {
        case .hotRightNow: return 0
        case .topGainers: return 1
        case .topLosers: return 2
        case .popular: return 3
        case .yourRecents: return 4
        case .allAssets: return 5
        }
    }
    
    static func < (lhs: HLAssetCategory, rhs: HLAssetCategory) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}

// MARK: - Tradeable Asset

struct HLTradeableAsset: Identifiable, Hashable {
    var id: String { hlName }
    let hlName: String
    let szDecimals: Int
    let maxLeverage: Int
    let category: HLAssetCategory
    var dayVolumeUSD: Double
    var dayChangePercent: Double
    var openInterest: Double
    var fundingRate: Double
    
    var displayName: String {
        HyperliquidAssets.displaySymbol(for: hlName)
    }
    
    var isGainer: Bool { dayChangePercent > 0 }
    var isLoser: Bool { dayChangePercent < 0 }
    var hasHighOI: Bool { openInterest > 50_000_000 }
    var longsAreDominant: Bool { fundingRate > 0.0001 }
    var shortsAreDominant: Bool { fundingRate < -0.0001 }
}

struct HLAssetSection: Identifiable {
    var id: String { category.rawValue }
    let category: HLAssetCategory
    let assets: [HLTradeableAsset]
}

// MARK: - Recents Tracking

private enum RecentsStorage {
    private static let key = "hit.recentTradedAssets"
    private static let maxRecents = 10
    
    static var recents: [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }
    
    static func addRecent(_ hlName: String) {
        var list = recents.filter { $0 != hlName }
        list.insert(hlName, at: 0)
        if list.count > maxRecents {
            list = Array(list.prefix(maxRecents))
        }
        UserDefaults.standard.set(list, forKey: key)
    }
}

// MARK: - Catalog

@MainActor
final class HyperliquidAssetCatalog: ObservableObject {
    static let shared = HyperliquidAssetCatalog()
    
    @Published private(set) var sections: [HLAssetSection] = []
    @Published private(set) var allAssets: [HLTradeableAsset] = []
    @Published private(set) var isLoaded = false
    
    private var assetsByHLName: [String: HLTradeableAsset] = [:]
    
    private init() {}
    
    func asset(hlName: String) -> HLTradeableAsset? {
        assetsByHLName[hlName]
    }
    
    func contains(hlName: String) -> Bool {
        assetsByHLName[hlName] != nil
    }
    
    func loadIfNeeded() async {
        guard !isLoaded else { return }
        await reload()
    }
    
    func reload() async {
        do {
            let client = HyperliquidClient.shared
            if client.assetMetas.isEmpty {
                _ = try await client.fetchMeta()
            }
            let metaCtx = try await client.fetchMetaAndAssetCtxs()
            rebuild(universe: metaCtx.universe, contexts: metaCtx.assetCtxs)
        } catch {
            print("⚠️ Failed to load Hyperliquid asset catalog: \(error.localizedDescription)")
        }
    }
    
    /// Track an asset as recently traded
    func markAsRecent(_ hlName: String) {
        RecentsStorage.addRecent(hlName)
    }
    
    func rebuild(universe: [HLAssetMeta], contexts: [HLAssetContext]) {
        var built: [HLTradeableAsset] = []
        
        for (index, meta) in universe.enumerated() {
            guard meta.isActive else { continue }
            
            let ctx = index < contexts.count ? contexts[index] : nil
            let volume = Double(ctx?.dayNtlVlm ?? "0") ?? 0
            let markPx = Double(ctx?.markPx ?? "0") ?? 0
            let prevDayPx = Double(ctx?.prevDayPx ?? "0") ?? 0
            let openInterest = Double(ctx?.openInterest ?? "0") ?? 0
            let fundingRate = Double(ctx?.funding ?? "0") ?? 0
            
            let dayChange: Double = prevDayPx > 0 ? ((markPx - prevDayPx) / prevDayPx) * 100 : 0
            
            let asset = HLTradeableAsset(
                hlName: meta.name,
                szDecimals: meta.szDecimals,
                maxLeverage: meta.maxLeverage,
                category: .allAssets,
                dayVolumeUSD: volume,
                dayChangePercent: dayChange,
                openInterest: openInterest,
                fundingRate: fundingRate
            )
            built.append(asset)
            assetsByHLName[meta.name] = asset
        }
        
        allAssets = built
        sections = buildSections(from: built)
        isLoaded = !built.isEmpty
    }
    
    private func buildSections(from assets: [HLTradeableAsset]) -> [HLAssetSection] {
        var result: [HLAssetSection] = []
        
        // Hot Right Now: Top 6 by 24h volume
        let hotRightNow = assets
            .sorted { $0.dayVolumeUSD > $1.dayVolumeUSD }
            .prefix(6)
            .map { withCategory($0, .hotRightNow) }
        if !hotRightNow.isEmpty {
            result.append(HLAssetSection(category: .hotRightNow, assets: Array(hotRightNow)))
        }
        
        // Top Gainers: Biggest positive % change
        let topGainers = assets
            .filter { $0.dayChangePercent > 0 }
            .sorted { $0.dayChangePercent > $1.dayChangePercent }
            .prefix(6)
            .map { withCategory($0, .topGainers) }
        if !topGainers.isEmpty {
            result.append(HLAssetSection(category: .topGainers, assets: Array(topGainers)))
        }
        
        // Top Losers: Biggest negative % change
        let topLosers = assets
            .filter { $0.dayChangePercent < 0 }
            .sorted { $0.dayChangePercent < $1.dayChangePercent }
            .prefix(6)
            .map { withCategory($0, .topLosers) }
        if !topLosers.isEmpty {
            result.append(HLAssetSection(category: .topLosers, assets: Array(topLosers)))
        }
        
        // Popular: Most open interest
        let popular = assets
            .sorted { $0.openInterest > $1.openInterest }
            .prefix(6)
            .map { withCategory($0, .popular) }
        if !popular.isEmpty {
            result.append(HLAssetSection(category: .popular, assets: Array(popular)))
        }
        
        // Your Recents: From local storage
        let recentNames = RecentsStorage.recents
        let recents = recentNames.compactMap { name in
            assets.first { $0.hlName == name }
        }.map { withCategory($0, .yourRecents) }
        if !recents.isEmpty {
            result.append(HLAssetSection(category: .yourRecents, assets: recents))
        }
        
        // All Assets: Everything sorted by volume
        let all = assets
            .sorted { $0.dayVolumeUSD > $1.dayVolumeUSD }
        result.append(HLAssetSection(category: .allAssets, assets: all))
        
        return result
    }
    
    private func withCategory(_ asset: HLTradeableAsset, _ category: HLAssetCategory) -> HLTradeableAsset {
        HLTradeableAsset(
            hlName: asset.hlName,
            szDecimals: asset.szDecimals,
            maxLeverage: asset.maxLeverage,
            category: category,
            dayVolumeUSD: asset.dayVolumeUSD,
            dayChangePercent: asset.dayChangePercent,
            openInterest: asset.openInterest,
            fundingRate: asset.fundingRate
        )
    }
    
    func sections(matching query: String) -> [HLAssetSection] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return sections }
        
        let needle = trimmed.uppercased()
        return sections.compactMap { section in
            let matches = section.assets.filter {
                $0.hlName.uppercased().contains(needle) ||
                $0.displayName.uppercased().contains(needle)
            }
            guard !matches.isEmpty else { return nil }
            return HLAssetSection(category: section.category, assets: matches)
        }
    }
    
    static func leverageOptions(maxLeverage: Int) -> [Int] {
        let candidates = [1, 2, 3, 5, 10, 15, 20, 25, 30, 40, 50, 75, 100]
        var options = candidates.filter { $0 <= maxLeverage }
        if maxLeverage > 0, !options.contains(maxLeverage) {
            options.append(maxLeverage)
        }
        return Array(Set(options)).sorted()
    }
    
    func leverageOptions(for hlName: String) -> [Int] {
        let maxLev = asset(hlName: hlName)?.maxLeverage ?? 50
        return Self.leverageOptions(maxLeverage: maxLev)
    }
    
    func clampLeverage(_ leverage: Int, for hlName: String) -> Int {
        let options = leverageOptions(for: hlName)
        guard let maxAllowed = options.last else { return 1 }
        if leverage > maxAllowed { return maxAllowed }
        if leverage < 1 { return 1 }
        if options.contains(leverage) { return leverage }
        return options.last { $0 <= leverage } ?? 1
    }
}
