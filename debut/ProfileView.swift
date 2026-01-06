import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    @ObservedObject var backend = BackendAPIManager.shared
    
    @State private var isEditingUsername = false
    @State private var editingUsername = ""
    @State private var isSavingUsername = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isUploadingImage = false
    @State private var profileImage: UIImage?
    @State private var isLoading = true
    @State private var currentProfile: UserProfileResponse?
    @State private var balanceInfo: BalanceInfo?
    @State private var wins: Int = 0
    @State private var losses: Int = 0
    
    var body: some View {
        ZStack {
            ProfileBackground()
            
            VStack(spacing: 0) {
                header
                    .padding(.top, AdaptiveLayout.fineScaled(10))
                    .adaptiveModalFrame()
                
                ScrollView(showsIndicators: false) {
                    if isLoading {
                        VStack(spacing: AdaptiveLayout.sectionSpacing) {
                            // Profile Card Skeleton
                            VStack(spacing: 20) {
                                SkeletonCircle(size: 100)
                                
                                SkeletonTextLine(width: 120, height: 18)
                                
                                SkeletonTextLine(width: 100, height: 12)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(24)
                            .background(cardBackground)
                            
                            // Account Info Skeleton
                            SkeletonCard()
                            
                            // Wallet Card Skeleton
                            VStack(spacing: 12) {
                                SkeletonTextLine(width: 60, height: 14)
                                HStack {
                                    SkeletonTextLine(width: 120, height: 14)
                                    Spacer()
                                    SkeletonView()
                                        .frame(width: 24, height: 24)
                                        .clipShape(Circle())
                                }
                            }
                            .padding(20)
                            .background(cardBackground)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 40)
                    } else {
                        VStack(spacing: AdaptiveLayout.sectionSpacing) {
                            // Profile Card (original v1)
                            profileCard

                            // Balance & P&L Card (side by side)
                            balanceAndPnLCard

                            // Quick Stats Row
                            quickStatsRow

                            // Performance Grid
                            performanceGrid

                            // Win/Loss Breakdown
                            winLossBreakdown

                            // Best Trade Card
                            if bestTrade > 0 {
                                bestTradeCard
                            }

                            // Wallet Address Footer
                            walletAddressFooter
                        }
                        .adaptivePadding()
                        .padding(.top, AdaptiveLayout.sectionSpacing)
                        .padding(.bottom, AdaptiveLayout.scaled(40))
                        .adaptiveModalFrame()
                    }
                }
            }
        }
        .onAppear {
            loadProfile()
        }
        .onChange(of: selectedPhoto) { oldValue, newItem in
            Task {
                await loadImage(from: newItem)
            }
        }
    }
    
    // MARK: - Load Profile
    private func loadProfile() {
        guard let userId = privyManager.userId else { return }
        
        Task {
            // Load backend profile, balance, and trade history
            do {
                async let profileTask = backend.fetchProfile()
                async let balanceTask = backend.fetchBalance()
                async let historyTask = backend.fetchHistory(limit: 1000, offset: 0) // Fetch all trades to calculate wins/losses
                
                let (backendProfile, balanceResponse, historyResponse) = try await (profileTask, balanceTask, historyTask)
                
                // Calculate wins and losses from trade history
                var winCount = 0
                var lossCount = 0
                
                for trade in historyResponse.trades {
                    if trade.realizedPnl > 0 {
                        winCount += 1
                    } else if trade.realizedPnl < 0 {
                        lossCount += 1
                    }
                }
                
                await MainActor.run {
                    currentProfile = backendProfile
                    balanceInfo = balanceResponse.balance
                    wins = winCount
                    losses = lossCount
                    
                    // Use username from backend profile
                    if let backendUsername = backendProfile.user.username, !backendUsername.isEmpty {
                        editingUsername = backendUsername
                    } else {
                        editingUsername = ""
                    }
                    
                    isLoading = false
                }
                
                // Fetch profile image from Supabase
                let walletAddress = backendProfile.user.walletAddress
                if !walletAddress.isEmpty {
                    await loadProfileImageFromSupabase(walletAddress: walletAddress)
                }
            } catch {
                print("⚠️ Failed to load profile data: \(error.localizedDescription)")
                await MainActor.run {
                    isLoading = false
                }
            }
        }
    }
    
    // MARK: - Load Image from URL
    private func loadImageFromURL(_ url: URL) async {
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            await MainActor.run {
                profileImage = UIImage(data: data)
            }
        } catch {
            print("Failed to load profile image: \(error)")
        }
    }
    
    // MARK: - Load Profile Image from Supabase
    private func loadProfileImageFromSupabase(walletAddress: String) async {
        print("🔍 ProfileView: Loading image for wallet: \(walletAddress)")
        print("🔍 ProfileView: Lowercased: \(walletAddress.lowercased())")
        
        do {
            let profileImages = try await SupabaseManager.shared.fetchProfileImages(walletAddresses: [walletAddress.lowercased()])
            
            print("📦 ProfileView: Got \(profileImages.count) images back")
            for (wallet, url) in profileImages {
                print("  - \(wallet): \(url)")
            }
            
            if let imageUrlString = profileImages[walletAddress.lowercased()],
               let imageUrl = URL(string: imageUrlString) {
                print("✅ ProfileView: Found image URL: \(imageUrlString)")
                await loadImageFromURL(imageUrl)
                print("✅ Profile image loaded from Supabase")
            } else {
                print("⚠️ ProfileView: No image found for wallet \(walletAddress.lowercased())")
            }
        } catch {
            print("❌ ProfileView: Failed to fetch profile image: \(error)")
        }
    }
    
    // MARK: - Load Image from PhotosPicker
    private func loadImage(from item: PhotosPickerItem?) async {
        guard let item = item else { return }
        
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            return
        }
        
        await MainActor.run {
            profileImage = image
        }
        
        // Upload to Supabase
        await uploadProfileImage(image)
    }
    
    // MARK: - Upload Profile Image
    private func uploadProfileImage(_ image: UIImage) async {
        guard let walletAddress = privyManager.embeddedWalletAddress else {
            print("⚠️ No wallet address for profile image upload")
            return
        }
        
        // Compress image
        guard let imageData = image.jpegData(compressionQuality: 0.7) else {
            print("⚠️ Failed to compress profile image")
            return
        }
        
        do {
            // Upload to Supabase storage and update users table
            let imageUrl = try await SupabaseManager.shared.uploadProfileImage(imageData, for: walletAddress)
            print("✅ Profile image uploaded and saved to Supabase: \(imageUrl)")
            
            // Update local state
            await MainActor.run {
                profileImage = image
            }
        } catch {
            print("❌ Failed to upload profile image: \(error.localizedDescription)")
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
            
            Text("Profile")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Profile Card
    private var profileCard: some View {
        VStack(spacing: 24) {
            // Avatar with edit button
            ZStack {
                // Profile Image or Initial with gradient border
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 120, height: 120)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.4),
                                            Color.white.opacity(0.1)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 3
                                )
                        )
                        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 4)
                } else {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.25),
                                    Color.white.opacity(0.1)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 120, height: 120)
                        .overlay(
                            Text(profileInitial)
                                .font(.system(size: 48, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        )
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.4),
                                            Color.white.opacity(0.1)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 3
                                )
                        )
                        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 4)
                }
                
                // Upload button overlay
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.black.opacity(0.8),
                                        Color.black.opacity(0.6)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 36, height: 36)
                            .shadow(color: Color.black.opacity(0.4), radius: 4, x: 0, y: 2)
                        
                        if isUploadingImage {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .offset(x: 42, y: 42)
            }
            
            // Username
            VStack(spacing: 8) {
                if isEditingUsername {
                    HStack(spacing: 12) {
                        TextField("Username", text: $editingUsername)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.white.opacity(0.15))
                                    .background(
                                        RoundedRectangle(cornerRadius: 14)
                                            .fill(.ultraThinMaterial)
                                            .opacity(0.2)
                                    )
                            )
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                        
                        Button(action: {
                            HapticManager.shared.buttonPress()
                            saveUsername()
                        }) {
                            if isSavingUsername {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .frame(width: 44, height: 44)
                            } else {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 0.2, green: 0.95, blue: 0.5),
                                                Color(red: 0.15, green: 0.85, blue: 0.4)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .clipShape(Circle())
                                    .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 8, x: 0, y: 4)
                            }
                        }
                        .disabled(isSavingUsername || editingUsername.isEmpty)
                        
                        Button(action: {
                            HapticManager.shared.buttonPress()
                            isEditingUsername = false
                            editingUsername = currentProfile?.user.username ?? ""
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 44, height: 44)
                                .background(
                                    LinearGradient(
                                        colors: [
                                            Color.red.opacity(0.8),
                                            Color.red.opacity(0.6)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(Circle())
                        }
                    }
                } else {
                    HStack(spacing: 12) {
                        Text(displayUsername)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                        
                        Button(action: {
                            HapticManager.shared.buttonPress()
                            editingUsername = currentProfile?.user.username ?? ""
                            isEditingUsername = true
                        }) {
                            Image(systemName: "pencil")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white.opacity(0.8))
                                .frame(width: 36, height: 36)
                                .background(
                                    Circle()
                                        .fill(Color.white.opacity(0.15))
                                        .background(
                                            Circle()
                                                .fill(.ultraThinMaterial)
                                                .opacity(0.2)
                                        )
                                )
                        }
                    }
                }
                
                // Wallet Address with copy button
                if let wallet = privyManager.embeddedWalletAddress {
                    HStack(spacing: 10) {
                        Image(systemName: "wallet.pass.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(Color.white.opacity(0.1))
                            )

                        Text(wallet.prefix(6) + "..." + wallet.suffix(4))
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.7))

                        Button(action: {
                            UIPasteboard.general.string = wallet
                            HapticManager.shared.selectionChanged()
                        }) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.5))
                                .frame(width: 28, height: 28)
                                .background(
                                    Circle()
                                        .fill(Color.white.opacity(0.08))
                                )
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.06))
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                            )
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(cardBackground)
    }
    
    // MARK: - Computed Properties
    private var displayUsername: String {
        // Use backend username, then wallet address
        if let username = currentProfile?.user.username, !username.isEmpty {
            return username
        }
        if let wallet = privyManager.embeddedWalletAddress {
            return String(wallet.prefix(6)) + "..." + String(wallet.suffix(4))
        }
        return "User"
    }
    
    private var profileInitial: String {
        if let username = currentProfile?.user.username, !username.isEmpty {
            return String(username.prefix(1).uppercased())
        }
        if let wallet = privyManager.embeddedWalletAddress {
            return String(wallet.prefix(1).uppercased())
        }
        return "?"
    }
    
    // MARK: - Save Username
    private func saveUsername() {
        guard let userId = privyManager.userId,
              !editingUsername.isEmpty,
              !isSavingUsername else { return }
        
        isSavingUsername = true
        
        Task {
            // Save to backend only
            do {
                let response = try await backend.updateUsername(editingUsername)
                await MainActor.run {
                    // Update just the username in the current profile
                    if var profile = currentProfile {
                        // Create updated user info with new username
                        let updatedUser = UserInfo(
                            userId: profile.user.userId,
                            walletAddress: profile.user.walletAddress,
                            username: response.user.username,
                            createdAt: profile.user.createdAt,
                            isNewUser: profile.user.isNewUser
                        )
                        currentProfile = UserProfileResponse(
                            success: profile.success,
                            user: updatedUser,
                            balance: profile.balance,
                            stats: profile.stats
                        )
                    }
                    isEditingUsername = false
                    isSavingUsername = false
                }
            } catch {
                print("⚠️ Failed to update username in backend: \(error)")
                await MainActor.run {
                    isEditingUsername = false
                    isSavingUsername = false
                }
            }
        }
    }
    
    // MARK: - Computed Properties for Stats
    private var totalPnL: Double { currentProfile?.balance.realizedPnl ?? 0 }
    private var balance: Double { currentProfile?.balance.available ?? 0 }
    private var tradingVolume: Double { currentProfile?.stats.totalVolume ?? 0 }
    private var totalTrades: Int { currentProfile?.stats.totalTrades ?? 0 }
    private var winRate: Double { totalTrades > 0 ? (Double(wins) / Double(totalTrades)) * 100 : 0 }
    private var bestTrade: Double { balanceInfo?.biggestWin ?? 0 }
    private var isProfitable: Bool { totalPnL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }

    // MARK: - Balance & P&L Card
    private var balanceAndPnLCard: some View {
        HStack(spacing: 12) {
            // Balance Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "dollarsign.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.6))
                    Text("Balance")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                }
                Text("$\(String(format: "%.2f", balance))")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(.ultraThinMaterial)
                            .opacity(0.2)
                    )
            )

            // P&L Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: isProfitable ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.6))
                    Text("Total P&L")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                }
                Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", totalPnL))")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [accentColor.opacity(0.15), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(.ultraThinMaterial)
                            .opacity(0.2)
                    )
            )
        }
    }

    // MARK: - Quick Stats Row
    private var quickStatsRow: some View {
        HStack(spacing: 12) {
            QuickStatPillView(icon: "chart.bar.fill", value: "\(totalTrades)", label: "Trades", color: .white)
            QuickStatPillView(
                icon: "percent",
                value: String(format: "%.0f%%", winRate),
                label: "Win Rate",
                color: winRate >= 50 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.6, blue: 0.3)
            )
            QuickStatPillView(icon: "dollarsign.circle.fill", value: formatVolume(tradingVolume), label: "Volume", color: .white)
        }
    }

    // MARK: - Performance Grid
    private var performanceGrid: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                Text("Performance Metrics")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                MetricCardView(
                    title: "Average P&L",
                    value: totalTrades > 0 ? formatCurrencyWithSign(totalPnL / Double(totalTrades)) : "$0",
                    icon: "chart.bar.xaxis",
                    color: totalPnL >= 0 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
                )

                MetricCardView(
                    title: "Win Streak",
                    value: "\(min(wins, 5))",
                    icon: "flame.fill",
                    color: Color(red: 1.0, green: 0.6, blue: 0.2)
                )

                MetricCardView(
                    title: "Avg Bet Size",
                    value: totalTrades > 0 ? "$\(formatCurrency(tradingVolume / Double(totalTrades)))" : "$0",
                    icon: "target",
                    color: Color(red: 0.6, green: 0.8, blue: 1.0)
                )

                MetricCardView(
                    title: "ROI",
                    value: String(format: "%.1f%%", balance > 0 ? (totalPnL / balance) * 100 : 0),
                    icon: "arrow.triangle.2.circlepath",
                    color: Color(red: 0.6, green: 0.4, blue: 1.0)
                )
            }
        }
        .padding(24)
        .background(cardBackground)
    }

    // MARK: - Win/Loss Breakdown
    private var winLossBreakdown: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "chart.pie.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                Text("Win/Loss Breakdown")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
            }

            HStack(spacing: 16) {
                WinLossCardView(
                    count: wins, label: "Wins", icon: "checkmark.circle.fill",
                    color: Color(red: 0.2, green: 0.95, blue: 0.5),
                    percentage: totalTrades > 0 ? (Double(wins) / Double(totalTrades)) * 100 : 0
                )
                WinLossCardView(
                    count: losses, label: "Losses", icon: "xmark.circle.fill",
                    color: Color(red: 1.0, green: 0.35, blue: 0.35),
                    percentage: totalTrades > 0 ? (Double(losses) / Double(totalTrades)) * 100 : 0
                )
            }

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.1))
                    RoundedRectangle(cornerRadius: 6)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.2, green: 0.95, blue: 0.5), Color(red: 0.1, green: 0.8, blue: 0.4)],
                                startPoint: .leading, endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * CGFloat(totalTrades > 0 ? Double(wins) / Double(totalTrades) : 0))
                        .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5), radius: 4)
                }
            }
            .frame(height: 12)
        }
        .padding(24)
        .background(cardBackground)
    }

    // MARK: - Best Trade Card
    private var bestTradeCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 1.0, green: 0.85, blue: 0.3), Color(red: 1.0, green: 0.6, blue: 0.2)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 56, height: 56)
                Image(systemName: "trophy.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.white)
            }
            .shadow(color: Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.4), radius: 12, x: 0, y: 4)

            VStack(alignment: .leading, spacing: 4) {
                Text("Best Trade")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                Text("+$\(formatCurrency(bestTrade))")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.85, blue: 0.3))
            }

            Spacer()

            Image(systemName: "sparkles")
                .font(.system(size: 20))
                .foregroundColor(Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.6))
        }
        .padding(24)
        .background(
            ZStack {
                cardBackground
                RoundedRectangle(cornerRadius: 24)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.1), Color.clear, Color(red: 1.0, green: 0.85, blue: 0.3).opacity(0.05)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
            }
        )
    }

    // MARK: - Wallet Address Footer
    @State private var copiedWallet = false

    private var walletAddressFooter: some View {
        Group {
            if let wallet = privyManager.embeddedWalletAddress {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.6, green: 0.4, blue: 1.0).opacity(0.3), Color(red: 0.4, green: 0.2, blue: 0.8).opacity(0.2)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 40, height: 40)
                        Image(systemName: "wallet.pass.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Color(red: 0.7, green: 0.5, blue: 1.0))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("WALLET ADDRESS")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                            .tracking(0.5)
                        Text(wallet.prefix(8) + "..." + wallet.suffix(6))
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                    }

                    Spacer()

                    Button(action: {
                        UIPasteboard.general.string = wallet
                        HapticManager.shared.selectionChanged()
                        withAnimation(.easeInOut(duration: 0.2)) { copiedWallet = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            withAnimation(.easeInOut(duration: 0.2)) { copiedWallet = false }
                        }
                    }) {
                        ZStack {
                            Circle().fill(Color.white.opacity(0.1)).frame(width: 36, height: 36)
                            if copiedWallet {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                            } else {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.white.opacity(0.05))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.08), lineWidth: 1))
                )
            }
        }
    }

    // MARK: - Format Helpers
    private func formatVolume(_ volume: Double) -> String {
        if volume >= 1_000_000 { return String(format: "$%.1fM", volume / 1_000_000) }
        else if volume >= 1_000 { return String(format: "$%.1fK", volume / 1_000) }
        else { return String(format: "$%.0f", volume) }
    }

    private func formatCurrency(_ value: Double) -> String {
        let absValue = abs(value)
        if absValue >= 1_000_000 { return String(format: "%.2fM", value / 1_000_000) }
        else if absValue >= 1_000 { return String(format: "%.2fK", value / 1_000) }
        else { return String(format: "%.2f", value) }
    }

    private func formatCurrencyWithSign(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : ""
        return "\(sign)$\(formatCurrency(value))"
    }
    
    // MARK: - Card Background
    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.4))
            
            RoundedRectangle(cornerRadius: 24)
                .fill(.ultraThinMaterial)
                .opacity(0.3)
            
            RoundedRectangle(cornerRadius: 24)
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
            
            RoundedRectangle(cornerRadius: 24)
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
        .shadow(color: Color.black.opacity(0.4), radius: 20, x: 0, y: 10)
    }
}

// MARK: - Quick Stat Pill View
struct QuickStatPillView: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundColor(color.opacity(0.8))
                Text(value).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundColor(color)
            }
            Text(label).font(.system(size: 10, weight: .medium, design: .rounded)).foregroundColor(.white.opacity(0.5))
                .textCase(.uppercase).tracking(0.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
        )
    }
}

// MARK: - Metric Card View
struct MetricCardView: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundColor(color.opacity(0.8))
                Text(title).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundColor(.white.opacity(0.6))
            }
            Text(value).font(.system(size: 22, weight: .bold, design: .rounded)).foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(colors: [color.opacity(0.15), color.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(color.opacity(0.2), lineWidth: 1))
        )
    }
}

// MARK: - Win Loss Card View
struct WinLossCardView: View {
    let count: Int
    let label: String
    let icon: String
    let color: Color
    let percentage: Double

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 24, weight: .semibold)).foregroundColor(color)
            Text("\(count)").font(.system(size: 28, weight: .black, design: .rounded)).foregroundColor(.white)
            Text(label).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundColor(.white.opacity(0.6))
            Text(String(format: "%.0f%%", percentage)).font(.system(size: 11, weight: .bold, design: .rounded)).foregroundColor(color.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 20).fill(color.opacity(0.1))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(0.2), lineWidth: 1))
        )
    }
}

// MARK: - Async Profile Image Component
struct AsyncProfileImage: View {
    let imageUrl: String?
    let size: CGFloat
    let initial: String
    
    @State private var loadedImage: UIImage?
    @State private var isLoading = false
    
    init(imageUrl: String?, size: CGFloat = 40, initial: String = "?") {
        self.imageUrl = imageUrl
        self.size = size
        self.initial = initial
    }
    
    var body: some View {
        Group {
            if let image = loadedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: size, height: size)
                    .overlay(
                        Group {
                            if isLoading {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .scaleEffect(0.6)
                            } else {
                                Text(initial)
                                    .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                            }
                        }
                    )
            }
        }
        .onAppear {
            loadImage()
        }
        .onChange(of: imageUrl) {
            loadImage()
        }
    }
    
    private func loadImage() {
        guard let urlString = imageUrl,
              let url = URL(string: urlString),
              loadedImage == nil else { return }
        
        isLoading = true
        
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run {
                        loadedImage = image
                        isLoading = false
                    }
                } else {
                    await MainActor.run {
                        isLoading = false
                    }
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                }
            }
        }
    }
}

// MARK: - Profile Background
struct ProfileBackground: View {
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
    ProfileView(privyManager: PrivyManager())
}
