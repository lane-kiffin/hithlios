import SwiftUI

struct LeaderboardView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var supabase = SupabaseManager.shared
    
    @State private var selectedTab: LeaderboardTab = .volume
    @State private var leaderboardData: [LeaderboardEntry] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    enum LeaderboardTab: String, CaseIterable {
        case volume = "Volume"
        case pnl = "PNL"
        case spins = "Spins"
    }
    
    var body: some View {
        ZStack {
            // Background
            ProfileBackground()
            
            VStack(spacing: 0) {
                // Header
                header
                
                // Tab selector
                tabSelector
                
                // Content
                if isLoading {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(1.2)
                    Spacer()
                } else if let error = errorMessage {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "wifi.slash")
                            .font(.system(size: 40))
                            .foregroundColor(.white.opacity(0.5))
                        Text(error)
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                        
                        Button(action: { loadLeaderboard() }) {
                            Text("Retry")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.black)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 10)
                                .background(
                                    Capsule()
                                        .fill(Color.white)
                                )
                        }
                    }
                    .padding()
                    Spacer()
                } else if leaderboardData.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "trophy")
                            .font(.system(size: 50))
                            .foregroundColor(.white.opacity(0.3))
                        Text("No players yet")
                            .font(.system(size: 16, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                        Text("Be the first to spin!")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.4))
                    }
                    Spacer()
                } else {
                    // Leaderboard list
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 8) {
                            // Top 3 podium
                            if leaderboardData.count >= 3 {
                                podiumView
                                    .padding(.bottom, 16)
                            }
                            
                            // Rest of leaderboard (skip top 3 if podium is shown)
                            let startIndex = leaderboardData.count >= 3 ? 3 : 0
                            ForEach(Array(leaderboardData.dropFirst(startIndex))) { entry in
                                LeaderboardRow(entry: entry, selectedTab: selectedTab)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .onAppear {
            loadLeaderboard()
        }
        .onChange(of: selectedTab) { _ in
            loadLeaderboard()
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
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.1))
                    )
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.yellow)
                
                Text("Leaderboard")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            // Refresh button
            Button(action: {
                HapticManager.shared.buttonPress()
                loadLeaderboard()
            }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.1))
                    )
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 16)
    }
    
    // MARK: - Tab Selector
    private var tabSelector: some View {
        HStack(spacing: 8) {
            ForEach(LeaderboardTab.allCases, id: \.self) { tab in
                Button(action: {
                    HapticManager.shared.selectionChanged()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedTab = tab
                    }
                }) {
                    Text(tab.rawValue)
                        .font(.system(size: 14, weight: selectedTab == tab ? .bold : .medium, design: .rounded))
                        .foregroundColor(selectedTab == tab ? .black : .white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selectedTab == tab ? Color.white : Color.white.opacity(0.08))
                        )
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
    }
    
    // MARK: - Podium View
    private var podiumView: some View {
        HStack(alignment: .bottom, spacing: 8) {
            // 2nd place
            if leaderboardData.count > 1 {
                PodiumItem(entry: leaderboardData[1], place: 2, height: 100, selectedTab: selectedTab)
            }
            
            // 1st place
            if leaderboardData.count > 0 {
                PodiumItem(entry: leaderboardData[0], place: 1, height: 130, selectedTab: selectedTab)
            }
            
            // 3rd place
            if leaderboardData.count > 2 {
                PodiumItem(entry: leaderboardData[2], place: 3, height: 80, selectedTab: selectedTab)
            }
        }
        .padding(.top, 20)
    }
    
    // MARK: - Load Leaderboard
    private func loadLeaderboard() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let entries: [LeaderboardEntry]
                switch selectedTab {
                case .volume:
                    entries = try await supabase.fetchLeaderboardByVolume()
                case .pnl:
                    entries = try await supabase.fetchLeaderboardByPnl()
                case .spins:
                    entries = try await supabase.fetchLeaderboardBySpins()
                }
                
                await MainActor.run {
                    leaderboardData = entries
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Failed to load leaderboard"
                    isLoading = false
                }
            }
        }
    }
}

// MARK: - Podium Item
struct PodiumItem: View {
    let entry: LeaderboardEntry
    let place: Int
    let height: CGFloat
    let selectedTab: LeaderboardView.LeaderboardTab
    
    private var medalColor: Color {
        switch place {
        case 1: return .yellow
        case 2: return Color(white: 0.75)
        case 3: return Color(red: 0.8, green: 0.5, blue: 0.2)
        default: return .gray
        }
    }
    
    var body: some View {
        VStack(spacing: 8) {
            // Profile image
            ZStack {
                if let imageUrl = entry.profileImageUrl,
                   let url = URL(string: imageUrl) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.white.opacity(0.15))
                    }
                    .frame(width: place == 1 ? 60 : 50, height: place == 1 ? 60 : 50)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.15))
                        .frame(width: place == 1 ? 60 : 50, height: place == 1 ? 60 : 50)
                    
                    Text(String(entry.displayName.prefix(1)).uppercased())
                        .font(.system(size: place == 1 ? 24 : 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                
                // Medal badge
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(medalColor)
                                .frame(width: 22, height: 22)
                            
                            Text("\(place)")
                                .font(.system(size: 12, weight: .black))
                                .foregroundColor(place == 1 ? .black : .white)
                        }
                    }
                }
                .frame(width: place == 1 ? 60 : 50, height: place == 1 ? 60 : 50)
            }
            
            // Username
            Text(entry.displayName)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
            
            // Podium stand
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(
                        colors: [medalColor.opacity(0.4), medalColor.opacity(0.2)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: height)
                .overlay(
                    VStack(spacing: 2) {
                        Text(formatValue(for: entry))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        
                        Text(selectedTab.rawValue.lowercased())
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .padding(.top, 8),
                    alignment: .top
                )
        }
        .frame(maxWidth: .infinity)
    }
    
    private func formatValue(for entry: LeaderboardEntry) -> String {
        switch selectedTab {
        case .volume:
            return formatCurrency(entry.totalVolume)
        case .pnl:
            let prefix = entry.totalPnl >= 0 ? "+" : ""
            return prefix + formatCurrency(entry.totalPnl)
        case .spins:
            return "\(entry.totalSpins)"
        }
    }
    
    private func formatCurrency(_ value: Double) -> String {
        if value >= 1000000 {
            return "$\(String(format: "%.1fM", value / 1000000))"
        } else if value >= 1000 {
            return "$\(String(format: "%.1fK", value / 1000))"
        }
        return "$\(String(format: "%.0f", value))"
    }
}

// MARK: - Leaderboard Row
struct LeaderboardRow: View {
    let entry: LeaderboardEntry
    let selectedTab: LeaderboardView.LeaderboardTab
    
    var body: some View {
        HStack(spacing: 12) {
            // Rank
            Text("#\(entry.rank)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
                .frame(width: 35)
            
            // Profile image
            ZStack {
                if let imageUrl = entry.profileImageUrl,
                   let url = URL(string: imageUrl) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Circle()
                            .fill(Color.white.opacity(0.1))
                    }
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 40, height: 40)
                    
                    Text(String(entry.displayName.prefix(1)).uppercased())
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            
            // Username
            Text(entry.displayName)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
            
            Spacer()
            
            // Stats based on selected tab
            VStack(alignment: .trailing, spacing: 2) {
                switch selectedTab {
                case .volume:
                    Text(formatValue(entry.totalVolume))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("volume")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    
                case .pnl:
                    Text("\(entry.totalPnl >= 0 ? "+" : "")\(formatValue(entry.totalPnl))")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(entry.totalPnl >= 0 ? .green : .red)
                    Text("profit")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    
                case .spins:
                    Text("\(entry.totalSpins)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("spins")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.black.opacity(0.35))
                
                RoundedRectangle(cornerRadius: 14)
                    .fill(.ultraThinMaterial)
                    .opacity(0.15)
                
                RoundedRectangle(cornerRadius: 14)
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.04), location: 0),
                                .init(color: Color.clear, location: 0.3)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        )
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
    
    private func formatValue(_ value: Double) -> String {
        if value >= 1000000 {
            return "$\(String(format: "%.1fM", value / 1000000))"
        } else if value >= 1000 {
            return "$\(String(format: "%.1fK", value / 1000))"
        }
        return "$\(String(format: "%.0f", value))"
    }
}

#Preview {
    LeaderboardView()
}
