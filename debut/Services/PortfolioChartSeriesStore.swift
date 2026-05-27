import Combine
import Foundation
import SwiftUI

// MARK: - Portfolio chart data store

/// Single source of truth for sampled chart series. Updated on a fixed data clock (~12 Hz).
@MainActor
final class PortfolioChartSeriesStore: ObservableObject {

    @Published private(set) var snapshot: ChartFrameSnapshot = .empty

    private var aggregateHistory: [CGFloat] = []
    private var positionHistories: [UUID: [CGFloat]] = [:]
    private var revision: Int = 0

    /// ~3 min of history at 20 Hz.
    private let maxHistoryPoints = 3600

    func reset() {
        aggregateHistory = []
        positionHistories = [:]
        revision = 0
        snapshot = .empty
    }

    /// Drop closed positions and seed histories for newly opened ones.
    func reconcile(positions: [OpenPosition], selectedPositionId: UUID?) {
        let activeIDs = Set(positions.map(\.id))
        positionHistories = positionHistories.filter { activeIDs.contains($0.key) }

        for position in positions {
            if positionHistories[position.id] == nil {
                if position.tickHistory.isEmpty {
                    positionHistories[position.id] = [0, CGFloat(position.pnlPercent)]
                } else {
                    positionHistories[position.id] = Array(position.tickHistory.suffix(maxHistoryPoints))
                }
            }
        }

        if positions.isEmpty {
            reset()
            return
        }

        publishSnapshot(positions: positions, selectedPositionId: selectedPositionId)
    }

    /// Append one sample from current position state (called on data clock, not render clock).
    func sample(from positions: [OpenPosition], selectedPositionId: UUID?) {
        guard !positions.isEmpty else {
            reset()
            return
        }

        let activeIDs = Set(positions.map(\.id))
        positionHistories = positionHistories.filter { activeIDs.contains($0.key) }

        let totalPrincipal = positions.reduce(0) { $0 + $1.principal }
        let totalPnl = positions.reduce(0) { $0 + $1.pnl }
        let aggregatePercent: CGFloat = totalPrincipal > 0
            ? CGFloat((totalPnl / totalPrincipal) * 100)
            : 0

        appendSample(aggregatePercent, to: &aggregateHistory)

        for position in positions {
            var history = positionHistories[position.id] ?? [0]
            appendSample(CGFloat(position.pnlPercent), to: &history)
            positionHistories[position.id] = history
        }

        revision += 1
        publishSnapshot(positions: positions, selectedPositionId: selectedPositionId)
    }

    // MARK: - Private

    private func appendSample(_ value: CGFloat, to history: inout [CGFloat]) {
        if history.isEmpty {
            history = [0, value]
        } else {
            history.append(value)
        }
        if history.count > maxHistoryPoints {
            history.removeFirst(history.count - maxHistoryPoints)
        }
    }

    private func publishSnapshot(positions: [OpenPosition], selectedPositionId: UUID?) {
        let totalPrincipal = positions.reduce(0) { $0 + $1.principal }
        let totalPnl = positions.reduce(0) { $0 + $1.pnl }
        let aggregatePercent: CGFloat = totalPrincipal > 0
            ? CGFloat((totalPnl / totalPrincipal) * 100)
            : 0

        let positionSeries = positions.map { position in
            ChartPositionSeries(
                id: position.id,
                asset: position.asset,
                direction: position.direction,
                leverage: position.leverage,
                percentHistory: positionHistories[position.id] ?? [CGFloat(position.pnlPercent)],
                currentPercent: CGFloat(position.pnlPercent),
                currentPnl: position.pnl,
                isProfitable: position.isProfitable
            )
        }

        snapshot = ChartFrameSnapshot(
            revision: revision,
            sampledAt: Date(),
            aggregatePercentHistory: aggregateHistory,
            aggregatePercent: aggregatePercent,
            aggregatePnl: totalPnl,
            totalPrincipal: totalPrincipal,
            positionSeries: positionSeries,
            selectedPositionId: selectedPositionId
        )
    }
}
