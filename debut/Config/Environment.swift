import Foundation
import SwiftUI
import UIKit

// MARK: - App Environment
enum AppEnvironment {
    case development
    case staging
    case production
    
    static var current: AppEnvironment {
        return .development
    }
    
    static var isDebug: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
}

// MARK: - App Configuration
struct AppConfig {
    
    // MARK: - API Configuration
    
    /// Hit One trade execution backend (Railway)
    private static let hitoneAPIBaseURL = "https://hitone-api-production.up.railway.app"
    
    static var apiBaseURL: String {
        switch AppEnvironment.current {
        case .development:
            // Use Railway backend for live trading; switch to http://localhost:3001 for local hitone-api dev
            return hitoneAPIBaseURL
        case .staging, .production:
            return hitoneAPIBaseURL
        }
    }
    
    // MARK: - Privy Configuration
    
    static var privyAppId: String {
        return "cmpge4apx005m0djz46ep7v72"
    }
    
    static var privyClientId: String {
        return "client-WY6ZYREKwwwkwqAE44ADbAFWnNTxutJSS8BVZXYjghpK2"
    }
    
    static var privyOAuthScheme: String {
        return "hitone"
    }
    
    // MARK: - Feature Flags
    
    static var verboseLogging: Bool {
        return AppEnvironment.isDebug
    }
    
    static var liveActivitiesEnabledByDefault: Bool {
        return AppEnvironment.current == .production
    }
    
    // MARK: - Timing Configuration
    
    static let pnlSyncInterval: TimeInterval = 3.0
    static let balanceUpdateInterval: TimeInterval = 10.0
    static let chartUpdateInterval: TimeInterval = 0.1
    static let websocketPingInterval: TimeInterval = 30.0
    static let websocketReconnectDelay: TimeInterval = 3.0
    static let websocketMaxReconnectDelay: TimeInterval = 30.0
    static let websocketBackoffMultiplier: Double = 2.0
    static let circuitBreakerCooldown: TimeInterval = 30.0
    static let maxConsecutiveErrors: Int = 3
    
    // MARK: - UI Configuration
    
    static let targetFPS: Double = 120.0
    static let slotLockDuration: TimeInterval = 0.3
    static var hapticsEnabled: Bool = true
    
    // MARK: - Referral Configuration
    
    static let refLinkBaseURL = "https://app.hit.one/r/"
    static let waitlistPollInterval: TimeInterval = 10.0
    
    // MARK: - Geo Restriction Configuration (disabled)
    
    static let geoBlockEnabled: Bool = false
    static let demoInitialBalance: Double = 500.0
    static let demoMarkets: [String] = ["BTC", "ETH", "SOL", "DOGE", "kPEPE", "SUI", "LINK", "AAVE"]
    
    // MARK: - Trading Limits
    
    static let minBetAmount: Double = 1.0
    static let maxBetAmount: Double = 10000.0
    static let defaultBetAmount: Double = 10.0
    static let betAmountStep: Double = 5.0
    
    // MARK: - HyperEVM Chain Configuration
    
    /// Hyperliquid + HyperEVM mainnet only (no testnet).
    static var hyperliquidTestnet: Bool { false }
    
    enum ChainConfig {
        case hyperEVMMainnet
        case hyperEVMTestnet
        
        var chainId: Int {
            switch self {
            case .hyperEVMMainnet: return 999
            case .hyperEVMTestnet: return 998
            }
        }
        
        var name: String {
            switch self {
            case .hyperEVMMainnet: return "Hyperliquid"
            case .hyperEVMTestnet: return "Hyperliquid Testnet"
            }
        }
        
        var rpcUrl: String {
            switch self {
            case .hyperEVMMainnet: return "https://rpc.hyperliquid.xyz/evm"
            case .hyperEVMTestnet: return "https://rpc.hyperliquid-testnet.xyz/evm"
            }
        }
        
        var explorerUrl: String {
            switch self {
            case .hyperEVMMainnet: return "https://hyperevmscan.io"
            case .hyperEVMTestnet: return "https://testnet.hyperevmscan.io"
            }
        }
        
        var nativeCurrency: String { "HYPE" }
    }
    
    /// Active HyperEVM chain (mainnet)
    static var activeChain: ChainConfig { .hyperEVMMainnet }
    
    static func rpcUrl(for chainId: Int) -> String? {
        switch chainId {
        case ChainConfig.hyperEVMMainnet.chainId: return ChainConfig.hyperEVMMainnet.rpcUrl
        case ChainConfig.hyperEVMTestnet.chainId: return ChainConfig.hyperEVMTestnet.rpcUrl
        default: return nil
        }
    }
    
    // MARK: - Debug
    
    static var useMockData: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        #else
        return false
        #endif
    }
}

// MARK: - Hyperliquid Funding

/// User-facing deposit/withdraw guidance for Hyperliquid perps accounts.
enum HyperliquidFunding {
    static let appURL = URL(string: "https://app.hyperliquid.xyz")!
    static let minimumDepositUSDC: Double = 5
    static let settlementToken = "USDC"
    static let depositSourceNetwork = "Arbitrum"
    
    static let depositHeadline = "Fund once, trade anytime"
    static let depositSummary = "Deposit USDC to your Hyperliquid perps account. Your balance stays there until you withdraw — each trade only uses margin."
    
    static let depositSteps: [(title: String, detail: String)] = [
        ("Open Hyperliquid", "Tap below to open the official app in your browser."),
        ("Connect this wallet", "Use the same wallet address shown in Hit One."),
        ("Deposit USDC", "Deposit from Arbitrum (min $5). Credits in about a minute."),
        ("Come back and trade", "Your perps balance updates here automatically.")
    ]
    
    static let withdrawSummary = "Withdraw USDC from your Hyperliquid perps account in the official app. Close open positions first, then withdraw to Arbitrum."
    
    static func openApp() {
        UIApplication.shared.open(appURL)
    }
}

// MARK: - App Colors
extension Color {
    static let menuBackground = Color(red: 0.086, green: 0.086, blue: 0.114)
    static let appBackground = Color.black
    static let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    static let lossRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    static let accentCyan = Color(red: 0.3, green: 0.85, blue: 1.0)
}
