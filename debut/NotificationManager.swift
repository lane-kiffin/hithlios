import Foundation
import Combine
import UserNotifications
import UIKit

class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    @Published var deviceToken: String?
    @Published var isAuthorized = false
    
    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }
    
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, error in
            DispatchQueue.main.async {
                self?.isAuthorized = granted
            }
            
            if let error = error {
                print("❌ Notification authorization error: \(error.localizedDescription)")
                return
            }
            
            if granted {
                print("✅ Notification permission granted")
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            } else {
                print("⚠️ Notification permission denied")
            }
        }
    }
    
    func registerDeviceToken(_ token: Data) {
        let tokenString = token.map { String(format: "%02.2hhx", $0) }.joined()
        self.deviceToken = tokenString
        print("📱 Device Token: \(tokenString)")
        
        // Store device token locally
        UserDefaults.standard.set(tokenString, forKey: "deviceToken")
        
        // Send to backend
        sendDeviceTokenToBackend(tokenString)
    }
    
    func getStoredDeviceToken() -> String? {
        return UserDefaults.standard.string(forKey: "deviceToken")
    }
    
    /// Send device token to backend for push notifications
    private func sendDeviceTokenToBackend(_ token: String) {
        Task {
            do {
                try await BackendAPIManager.shared.registerDeviceToken(token)
            } catch {
                print("⚠️ Failed to register device token with backend: \(error.localizedDescription)")
                // Token is stored locally, will retry on next app launch
            }
        }
    }
    
    /// Re-send stored device token to backend (call after login)
    func resendDeviceTokenIfNeeded() {
        guard let token = getStoredDeviceToken() else { return }
        sendDeviceTokenToBackend(token)
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    // Handle notification when app is in foreground
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Show notification even when app is open
        completionHandler([.banner, .sound, .badge])
    }
    
    // Handle notification tap
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        
        // Handle notification tap - you can navigate to specific screen based on tradeId
        if let tradeId = userInfo["tradeId"] as? String {
            // Note: Navigation to trade details can be implemented here
            // The app will open to the active trade view automatically
        }
        
        completionHandler()
    }
}
