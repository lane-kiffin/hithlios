import Foundation
import Combine

// MARK: - Backend API Manager
/// Manages HTTP API communication with the Hit One trading backend
/// Note: WebSocket for real-time prices is handled by PriceFeedManager
class BackendAPIManager: ObservableObject {
    static let shared = BackendAPIManager()
    
    // Backend URL - Railway production (set to localhost for local dev)
    private let baseURL = "https://1000x-production-b76c.up.railway.app"
    // private let baseURL = "http://localhost:3001"  // Local development
    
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
    
    /// GET /api/user/positions - Get open positions with leverage details
    func fetchPositions() async throws -> PositionsResponse {
        let data = try await makeRequest(endpoint: "/api/user/positions", requiresAuth: true)
        let response = try JSONDecoder().decode(PositionsResponse.self, from: data)
        
        DispatchQueue.main.async {
            self.positions = response.positions
            self.accountNav = response.accountNav
            self.currentLeverage = response.currentLeverage
        }
        
        return response
    }
    
    /// GET /api/leaderboard - Get trader rankings by realized PnL
    func fetchLeaderboard(limit: Int = 50, offset: Int = 0) async throws -> LeaderboardResponse {
        let data = try await makeRequest(endpoint: "/api/leaderboard?limit=\(limit)&offset=\(offset)")
        return try JSONDecoder().decode(LeaderboardResponse.self, from: data)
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

/// Position from /api/positions
struct Position: Codable, Identifiable {
    let coin: String
    let displayName: String
    let side: String
    let size: Double
    let entryPrice: Double
    let currentPrice: Double
    let notional: Double
    let positionLeverage: Double
    let impliedCollateral: Double
    let unrealizedPnl: Double
    let unrealizedPnlPercent: Double
    
    var id: String { coin }
}

/// Response from GET /api/positions
struct PositionsResponse: Codable {
    let accountNav: Double
    let currentLeverage: Double
    let positions: [Position]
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
    let attempted: SpinAttempted?
    
    // Computed property to get trade from position if needed
    var tradeOrPosition: SpinTrade? {
        if let position = position {
            return SpinTrade(from: position)
        }
        return trade
    }
}

struct SpinAttempted: Codable {
    let market: String
    let direction: String
    let price: Double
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

/// Leaderboard entry
struct LeaderboardEntry: Codable, Identifiable {
    let rank: Int
    let username: String?
    let walletAddress: String
    let realizedPnl: Double
    let totalTrades: Int
    let totalVolume: Double
    var profileImageUrl: String? // Optional - may come from backend or Supabase
    
    var id: Int { rank }
    
    var displayName: String {
        if let name = username, !name.isEmpty {
            return name
        }
        return String(walletAddress.prefix(6)) + "..." + String(walletAddress.suffix(4))
    }
    
    // Helper to create updated entry with profile image
    func withProfileImage(_ imageUrl: String?) -> LeaderboardEntry {
        var updated = self
        updated.profileImageUrl = imageUrl
        return updated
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

// MARK: - Notification Names

extension Notification.Name {
    static let positionClosed = Notification.Name("positionClosed")
}

