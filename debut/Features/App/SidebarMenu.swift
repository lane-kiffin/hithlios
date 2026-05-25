import SwiftUI
import UIKit

// MARK: - Sidebar Menu
struct SidebarMenu: View {
    @Binding var isPresented: Bool
    @ObservedObject var privyManager: PrivyManager
    var onProfile: () -> Void
    var onWallet: () -> Void
    var onLeaderboard: () -> Void
    var onReferrals: () -> Void
    var onFeed: () -> Void
    var onHistory: () -> Void
    var onSettings: () -> Void
    
    // Sidebar width - slightly wider on iPad but not too wide
    private var sidebarWidth: CGFloat {
        DeviceIdiom.isIPad ? 340 : 280
    }
    
    var body: some View {
        ZStack {
            // Dimmed background
            if isPresented {
                Color.black.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture {
                        HapticManager.shared.buttonPress()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            isPresented = false
                        }
                    }
                    .transition(.opacity)
            }
            
            // Sidebar panel
            HStack(spacing: 0) {
                if isPresented {
                    VStack(alignment: .leading, spacing: 0) {
                        // Header
                        VStack(alignment: .leading, spacing: AdaptiveLayout.fineScaled(8)) {
                            // Logo
                            Image("logo1")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(height: AdaptiveLayout.scaled(32))
                            
                            // User info with copy button
                            if let walletAddress = privyManager.embeddedWalletAddress {
                                Button(action: {
                                    UIPasteboard.general.string = walletAddress
                                    HapticManager.shared.selectionChanged()
                                }) {
                                    HStack(spacing: AdaptiveLayout.fineScaled(6)) {
                                        Text(walletAddress.prefix(6) + "..." + walletAddress.suffix(4))
                                            .font(.system(size: AdaptiveLayout.captionTextSize + 2, weight: .semibold, design: .monospaced))
                                            .foregroundColor(.white.opacity(0.7))
                                        
                                        Image(systemName: "doc.on.doc")
                                            .font(.system(size: AdaptiveLayout.captionTextSize, weight: .medium))
                                            .foregroundColor(.white.opacity(0.5))
                                    }
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(.horizontal, AdaptiveLayout.cardPadding)
                        .padding(.top, AdaptiveLayout.scaled(70))
                        .padding(.bottom, AdaptiveLayout.scaled(32))
                        
                        // Menu items
                        VStack(spacing: AdaptiveLayout.fineScaled(4)) {
                            MenuItemButton(icon: "person.fill", title: "Profile") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onProfile()
                                }
                            }
                            
                            MenuItemButton(icon: "wallet.pass.fill", title: "Trading Account") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onWallet()
                                }
                            }
                            
                            MenuItemButton(icon: "trophy.fill", title: "Leaderboard") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onLeaderboard()
                                }
                            }
                            
                            MenuItemButton(icon: "person.2.fill", title: "Referrals") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onReferrals()
                                }
                            }
                            
                            MenuItemButton(icon: "clock.arrow.circlepath", title: "History") {
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onHistory()
                                }
                            }
                        }
                        .padding(.horizontal, AdaptiveLayout.standardSpacing)
                        
                        Spacer()
                        
                        // Bottom row: Logout on left, Settings gear on right
                        HStack {
                            // Logout button (left)
                            Button(action: {
                                HapticManager.shared.buttonPress()
                                privyManager.logout()
                                closeMenu()
                            }) {
                                HStack(spacing: AdaptiveLayout.fineScaled(8)) {
                                    Image(systemName: "rectangle.portrait.and.arrow.right")
                                        .font(.system(size: AdaptiveLayout.headerTitleSize, weight: .semibold))
                                    Text("Logout")
                                        .font(.system(size: AdaptiveLayout.bodyTextSize + 1, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(.red)
                            }
                            
                            Spacer()
                            
                            // Settings gear (right)
                            Button(action: {
                                HapticManager.shared.buttonPress()
                                closeMenu()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    onSettings()
                                }
                            }) {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: AdaptiveLayout.headerTitleSize + 4, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                        .padding(.horizontal, AdaptiveLayout.cardPadding)
                        .padding(.bottom, AdaptiveLayout.scaled(40))
                    }
                    .frame(width: sidebarWidth)
                    .background(
                        ZStack {
                            // Premium dark glass background
                            Color.black.opacity(0.95)
                            
                            // Ultra-thin material blur
                            RoundedRectangle(cornerRadius: 0)
                                .fill(.ultraThinMaterial)
                                .opacity(0.3)
                            
                            // Subtle inner glow
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.12),
                                    Color.white.opacity(0.03),
                                    Color.white.opacity(0.01)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            
                            // Accent glow on left edge
                            LinearGradient(
                                colors: [
                                    Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.15),
                                    Color.clear
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        }
                        .ignoresSafeArea()
                    )
                    .overlay(
                        // Stronger right edge highlight
                        Rectangle()
                            .fill(Color.white.opacity(0.2))
                            .frame(width: 2)
                            .ignoresSafeArea(),
                        alignment: .trailing
                    )
                    .shadow(color: Color.black.opacity(0.5), radius: 20, x: 5, y: 0)
                    .transition(.move(edge: .leading))
                }
                
                Spacer()
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isPresented)
    }
    
    private func closeMenu() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            isPresented = false
        }
    }
}

// MARK: - Menu Item Button
struct MenuItemButton: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            HapticManager.shared.buttonPress()
            action()
        }) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 24)
                
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isPressed ? Color.white.opacity(0.15) : Color.clear)
                    
                    // Subtle left accent bar when pressed
                    if isPressed {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.2),
                                        Color.clear
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    }
                }
            )
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.easeOut(duration: 0.1)) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.15)) { isPressed = false }
                }
        )
    }
}
