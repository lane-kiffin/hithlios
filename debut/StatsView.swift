import SwiftUI

struct StatsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var supabase = SupabaseManager.shared
    
    private var profile: UserProfile? { supabase.currentProfile }
    
    var body: some View {
        ZStack {
            ProfileBackground()
            
            VStack(spacing: 0) {
                header
                    .padding(.top, 10)
                
                overviewCard
                    .padding(.top, 16)
                
                compactStatsGrid
                    .padding(.top, 12)
                
                performanceCard
                    .padding(.top, 12)
                
                Spacer()
            }
        }
    }
    
    // MARK: - Header
    private var header: some View {
        HStack {
            Button(action: {
                HapticManager.shared.buttonPress()
                dismiss()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }
            
            Spacer()
            
            Text("Stats")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Overview Card (Compact)
    private var overviewCard: some View {
        let pnl = profile?.totalPnl ?? 0
        let pnlColor: Color = pnl >= 0 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
        
        return VStack(spacing: 12) {
            VStack(spacing: 2) {
                Text("Total PNL")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                
                Text(formatPNL(pnl))
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundColor(pnlColor)
            }
            
            // Quick stats row
            HStack(spacing: 0) {
                quickStat(title: "Spins", value: "\(profile?.totalSpins ?? 0)")
                Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1, height: 35)
                quickStat(title: "Win Rate", value: calculateWinRate())
                Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1, height: 35)
                quickStat(title: "Volume", value: formatCompact(profile?.totalVolume ?? 0))
            }
        }
        .padding(16)
        .background(cardBackground)
        .padding(.horizontal, 20)
    }
    
    private func quickStat(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(title)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Compact Stats Grid
    private var compactStatsGrid: some View {
        let pnl = profile?.totalPnl ?? 0
        let pnlColor: Color = pnl >= 0 ? .green : .red
        
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            MiniStatCard(title: "Volume", value: formatCompact(profile?.totalVolume ?? 0), color: .blue)
            MiniStatCard(title: "Best Win", value: formatCompact(profile?.biggestWin ?? 0), color: .yellow)
            MiniStatCard(title: "Worst", value: "-" + formatCompact(abs(profile?.biggestLoss ?? 0)), color: .red)
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Performance Card (Compact)
    private var performanceCard: some View {
        let wins = profile?.wins ?? 0
        let losses = profile?.losses ?? 0
        let xp = profile?.xp ?? 0
        let progress = Double(xp % 1000) / 1000.0
        let level = xp / 1000 + 1
        
        return VStack(spacing: 12) {
            // Win/Loss section
            VStack(spacing: 6) {
                HStack {
                    Text("Wins \(wins)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.green)
                    Spacer()
                    Text("Losses \(losses)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.red)
                }
                
                WinLossBar(wins: wins, losses: losses)
                    .frame(height: 16)
            }
            
            Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1)
            
            // XP section
            VStack(spacing: 4) {
                HStack {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.yellow)
                    Text("Level \(level)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Text("\(xp) XP")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.yellow)
                }
                
                XPBar(progress: progress)
                    .frame(height: 6)
            }
        }
        .padding(14)
        .background(cardBackground)
        .padding(.horizontal, 20)
    }
    
    // MARK: - Card Background (shadow-based, no borders)
    private var cardBackground: some View {
        ZStack {
            // Base dark fill
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.45))
            
            // Frosted glass layer
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .opacity(0.25)
            
            // Inner top highlight (light catch effect)
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.05), location: 0),
                            .init(color: Color.clear, location: 0.25)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 8)
    }
    
    // MARK: - Helpers
    private func formatCurrency(_ value: Double) -> String {
        if value >= 1000000 {
            return "$\(String(format: "%.1fM", value / 1000000))"
        } else if value >= 1000 {
            return "$\(String(format: "%.1fK", value / 1000))"
        }
        return "$\(String(format: "%.2f", value))"
    }
    
    private func formatCompact(_ value: Double) -> String {
        if value >= 1000000 {
            return "\(String(format: "%.1fM", value / 1000000))"
        } else if value >= 1000 {
            return "\(String(format: "%.1fK", value / 1000))"
        }
        return "\(String(format: "%.0f", value))"
    }
    
    private func formatPNL(_ value: Double) -> String {
        let prefix = value >= 0 ? "+" : ""
        return prefix + formatCurrency(value)
    }
    
    private func calculateWinRate() -> String {
        let total = (profile?.wins ?? 0) + (profile?.losses ?? 0)
        guard total > 0 else { return "0%" }
        let rate = Double(profile?.wins ?? 0) / Double(total) * 100
        return "\(String(format: "%.1f", rate))%"
    }
}

// MARK: - Mini Stat Card
struct MiniStatCard: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(title)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(color.opacity(0.15))
        )
    }
}

// MARK: - Win/Loss Bar
struct WinLossBar: View {
    let wins: Int
    let losses: Int
    
    var body: some View {
        GeometryReader { geo in
            let total = max(wins + losses, 1)
            let winWidth = geo.size.width * CGFloat(wins) / CGFloat(total)
            
            HStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.green)
                    .frame(width: max(winWidth, 4))
                
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.red)
            }
        }
    }
}

// MARK: - XP Bar
struct XPBar: View {
    let progress: Double
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.1))
                
                RoundedRectangle(cornerRadius: 4)
                    .fill(
                        LinearGradient(
                            colors: [.yellow, .orange],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: geo.size.width * CGFloat(progress))
            }
        }
    }
}

#Preview {
    StatsView()
}
