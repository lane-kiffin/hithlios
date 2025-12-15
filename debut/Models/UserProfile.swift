import Foundation

// MARK: - User Profile Model (matches Supabase 'profiles' table)
struct UserProfile: Codable, Identifiable {
    let id: String // Privy user ID (primary key)
    var username: String?
    var profileImageUrl: String?
    var walletAddress: String?
    var balance: Double
    var totalVolume: Double
    var totalPnl: Double
    var totalSpins: Int
    var wins: Int
    var losses: Int
    var biggestWin: Double
    var biggestLoss: Double
    var referralCode: String?
    var referredBy: String?
    var referralCount: Int
    var feesEarned: Double
    var xp: Int
    var createdAt: Date?
    var updatedAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case username
        case profileImageUrl = "profile_image_url"
        case walletAddress = "wallet_address"
        case balance
        case totalVolume = "total_volume"
        case totalPnl = "total_pnl"
        case totalSpins = "total_spins"
        case wins
        case losses
        case biggestWin = "biggest_win"
        case biggestLoss = "biggest_loss"
        case referralCode = "referral_code"
        case referredBy = "referred_by"
        case referralCount = "referral_count"
        case feesEarned = "fees_earned"
        case xp
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
    
    // Default empty profile
    static func empty(id: String) -> UserProfile {
        UserProfile(
            id: id,
            username: nil,
            profileImageUrl: nil,
            walletAddress: nil,
            balance: 0,
            totalVolume: 0,
            totalPnl: 0,
            totalSpins: 0,
            wins: 0,
            losses: 0,
            biggestWin: 0,
            biggestLoss: 0,
            referralCode: nil,
            referredBy: nil,
            referralCount: 0,
            feesEarned: 0,
            xp: 0,
            createdAt: nil,
            updatedAt: nil
        )
    }
}

// MARK: - Trade History Model
struct TradeHistory: Codable, Identifiable {
    let id: String
    let userId: String
    let asset: String
    let direction: String // "long" or "short"
    let leverage: Int
    let entryPrice: Double
    let exitPrice: Double?
    let betAmount: Double
    let pnl: Double?
    let status: String // "open", "closed", "liquidated"
    let createdAt: Date
    let closedAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case asset
        case direction
        case leverage
        case entryPrice = "entry_price"
        case exitPrice = "exit_price"
        case betAmount = "bet_amount"
        case pnl
        case status
        case createdAt = "created_at"
        case closedAt = "closed_at"
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        userId = try container.decode(String.self, forKey: .userId)
        asset = try container.decode(String.self, forKey: .asset)
        direction = try container.decode(String.self, forKey: .direction)
        leverage = try container.decode(Int.self, forKey: .leverage)
        entryPrice = try container.decode(Double.self, forKey: .entryPrice)
        exitPrice = try container.decodeIfPresent(Double.self, forKey: .exitPrice)
        betAmount = try container.decode(Double.self, forKey: .betAmount)
        pnl = try container.decodeIfPresent(Double.self, forKey: .pnl)
        status = try container.decode(String.self, forKey: .status)
        
        // Decode dates from ISO8601 strings
        let createdAtString = try container.decode(String.self, forKey: .createdAt)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        createdAt = formatter.date(from: createdAtString) ?? Date()
        
        if let closedAtString = try container.decodeIfPresent(String.self, forKey: .closedAt) {
            closedAt = formatter.date(from: closedAtString)
        } else {
            closedAt = nil
        }
    }
}
