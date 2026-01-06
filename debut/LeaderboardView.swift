import SwiftUI

struct LeaderboardView: View {
    @Environment(\.dismiss) var dismiss
    var privyManager: PrivyManager? = nil
    @State private var entries: [LeaderboardEntry] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var isRefreshing = false
    
    // Colors - vibrant for PNL visibility
    private let profitGreen = Color(red: 0.2, green: 1.0, blue: 0.5)
    private let lossRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    private let goldColor = Color(red: 1.0, green: 0.84, blue: 0.0)
    private let silverColor = Color(red: 0.75, green: 0.75, blue: 0.8)
    private let bronzeColor = Color(red: 0.8, green: 0.5, blue: 0.2)
    
    private var currentUserWallet: String? {
        privyManager?.embeddedWalletAddress?.lowercased()
    }
    
    // Find current user's entry
    private var currentUserEntry: LeaderboardEntry? {
        entries.first { isCurrentUser($0) }
    }
    
    var body: some View {
        ZStack {
            // Gradient background like other screens
            LeaderboardBackground()
            
            VStack(spacing: 0) {
                header
                    .adaptiveModalFrame()
                
                if isLoading && !isRefreshing {
                    loadingView
                        .adaptiveModalFrame()
                } else if let error = errorMessage {
                    Spacer()
                    errorView(message: error)
                    Spacer()
                } else if entries.isEmpty {
                    Spacer()
                    emptyView
                    Spacer()
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: AdaptiveLayout.sectionSpacing) {
                            // Your Rank Card
                            yourRankCard
                                .adaptivePadding()
                                .padding(.top, AdaptiveLayout.fineScaled(8))
                            
                            // Top Traders Section
                            VStack(spacing: AdaptiveLayout.sectionSpacing) {
                                // Section header
                                sectionHeader
                                    .adaptivePadding()
                                
                                // Traders list in glass container
                                VStack(spacing: 0) {
                                    ForEach(entries) { entry in
                                        traderRow(entry: entry)
                                        
                                        if entry.id != entries.last?.id {
                                            Rectangle()
                                                .fill(Color.white.opacity(0.08))
                                                .frame(height: 1)
                                                .adaptivePadding()
                                        }
                                    }
                                }
                                .background(glassCardBackground)
                                .adaptivePadding()
                            }
                        }
                        .padding(.bottom, AdaptiveLayout.scaled(40))
                        .adaptiveModalFrame()
                    }
                    .refreshable {
                        await refreshLeaderboard()
                    }
                }
            }
        }
        .onAppear {
            fetchLeaderboard()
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
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                Image("HitOne-Logo-White 1")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 22)
                
                Text("Hit Makers")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            Button(action: {
                HapticManager.shared.buttonPress()
                fetchLeaderboard()
            }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.1)))
                    .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                    .animation(isRefreshing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: isRefreshing)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }
    
    // MARK: - Your Rank Card
    private var yourRankCard: some View {
        let entry = currentUserEntry
        let rank = entry?.rank
        let pnl = entry?.realizedPnl ?? 0
        let isProfitable = pnl >= 0
        let volume = entry?.totalVolume ?? 0
        let spins = entry?.totalTrades ?? 0
        let pnlColor = pnl == 0 ? Color.white.opacity(0.5) : (isProfitable ? profitGreen : lossRed)
        
        return HStack(spacing: 16) {
            // Profile pic
            if let entry = entry, let imageUrl = entry.profileImageUrl {
                AsyncProfileImage(imageUrl: imageUrl, size: 56, initial: String(entry.displayName.prefix(1).uppercased()))
            } else {
                Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 56, height: 56)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.white.opacity(0.5))
                    )
            }
            
            // Rank info
            VStack(alignment: .leading, spacing: 4) {
                Text("Your rank")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                
                HStack(spacing: 6) {
                    Text("#\(rank != nil ? "\(rank!)" : "–")")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    
                    if spins > 0 {
                        Text("•")
                            .foregroundColor(.white.opacity(0.4))
                        Text("\(spins) spins")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }
            
            Spacer()
            
            // PNL with glow effect for visibility
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(isProfitable ? "+" : "-")$\(formatPNL(pnl))")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(pnlColor)
                    .shadow(color: pnl != 0 ? pnlColor.opacity(0.6) : .clear, radius: 8)
                
                if volume > 0 {
                    Text("$\(formatVolume(volume)) vol")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                }
            }
        }
        .padding(16)
        .background(glassCardBackground)
    }
    
    // MARK: - Section Header
    private var sectionHeader: some View {
        HStack {
            Text("Top traders")
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
        }
    }
    
    // MARK: - Trader Row
    private func traderRow(entry: LeaderboardEntry) -> some View {
        let isProfitable = entry.realizedPnl >= 0
        let pnlColor: Color = isProfitable ? profitGreen : lossRed
        let isYou = isCurrentUser(entry)
        
        return HStack(spacing: 14) {
            // Rank badge
            rankBadge(rank: entry.rank)
                .frame(width: 32)
            
            // Profile pic
            profileAvatar(entry: entry, size: 48)
            
            // Name
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.displayName)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                if let username = entry.username, !username.isEmpty {
                    Text("@\(username)")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                        .lineLimit(1)
                } else {
                    Text("\(entry.totalTrades) spins")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                }
            }
            
            Spacer()
            
            // PNL & Volume - enhanced visibility
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(isProfitable ? "+" : "-")$\(formatPNL(entry.realizedPnl))")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(pnlColor)
                    .shadow(color: pnlColor.opacity(0.5), radius: 6)
                
                HStack(spacing: 6) {
                    if isYou {
                        Text("YOU")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundColor(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(profitGreen))
                    }
                    
                    Text("$\(formatVolume(entry.totalVolume)) vol")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isYou ? Color.white.opacity(0.08) : Color.clear)
        )
    }
    
    // MARK: - Rank Badge
    private func rankBadge(rank: Int) -> some View {
        Group {
            if rank <= 3 {
                // Trophy icon for top 3
                ZStack {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(rank == 1 ? goldColor : (rank == 2 ? silverColor : bronzeColor))
                        .shadow(color: (rank == 1 ? goldColor : (rank == 2 ? silverColor : bronzeColor)).opacity(0.5), radius: 4)
                    
                    Text("\(rank)")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundColor(rank == 1 ? .black : .white)
                        .offset(y: 3)
                }
            } else {
                // Simple number for others
                Text("\(rank).")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
            }
        }
    }
    
    // MARK: - Profile Avatar
    private func profileAvatar(entry: LeaderboardEntry, size: CGFloat) -> some View {
        Group {
            if let imageUrl = entry.profileImageUrl {
                AsyncProfileImage(imageUrl: imageUrl, size: size, initial: String(entry.displayName.prefix(1).uppercased()))
            } else {
                Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: size, height: size)
                    .overlay(
                        Text(String(entry.displayName.prefix(1).uppercased()))
                            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                    )
            }
        }
    }
    
    // MARK: - Loading View
    private var loadingView: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Skeleton for your rank
                HStack(spacing: 16) {
                    Circle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 56, height: 56)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 70, height: 12)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 50, height: 18)
                    }
                    
                    Spacer()
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 60, height: 20)
                }
                .padding(16)
                .background(glassCardBackground)
                .padding(.horizontal, 20)
                
                // Skeleton for list
                VStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { _ in
                        HStack(spacing: 14) {
                            Circle()
                                .fill(Color.white.opacity(0.1))
                                .frame(width: 24, height: 24)
                            
                            Circle()
                                .fill(Color.white.opacity(0.12))
                                .frame(width: 48, height: 48)
                            
                            VStack(alignment: .leading, spacing: 6) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.white.opacity(0.12))
                                    .frame(width: 100, height: 14)
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color.white.opacity(0.08))
                                    .frame(width: 70, height: 11)
                            }
                            
                            Spacer()
                            
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(0.12))
                                .frame(width: 70, height: 16)
                        }
                        .padding(.vertical, 14)
                        .padding(.horizontal, 20)
                    }
                }
                .background(glassCardBackground)
                .padding(.horizontal, 20)
            }
            .padding(.top, 8)
        }
    }
    
    // MARK: - Error View
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 32))
                .foregroundColor(.white.opacity(0.3))
            
            Text("Couldn't load")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.6))
            
            Button(action: {
                HapticManager.shared.buttonPress()
                fetchLeaderboard()
            }) {
                Text("Try Again")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.black)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.white))
            }
        }
    }
    
    // MARK: - Empty View
    private var emptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "trophy")
                .font(.system(size: 36))
                .foregroundColor(.white.opacity(0.3))
            
            Text("No traders yet")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
    }
    
    // MARK: - Glass Card Background
    private var glassCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.4))
            
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .opacity(0.3)
            
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.08), location: 0),
                            .init(color: Color.white.opacity(0.02), location: 0.5),
                            .init(color: Color.clear, location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            RoundedRectangle(cornerRadius: 20)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.15),
                            Color.white.opacity(0.05)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        }
        .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
        .shadow(color: Color.black.opacity(0.3), radius: 16, x: 0, y: 8)
    }
    
    // MARK: - Helpers
    private func formatVolume(_ volume: Double) -> String {
        if volume >= 1_000_000 {
            return String(format: "%.1fM", volume / 1_000_000)
        } else if volume >= 1_000 {
            return String(format: "%.1fK", volume / 1_000)
        } else {
            return String(format: "%.0f", volume)
        }
    }
    
    private func formatPNL(_ pnl: Double) -> String {
        let absPnl = abs(pnl)
        if absPnl >= 1_000_000 {
            return String(format: "%.2fM", absPnl / 1_000_000)
        } else if absPnl >= 1_000 {
            return String(format: "%.2fK", absPnl / 1_000)
        } else {
            return String(format: "%.2f", absPnl)
        }
    }
    
    private func isCurrentUser(_ entry: LeaderboardEntry) -> Bool {
        guard let wallet = currentUserWallet else { return false }
        let entryWallet = entry.walletAddress.lowercased()
        if entryWallet.contains("...") {
            let parts = entryWallet.split(separator: ".")
            if parts.count >= 2 {
                let prefix = String(parts[0])
                let suffix = String(parts.last ?? "")
                return wallet.hasPrefix(prefix) && wallet.hasSuffix(suffix)
            }
        }
        return wallet == entryWallet
    }
    
    // MARK: - Data Fetching
    private func fetchLeaderboard() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let response = try await BackendAPIManager.shared.fetchLeaderboard(limit: 50, offset: 0)
                var enrichedEntries = response.leaderboard
                enrichedEntries = await enrichWithProfileImages(entries: enrichedEntries)
                
                await MainActor.run {
                    self.entries = enrichedEntries
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = "Failed to load"
                    self.isLoading = false
                }
            }
        }
    }
    
    private func refreshLeaderboard() async {
        isRefreshing = true
        HapticManager.shared.buttonPress()
        
        do {
            let response = try await BackendAPIManager.shared.fetchLeaderboard(limit: 50, offset: 0)
            var enrichedEntries = response.leaderboard
            enrichedEntries = await enrichWithProfileImages(entries: enrichedEntries)
            
            await MainActor.run {
                self.entries = enrichedEntries
                self.isRefreshing = false
            }
        } catch {
            await MainActor.run {
                self.isRefreshing = false
            }
        }
    }
    
    private func enrichWithProfileImages(entries: [LeaderboardEntry]) async -> [LeaderboardEntry] {
        let usernames = entries.compactMap { $0.username }
        guard !usernames.isEmpty else { return entries }
        
        do {
            let profileImages = try await SupabaseManager.shared.fetchProfileImagesByUsername(usernames: usernames)
            var enrichedEntries = entries
            for i in 0..<enrichedEntries.count {
                if let username = enrichedEntries[i].username?.lowercased(),
                   let imageUrl = profileImages[username] {
                    enrichedEntries[i].profileImageUrl = imageUrl
                }
            }
            return enrichedEntries
        } catch {
            return entries
        }
    }
}

// MARK: - Leaderboard Background
struct LeaderboardBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                
                Image("gradient-1972")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.6),
                        Color.black.opacity(0.3),
                        Color.black.opacity(0.5)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
    }
}

#Preview {
    LeaderboardView()
}
