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

    private let appId = "cmi3gjb0r005zjo0c6yrhhimz"
    private let clientId = "client-WY6TAw319qojtwjm2xrq1K8KqzuVC5Xkf9UT7exgjKeDv"
    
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
    
    /// Handle network restoration - call this when network connectivity is restored
    func handleNetworkRestored() async {
        guard let privy = privy else { return }
        await privy.onNetworkRestored()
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
            print("No authenticated user found")
            return nil
        }
        
        do {
            let token = try await authenticatedUser.getAccessToken()
            return token
        } catch {
            print("Failed to get access token: \(error)")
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
    
    func sendSMSCode(to phoneNumber: String, completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                try await privy.sms.sendCode(to: phoneNumber)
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
    
    func loginWithSMSCode(_ code: String, sentTo phoneNumber: String, completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                _ = try await privy.sms.loginWithCode(code, sentTo: phoneNumber)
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
    
    // MARK: - Google OAuth
    func loginWithGoogle(completion: @escaping (Bool, String?) -> Void) {
        guard let privy = privy else {
            completion(false, "Privy SDK not initialized")
            return
        }
        
        Task {
            do {
                // Get URL scheme from Info.plist dynamically
                // This should match what's configured in Privy Dashboard
                let appUrlScheme = getAppURLScheme()
                print("🔐 Starting Google OAuth with URL scheme: \(appUrlScheme)")
                
                // Capture the returned PrivyUser object for immediate use
                let privyUser = try await privy.oAuth.login(with: .google, appUrlScheme: appUrlScheme)
                
                // Update user state immediately with the returned user object
                await MainActor.run {
                    self.currentUser = privyUser
                    self.userId = privyUser.id
                    self.updateWalletAddress(from: privyUser)
                    self.isAuthenticated = true
                    print("✅ Google OAuth login successful - User ID: \(privyUser.id)")
                }
                
                // Auth state will also be updated via the stream, but we've already updated state above
                await MainActor.run {
                    completion(true, nil)
                }
            } catch {
                let errorDescription = error.localizedDescription
                print("❌ Google OAuth login error: \(error)")
                print("   Error details: \(error)")
                
                // Provide more helpful error message
                var userMessage = errorDescription
                if errorDescription.contains("401") || errorDescription.contains("Unauthorized") {
                    userMessage = """
                    OAuth configuration error. Please verify:
                    1. Google OAuth is enabled in Privy Dashboard
                    2. URL scheme '\(getAppURLScheme())' is registered in Privy Dashboard
                    3. Google OAuth credentials are configured in Privy Dashboard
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
            // Fallback to the hardcoded scheme if Info.plist lookup fails
            return "privy-client-WY6TAw319qojtwjm2xrq1K8KqzuVC5Xkf9UT7exgjKeDv"
        }
        return scheme
    }
    
    // MARK: - Handle OAuth URL Redirects
    /// Handle OAuth redirect URLs from external providers (Google, Apple, etc.)
    /// This should be called when the app receives a URL with the OAuth scheme
    func handleOAuthURL(_ url: URL) -> Bool {
        // Check if this is an OAuth redirect URL
        let oAuthScheme = "privy-client-WY6TAw319qojtwjm2xrq1K8KqzuVC5Xkf9UT7exgjKeDv"
        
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