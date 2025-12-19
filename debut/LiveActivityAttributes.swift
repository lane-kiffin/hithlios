import Foundation
import ActivityKit

// MARK: - Live Activity Attributes
// Note: Only PNL data is displayed in the widgets.
// Asset, direction, and leverage are stored but NOT shown (privacy).
// All PNL values come from the backend (position.unrealizedPnl) - no client calculations.
struct TradeActivityAttributes: ActivityAttributes {
    // Simplified marker for Live Activity (must be Codable)
    struct ActivityMarker: Codable, Hashable {
        var type: String // "buy" or "sell"
        var tickIndex: Int
        var pnlValue: Double
    }
    
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var pnl: Double
        var pnlPercent: Double
        var currentPrice: Double
        var entryPrice: Double
        var isProfitable: Bool
        var elapsedTime: TimeInterval
        var priceHistory: [Double] // Price history for chart display (last 50 points)
        var tickHistory: [Double] // PNL tick history for chart (last 50 points, normalized)
        var markers: [ActivityMarker] // Buy/sell markers for chart (last 20 markers)
    }
    
    // Fixed non-changing properties about your activity go here!
    var tradeId: String
    var asset: String
    var direction: String // "LONG" or "SHORT"
    var leverage: String
    var betAmount: Double
}
