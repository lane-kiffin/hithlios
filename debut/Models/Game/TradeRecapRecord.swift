import Foundation

// MARK: - Codable ChartMarker for storage
struct CodableChartMarker: Codable {
    let type: String
    let tickIndex: Int
    let pnlValue: Double

    init(from marker: ChartMarker) {
        self.type = marker.type == .buy ? "buy" : "sell"
        self.tickIndex = marker.tickIndex
        self.pnlValue = Double(marker.pnlValue)
    }

    func toChartMarker() -> ChartMarker {
        ChartMarker(
            type: type == "buy" ? .buy : .sell,
            tickIndex: tickIndex,
            pnlValue: CGFloat(pnlValue)
        )
    }
}

// MARK: - Trade Recap Record
struct TradeRecapRecord: Codable, Identifiable {
    let id: String
    let userId: String
    let asset: String
    let direction: String
    let leverage: Int
    let entryPrice: Double
    let closePrice: Double
    let betAmount: Double
    let totalPnl: Double
    let finalPnl: Double
    let realizedPnl: Double
    let tradeDuration: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tickHistory: [Double]?
    let chartMarkers: [CodableChartMarker]?
    let createdAt: Date?

    let username: String?
    let referralLink: String?
    let profileImageUrl: String?
    let tradeOpenedAt: Date?
    let tradeClosedAt: Date?

    init(
        id: String,
        userId: String,
        asset: String,
        direction: String,
        leverage: Int,
        entryPrice: Double,
        closePrice: Double,
        betAmount: Double,
        totalPnl: Double,
        finalPnl: Double,
        realizedPnl: Double,
        tradeDuration: Double,
        totalBuys: Int,
        totalBuyAmount: Double,
        totalSells: Int,
        totalSellAmount: Double,
        tickHistory: [Double]?,
        chartMarkers: [CodableChartMarker]?,
        createdAt: Date?,
        username: String?,
        referralLink: String?,
        profileImageUrl: String?,
        tradeOpenedAt: Date?,
        tradeClosedAt: Date?
    ) {
        self.id = id
        self.userId = userId
        self.asset = asset
        self.direction = direction
        self.leverage = leverage
        self.entryPrice = entryPrice
        self.closePrice = closePrice
        self.betAmount = betAmount
        self.totalPnl = totalPnl
        self.finalPnl = finalPnl
        self.realizedPnl = realizedPnl
        self.tradeDuration = tradeDuration
        self.totalBuys = totalBuys
        self.totalBuyAmount = totalBuyAmount
        self.totalSells = totalSells
        self.totalSellAmount = totalSellAmount
        self.tickHistory = tickHistory
        self.chartMarkers = chartMarkers
        self.createdAt = createdAt
        self.username = username
        self.referralLink = referralLink
        self.profileImageUrl = profileImageUrl
        self.tradeOpenedAt = tradeOpenedAt
        self.tradeClosedAt = tradeClosedAt
    }
}

extension TradeRecapRecord {
    func getTickHistory() -> [CGFloat] {
        guard let history = tickHistory else { return [] }
        return history.map { CGFloat($0) }
    }

    func getChartMarkers() -> [ChartMarker] {
        guard let markers = chartMarkers else { return [] }
        return markers.map { $0.toChartMarker() }
    }
}

enum TransactionType {
    case deposit
    case withdraw
}
