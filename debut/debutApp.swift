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
                        MainAppView(appState: appState)
                            .environmentObject(privyManager)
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
                
                // Connect WebSocket for real-time prices from backend
                PriceFeedManager.shared.connect()
                
                // Fetch initial account info
                Task {
                    do {
                        let positions = try await BackendAPIManager.shared.fetchPositions()
                        print("✅ Backend connected - Account NAV: $\(positions.accountNav)")
                    } catch {
                        print("⚠️ Backend positions fetch failed: \(error.localizedDescription)")
                    }
                }
            } else {
                appState.isAuthenticated = false
                appState.userId = nil
                appState.embeddedWalletAddress = nil
                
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
            Image("logoLS")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: UIScreen.main.bounds.width * 0.9, maxHeight: UIScreen.main.bounds.height * 0.9)
        }
        .transition(.opacity)
    }
}
