import Foundation

// MARK: - App Environment
/// Determines the current build environment for configuration
enum AppEnvironment {
    case development
    case staging
    case production
    
    /// Current environment based on build configuration
    static var current: AppEnvironment {
        #if DEBUG
        // Using production backend for DEBUG builds
        // Set USE_LOCAL_API=1 to override and use localhost
        if ProcessInfo.processInfo.environment["USE_LOCAL_API"] != nil {
            return .development
        }
        return .production
        #else
        return .production
        #endif
    }
    
    /// Check if running in debug mode
    static var isDebug: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}

// MARK: - App Configuration
/// Centralized configuration for the app
/// All environment-specific values should be defined here
struct AppConfig {
    
    // MARK: - API Configuration
    
    /// Base URL for the backend API
    static var apiBaseURL: String {
        switch AppEnvironment.current {
        case .development:
            return "http://localhost:3001"
        case .staging:
            return "https://hitone-server-1000x-demo.up.railway.app"
        case .production:
            return "https://hitone-server-1000x-demo.up.railway.app"
        }
    }
    
    /// WebSocket URL for real-time price feeds
    static var websocketURL: String {
        switch AppEnvironment.current {
        case .development:
            return "ws://localhost:3001"
        case .staging:
            return "wss://hitone-server-1000x-demo.up.railway.app"
        case .production:
            return "wss://hitone-server-1000x-demo.up.railway.app"
        }
    }
    
    // MARK: - Supabase Configuration
    
    /// Supabase project URL
    static var supabaseURL: String {
        return "https://clcqfsnycwpuvibzakgl.supabase.co"
    }
    
    /// Supabase anonymous key (safe to include in client)
    static var supabaseAnonKey: String {
        return "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNsY3Fmc255Y3dwdXZpYnpha2dsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjU4OTMzNTYsImV4cCI6MjA4MTQ2OTM1Nn0.qim8tik6ikH2FcJ4cfAex8k7nSdsIU8Hexx0K_5VsYU"
    }
    
    // MARK: - Privy Configuration
    
    /// Privy App ID
    static var privyAppId: String {
        return "cmi3gjb0r005zjo0c6yrhhimz"
    }
    
    /// Privy Client ID
    static var privyClientId: String {
        return "client-WY6TAw319qojtwjm2xrq1K8KqzuVC5Xkf9UT7exgjKeDv"
    }
    
    /// OAuth URL Scheme for Privy redirects
    static var privyOAuthScheme: String {
        return "hitone"
    }
    
    // MARK: - Feature Flags
    
    /// Enable verbose logging
    static var verboseLogging: Bool {
        return AppEnvironment.isDebug
    }
    
    /// Default Live Activities state (disabled in dev)
    static var liveActivitiesEnabledByDefault: Bool {
        return AppEnvironment.current == .production
    }
    
    // MARK: - Timing Configuration
    
    /// Interval for syncing PNL from backend (seconds)
    static let pnlSyncInterval: TimeInterval = 3.0
    
    /// Interval for balance updates (seconds)
    static let balanceUpdateInterval: TimeInterval = 10.0
    
    /// Chart UI update interval (seconds)
    static let chartUpdateInterval: TimeInterval = 0.1
    
    /// WebSocket ping interval (seconds)
    static let websocketPingInterval: TimeInterval = 30.0
    
    /// WebSocket initial reconnect delay (seconds)
    static let websocketReconnectDelay: TimeInterval = 3.0
    
    /// WebSocket maximum reconnect delay for exponential backoff (seconds)
    static let websocketMaxReconnectDelay: TimeInterval = 30.0
    
    /// WebSocket backoff multiplier
    static let websocketBackoffMultiplier: Double = 2.0
    
    /// Circuit breaker cooldown (seconds)
    static let circuitBreakerCooldown: TimeInterval = 30.0
    
    /// Maximum consecutive backend errors before circuit breaker
    static let maxConsecutiveErrors: Int = 3
    
    // MARK: - UI Configuration
    
    /// Target frame rate for smooth animations
    static let targetFPS: Double = 120.0
    
    /// Animation duration for slot machine locks
    static let slotLockDuration: TimeInterval = 0.3
    
    /// Haptic feedback enabled (can be toggled at runtime)
    static var hapticsEnabled: Bool = true
    
    // MARK: - Trading Limits
    
    /// Minimum bet amount
    static let minBetAmount: Double = 1.0
    
    /// Maximum bet amount
    static let maxBetAmount: Double = 10000.0
    
    /// Default bet amount
    static let defaultBetAmount: Double = 10.0
    
    /// Bet amount step for quick adjustment
    static let betAmountStep: Double = 5.0
    
    // MARK: - Debug
    
    /// Enable mock data for SwiftUI previews
    static var useMockData: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        #else
        return false
        #endif
    }
}

