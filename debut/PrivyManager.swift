import SwiftUI
import Combine
import PrivySDK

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
    
    /// Sign an ERC20 transfer transaction using the embedded wallet
    /// - Parameters:
    ///   - to: Contract address (USDM token)
    ///   - data: Encoded transfer call data
    ///   - chainId: Chain ID (integer)
    /// - Returns: Signed transaction hex string
    func signTransaction(_ transactionParams: [String: Any]) async throws -> String {
        guard let wallet = await getEmbeddedWallet() else {
            throw WalletError.walletNotConnected
        }
        
        print("🔐 Signing transaction with embedded wallet...")
        print("   Wallet address: \(wallet.address)")
        print("   Transaction params: \(transactionParams)")
        
        do {
            let provider = wallet.provider
            
            guard let to = transactionParams["to"] as? String,
                  let data = transactionParams["data"] as? String else {
                throw WalletError.signingFailed("Missing required transaction parameters")
            }
            
            let chainIdHex = (transactionParams["chainId"] as? String) ?? "0x10e6"
            let chainIdInt = Int(chainIdHex.replacingOccurrences(of: "0x", with: ""), radix: 16) ?? 4326
            
            let nonceHex = (transactionParams["nonce"] as? String) ?? "0x0"
            let nonceInt = Int(nonceHex.replacingOccurrences(of: "0x", with: ""), radix: 16) ?? 0
            
            let gasLimitHex = (transactionParams["gas"] as? String) ?? "0x30d40"
            let gasLimitInt = Int(gasLimitHex.replacingOccurrences(of: "0x", with: ""), radix: 16) ?? 200_000
            
            let maxFeeHex = (transactionParams["maxFeePerGas"] as? String) ?? "0x0"
            let maxFeeInt = Int(maxFeeHex.replacingOccurrences(of: "0x", with: ""), radix: 16) ?? 0
            
            let maxPriorityFeeHex = (transactionParams["maxPriorityFeePerGas"] as? String) ?? "0x0"
            let maxPriorityFeeInt = Int(maxPriorityFeeHex.replacingOccurrences(of: "0x", with: ""), radix: 16) ?? 0
            
            // Explicit type annotation avoids "cannot infer contextual base" on older SDKs.
            let nonceQuantity: EthereumRpcRequest.UnsignedEthTransaction.Quantity = .int(nonceInt)
            let valueQuantity: EthereumRpcRequest.UnsignedEthTransaction.Quantity = .int(0)
            let chainIdQuantity: EthereumRpcRequest.UnsignedEthTransaction.Quantity = .int(chainIdInt)
            let gasLimitQuantity: EthereumRpcRequest.UnsignedEthTransaction.Quantity = .int(gasLimitInt)
            let maxFeeQuantity: EthereumRpcRequest.UnsignedEthTransaction.Quantity = .int(maxFeeInt)
            let maxPriorityFeeQuantity: EthereumRpcRequest.UnsignedEthTransaction.Quantity = .int(maxPriorityFeeInt)
            
            print("🔐 Typed tx fields: chainId=\(chainIdInt), nonce=\(nonceInt), gasLimit=\(gasLimitInt)")
            
            // Use typed API so gasLimit is actually encoded in the signed tx.
            let tx = EthereumRpcRequest.UnsignedEthTransaction(
                from: wallet.address,
                to: to,
                nonce: nonceQuantity,
                gasLimit: gasLimitQuantity,
                gasPrice: nil,
                data: data,
                value: valueQuantity,
                chainId: chainIdQuantity,
                type: 2,
                maxFeePerGas: maxFeeQuantity,
                maxPriorityFeePerGas: maxPriorityFeeQuantity
            )
            
            let signedTx = try await provider.request(.ethSignTransaction(transaction: tx))
            
            print("✅ Transaction signed successfully")
            return signedTx
            
        } catch {
            print("❌ Transaction signing failed: \(error)")
            
            let errorMessage = error.localizedDescription.lowercased()
            
            if errorMessage.contains("reject") || errorMessage.contains("denied") || errorMessage.contains("cancel") {
                throw WalletError.transactionRejected
            }
            
            if errorMessage.contains("insufficient") {
                throw WalletError.insufficientBalance
            }
            
            throw WalletError.signingFailed(error.localizedDescription)
        }
    }
    
    /// Sign and submit a deposit transaction for spinning
    /// - Parameters:
    ///   - amount: Amount in whole dollars (1-100)
    ///   - side: Optional side preference (LONG/SHORT)
    /// - Returns: SpinResponse from backend
    func signAndSubmitSpin(amount: Int, side: String? = nil) async throws -> SpinResponse {
        guard let walletAddress = embeddedWalletAddress else {
            throw WalletError.walletNotConnected
        }
        
        // Validate amount
        guard amount >= AppConfig.minDepositAmount && amount <= AppConfig.maxDepositAmount else {
            throw WalletError.invalidAmount
        }
        
        print("💫 Starting deposit-to-spin flow...")
        print("   Amount: $\(amount)")
        print("   Wallet: \(walletAddress.prefix(10))...")
        
        // 1. Build transaction parameters
        let txParams = try await WalletService.shared.buildTransactionParams(
            amount: amount,
            walletAddress: walletAddress
        )
        
        // 2. Sign the transaction
        let signedTx = try await signTransaction(txParams)
        
        // 3. Submit to backend
        print("📤 Submitting signed transaction to backend...")
        let response = try await BackendAPIManager.shared.spin(signedTx: signedTx, side: side)
        
        // 4. Refresh on-chain balance
        Task {
            await WalletService.shared.refreshBalance(for: walletAddress)
        }
        
        return response
    }
    
    /// Sign and submit a double-down transaction
    /// - Parameters:
    ///   - positionId: The position to add to
    ///   - amount: Amount in whole dollars (1-100)
    /// - Returns: AddToPositionResponse from backend
    func signAndAddToPosition(positionId: String, amount: Int) async throws -> AddToPositionResponse {
        guard let walletAddress = embeddedWalletAddress else {
            throw WalletError.walletNotConnected
        }
        
        // Validate amount
        guard amount >= AppConfig.minDepositAmount && amount <= AppConfig.maxDepositAmount else {
            throw WalletError.invalidAmount
        }
        
        print("💫 Starting double-down flow...")
        print("   Position: \(positionId.prefix(8))...")
        print("   Amount: $\(amount)")
        
        // 1. Build transaction parameters
        let txParams = try await WalletService.shared.buildTransactionParams(
            amount: amount,
            walletAddress: walletAddress
        )
        
        // 2. Sign the transaction
        let signedTx = try await signTransaction(txParams)
        
        // 3. Submit to backend
        print("📤 Submitting signed transaction for double-down...")
        let response = try await BackendAPIManager.shared.addToPosition(positionId: positionId, signedTx: signedTx)
        
        // 4. Refresh on-chain balance
        Task {
            await WalletService.shared.refreshBalance(for: walletAddress)
        }
        
        return response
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