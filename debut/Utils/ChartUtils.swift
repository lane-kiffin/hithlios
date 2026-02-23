import SwiftUI

// MARK: - Chart Animation Configuration (Liveline-inspired)
struct ChartAnimationConfig {
    static let lerpSpeed: CGFloat = 0.08        // General lerp (Liveline default)
    static let rangeLerpSpeed: CGFloat = 0.02   // Y-axis range contraction (slow for stability)
    static let fastLerpSpeed: CGFloat = 0.14    // Fast response for volatile data
    static let valueLerpSpeed: CGFloat = 0.14   // PNL value tracking (fullscreen chart)
    static let responsiveLerpSpeed: CGFloat = 0.35  // Highly responsive (integrated mini chart)
}

// MARK: - Chart Utility Functions
enum ChartUtils {
    
    /// Linear interpolation between two values
    /// - Parameters:
    ///   - current: Current value
    ///   - target: Target value to move toward
    ///   - speed: Interpolation speed (0.0-1.0, Liveline uses 0.08)
    /// - Returns: Interpolated value
    static func lerp(_ current: CGFloat, _ target: CGFloat, _ speed: CGFloat = ChartAnimationConfig.lerpSpeed) -> CGFloat {
        current + (target - current) * speed
    }
    
    /// Calculate momentum from recent tick data
    /// - Parameters:
    ///   - ticks: Array of tick values
    ///   - lookback: Number of ticks to look back (default 10)
    /// - Returns: Momentum value (positive = up, negative = down)
    static func calculateMomentum(_ ticks: [CGFloat], lookback: Int = 10) -> CGFloat {
        guard ticks.count >= lookback else { return 0 }
        let recent = Array(ticks.suffix(lookback))
        return (recent.last ?? 0) - (recent.first ?? 0)
    }
    
    /// Calculate volatility (standard deviation) from tick data
    /// - Parameter ticks: Array of tick values
    /// - Returns: Standard deviation as volatility measure
    static func calculateVolatility(_ ticks: [CGFloat]) -> CGFloat {
        guard ticks.count > 1 else { return 0 }
        
        let mean = ticks.reduce(0, +) / CGFloat(ticks.count)
        let squaredDiffs = ticks.map { pow($0 - mean, 2) }
        let variance = squaredDiffs.reduce(0, +) / CGFloat(ticks.count)
        return sqrt(variance)
    }
    
    // MARK: - Catmull-Rom Spline
    
    /// Generate smooth Catmull-Rom spline points from control points
    /// - Parameters:
    ///   - points: Original control points
    ///   - tension: Spline tension (0.3 is a good default, lower = smoother)
    /// - Returns: Path with smooth curves
    static func catmullRomPath(from points: [CGPoint], tension: CGFloat = 0.3) -> Path {
        var path = Path()
        guard points.count > 1 else { return path }
        
        if points.count == 2 {
            path.move(to: points[0])
            path.addLine(to: points[1])
            return path
        }
        
        path.move(to: points[0])
        
        for i in 0..<points.count - 1 {
            let p0 = points[max(0, i - 1)]
            let p1 = points[i]
            let p2 = points[min(points.count - 1, i + 1)]
            let p3 = points[min(points.count - 1, i + 2)]
            
            let cp1x = p1.x + (p2.x - p0.x) * tension
            let cp1y = p1.y + (p2.y - p0.y) * tension
            let cp2x = p2.x - (p3.x - p1.x) * tension
            let cp2y = p2.y - (p3.y - p1.y) * tension
            
            path.addCurve(
                to: p2,
                control1: CGPoint(x: cp1x, y: cp1y),
                control2: CGPoint(x: cp2x, y: cp2y)
            )
        }
        
        return path
    }
    
    /// Build chart points from tick data with proper scaling
    /// - Parameters:
    ///   - ticks: Tick values
    ///   - width: Chart width
    ///   - height: Chart height
    ///   - scaleFactor: Y-axis scale factor
    ///   - centerY: Center Y position (zero line)
    ///   - stepX: Horizontal step between points
    /// - Returns: Array of CGPoints for rendering
    static func buildChartPoints(
        ticks: [CGFloat],
        stepX: CGFloat,
        centerY: CGFloat,
        scaleFactor: CGFloat
    ) -> [CGPoint] {
        var points: [CGPoint] = []
        for (index, tick) in ticks.enumerated() {
            let x = CGFloat(index) * stepX
            let y = centerY - (tick * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        return points
    }
    
    /// Build chart points with gradient segments for Canvas rendering
    /// Each segment includes progress for opacity/thickness gradients
    static func buildGradientSegments(
        ticks: [CGFloat],
        stepX: CGFloat,
        centerY: CGFloat,
        scaleFactor: CGFloat
    ) -> [(from: CGPoint, to: CGPoint, progress: CGFloat)] {
        var segments: [(from: CGPoint, to: CGPoint, progress: CGFloat)] = []
        guard ticks.count > 1 else { return segments }
        
        for i in 1..<ticks.count {
            let progress = CGFloat(i) / CGFloat(ticks.count - 1)
            
            let x1 = CGFloat(i - 1) * stepX
            let y1 = centerY - (ticks[i - 1] * scaleFactor)
            let x2 = CGFloat(i) * stepX
            let y2 = centerY - (ticks[i] * scaleFactor)
            
            segments.append((
                from: CGPoint(x: x1, y: y1),
                to: CGPoint(x: x2, y: y2),
                progress: progress
            ))
        }
        
        return segments
    }
}
