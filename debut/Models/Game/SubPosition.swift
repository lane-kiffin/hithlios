import Foundation

/// Represents a single entry in a position (for tracking multiple buys)
struct SubPosition: Identifiable {
    let id = UUID()
    let principal: Double
    let entryPrice: Double
    let timestamp: Date
    let coin: String
    var sizeMultiplier: Double
}
