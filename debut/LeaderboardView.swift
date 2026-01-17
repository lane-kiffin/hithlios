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
    
    // MARK: - Your Rank Card (Enhanced with progress to next)
    private var yourRankCard: some View {
        let entry = currentUserEntry
        let rank = entry?.rank ?? 0
        let pnl = entry?.realizedPnl ?? 0
        let isProfitable = pnl >= 0
        let volume = entry?.totalVolume ?? 0
        let spins = entry?.totalTrades ?? 0
        let pnlColor = pnl == 0 ? Color.white.opacity(0.5) : (isProfitable ? profitGreen : lossRed)
        
        // Progress to next rank
        let progressToNext: (amount: Double, rank: Int)? = {
            guard rank > 1, rank <= entries.count else { return nil }
            let nextEntry = entries.first { $0.rank == rank - 1 }
            guard let next = nextEntry else { return nil }
            return (next.realizedPnl - pnl, rank - 1)
        }()
        
        return VStack(spacing: 12) {
            HStack(spacing: 16) {
                // Big rank number (hero)
                VStack(spacing: 2) {
                    Text("#\(rank > 0 ? "\(rank)" : "–")")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("YOUR RANK")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.4))
                }
                .frame(width: 70)
                
                // PNL (prominent, monospaced)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(isProfitable ? "+" : "-")$\(formatPNL(pnl))")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(pnlColor)
                        .shadow(color: pnl != 0 ? pnlColor.opacity(0.6) : .clear, radius: 10)
                    
                    HStack(spacing: 8) {
                        // Volume flex
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.cyan.opacity(0.7))
                            Text("$\(formatVolume(volume))")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        
                        if spins > 0 {
                            Text("•")
                                .foregroundColor(.white.opacity(0.3))
                            Text("\(spins) spins")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.4))
                        }
                    }
                }
                
                Spacer()
                
                // Profile pic
                if let entry = entry, let imageUrl = entry.profileImageUrl {
                    AsyncProfileImage(imageUrl: imageUrl, size: 52, initial: String(entry.displayName.prefix(1).uppercased()))
                        .overlay(
                            Circle()
                                .stroke(profitGreen.opacity(0.4), lineWidth: 2)
                        )
                        .shadow(color: profitGreen.opacity(0.3), radius: 8)
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.15))
                        .frame(width: 52, height: 52)
                        .overlay(
                            Image(systemName: "person.fill")
                                .font(.system(size: 22))
                                .foregroundColor(.white.opacity(0.5))
                        )
                }
            }
            
            // Progress to next rank (psychological hook)
            if let progress = progressToNext, progress.amount > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.cyan.opacity(0.7))
                    
                    Text("+$\(formatPNL(progress.amount)) to pass #\(progress.rank)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    
                    Spacer()
                }
                .padding(.top, 4)
            }
        }
        .padding(16)
        .background(
            ZStack {
                glassCardBackground
                
                // Subtle green glow for YOUR card
                RoundedRectangle(cornerRadius: 20)
                    .stroke(profitGreen.opacity(0.2), lineWidth: 1)
            }
        )
        .shadow(color: profitGreen.opacity(0.1), radius: 12)
    }
    
    // MARK: - Section Header (Competitive feel)
    private var sectionHeader: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.orange)
                
                Text("HALL OF LEGENDS")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .tracking(1.5)
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            Text("\(entries.count) traders")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
        }
    }
    
    // MARK: - Trader Row (New Hierarchy: Rank → PNL → Name → Volume)
    private func traderRow(entry: LeaderboardEntry) -> some View {
        let isProfitable = entry.realizedPnl >= 0
        let pnlColor: Color = isProfitable ? profitGreen : lossRed
        let isYou = isCurrentUser(entry)
        
        // Calculate progress to next rank
        let progressToNext: Double? = {
            guard entry.rank > 1, entry.rank <= entries.count else { return nil }
            let nextEntry = entries.first { $0.rank == entry.rank - 1 }
            guard let next = nextEntry else { return nil }
            return next.realizedPnl - entry.realizedPnl
        }()
        
        return HStack(spacing: 12) {
            // 1. RANK - Big, loud, the hero
            rankBadge(rank: entry.rank)
                .frame(width: 44)
            
            // 2. PNL - Bold, monospaced (moved before name)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(isProfitable ? "+" : "-")$\(formatPNL(entry.realizedPnl))")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(pnlColor)
                    .shadow(color: pnlColor.opacity(0.6), radius: 8)
                
                // Volume as secondary flex with icon
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.cyan.opacity(0.7))
                    Text("$\(formatVolume(entry.totalVolume))")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            
            Spacer()
            
            // 3. NAME + Avatar (de-emphasized)
            HStack(spacing: 10) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(entry.displayName)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.85))
                        .lineLimit(1)
                    
                    HStack(spacing: 6) {
                        if isYou {
                            Text("YOU")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(profitGreen)
                                        .shadow(color: profitGreen.opacity(0.6), radius: 6)
                                )
                        }
                        
                        Text("\(entry.totalTrades) spins")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.35))
                    }
                }
                
                profileAvatar(entry: entry, size: 40)
            }
        }
        .padding(.vertical, 10) // Tighter density
        .padding(.horizontal, 16)
        .background(
            // Enhanced YOU row background
            Group {
                if isYou {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(profitGreen.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(profitGreen.opacity(0.2), lineWidth: 1)
                        )
                        .shadow(color: profitGreen.opacity(0.15), radius: 8)
                } else {
                    Color.clear
                }
            }
        )
        .scaleEffect(isYou ? 1.02 : 1.0) // Slight scale for YOU
        
        // Progress hint overlay (how close to next rank)
        .overlay(alignment: .bottomTrailing) {
            if let progress = progressToNext, progress > 0, !isYou {
                Text("+$\(formatPNL(progress)) to pass")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.3))
                    .padding(.trailing, 16)
                    .padding(.bottom, 2)
            }
        }
    }
    
    // MARK: - Rank Badge (Prominent, the hero element)
    private func rankBadge(rank: Int) -> some View {
        let rankColor: Color = {
            switch rank {
            case 1: return goldColor
            case 2: return silverColor
            case 3: return bronzeColor
            default: return .white.opacity(0.5)
            }
        }()
        
        return Group {
            if rank <= 3 {
                // Trophy + large rank for top 3 with glow
                VStack(spacing: 2) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(rankColor)
                        .shadow(color: rankColor.opacity(0.8), radius: 8)
                        .shadow(color: rankColor.opacity(0.5), radius: 16)
                    
                    Text("#\(rank)")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(rankColor)
                        .shadow(color: rankColor.opacity(0.6), radius: 4)
                }
            } else if rank <= 10 {
                // Top 10 - prominent number
                Text("#\(rank)")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
            } else {
                // Everyone else - still visible but secondary
                Text("#\(rank)")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.4))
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
