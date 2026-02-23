import SwiftUI

// MARK: - Referrals View
/// Accessible from sidebar menu for active users. Shows referral link and stats.
struct ReferralsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var appState: AppState
    
    @State private var copied = false
    
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    
    private var refCode: String {
        appState.refCode ?? "------"
    }
    
    private var refLink: String {
        "\(AppConfig.refLinkBaseURL)\(refCode)"
    }
    
    private var refLinkDisplay: String {
        "app.hit.one/r/\(refCode)"
    }
    
    private var totalCount: Int {
        (appState.referralStats?.directReferralCount ?? 0) + (appState.referralStats?.networkReferralCount ?? 0)
    }
    
    private var directCount: Int {
        appState.referralStats?.directReferralCount ?? 0
    }
    
    private var networkCount: Int {
        appState.referralStats?.networkReferralCount ?? 0
    }
    
    var body: some View {
        ZStack {
            // Menu background (matches PWA #16161d)
            Color.menuBackground
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                header
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        // Total Earned
                        totalEarnedSection
                        
                        // Stats cards (Total, Direct, Network)
                        statsSection
                        
                        // Your Link
                        yourLinkSection
                        
                        // Share button
                        shareButton
                        
                        // How it works
                        howItWorksSection
                        
                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                }
            }
        }
    }
    
    // MARK: - Components
    
    private var header: some View {
        HStack {
            Button(action: {
                HapticManager.shared.buttonPress()
                dismiss()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Back")
                        .font(.system(size: 16, weight: .medium))
                }
                .foregroundColor(.white.opacity(0.9))
            }
            
            Spacer()
            
            Text("Referrals")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            Color.clear
                .frame(width: 60, height: 40)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }
    
    private var totalEarnedSection: some View {
        VStack(spacing: 8) {
            Text("TOTAL EARNED")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Text("$0.00")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundColor(profitGreen)
            
            Text("Earn % of your referrals' fees")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.5))
        }
    }
    
    private var statsSection: some View {
        HStack(spacing: 12) {
            statCard(title: "Total", value: "\(totalCount)")
            statCard(title: "Direct", value: "\(directCount)")
            statCard(title: "Network", value: "\(networkCount)")
        }
    }
    
    private func statCard(title: String, value: String) -> some View {
        VStack(spacing: 8) {
            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.06))
        )
    }
    
    private var yourLinkSection: some View {
        VStack(spacing: 12) {
            Text("YOUR LINK")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .frame(maxWidth: .infinity, alignment: .leading)
            
            HStack(spacing: 12) {
                Text(refLinkDisplay)
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)
                
                Spacer(minLength: 8)
                
                Button(action: copyRefLink) {
                    Text(copied ? "Copied" : "Copy")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.white.opacity(0.15))
                        )
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.06))
            )
        }
    }
    
    private var shareButton: some View {
        Button(action: shareRefLink) {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                Text("Share Link")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(profitGreen)
            .cornerRadius(12)
        }
    }
    
    private var howItWorksSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("HOW IT WORKS")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
            
            howItWorksRow(number: "1", text: "Share your unique referral link")
            howItWorksRow(number: "2", text: "Friends sign up and start trading")
            howItWorksRow(number: "3", text: "Earn a % of their trading fees")
        }
    }
    
    private func howItWorksRow(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 24, height: 24)
                .background(
                    Circle()
                        .fill(Color.white.opacity(0.12))
                )
            
            Text(text)
                .font(.system(size: 15))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    
    // MARK: - Actions
    
    private func copyRefLink() {
        UIPasteboard.general.string = refLink
        HapticManager.shared.selectionChanged()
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
            if let popover = activityVC.popoverPresentationController {
                popover.sourceView = rootVC.view
                popover.sourceRect = CGRect(x: rootVC.view.bounds.midX, y: rootVC.view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            rootVC.present(activityVC, animated: true)
        }
    }
}

#Preview {
    ReferralsView(appState: {
        let state = AppState()
        state.refCode = "KWCUZ7"
        state.referralStats = ReferralStats(directReferralCount: 5, networkReferralCount: 12)
        return state
    }())
}
