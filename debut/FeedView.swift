import SwiftUI

// MARK: - Feed Entry Model
struct FeedEntry: Identifiable {
    let id: String
    let username: String?
    let walletAddress: String
    let unrealizedPnl: Double
    let pnlPercent: Double
    let collateral: Double
    let openedAt: Int64
    var profileImageUrl: String?
    
    var displayName: String {
        if let name = username, !name.isEmpty {
            return name
        }
        return String(walletAddress.prefix(6)) + "..." + String(walletAddress.suffix(4))
    }
    
    var timeAgo: String {
        let seconds = (Date().timeIntervalSince1970 * 1000 - Double(openedAt)) / 1000
        if seconds < 60 {
            return "\(Int(seconds))s"
        } else if seconds < 3600 {
            return "\(Int(seconds / 60))m"
        } else if seconds < 86400 {
            return "\(Int(seconds / 3600))h"
        } else {
            return "\(Int(seconds / 86400))d"
        }
    }
}

// MARK: - Feed View
struct FeedView: View {
    @Environment(\.dismiss) var dismiss
    var privyManager: PrivyManager? = nil
    @State private var entries: [FeedEntry] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var isRefreshing = false
    
    // Premium color palette (matching Leaderboard)
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let lossRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    private let accentCyan = Color(red: 0.3, green: 0.85, blue: 1.0)
    
    private var currentUserWallet: String? {
        privyManager?.embeddedWalletAddress?.lowercased()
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
                    // Live Feed
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 6, pinnedViews: [.sectionHeaders]) {
                            // Section header
                            HStack {
                                // Live indicator
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(profitGreen)
                                        .frame(width: 6, height: 6)
                                        .overlay(
                                            Circle()
                                                .fill(profitGreen.opacity(0.4))
                                                .frame(width: 12, height: 12)
                                                .blur(radius: 4)
                                        )
                                    
                                    Text("LIVE TRADES")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .tracking(2)
                                        .foregroundColor(.white.opacity(0.35))
                                }
                                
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
                            
                            // All live trades
                            ForEach(entries) { entry in
                                feedRow(entry: entry)
                                    .padding(.horizontal, 16)
                            }
                        }
                        .padding(.bottom, 40)
                    }
                    .refreshable {
                        await refreshFeed()
                    }
                }
            }
        }
        .onAppear {
            fetchFeed()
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
            
            // Title with live indicator
            HStack(spacing: 8) {
                Circle()
                    .fill(profitGreen)
                    .frame(width: 8, height: 8)
                    .modifier(PulsingAnimation())
                
                Text("FEED")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.4))
            }
            
            Spacer()
            
            Button(action: {
                HapticManager.shared.buttonPress()
                fetchFeed()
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
    
    // MARK: - Feed Row
    private func feedRow(entry: FeedEntry) -> some View {
        let isProfitable = entry.unrealizedPnl >= 0
        let pnlColor = isProfitable ? profitGreen : lossRed
        let isYou = isCurrentUser(entry)
        
        return HStack(spacing: 12) {
            // Avatar
            profileAvatar(entry: entry, size: 42)
                .overlay(
                    Circle()
                        .stroke(isYou ? profitGreen.opacity(0.5) : Color.clear, lineWidth: 2)
                )
            
            // Name + time
            VStack(alignment: .leading, spacing: 4) {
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
                }
                
                HStack(spacing: 6) {
                    // Time ago
                    HStack(spacing: 3) {
                        Image(systemName: "clock")
                            .font(.system(size: 8))
                            .foregroundColor(.white.opacity(0.3))
                        Text(entry.timeAgo + " ago")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.3))
                    }
                    
                    // Bet size (collateral)
                    HStack(spacing: 2) {
                        Image(systemName: "dollarsign.circle.fill")
                            .font(.system(size: 8))
                            .foregroundColor(accentCyan.opacity(0.5))
                        Text("$\(formatAmount(entry.collateral))")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.35))
                    }
                }
            }
            
            Spacer()
            
            // PNL display
            VStack(alignment: .trailing, spacing: 4) {
                // Dollar PNL
                Text("\(isProfitable ? "+" : "")$\(formatPNL(entry.unrealizedPnl))")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(pnlColor)
                
                // Percent PNL
                HStack(spacing: 3) {
                    Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(pnlColor.opacity(0.7))
                    
                    Text("\(isProfitable ? "+" : "")\(String(format: "%.1f", entry.pnlPercent))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(pnlColor.opacity(0.8))
                }
            }
            
            // Live pulse indicator
            Circle()
                .fill(pnlColor)
                .frame(width: 6, height: 6)
                .modifier(PulsingAnimation())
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
    
    // MARK: - Profile Avatar
    private func profileAvatar(entry: FeedEntry, size: CGFloat) -> some View {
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
            
            Text("Loading live trades...")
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
                fetchFeed()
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
            
            Text("No active trades")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
            
            Text("Be the first to spin!")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.25))
        }
    }
    
    // MARK: - Helpers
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
    
    private func formatAmount(_ amount: Double) -> String {
        if amount >= 1_000_000 {
            return String(format: "%.1fM", amount / 1_000_000)
        } else if amount >= 1_000 {
            return String(format: "%.1fK", amount / 1_000)
        } else {
            return String(format: "%.0f", amount)
        }
    }
    
    private func isCurrentUser(_ entry: FeedEntry) -> Bool {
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
    private func fetchFeed() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let feedEntries = try await BackendAPIManager.shared.fetchLiveFeed()
                var enrichedEntries = feedEntries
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
    
    private func refreshFeed() async {
        isRefreshing = true
        HapticManager.shared.buttonPress()
        
        do {
            let feedEntries = try await BackendAPIManager.shared.fetchLiveFeed()
            var enrichedEntries = feedEntries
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
    
    private func enrichWithProfileImages(entries: [FeedEntry]) async -> [FeedEntry] {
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

// MARK: - Pulsing Animation Modifier
struct PulsingAnimation: ViewModifier {
    @State private var isPulsing = false
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isPulsing ? 1.3 : 1.0)
            .opacity(isPulsing ? 0.6 : 1.0)
            .animation(
                Animation.easeInOut(duration: 1.0)
                    .repeatForever(autoreverses: true),
                value: isPulsing
            )
            .onAppear {
                isPulsing = true
            }
    }
}

#Preview {
    FeedView()
}
