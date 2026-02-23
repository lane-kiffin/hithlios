import SwiftUI

// MARK: - Banned View
/// Shown when user status is "banned". Simple message with logout.
struct BannedView: View {
    @EnvironmentObject var privyManager: PrivyManager
    
    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top logo
                Image("logo1")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 28)
                    .padding(.top, 60)
                
                Spacer()
                
                // Main content
                VStack(spacing: 24) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.red, .orange],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    
                    Text("Account Suspended")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("Your account has been suspended.\nContact support if you believe\nthis is an error.")
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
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
    }
}

#Preview {
    BannedView()
        .environmentObject(PrivyManager.shared)
}
