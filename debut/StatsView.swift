import SwiftUI

struct StatsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var backend = BackendAPIManager.shared
    @ObservedObject var supabase = SupabaseManager.shared
    @ObservedObject var privyManager: PrivyManager
    @State private var isLoading = true
    @State private var currentProfile: UserProfileResponse?
    @State private var supabaseProfile: UserProfile?
    
    init(privyManager: PrivyManager? = nil) {
        // Allow optional privyManager for preview
        if let privyManager = privyManager {
            self.privyManager = privyManager
        } else {
            self.privyManager = PrivyManager()
        }
    }
    
    var body: some View {
        ZStack {
            ProfileBackground()
            
            VStack(spacing: 0) {
                header
                    .padding(.top, 10)
                
                if isLoading {
                    // Skeleton loading state
                    VStack(spacing: 20) {
                        SkeletonCircle(size: 60)
                        
                        SkeletonTextLine(width: 120, height: 24)
                        
                        VStack(spacing: 8) {
                            SkeletonTextLine(width: 100, height: 14)
                            SkeletonTextLine(width: 150, height: 36)
                        }
                        .padding(.top, 16)
                        
                        HStack(spacing: 32) {
                            VStack(spacing: 4) {
                                SkeletonTextLine(width: 50, height: 20)
                                SkeletonTextLine(width: 60, height: 12)
                            }
                            
                            VStack(spacing: 4) {
                                SkeletonTextLine(width: 30, height: 20)
                                SkeletonTextLine(width: 70, height: 12)
                            }
                        }
                        .padding(.top, 8)
                    }
                    .padding(32)
                    .background(
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color.black.opacity(0.3))
                            .background(
                                RoundedRectangle(cornerRadius: 24)
                                    .fill(.ultraThinMaterial)
                                    .opacity(0.2)
                            )
                    )
                    .padding(.horizontal, 32)
                } else {
                    // Stats content from backend and Supabase
                    let backendProfile = currentProfile
                    let supaProfile = supabaseProfile
                    
                    // Use Supabase PNL if available, otherwise backend
                    let totalPnl = supaProfile?.totalPnl ?? backendProfile?.balance.realizedPnl ?? 0
                    let pnlColor = totalPnl >= 0 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
                    
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 24) {
                            // Header Icon and Title
                            VStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    Color.blue.opacity(0.3),
                                                    Color.purple.opacity(0.2)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 80, height: 80)
                                    
                                    Image(systemName: "chart.bar.fill")
                                        .font(.system(size: 36, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.9))
                                }
                                
                                Text("Your Stats")
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                            }
                            .padding(.top, 8)
                            
                            HStack(spacing: 12) {
                                // Balance Card
                                VStack(spacing: 10) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "dollarsign.circle.fill")
                                            .font(.system(size: 16))
                                            .foregroundColor(.white.opacity(0.7))
                                        Text("Balance")
                                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                                            .foregroundColor(.white.opacity(0.7))
                                    }
                                    Text("$\(String(format: "%.2f", backendProfile?.balance.available ?? supaProfile?.balance ?? 0))")
                                        .font(.system(size: 32, weight: .black, design: .rounded))
                                        .foregroundColor(.white)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(20)
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(0.15),
                                                    Color.white.opacity(0.08)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .background(
                                            RoundedRectangle(cornerRadius: 20)
                                                .fill(.ultraThinMaterial)
                                                .opacity(0.3)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 20)
                                                .stroke(
                                                    LinearGradient(
                                                        colors: [
                                                            Color.white.opacity(0.2),
                                                            Color.white.opacity(0.05)
                                                        ],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    ),
                                                    lineWidth: 1
                                                )
                                        )
                                )
                                
                                // P&L Card
                                VStack(spacing: 10) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.up.right.circle.fill")
                                            .font(.system(size: 16))
                                            .foregroundColor(.white.opacity(0.7))
                                        Text("Total P&L")
                                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                                            .foregroundColor(.white.opacity(0.7))
                                    }
                                    Text("\(totalPnl >= 0 ? "+" : "")$\(String(format: "%.2f", totalPnl))")
                                        .font(.system(size: 32, weight: .black, design: .rounded))
                                        .foregroundColor(pnlColor)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(20)
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    pnlColor.opacity(0.2),
                                                    pnlColor.opacity(0.08)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .background(
                                            RoundedRectangle(cornerRadius: 20)
                                                .fill(.ultraThinMaterial)
                                                .opacity(0.3)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 20)
                                                .stroke(
                                                    LinearGradient(
                                                        colors: [
                                                            pnlColor.opacity(0.3),
                                                            pnlColor.opacity(0.1)
                                                        ],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    ),
                                                    lineWidth: 1
                                                )
                                        )
                                )
                            }
                            
                            // Trading Stats Section - use Supabase data
                            let totalSpins = supaProfile?.totalSpins ?? backendProfile?.stats.totalTrades ?? 0
                            let totalVolume = supaProfile?.totalVolume ?? backendProfile?.stats.totalVolume ?? 0
                            let wins = supaProfile?.wins ?? 0
                            let losses = supaProfile?.losses ?? 0
                            let openPositions = backendProfile?.stats.openPositions ?? 0
                            
                            if totalSpins > 0 || openPositions > 0 {
                                VStack(alignment: .leading, spacing: 16) {
                                    HStack {
                                        Image(systemName: "chart.line.uptrend.xyaxis")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white.opacity(0.7))
                                        Text("Trading Performance")
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                            .foregroundColor(.white)
                                        Spacer()
                                    }
                                    
                                    // Row 1: Spins, Wins, Losses
                                    LazyVGrid(columns: [
                                        GridItem(.flexible()),
                                        GridItem(.flexible()),
                                        GridItem(.flexible())
                                    ], spacing: 12) {
                                        StatCard(
                                            value: "\(totalSpins)",
                                            label: "Spins",
                                            icon: "arrow.triangle.2.circlepath",
                                            color: .white
                                        )
                                        
                                        StatCard(
                                            value: "\(wins)",
                                            label: "Wins",
                                            icon: "checkmark.circle.fill",
                                            color: Color(red: 0.2, green: 0.95, blue: 0.5)
                                        )
                                        
                                        StatCard(
                                            value: "\(losses)",
                                            label: "Losses",
                                            icon: "xmark.circle.fill",
                                            color: Color(red: 1.0, green: 0.35, blue: 0.35)
                                        )
                                    }
                                    
                                    // Row 2: Win Rate, Volume, Open
                                    let winRate = totalSpins > 0 ? (Double(wins) / Double(totalSpins)) * 100 : 0
                                    
                                    LazyVGrid(columns: [
                                        GridItem(.flexible()),
                                        GridItem(.flexible()),
                                        GridItem(.flexible())
                                    ], spacing: 12) {
                                        StatCard(
                                            value: String(format: "%.1f%%", winRate),
                                            label: "Win Rate",
                                            icon: "percent",
                                            color: winRate >= 50 ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
                                        )
                                        
                                        StatCard(
                                            value: "$\(formatVolume(totalVolume))",
                                            label: "Volume",
                                            icon: "dollarsign.circle.fill",
                                            color: .white
                                        )
                                        
                                        StatCard(
                                            value: "\(openPositions)",
                                            label: "Open",
                                            icon: "chart.bar.fill",
                                            color: Color.blue
                                        )
                                    }
                                }
                                .padding(24)
                                .background(
                                    RoundedRectangle(cornerRadius: 24)
                                        .fill(Color.black.opacity(0.4))
                                        .background(
                                            RoundedRectangle(cornerRadius: 24)
                                                .fill(.ultraThinMaterial)
                                                .opacity(0.3)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 24)
                                                .stroke(
                                                    LinearGradient(
                                                        colors: [
                                                            Color.white.opacity(0.15),
                                                            Color.white.opacity(0.05)
                                                        ],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    ),
                                                    lineWidth: 1
                                                )
                                        )
                                )
                                
                                // Best/Worst Trades from Supabase
                                if let profile = supaProfile, (profile.biggestWin > 0 || profile.biggestLoss < 0) {
                                    LazyVGrid(columns: [
                                        GridItem(.flexible()),
                                        GridItem(.flexible())
                                    ], spacing: 12) {
                                        if profile.biggestWin > 0 {
                                            StatCard(
                                                value: "+$\(String(format: "%.2f", profile.biggestWin))",
                                                label: "Best Trade",
                                                icon: "arrow.up.right.circle.fill",
                                                color: Color(red: 0.2, green: 0.95, blue: 0.5)
                                            )
                                        }
                                        
                                        if profile.biggestLoss < 0 {
                                            StatCard(
                                                value: "-$\(String(format: "%.2f", abs(profile.biggestLoss)))",
                                                label: "Worst Trade",
                                                icon: "arrow.down.right.circle.fill",
                                                color: Color(red: 1.0, green: 0.35, blue: 0.35)
                                            )
                                        }
                                    }
                                    .padding(24)
                                    .background(
                                        RoundedRectangle(cornerRadius: 24)
                                            .fill(Color.black.opacity(0.4))
                                            .background(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .fill(.ultraThinMaterial)
                                                    .opacity(0.3)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .stroke(
                                                        LinearGradient(
                                                            colors: [
                                                                Color.white.opacity(0.15),
                                                                Color.white.opacity(0.05)
                                                            ],
                                                            startPoint: .topLeading,
                                                            endPoint: .bottomTrailing
                                                        ),
                                                        lineWidth: 1
                                                    )
                                            )
                                    )
                                }
                                
                                // Balance Details from Backend
                                if let profile = backendProfile {
                                    HStack(spacing: 12) {
                                        StatCard(
                                            value: "$\(String(format: "%.2f", profile.balance.available))",
                                            label: "Available",
                                            icon: "wallet.pass.fill",
                                            color: Color(red: 0.2, green: 0.95, blue: 0.5)
                                        )
                                        
                                        StatCard(
                                            value: "$\(String(format: "%.2f", profile.balance.locked))",
                                            label: "Locked",
                                            icon: "lock.fill",
                                            color: Color.orange
                                        )
                                    }
                                    .padding(24)
                                    .background(
                                        RoundedRectangle(cornerRadius: 24)
                                            .fill(Color.black.opacity(0.4))
                                            .background(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .fill(.ultraThinMaterial)
                                                    .opacity(0.3)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 24)
                                                    .stroke(
                                                        LinearGradient(
                                                            colors: [
                                                                Color.white.opacity(0.15),
                                                                Color.white.opacity(0.05)
                                                            ],
                                                            startPoint: .topLeading,
                                                            endPoint: .bottomTrailing
                                                        ),
                                                        lineWidth: 1
                                                    )
                                            )
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 40)
                    }
                }
                
                Spacer()
            }
        }
        .onAppear {
            // Load profile from both backend and Supabase
            Task {
                isLoading = true
                guard let userId = privyManager.userId else {
                    await MainActor.run {
                        isLoading = false
                    }
                    return
                }
                
                // Fetch both in parallel
                async let backendTask: UserProfileResponse? = {
                    do {
                        return try await backend.fetchProfile()
                    } catch {
                        print("⚠️ Failed to load backend stats: \(error.localizedDescription)")
                        return nil
                    }
                }()
                
                async let supabaseTask: Void = {
                    await supabase.fetchOrCreateProfile(
                        privyUserId: userId,
                        walletAddress: privyManager.embeddedWalletAddress
                    )
                }()
                
                let backendProfile = await backendTask
                _ = await supabaseTask
                
                await MainActor.run {
                    currentProfile = backendProfile
                    supabaseProfile = supabase.currentProfile
                    isLoading = false
                }
            }
        }
    }
    
    // MARK: - Format Volume
    private func formatVolume(_ volume: Double) -> String {
        if volume >= 1_000_000 {
            return String(format: "%.1fM", volume / 1_000_000)
        } else if volume >= 1_000 {
            return String(format: "%.1fK", volume / 1_000)
        } else {
            return String(format: "%.0f", volume)
        }
    }
    
    // MARK: - Stat Card Component
    private struct StatCard: View {
        let value: String
        let label: String
        let icon: String
        let color: Color
        
        var body: some View {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 14))
                        .foregroundColor(color.opacity(0.8))
                    Text(value)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(color)
                }
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.08),
                                Color.white.opacity(0.03)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(.ultraThinMaterial)
                            .opacity(0.15)
                    )
            )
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
            
            Text("Stats")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20)
    }
}

#Preview {
    StatsView(privyManager: PrivyManager())
}
