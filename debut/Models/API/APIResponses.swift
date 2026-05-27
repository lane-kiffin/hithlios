import Foundation

// MARK: - Health Check Models

/// Announcement from health check (optional)
struct Announcement: Codable {
    let message: String
    let type: String  // "info", "warning", "urgent"
    let dismissible: Bool
}

/// Market price health status
struct MarketPriceHealth: Codable {
    let market: String
    let price: Double
    let healthy: Bool
    let stale: Bool
    let ageMs: Int64
}

/// Prices health info
struct PricesHealth: Codable {
    let healthy: Bool
    let markets: [MarketPriceHealth]
}

/// Response from GET /api/health or GET / (includes network config)
struct HealthResponse: Codable {
    let status: String  // "ok", "degraded", "error"
    let message: String
    let version: String
    let environment: String  // "testnet", "mainnet"
    let prices: PricesHealth?
    let announcement: Announcement?
    
    // Legacy backend health fields (optional; not used for HL perps funding)
    let chainId: Int?
    let usdmAddress: String?
    let depositAddress: String?
}

/// HyperEVM RPC configuration (separate from Hyperliquid L1 perps)
struct NetworkConfig {
    let chainId: Int
    let rpcUrl: String
    
    init(chainId: Int, rpcUrl: String) {
        self.chainId = chainId
        self.rpcUrl = rpcUrl
    }
    
    /// Default HyperEVM mainnet
    static var hyperEVM: NetworkConfig {
        NetworkConfig(chainId: 999, rpcUrl: rpcUrl(for: 999))
    }
    
    /// Get RPC URL for a given chain ID (HyperEVM only)
    static func rpcUrl(for chainId: Int) -> String {
        switch chainId {
        case 999:  // HyperEVM Mainnet
            return "https://rpc.hyperliquid.xyz/evm"
        case 998:  // HyperEVM Testnet
            return "https://rpc.hyperliquid-testnet.xyz/evm"
        default:
            return "https://rpc.hyperliquid.xyz/evm"
        }
    }
}

/// Wallet-related errors
enum WalletError: LocalizedError {
    case missingNetworkConfig
    case insufficientBalance
    case transactionRejected
    case invalidAmount
    case signingFailed(String)
    case networkError(String)
    case walletNotConnected
    
    var errorDescription: String? {
        switch self {
        case .missingNetworkConfig:
            return "Network configuration not available"
        case .insufficientBalance:
            return "Insufficient balance"
        case .transactionRejected:
            return "Transaction cancelled"
        case .invalidAmount:
            return "Amount must be between $1 and $100 (whole dollars only)"
        case .signingFailed(let message):
            return "Transaction signing failed: \(message)"
        case .networkError(let message):
            return "Network error: \(message)"
        case .walletNotConnected:
            return "Wallet not connected"
        }
    }
}

// MARK: - Position Models

/// Position from /api/user/positions (matches backend API)
struct Position: Codable, Identifiable {
    let positionId: String?
    let market: String
    let side: String
    let size: Double
    let leverage: Double
    let entryPrice: Double
    let currentPrice: Double?
    let notional: Double?
    let collateral: Double?
    let stopLossPrice: Double?
    let liquidationPrice: Double?
    let unrealizedPnl: Double
    let pnlPercent: Double?
    let openedAt: Int64?
    
    // Legacy/computed properties for compatibility
    var coin: String { market.replacingOccurrences(of: "-PERP", with: "") }
    var displayName: String { market }
    var positionLeverage: Double { leverage }
    var impliedCollateral: Double { collateral ?? (notional ?? 0) / leverage }
    var unrealizedPnlPercent: Double { pnlPercent ?? 0 }
    
    var id: String { positionId ?? market }
}

/// Response from GET /api/user/positions
struct PositionsResponse: Codable {
    let positions: [Position]
    let count: Int?
    
    var accountNav: Double {
        positions.reduce(0.0) { nav, pos in
            nav + (pos.collateral ?? 0) + pos.unrealizedPnl
        }
    }
    
    var currentLeverage: Double {
        let totalNotional = positions.reduce(0.0) { $0 + ($1.notional ?? 0) }
        let totalCollateral = positions.reduce(0.0) { $0 + ($1.collateral ?? 0) }
        return totalCollateral > 0 ? totalNotional / totalCollateral : 0
    }
}

/// Position details from API response (new format)
struct PositionResponse: Codable {
    let positionId: String?
    let market: String
    let side: String
    let size: Double?
    let leverage: Double
    let entryPrice: Double
    let notional: Double?
    let collateral: Double?
    let stopLossPrice: Double?
    let liquidationPrice: Double?
    let unrealizedPnl: Double?
    let pnlPercent: Double?
    
    // Computed properties for compatibility with existing code
    var direction: String { side }
    var price: Double { entryPrice }
    var userLeverage: Double { leverage }
    var isolatedCollateral: Double { collateral ?? 0 }
}

// MARK: - Trade Models

/// Trade details from spin response (legacy format support)
struct SpinTrade: Codable {
    let market: String
    let direction: String
    let price: Double
    let userLeverage: Double
    let isolatedCollateral: Double
    let data: SpinTradeData?
    
    init(from position: PositionResponse) {
        self.market = position.market
        self.direction = position.direction
        self.price = position.price
        self.userLeverage = position.userLeverage
        self.isolatedCollateral = position.isolatedCollateral
        self.data = nil
    }
}

struct SpinTradeData: Codable {}

/// Response from hitone-api trade submit endpoints
struct SpinResponse: Codable {
    let success: Bool
    let message: String
    let onChainConfirmed: Bool?
    let position: PositionResponse?
    let trade: SpinTrade?
    let error: String?
    
    var tradeOrPosition: SpinTrade? {
        if let position = position {
            return SpinTrade(from: position)
        }
        return trade
    }
}

/// EIP-712 action the backend prepared and expects the user wallet to sign.
struct PreparedOpenTradeAction: Codable {
    let kind: String
    let typedData: EIP712TypedData
}

struct PreparedOpenTradePreview: Codable {
    let asset: String
    let direction: String
    let leverage: Int
    let betAmount: Double
    let notional: Double
    let size: Double
    let markPrice: Double
    let limitPrice: String
}

/// Response from POST /api/user/trade/open/prepare
struct PrepareOpenTradeResponse: Codable {
    let success: Bool
    let message: String
    let requestId: String
    let expiresAt: Int64
    let actions: [PreparedOpenTradeAction]
    let preview: PreparedOpenTradePreview
    let error: String?
}

struct PreparedCloseTradePreview: Codable {
    let asset: String
    let size: Double
    let markPrice: Double
    let limitPrice: String
}

/// Response from POST /api/user/trade/position/:positionId/close/prepare
struct PrepareCloseTradeResponse: Codable {
    let success: Bool
    let message: String
    let requestId: String
    let expiresAt: Int64
    let action: PreparedOpenTradeAction
    let preview: PreparedCloseTradePreview
    let error: String?
}

/// Response from POST /api/close
struct CloseResponse: Codable {
    let success: Bool
    let message: String?
    let onChainConfirmed: Bool?
    let error: String?
    let data: CloseData?
    let closedPosition: ClosedPositionData?
}

struct CloseData: Codable {
    let coin: String?
    let price: Double
}

struct ClosedPositionData: Codable {
    let positionId: String?
    let market: String?
    let side: String?
    let size: Double?
    let entryPrice: Double?
    let closePrice: Double?
    let realizedPnl: Double?
    let status: String?
}

// MARK: - User Models

/// User info from /api/user/profile
struct UserInfo: Codable {
    let userId: String
    let walletAddress: String
    let username: String?
    let createdAt: Int64
    let isNewUser: Bool?
    let profileImageUrl: String?
}

/// Balance info from /api/user/profile or /api/user/balance
struct BalanceInfo: Codable {
    let total: Double
    let available: Double
    let locked: Double
    let unrealizedPnl: Double
    let realizedPnl: Double
    let biggestWin: Double?
    let biggestWinCollateral: Double?
}

/// Stats info from /api/user/profile
struct UserStats: Codable {
    let openPositions: Int
    let totalTrades: Int
    let totalVolume: Double
}

/// Referral stats from /api/user/profile
struct ReferralStats: Codable {
    let directReferralCount: Int?
    let networkReferralCount: Int?
}

/// Response from GET /api/user/profile
struct UserProfileResponse: Codable {
    let success: Bool
    let user: UserInfo
    let balance: BalanceInfo
    let stats: UserStats
    let refCode: String?           // User's 6-char referral code
    let status: String?            // "waitlist", "active", "banned"
    let referralStats: ReferralStats?  // Direct + network referral counts
}

/// Response from PATCH /api/user/profile (username update)
struct ProfileUpdateResponse: Codable {
    let success: Bool
    let message: String?
    let user: UserInfo
}

/// Response from POST /api/user/profile/image
struct ProfileImageUploadResponse: Codable {
    let success: Bool
    let message: String?
    let profileImageUrl: String?
}

struct PreparedAddTradePreview: Codable {
    let asset: String
    let additionalBetAmount: Double
    let additionalSize: Double
    let markPrice: Double
    let limitPrice: String
}

struct PrepareAddTradeResponse: Codable {
    let success: Bool
    let message: String
    let requestId: String
    let expiresAt: Int64
    let action: PreparedOpenTradeAction
    let preview: PreparedAddTradePreview
    let error: String?
}

struct AddToPositionResponse: Codable {
    let success: Bool
    let message: String
    let onChainConfirmed: Bool?
    let position: PositionResponse?
    let error: String?
}

struct PreparedSellHalfPreview: Codable {
    let asset: String
    let sellSize: Double
    let markPrice: Double
    let limitPrice: String
}

struct PrepareSellHalfResponse: Codable {
    let success: Bool
    let message: String
    let requestId: String
    let expiresAt: Int64
    let action: PreparedOpenTradeAction
    let preview: PreparedSellHalfPreview
    let error: String?
}

struct ClosedPortion: Codable {
    let size: Double
    let closePrice: Double
    let realizedPnl: Double
    let releasedCollateral: Double
}

struct SellHalfResponse: Codable {
    let success: Bool
    let message: String
    let onChainConfirmed: Bool?
    let closedPortion: ClosedPortion?
    let remainingPosition: PositionResponse?
    let error: String?
}

/// Response from GET /api/user/balance
struct BalanceResponse: Codable {
    let balance: BalanceInfo
}

// MARK: - Leaderboard Models

/// Leaderboard entry from GET /api/leaderboard
struct LeaderboardEntry: Codable, Identifiable {
    let rank: Int
    let username: String?
    let walletAddress: String
    let realizedPnl: Double
    let totalTrades: Int
    let totalVolume: Double
    var profileImageUrl: String?
    
    var id: Int { rank }
    
    var displayName: String {
        if let name = username, !name.isEmpty {
            return name
        }
        return String(walletAddress.prefix(6)) + "..." + String(walletAddress.suffix(4))
    }
    
    enum CodingKeys: String, CodingKey {
        case rank, username, walletAddress, realizedPnl, totalTrades, totalVolume, profileImageUrl
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rank = try container.decode(Int.self, forKey: .rank)
        username = try container.decodeIfPresent(String.self, forKey: .username)
        walletAddress = try container.decode(String.self, forKey: .walletAddress)
        realizedPnl = try container.decode(Double.self, forKey: .realizedPnl)
        totalTrades = try container.decode(Int.self, forKey: .totalTrades)
        totalVolume = try container.decode(Double.self, forKey: .totalVolume)
        profileImageUrl = try container.decodeIfPresent(String.self, forKey: .profileImageUrl)
    }
    
    init(rank: Int, username: String?, walletAddress: String, realizedPnl: Double, totalTrades: Int, totalVolume: Double, profileImageUrl: String? = nil) {
        self.rank = rank
        self.username = username
        self.walletAddress = walletAddress
        self.realizedPnl = realizedPnl
        self.totalTrades = totalTrades
        self.totalVolume = totalVolume
        self.profileImageUrl = profileImageUrl
    }
    
    func withProfileImage(_ imageUrl: String?) -> LeaderboardEntry {
        LeaderboardEntry(
            rank: rank,
            username: username,
            walletAddress: walletAddress,
            realizedPnl: realizedPnl,
            totalTrades: totalTrades,
            totalVolume: totalVolume,
            profileImageUrl: imageUrl
        )
    }
}

/// Pagination info
struct LeaderboardPagination: Codable {
    let limit: Int
    let offset: Int
    let total: Int
    let hasMore: Bool
}

/// Response from GET /api/leaderboard
struct LeaderboardResponse: Codable {
    let success: Bool
    let leaderboard: [LeaderboardEntry]
    let pagination: LeaderboardPagination?
}

// MARK: - History Models

/// Trade history entry from GET /api/user/history
struct HistoryTrade: Codable, Identifiable {
    let positionId: String
    let market: String
    let side: String
    let size: Double
    let leverage: Double
    let entryPrice: Double
    let closePrice: Double
    let realizedPnl: Double
    let collateral: Double
    let notional: Double
    let openedAt: Int64
    let closedAt: Int64
    
    var id: String { positionId }
    
    // Computed properties for compatibility with TradeRecapRecord
    var asset: String { market.replacingOccurrences(of: "-PERP", with: "") }
    var direction: String { side }
    var betAmount: Double { collateral }
    var totalPnl: Double { realizedPnl }
    var tradeDuration: Double { Double(closedAt - openedAt) / 1000.0 }
    var createdAt: Date? { Date(timeIntervalSince1970: Double(closedAt) / 1000.0) }
    var userId: String { "" }
}

/// Response from GET /api/user/history
struct HistoryResponse: Codable {
    let trades: [HistoryTrade]
    let total: Int
    let offset: Int
    let limit: Int
}

// MARK: - Wallet Transaction Models (backend history)

/// Transaction type for backend wallet history
enum WalletTransactionType: String, Codable {
    case deposit = "deposit"
    case withdrawal = "withdrawal"
    case tradePayout = "trade_payout"
}

/// Wallet transaction entry
struct WalletTransaction: Codable, Identifiable {
    let id: String
    let type: WalletTransactionType
    let amount: Double
    let txHash: String?
    let status: String  // "pending", "confirmed", "failed"
    let timestamp: Int64
    let relatedPositionId: String?
    
    var date: Date {
        Date(timeIntervalSince1970: Double(timestamp) / 1000.0)
    }
    
    var isDeposit: Bool {
        type == .deposit
    }
}

