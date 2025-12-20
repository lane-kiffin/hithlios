import Foundation
import Combine

// MARK: - Backend API Manager
/// Manages HTTP API communication with the Hit One trading backend
/// Note: WebSocket for real-time prices is handled by PriceFeedManager
class BackendAPIManager: ObservableObject {
    static let shared = BackendAPIManager()
    
    // Backend URL - hitone-server
    // Production: https://hitone-server-1000x-demo.up.railway.app
    // Local: http://localhost:3001
    private let baseURL = "http://localhost:3001"
    
    // Token provider - set by the main app to provide auth tokens
    // This avoids direct dependency on PrivyManager for widget extension compatibility
    var tokenProvider: (() async -> String?)? = nil
    
    // Published state
    @Published var positions: [Position] = []
    @Published var accountNav: Double = 0
    @Published var currentLeverage: Double = 0
    
    private init() {}
    
    // MARK: - HTTP Request Helpers
    
    private func makeRequest(
        endpoint: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        requiresAuth: Bool = false
    ) async throws -> Data {
        let urlString = "\(baseURL)\(endpoint)"
        guard let url = URL(string: urlString) else {
            throw BackendError.invalidURL
        }
        
        print("🌐 API Request: \(method) \(urlString)")
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // Add authentication header for user endpoints
        if requiresAuth {
            if let provider = tokenProvider {
                let token = await provider()
                if let token = token {
                    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                    print("🔐 Added auth token")
                } else {
                    print("⚠️ No auth token available for authenticated endpoint")
                }
            } else {
                print("⚠️ Token provider not configured for authenticated endpoint")
            }
        }
        
        if let body = body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            print("📦 Request body: \(body)")
        }
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw BackendError.invalidResponse
        }
        
        print("📥 Response status: \(httpResponse.statusCode)")
        
        // Log response body for debugging
        if let responseString = String(data: data, encoding: .utf8) {
            print("📄 Response: \(responseString.prefix(500))")
        }
        
        switch httpResponse.statusCode {
        case 200...299:
            return data
        case 400:
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorMessage = errorJson["error"] as? String {
                throw BackendError.validationError(errorMessage)
            }
            throw BackendError.badRequest
        case 404:
            throw BackendError.notFound
        case 502, 503, 504:
            // Bad Gateway / Service Unavailable / Gateway Timeout
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorMessage = errorJson["message"] as? String {
                throw BackendError.serverError(httpResponse.statusCode, errorMessage)
            }
            throw BackendError.serverError(httpResponse.statusCode, "Server unavailable (502)")
        case 500:
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorMessage = errorJson["error"] as? String {
                throw BackendError.serverError(500, errorMessage)
            }
            throw BackendError.serverError(httpResponse.statusCode, nil)
        default:
            throw BackendError.serverError(httpResponse.statusCode, nil)
        }
    }
    
    // MARK: - Public API Endpoints
    
    /// GET /api/prices - Get current market prices
    /// Returns prices with keys like "ETH-PERP", "BTC-PERP", etc.
    func fetchPrices() async throws -> [String: Double] {
        let data = try await makeRequest(endpoint: "/api/prices")
        
        struct PricesResponse: Decodable {
            let prices: [String: Double]
            let timestamp: Int64
        }
        
        let response = try JSONDecoder().decode(PricesResponse.self, from: data)
        return response.prices
    }
    
    /// GET /api/markets - Get available trading markets
    func fetchMarkets() async throws -> [String] {
        let data = try await makeRequest(endpoint: "/api/markets")
        
        struct MarketsResponse: Decodable {
            let markets: [String]
        }
        
        let response = try JSONDecoder().decode(MarketsResponse.self, from: data)
        return response.markets
    }
    
    /// GET /api/user/profile - Get user profile, balance, and stats
    func fetchProfile() async throws -> UserProfileResponse {
        let data = try await makeRequest(endpoint: "/api/user/profile", requiresAuth: true)
        return try JSONDecoder().decode(UserProfileResponse.self, from: data)
    }
    
    /// GET /api/user/balance - Get balance only
    func fetchBalance() async throws -> BalanceResponse {
        let data = try await makeRequest(endpoint: "/api/user/balance", requiresAuth: true)
        return try JSONDecoder().decode(BalanceResponse.self, from: data)
    }
    
    /// PATCH /api/user/profile - Update username
    func updateUsername(_ username: String) async throws -> ProfileUpdateResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/profile",
            method: "PATCH",
            body: ["username": username],
            requiresAuth: true
        )
        return try JSONDecoder().decode(ProfileUpdateResponse.self, from: data)
    }
    
    /// GET /api/user/positions - Get open positions with leverage details
    func fetchPositions() async throws -> PositionsResponse {
        let data = try await makeRequest(endpoint: "/api/user/positions", requiresAuth: true)
        let response = try JSONDecoder().decode(PositionsResponse.self, from: data)
        
        // Update published state
        Task { @MainActor in
            self.positions = response.positions
            // Calculate accountNav from positions (sum of collateral + unrealized PNL)
            let totalCollateral = response.positions.reduce(0.0) { $0 + ($1.collateral ?? 0) }
            let totalUnrealizedPnl = response.positions.reduce(0.0) { $0 + $1.unrealizedPnl }
            // Note: This is approximate - for exact balance, use fetchBalance() separately
            self.accountNav = totalCollateral + totalUnrealizedPnl
            
            // Calculate current leverage from positions
            let totalNotional = response.positions.reduce(0.0) { $0 + ($1.notional ?? 0) }
            self.currentLeverage = totalCollateral > 0 ? totalNotional / totalCollateral : 0
        }
        
        return response
    }
    
    /// GET /api/leaderboard - Get trader rankings by realized PnL
    func fetchLeaderboard(limit: Int = 50, offset: Int = 0) async throws -> LeaderboardResponse {
        let data = try await makeRequest(endpoint: "/api/leaderboard?limit=\(limit)&offset=\(offset)")
        return try JSONDecoder().decode(LeaderboardResponse.self, from: data)
    }
    
    /// GET /api/user/history - Get trade history (closed positions)
    func fetchHistory(limit: Int = 20, offset: Int = 0) async throws -> HistoryResponse {
        let data = try await makeRequest(endpoint: "/api/user/history?limit=\(limit)&offset=\(offset)", requiresAuth: true)
        return try JSONDecoder().decode(HistoryResponse.self, from: data)
    }
    
    // MARK: - Trading Endpoints
    
    /// POST /api/user/trade/random - Open a random position (SPIN)
    /// Backend picks random market and direction
    func spin(collateral: Double) async throws -> SpinResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade/random",
            method: "POST",
            body: ["collateral": collateral],
            requiresAuth: true
        )
        return try JSONDecoder().decode(SpinResponse.self, from: data)
    }
    
    /// POST /api/user/trade - Open a position with specific parameters (for Double)
    /// Same asset, direction, leverage at current price
    func openTrade(market: String, side: String, leverage: Int, size: Double) async throws -> SpinResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade",
            method: "POST",
            body: [
                "market": market,
                "side": side,
                "leverage": leverage,
                "size": size
            ],
            requiresAuth: true
        )
        return try JSONDecoder().decode(SpinResponse.self, from: data)
    }
    
    /// POST /api/user/close - Close a position by positionId
    func closePosition(positionId: String) async throws -> CloseResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/close",
            method: "POST",
            body: ["positionId": positionId],
            requiresAuth: true
        )
        return try JSONDecoder().decode(CloseResponse.self, from: data)
    }
    
    /// POST /api/user/trade/position/:positionId/add - Add collateral to an existing position
    /// Uses the same leverage as the original position and calculates weighted average entry price
    func addToPosition(positionId: String, collateral: Double) async throws -> AddToPositionResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/\(positionId)/add",
            method: "POST",
            body: ["collateral": collateral],
            requiresAuth: true
        )
        return try JSONDecoder().decode(AddToPositionResponse.self, from: data)
    }
    
    /// POST /api/user/trade/position/:positionId/sell-half - Sell 50% of a position
    /// Entry price and stop loss stay the same for the remaining position
    func sellHalf(positionId: String) async throws -> SellHalfResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/\(positionId)/sell-half",
            method: "POST",
            body: nil,
            requiresAuth: true
        )
        return try JSONDecoder().decode(SellHalfResponse.self, from: data)
    }
    
    // MARK: - Push Notifications
    
    /// POST /api/user/device-token - Register device token for push notifications
    func registerDeviceToken(_ token: String) async throws {
        _ = try await makeRequest(
            endpoint: "/api/user/device-token",
            method: "POST",
            body: ["deviceToken": token],
            requiresAuth: true
        )
        print("✅ Device token registered with backend")
    }
    
    /// DELETE /api/user/device-token - Remove device token (on logout)
    func removeDeviceToken() async throws {
        _ = try await makeRequest(
            endpoint: "/api/user/device-token",
            method: "DELETE",
            requiresAuth: true
        )
        print("✅ Device token removed from backend")
    }
    
    // MARK: - Live Activity Token Registration
    
    /// POST /api/user/device-token/live-activity - Register Live Activity push token
    /// This enables the backend to end Live Activities when positions close (e.g., stop loss)
    func registerLiveActivityToken(positionId: String, token: String) async throws {
        _ = try await makeRequest(
            endpoint: "/api/user/device-token/live-activity",
            method: "POST",
            body: ["positionId": positionId, "token": token],
            requiresAuth: true
        )
        print("✅ Live Activity token registered with backend for position \(positionId.prefix(8))...")
    }
    
    /// DELETE /api/user/device-token/live-activity/:positionId - Remove Live Activity token
    func removeLiveActivityToken(positionId: String) async throws {
        _ = try await makeRequest(
            endpoint: "/api/user/device-token/live-activity/\(positionId)",
            method: "DELETE",
            requiresAuth: true
        )
        print("✅ Live Activity token removed from backend")
    }
    
    // MARK: - Notification Analytics
    
    /// POST /api/user/device-token/notification-opened - Track notification open for analytics
    func trackNotificationOpen(type: String, positionId: String?, market: String?) async {
        var body: [String: Any] = ["type": type]
        if let positionId = positionId { body["positionId"] = positionId }
        if let market = market { body["market"] = market }
        
        do {
            _ = try await makeRequest(
                endpoint: "/api/user/device-token/notification-opened",
                method: "POST",
                body: body,
                requiresAuth: true
            )
            print("📊 Notification open tracked: \(type)")
        } catch {
            // Non-critical - just log and continue
            print("⚠️ Failed to track notification open: \(error.localizedDescription)")
        }
    }
}

// MARK: - Error Types

enum BackendError: LocalizedError {
    case invalidURL
    case invalidResponse
    case badRequest
    case validationError(String)
    case notFound
    case serverError(Int, String?)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .invalidResponse:
            return "Invalid server response"
        case .badRequest:
            return "Bad request"
        case .validationError(let message):
            return message
        case .notFound:
            return "Resource not found"
        case .serverError(let code, let message):
            if let msg = message {
                return "Server error: \(msg)"
            }
            return "Server error (\(code))"
        }
    }
}

// MARK: - Response Models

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
    
    // Computed properties for compatibility
    var accountNav: Double {
        // Calculate NAV from positions if not provided directly
        // In practice, backend should provide this, but we'll calculate as fallback
        positions.reduce(0.0) { nav, pos in
            nav + (pos.collateral ?? 0) + pos.unrealizedPnl
        }
    }
    
    var currentLeverage: Double {
        // Calculate weighted average leverage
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

/// Trade details from spin response (legacy format support)
struct SpinTrade: Codable {
    let market: String
    let direction: String
    let price: Double
    let userLeverage: Double  // Backend returns float like 19.962466922122005
    let isolatedCollateral: Double
    let data: SpinTradeData?
    
    // Initialize from PositionResponse for compatibility
    init(from position: PositionResponse) {
        self.market = position.market
        self.direction = position.direction
        self.price = position.price
        self.userLeverage = position.userLeverage
        self.isolatedCollateral = position.isolatedCollateral
        self.data = nil
    }
}

struct SpinTradeData: Codable {
    // Can contain various fields from the exchange response
}

/// Response from POST /api/user/trade/random or /api/user/trade
struct SpinResponse: Codable {
    let success: Bool
    let message: String
    let onChainConfirmed: Bool?
    let position: PositionResponse?
    let trade: SpinTrade?  // Legacy support
    let error: String?
    
    // Computed property to get trade from position if needed
    var tradeOrPosition: SpinTrade? {
        if let position = position {
            return SpinTrade(from: position)
        }
        return trade
    }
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

/// Leaderboard entry from GET /api/leaderboard
/// Response format:
/// {
///   "rank": 1,
///   "username": "trader_pro",
///   "walletAddress": "0x1234...5678",
///   "realizedPnl": 5250.75,
///   "totalTrades": 42,
///   "totalVolume": 125000.00
/// }
struct LeaderboardEntry: Codable, Identifiable {
    let rank: Int
    let username: String?
    let walletAddress: String
    let realizedPnl: Double
    let totalTrades: Int
    let totalVolume: Double
    var profileImageUrl: String? // Optional - not from API, enriched from Supabase
    
    var id: Int { rank }
    
    var displayName: String {
        if let name = username, !name.isEmpty {
            return name
        }
        return String(walletAddress.prefix(6)) + "..." + String(walletAddress.suffix(4))
    }
    
    // Explicit CodingKeys to handle API response (profileImageUrl not in API)
    enum CodingKeys: String, CodingKey {
        case rank
        case username
        case walletAddress
        case realizedPnl
        case totalTrades
        case totalVolume
        case profileImageUrl
    }
    
    // Custom decoder to handle missing profileImageUrl from API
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
    
    // Memberwise initializer for manual creation (e.g., Supabase fallback)
    init(rank: Int, username: String?, walletAddress: String, realizedPnl: Double, totalTrades: Int, totalVolume: Double, profileImageUrl: String? = nil) {
        self.rank = rank
        self.username = username
        self.walletAddress = walletAddress
        self.realizedPnl = realizedPnl
        self.totalTrades = totalTrades
        self.totalVolume = totalVolume
        self.profileImageUrl = profileImageUrl
    }
    
    // Helper to create updated entry with profile image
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

/// User info from /api/user/profile
struct UserInfo: Codable {
    let userId: String
    let walletAddress: String
    let username: String?
    let createdAt: Int64
    let isNewUser: Bool?
}

/// Balance info from /api/user/profile or /api/user/balance
struct BalanceInfo: Codable {
    let total: Double
    let available: Double
    let locked: Double
    let unrealizedPnl: Double
    let realizedPnl: Double
    let biggestWin: Double? // Optional - from /api/user/balance endpoint
    let biggestWinCollateral: Double? // Optional - from /api/user/balance endpoint
}

/// Stats info from /api/user/profile
struct UserStats: Codable {
    let openPositions: Int
    let totalTrades: Int
    let totalVolume: Double
}

/// Response from GET /api/user/profile
struct UserProfileResponse: Codable {
    let success: Bool
    let user: UserInfo
    let balance: BalanceInfo
    let stats: UserStats
}

/// Response from PATCH /api/user/profile (username update)
struct ProfileUpdateResponse: Codable {
    let success: Bool
    let message: String?
    let user: UserInfo
}

/// Response from GET /api/user/balance
struct BalanceResponse: Codable {
    let balance: BalanceInfo
}

/// Response from GET /api/leaderboard
struct LeaderboardResponse: Codable {
    let success: Bool
    let leaderboard: [LeaderboardEntry]
    let pagination: LeaderboardPagination?
}

/// Response from POST /api/user/trade/position/:positionId/add
struct AddToPositionResponse: Codable {
    let success: Bool
    let message: String
    let onChainConfirmed: Bool?
    let position: PositionResponse?
    let error: String?
}

/// Closed portion from sell-half response
struct ClosedPortion: Codable {
    let size: Double
    let closePrice: Double
    let realizedPnl: Double
    let releasedCollateral: Double
}

/// Response from POST /api/user/trade/position/:positionId/sell-half
struct SellHalfResponse: Codable {
    let success: Bool
    let message: String
    let onChainConfirmed: Bool?
    let closedPortion: ClosedPortion?
    let remainingPosition: PositionResponse?
    let error: String?
}

/// Trade history entry from GET /api/user/history
/// Response format:
/// {
///   "positionId": "...",
///   "market": "ETH",
///   "side": "LONG",
///   "size": 0.5,
///   "leverage": 10,
///   "entryPrice": 2000,
///   "closePrice": 2100,
///   "realizedPnl": 50,
///   "collateral": 100,
///   "notional": 1000,
///   "openedAt": 1700000000000,
///   "closedAt": 1700001000000
/// }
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
    
    // Provide userId as empty string for compatibility (not in API response)
    var userId: String { "" }
}

/// Response from GET /api/user/history
struct HistoryResponse: Codable {
    let trades: [HistoryTrade]
    let total: Int
    let offset: Int
    let limit: Int
}

// MARK: - Notification Names

extension Notification.Name {
    static let positionClosed = Notification.Name("positionClosed")
}

