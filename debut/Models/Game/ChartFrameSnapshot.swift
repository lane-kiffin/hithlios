import Foundation
import SwiftUI

// MARK: - Chart snapshot (immutable render input)

/// One position's sampled percent history for portfolio chart context lines.
struct ChartPositionSeries: Identifiable, Equatable {
    let id: UUID
    let asset: String
    let direction: String
    let leverage: String
    let percentHistory: [CGFloat]
    let currentPercent: CGFloat
    let currentPnl: Double
    let isProfitable: Bool

    var shortLabel: String {
        "\(asset) \(direction.prefix(1)). \(leverage)"
    }
}

/// Immutable frame fed to the portfolio chart renderer.
struct ChartFrameSnapshot: Equatable {
    let revision: Int
    let sampledAt: Date
    /// Hero series: portfolio aggregate P&L % history.
    let aggregatePercentHistory: [CGFloat]
    let aggregatePercent: CGFloat
    let aggregatePnl: Double
    let totalPrincipal: Double
    let positionSeries: [ChartPositionSeries]
    let selectedPositionId: UUID?

    var aggregateIsProfitable: Bool { aggregatePnl >= 0 }

    static let empty = ChartFrameSnapshot(
        revision: 0,
        sampledAt: .distantPast,
        aggregatePercentHistory: [],
        aggregatePercent: 0,
        aggregatePnl: 0,
        totalPrincipal: 0,
        positionSeries: [],
        selectedPositionId: nil
    )
}
