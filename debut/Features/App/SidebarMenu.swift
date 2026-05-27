import SwiftUI
import UIKit

// MARK: - Shell background color (matches web theme)
private let shellBackgroundColor = Color(red: 15/255, green: 25/255, blue: 35/255) // #0f1923

// MARK: - Sidebar Push Layout (Content Shift with Recessed Panel)
struct SidebarPushLayout<Sidebar: View, Content: View>: View {
    @Binding var isPresented: Bool
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let content: () -> Content
    
    // Sidebar width: min(300pt, 80% of screen)
    private func sidebarWidth(for screenWidth: CGFloat) -> CGFloat {
        min(300, screenWidth * 0.8)
    }
    
    // iOS-native feeling spring (matches cubic-bezier(0.32, 0.72, 0, 1))
    private var sidebarAnimation: Animation {
        .spring(response: 0.3, dampingFraction: 0.85)
    }
    
    var body: some View {
        GeometryReader { geometry in
            let screenWidth = geometry.size.width
            let menuWidth = sidebarWidth(for: screenWidth)
            let contentOffset = isPresented ? menuWidth : 0
            
            // Corner radius: 16pt on left edges when open, 0 when closed
            let cornerRadius: CGFloat = isPresented ? 16 : 0
            
            ZStack(alignment: .leading) {
                // Background fill (always visible behind everything)
                shellBackgroundColor.ignoresSafeArea()
                
                // Menu panel (fixed behind content)
                ZStack(alignment: .trailing) {
                    sidebar()
                    
                    // Recessed shadow gradient on right edge - makes menu look sunken behind content
                    LinearGradient(
                        colors: [.black.opacity(0.15), .clear],
                        startPoint: .trailing,
                        endPoint: .leading
                    )
                    .frame(width: 30)
                    .allowsHitTesting(false)
                }
                .frame(width: menuWidth)
                .frame(maxHeight: .infinity, alignment: .top)
                
                // Main content container (slides right to reveal menu)
                // Use a container that extends into safe areas
                Color.clear
                    .ignoresSafeArea()
                    .overlay(
                        content()
                            .ignoresSafeArea()
                    )
                    .frame(width: screenWidth)
                    .clipShape(
                        // Only apply corner radius when menu is open
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
                    // Subtle white border for edge definition when open
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(Color.white.opacity(isPresented ? 0.05 : 0), lineWidth: 1)
                            .ignoresSafeArea()
                    )
                    .offset(x: contentOffset)
                    // Multi-layered left-edge shadow (content elevated above menu)
                    .shadow(color: .black.opacity(isPresented ? 0.5 : 0), radius: 16, x: -4, y: 0)
                    .shadow(color: .black.opacity(isPresented ? 0.3 : 0), radius: 40, x: -12, y: 0)
                    // Tap visible content to close
                    .simultaneousGesture(
                        isPresented ?
                        TapGesture().onEnded {
                            HapticManager.shared.buttonPress()
                            withAnimation(sidebarAnimation) {
                                isPresented = false
                            }
                        } : nil
                    )
                    // Swipe left to close (threshold: 50pt)
                    .simultaneousGesture(
                        isPresented ?
                        DragGesture(minimumDistance: 20)
                            .onEnded { value in
                                if value.translation.width < -50 {
                                    HapticManager.shared.buttonPress()
                                    withAnimation(sidebarAnimation) {
                                        isPresented = false
                                    }
                                }
                            } : nil
                    )
            }
        }
        .ignoresSafeArea()
        .animation(sidebarAnimation, value: isPresented)
    }
}

// MARK: - Theme colors (matches web)
private enum MenuTheme {
    static let background = Color(red: 15/255, green: 25/255, blue: 35/255) // #0f1923
    static let winGreen = Color(red: 51/255, green: 242/255, blue: 128/255) // rgb(51, 242, 128)
    static let loseRed = Color(red: 255/255, green: 89/255, blue: 89/255) // rgb(255, 89, 89)
    static let textPrimary = Color.white.opacity(0.9)
    static let textSecondary = Color.white.opacity(0.7)
    static let textMuted = Color.white.opacity(0.4)
    static let cardBackground = Color.white.opacity(0.04)
    static let cardBorder = Color.white.opacity(0.06)
}

// MARK: - Sidebar Menu Panel
struct SidebarMenuPanel: View {
    @Binding var isPresented: Bool
    @ObservedObject var privyManager: PrivyManager
    @ObservedObject var gameState: SlotGameState
    var onProfile: () -> Void
    var onWallet: () -> Void
    var onLeaderboard: () -> Void
    var onReferrals: () -> Void
    var onFeed: () -> Void
    var onHistory: () -> Void
    var onSettings: () -> Void
    
    private var sidebarAnimation: Animation {
        .spring(response: 0.3, dampingFraction: 0.85)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header with logo
            VStack(alignment: .leading, spacing: 16) {
                Image("logo1")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 28)
                
                // Balance card
                balanceCard
            }
            .padding(.horizontal, 20)
            .padding(.top, max(40, UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first?.windows.first?.safeAreaInsets.top ?? 40))
            .padding(.bottom, 24)
            
            // Menu items
            VStack(alignment: .leading, spacing: 0) {
                MenuItemRow(icon: "person.fill", title: "Profile", showChevron: true) {
                    closeAndNavigate { onProfile() }
                }
                
                MenuItemRow(icon: "wallet.pass.fill", title: "Wallet", showChevron: true) {
                    closeAndNavigate { onWallet() }
                }
                
                MenuItemRow(icon: "trophy.fill", title: "Leaderboard", showChevron: true) {
                    closeAndNavigate { onLeaderboard() }
                }
                
                MenuItemRow(icon: "person.2.fill", title: "Referrals", showChevron: true) {
                    closeAndNavigate { onReferrals() }
                }
                
                MenuItemRow(icon: "clock.arrow.circlepath", title: "History", showChevron: true) {
                    closeAndNavigate { onHistory() }
                }
            }
            .padding(.horizontal, 20)
            
            Spacer()
            
            // Bottom actions
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white.opacity(0.06))
                    .frame(height: 1)
                
                HStack {
                    // Logout
                    Button(action: {
                        HapticManager.shared.buttonPress()
                        privyManager.logout()
                        closeMenu()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 18, weight: .medium))
                            Text("Logout")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(MenuTheme.loseRed)
                    }
                    
                    Spacer()
                    
                    // Settings
                    Button(action: {
                        closeAndNavigate { onSettings() }
                    }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundColor(MenuTheme.textMuted)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .padding(.bottom, max(20, UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first?.windows.first?.safeAreaInsets.bottom ?? 20))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(MenuTheme.background.ignoresSafeArea())
    }
    
    // MARK: - Balance Card
    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Balance display
            VStack(alignment: .leading, spacing: 4) {
                Text("PERPS BALANCE")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.5)
                    .foregroundColor(MenuTheme.textMuted)
                
                Text("$\(String(format: "%.2f", gameState.balance))")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(MenuTheme.textPrimary)
            }
            
            // Wallet address (copyable)
            if let walletAddress = privyManager.embeddedWalletAddress {
                Button(action: {
                    UIPasteboard.general.string = walletAddress
                    HapticManager.shared.selectionChanged()
                }) {
                    HStack(spacing: 6) {
                        Text(walletAddress.prefix(6) + "..." + walletAddress.suffix(4))
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(MenuTheme.textMuted)
                        
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(MenuTheme.textMuted)
                    }
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            // Deposit/Withdraw buttons
            HStack(spacing: 8) {
                // Deposit button (green tinted)
                Button(action: {
                    closeAndNavigate { onWallet() }
                }) {
                    Text("Deposit")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(MenuTheme.winGreen)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(
                            Capsule()
                                .fill(MenuTheme.winGreen.opacity(0.1))
                                .overlay(
                                    Capsule()
                                        .stroke(MenuTheme.winGreen.opacity(0.15), lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(PlainButtonStyle())
                
                // Withdraw button (neutral)
                Button(action: {
                    closeAndNavigate { onWallet() }
                }) {
                    Text("Withdraw")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(MenuTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(
                            Capsule()
                                .fill(MenuTheme.cardBackground)
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(MenuTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(MenuTheme.cardBorder, lineWidth: 1)
                )
        )
    }
    
    private func closeMenu() {
        withAnimation(sidebarAnimation) {
            isPresented = false
        }
    }
    
    private func closeAndNavigate(_ action: @escaping () -> Void) {
        HapticManager.shared.buttonPress()
        closeMenu()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            action()
        }
    }
}

// MARK: - Menu Item Row
struct MenuItemRow: View {
    let icon: String
    let title: String
    var showChevron: Bool = false
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(width: 20, height: 20)
                
                Text(title)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
                
                Spacer()
                
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.3))
                }
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Legacy Menu Item (kept for compatibility)
struct MenuItemButton: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    var body: some View {
        MenuItemRow(icon: icon, title: title, action: action)
    }
}
