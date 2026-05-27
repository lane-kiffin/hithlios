import Foundation
import SwiftUI

/// Represents a single open position with all its tracking data
struct OpenPosition: Identifiable {
    let id: UUID
    let trade: MysteryTrade
    
    var pnl: Double
    var pnlPercent: Double
    var principal: Double
    var entryPrice: Double
    var subPositions: [SubPosition]
    var chartMarkers: [ChartMarker]
    var chartTickCount: Int
    var tickHistory: [CGFloat]
    var priceHistory: [Double]
    
    var totalBuys: Int
    var totalBuyAmount: Double
    var totalSells: Int
    var totalSellAmount: Double
    var realizedPNL: Double
    var realizedPrincipal: Double
    
    var lastBackendPNLUpdate: Date?
    
    init(trade: MysteryTrade, entryPrice: Double, principal: Double) {
        self.id = UUID()
        self.trade = trade
        self.pnl = 0
        self.pnlPercent = 0
        self.principal = principal
        self.entryPrice = entryPrice
        self.subPositions = [SubPosition(
            principal: principal,
            entryPrice: entryPrice,
            timestamp: Date(),
            coin: trade.asset,
            sizeMultiplier: 1.0
        )]
        self.chartMarkers = [ChartMarker(type: .buy, tickIndex: 0, pnlValue: 0)]
        self.chartTickCount = 0
        self.tickHistory = []
        self.priceHistory = []
        self.totalBuys = 1
        self.totalBuyAmount = principal
        self.totalSells = 0
        self.totalSellAmount = 0
        self.realizedPNL = 0
        self.realizedPrincipal = 0
    }
    
    var positionId: String? { trade.backendPositionId }
    var asset: String { trade.asset }
    var direction: String { trade.direction }
    var leverage: String { trade.leverage }
    var actualLeverage: Double { trade.actualLeverage }
    
    var displayLabel: String {
        "\(asset) \(direction) \(leverage)"
    }
    
    var shortLabel: String {
        "\(asset) \(direction.prefix(1)). \(leverage)"
    }
    
    var isProfitable: Bool { pnl >= 0 }
}
