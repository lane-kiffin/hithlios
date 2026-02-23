import SwiftUI

// MARK: - Waitlist View
/// Shown when user status is "waitlist". Displays referral link and encourages sharing.
/// Polls the backend periodically to detect when admin activates the user.
struct WaitlistView: View {
    @ObservedObject var appState: AppState
    @EnvironmentObject var privyManager: PrivyManager
    
    @State private var copied = false
    @State private var isPolling = false
    
    private var refCode: String {
        appState.refCode ?? "------"
    }
    
    private var refLink: String {
        "\(AppConfig.refLinkBaseURL)\(refCode)"
    }
    
    private var refLinkDisplay: String {
        "app.hit.one/r/\(refCode)"
    }
    
    private var directCount: Int {
        appState.referralStats?.directReferralCount ?? 0
    }
    
    private var networkCount: Int {
        appState.referralStats?.networkReferralCount ?? 0
    }
    
    var body: some View {
        ZStack {
            // Premium gradient background
            PremiumBackground()
            
            VStack(spacing: 0) {
                Spacer()
                
                // Main content
                VStack(spacing: 28) {
                    // Logo (replaces clock icon)
                    Image("logo1")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 48)
                    
                    // Heading
                    VStack(spacing: 8) {
                        Text("You're on the waitlist")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        
                        Text("Share your link to get access faster")
                            .font(.system(size: 16))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    
                    // Reflink card
                    VStack(spacing: 12) {
                        // Link display
                        HStack {
                            Text(refLinkDisplay)
                                .font(.system(size: 17, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                            
                            Spacer()
                            
                            // Copy button
                            Button(action: copyRefLink) {
                                HStack(spacing: 4) {
                                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                        .font(.system(size: 13, weight: .semibold))
                                    Text(copied ? "Copied" : "Copy")
                                        .font(.system(size: 13, weight: .semibold))
                                }
                                .foregroundColor(copied ? .green : .white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(Color.white.opacity(copied ? 0.15 : 0.1))
                                )
                            }
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.white.opacity(0.06))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                )
                        )
                        
                        // Share button
                        Button(action: shareRefLink) {
                            HStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 15, weight: .semibold))
                                Text("Share Link")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(
                                LinearGradient(
                                    colors: [.white, .white.opacity(0.9)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .cornerRadius(14)
                        }
                    }
                    .padding(.horizontal, 24)
                    
                    // Referral stats
                    HStack(spacing: 32) {
                        VStack(spacing: 4) {
                            Text("\(directCount)")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Direct")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        
                        Rectangle()
                            .fill(Color.white.opacity(0.15))
                            .frame(width: 1, height: 36)
                        
                        VStack(spacing: 4) {
                            Text("\(networkCount)")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Network")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                    .padding(.top, 8)
                }
                
                Spacer()
                
                // Logout button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    privyManager.logout()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 14, weight: .medium))
                        Text("Sign Out")
                            .font(.system(size: 15, weight: .medium))
                    }
                    .foregroundColor(.white.opacity(0.5))
                }
                .padding(.bottom, 40)
            }
        }
        .task {
            // Start polling for status changes
            await pollForActivation()
        }
    }
    
    // MARK: - Actions
    
    private func copyRefLink() {
        HapticManager.shared.buttonPress()
        UIPasteboard.general.string = refLink
        withAnimation(.easeInOut(duration: 0.2)) {
            copied = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation(.easeInOut(duration: 0.2)) {
                copied = false
            }
        }
    }
    
    private func shareRefLink() {
        HapticManager.shared.buttonPress()
        let text = "Join me on Hit One! Use my link: \(refLink)"
        let activityVC = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            // Handle iPad popover
            if let popover = activityVC.popoverPresentationController {
                popover.sourceView = rootVC.view
                popover.sourceRect = CGRect(x: rootVC.view.bounds.midX, y: rootVC.view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            rootVC.present(activityVC, animated: true)
        }
    }
    
    // MARK: - Polling
    
    private func pollForActivation() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(AppConfig.waitlistPollInterval * 1_000_000_000))
            guard !Task.isCancelled else { break }
            
            do {
                let profile = try await BackendAPIManager.shared.fetchProfile()
                let newStatus = profile.status ?? "active"
                
                await MainActor.run {
                    appState.refCode = profile.refCode
                    appState.referralStats = profile.referralStats
                    
                    if newStatus != appState.userStatus {
                        print("🔄 Status changed: \(appState.userStatus) -> \(newStatus)")
                        withAnimation(.easeInOut(duration: 0.3)) {
                            appState.userStatus = newStatus
                        }
                        
                        // If newly active, apply geo restriction if needed
                        if newStatus == "active" && GeoRestrictionManager.shared.isRestricted {
                            SlotGameState.demoMode = true
                        }
                    }
                }
            } catch {
                print("⚠️ Waitlist poll failed: \(error.localizedDescription)")
            }
        }
    }
}

#Preview {
    WaitlistView(appState: {
        let state = AppState()
        state.userStatus = "waitlist"
        state.refCode = "ABC123"
        return state
    }())
    .environmentObject(PrivyManager.shared)
}
