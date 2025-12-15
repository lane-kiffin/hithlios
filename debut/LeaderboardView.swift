import SwiftUI

struct LeaderboardView: View {
    @Environment(\.dismiss) var dismiss
    @State private var entries: [LeaderboardEntry] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    private let accentGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let accentRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    
    var body: some View {
        ZStack {
            // Background
            ProfileBackground()
            
            VStack(spacing: 0) {
                // Header
                header
                
                if isLoading {
                    // Skeleton loading state
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(0..<10, id: \.self) { _ in
                                SkeletonRow()
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 40)
                    }
                } else if let error = errorMessage {
                    Spacer()
                    errorView(message: error)
                    Spacer()
                } else if entries.isEmpty {
                    Spacer()
                    emptyView
                    Spacer()
                } else {
                    // Leaderboard list
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(entries) { entry in
                                leaderboardRow(entry: entry)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .onAppear {
            fetchLeaderboard()
        }
    }
    
    // MARK: - Fetch Data
    private func fetchLeaderboard() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                // Fetch from Supabase - this contains all recorded trade stats
                let supabaseEntries = try await SupabaseManager.shared.fetchLeaderboard(limit: 50, offset: 0)
                
                await MainActor.run {
                    if supabaseEntries.isEmpty {
                        // Fallback to backend if Supabase is empty (for backwards compatibility)
                        Task {
                            do {
                                let response = try await BackendAPIManager.shared.fetchLeaderboard(limit: 50, offset: 0)
                                await MainActor.run {
                                    self.entries = response.leaderboard
                                    self.isLoading = false
                                }
                            } catch {
                                await MainActor.run {
                                    self.entries = []
                                    self.isLoading = false
                                }
                            }
                        }
                    } else {
                        self.entries = supabaseEntries
                        self.isLoading = false
                    }
                }
            } catch {
                // Fallback to backend if Supabase fails
                do {
                    let response = try await BackendAPIManager.shared.fetchLeaderboard(limit: 50, offset: 0)
                    await MainActor.run {
                        self.entries = response.leaderboard
                        self.isLoading = false
                    }
                } catch {
                    await MainActor.run {
                        self.errorMessage = "Failed to load leaderboard"
                        self.isLoading = false
                    }
                }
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
                fetchLeaderboard()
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
    
    // MARK: - Leaderboard Row
    private func leaderboardRow(entry: LeaderboardEntry) -> some View {
        // Use actual PNL from Supabase (no 10x multiplier needed)
        let displayPnl = entry.realizedPnl
        let isProfitable = displayPnl >= 0
        let pnlColor = isProfitable ? accentGreen : accentRed
        
        return HStack(spacing: 12) {
            // Rank
            ZStack {
                if entry.rank <= 3 {
                    Circle()
                        .fill(rankColor(for: entry.rank))
                        .frame(width: 36, height: 36)
                        .shadow(color: rankColor(for: entry.rank).opacity(0.4), radius: 6, x: 0, y: 2)
                    Text("\(entry.rank)")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(.black)
                } else {
                    Text("\(entry.rank)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .frame(width: 36)
                }
            }
            
            // Profile Image (if available)
            if let imageUrl = entry.profileImageUrl {
                AsyncProfileImage(imageUrl: imageUrl, size: 40, initial: String(entry.displayName.prefix(1).uppercased()))
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.2),
                                Color.white.opacity(0.1)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 40, height: 40)
                    .overlay(
                        Text(String(entry.displayName.prefix(1).uppercased()))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    )
            }
            
            // Name and Stats
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.displayName)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                // Volume and # of spins after username
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Image(systemName: "dollarsign.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                        Text("$\(formatVolume(entry.totalVolume))")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                        Text("\(entry.totalTrades) spins")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
            }
            
            Spacer()
            
            // PNL
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", displayPnl))")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(pnlColor)
                    .shadow(color: pnlColor.opacity(0.3), radius: 2, x: 0, y: 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.35))
                
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
                    .opacity(0.2)
                
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.06),
                                Color.white.opacity(0.02)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                // Highlight for top 3
                if entry.rank <= 3 {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                colors: [
                                    rankColor(for: entry.rank).opacity(0.2),
                                    rankColor(for: entry.rank).opacity(0.05),
                                    Color.clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(
                                    rankColor(for: entry.rank).opacity(0.3),
                                    lineWidth: 1
                                )
                        )
                }
            }
        )
        .shadow(color: Color.black.opacity(0.2), radius: 6, x: 0, y: 3)
    }
    
    // MARK: - Helpers
    private func rankColor(for rank: Int) -> Color {
        switch rank {
        case 1: return Color(red: 1.0, green: 0.84, blue: 0) // Gold
        case 2: return Color(red: 0.75, green: 0.75, blue: 0.75) // Silver
        case 3: return Color(red: 0.8, green: 0.5, blue: 0.2) // Bronze
        default: return .clear
        }
    }
    
    private func formatVolume(_ volume: Double) -> String {
        if volume >= 1_000_000 {
            return String(format: "%.1fM", volume / 1_000_000)
        } else if volume >= 1_000 {
            return String(format: "%.1fK", volume / 1_000)
        } else {
            return String(format: "%.0f", volume)
        }
    }
    
    // MARK: - Error View
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundColor(.orange.opacity(0.7))
            
            Text("Failed to load")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text(message)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            
            Button(action: {
                HapticManager.shared.buttonPress()
                fetchLeaderboard()
            }) {
                Text("Retry")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.black)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(accentGreen)
                    .cornerRadius(10)
            }
            .padding(.top, 8)
        }
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.3))
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(.ultraThinMaterial)
                        .opacity(0.2)
                )
        )
        .padding(.horizontal, 32)
    }
    
    // MARK: - Empty View
    private var emptyView: some View {
        VStack(spacing: 16) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 50))
                .foregroundColor(.yellow.opacity(0.5))
            
            Text("No traders yet")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text("Be the first to make a trade\nand claim the top spot!")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.3))
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(.ultraThinMaterial)
                        .opacity(0.2)
                )
        )
        .padding(.horizontal, 32)
    }
}

#Preview {
    LeaderboardView()
}