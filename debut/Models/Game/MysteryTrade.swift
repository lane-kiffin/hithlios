import Foundation

/// Represents an active trade from the slot machine
struct MysteryTrade {
    let id = UUID()
    let betAmount: Double
    let timestamp: Date
    let asset: String
    let leverage: String
    let actualLeverage: Double
    let direction: String
    var backendPositionId: String?

    var displayLeverage: String { leverage }

    init(
        betAmount: Double,
        asset: String,
        leverage: String,
        actualLeverage: Double,
        direction: String,
        backendPositionId: String? = nil
    ) {
        self.betAmount = betAmount
        self.timestamp = Date()
        self.asset = asset
        self.leverage = leverage
        self.actualLeverage = actualLeverage
        self.direction = direction
        self.backendPositionId = backendPositionId
    }

    init(
        betAmount: Double,
        timestamp: Date,
        asset: String,
        leverage: String,
        actualLeverage: Double,
        direction: String,
        backendPositionId: String? = nil
    ) {
        self.betAmount = betAmount
        self.timestamp = timestamp
        self.asset = asset
        self.leverage = leverage
        self.actualLeverage = actualLeverage
        self.direction = direction
        self.backendPositionId = backendPositionId
    }
}
