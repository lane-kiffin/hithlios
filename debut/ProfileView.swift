import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    @ObservedObject var supabase = SupabaseManager.shared
    
    @State private var showCopiedToast = false
    @State private var isEditingUsername = false
    @State private var tempUsername: String = ""
    @State private var selectedImage: UIImage?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isUploadingImage = false
    @State private var isSavingUsername = false
    
    private var profile: UserProfile? { supabase.currentProfile }
    
    var body: some View {
        ZStack {
            // Background
            ProfileBackground()
            
            VStack(spacing: 0) {
                // Header
                header
                    .padding(.top, 10)
                
                // Compact profile section with image, username, and balance
                compactProfileSection
                
                // Combined wallet & referral card
                combinedInfoCard
                
                // Developer section (device token)
                developerSection
                
                Spacer()
            }
            
            // Loading overlay
            if supabase.isLoading {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    .scaleEffect(1.5)
            }
            
            // Copied toast
            if showCopiedToast {
                VStack {
                    Spacer()
                    Text("Address Copied!")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.8))
                        )
                        .padding(.bottom, 50)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .onAppear {
            loadProfile()
        }
    }
    
    // MARK: - Load Profile
    private func loadProfile() {
        guard let userId = privyManager.userId else { return }
        Task {
            await supabase.fetchOrCreateProfile(
                privyUserId: userId,
                walletAddress: privyManager.embeddedWalletAddress
            )
            if let username = profile?.username {
                tempUsername = username
            }
            // Load profile image from URL if available
            if let imageUrl = profile?.profileImageUrl,
               let url = URL(string: imageUrl) {
                loadImageFromURL(url)
            }
        }
    }
    
    private func loadImageFromURL(_ url: URL) {
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run {
                        selectedImage = image
                    }
                }
            } catch {
                print("Failed to load profile image: \(error)")
            }
        }
    }
    
    // MARK: - Header
    private var header: some View {
        HStack {
            // Back button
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
            
            Text("Profile")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            // Placeholder for symmetry
            Color.clear
                .frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Compact Profile Section (Image + Username + Balance)
    private var compactProfileSection: some View {
        VStack(spacing: 12) {
            // Profile image (smaller)
            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                ZStack {
                    if let selectedImage = selectedImage {
                        Image(uiImage: selectedImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 80, height: 80)
                            .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(Color.white.opacity(0.1))
                            .frame(width: 80, height: 80)
                        
                        Image(systemName: "person.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    
                    if isUploadingImage {
                        Circle()
                            .fill(Color.black.opacity(0.6))
                            .frame(width: 80, height: 80)
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    }
                    
                    if !isUploadingImage {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                ZStack {
                                    Circle()
                                        .fill(Color.white)
                                        .frame(width: 24, height: 24)
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(.black)
                                }
                            }
                        }
                        .frame(width: 80, height: 80)
                    }
                }
            }
            .disabled(isUploadingImage)
            .onChange(of: selectedPhotoItem) { newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let uiImage = UIImage(data: data) {
                        selectedImage = uiImage
                        HapticManager.shared.buttonPress()
                        await uploadProfileImage(uiImage)
                    }
                }
            }
            
            // Username
            if isEditingUsername {
                HStack(spacing: 10) {
                    TextField("Username", text: $tempUsername)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1)))
                        .tint(.white)
                    
                    Button(action: saveUsername) {
                        Image(systemName: isSavingUsername ? "hourglass" : "checkmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.green)
                    }
                    .disabled(isSavingUsername)
                }
                .padding(.horizontal, 50)
            } else {
                Button(action: {
                    HapticManager.shared.selectionChanged()
                    tempUsername = profile?.username ?? ""
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isEditingUsername = true
                    }
                }) {
                    HStack(spacing: 6) {
                        Text(profile?.username?.isEmpty == false ? profile!.username! : "Set Username")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundColor(profile?.username?.isEmpty == false ? .white : .white.opacity(0.5))
                        Image(systemName: "pencil")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }
            
            // Balance - prominent display
            VStack(spacing: 4) {
                Text("$\(String(format: "%.2f", profile?.balance ?? 0))")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text("Balance")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.top, 4)
        }
        .padding(.vertical, 16)
    }
    
    // MARK: - Combined Info Card (Wallet + Referral)
    private var combinedInfoCard: some View {
        VStack(spacing: 16) {
            // Wallet section
            VStack(spacing: 10) {
                HStack {
                    Image(systemName: "wallet.pass.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.purple)
                    Text("Wallet")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                }
                
                Button(action: copyWalletAddress) {
                    HStack {
                        Text(truncatedWalletAddress)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))
                }
            }
            
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(height: 1)
            
            // Referral section
            VStack(spacing: 10) {
                HStack {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.cyan)
                    Text("Referrals")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    if let code = profile?.referralCode {
                        Text(code)
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.7))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.1)))
                    }
                }
                
                // Stats row
                HStack(spacing: 0) {
                    CompactStatItem(title: "XP", value: "\(profile?.xp ?? 0)")
                    CompactStatItem(title: "Referrals", value: "\(profile?.referralCount ?? 0)")
                    CompactStatItem(title: "Earned", value: "$\(String(format: "%.0f", profile?.feesEarned ?? 0))")
                }
                
                // Share button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    shareReferralLink()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Share Link")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.12)))
                }
            }
        }
        .padding(16)
        .background(premiumCardBackground)
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 8)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
    
    // MARK: - Developer Section (Device Token)
    private var developerSection: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "hammer.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.orange)
                Text("Developer")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
            }
            
            // Device Token
            VStack(alignment: .leading, spacing: 6) {
                Text("Push Token")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                
                Button(action: copyDeviceToken) {
                    HStack {
                        Text(truncatedDeviceToken)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.8))
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))
                }
            }
        }
        .padding(16)
        .background(premiumCardBackground)
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 8)
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }
    
    // MARK: - Card Background (shadow-based, no borders)
    private var premiumCardBackground: some View {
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
    }
    
    // MARK: - Helpers
    private var truncatedDeviceToken: String {
        guard let token = NotificationManager.shared.deviceToken ?? UserDefaults.standard.string(forKey: "deviceToken") else {
            return "No token (allow notifications)"
        }
        if token.count > 20 {
            return "\(token.prefix(10))...\(token.suffix(8))"
        }
        return token
    }
    
    private func copyDeviceToken() {
        guard let token = NotificationManager.shared.deviceToken ?? UserDefaults.standard.string(forKey: "deviceToken") else { return }
        UIPasteboard.general.string = token
        HapticManager.shared.buttonPress()
        
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            showCopiedToast = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                showCopiedToast = false
            }
        }
    }
    
    private var truncatedWalletAddress: String {
        guard let address = privyManager.embeddedWalletAddress else {
            return "No wallet connected"
        }
        if address.count > 12 {
            return "\(address.prefix(6))...\(address.suffix(4))"
        }
        return address
    }
    
    private func copyWalletAddress() {
        guard let address = privyManager.embeddedWalletAddress else { return }
        UIPasteboard.general.string = address
        HapticManager.shared.buttonPress()
        
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            showCopiedToast = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                showCopiedToast = false
            }
        }
    }
    
    private func saveUsername() {
        guard let userId = privyManager.userId else { return }
        HapticManager.shared.buttonPress()
        isSavingUsername = true
        
        Task {
            do {
                try await supabase.updateUsername(tempUsername, for: userId)
                await MainActor.run {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isEditingUsername = false
                    }
                    isSavingUsername = false
                }
            } catch {
                print("Failed to save username: \(error)")
                isSavingUsername = false
            }
        }
    }
    
    private func uploadProfileImage(_ image: UIImage) async {
        guard let userId = privyManager.userId,
              let imageData = image.jpegData(compressionQuality: 0.7) else { return }
        
        await MainActor.run { isUploadingImage = true }
        
        do {
            _ = try await supabase.uploadProfileImage(imageData, for: userId)
            await MainActor.run { isUploadingImage = false }
        } catch {
            print("Failed to upload image: \(error)")
            await MainActor.run { isUploadingImage = false }
        }
    }
    
    private func shareReferralLink() {
        guard let code = profile?.referralCode else { return }
        let referralLink = "https://hitone.app/ref/\(code)"
        let activityVC = UIActivityViewController(
            activityItems: [referralLink],
            applicationActivities: nil
        )
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first,
           let rootVC = window.rootViewController {
            rootVC.present(activityVC, animated: true)
        }
    }
    
    private func formatCurrency(_ value: Double) -> String {
        if value >= 1000000 {
            return "$\(String(format: "%.1fM", value / 1000000))"
        } else if value >= 1000 {
            return "$\(String(format: "%.1fK", value / 1000))"
        }
        return "$\(String(format: "%.2f", value))"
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

// MARK: - Stat Card
struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(color)
                Spacer()
            }
            
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Compact Stat Item
struct CompactStatItem: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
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
                    .opacity(0.6)
                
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

// MARK: - Action Button
struct ActionButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .foregroundColor(.white.opacity(0.9))
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
            )
            .scaleEffect(isPressed ? 0.97 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.easeOut(duration: 0.1)) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { isPressed = false }
                }
        )
    }
}

// MARK: - Stat Item
struct StatItem: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ProfileView(privyManager: PrivyManager())
}
