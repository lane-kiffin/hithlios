import SwiftUI

enum AppTheme {
    static let assetAccent = Color(red: 1.0, green: 0.45, blue: 0.4)
    static let leverageAccent = Color(red: 1.0, green: 0.75, blue: 0.3)
    static let directionAccent = Color(red: 0.4, green: 0.85, blue: 1.0)
    static let profitGreen = Color.profitGreen
    static let lossRed = Color.lossRed
}

enum TradeFormatters {
    /// Display mark/mid price with magnitude-aware precision
    static func formatPrice(_ price: Double) -> String {
        formatMarkPrice(price)
    }
    
    static func formatMarkPrice(_ price: Double) -> String {
        guard price > 0, price.isFinite else { return "—" }
        
        if price >= 100_000 {
            return String(format: "$%.0f", price)
        }
        if price >= 10_000 {
            return String(format: "$%.1f", price)
        }
        if price >= 1_000 {
            return String(format: "$%.2f", price)
        }
        if price >= 1 {
            return String(format: "$%.4f", price)
        }
        if price >= 0.01 {
            return String(format: "$%.5f", price)
        }
        if price >= 0.0001 {
            return String(format: "$%.6f", price)
        }
        return String(format: "$%.8f", price)
    }
    
    /// Hyperliquid wire prices — strip trailing zeros (matches Python float_to_wire)
    static func formatWirePrice(_ price: Double) -> String {
        guard price > 0, price.isFinite else { return "0" }
        
        var formatted = String(format: "%.8f", price)
        if formatted == "-0.00000000" { formatted = "0.00000000" }
        
        if formatted.contains(".") {
            while formatted.hasSuffix("0") { formatted.removeLast() }
            if formatted.hasSuffix(".") { formatted.removeLast() }
        }
        return formatted
    }
    
    /// Hyperliquid order prices use up to 5 significant figures
    static func formatOrderPrice(_ price: Double) -> String {
        guard price > 0, price.isFinite else { return "0" }
        
        let magnitude = floor(log10(price))
        let scale = pow(10.0, 5.0 - 1.0 - magnitude)
        var rounded = (price * scale).rounded() / scale
        
        if rounded >= 100_000 {
            return String(format: "%.0f", rounded)
        }
        if rounded >= 1_000 {
            return String(format: "%.2f", rounded)
        }
        if rounded >= 1 {
            return String(format: "%.4f", rounded)
        }
        if rounded >= 0.01 {
            return String(format: "%.5f", rounded)
        }
        return String(format: "%.6f", rounded)
    }
    
    static func formatPNL(_ value: Double) -> String {
        let prefix = value >= 0 ? "+" : ""
        return "\(prefix)$\(String(format: "%.2f", abs(value)))"
    }
    
    static func formatPercent(_ value: Double) -> String {
        let prefix = value >= 0 ? "+" : ""
        return "\(prefix)\(String(format: "%.1f", value))%"
    }
}
