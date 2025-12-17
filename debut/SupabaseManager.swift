import Foundation
import Combine
import Supabase

// MARK: - Supabase Manager
// Handles direct Supabase operations that don't go through the backend:
// - Profile image uploads/storage
// - Trade recaps with tick history (for replay/clips)
// - Profile image fetching (for leaderboard enrichment)
class SupabaseManager: ObservableObject {
    static let shared = SupabaseManager()
    
    // Supabase credentials - hitone-server project (clcqfsnycwpuvibzakgl)
    private let supabaseURLString = "https://clcqfsnycwpuvibzakgl.supabase.co"
    private let supabaseKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNsY3Fmc255Y3dwdXZpYnpha2dsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjU4OTMzNTYsImV4cCI6MjA4MTQ2OTM1Nn0.qim8tik6ikH2FcJ4cfAex8k7nSdsIU8Hexx0K_5VsYU"
    
    private(set) var client: SupabaseClient?
    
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
    
    // MARK: - Profile Image Operations
    
    /// Update profile image URL in users table
    @MainActor
    func updateProfileImage(url: String, for walletAddress: String) async throws {
        guard let client = client else { 
            print("⚠️ Supabase client not initialized")
            return 
        }
        
        // Update users table by wallet_address
        let normalizedWallet = walletAddress.lowercased()
        
        do {
            try await client
                .from("users")
                .update(["profile_image_url": url])
                .eq("wallet_address", value: normalizedWallet)
                .execute()
            
            print("✅ Profile image URL saved to Supabase for wallet: \(normalizedWallet)")
        } catch {
            print("❌ Failed to save profile image URL to Supabase: \(error)")
            throw error
        }
    }
    
    /// Upload profile image to Supabase Storage
    @MainActor
    func uploadProfileImage(_ imageData: Data, for walletAddress: String) async throws -> String {
        guard let client = client else { return "" }
        
        let normalizedWallet = walletAddress.lowercased()
        let fileName = "\(normalizedWallet)/avatar.jpg"
        
        // Upload to storage bucket
        try await client.storage
            .from("avatars")
            .upload(fileName, data: imageData, options: FileOptions(contentType: "image/jpeg", upsert: true))
        
        // Get public URL
        let publicURL = try client.storage
            .from("avatars")
            .getPublicURL(path: fileName)
        
        // Update users table with image URL
        try await updateProfileImage(url: publicURL.absoluteString, for: normalizedWallet)
        
        return publicURL.absoluteString
    }
    
    /// Fetch profile images for multiple wallet addresses (for leaderboard enrichment)
    @MainActor
    func fetchProfileImages(walletAddresses: [String]) async throws -> [String: String] {
        guard let client = client else {
            print("⚠️ fetchProfileImages: Supabase client not initialized")
            return [:]
        }
        
        // Normalize all wallet addresses to lowercase
        let normalizedAddresses = walletAddresses.map { $0.lowercased() }
        
        // Query users table for profile images by wallet address
        let response: [UserProfileImageRecord] = try await client
            .from("users")
            .select("wallet_address, profile_image_url")
            .in("wallet_address", values: normalizedAddresses)
            .execute()
            .value
        
        // Build dictionary of wallet_address -> profile_image_url
        var result: [String: String] = [:]
        for record in response {
            if let imageUrl = record.profileImageUrl, !imageUrl.isEmpty {
                result[record.walletAddress.lowercased()] = imageUrl
            }
        }
        
        return result
    }
    
    /// Fetch profile images by usernames (for leaderboard when wallet addresses are truncated)
    @MainActor
    func fetchProfileImagesByUsername(usernames: [String]) async throws -> [String: String] {
        guard let client = client else {
            print("⚠️ fetchProfileImagesByUsername: Supabase client not initialized")
            return [:]
        }
        
        // Filter out empty/nil usernames and normalize to lowercase
        let validUsernames = usernames.compactMap { $0.isEmpty ? nil : $0.lowercased() }
        guard !validUsernames.isEmpty else {
            return [:]
        }
        
        print("🔍 fetchProfileImagesByUsername: Querying \(validUsernames.count) usernames")
        
        // Query users table for profile images by username
        let response: [UserProfileByUsernameRecord] = try await client
            .from("users")
            .select("username, profile_image_url")
            .in("username", values: validUsernames)
            .execute()
            .value
        
        print("📦 fetchProfileImagesByUsername: Got \(response.count) results")
        
        // Build dictionary of username -> profile_image_url
        var result: [String: String] = [:]
        for record in response {
            if let username = record.username,
               let imageUrl = record.profileImageUrl,
               !imageUrl.isEmpty {
                result[username.lowercased()] = imageUrl
                print("  ✅ \(username): \(imageUrl.prefix(50))...")
            }
        }
        
        return result
    }
    
    // MARK: - Trade Recap Operations
    
    /// Save trade recap data to Supabase for clip playback and sharing
    @MainActor
    func saveTradeRecap(
        userId: String,
        username: String?,
        profileImageUrl: String?,
        asset: String,
        direction: String,
        leverage: Int,
        entryPrice: Double,
        closePrice: Double,
        betAmount: Double,
        totalPnl: Double,
        finalPnl: Double,
        realizedPnl: Double,
        tradeDuration: Double,
        totalBuys: Int,
        totalBuyAmount: Double,
        totalSells: Int,
        totalSellAmount: Double,
        tickHistory: [CGFloat],
        chartMarkers: [ChartMarker],
        tradeOpenedAt: Date?,
        tradeClosedAt: Date?
    ) async throws -> String {
        let recapId = UUID().uuidString
        
        // Generate referral link from username
        let referralLink: String? = username.map { "hit.one/\($0.lowercased())" }
        
        // Convert tick history to Double array for JSON
        let tickHistoryDouble = tickHistory.map { Double($0) }
        
        // If Supabase not configured, just return the ID (local-only mode)
        guard let client = client else {
            print("⚠️ Supabase not configured - trade recap saved locally only")
            return recapId
        }
        
        // Build the recap data
        var recapData: [String: AnyJSON] = [
            "user_id": .string(userId),
            "asset": .string(asset),
            "direction": .string(direction),
            "leverage": .integer(leverage),
            "entry_price": .double(entryPrice),
            "close_price": .double(closePrice),
            "bet_amount": .double(betAmount),
            "total_pnl": .double(totalPnl),
            "final_pnl": .double(finalPnl),
            "realized_pnl": .double(realizedPnl),
            "trade_duration": .double(tradeDuration),
            "total_buys": .integer(totalBuys),
            "total_buy_amount": .double(totalBuyAmount),
            "total_sells": .integer(totalSells),
            "total_sell_amount": .double(totalSellAmount)
        ]
        
        // Add username and referral link for clips
        if let username = username {
            recapData["username"] = .string(username)
        }
        if let referralLink = referralLink {
            recapData["referral_link"] = .string(referralLink)
        }
        if let profileImageUrl = profileImageUrl {
            recapData["profile_image_url"] = .string(profileImageUrl)
        }
        
        // Store tick history as JSONB array (must be actual array, not string)
        recapData["tick_history"] = .array(tickHistoryDouble.map { .double($0) })
        
        // Store chart markers as JSONB array
        let markersArray: [AnyJSON] = chartMarkers.map { marker in
            .object([
                "type": .string(marker.type == .buy ? "buy" : "sell"),
                "tickIndex": .integer(marker.tickIndex),
                "pnlValue": .double(Double(marker.pnlValue))
            ])
        }
        recapData["chart_markers"] = .array(markersArray)
        
        // Add trade timestamps
        let formatter = ISO8601DateFormatter()
        if let openedAt = tradeOpenedAt {
            recapData["trade_opened_at"] = .string(formatter.string(from: openedAt))
        }
        if let closedAt = tradeClosedAt {
            recapData["trade_closed_at"] = .string(formatter.string(from: closedAt))
        }
        
        try await client
            .from("trade_recaps")
            .insert(recapData)
            .execute()
        
        print("✅ Trade recap saved: \(recapId) for user: \(username ?? "unknown")")
        return recapId
    }
    
    /// Fetch trade recaps for a user
    @MainActor
    func fetchTradeRecaps(userId: String, limit: Int = 20) async throws -> [TradeRecapRecord] {
        guard let client = client else {
            print("⚠️ Supabase client not configured for fetchTradeRecaps")
            return []
        }
        
        print("🔍 Querying trade_recaps for user_id: \(userId)")
        
        let response: [TradeRecapRecord] = try await client
            .from("trade_recaps")
            .select()
            .eq("user_id", value: userId)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value
        
        print("🔍 Query returned \(response.count) records")
        return response
    }
}

// MARK: - Trade Recap Record Model
// Note: CodableChartMarker is defined in TradeRecapView.swift
struct TradeRecapRecord: Codable, Identifiable {
    let id: String
    let userId: String
    let asset: String
    let direction: String
    let leverage: Int
    let entryPrice: Double
    let closePrice: Double
    let betAmount: Double
    let totalPnl: Double
    let finalPnl: Double
    let realizedPnl: Double
    let tradeDuration: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tickHistory: [Double]? // JSONB array from Supabase
    let chartMarkers: [CodableChartMarker]? // JSONB array from Supabase
    let createdAt: Date?
    
    // User display info for clips
    let username: String?
    let referralLink: String?
    let profileImageUrl: String?
    let tradeOpenedAt: Date?
    let tradeClosedAt: Date?
    
    // Custom init for manual creation (backend trades without replay data)
    init(
        id: String,
        userId: String,
        asset: String,
        direction: String,
        leverage: Int,
        entryPrice: Double,
        closePrice: Double,
        betAmount: Double,
        totalPnl: Double,
        finalPnl: Double,
        realizedPnl: Double,
        tradeDuration: Double,
        totalBuys: Int,
        totalBuyAmount: Double,
        totalSells: Int,
        totalSellAmount: Double,
        tickHistory: [Double]?,
        chartMarkers: [CodableChartMarker]?,
        createdAt: Date?,
        username: String?,
        referralLink: String?,
        profileImageUrl: String?,
        tradeOpenedAt: Date?,
        tradeClosedAt: Date?
    ) {
        self.id = id
        self.userId = userId
        self.asset = asset
        self.direction = direction
        self.leverage = leverage
        self.entryPrice = entryPrice
        self.closePrice = closePrice
        self.betAmount = betAmount
        self.totalPnl = totalPnl
        self.finalPnl = finalPnl
        self.realizedPnl = realizedPnl
        self.tradeDuration = tradeDuration
        self.totalBuys = totalBuys
        self.totalBuyAmount = totalBuyAmount
        self.totalSells = totalSells
        self.totalSellAmount = totalSellAmount
        self.tickHistory = tickHistory
        self.chartMarkers = chartMarkers
        self.createdAt = createdAt
        self.username = username
        self.referralLink = referralLink
        self.profileImageUrl = profileImageUrl
        self.tradeOpenedAt = tradeOpenedAt
        self.tradeClosedAt = tradeClosedAt
    }
    
    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case asset
        case direction
        case leverage
        case entryPrice = "entry_price"
        case closePrice = "close_price"
        case betAmount = "bet_amount"
        case totalPnl = "total_pnl"
        case finalPnl = "final_pnl"
        case realizedPnl = "realized_pnl"
        case tradeDuration = "trade_duration"
        case totalBuys = "total_buys"
        case totalBuyAmount = "total_buy_amount"
        case totalSells = "total_sells"
        case totalSellAmount = "total_sell_amount"
        case tickHistory = "tick_history"
        case chartMarkers = "chart_markers"
        case createdAt = "created_at"
        case username
        case referralLink = "referral_link"
        case profileImageUrl = "profile_image_url"
        case tradeOpenedAt = "trade_opened_at"
        case tradeClosedAt = "trade_closed_at"
    }
    
    // Get tick history as CGFloat array
    func getTickHistory() -> [CGFloat] {
        guard let history = tickHistory else { return [] }
        return history.map { CGFloat($0) }
    }
    
    // Get chart markers converted to ChartMarker type
    func getChartMarkers() -> [ChartMarker] {
        guard let markers = chartMarkers else { return [] }
        return markers.map { marker in
            let type: ChartOverlayType = marker.type == "buy" ? .buy : .sell
            return ChartMarker(type: type, tickIndex: marker.tickIndex, pnlValue: CGFloat(marker.pnlValue))
        }
    }
}

// MARK: - User Profile Image Record (for leaderboard enrichment)
struct UserProfileImageRecord: Codable {
    let walletAddress: String
    let profileImageUrl: String?
    
    enum CodingKeys: String, CodingKey {
        case walletAddress = "wallet_address"
        case profileImageUrl = "profile_image_url"
    }
}

// MARK: - User Profile by Username Record (for leaderboard with truncated wallets)
struct UserProfileByUsernameRecord: Codable {
    let username: String?
    let profileImageUrl: String?
    
    enum CodingKeys: String, CodingKey {
        case username
        case profileImageUrl = "profile_image_url"
    }
}
