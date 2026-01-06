import SwiftUI
import Combine

// MARK: - Dependency Container
/// Centralized dependency injection container
/// Provides all app dependencies with protocol-based abstraction for testability
@MainActor
final class DependencyContainer: ObservableObject {
    
    // MARK: - Shared Instance (for SwiftUI Environment)
    static let shared = DependencyContainer()
    
    // MARK: - Dependencies
    
    /// Trading API for positions and trades
    let tradingAPI: TradingAPI
    
    /// User API for profile and balance
    let userAPI: UserAPI
    
    /// Real-time price feed
    let priceFeed: PriceFeed
    
    /// Authentication provider
    let authProvider: AuthProvider
    
    /// Timer manager
    let timerManager: TimerManager
    
    /// Settings manager
    let settingsManager: SettingsManager
    
    /// Haptic feedback manager
    let hapticManager: HapticManager
    
    // MARK: - Initialization
    
    /// Default initializer uses production singletons
    init() {
        self.tradingAPI = BackendAPIManager.shared
        self.userAPI = BackendAPIManager.shared
        self.priceFeed = PriceFeedManager.shared
        self.authProvider = PrivyManager.shared
        self.timerManager = TimerManager.shared
        self.settingsManager = SettingsManager.shared
        self.hapticManager = HapticManager.shared
    }
    
    /// Test initializer for dependency injection
    /// - Parameters:
    ///   - tradingAPI: Trading API implementation (or mock)
    ///   - userAPI: User API implementation (or mock)
    ///   - priceFeed: Price feed implementation (or mock)
    ///   - authProvider: Auth provider implementation (or mock)
    init(
        tradingAPI: TradingAPI,
        userAPI: UserAPI,
        priceFeed: PriceFeed,
        authProvider: AuthProvider,
        timerManager: TimerManager = .shared,
        settingsManager: SettingsManager = .shared,
        hapticManager: HapticManager = .shared
    ) {
        self.tradingAPI = tradingAPI
        self.userAPI = userAPI
        self.priceFeed = priceFeed
        self.authProvider = authProvider
        self.timerManager = timerManager
        self.settingsManager = settingsManager
        self.hapticManager = hapticManager
    }
    
    // MARK: - Convenience Accessors
    
    /// Check if user is authenticated
    var isAuthenticated: Bool {
        authProvider.isAuthenticated
    }
    
    /// Get current user ID
    var userId: String? {
        authProvider.userId
    }
    
    /// Get wallet address
    var walletAddress: String? {
        authProvider.embeddedWalletAddress
    }
}

// MARK: - Environment Key
private struct DependencyContainerKey: EnvironmentKey {
    static let defaultValue = DependencyContainer.shared
}

extension EnvironmentValues {
    var dependencies: DependencyContainer {
        get { self[DependencyContainerKey.self] }
        set { self[DependencyContainerKey.self] = newValue }
    }
}

// MARK: - View Extension
extension View {
    /// Inject dependencies into the view hierarchy
    func withDependencies(_ container: DependencyContainer = .shared) -> some View {
        self
            .environment(\.dependencies, container)
            .environmentObject(container)
    }
}

