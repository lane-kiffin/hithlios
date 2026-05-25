import Foundation

/// Live Activities disabled — widget extension removed for now.
class LiveActivityManager {
    static let shared = LiveActivityManager()
    
    private init() {}
    
    var isAvailable: Bool { false }
    
    func startLiveActivity(
        tradeId: String,
        asset: String,
        direction: String,
        leverage: String,
        betAmount: Double,
        entryPrice: Double
    ) {}
    
    func updateLiveActivity(
        pnl: Double,
        pnlPercent: Double,
        currentPrice: Double,
        entryPrice: Double,
        elapsedTime: TimeInterval,
        priceHistory: [Double] = [],
        tickHistory: [Double] = [],
        markers: [ChartMarker] = []
    ) {}
    
    func endLiveActivity(finalPNL: Double? = nil) {}
}
