import Foundation
import Combine
import Supabase

// MARK: - Supabase Manager
class SupabaseManager: ObservableObject {
    static let shared = SupabaseManager()
    
    // Supabase credentials
    private let supabaseURLString = "https://jcbzidypktjfagrdqooj.supabase.co"
    private let supabaseKey = "sb_publishable_QdS0BkfP2B2PzejECoEW8A_kb31fMn3"
    
    private(set) var client: SupabaseClient?
    
    @Published var currentProfile: UserProfile?
    @Published var isLoading = false
    @Published var error: String?
    
    // Check if Supabase is properly configured
    var isConfigured: Bool {
        !supabaseURLString.contains("YOUR_SUPABASE") && 
        !supabaseKey.contains("YOUR_SUPABASE")
    }
    
    private init() {
        // Only create client if properly configured
        if let url = URL(string: supabaseURLString), isConfigured {
            client = SupabaseClient(
                supabaseURL: url,
                supabaseKey: supabaseKey,
                options: SupabaseClientOptions(
                    auth: SupabaseClientOptions.AuthOptions(
                        flowType: .implicit
                    )
                )
            )
        }
    }
    
    // MARK: - Profile Operations
    
    /// Fetch or create user profile using Privy user ID
    @MainActor
    func fetchOrCreateProfile(privyUserId: String, walletAddress: String?) async {
        // Skip if not configured
        guard isConfigured, let client = client else {
            // Create mock profile for development
            var mockProfile = UserProfile.empty(id: privyUserId)
            mockProfile.walletAddress = walletAddress
            mockProfile.balance = 10000 // Starting balance for testing
            currentProfile = mockProfile
            return
        }
        
        isLoading = true
        error = nil
        
        do {
            // Try to fetch existing profile
            let response: UserProfile? = try await client
                .from("profiles")
                .select()
                .eq("id", value: privyUserId)
                .single()
                .execute()
                .value
            
            if var profile = response {
                // Update wallet address if changed
                if let wallet = walletAddress, profile.walletAddress != wallet {
                    try await updateWalletAddress(wallet, for: privyUserId)
                    profile.walletAddress = wallet
                }
                currentProfile = profile
            } else {
                // Create new profile
                let newProfile = UserProfile.empty(id: privyUserId)
                try await createProfile(newProfile, walletAddress: walletAddress)
            }
        } catch {
            // Profile doesn't exist, create it
            let newProfile = UserProfile.empty(id: privyUserId)
            do {
                try await createProfile(newProfile, walletAddress: walletAddress)
            } catch {
                self.error = "Failed to create profile: \(error.localizedDescription)"
            }
        }
        
        isLoading = false
    }
    
    /// Update wallet address
    @MainActor
    func updateWalletAddress(_ walletAddress: String, for userId: String) async throws {
        guard let client = client else {
            currentProfile?.walletAddress = walletAddress
            return
        }
        
        try await client
            .from("profiles")
            .update(["wallet_address": walletAddress])
            .eq("id", value: userId)
            .execute()
        
        currentProfile?.walletAddress = walletAddress
    }
    
    /// Create a new user profile
    @MainActor
    private func createProfile(_ profile: UserProfile, walletAddress: String?) async throws {
        guard let client = client else { return }
        
        // Starting balance for new users
        let startingBalance: Double = 10000.0
        
        var profileData: [String: AnyJSON] = [
            "id": .string(profile.id),
            "balance": .double(startingBalance),
            "total_volume": .double(0),
            "total_pnl": .double(0),
            "total_spins": .integer(0),
            "wins": .integer(0),
            "losses": .integer(0),
            "biggest_win": .double(0),
            "biggest_loss": .double(0),
            "referral_count": .integer(0),
            "fees_earned": .double(0),
            "xp": .integer(0)
        ]
        
        if let wallet = walletAddress {
            profileData["wallet_address"] = .string(wallet)
        }
        
        // Generate unique referral code
        let referralCode = generateReferralCode(for: profile.id)
        profileData["referral_code"] = .string(referralCode)
        
        try await client
            .from("profiles")
            .insert(profileData)
            .execute()
        
        // Fetch the created profile
        let created: UserProfile = try await client
            .from("profiles")
            .select()
            .eq("id", value: profile.id)
            .single()
            .execute()
            .value
        
        currentProfile = created
    }
    
    /// Update username
    @MainActor
    func updateUsername(_ username: String, for userId: String) async throws {
        guard let client = client else {
            currentProfile?.username = username
            return
        }
        
        try await client
            .from("profiles")
            .update(["username": username])
            .eq("id", value: userId)
            .execute()
        
        currentProfile?.username = username
    }
    
    /// Update profile image URL
    @MainActor
    func updateProfileImage(url: String, for userId: String) async throws {
        guard let client = client else { return }
        
        try await client
            .from("profiles")
            .update(["profile_image_url": url])
            .eq("id", value: userId)
            .execute()
        
        currentProfile?.profileImageUrl = url
    }
    
    /// Update user balance
    @MainActor
    func updateBalance(_ newBalance: Double, for userId: String) async throws {
        guard let client = client else {
            currentProfile?.balance = newBalance
            return
        }
        
        try await client
            .from("profiles")
            .update(["balance": newBalance])
            .eq("id", value: userId)
            .execute()
        
        currentProfile?.balance = newBalance
    }
    
    // MARK: - Trade & Stats Operations
    
    /// Record a completed trade and update user stats
    @MainActor
    func recordTrade(
        userId: String,
        asset: String,
        direction: String,
        leverage: Int,
        entryPrice: Double,
        exitPrice: Double,
        betAmount: Double,
        pnl: Double,
        newBalance: Double
    ) async throws {
        // Update local profile stats regardless of Supabase connection
        guard var profile = currentProfile else { return }
        
        profile.totalVolume += betAmount
        profile.totalPnl += pnl
        profile.totalSpins += 1
        profile.balance = newBalance // Use the actual balance from game state
        
        if pnl > 0 {
            profile.wins += 1
            if pnl > profile.biggestWin {
                profile.biggestWin = pnl
            }
        } else if pnl < 0 {
            profile.losses += 1
            if pnl < profile.biggestLoss {
                profile.biggestLoss = pnl
            }
        }
        
        // XP calculation: 10 XP per spin + bonus for wins
        let xpGain = 10 + (pnl > 0 ? Int(pnl / 10) : 0)
        profile.xp += max(xpGain, 10)
        
        // Update local profile immediately
        currentProfile = profile
        
        // If Supabase not configured, we're done (local update only)
        guard let client = client else {
            print("Supabase not configured - trade recorded locally only")
            return
        }
        
        // Insert trade record to Supabase
        let tradeData: [String: AnyJSON] = [
            "id": .string(UUID().uuidString),
            "user_id": .string(userId),
            "asset": .string(asset),
            "direction": .string(direction),
            "leverage": .integer(leverage),
            "entry_price": .double(entryPrice),
            "exit_price": .double(exitPrice),
            "bet_amount": .double(betAmount),
            "pnl": .double(pnl),
            "status": .string("closed")
        ]
        
        try await client
            .from("trades")
            .insert(tradeData)
            .execute()
        
        // Update user stats in Supabase
        let statsUpdate: [String: AnyJSON] = [
            "total_volume": .double(profile.totalVolume),
            "total_pnl": .double(profile.totalPnl),
            "total_spins": .integer(profile.totalSpins),
            "balance": .double(profile.balance),
            "wins": .integer(profile.wins),
            "losses": .integer(profile.losses),
            "biggest_win": .double(profile.biggestWin),
            "biggest_loss": .double(profile.biggestLoss),
            "xp": .integer(profile.xp)
        ]
        
        try await client
            .from("profiles")
            .update(statsUpdate)
            .eq("id", value: userId)
            .execute()
    }
    
    /// Create an active trade for push notification monitoring
    @MainActor
    func createActiveTrade(
        tradeId: String,
        userId: String,
        deviceToken: String,
        asset: String,
        direction: String,
        leverage: Int,
        entryPrice: Double,
        betAmount: Double,
        positionMultiplier: Double = 1.0
    ) async throws {
        guard let client = client else {
            print("⚠️ Supabase not configured - active trade not created")
            return
        }
        
        let activeTradeData: [String: AnyJSON] = [
            "id": .string(tradeId),
            "user_id": .string(userId),
            "device_token": .string(deviceToken),
            "asset": .string(asset),
            "direction": .string(direction),
            "leverage": .integer(leverage),
            "entry_price": .double(entryPrice),
            "bet_amount": .double(betAmount),
            "position_multiplier": .double(positionMultiplier),
            "status": .string("open")
        ]
        
        try await client
            .from("active_trades")
            .insert(activeTradeData)
            .execute()
        
        print("✅ Active trade created for push notifications: \(tradeId)")
    }
    
    /// Close an active trade (when trade is closed)
    @MainActor
    func closeActiveTrade(tradeId: String) async throws {
        guard let client = client else { return }
        
        try await client
            .from("active_trades")
            .update(["status": "closed"])
            .eq("id", value: tradeId)
            .execute()
        
        print("✅ Active trade closed: \(tradeId)")
    }
    
    // MARK: - Profile Image Storage
    
    /// Upload profile image to Supabase Storage
    @MainActor
    func uploadProfileImage(_ imageData: Data, for userId: String) async throws -> String {
        guard let client = client else { return "" }
        
        let fileName = "\(userId)/avatar.jpg"
        
        // Upload to storage bucket
        try await client.storage
            .from("avatars")
            .upload(fileName, data: imageData, options: FileOptions(contentType: "image/jpeg", upsert: true))
        
        // Get public URL
        let publicURL = try client.storage
            .from("avatars")
            .getPublicURL(path: fileName)
        
        // Update profile with image URL
        try await updateProfileImage(url: publicURL.absoluteString, for: userId)
        
        return publicURL.absoluteString
    }
    
    // MARK: - Referral System
    
    /// Apply referral code
    @MainActor
    func applyReferralCode(_ code: String, for userId: String) async throws -> Bool {
        guard let client = client else { return false }
        
        // Find referrer by code
        let referrer: UserProfile? = try await client
            .from("profiles")
            .select()
            .eq("referral_code", value: code.uppercased())
            .single()
            .execute()
            .value
        
        guard let referrer = referrer, referrer.id != userId else {
            return false
        }
        
        // Update current user's referred_by
        try await client
            .from("profiles")
            .update(["referred_by": referrer.id])
            .eq("id", value: userId)
            .execute()
        
        // Increment referrer's referral count
        try await client
            .from("profiles")
            .update(["referral_count": referrer.referralCount + 1])
            .eq("id", value: referrer.id)
            .execute()
        
        return true
    }
    
    // MARK: - Leaderboard
    
    /// Fetch leaderboard from Supabase profiles table, ordered by total_pnl
    @MainActor
    func fetchLeaderboard(limit: Int = 50, offset: Int = 0) async throws -> [LeaderboardEntry] {
        guard let client = client else {
            return []
        }
        
        // Fetch profiles ordered by total_pnl descending
        let profiles: [UserProfile] = try await client
            .from("profiles")
            .select()
            .order("total_pnl", ascending: false)
            .range(from: offset, to: offset + limit - 1)
            .execute()
            .value
        
        // Convert to LeaderboardEntry format with rank
        return profiles.enumerated().map { index, profile in
            // Use wallet address or fallback to user ID prefix
            let walletAddr: String
            if let wallet = profile.walletAddress, !wallet.isEmpty {
                walletAddr = wallet
            } else {
                // Fallback: use first 6 and last 4 chars of user ID
                let id = profile.id
                if id.count >= 10 {
                    walletAddr = String(id.prefix(6)) + "..." + String(id.suffix(4))
                } else {
                    walletAddr = id.prefix(6) + "..."
                }
            }
            
            return LeaderboardEntry(
                rank: offset + index + 1,
                username: profile.username,
                walletAddress: walletAddr,
                realizedPnl: profile.totalPnl, // Real PNL value from Supabase
                totalTrades: profile.totalSpins,
                totalVolume: profile.totalVolume,
                profileImageUrl: profile.profileImageUrl
            )
        }
    }
    
    // MARK: - Helpers
    
    private func generateReferralCode(for userId: String) -> String {
        let characters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        let prefix = String(userId.prefix(4)).uppercased()
        let suffix = String((0..<4).map { _ in characters.randomElement()! })
        return "\(prefix)\(suffix)"
    }
}

