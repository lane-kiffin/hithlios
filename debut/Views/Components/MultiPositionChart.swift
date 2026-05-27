import SwiftUI

// MARK: - Aggregate PNL Display (portfolio-first hero)

struct AggregatePNLDisplay: View {
    let positions: [OpenPosition]
    let elapsedTime: TimeInterval
    
    private var totalPNL: Double {
        positions.reduce(0) { $0 + $1.pnl }
    }
    
    private var totalPrincipal: Double {
        positions.reduce(0) { $0 + $1.principal }
    }
    
    private var totalPNLPercent: Double {
        guard totalPrincipal > 0 else { return 0 }
        return (totalPNL / totalPrincipal) * 100
    }
    
    private var isProfitable: Bool { totalPNL >= 0 }
    
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private var formattedTime: String {
        let minutes = Int(elapsedTime) / 60
        let seconds = Int(elapsedTime) % 60
        let tenths = Int((elapsedTime.truncatingRemainder(dividingBy: 1)) * 10)
        if minutes > 0 {
            return String(format: "%d:%02d.%d", minutes, seconds, tenths)
        } else {
            return String(format: "%d.%ds", seconds, tenths)
        }
    }
    
    var body: some View {
        VStack(spacing: 4) {
            // Status row
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                    
                    Text(isProfitable ? "PORTFOLIO WINNING" : "PORTFOLIO LOSING")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(accentColor)
                }
                
                Spacer()
                
                HStack(spacing: 3) {
                    Image(systemName: "clock")
                        .font(.system(size: 10, weight: .semibold))
                    Text(formattedTime)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                }
                .foregroundColor(.white.opacity(0.5))
            }
            
            // Big PNL
            Text("\(totalPNL >= 0 ? "+" : "-")$\(String(format: "%.2f", abs(totalPNL)))")
                .font(.system(size: 48, weight: .black, design: .rounded))
                .foregroundColor(accentColor)
                .shadow(color: accentColor.opacity(0.4), radius: 12)
            
            // Percent
            HStack(spacing: 4) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 14, weight: .bold))
                Text(String(format: "%.1f%%", abs(totalPNLPercent)))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
            }
            .foregroundColor(accentColor.opacity(0.85))
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        AggregatePNLDisplay(
            positions: [],
            elapsedTime: 35.1
        )
    }
}
