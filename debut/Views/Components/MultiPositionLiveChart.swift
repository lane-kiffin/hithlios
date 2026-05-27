import SwiftUI

// MARK: - Portfolio Live Chart

/// Plots aggregate portfolio P&L (or a selected position's P&L) as a smooth line.
///
/// Approach is intentionally minimal:
/// - Use the snapshot's real percent history directly.
/// - Only the tip (last point) animates between data updates.
/// - SwiftUI's implicit animation smooths transitions when new samples arrive.
struct MultiPositionLiveChart: View, Equatable {
    let snapshot: ChartFrameSnapshot
    let selectedPositionId: UUID?
    var onPositionSelect: ((UUID) -> Void)? = nil

    @State private var animatedTip: CGFloat = 0
    @State private var lastRevision: Int = -1

    private let winColor = Color(red: 0.18, green: 0.92, blue: 0.48)
    private let lossColor = Color(red: 1.0, green: 0.36, blue: 0.36)
    private let portfolioColor = Color(red: 0.4, green: 0.85, blue: 1.0)
    private let bottomAxisHeight: CGFloat = 18
    private let minYRange: CGFloat = 1.0
    /// Target number of points to plot. Downsampling raw 20Hz samples into fewer
    /// buckets eliminates the 1px-wide stair-step look when price ticks are sparse.
    private let targetPlotPoints = 80

    static func == (lhs: MultiPositionLiveChart, rhs: MultiPositionLiveChart) -> Bool {
        lhs.snapshot == rhs.snapshot && lhs.selectedPositionId == rhs.selectedPositionId
    }

    private struct FocusSeries {
        let history: [CGFloat]
        let currentPercent: CGFloat
        let label: String
        let isProfitable: Bool
    }

    private var focus: FocusSeries {
        if let id = selectedPositionId,
           let series = snapshot.positionSeries.first(where: { $0.id == id }) {
            return FocusSeries(
                history: series.percentHistory,
                currentPercent: series.currentPercent,
                label: series.shortLabel,
                isProfitable: series.isProfitable
            )
        }
        return FocusSeries(
            history: snapshot.aggregatePercentHistory,
            currentPercent: snapshot.aggregatePercent,
            label: "PORTFOLIO",
            isProfitable: snapshot.aggregateIsProfitable
        )
    }

    var body: some View {
        GeometryReader { geo in
            let plotWidth = geo.size.width
            let plotHeight = geo.size.height - bottomAxisHeight
            let history = renderHistory()
            let (yMin, yMax) = yRange(for: history)
            let lineColor = focus.isProfitable ? winColor : lossColor

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.black.opacity(0.4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )

                plotArea(
                    history: history,
                    yMin: yMin,
                    yMax: yMax,
                    width: plotWidth,
                    height: plotHeight,
                    lineColor: lineColor
                )
                .frame(height: plotHeight)

                bottomAxisLabel
                    .frame(width: plotWidth, height: bottomAxisHeight, alignment: .center)
                    .offset(y: plotHeight)
            }
        }
        .onAppear { animatedTip = focus.currentPercent }
        .onChange(of: snapshot.revision) { _, _ in
            withAnimation(.linear(duration: 0.25)) {
                animatedTip = focus.currentPercent
            }
            lastRevision = snapshot.revision
        }
        .onChange(of: selectedPositionId) { _, _ in
            animatedTip = focus.currentPercent
        }
    }

    // MARK: - Plot area

    @ViewBuilder
    private func plotArea(
        history: [CGFloat],
        yMin: CGFloat,
        yMax: CGFloat,
        width: CGFloat,
        height: CGFloat,
        lineColor: Color
    ) -> some View {
        ZStack {
            gridLines(yMin: yMin, yMax: yMax, width: width, height: height)
            zeroLine(yMin: yMin, yMax: yMax, width: width, height: height)

            if history.count >= 2 {
                let points = makePoints(history: history, yMin: yMin, yMax: yMax, width: width, height: height)

                ChartPath(points: points, closed: true, baselineY: yOffset(for: 0, yMin: yMin, yMax: yMax, height: height))
                    .fill(
                        LinearGradient(
                            colors: [lineColor.opacity(0.18), lineColor.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                ChartPath(points: points, closed: false, baselineY: 0)
                    .stroke(lineColor, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                if let tip = points.last {
                    tipMarker(at: tip, color: lineColor)
                }
            }
        }
        .frame(width: width, height: height)
        .clipShape(Rectangle())
    }

    private func tipMarker(at point: CGPoint, color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 1.5))
            .shadow(color: color.opacity(0.6), radius: 6)
            .position(x: point.x, y: point.y)
    }

    @ViewBuilder
    private func gridLines(yMin: CGFloat, yMax: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            let count = 4
            for i in 0...count {
                let y = height * CGFloat(i) / CGFloat(count)
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
        }
        .stroke(Color.white.opacity(0.05), lineWidth: 0.5)
    }

    @ViewBuilder
    private func zeroLine(yMin: CGFloat, yMax: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        let zeroY = yOffset(for: 0, yMin: yMin, yMax: yMax, height: height)
        Path { path in
            path.move(to: CGPoint(x: 0, y: zeroY))
            path.addLine(to: CGPoint(x: width, y: zeroY))
        }
        .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
    }

    // MARK: - Axes

    private var bottomAxisLabel: some View {
        HStack {
            Text(focus.label)
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundColor((focus.isProfitable ? winColor : lossColor).opacity(0.9))
            Spacer()
            Text(formatPercent(animatedTip))
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundColor(focus.isProfitable ? winColor : lossColor)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 10)
    }

    // MARK: - Data helpers

    /// Use the real history but replace the last value with the animated tip so the
    /// line glides between data updates without inventing fake samples.
    /// Then downsample dense raw samples into fewer averaged buckets so adjacent
    /// price ticks don't render as vertical 1px steps.
    private func renderHistory() -> [CGFloat] {
        var history = focus.history
        if history.isEmpty {
            history = [0, animatedTip]
        } else {
            history[history.count - 1] = animatedTip
            if history.count == 1 {
                history.insert(0, at: 0)
            }
        }
        let recent = Array(history.suffix(300))
        return downsample(recent, target: targetPlotPoints)
    }

    /// Average raw samples into `target` buckets to smooth out flat-then-jump patterns.
    private func downsample(_ values: [CGFloat], target: Int) -> [CGFloat] {
        guard values.count > target, target > 1 else { return values }
        let bucketSize = Double(values.count) / Double(target)
        var result: [CGFloat] = []
        result.reserveCapacity(target)
        for i in 0..<target {
            let start = Int(Double(i) * bucketSize)
            let end = min(values.count, max(start + 1, Int(Double(i + 1) * bucketSize)))
            let slice = values[start..<end]
            let mean = slice.reduce(0, +) / CGFloat(slice.count)
            result.append(mean)
        }
        return result
    }

    private func yRange(for history: [CGFloat]) -> (CGFloat, CGFloat) {
        let values = history + [0]
        let lo = values.min() ?? -minYRange / 2
        let hi = values.max() ?? minYRange / 2
        var paddedLo = lo - max((hi - lo) * 0.18, 0.2)
        var paddedHi = hi + max((hi - lo) * 0.18, 0.2)
        if paddedHi - paddedLo < minYRange {
            let center = (paddedHi + paddedLo) / 2
            paddedLo = center - minYRange / 2
            paddedHi = center + minYRange / 2
        }
        return (paddedLo, paddedHi)
    }

    private func makePoints(
        history: [CGFloat],
        yMin: CGFloat,
        yMax: CGFloat,
        width: CGFloat,
        height: CGFloat
    ) -> [CGPoint] {
        guard history.count >= 2 else { return [] }
        let stepX = width / CGFloat(history.count - 1)
        return history.enumerated().map { index, value in
            CGPoint(
                x: CGFloat(index) * stepX,
                y: yOffset(for: value, yMin: yMin, yMax: yMax, height: height)
            )
        }
    }

    private func yOffset(for value: CGFloat, yMin: CGFloat, yMax: CGFloat, height: CGFloat) -> CGFloat {
        let range = max(yMax - yMin, 0.0001)
        let normalized = (value - yMin) / range
        return height - (normalized * height)
    }

    private func formatPercent(_ value: CGFloat) -> String {
        let sign = value >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", value))%"
    }
}

// MARK: - Smooth chart path

/// Catmull-Rom-style smoothing for a fluid line. When `closed` is true the path closes
/// back to `baselineY` for area fills.
private struct ChartPath: Shape {
    var points: [CGPoint]
    var closed: Bool
    var baselineY: CGFloat

    var animatableData: AnimatablePath {
        get { AnimatablePath(points: points) }
        set { points = newValue.points }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard points.count >= 2 else { return path }
        path.move(to: points[0])

        if points.count == 2 {
            path.addLine(to: points[1])
        } else {
            for i in 0..<points.count - 1 {
                let p0 = points[max(i - 1, 0)]
                let p1 = points[i]
                let p2 = points[i + 1]
                let p3 = points[min(i + 2, points.count - 1)]

                let smoothing: CGFloat = 0.16
                let cp1 = CGPoint(
                    x: p1.x + (p2.x - p0.x) * smoothing,
                    y: p1.y + (p2.y - p0.y) * smoothing
                )
                let cp2 = CGPoint(
                    x: p2.x - (p3.x - p1.x) * smoothing,
                    y: p2.y - (p3.y - p1.y) * smoothing
                )
                path.addCurve(to: p2, control1: cp1, control2: cp2)
            }
        }

        if closed, let first = points.first, let last = points.last {
            path.addLine(to: CGPoint(x: last.x, y: baselineY))
            path.addLine(to: CGPoint(x: first.x, y: baselineY))
            path.closeSubpath()
        }

        return path
    }
}

/// Lets the line itself interpolate smoothly when SwiftUI animates between point arrays.
private struct AnimatablePath: VectorArithmetic {
    var points: [CGPoint]

    static var zero: AnimatablePath { AnimatablePath(points: []) }

    static func + (lhs: AnimatablePath, rhs: AnimatablePath) -> AnimatablePath {
        zip(lhs.points, rhs.points)
            .map { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
            .reduce(into: AnimatablePath(points: [])) { $0.points.append($1) }
    }

    static func - (lhs: AnimatablePath, rhs: AnimatablePath) -> AnimatablePath {
        zip(lhs.points, rhs.points)
            .map { CGPoint(x: $0.x - $1.x, y: $0.y - $1.y) }
            .reduce(into: AnimatablePath(points: [])) { $0.points.append($1) }
    }

    mutating func scale(by rhs: Double) {
        points = points.map { CGPoint(x: $0.x * rhs, y: $0.y * rhs) }
    }

    var magnitudeSquared: Double {
        points.reduce(0) { $0 + Double($1.x * $1.x + $1.y * $1.y) }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        MultiPositionLiveChart(
            snapshot: ChartFrameSnapshot(
                revision: 1,
                sampledAt: Date(),
                aggregatePercentHistory: [0, 0.1, 0.4, 0.2, -0.3, -0.8, -1.2, -0.6, 0.1, 0.7, 1.2, 0.9],
                aggregatePercent: 0.9,
                aggregatePnl: 0.28,
                totalPrincipal: 30,
                positionSeries: [],
                selectedPositionId: nil
            ),
            selectedPositionId: nil
        )
        .frame(height: 280)
        .padding()
    }
}
