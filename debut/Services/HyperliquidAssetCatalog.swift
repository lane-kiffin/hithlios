import Foundation
import Combine

// MARK: - Category

enum HLAssetCategory: String, CaseIterable, Identifiable, Comparable {
    case trending = "Trending"
    case layer1 = "Layer 1"
    case layer2 = "Layer 2"
    case defi = "DeFi"
    case ai = "AI"
    case gaming = "Gaming"
    case meme = "Meme"
    case other = "Other"
    
    var id: String { rawValue }
    
    var sortOrder: Int {
        switch self {
        case .trending: return 0
        case .layer1: return 1
        case .layer2: return 2
        case .defi: return 3
        case .ai: return 4
        case .gaming: return 5
        case .meme: return 6
        case .other: return 7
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
    
    var displayName: String {
        HyperliquidAssets.displaySymbol(for: hlName)
    }
}

struct HLAssetSection: Identifiable {
    var id: String { category.rawValue }
    let category: HLAssetCategory
    let assets: [HLTradeableAsset]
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
    
    func rebuild(universe: [HLAssetMeta], contexts: [HLAssetContext]) {
        var built: [HLTradeableAsset] = []
        
        for (index, meta) in universe.enumerated() {
            guard meta.isActive else { continue }
            let volume = index < contexts.count ? (Double(contexts[index].dayNtlVlm) ?? 0) : 0
            let category = Self.category(for: meta.name)
            let asset = HLTradeableAsset(
                hlName: meta.name,
                szDecimals: meta.szDecimals,
                maxLeverage: meta.maxLeverage,
                category: category,
                dayVolumeUSD: volume
            )
            built.append(asset)
            assetsByHLName[meta.name] = asset
        }
        
        allAssets = built
        
        let trending = built
            .sorted { $0.dayVolumeUSD > $1.dayVolumeUSD }
            .prefix(12)
            .map { asset in
                HLTradeableAsset(
                    hlName: asset.hlName,
                    szDecimals: asset.szDecimals,
                    maxLeverage: asset.maxLeverage,
                    category: .trending,
                    dayVolumeUSD: asset.dayVolumeUSD
                )
            }
        
        var grouped: [HLAssetCategory: [HLTradeableAsset]] = [:]
        for asset in built {
            grouped[asset.category, default: []].append(asset)
        }
        
        for category in HLAssetCategory.allCases where category != .trending {
            grouped[category]?.sort { lhs, rhs in
                if lhs.dayVolumeUSD != rhs.dayVolumeUSD {
                    return lhs.dayVolumeUSD > rhs.dayVolumeUSD
                }
                return lhs.displayName < rhs.displayName
            }
        }
        
        var nextSections: [HLAssetSection] = []
        if !trending.isEmpty {
            nextSections.append(HLAssetSection(category: .trending, assets: trending))
        }
        for category in HLAssetCategory.allCases where category != .trending {
            guard let assets = grouped[category], !assets.isEmpty else { continue }
            nextSections.append(HLAssetSection(category: category, assets: assets))
        }
        
        sections = nextSections
        isLoaded = !built.isEmpty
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
    
    // MARK: - Category Mapping
    
    private static func category(for hlName: String) -> HLAssetCategory {
        if hlName.hasPrefix("k") { return .meme }
        if layer1Assets.contains(hlName) { return .layer1 }
        if layer2Assets.contains(hlName) { return .layer2 }
        if defiAssets.contains(hlName) { return .defi }
        if aiAssets.contains(hlName) { return .ai }
        if gamingAssets.contains(hlName) { return .gaming }
        if memeAssets.contains(hlName) { return .meme }
        return .other
    }
    
    // Native Hyperliquid perps — curated to match HL-style groupings
    private static let layer1Assets: Set<String> = ["0G", "ADA", "ALGO", "APT", "ATOM", "AVAX", "AZTEC", "BCH", "BERA", "BNB", "BSV", "BTC", "CC", "CELO", "CFX", "CHIP", "DASH", "DOT", "ETC", "ETH", "FIL", "FOGO", "HBAR", "HEMI", "HYPE", "ICP", "INJ", "IOTA", "IP", "KAS", "LIT", "LTC", "ME", "MEGA", "MINA", "MON", "MOVE", "NEAR", "NEO", "RUNE", "SEI", "SKR", "SOL", "STX", "SUI", "TAO", "TIA", "TON", "TRX", "XLM", "XMR", "XRP", "ZEC"]
    private static let layer2Assets: Set<String> = ["ALT", "ARB", "BLAST", "DYDX", "DYM", "HYPER", "INIT", "LAYER", "LINEA", "MANTA", "MERL", "MET", "MNT", "OP", "POL", "PYTH", "SAGA", "STRK", "TNSR", "W", "WCT", "ZK", "ZORA", "ZRO"]
    private static let defiAssets: Set<String> = ["AAVE", "AERO", "ASTER", "AVNT", "CAKE", "COMP", "CRV", "EIGEN", "ENA", "ETHFI", "GMX", "JUP", "KAITO", "LDO", "LINK", "MORPHO", "NIL", "ONDO", "PENDLE", "PROVE", "RESOLV", "REZ", "RSR", "SKY", "SNX", "SOPH", "STBL", "SUPER", "SUSHI", "SYRUP", "UMA", "UNI", "USUAL"]
    private static let aiAssets: Set<String> = ["AIXBT", "BIO", "FET", "GRASS", "RENDER", "VIRTUAL", "VVV", "WLD"]
    private static let gamingAssets: Set<String> = ["ACE", "ANIME", "AXS", "BIGTIME", "GALA", "GMT", "HMSTR", "IMX", "MEME", "NOT", "ORDI", "SAND", "VINE", "YGG"]
    private static let memeAssets: Set<String> = ["ARK", "BABY", "BOME", "BRETT", "CHILLGUY", "DOGE", "DOOD", "FARTCOIN", "FTT", "GOAT", "GRIFFAIN", "MELANIA", "MOODENG", "NXPC", "PENGU", "PEOPLE", "PNUT", "POPCAT", "PUMP", "PURR", "S", "SPX", "TRUMP", "TST", "TURBO", "WIF", "WLFI"]
}
