import SwiftUI
import UIKit
import PhotosUI

// MARK: - Profile V2 View
// Premium profile page with aggregate P&L summary, glass effects, and celebration animations

struct ProfileV2View: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    @ObservedObject var backend = BackendAPIManager.shared

    // MARK: - Configuration
    let backgroundImage: String?

    // MARK: - State
    @State private var isLoaded = false
    @State private var isLoading = true
    @State private var pnlDisplayValue: Double = 0
    @State private var balanceDisplayValue: Double = 0
    @State private var showCelebration = false
    @State private var cardScale: CGFloat = 0.9
    @State private var cardOpacity: Double = 0
    @State private var statsOpacity: Double = 0
    @State private var glowPulse: Bool = false

    // Profile State
    @State private var currentProfile: UserProfileResponse?
    @State private var balanceInfo: BalanceInfo?
    @State private var wins: Int = 0
    @State private var losses: Int = 0
    @State private var profileImage: UIImage?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isUploadingImage = false
    @State private var isEditingUsername = false
    @State private var editingUsername = ""
    @State private var isSavingUsername = false
    @State private var copiedWallet = false

    // MARK: - Computed Properties
    private var totalPnL: Double { currentProfile?.balance.realizedPnl ?? 0 }
    private var balance: Double { currentProfile?.balance.available ?? 0 }
    private var tradingVolume: Double { currentProfile?.stats.totalVolume ?? 0 }
    private var totalTrades: Int { currentProfile?.stats.totalTrades ?? 0 }
    private var winRate: Double { totalTrades > 0 ? (Double(wins) / Double(totalTrades)) * 100 : 0 }
    private var bestTrade: Double { balanceInfo?.biggestWin ?? 0 }
    private var percentageChange: Double {
        guard balance > 0 else { return 0 }
        let principal = balance - totalPnL
        guard principal > 0 else { return 0 }
        return (totalPnL / principal) * 100
    }

    private var isProfitable: Bool { totalPnL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }

    // MARK: - Initializer
    init(privyManager: PrivyManager, backgroundImage: String? = nil) {
        self.privyManager = privyManager
        self.backgroundImage = backgroundImage
    }

    var body: some View {
        ZStack {
            ProfileV2Background(imageName: backgroundImage)

            if showCelebration && isProfitable {
                ProfileV2CelebrationView(intensity: min(1.0, abs(percentageChange) / 100))
            }

            VStack(spacing: 0) {
                header
                    .padding(.top, 10)

                if isLoading {
                    loadingView
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 24) {
                            // Profile Header Card with PFP and Wallet
                            profileHeaderCard
                                .scaleEffect(cardScale)
                                .opacity(cardOpacity)

                            // Balance & P&L Card (side by side like v1)
                            balanceAndPnLCard
                                .scaleEffect(cardScale)
                                .opacity(cardOpacity)

                            // Quick Stats Row
                            quickStatsRow
                                .opacity(statsOpacity)

                            // Performance Grid
                            performanceGrid
                                .opacity(statsOpacity)

                            // Win/Loss Breakdown
                            winLossBreakdown
                                .opacity(statsOpacity)

                            // Best Trade Card
                            if bestTrade > 0 {
                                bestTradeCard(amount: bestTrade)
                                    .opacity(statsOpacity)
                            }

                            // Wallet Address Footer
                            walletAddressFooter
                                .opacity(statsOpacity)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .onAppear { loadProfile() }
        .onChange(of: selectedPhoto) { _, newItem in
            Task { await loadImage(from: newItem) }
        }
    }

    // MARK: - Loading View
    private var loadingView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                VStack(spacing: 16) {
                    SkeletonCircle(size: 80)
                    SkeletonTextLine(width: 120, height: 18)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(glassCardBackground)

                VStack(spacing: 12) {
                    SkeletonTextLine(width: 80, height: 14)
                    SkeletonTextLine(width: 160, height: 40)
                }
                .frame(maxWidth: .infinity)
                .padding(32)
                .background(glassCardBackground)

                VStack(spacing: 12) {
                    SkeletonTextLine(width: 80, height: 14)
                    SkeletonTextLine(width: 140, height: 36)
                }
                .frame(maxWidth: .infinity)
                .padding(32)
                .background(glassCardBackground)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
        }
    }

    // MARK: - Load Profile
    private func loadProfile() {
        guard privyManager.userId != nil else { return }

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
                    if let username = backendProfile.user.username, !username.isEmpty {
                        editingUsername = username
                    }
                    isLoading = false
                    startAnimations()
                }

                let walletAddress = backendProfile.user.walletAddress
                if !walletAddress.isEmpty {
                    await loadProfileImageFromSupabase(walletAddress: walletAddress)
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    startAnimations()
                }
            }
        }
    }

    private func loadProfileImageFromSupabase(walletAddress: String) async {
        do {
            let profileImages = try await SupabaseManager.shared.fetchProfileImages(walletAddresses: [walletAddress.lowercased()])
            if let imageUrlString = profileImages[walletAddress.lowercased()],
               let imageUrl = URL(string: imageUrlString) {
                let (data, _) = try await URLSession.shared.data(from: imageUrl)
                await MainActor.run { profileImage = UIImage(data: data) }
            }
        } catch { }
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
        } catch { }
    }

    // MARK: - Start Animations
    private func startAnimations() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1)) {
            cardScale = 1.0
            cardOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.5).delay(0.4)) {
            statsOpacity = 1.0
        }
        withAnimation(.interpolatingSpring(stiffness: 40, damping: 8).delay(0.3)) {
            pnlDisplayValue = totalPnL
            balanceDisplayValue = balance
        }
        if isProfitable && abs(percentageChange) >= 5 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation(.easeOut(duration: 0.3)) { showCelebration = true }
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            }
        }
        withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
            glowPulse = true
        }
        isLoaded = true
    }

    // MARK: - Header
    private var header: some View {
        HStack {
            Button(action: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                dismiss()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.1))
                            .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 1))
                    )
            }

            Spacer()

            VStack(spacing: 2) {
                Text("Profile")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text("Your Performance")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            Button(action: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.1))
                            .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 1))
                    )
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Profile Header Card
    private var profileHeaderCard: some View {
        VStack(spacing: 16) {
            ZStack {
                if let image = profileImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 80, height: 80)
                        .clipShape(Circle())
                        .overlay(
                            Circle().stroke(
                                LinearGradient(colors: [Color.white.opacity(0.4), Color.white.opacity(0.1)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 2
                            )
                        )
                        .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
                } else {
                    Circle()
                        .fill(LinearGradient(colors: [Color.white.opacity(0.25), Color.white.opacity(0.1)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 80, height: 80)
                        .overlay(
                            Text(profileInitial)
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        )
                        .overlay(
                            Circle().stroke(
                                LinearGradient(colors: [Color.white.opacity(0.4), Color.white.opacity(0.1)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 2
                            )
                        )
                        .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
                }

                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    ZStack {
                        Circle()
                            .fill(Color.black.opacity(0.7))
                            .frame(width: 28, height: 28)
                        if isUploadingImage {
                            ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.6)
                        } else {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .offset(x: 28, y: 28)
            }

            if isEditingUsername {
                HStack(spacing: 10) {
                    TextField("Username", text: $editingUsername)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.15)))
                        .autocapitalization(.none)
                        .autocorrectionDisabled()

                    Button(action: saveUsername) {
                        if isSavingUsername {
                            ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).frame(width: 36, height: 36)
                        } else {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(Color(red: 0.2, green: 0.95, blue: 0.5)))
                        }
                    }
                    .disabled(isSavingUsername || editingUsername.isEmpty)

                    Button(action: {
                        isEditingUsername = false
                        editingUsername = currentProfile?.user.username ?? ""
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.red.opacity(0.7)))
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Text(displayUsername)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)

                    Button(action: {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        editingUsername = currentProfile?.user.username ?? ""
                        isEditingUsername = true
                    }) {
                        Image(systemName: "pencil")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(glassCardBackground)
    }

    private var displayUsername: String {
        if let username = currentProfile?.user.username, !username.isEmpty { return username }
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

    private func saveUsername() {
        guard privyManager.userId != nil, !editingUsername.isEmpty, !isSavingUsername else { return }
        isSavingUsername = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        Task {
            do {
                let response = try await backend.updateUsername(editingUsername)
                await MainActor.run {
                    if let profile = currentProfile {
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

    // MARK: - Balance & P&L Card (side by side like v1)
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
                    .contentTransition(.numericText())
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
                    .contentTransition(.numericText())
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
            ProfileV2QuickStatPill(icon: "chart.bar.fill", value: "\(totalTrades)", label: "Trades", color: .white)
            ProfileV2QuickStatPill(
                icon: "percent",
                value: String(format: "%.0f%%", winRate),
                label: "Win Rate",
                color: winRate >= 50 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.6, blue: 0.3)
            )
            ProfileV2QuickStatPill(icon: "dollarsign.circle.fill", value: formatVolume(tradingVolume), label: "Volume", color: .white)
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
                ProfileV2MetricCard(
                    title: "Average P&L",
                    value: totalTrades > 0 ? formatCurrencyWithSign(totalPnL / Double(totalTrades)) : "$0",
                    icon: "chart.bar.xaxis",
                    color: totalPnL >= 0 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
                )

                ProfileV2MetricCard(
                    title: "Win Streak",
                    value: "\(calculateWinStreak())",
                    icon: "flame.fill",
                    color: Color(red: 1.0, green: 0.6, blue: 0.2)
                )

                ProfileV2MetricCard(
                    title: "Avg Bet Size",
                    value: totalTrades > 0 ? "$\(formatCurrency(tradingVolume / Double(totalTrades)))" : "$0",
                    icon: "target",
                    color: Color(red: 0.6, green: 0.8, blue: 1.0)
                )

                ProfileV2MetricCard(
                    title: "ROI",
                    value: String(format: "%.1f%%", balance > 0 ? (totalPnL / balance) * 100 : 0),
                    icon: "arrow.triangle.2.circlepath",
                    color: Color(red: 0.6, green: 0.4, blue: 1.0)
                )
            }
        }
        .padding(24)
        .background(glassCardBackground)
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
                ProfileV2WinLossCard(
                    count: wins, label: "Wins", icon: "checkmark.circle.fill",
                    color: Color(red: 0.2, green: 0.95, blue: 0.5),
                    percentage: totalTrades > 0 ? (Double(wins) / Double(totalTrades)) * 100 : 0
                )
                ProfileV2WinLossCard(
                    count: losses, label: "Losses", icon: "xmark.circle.fill",
                    color: Color(red: 1.0, green: 0.35, blue: 0.35),
                    percentage: totalTrades > 0 ? (Double(losses) / Double(totalTrades)) * 100 : 0
                )
            }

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
        .background(glassCardBackground)
    }

    // MARK: - Best Trade Card
    private func bestTradeCard(amount: Double) -> some View {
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
                Text("+$\(formatCurrency(amount))")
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
                glassCardBackground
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
                        Text("Wallet Address")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                            .textCase(.uppercase)
                            .tracking(0.5)
                        Text(wallet.prefix(8) + "..." + wallet.suffix(6))
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                    }

                    Spacer()

                    Button(action: {
                        UIPasteboard.general.string = wallet
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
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

    // MARK: - Glass Card Background
    private var glassCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24).fill(Color.black.opacity(0.4))
            RoundedRectangle(cornerRadius: 24).fill(.ultraThinMaterial).opacity(0.3)
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.08), location: 0),
                            .init(color: Color.white.opacity(0.02), location: 0.5),
                            .init(color: Color.clear, location: 1.0)
                        ],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: 24)
                .stroke(
                    LinearGradient(colors: [Color.white.opacity(0.15), Color.white.opacity(0.05)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
        }
        .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
        .shadow(color: Color.black.opacity(0.3), radius: 16, x: 0, y: 8)
    }

    // MARK: - Helpers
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

    private func formatVolume(_ volume: Double) -> String {
        if volume >= 1_000_000 { return String(format: "$%.1fM", volume / 1_000_000) }
        else if volume >= 1_000 { return String(format: "$%.1fK", volume / 1_000) }
        else { return String(format: "$%.0f", volume) }
    }

    private func calculateWinStreak() -> Int { min(wins, 5) }
}

// MARK: - Supporting Components

struct ProfileV2Background: View {
    let imageName: String?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if let name = imageName {
                    Image(name).resizable().aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height).clipped()
                } else {
                    Image("gradient-1972").resizable().aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height).clipped()
                }
                LinearGradient(colors: [Color.black.opacity(0.7), Color.black.opacity(0.3), Color.black.opacity(0.5)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color.clear, Color.black.opacity(0.4)], center: .center, startRadius: 100, endRadius: 500)
            }
        }
        .ignoresSafeArea()
    }
}

struct ProfileV2QuickStatPill: View {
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

struct ProfileV2MetricCard: View {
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

struct ProfileV2WinLossCard: View {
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

struct ProfileV2CelebrationView: View {
    let intensity: Double
    @State private var particles: [ProfileV2Particle] = []

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(particles) { particle in
                    Circle().fill(particle.color).frame(width: particle.size, height: particle.size)
                        .position(x: particle.x, y: particle.y).opacity(particle.opacity)
                        .blur(radius: particle.size > 8 ? 1 : 0)
                }
            }
            .onAppear {
                createParticles(in: geo.size)
                animateParticles()
            }
        }
        .allowsHitTesting(false)
    }

    private func createParticles(in size: CGSize) {
        let colors: [Color] = [
            Color(red: 1.0, green: 0.85, blue: 0.3),
            Color(red: 0.2, green: 0.95, blue: 0.5),
            Color.white,
            Color(red: 0.4, green: 0.85, blue: 1.0)
        ]
        let count = Int(30 * intensity)
        particles = (0..<count).map { i in
            ProfileV2Particle(
                id: i,
                x: CGFloat.random(in: 0...size.width),
                y: size.height + 20,
                size: CGFloat.random(in: 4...12),
                color: colors.randomElement()!,
                opacity: Double.random(in: 0.6...1.0),
                velocityX: CGFloat.random(in: -2...2),
                velocityY: CGFloat.random(in: -8...(-4))
            )
        }
    }

    private func animateParticles() {
        Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { timer in
            var allFaded = true
            for i in particles.indices {
                particles[i].y += particles[i].velocityY
                particles[i].x += particles[i].velocityX
                particles[i].velocityY += 0.1
                particles[i].opacity -= 0.008
                if particles[i].opacity > 0 { allFaded = false }
            }
            if allFaded { timer.invalidate() }
        }
    }
}

struct ProfileV2Particle: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var color: Color
    var opacity: Double
    var velocityX: CGFloat
    var velocityY: CGFloat
}

#Preview("Profile V2") {
    ProfileV2View(privyManager: PrivyManager())
}
