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

class AppState: ObservableObject {
    @Published var isAuthenticated = false
    @Published var userId: String?
    @Published var embeddedWalletAddress: String?
    @Published var needsProfileSetup = false
    @Published var hasCheckedNewUser = false
    @Published var isCheckingProfile = false
}

@main
struct debutApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var privyManager = PrivyManager.shared
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Solid black background - prevents any white flash
                Color.black
                    .ignoresSafeArea(.all)
                
                // Main app content
                Group {
                    if privyManager.isAuthenticated {
                        // Show loading or profile setup while checking, prevent flash of main app
                        if appState.isCheckingProfile || (!appState.hasCheckedNewUser && !appState.needsProfileSetup) {
                            // Show smooth pulsing logo while checking profile
                            ProfileCheckLoadingView()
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
                        }
                    } else if privyManager.isReady {
                        LoginView { userId, walletAddress in
                            appState.isAuthenticated = true
                            appState.userId = userId
                            appState.embeddedWalletAddress = walletAddress
                        }
                        .environmentObject(privyManager)
                    } else {
                        // Show splash while Privy initializes
                        SplashScreenView()
                    }
                }
                .opacity(showSplash ? 0 : 1)
                
                // Splash screen - always visible initially, matches launch screen
                if showSplash || !privyManager.isReady {
                    SplashScreenView()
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
                // When Privy is ready, wait a bit then fade out splash smoothly
                if newValue {
                    // Minimum display time to ensure smooth transition from launch screen
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        withAnimation(.easeOut(duration: 0.6)) {
                            showSplash = false
                        }
                    }
                }
            }
            .task {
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
                appState.isAuthenticated = true
                appState.userId = privyManager.userId
                appState.embeddedWalletAddress = privyManager.embeddedWalletAddress
                
                // Reset profile setup check flag for new session
                appState.hasCheckedNewUser = false
                appState.needsProfileSetup = false
                appState.isCheckingProfile = true
                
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
                            print("   isNewUser: \(profile.user.isNewUser?.description ?? "nil")")
                            print("   username: '\(profile.user.username ?? "nil")'")
                            
                            // Check if user hasn't set up profile (no username)
                            let username = profile.user.username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            let hasNoUsername = username.isEmpty
                            
                            // Show profile setup if user has no username
                            if hasNoUsername {
                                print("📝 Showing profile setup - username is empty")
                                appState.needsProfileSetup = true
                            } else {
                                print("⏭️ Skipping profile setup - username exists: '\(username)'")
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
                appState.isAuthenticated = false
                appState.userId = nil
                appState.embeddedWalletAddress = nil
                appState.needsProfileSetup = false
                appState.hasCheckedNewUser = false
                appState.isCheckingProfile = false
                
                // Disconnect WebSocket when logged out
                PriceFeedManager.shared.disconnect()
            }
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
}

// MARK: - Splash Screen View (matches launch screen exactly)
struct SplashScreenView: View {
    var body: some View {
        ZStack {
            // Solid black background
            Color.black
                .ignoresSafeArea(.all)
            
            // Logo centered on black background - matches launch screen
            Image("ferfrf")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: UIScreen.main.bounds.width * 0.9, maxHeight: UIScreen.main.bounds.height * 0.9)
        }
        .transition(.opacity)
    }
}

// MARK: - Profile Check Loading View
struct ProfileCheckLoadingView: View {
    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseOpacity: CGFloat = 0.6
    
    var body: some View {
        ZStack {
            // Background - use static glass background like rest of app
            PremiumBackground()
            
            // Pulsing logo
            Image("HitOne-Logo-White 1")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 120)
                .scaleEffect(pulseScale)
                .opacity(pulseOpacity)
        }
        .onAppear {
            // Smooth, continuous pulse animation
            withAnimation(
                .easeInOut(duration: 1.2)
                .repeatForever(autoreverses: true)
            ) {
                pulseScale = 1.15
                pulseOpacity = 1.0
            }
        }
    }
}
