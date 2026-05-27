import SwiftUI
import Combine
import PrivySDK

private indirect enum EIP712SDKValue: Encodable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case array([EIP712SDKValue])
    case object([String: EIP712SDKValue])
    case null
    
    init(_ value: Any) {
        switch value {
        case let string as String:
            self = .string(string)
        case let int as Int:
            self = .int(int)
        case let int64 as Int64:
            self = .int(Int(int64))
        case let uint64 as UInt64:
            self = .int(Int(uint64))
        case let double as Double:
            self = .double(double)
        case let bool as Bool:
            self = .bool(bool)
        case let array as [Any]:
            self = .array(array.map { EIP712SDKValue($0) })
        case let object as [String: Any]:
            self = .object(object.mapValues { EIP712SDKValue($0) })
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .bool(number.boolValue)
            } else if number.doubleValue.truncatingRemainder(dividingBy: 1) == 0 {
                self = .int(number.intValue)
            } else {
                self = .double(number.doubleValue)
            }
        case _ as NSNull:
            self = .null
        default:
            self = .null
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .int(let value):
            try container.encode(value)
        case .double(let value):
            try container.encode(value)
        case .bool(let value):
            try container.encode(value)
        case .array(let values):
            try container.encode(values)
        case .object(let values):
            try container.encode(values)
        case .null:
            try container.encodeNil()
        }
    }
}

class PrivyManager: ObservableObject {
    static let shared = PrivyManager()
    
    @Published var isAuthenticated = false
    @Published var userId: String?
    @Published var embeddedWalletAddress: String?
    @Published var currentUser: (any PrivyUser)?
    @Published var authState: AuthState = .notReady
    @Published var isReady = false
    
    // Twitter profile data (populated after Twitter OAuth)
    @Published var twitterUsername: String?
    @Published var twitterProfileImageUrl: String?

    // Privy credentials - loaded from centralized config
    private var appId: String { AppConfig.privyAppId }
    private var clientId: String { AppConfig.privyClientId }
    
    private var privy: Privy?
    private var authStateTask: Task<Void, Never>?
    private var isInitialized = false
    
    init() {
        // Don't initialize synchronously - delay until after first frame
        // This prevents blocking the launch screen
    }
    
    func ensureInitialized() {
        guard !isInitialized else { return }
        isInitialized = true
        initializePrivy()
    }
    
    private func initializePrivy() {
        print("🔧 Initializing Privy with:")
        print("   App ID: \(appId)")
        print("   Client ID: \(clientId)")
        
        let config = PrivyConfig(
            appId: appId,
            appClientId: clientId,
            loggingConfig: .init(logLevel: .verbose)
        )
        
        privy = PrivySdk.initialize(config: config)
        
        // Check auth status and observe changes
        Task {
            await checkAuthStatus()
            await observeAuthState()
        }
    }
    
    private func observeAuthState() async {
        guard let privy = privy else { return }
        
        authStateTask?.cancel()
        authStateTask = Task {
            for await state in privy.authStateStream {
                await handleAuthStateChange(state)
            }
        }
    }
    
    private func handleAuthStateChange(_ state: AuthState) async {
        await MainActor.run {
            self.authState = state
            self.isReady = true
        }
        
        switch state {
        case .authenticated(let user):
            await MainActor.run {
                self.currentUser = user
                self.userId = user.id
                self.updateWalletAddress(from: user)
                self.isAuthenticated = true
            }
        case .unauthenticated:
            await MainActor.run {
                self.isAuthenticated = false
                self.userId = nil
                self.embeddedWalletAddress = nil
                self.currentUser = nil
            }
        case .notReady:
            // Privy was just initialized and has not determined auth state yet
            await MainActor.run {
                self.isAuthenticated = false
                self.isReady = false
            }
        case .authenticatedUnverified(_):
            // Prior user session exists, but can't be refreshed/verified
            // Likely due to network connectivity. Privy will auto-retry when network is restored
            // Or call privy.onNetworkRestored() explicitly
            await MainActor.run {
                self.isAuthenticated = false
                // Optionally try to restore network connection
                Task {
                    await self.privy?.onNetworkRestored()
                }
            }
        @unknown default:
            await MainActor.run {
                self.isAuthenticated = false
            }
        }
    }
    
    func checkAuthStatus() async {
        guard let privy = privy else { return }
        
        // Get current auth state using the recommended method
        let state = await privy.getAuthState()
        await handleAuthStateChange(state)
    }
    
    /// Convenience method to get the current user directly
    /// Returns nil if user is not authenticated
    func getUser() async -> (any PrivyUser)? {
        guard let privy = privy else { return nil }
        
        // Use the recommended method from Privy SDK
        return await privy.getUser()
    }
    
    /// Get the current access token for API authentication
    /// Returns nil if user is not authenticated
    func getAccessToken() async -> String? {
        // Get user from currentUser or fetch from privy
        var user: (any PrivyUser)? = currentUser
        if user == nil {
            user = await privy?.getUser()
        }
        
        guard let authenticatedUser = user else {
            print("❌ No authenticated user found for token")
            return nil
        }
        
        do {
            let token = try await authenticatedUser.getAccessToken()
            
            // Debug: Log token info (first/last 10 chars for security)
            if token.count > 20 {
                let prefix = String(token.prefix(10))
                let suffix = String(token.suffix(10))
                print("🔑 Got access token: \(prefix)...\(suffix) (length: \(token.count))")
                
                // Check if it looks like a valid JWT (3 parts separated by dots)
                let parts = token.split(separator: ".")
                if parts.count == 3 {
                    print("   ✅ Token format: Valid JWT (3 parts)")
                } else {
                    print("   ⚠️ Token format: Not a standard JWT (\(parts.count) parts)")
                }
            } else {
                print("⚠️ Got empty or short token")
            }
            
            return token
        } catch {
            print("❌ Failed to get access token: \(error)")
            if let nsError = error as NSError? {
                print("   Domain: \(nsError.domain)")
                print("   Code: \(nsError.code)")
                print("   UserInfo: \(nsError.userInfo)")
            }
            return nil
        }
    }
    
    private func updateWalletAddress(from user: any PrivyUser) {
        // Get the first embedded Ethereum wallet address
        if let wallet = user.embeddedEthereumWallets.first {
            self.embeddedWalletAddress = wallet.address
        } else {
            // Create embedded wallet if user doesn't have one
            self.createEmbeddedWallet()
        }
    }
    
    /// Extract Twitter profile data from linked accounts
    private func extractTwitterProfile(from user: any PrivyUser) {
        // Look through linked accounts for Twitter
        for account in user.linkedAccounts {
            if case .twitter(let twitterAccount) = account {
                self.twitterUsername = twitterAccount.username
                self.twitterProfileImageUrl = twitterAccount.profilePictureUrl
                print("🐦 Twitter profile extracted:")
                print("   Username: @\(twitterAccount.username ?? "unknown")")
                print("   Profile Image: \(twitterAccount.profilePictureUrl ?? "none")")
                return
            }
        }
    }
    
    /// Clear Twitter profile data (on logout)
    func clearTwitterProfile() {
        twitterUsername = nil
        twitterProfileImageUrl = nil
    }
    
    func sendEmailCode(to email: String, completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                try await privy.email.sendCode(to: email)
                await MainActor.run {
                    completion(true, nil)
                }
            } catch {
                await MainActor.run {
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    func loginWithEmailCode(_ code: String, sentTo email: String, completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                _ = try await privy.email.loginWithCode(code, sentTo: email)
                // Auth state will be updated via the stream
                await MainActor.run {
                    completion(true, nil)
                }
            } catch {
                await MainActor.run {
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    // MARK: - Twitter OAuth
    func loginWithTwitter(completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                let appUrlScheme = getAppURLScheme()
                print("🔐 Starting Twitter OAuth")
                print("   App ID: \(appId)")
                print("   Client ID: \(clientId)")
                print("   URL Scheme: \(appUrlScheme)")
                
                let privyUser = try await privy.oAuth.login(with: .twitter, appUrlScheme: appUrlScheme)
                
                await MainActor.run {
                    self.currentUser = privyUser
                    self.userId = privyUser.id
                    self.updateWalletAddress(from: privyUser)
                    self.extractTwitterProfile(from: privyUser)
                    self.isAuthenticated = true
                    print("✅ Twitter OAuth login successful - User ID: \(privyUser.id)")
                }
                
                await MainActor.run {
                    completion(true, nil)
                }
            } catch {
                let errorDescription = error.localizedDescription
                print("❌ Twitter OAuth login error: \(error)")
                print("   Error type: \(type(of: error))")
                print("   Error description: \(errorDescription)")
                
                if let nsError = error as NSError? {
                    print("   Error domain: \(nsError.domain)")
                    print("   Error code: \(nsError.code)")
                    print("   User info: \(nsError.userInfo)")
                }
                
                await MainActor.run {
                    completion(false, errorDescription)
                }
            }
        }
    }
    
    // MARK: - Apple OAuth
    func loginWithApple(completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                let appUrlScheme = getAppURLScheme()
                print("🔐 Starting Apple OAuth")
                print("   App ID: \(appId)")
                print("   Client ID: \(clientId)")
                print("   URL Scheme: \(appUrlScheme)")
                
                let privyUser = try await privy.oAuth.login(with: .apple, appUrlScheme: appUrlScheme)
                
                await MainActor.run {
                    self.currentUser = privyUser
                    self.userId = privyUser.id
                    self.updateWalletAddress(from: privyUser)
                    self.isAuthenticated = true
                    print("✅ Apple OAuth login successful - User ID: \(privyUser.id)")
                }
                
                await MainActor.run {
                    completion(true, nil)
                }
            } catch {
                let errorDescription = error.localizedDescription
                print("❌ Apple OAuth login error: \(error)")
                print("   Error type: \(type(of: error))")
                print("   Error description: \(errorDescription)")
                
                if let nsError = error as NSError? {
                    print("   Error domain: \(nsError.domain)")
                    print("   Error code: \(nsError.code)")
                    print("   User info: \(nsError.userInfo)")
                }
                
                await MainActor.run {
                    completion(false, errorDescription)
                }
            }
        }
    }
    
    // MARK: - Google OAuth
    func loginWithGoogle(completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                let appUrlScheme = getAppURLScheme()
                print("🔐 Starting Google OAuth")
                print("   App ID: \(appId)")
                print("   Client ID: \(clientId)")
                print("   URL Scheme: \(appUrlScheme)")
                
                let privyUser = try await privy.oAuth.login(with: .google, appUrlScheme: appUrlScheme)
                
                await MainActor.run {
                    self.currentUser = privyUser
                    self.userId = privyUser.id
                    self.updateWalletAddress(from: privyUser)
                    self.isAuthenticated = true
                    print("✅ Google OAuth login successful - User ID: \(privyUser.id)")
                }
                
                await MainActor.run {
                    completion(true, nil)
                }
            } catch {
                let errorDescription = error.localizedDescription
                print("❌ Google OAuth login error: \(error)")
                print("   Error type: \(type(of: error))")
                print("   Error description: \(errorDescription)")
                
                // Try to extract more details from the error
                if let nsError = error as NSError? {
                    print("   Error domain: \(nsError.domain)")
                    print("   Error code: \(nsError.code)")
                    print("   User info: \(nsError.userInfo)")
                }
                
                let appUrlScheme = getAppURLScheme()
                var userMessage = errorDescription
                if errorDescription.contains("401") || errorDescription.contains("Unauthorized") {
                    userMessage = """
                    OAuth 401 Error - Configuration Issue
                    
                    Your Privy Dashboard shows:
                    ✅ Google is enabled
                    ✅ URL scheme configured: \(appUrlScheme)
                    ✅ App ID: \(appId)
                    ✅ Client ID: \(clientId)
                    
                    Possible fixes:
                    1. Click on "Google" in Privy Dashboard → Socials
                    2. Check if Google OAuth credentials are configured
                    3. If using Privy's default credentials, wait 5-10 minutes for propagation
                    4. Try removing and re-adding the URL scheme in Privy Dashboard
                    5. Contact Privy support with this error code
                    """
                }
                
                await MainActor.run {
                    completion(false, userMessage)
                }
            }
        }
    }
    
    /// Get the app's URL scheme from Info.plist
    /// This should match the scheme registered in Privy Dashboard
    private func getAppURLScheme() -> String {
        // Get URL schemes from Info.plist
        guard let urlTypes = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]],
              let urlType = urlTypes.first,
              let urlSchemes = urlType["CFBundleURLSchemes"] as? [String],
              let scheme = urlSchemes.first else {
            // Fallback to centralized config if Info.plist lookup fails
            return AppConfig.privyOAuthScheme
        }
        return scheme
    }
    
    // MARK: - Handle OAuth URL Redirects
    /// Handle OAuth redirect URLs from external providers (Google, Apple, etc.)
    /// This should be called when the app receives a URL with the OAuth scheme
    func handleOAuthURL(_ url: URL) -> Bool {
        // Check if this is an OAuth redirect URL
        let oAuthScheme = AppConfig.privyOAuthScheme
        
        guard url.scheme == oAuthScheme else {
            return false
        }
        
        // Privy SDK should handle the URL automatically, but we log it for debugging
        print("📱 Received OAuth redirect URL: \(url)")
        
        // The Privy SDK will automatically process the OAuth callback
        // and update the auth state via the authStateStream
        return true
    }
    
    private func createEmbeddedWallet() {
        guard let user = currentUser else { return }
        
        Task {
            do {
                // Create embedded Ethereum wallet for users without wallets
                let wallet = try await user.createEthereumWallet(allowAdditional: false)
                await MainActor.run {
                    self.embeddedWalletAddress = wallet.address
                }
            } catch {
                print("Error creating embedded wallet: \(error)")
            }
        }
    }
    
    // MARK: - Transaction Signing
    
    /// Get the embedded Ethereum wallet for transaction signing
    func getEmbeddedWallet() async -> EmbeddedEthereumWallet? {
        var user: (any PrivyUser)? = currentUser
        if user == nil {
            user = await getUser()
        }
        
        guard let authenticatedUser = user else {
            print("❌ No authenticated user for wallet access")
            return nil
        }
        
        return authenticatedUser.embeddedEthereumWallets.first
    }
    
    // MARK: - EIP-712 Typed Data Signing (for Hyperliquid)
    
    /// Sign EIP-712 typed data using the embedded wallet
    /// Used for Hyperliquid L1 actions (orders, cancels, etc.)
    /// - Parameter typedData: EIP-712 typed data structure
    /// - Returns: Signature as hex string (0x-prefixed, 65 bytes: r + s + v)
    func signTypedData(_ typedData: EIP712TypedData) async throws -> HyperliquidSignature {
        guard let wallet = await getEmbeddedWallet() else {
            throw WalletError.walletNotConnected
        }
        
        print("🔐 Signing EIP-712 typed data with embedded wallet...")
        print("   Wallet address: \(wallet.address)")
        print("   Domain: \(typedData.domain.name)")
        print("   Primary type: \(typedData.primaryType)")
        
        do {
            let provider = wallet.provider
            
            let sdkDomain = EthereumRpcRequest.EIP712TypedData.EIP712Domain(
                name: typedData.domain.name,
                version: typedData.domain.version,
                chainId: typedData.domain.chainId,
                verifyingContract: typedData.domain.verifyingContract
            )
            
            let sdkTypes = typedData.types.mapValues { fields in
                fields.map { EthereumRpcRequest.EIP712TypedData.EIP712Type($0.name, type: $0.type) }
            }
            
            let sdkMessage = typedData.message.mapValues { EIP712SDKValue($0.value) }
            let sdkTypedData = EthereumRpcRequest.EIP712TypedData(
                domain: sdkDomain,
                primaryType: typedData.primaryType,
                types: sdkTypes,
                message: sdkMessage
            )
            
            // Use eth_signTypedData_v4 via the provider
            // The Privy SDK provider supports standard Ethereum RPC methods
            let signature = try await provider.request(
                try .ethSignTypedDataV4(address: wallet.address, typedData: sdkTypedData)
            )
            
            print("✅ EIP-712 signature obtained: \(signature.prefix(20))...")
            
            // Parse signature into r, s, v components for Hyperliquid
            return try HyperliquidSignature.fromHex(signature)
            
        } catch {
            print("❌ EIP-712 signing failed: \(error)")
            
            let errorMessage = error.localizedDescription.lowercased()
            
            if errorMessage.contains("reject") || errorMessage.contains("denied") || errorMessage.contains("cancel") {
                throw WalletError.transactionRejected
            }
            
            throw WalletError.signingFailed(error.localizedDescription)
        }
    }
    
    /// Sign a precomputed 32-byte Hyperliquid EIP-712 digest.
    /// Quarantined: live execution is routed through hitone-api server signing.
    func signHyperliquidDigest(_ digest: Data) async throws -> HyperliquidSignature {
        throw WalletError.signingFailed("Native Hyperliquid signing is disabled. Trades execute via hitone-api.")
    }
    
    /// Log out the current user
    /// This clears the user state and deletes the persisted user session
    func logout() {
        // According to Privy docs: call logout on the user object
        // The auth state stream will automatically update when logout completes
        guard let user = currentUser else {
            // If no current user, try to get it from privy
            Task {
                if let user = await privy?.getUser() {
                    await user.logout()
                }
            }
            return
        }
        
        Task {
            await user.logout()
            // Auth state will be automatically updated via authStateStream
        }
    }
}