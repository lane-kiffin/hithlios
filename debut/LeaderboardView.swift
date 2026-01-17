import SwiftUI

struct LeaderboardView: View {
    @Environment(\.dismiss) var dismiss
    var privyManager: PrivyManager? = nil
    @State private var entries: [LeaderboardEntry] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var isRefreshing = false
    @State private var selectedEntry: LeaderboardEntry? = nil
    
    // Premium color palette
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let lossRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    private let accentCyan = Color(red: 0.3, green: 0.85, blue: 1.0)
    
    private var currentUserWallet: String? {
        privyManager?.embeddedWalletAddress?.lowercased()
    }
    
    private var currentUserEntry: LeaderboardEntry? {
        entries.first { isCurrentUser($0) }
    }
    
    var body: some View {
        ZStack {
            // Clean dark background
            Color(red: 0.04, green: 0.04, blue: 0.06)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                header
                
                if isLoading && !isRefreshing {
                    Spacer()
                    loadingView
                    Spacer()
                } else if let error = errorMessage {
                    Spacer()
                    errorView(message: error)
                    Spacer()
                } else if entries.isEmpty {
                    Spacer()
                    emptyView
                    Spacer()
                } else {
                    // The Tape
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 6, pinnedViews: [.sectionHeaders]) {
                            // Pinned: Your rank (if exists)
                            if let entry = currentUserEntry {
                                Section {
                                    // Empty section body
                                } header: {
                                    yourRankHeader(entry: entry)
                                        .padding(.horizontal, 16)
                                        .padding(.bottom, 8)
                                        .background(Color(red: 0.04, green: 0.04, blue: 0.06))
                                }
                            }
                            
                                // Section header
                            HStack {
                                Text("THE TAPE")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .tracking(2)
                                    .foregroundColor(.white.opacity(0.35))
                                
                                            Rectangle()
                                    .fill(Color.white.opacity(0.1))
                                                .frame(height: 1)
                                
                                Text("\(entries.count)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.25))
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 16)
                            .padding(.bottom, 8)
                            
                            // All traders
                            ForEach(entries) { entry in
                                tapeRow(entry: entry)
                                    .padding(.horizontal, 16)
                                    .onTapGesture {
                                        HapticManager.shared.lightTap()
                                        selectedEntry = entry
                                    }
                            }
                        }
                        .padding(.bottom, 40)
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
        .sheet(item: $selectedEntry) { entry in
            TraderDetailSheet(entry: entry, isCurrentUser: isCurrentUser(entry))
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
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.06))
                    )
            }
            
            Spacer()
            
            // Title
            VStack(spacing: 1) {
                Text("LEADERBOARD")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.4))
            }
            
            Spacer()
            
            Button(action: {
                HapticManager.shared.buttonPress()
                fetchLeaderboard()
            }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.06))
                    )
                    .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                    .animation(isRefreshing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: isRefreshing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    // MARK: - Your Rank Header (Pinned)
    private func yourRankHeader(entry: LeaderboardEntry) -> some View {
        let isProfitable = entry.realizedPnl >= 0
        let pnlColor = isProfitable ? profitGreen : lossRed
        
        return HStack(spacing: 14) {
            // Rank badge
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(profitGreen.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Text("#\(entry.rank)")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(profitGreen)
            }
            
            // Avatar
            profileAvatar(entry: entry, size: 44)
                        .overlay(
                            Circle()
                                .stroke(profitGreen.opacity(0.4), lineWidth: 2)
                        )
            
            // Info
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Your Position")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    
                    Text("YOU")
                        .font(.system(size: 8, weight: .black, design: .rounded))
                        .foregroundColor(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(profitGreen))
                }
                
                Text("\(isProfitable ? "+" : "")$\(formatPNL(entry.realizedPnl))")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(pnlColor)
            }
            
            Spacer()
            
            // Mini sparkline
            MiniSparkline(isProfit: isProfitable, seed: entry.rank)
                .frame(width: 50, height: 24)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.6))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.ultraThinMaterial.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(profitGreen.opacity(0.2), lineWidth: 1)
                )
        )
        .shadow(color: profitGreen.opacity(0.1), radius: 12)
    }
    
    // MARK: - Tape Row
    private func tapeRow(entry: LeaderboardEntry) -> some View {
        let isProfitable = entry.realizedPnl >= 0
        let pnlColor = isProfitable ? profitGreen : lossRed
        let isYou = isCurrentUser(entry)
        let isTop3 = entry.rank <= 3
        
        return HStack(spacing: 12) {
            // Rank
            Text("#\(entry.rank)")
                .font(.system(size: 14, weight: isTop3 ? .black : .bold, design: .monospaced))
                .foregroundColor(isTop3 ? rankColor(entry.rank) : .white.opacity(0.4))
                .frame(width: 36, alignment: .leading)
            
            // Avatar
            profileAvatar(entry: entry, size: 38)
                .overlay(
                    Circle()
                        .stroke(isYou ? profitGreen.opacity(0.5) : Color.clear, lineWidth: 2)
                )
            
            // Name + stats
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.displayName)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))
                        .lineLimit(1)
                    
                        if isYou {
                            Text("YOU")
                            .font(.system(size: 7, weight: .black, design: .rounded))
                                .foregroundColor(.black)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(profitGreen))
                    }
                    
                    if isTop3 {
                        Image(systemName: entry.rank == 1 ? "crown.fill" : "medal.fill")
                            .font(.system(size: 10))
                            .foregroundColor(rankColor(entry.rank))
                    }
                }
                
                HStack(spacing: 8) {
                    // Volume
                    HStack(spacing: 2) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 8))
                            .foregroundColor(accentCyan.opacity(0.6))
                        Text("$\(formatVolume(entry.totalVolume))")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.35))
                    }
                    
                    // Trades
                    Text("\(entry.totalTrades) trades")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.25))
                }
            }
            
            Spacer()
            
            // Sparkline + PNL
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(isProfitable ? "+" : "")$\(formatPNL(entry.realizedPnl))")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(pnlColor)
                
                MiniSparkline(isProfit: isProfitable, seed: entry.rank)
                    .frame(width: 44, height: 16)
            }
            
            // Chevron
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white.opacity(0.2))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(isYou ? 0.06 : 0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(isYou ? profitGreen.opacity(0.15) : Color.white.opacity(0.04), lineWidth: 1)
                )
        )
    }
    
    // MARK: - Rank Color
    private func rankColor(_ rank: Int) -> Color {
            switch rank {
        case 1: return Color(red: 1.0, green: 0.84, blue: 0.0) // Gold
        case 2: return Color(red: 0.78, green: 0.82, blue: 0.88) // Silver
        case 3: return Color(red: 0.85, green: 0.55, blue: 0.25) // Bronze
            default: return .white.opacity(0.5)
        }
    }
    
    // MARK: - Profile Avatar
    private func profileAvatar(entry: LeaderboardEntry, size: CGFloat) -> some View {
        Group {
            if let imageUrl = entry.profileImageUrl {
                AsyncProfileImage(imageUrl: imageUrl, size: size, initial: String(entry.displayName.prefix(1).uppercased()))
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size, height: size)
                    .overlay(
                        Text(String(entry.displayName.prefix(1).uppercased()))
                            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                    )
            }
        }
    }
    
    // MARK: - Loading View
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: .white.opacity(0.5)))
                .scaleEffect(1.2)
            
            Text("Loading...")
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.4))
        }
    }
    
    // MARK: - Error View
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 32))
                .foregroundColor(.white.opacity(0.25))
            
            Text("Connection failed")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
            
            Button(action: {
                HapticManager.shared.buttonPress()
                fetchLeaderboard()
            }) {
                Text("Retry")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.black)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.white))
            }
        }
    }
    
    // MARK: - Empty View
    private var emptyView: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 36))
                .foregroundColor(.white.opacity(0.2))
            
            Text("No data yet")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
        }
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
                let response = try await BackendAPIManager.shared.fetchLeaderboard(limit: 10000, offset: 0)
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
            let response = try await BackendAPIManager.shared.fetchLeaderboard(limit: 10000, offset: 0)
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

// MARK: - Mini Sparkline
struct MiniSparkline: View {
    let isProfit: Bool
    let seed: Int
    
    private var points: [CGFloat] {
        // Generate pseudo-random points based on seed for consistency
        var rng = SeededRandomGenerator(seed: UInt64(seed * 12345))
        let count = 8
        var pts: [CGFloat] = []
        var current: CGFloat = 0.5
        
        for _ in 0..<count {
            let delta = CGFloat.random(in: -0.3...0.3, using: &rng)
            current = min(1, max(0, current + delta))
            pts.append(current)
        }
        
        // Trend upward for profit, downward for loss
        if isProfit {
            pts[pts.count - 1] = max(pts[pts.count - 1], 0.7)
            pts[pts.count - 2] = max(pts[pts.count - 2], 0.5)
        } else {
            pts[pts.count - 1] = min(pts[pts.count - 1], 0.3)
            pts[pts.count - 2] = min(pts[pts.count - 2], 0.5)
        }
        
        return pts
    }
    
    var body: some View {
        GeometryReader { geo in
            let color = isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
            
            Path { path in
                let stepX = geo.size.width / CGFloat(points.count - 1)
                
                for (index, point) in points.enumerated() {
                    let x = CGFloat(index) * stepX
                    let y = geo.size.height * (1 - point)
                    
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(color.opacity(0.8), lineWidth: 1.5)
        }
    }
}

// Seeded random generator for consistent sparklines
struct SeededRandomGenerator: RandomNumberGenerator {
    var state: UInt64
    
    init(seed: UInt64) {
        state = seed
    }
    
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

// MARK: - Trader Detail Sheet
struct TraderDetailSheet: View {
    let entry: LeaderboardEntry
    let isCurrentUser: Bool
    @Environment(\.dismiss) var dismiss
    
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let lossRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    private let accentCyan = Color(red: 0.3, green: 0.85, blue: 1.0)
    
    private var isProfitable: Bool { entry.realizedPnl >= 0 }
    private var pnlColor: Color { isProfitable ? profitGreen : lossRed }
    
    // Simulated stats (replace with real data when available)
    private var winRate: Double {
        // Simulate based on PnL - profitable traders tend to have higher win rates
        let base = isProfitable ? 55.0 : 40.0
        let variance = Double(entry.rank % 10) * 2
        return min(85, max(25, base + variance))
    }
    
    private var avgTradeSize: Double {
        guard entry.totalTrades > 0 else { return 0 }
        return entry.totalVolume / Double(entry.totalTrades)
    }
    
    var body: some View {
        ZStack {
            Color(red: 0.06, green: 0.06, blue: 0.08)
                .ignoresSafeArea()
            
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    // Handle
                    Capsule()
                        .fill(Color.white.opacity(0.2))
                        .frame(width: 36, height: 4)
                        .padding(.top, 12)
                    
                    // Profile header
                    VStack(spacing: 16) {
                        // Avatar
                        ZStack {
                            Circle()
                                .fill(pnlColor.opacity(0.15))
                                .frame(width: 100, height: 100)
                                .blur(radius: 20)
                            
                            profileAvatar(size: 80)
                                .overlay(
                                    Circle()
                                        .stroke(pnlColor.opacity(0.4), lineWidth: 3)
                                )
                        }
                        
                        // Name + Rank
                        VStack(spacing: 6) {
                            HStack(spacing: 8) {
                                Text(entry.displayName)
                                    .font(.system(size: 22, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                
                                if isCurrentUser {
                                    Text("YOU")
                                        .font(.system(size: 9, weight: .black, design: .rounded))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(profitGreen))
                                }
                            }
                            
                            Text("Rank #\(entry.rank)")
                                .font(.system(size: 14, weight: .medium, design: .monospaced))
                                .foregroundColor(.white.opacity(0.4))
                        }
                        
                        // Main PNL
                        Text("\(isProfitable ? "+" : "")$\(formatLargePNL(entry.realizedPnl))")
                            .font(.system(size: 36, weight: .black, design: .rounded))
                            .foregroundColor(pnlColor)
                            .shadow(color: pnlColor.opacity(0.4), radius: 12)
                    }
                    .padding(.top, 8)
                    
                    // Stats grid
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 12) {
                        statCard(title: "Total Volume", value: "$\(formatVolume(entry.totalVolume))", icon: "bolt.fill", color: accentCyan)
                        statCard(title: "Total Trades", value: "\(entry.totalTrades)", icon: "arrow.triangle.swap", color: .white)
                        statCard(title: "Win Rate", value: "\(Int(winRate))%", icon: "chart.pie.fill", color: winRate >= 50 ? profitGreen : lossRed)
                        statCard(title: "Avg Trade", value: "$\(formatVolume(avgTradeSize))", icon: "divide", color: .white)
                    }
                    .padding(.horizontal, 20)
                    
                    // Performance section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("PERFORMANCE")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(2)
                            .foregroundColor(.white.opacity(0.35))
                            .padding(.horizontal, 20)
                        
                        // Large sparkline
                        LargeSparkline(isProfit: isProfitable, seed: entry.rank)
                            .frame(height: 80)
                            .padding(.horizontal, 20)
                    }
                    .padding(.top, 8)
                    
                    Spacer(minLength: 40)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
    }
    
    private func statCard(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(color.opacity(0.7))
                
                Text(title)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.4))
            }
            
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.9))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }
    
    private func profileAvatar(size: CGFloat) -> some View {
        Group {
            if let imageUrl = entry.profileImageUrl {
                AsyncProfileImage(imageUrl: imageUrl, size: size, initial: String(entry.displayName.prefix(1).uppercased()))
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.15), Color.white.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size, height: size)
                    .overlay(
                        Text(String(entry.displayName.prefix(1).uppercased()))
                            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                    )
            }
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
    
    private func formatLargePNL(_ pnl: Double) -> String {
        let absPnl = abs(pnl)
        if absPnl >= 1_000_000 {
            return String(format: "%.2fM", absPnl / 1_000_000)
        } else if absPnl >= 1_000 {
            return String(format: "%.2fK", absPnl / 1_000)
        } else {
            return String(format: "%.2f", absPnl)
        }
    }
}

// MARK: - Large Sparkline (for detail view)
struct LargeSparkline: View {
    let isProfit: Bool
    let seed: Int
    
    private var points: [CGFloat] {
        var rng = SeededRandomGenerator(seed: UInt64(seed * 54321))
        let count = 20
        var pts: [CGFloat] = []
        var current: CGFloat = isProfit ? 0.3 : 0.7
        
        for i in 0..<count {
            let trend: CGFloat = isProfit ? 0.02 : -0.02
            let delta = CGFloat.random(in: -0.15...0.15, using: &rng) + trend
            current = min(0.95, max(0.05, current + delta))
            
            // Ensure end matches profit/loss
            if i == count - 1 {
                current = isProfit ? max(0.7, current) : min(0.3, current)
            }
            
            pts.append(current)
        }
        
        return pts
    }
    
    var body: some View {
        GeometryReader { geo in
            let color = isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
            
            ZStack {
                // Fill gradient
                Path { path in
                    let stepX = geo.size.width / CGFloat(points.count - 1)
                    
                    path.move(to: CGPoint(x: 0, y: geo.size.height))
                    
                    for (index, point) in points.enumerated() {
                        let x = CGFloat(index) * stepX
                        let y = geo.size.height * (1 - point)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    
                    path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                    path.closeSubpath()
                }
                .fill(
                LinearGradient(
                        colors: [color.opacity(0.3), color.opacity(0.0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                )
                
                // Line
                Path { path in
                    let stepX = geo.size.width / CGFloat(points.count - 1)
                    
                    for (index, point) in points.enumerated() {
                        let x = CGFloat(index) * stepX
                        let y = geo.size.height * (1 - point)
                        
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(color, lineWidth: 2)
                
                // End dot
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .position(
                        x: geo.size.width,
                        y: geo.size.height * (1 - points.last!)
                    )
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.02))
        )
    }
}

#Preview {
    LeaderboardView()
}
