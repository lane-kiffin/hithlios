//
//  debutApp.swift
//  debut
//
//  Created by Henry Touma on 12/11/25.
//

import SwiftUI
import Combine
import UserNotifications
import ActivityKit
import AVKit

/// AppState - Manages app-level state that's NOT related to authentication
/// Authentication state is managed by PrivyManager (single source of truth)
class AppState: ObservableObject {
    // Profile setup flow state
    @Published var needsProfileSetup = false
    @Published var hasCheckedNewUser = false
    @Published var isCheckingProfile = false
    
    // User status from backend (waitlist / active / banned)
    @Published var userStatus: String = "active"
    @Published var refCode: String? = nil
    @Published var referralStats: ReferralStats? = nil
    
    // Convenience accessors that delegate to PrivyManager (read-only)
    // These are deprecated - prefer using PrivyManager directly
    var isAuthenticated: Bool { PrivyManager.shared.isAuthenticated }
    var userId: String? { PrivyManager.shared.userId }
    var embeddedWalletAddress: String? { PrivyManager.shared.embeddedWalletAddress }
}

@main
struct debutApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var privyManager = PrivyManager.shared
    @StateObject private var geoManager = GeoRestrictionManager.shared
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var showSplash = true
    @State private var minimumSplashTimeElapsed = false
    @State private var checksComplete = false
    @State private var speedrunMode = false
    @State private var showGeoRestrictionAlert = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Solid black background - prevents any white flash
                Color.black
                    .ignoresSafeArea(.all)
                
                // Main app content (splash handles all loading states)
                Group {
                    if privyManager.isAuthenticated {
                        if appState.userStatus == "waitlist" {
                            WaitlistView(appState: appState)
                                .environmentObject(privyManager)
                        } else if appState.userStatus == "banned" {
                            BannedView()
                                .environmentObject(privyManager)
                        } else if appState.needsProfileSetup {
                            ProfileSetupView {
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    appState.needsProfileSetup = false
                                }
                            }
                            .environmentObject(privyManager)
                        } else {
                            MainAppView(appState: appState)
                                .environmentObject(privyManager)
                                .environmentObject(geoManager)
                                .sheet(isPresented: $showGeoRestrictionAlert) {
                                    GeoRestrictionAlertView {
                                        showGeoRestrictionAlert = false
                                        geoManager.hasShownAlert = true
                                    }
                                    .presentationDetents([.medium])
                                    .presentationDragIndicator(.visible)
                                    .interactiveDismissDisabled(false)
                                }
                        }
                    } else {
                        LoginView {
                            // Login complete - PrivyManager handles auth state
                            // The onChange(of: privyManager.isAuthenticated) will handle the rest
                        }
                        .environmentObject(privyManager)
                    }
                }
                .opacity(showSplash ? 0 : 1)
                
                // Video splash screen - visible until ready and minimum time elapsed
                if showSplash {
                    SplashScreenView(speedrunMode: $speedrunMode)
                        .transition(.opacity)
                }
            }
            .background(Color.black)
            .onOpenURL { url in
                // Handle OAuth redirect URLs
                print("📱 App received URL: \(url)")
                _ = privyManager.handleOAuthURL(url)
            }
            .onChange(of: privyManager.isReady) { oldValue, newValue in
                // Check if we can dismiss splash
                checkSplashDismissal()
            }
            .onChange(of: appState.hasCheckedNewUser) { oldValue, newValue in
                // Check if we can dismiss splash after profile check completes
                checkSplashDismissal()
            }
            .onChange(of: minimumSplashTimeElapsed) { oldValue, newValue in
                // Check if we can dismiss splash after minimum time
                checkSplashDismissal()
            }
            .onChange(of: showSplash) { oldValue, newValue in
                // When splash dismisses, show geo restriction alert if needed (active users only)
                if oldValue == true && newValue == false {
                    if appState.userStatus == "active" && geoManager.isRestricted && !geoManager.hasShownAlert {
                        // Small delay so MainAppView has time to render
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            showGeoRestrictionAlert = true
                        }
                    }
                }
            }
            .task {
                // Start minimum splash timer (3 seconds)
                Task {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    await MainActor.run {
                        minimumSplashTimeElapsed = true
                    }
                }
                
                // Check geo restriction in parallel with Privy init
                // (result is applied later, only for active users, after profile fetch)
                Task {
                    await GeoRestrictionManager.shared.checkRegion()
                }

                // Initialize Privy AFTER first frame renders (non-blocking)
                // This prevents blocking the launch screen
                privyManager.ensureInitialized()
                
                // Set up token provider for BackendAPIManager
                BackendAPIManager.shared.tokenProvider = {
                    await PrivyManager.shared.getAccessToken()
                }
            }
            .onAppear {
                // Request Live Activities permission (non-blocking)
                Task {
                    let center = UNUserNotificationCenter.current()
                    let granted = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
                    print("Live Activities permission: \(granted ?? false)")
                }
            }
        }
        .onChange(of: privyManager.isAuthenticated) { oldValue, newValue in
            if newValue {
                // PrivyManager is the source of truth for auth state
                // AppState now uses computed properties that delegate to PrivyManager
                
                // Reset profile setup check flag for new session
                appState.hasCheckedNewUser = false
                appState.needsProfileSetup = false
                appState.isCheckingProfile = true
                
                // Show splash again during profile check (post-login)
                if !showSplash {
                    checksComplete = false
                    speedrunMode = false
                    minimumSplashTimeElapsed = false
                    // Smooth transition: fade to black first, then show splash
                    withAnimation(.easeInOut(duration: 0.6)) {
                        showSplash = true
                    }
                    // Start new minimum timer for post-login splash
                    Task {
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        await MainActor.run {
                            minimumSplashTimeElapsed = true
                            checkSplashDismissal()
                        }
                    }
                }
                
                // Connect WebSocket for real-time prices from backend
                PriceFeedManager.shared.connect()
                
                // Check if this is a new user that needs profile setup
                // Wait for token to be available and retry if needed
                Task {
                    // Wait a bit for Privy session to fully initialize
                    try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
                    
                    // Retry logic for profile fetch (token might not be ready immediately)
                    var profileResponse: UserProfileResponse?
                    var lastError: Error?
                    
                    for attempt in 1...3 {
                        do {
                            // Check if token is available before making request
                            if let token = await PrivyManager.shared.getAccessToken(), !token.isEmpty {
                                print("🔐 Token available, attempting profile fetch (attempt \(attempt))")
                            } else {
                                print("⏳ Token not ready yet, waiting... (attempt \(attempt))")
                                try? await Task.sleep(nanoseconds: 500_000_000) // Wait 0.5s more
                                continue
                            }
                            
                            profileResponse = try await BackendAPIManager.shared.fetchProfile()
                            print("✅ Backend connected - User: \(profileResponse!.user.userId)")
                            break // Success, exit retry loop
                        } catch {
                            lastError = error
                            print("⚠️ Profile fetch attempt \(attempt) failed: \(error.localizedDescription)")
                            
                            // If it's a 401, wait and retry (token might still be initializing)
                            if attempt < 3 {
                                let delay = UInt64(attempt * 500_000_000) // Exponential backoff: 0.5s, 1s
                                try? await Task.sleep(nanoseconds: delay)
                            }
                        }
                    }
                    
                    await MainActor.run {
                        appState.isCheckingProfile = false
                        
                        if let profile = profileResponse {
                            let status = profile.status ?? "active"
                            appState.userStatus = status
                            appState.refCode = profile.refCode
                            appState.referralStats = profile.referralStats
                            
                            print("   status: '\(status)'")
                            print("   refCode: '\(profile.refCode ?? "nil")'")
                            print("   isNewUser: \(profile.user.isNewUser?.description ?? "nil")")
                            print("   username: '\(profile.user.username ?? "nil")'")
                            
                            if status == "waitlist" || status == "banned" {
                                // Waitlisted or banned - skip username check, go to status screen
                                print("🚫 User status: \(status) - showing \(status) screen")
                            } else {
                                // Active user - check username and apply geo restriction
                                let username = profile.user.username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                                let hasNoUsername = username.isEmpty
                                
                                if hasNoUsername {
                                    print("📝 Showing profile setup - username is empty")
                                    appState.needsProfileSetup = true
                                } else {
                                    print("⏭️ Skipping profile setup - username exists: '\(username)'")
                                }
                                
                                // Apply geo restriction only for active users
                                if GeoRestrictionManager.shared.isRestricted {
                                    SlotGameState.demoMode = true
                                    print("🌍 Geo restriction active for active user — demo mode enabled")
                                }
                            }
                        } else {
                            print("⚠️ Could not fetch profile after retries: \(lastError?.localizedDescription ?? "unknown error")")
                            // On persistent error, don't block user from accessing app
                            // They can set up profile later from settings
                        }
                        appState.hasCheckedNewUser = true
                    }
                }
            } else {
                // PrivyManager handles clearing auth state
                // Reset all AppState
                appState.needsProfileSetup = false
                appState.hasCheckedNewUser = false
                appState.isCheckingProfile = false
                appState.userStatus = "active"
                appState.refCode = nil
                appState.referralStats = nil
                
                // Reset demo mode on logout
                SlotGameState.demoMode = false
                
                // Disconnect WebSocket when logged out
                PriceFeedManager.shared.disconnect()
            }
        }
    }
    
    /// Checks if all conditions are met to dismiss the splash screen
    private func checkSplashDismissal() {
        // Determine if all checks are complete
        let privyReady = privyManager.isReady
        let profileCheckDone = !privyManager.isAuthenticated || appState.hasCheckedNewUser

        if privyReady && profileCheckDone && !checksComplete {
            checksComplete = true

            // If minimum time hasn't elapsed, enter speedrun mode
            if !minimumSplashTimeElapsed {
                speedrunMode = true
                // Wait 0.8s at fast speed, then dismiss
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    withAnimation(.easeOut(duration: 0.4)) {
                        showSplash = false
                    }
                }
                return
            }
        }

        // Normal dismissal: both minimum time and checks complete
        guard minimumSplashTimeElapsed && checksComplete else { return }

        // All conditions met - dismiss splash
        withAnimation(.easeOut(duration: 0.5)) {
            showSplash = false
        }
    }
}

// MARK: - App Delegate for Push Notifications
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        // Request notification permissions on app launch
        NotificationManager.shared.requestAuthorization()
        return true
    }
    
    // Handle successful device token registration
    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        NotificationManager.shared.registerDeviceToken(deviceToken)
    }
    
    // Handle device token registration failure
    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("❌ Failed to register for remote notifications: \(error.localizedDescription)")
    }
    
    // Control supported orientations based on settings
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return OrientationManager.shared.currentSupportedOrientations()
    }
}

// MARK: - Splash Screen View (video on black)
struct SplashScreenView: View {
    @Binding var speedrunMode: Bool
    @State private var videoOpacity = 0.0

    var body: some View {
        ZStack {
            // Solid black background
            Color.black
                .ignoresSafeArea(.all)

            // Looping spinning logo video with gentle fade-in
            LoopingVideoPlayer(videoName: "spinningLogo", speedrunMode: $speedrunMode)
                .frame(width: min(UIScreen.main.bounds.width * 0.6, 280),
                       height: min(UIScreen.main.bounds.width * 0.6, 280))
                .opacity(videoOpacity)
        }
        .transition(.opacity)
        .onAppear {
            // Gentle fade-in for the video
            withAnimation(.easeInOut(duration: 0.8)) {
                videoOpacity = 1.0
            }
        }
        .onDisappear {
            videoOpacity = 0.0
        }
    }
}

// MARK: - Looping Video Player
struct LoopingVideoPlayer: UIViewRepresentable {
    let videoName: String
    @Binding var speedrunMode: Bool

    func makeUIView(context: Context) -> LoopingVideoView {
        let view = LoopingVideoView()
        view.configure(videoName: videoName)
        return view
    }

    func updateUIView(_ uiView: LoopingVideoView, context: Context) {
        // Update playback speed when speedrun mode changes
        if speedrunMode {
            uiView.setSpeedrunMode()
        }
    }
}

class LoopingVideoView: UIView {
    private var player: AVQueuePlayer?
    private var playerLayer: AVPlayerLayer?
    private var playerLooper: AVPlayerLooper?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        backgroundColor = .clear
    }

    func configure(videoName: String) {
        // Try to find the video in the asset catalog data set
        guard let asset = NSDataAsset(name: videoName) else {
            print("❌ Could not find video asset: \(videoName)")
            return
        }

        // Write to temp file since AVPlayer needs a URL
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(videoName).mp4")

        do {
            // Remove existing temp file if any
            try? FileManager.default.removeItem(at: tempURL)
            try asset.data.write(to: tempURL)
        } catch {
            print("❌ Failed to write video to temp: \(error)")
            return
        }

        let playerItem = AVPlayerItem(url: tempURL)
        let queuePlayer = AVQueuePlayer(playerItem: playerItem)

        // Create looper for seamless looping
        playerLooper = AVPlayerLooper(player: queuePlayer, templateItem: playerItem)

        // Configure player
        queuePlayer.isMuted = true
        queuePlayer.actionAtItemEnd = .none

        let layer = AVPlayerLayer(player: queuePlayer)
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = UIColor.clear.cgColor
        self.layer.addSublayer(layer)

        self.player = queuePlayer
        self.playerLayer = layer

        // Accelerate playback slightly for more energy (1.25x speed)
        queuePlayer.rate = 1.25
        queuePlayer.play()
    }

    func setSpeedrunMode() {
        // Speed up to 4x for fast-forward effect
        player?.rate = 4.0
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = bounds
    }

    deinit {
        player?.pause()
        playerLooper?.disableLooping()
    }
}
