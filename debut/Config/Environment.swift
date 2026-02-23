import Foundation
import SwiftUI

// MARK: - App Environment
/// Determines the current build environment for configuration
enum AppEnvironment {
    case development
    case staging
    case production
    
    /// Current environment based on build configuration
    static var current: AppEnvironment {
        // Using local development backend
        return .development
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
    
    // MARK: - Referral Configuration
    
    /// Base URL for referral links
    static let refLinkBaseURL = "https://app.hit.one/r/"
    
    /// Status polling interval on waitlist screen (seconds)
    static let waitlistPollInterval: TimeInterval = 10.0
    
    // MARK: - Geo Restriction Configuration
    
    /// ISO country codes restricted to demo mode
    static let restrictedRegions: Set<String> = ["US"]
    
    /// Initial virtual balance for demo mode users
    static let demoInitialBalance: Double = 500.0
    
    /// Available demo markets (used when WebSocket prices aren't available)
    static let demoMarkets: [String] = ["BTC", "ETH", "SOL", "DOGE", "PEPE", "SUI", "LINK", "AAVE"]
    
    // MARK: - Trading Limits
    
    /// Minimum bet amount
    static let minBetAmount: Double = 1.0
    
    /// Maximum bet amount
    static let maxBetAmount: Double = 10000.0
    
    /// Default bet amount
    static let defaultBetAmount: Double = 10.0
    
    /// Bet amount step for quick adjustment
    static let betAmountStep: Double = 5.0
    
    // MARK: - On-Chain Deposit Limits (deposit-per-spin model)
    
    /// Minimum deposit per spin (whole dollars)
    static let minDepositAmount: Int = 1
    
    /// Maximum deposit per spin (whole dollars)
    static let maxDepositAmount: Int = 100
    
    /// USDM token decimals
    static let usdmDecimals: Int = 18
    
    // MARK: - Chain Configuration
    
    /// Known chain configurations
    enum ChainConfig {
        case megaethMainnet
        case megaethTestnet
        case sonicTestnet
        
        var chainId: Int {
            switch self {
            case .megaethMainnet: return 4326
            case .megaethTestnet: return 6342
            case .sonicTestnet: return 64165
            }
        }
        
        var name: String {
            switch self {
            case .megaethMainnet: return "MegaETH Mainnet"
            case .megaethTestnet: return "MegaETH Testnet"
            case .sonicTestnet: return "Sonic Testnet"
            }
        }
        
        var rpcUrl: String {
            switch self {
            case .megaethMainnet: return "https://mainnet.megaeth.com/rpc"
            case .megaethTestnet: return "https://carrot.megaeth.com/rpc"
            case .sonicTestnet: return "https://rpc.blaze.soniclabs.com"
            }
        }
        
        var nativeCurrency: String { "ETH" }
    }
    
    /// Get RPC URL for a chain ID
    static func rpcUrl(for chainId: Int) -> String {
        switch chainId {
        case 4326: return ChainConfig.megaethMainnet.rpcUrl
        case 6342: return ChainConfig.megaethTestnet.rpcUrl
        case 64165: return ChainConfig.sonicTestnet.rpcUrl
        default: return ChainConfig.megaethMainnet.rpcUrl
        }
    }
    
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

// MARK: - App Colors
/// Centralized color definitions matching PWA
extension Color {
    /// Dark blue background for menu pages (matches PWA #16161d)
    static let menuBackground = Color(red: 0.086, green: 0.086, blue: 0.114)
    
    /// Pure black background (main game screen)
    static let appBackground = Color.black
    
    /// Profit green
    static let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    
    /// Loss red
    static let lossRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    
    /// Accent cyan
    static let accentCyan = Color(red: 0.3, green: 0.85, blue: 1.0)
}

