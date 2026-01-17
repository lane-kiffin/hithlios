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
    @State private var copiedWallet = false
    
    // Colors
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let lossRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    private let accentCyan = Color(red: 0.3, green: 0.85, blue: 1.0)
    
    private var isProfitable: Bool { totalPnL >= 0 }
    private var pnlColor: Color { isProfitable ? profitGreen : lossRed }
    
    // Computed stats
    private var totalPnL: Double { currentProfile?.balance.realizedPnl ?? 0 }
    private var balance: Double { currentProfile?.balance.available ?? 0 }
    private var tradingVolume: Double { currentProfile?.stats.totalVolume ?? 0 }
    private var totalTrades: Int { currentProfile?.stats.totalTrades ?? 0 }
    private var winRate: Double { totalTrades > 0 ? (Double(wins) / Double(totalTrades)) * 100 : 0 }
    private var bestTrade: Double { balanceInfo?.biggestWin ?? 0 }
    
    var body: some View {
        ZStack {
            // Clean dark background (matches leaderboard)
            Color(red: 0.04, green: 0.04, blue: 0.06)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                header
                
                if isLoading {
                    Spacer()
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white.opacity(0.5)))
                    Spacer()
                } else {
                    // Content - NO scroll, fits on screen
                    VStack(spacing: 20) {
                        // Profile identity section
                        profileIdentity
                        
                        // Main numbers: Balance + P&L
                        mainStats
                        
                        // Stats grid (4 items)
                        statsGrid
                        
                        // Win/Loss bar
                        winLossBar
                        
                        Spacer()
                        
                        // Wallet footer
                        walletFooter
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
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
            
            Text("PROFILE")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundColor(.white.opacity(0.4))
            
            Spacer()
            
            // Settings button
            Button(action: {
                HapticManager.shared.buttonPress()
                // Could link to settings
            }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.06))
                    )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
    
    // MARK: - Profile Identity
    private var profileIdentity: some View {
        VStack(spacing: 16) {
            // Avatar with edit overlay
            ZStack {
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 80, height: 80)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(pnlColor.opacity(0.4), lineWidth: 3)
                        )
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 80, height: 80)
                        .overlay(
                            Text(profileInitial)
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.7))
                        )
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.1), lineWidth: 2)
                        )
                }
                
                // Camera button
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Circle()
                        .fill(Color.black.opacity(0.7))
                        .frame(width: 28, height: 28)
                        .overlay(
                            Image(systemName: isUploadingImage ? "arrow.clockwise" : "camera.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.8))
                        )
                }
                .offset(x: 28, y: 28)
            }
            
            // Username + edit
            if isEditingUsername {
                HStack(spacing: 8) {
                    TextField("Username", text: $editingUsername)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color.white.opacity(0.1))
                        )
                        .autocapitalization(.none)
                        .autocorrectionDisabled()
                    
                    Button(action: { saveUsername() }) {
                        Image(systemName: isSavingUsername ? "arrow.clockwise" : "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(profitGreen))
                    }
                    .disabled(isSavingUsername)
                    
                    Button(action: { isEditingUsername = false }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white.opacity(0.6))
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                }
            } else {
                Button(action: {
                    editingUsername = currentProfile?.user.username ?? ""
                    isEditingUsername = true
                    HapticManager.shared.lightTap()
                }) {
                    HStack(spacing: 8) {
                        Text(displayUsername)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        
                        Image(systemName: "pencil")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                    }
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.vertical, 8)
    }
    
    // MARK: - Main Stats (Balance + P&L)
    private var mainStats: some View {
        HStack(spacing: 12) {
            // Balance
            VStack(alignment: .leading, spacing: 4) {
                Text("BALANCE")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.35))
                
                Text("$\(formatNumber(balance))")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.white)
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
            
            // Total P&L
            VStack(alignment: .leading, spacing: 4) {
                Text("TOTAL P&L")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.35))
                
                Text("\(isProfitable ? "+" : "")$\(formatNumber(totalPnL))")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(pnlColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(pnlColor.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(pnlColor.opacity(0.15), lineWidth: 1)
                    )
            )
        }
    }
    
    // MARK: - Stats Grid
    private var statsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ], spacing: 10) {
            statCell(label: "Trades", value: "\(totalTrades)", color: .white)
            statCell(label: "Win Rate", value: "\(Int(winRate))%", color: winRate >= 50 ? profitGreen : lossRed)
            statCell(label: "Volume", value: formatVolume(tradingVolume), color: accentCyan)
            statCell(label: "Best", value: "+$\(formatNumber(bestTrade))", color: Color(red: 1.0, green: 0.8, blue: 0.3))
        }
    }
    
    private func statCell(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            
            Text(label)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.35))
                .textCase(.uppercase)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.05), lineWidth: 1)
                )
        )
    }
    
    // MARK: - Win/Loss Bar
    private var winLossBar: some View {
        VStack(spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(profitGreen)
                        .frame(width: 8, height: 8)
                    Text("\(wins) Wins")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                }
                
                Spacer()
                
                HStack(spacing: 6) {
                    Text("\(losses) Losses")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                    Circle()
                        .fill(lossRed)
                        .frame(width: 8, height: 8)
                }
            }
            
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Background (loss side)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(lossRed.opacity(0.3))
                    
                    // Win portion
                    RoundedRectangle(cornerRadius: 4)
                        .fill(profitGreen)
                        .frame(width: totalTrades > 0 ? geo.size.width * CGFloat(wins) / CGFloat(totalTrades) : 0)
                }
            }
            .frame(height: 8)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.05), lineWidth: 1)
                )
        )
    }
    
    // MARK: - Wallet Footer
    private var walletFooter: some View {
        Group {
            if let wallet = privyManager.embeddedWalletAddress {
                Button(action: {
                    UIPasteboard.general.string = wallet
                    HapticManager.shared.selectionChanged()
                    withAnimation { copiedWallet = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation { copiedWallet = false }
                    }
                }) {
                    HStack(spacing: 10) {
                        Image(systemName: "wallet.pass")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.4))
                        
                        Text(wallet.prefix(8) + "..." + wallet.suffix(6))
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.5))
                        
                        Spacer()
                        
                        Image(systemName: copiedWallet ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(copiedWallet ? profitGreen : .white.opacity(0.3))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.white.opacity(0.03))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
    
    // MARK: - Helpers
    private var displayUsername: String {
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
        return "?"
    }
    
    private func formatNumber(_ value: Double) -> String {
        let absValue = abs(value)
        if absValue >= 1_000_000 {
            return String(format: "%.2fM", absValue / 1_000_000)
        } else if absValue >= 1_000 {
            return String(format: "%.2fK", absValue / 1_000)
        } else {
            return String(format: "%.2f", absValue)
        }
    }
    
    private func formatVolume(_ volume: Double) -> String {
        if volume >= 1_000_000 {
            return String(format: "%.1fM", volume / 1_000_000)
        } else if volume >= 1_000 {
            return String(format: "%.0fK", volume / 1_000)
        } else {
            return String(format: "%.0f", volume)
        }
    }
    
    // MARK: - Data Loading
    private func loadProfile() {
        guard let userId = privyManager.userId else { return }
        
        Task {
            do {
                async let profileTask = backend.fetchProfile()
                async let balanceTask = backend.fetchBalance()
                async let historyTask = backend.fetchHistory(limit: 1000, offset: 0)
                
                let (backendProfile, balanceResponse, historyResponse) = try await (profileTask, balanceTask, historyTask)
                
                var winCount = 0
                var lossCount = 0
                for trade in historyResponse.trades {
                    if trade.realizedPnl > 0 { winCount += 1 }
                    else if trade.realizedPnl < 0 { lossCount += 1 }
                }
                
                await MainActor.run {
                    currentProfile = backendProfile
                    balanceInfo = balanceResponse.balance
                    wins = winCount
                    losses = lossCount
                    editingUsername = backendProfile.user.username ?? ""
                    isLoading = false
                }
                
                let walletAddress = backendProfile.user.walletAddress
                if !walletAddress.isEmpty {
                    await loadProfileImageFromSupabase(walletAddress: walletAddress)
                }
            } catch {
                print("⚠️ Failed to load profile: \(error)")
                await MainActor.run { isLoading = false }
            }
        }
    }
    
    private func loadProfileImageFromSupabase(walletAddress: String) async {
        do {
            let profileImages = try await SupabaseManager.shared.fetchProfileImages(walletAddresses: [walletAddress.lowercased()])
            if let imageUrlString = profileImages[walletAddress.lowercased()],
               let imageUrl = URL(string: imageUrlString) {
                let (data, _) = try await URLSession.shared.data(from: imageUrl)
                await MainActor.run {
                    profileImage = UIImage(data: data)
                }
            }
        } catch {
            print("❌ Failed to fetch profile image: \(error)")
        }
    }
    
    private func loadImage(from item: PhotosPickerItem?) async {
        guard let item = item,
              let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else { return }
        
        await MainActor.run { profileImage = image }
        await uploadProfileImage(image)
    }
    
    private func uploadProfileImage(_ image: UIImage) async {
        guard let walletAddress = privyManager.embeddedWalletAddress,
              let imageData = image.jpegData(compressionQuality: 0.7) else { return }
        
        do {
            _ = try await SupabaseManager.shared.uploadProfileImage(imageData, for: walletAddress)
        } catch {
            print("❌ Failed to upload profile image: \(error)")
        }
    }
    
    private func saveUsername() {
        guard !editingUsername.isEmpty, !isSavingUsername else { return }
        isSavingUsername = true
        
        Task {
            do {
                let response = try await backend.updateUsername(editingUsername)
                await MainActor.run {
                    if var profile = currentProfile {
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
                await MainActor.run {
                    isEditingUsername = false
                    isSavingUsername = false
                }
            }
        }
    }
}

// MARK: - Async Profile Image Component (kept for leaderboard)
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
                    .fill(Color.white.opacity(0.1))
                    .frame(width: size, height: size)
                    .overlay(
                        Group {
                            if isLoading {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                    .scaleEffect(0.5)
                            } else {
                                Text(initial)
                                    .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }
                    )
            }
        }
        .onAppear { loadImage() }
        .onChange(of: imageUrl) { loadImage() }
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
                }
            } catch {
                await MainActor.run { isLoading = false }
            }
        }
    }
}

#Preview {
    ProfileView(privyManager: PrivyManager())
}
