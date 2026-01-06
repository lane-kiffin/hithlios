import Foundation

// MARK: - Trading API Protocol
/// Abstraction for trading operations
/// Enables dependency injection and testability
protocol TradingAPI: AnyObject {
    /// Open a random position (SPIN)
    func spin(collateral: Double) async throws -> SpinResponse
    
    /// Open a position with specific parameters
    func openTrade(market: String, side: String, leverage: Int, size: Double) async throws -> SpinResponse
    
    /// Close a position by ID
    func closePosition(positionId: String) async throws -> CloseResponse
    
    /// Add collateral to an existing position
    func addToPosition(positionId: String, collateral: Double) async throws -> AddToPositionResponse
    
    /// Sell 50% of a position
    func sellHalf(positionId: String) async throws -> SellHalfResponse
    
    /// Get open positions
    func fetchPositions() async throws -> PositionsResponse
}

// MARK: - User API Protocol
/// Abstraction for user-related operations
protocol UserAPI: AnyObject {
    /// Get user profile, balance, and stats
    func fetchProfile() async throws -> UserProfileResponse
    
    /// Get balance only
    func fetchBalance() async throws -> BalanceResponse
    
    /// Update username
    func updateUsername(_ username: String) async throws -> ProfileUpdateResponse
    
    /// Get trade history
    func fetchHistory(limit: Int, offset: Int) async throws -> HistoryResponse
}

// MARK: - Price Feed Protocol
/// Abstraction for real-time price feeds
protocol PriceFeed: AnyObject {
    /// Current prices by asset
    var prices: [String: Double] { get }
    
    /// Connection status
    var isConnected: Bool { get }
    
    /// Last update timestamp
    var lastUpdate: Date? { get }
    
    /// Connect to price feed
    func connect()
    
    /// Disconnect from price feed
    func disconnect()
    
    /// Get price for a specific asset
    func getPrice(for asset: String) -> Double
    
    /// Check if price is available for asset
    func hasPrice(for asset: String) -> Bool
}

// MARK: - Auth Provider Protocol
/// Abstraction for authentication
protocol AuthProvider: AnyObject {
    /// Whether user is authenticated
    var isAuthenticated: Bool { get }
    
    /// Whether SDK is ready
    var isReady: Bool { get }
    
    /// Current user ID
    var userId: String? { get }
    
    /// Embedded wallet address
    var embeddedWalletAddress: String? { get }
    
    /// Get access token for API calls
    func getAccessToken() async -> String?
    
    /// Log out the user
    func logout()
}

// MARK: - BackendAPIManager Conformance
extension BackendAPIManager: TradingAPI, UserAPI {
    // All required methods are already implemented
}

// MARK: - PriceFeedManager Conformance
extension PriceFeedManager: PriceFeed {
    // All required methods are already implemented
}

// MARK: - PrivyManager Conformance
extension PrivyManager: AuthProvider {
    // All required methods are already implemented
}

