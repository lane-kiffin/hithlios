import Foundation
import Combine

// MARK: - Backend API Manager
/// Manages HTTP API communication with the Hit One trading backend
/// Note: WebSocket for real-time prices is handled by PriceFeedManager
class BackendAPIManager: ObservableObject {
    static let shared = BackendAPIManager()
    
    // Backend URL - loaded from centralized config
    private var baseURL: String { AppConfig.apiBaseURL }
    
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
                    // Debug: show token info
                    let prefix = String(token.prefix(10))
                    let suffix = String(token.suffix(10))
                    print("🔐 Added auth token: \(prefix)...\(suffix)")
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
        case 401:
            // Authentication failed - log detailed error for debugging
            print("❌ 401 Unauthorized - Token verification failed")
            if let responseString = String(data: data, encoding: .utf8) {
                print("   Response body: \(responseString)")
            }
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                print("   Error JSON: \(errorJson)")
                if let errorMessage = errorJson["error"] as? String {
                    throw BackendError.serverError(401, "Auth failed: \(errorMessage)")
                }
                if let message = errorJson["message"] as? String {
                    throw BackendError.serverError(401, "Auth failed: \(message)")
                }
            }
            throw BackendError.serverError(401, "Authentication failed - check Privy token")
        case 403:
            // Parse waitlist/banned response
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let code = json["code"] as? String, code == "WAITLISTED" {
                let refCode = json["refCode"] as? String
                let refLink = json["refLink"] as? String
                print("🚫 403 WAITLISTED - refCode: \(refCode ?? "nil")")
                throw BackendError.waitlisted(refCode: refCode, refLink: refLink)
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorMsg = json["error"] as? String, errorMsg == "Account banned" {
                print("🚫 403 Banned")
                throw BackendError.banned
            }
            throw BackendError.forbidden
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
            print("❌ 500 Server Error")
            if let responseString = String(data: data, encoding: .utf8) {
                print("   Response body: \(responseString)")
            }
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorMessage = errorJson["error"] as? String {
                throw BackendError.serverError(500, errorMessage)
            }
            throw BackendError.serverError(httpResponse.statusCode, nil)
        default:
            print("❌ HTTP \(httpResponse.statusCode) Error")
            if let responseString = String(data: data, encoding: .utf8) {
                print("   Response body: \(responseString)")
            }
            throw BackendError.serverError(httpResponse.statusCode, nil)
        }
    }
    
    // MARK: - Public API Endpoints
    
    /// GET /api/health - Get server health status and announcements
    func fetchHealth() async throws -> HealthResponse {
        let data = try await makeRequest(endpoint: "/api/health")
        return try JSONDecoder().decode(HealthResponse.self, from: data)
    }
    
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
    func fetchProfile(referralCode: String?) async throws -> UserProfileResponse {
        var endpoint = "/api/user/profile"
        let ref = referralCode ?? ReferralLinkParser.peekPendingReferralCode()
        if let ref, !ref.isEmpty,
           let encoded = ref.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            endpoint += "?ref=\(encoded)"
        }

        let data = try await makeRequest(endpoint: endpoint, requiresAuth: true)
        let response = try JSONDecoder().decode(UserProfileResponse.self, from: data)
        _ = ReferralLinkParser.consumePendingReferralCode()
        return response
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

    /// POST /api/user/profile/image - Upload profile image
    func uploadProfileImage(_ imageData: Data, mimeType: String = "image/jpeg") async throws -> ProfileImageUploadResponse {
        let urlString = "\(baseURL)/api/user/profile/image"
        guard let url = URL(string: urlString) else {
            throw BackendError.invalidURL
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        if let provider = tokenProvider, let token = await provider() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"image\"; filename=\"profile.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(imageData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw BackendError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorMessage = errorJson["error"] as? String {
                throw BackendError.validationError(errorMessage)
            }
            throw BackendError.serverError(httpResponse.statusCode, nil)
        }

        return try JSONDecoder().decode(ProfileImageUploadResponse.self, from: data)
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
    
    /// GET /api/feed - Get live feed of all open trades (public endpoint)
    /// Returns anonymized trade data (no asset, leverage, or direction)
    func fetchLiveFeed(limit: Int = 50, offset: Int = 0) async throws -> [FeedEntry] {
        // TODO: Replace with real API endpoint when backend supports it
        // For now, use mock data to demonstrate the UI
        // let data = try await makeRequest(endpoint: "/api/feed?limit=\(limit)&offset=\(offset)")
        // return try JSONDecoder().decode(LiveFeedResponse.self, from: data).trades
        
        // Mock data for UI development
        return generateMockFeedData()
    }
    
    private func generateMockFeedData() -> [FeedEntry] {
        let mockUsers: [(String?, String)] = [
            ("cryptowhale", "0x1234567890abcdef1234567890abcdef12345678"),
            ("degen_trader", "0xabcdef1234567890abcdef1234567890abcdef12"),
            (nil, "0x9876543210fedcba9876543210fedcba98765432"),
            ("moonshot_mike", "0xfedcba9876543210fedcba9876543210fedcba98"),
            ("diamond_hands", "0x0123456789abcdef0123456789abcdef01234567"),
            (nil, "0x456789abcdef0123456789abcdef012345678901"),
            ("btc_maxi", "0x789abcdef0123456789abcdef01234567890123"),
            ("eth_lover", "0xcdef0123456789abcdef0123456789abcdef0123"),
            ("solana_sam", "0x23456789abcdef0123456789abcdef0123456789"),
            (nil, "0x6789abcdef0123456789abcdef012345678901234"),
            ("pepe_king", "0x89abcdef0123456789abcdef01234567890123456"),
            ("whale_watcher", "0xabcdef0123456789abcdef01234567890123456789"),
        ]
        
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        
        return mockUsers.enumerated().map { index, user in
            let timeOffset = Int64.random(in: 60_000...7_200_000) // 1 min to 2 hours ago
            let collateral = Double.random(in: 10...500)
            let pnlPercent = Double.random(in: -50...100)
            let unrealizedPnl = collateral * (pnlPercent / 100)
            
            return FeedEntry(
                id: UUID().uuidString,
                username: user.0,
                walletAddress: user.1,
                unrealizedPnl: unrealizedPnl,
                pnlPercent: pnlPercent,
                collateral: collateral,
                openedAt: now - timeOffset,
                profileImageUrl: nil
            )
        }.sorted { $0.openedAt > $1.openedAt } // Sort by most recent first
    }
    
    /// GET /api/user/history - Get trade history (closed positions)
    func fetchHistory(limit: Int = 20, offset: Int = 0) async throws -> HistoryResponse {
        let data = try await makeRequest(endpoint: "/api/user/history?limit=\(limit)&offset=\(offset)", requiresAuth: true)
        return try JSONDecoder().decode(HistoryResponse.self, from: data)
    }
    
    // MARK: - Trade Execution (Backend)

    /// POST /api/user/trade/open/prepare
    func prepareOpenTrade(
        asset: String,
        direction: String,
        leverage: Int,
        betAmount: Double
    ) async throws -> PrepareOpenTradeResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade/open/prepare",
            method: "POST",
            body: [
                "asset": asset,
                "direction": direction.uppercased(),
                "leverage": leverage,
                "betAmount": betAmount,
            ],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(PrepareOpenTradeResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message)
        }
        return response
    }

    /// POST /api/user/trade/open/submit
    func submitPreparedOpenTrade(
        requestId: String,
        signatures: [HyperliquidSignature]
    ) async throws -> SpinResponse {
        let signatureBodies = signatures.map { signature in
            [
                "r": signature.r,
                "s": signature.s,
                "v": signature.v,
            ] as [String: Any]
        }
        let data = try await makeRequest(
            endpoint: "/api/user/trade/open/submit",
            method: "POST",
            body: [
                "requestId": requestId,
                "signatures": signatureBodies,
            ],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(SpinResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message)
        }
        return response
    }

    /// POST /api/user/trade/position/:positionId/close/prepare
    func prepareCloseTrade(positionId: String) async throws -> PrepareCloseTradeResponse {
        let encodedId = positionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? positionId
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/\(encodedId)/close/prepare",
            method: "POST",
            body: [:],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(PrepareCloseTradeResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message)
        }
        return response
    }

    /// POST /api/user/trade/position/close/submit
    func submitPreparedCloseTrade(
        requestId: String,
        signature: HyperliquidSignature
    ) async throws -> CloseResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/close/submit",
            method: "POST",
            body: [
                "requestId": requestId,
                "signature": [
                    "r": signature.r,
                    "s": signature.s,
                    "v": signature.v,
                ],
            ],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(CloseResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message ?? "Close failed")
        }
        return response
    }

    /// POST /api/user/trade/position/:positionId/add/prepare
    func prepareAddToPosition(positionId: String, additionalBetAmount: Double) async throws -> PrepareAddTradeResponse {
        let encodedId = positionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? positionId
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/\(encodedId)/add/prepare",
            method: "POST",
            body: ["additionalBetAmount": additionalBetAmount],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(PrepareAddTradeResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message)
        }
        return response
    }

    /// POST /api/user/trade/position/add/submit
    func submitPreparedAddTrade(
        requestId: String,
        signature: HyperliquidSignature
    ) async throws -> AddToPositionResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/add/submit",
            method: "POST",
            body: [
                "requestId": requestId,
                "signature": [
                    "r": signature.r,
                    "s": signature.s,
                    "v": signature.v,
                ],
            ],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(AddToPositionResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message)
        }
        return response
    }

    /// POST /api/user/trade/position/:positionId/sell-half/prepare
    func prepareSellHalf(positionId: String) async throws -> PrepareSellHalfResponse {
        let encodedId = positionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? positionId
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/\(encodedId)/sell-half/prepare",
            method: "POST",
            body: [:],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(PrepareSellHalfResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message)
        }
        return response
    }

    /// POST /api/user/trade/position/sell-half/submit
    func submitPreparedSellHalf(
        requestId: String,
        signature: HyperliquidSignature
    ) async throws -> SellHalfResponse {
        let data = try await makeRequest(
            endpoint: "/api/user/trade/position/sell-half/submit",
            method: "POST",
            body: [
                "requestId": requestId,
                "signature": [
                    "r": signature.r,
                    "s": signature.s,
                    "v": signature.v,
                ],
            ],
            requiresAuth: true
        )
        let response = try JSONDecoder().decode(SellHalfResponse.self, from: data)
        guard response.success else {
            throw BackendError.validationError(response.error ?? response.message)
        }
        return response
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
    case forbidden
    case waitlisted(refCode: String?, refLink: String?)
    case banned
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
        case .forbidden:
            return "Access denied"
        case .waitlisted:
            return "Account pending activation"
        case .banned:
            return "Account banned"
        case .serverError(let code, let message):
            if let msg = message {
                return "Server error: \(msg)"
            }
            return "Server error (\(code))"
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let positionClosed = Notification.Name("positionClosed")
}

