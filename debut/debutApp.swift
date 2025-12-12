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
    @StateObject private var privyManager = PrivyManager()
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            Group {
                if !privyManager.isReady {
                    // Show loading while Privy initializes
                    ZStack {
                        Color.white.edgesIgnoringSafeArea(.all)
                        ProgressView()
                            .scaleEffect(1.5)
                    }
                } else if privyManager.isAuthenticated {
                    MainAppView(appState: appState)
                        .environmentObject(privyManager)
                } else {
                    LoginView { userId, walletAddress in
                        appState.isAuthenticated = true
                        appState.userId = userId
                        appState.embeddedWalletAddress = walletAddress
                    }
                    .environmentObject(privyManager)
                }
            }
            .onAppear {
                // Request Live Activities permission
                if #available(iOS 16.1, *) {
                    Task {
                        let center = UNUserNotificationCenter.current()
                        let granted = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
                        print("Live Activities permission: \(granted ?? false)")
                    }
                }
            }
        }
        .onChange(of: privyManager.isAuthenticated) { oldValue, newValue in
            if newValue {
                appState.isAuthenticated = true
                appState.userId = privyManager.userId
                appState.embeddedWalletAddress = privyManager.embeddedWalletAddress
            } else {
                appState.isAuthenticated = false
                appState.userId = nil
                appState.embeddedWalletAddress = nil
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
