import Foundation
import ActivityKit

// MARK: - Live Activity Attributes
struct TradeActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var pnl: Double
        var pnlPercent: Double
        var currentPrice: Double
        var entryPrice: Double
        var isProfitable: Bool
        var elapsedTime: TimeInterval
    }
    
    // Fixed non-changing properties about your activity go here!
    var tradeId: String
    var asset: String
    var direction: String // "LONG" or "SHORT"
    var leverage: String
    var betAmount: Double
}
