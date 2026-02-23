import SwiftUI

// MARK: - Geo Restriction Alert View
/// Shown once per session when a user is detected in a restricted region.
/// Explains demo mode and asks them to disable VPN if applicable.
struct GeoRestrictionAlertView: View {
    let onDismiss: () -> Void
    
    var body: some View {
        ZStack {
            // Dark background
            Color.black
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                Spacer()
                
                // Icon
                Image(systemName: "globe.americas")
                    .font(.system(size: 48))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.orange, .red],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                // Title
                Text("Demo Mode")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                
                // Body text
                VStack(spacing: 16) {
                    Text("Live trading is not available in your region. You've been placed in **Demo Mode** where you can explore the app with simulated trades.")
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                    
                    // VPN notice with icon
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "network.slash")
                            .font(.system(size: 18))
                            .foregroundColor(.orange)
                            .frame(width: 24)
                        
                        Text("If you're using a VPN, please disconnect it and restart the app to access live trading.")
                            .font(.system(size: 15))
                            .foregroundColor(.white.opacity(0.7))
                            .multilineTextAlignment(.leading)
                    }
                    .padding(.horizontal, 8)
                }
                .padding(.horizontal, 16)
                
                Spacer()
                
                // Dismiss button
                Button(action: onDismiss) {
                    Text("Got it")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            LinearGradient(
                                colors: [.white, .white.opacity(0.9)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .cornerRadius(14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .padding(.top, 32)
        }
    }
}

#Preview {
    GeoRestrictionAlertView {
        print("Dismissed")
    }
}
