import SwiftUI

struct ProfileView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    @ObservedObject var backend = BackendAPIManager.shared
    
    var body: some View {
        ZStack {
            ProfileBackground()
            
            VStack(spacing: 0) {
                header
                    .padding(.top, 10)
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        // Profile Card
                        profileCard
                        
                        // Account Info
                        accountInfoCard
                        
                        // Wallet Address
                        if let wallet = privyManager.embeddedWalletAddress {
                            walletCard(address: wallet)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 40)
                }
            }
        }
        .onAppear {
            // Refresh account info
            Task {
                _ = try? await backend.fetchPositions()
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
        VStack(spacing: 16) {
            // Avatar
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 80, height: 80)
                
                Text("🎰")
                    .font(.system(size: 40))
            }
            
            // User ID
            if let userId = privyManager.userId {
                Text(String(userId.prefix(8)) + "...")
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(cardBackground)
    }
    
    // MARK: - Account Info Card
    private var accountInfoCard: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Account")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                Spacer()
            }
            
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Account Value")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text("$\(String(format: "%.2f", backend.accountNav))")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Leverage")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text("\(String(format: "%.0f", backend.currentLeverage * 10))x")  // Display 10x real
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
            }
            
            // Open Positions
            if !backend.positions.isEmpty {
                Divider()
                    .background(Color.white.opacity(0.1))
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Open Positions")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    
                    ForEach(backend.positions) { position in
                        HStack {
                            Text("\(position.displayName)")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                            
                            Text(position.side)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(position.side == "LONG" ? .green : .red)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill((position.side == "LONG" ? Color.green : Color.red).opacity(0.2))
                                )
                            
                            Spacer()
                            
                            Text("\(position.unrealizedPnl >= 0 ? "+" : "")$\(String(format: "%.2f", position.unrealizedPnl * 10))")  // 10x display
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(position.unrealizedPnl >= 0 ? .green : .red)
                        }
                    }
                }
            }
        }
        .padding(20)
        .background(cardBackground)
    }
    
    // MARK: - Wallet Card
    private func walletCard(address: String) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Wallet")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                Spacer()
            }
            
            HStack {
                Text(address.prefix(6) + "..." + address.suffix(4))
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundColor(.white)
                
                Spacer()
                
                Button(action: {
                    UIPasteboard.general.string = address
                    HapticManager.shared.selectionChanged()
                }) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
        }
        .padding(20)
        .background(cardBackground)
    }
    
    // MARK: - Card Background
    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.45))
            
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .opacity(0.25)
            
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
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 8)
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
