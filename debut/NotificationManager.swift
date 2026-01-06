import Foundation
import Combine
import UserNotifications
import UIKit

class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    @Published var deviceToken: String?
    @Published var isAuthorized = false
    
    // Track notification that opened the app (for deep linking)
    @Published var pendingNotification: [String: Any]?
    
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
        // Check if push notifications are enabled in settings
        guard SettingsManager.shared.pushNotificationsEnabled else {
            print("⏸️ Push notifications disabled in settings - skipping token registration")
            return
        }
        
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
        guard SettingsManager.shared.pushNotificationsEnabled else { return }
        guard let token = getStoredDeviceToken() else { return }
        sendDeviceTokenToBackend(token)
    }
    
    /// Remove device token from backend (when user disables notifications)
    func removeDeviceTokenFromBackend() {
        Task {
            do {
                try await BackendAPIManager.shared.removeDeviceToken()
                print("✅ Device token removed from backend")
            } catch {
                print("⚠️ Failed to remove device token: \(error.localizedDescription)")
            }
        }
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
    
    // Handle notification tap (tracks opens natively)
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        let notificationType = userInfo["type"] as? String ?? "unknown"
        
        print("📲 Notification opened: \(notificationType)")
        
        // Track the open event
        trackNotificationOpen(userInfo: userInfo)
        
        // Store pending notification for deep linking
        DispatchQueue.main.async {
            self.pendingNotification = userInfo as? [String: Any]
        }
        
        // Post notification for app to handle navigation
        NotificationCenter.default.post(
            name: .notificationOpened,
            object: nil,
            userInfo: userInfo as? [AnyHashable: Any]
        )
        
        completionHandler()
    }
    
    // MARK: - Notification Open Tracking
    
    /// Track notification open event - sends to backend for analytics
    private func trackNotificationOpen(userInfo: [AnyHashable: Any]) {
        let notificationType = userInfo["type"] as? String ?? "unknown"
        let positionId = userInfo["positionId"] as? String
        let market = userInfo["market"] as? String
        
        // Log locally
        print("📊 Tracking notification open:")
        print("   Type: \(notificationType)")
        if let positionId = positionId { print("   Position: \(positionId)") }
        if let market = market { print("   Market: \(market)") }
        
        // Send to backend for analytics (fire and forget)
        Task {
            await sendNotificationOpenToBackend(
                type: notificationType,
                positionId: positionId,
                market: market
            )
        }
    }
    
    /// Send notification open event to backend
    private func sendNotificationOpenToBackend(type: String, positionId: String?, market: String?) async {
        await BackendAPIManager.shared.trackNotificationOpen(
            type: type,
            positionId: positionId,
            market: market
        )
    }
    
    /// Clear pending notification after it's been handled
    func clearPendingNotification() {
        pendingNotification = nil
    }
}

// MARK: - Notification Names
extension Notification.Name {
    static let notificationOpened = Notification.Name("notificationOpened")
}
