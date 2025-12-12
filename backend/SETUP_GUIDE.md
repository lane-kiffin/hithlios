# Push Notifications Setup Guide

Complete guide for setting up push notifications for HitOne.

## Part 1: Apple Developer Dashboard Setup

### Step 1: Create APNs Key

1. Go to [Apple Developer Portal](https://developer.apple.com/account/resources/authkeys/list)
2. Click **"+"** to create a new key
3. Name it: **"HitOne Push Notifications"**
4. Check **"Apple Push Notifications service (APNs)"**
5. Click **"Continue"** → **"Register"**
6. **Download the `.p8` key file** (you can only download it once!)
7. **Note the Key ID** (shown on the page, e.g., `ABC123XYZ`)

### Step 2: Get Your Team ID

1. In Apple Developer Portal, go to **Membership** section
2. Find your **Team ID** (e.g., `DEF456UVW`)
3. Copy it - you'll need this for Railway

### Step 3: Get Your Bundle ID

1. In Xcode, select your project
2. Go to **Signing & Capabilities** tab
3. Your **Bundle Identifier** is shown (e.g., `com.hitone.debut`)

---

## Part 2: Xcode Setup

### Step 1: Enable Push Notifications Capability

1. Open your project in Xcode
2. Select your **project** (top of left sidebar)
3. Select your **app target** (under "TARGETS")
4. Go to **"Signing & Capabilities"** tab
5. Click **"+ Capability"**
6. Search for **"Push Notifications"**
7. Add it (Xcode will automatically configure it)

### Step 2: Add Background Modes (Optional but Recommended)

1. Still in **"Signing & Capabilities"**
2. Click **"+ Capability"** again
3. Search for **"Background Modes"**
4. Add it
5. Check **"Remote notifications"**

### Step 3: Request Notification Permissions

You'll need to add code to request notification permissions. See iOS code changes below.

---

## Part 3: Railway Setup

### Step 1: Create New Railway Project

1. Go to [Railway](https://railway.app)
2. Click **"New Project"**
3. Select **"Deploy from GitHub repo"**
4. Choose your repository: `lane-kiffin/1000x`
5. Select the **`backend`** folder as the root

### Step 2: Add Environment Variables

In Railway dashboard, go to your service → **Variables** tab, add:

```
SUPABASE_URL=https://jcbzidypktjfagrdqooj.supabase.co
SUPABASE_SERVICE_KEY=your-service-role-key-here
APNS_KEY_ID=ABC123XYZ
APNS_TEAM_ID=DEF456UVW
APNS_BUNDLE_ID=com.hitone.debut
NODE_ENV=production
```

**To get Supabase Service Key:**
1. Go to Supabase Dashboard → **Settings** → **API**
2. Copy **"service_role"** key (NOT the anon key!)

### Step 3: Upload APNs Key File

1. In Railway, go to your service → **Variables** tab
2. Click **"New Variable"**
3. Name: `APNS_KEY_PATH`
4. Value: `/app/AuthKey.p8` (or wherever Railway stores files)

**To upload the file:**
- Option A: Add `AuthKey.p8` to your repo (NOT recommended for security)
- Option B: Use Railway's file upload feature if available
- Option C: Base64 encode and store as env var (see below)

**Base64 Method (More Secure):**
1. Convert your `.p8` file to base64:
   ```bash
   base64 -i AuthKey.p8 > key_base64.txt
   ```
2. Add env var `APNS_KEY_BASE64` with the base64 string
3. Update `index.js` to decode it (see code below)

### Step 4: Deploy

Railway will automatically:
- Install dependencies (`npm install`)
- Run `npm start`
- Keep the service running

---

## Part 4: iOS App Code Changes

You'll need to add code to:
1. Request notification permissions
2. Get device token
3. Send device token + trade info to backend

### Add Notification Manager

Create `NotificationManager.swift`:

```swift
import Foundation
import UserNotifications
import UIKit

class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    @Published var deviceToken: String?
    @Published var isAuthorized = false
    
    private override init() {
        super.init()
        requestAuthorization()
    }
    
    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            DispatchQueue.main.async {
                self.isAuthorized = granted
            }
            
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
        
        UNUserNotificationCenter.current().delegate = self
    }
    
    func registerDeviceToken(_ token: Data) {
        let tokenString = token.map { String(format: "%02.2hhx", $0) }.joined()
        self.deviceToken = tokenString
        print("📱 Device Token: \(tokenString)")
        // Send to your backend/Supabase
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, 
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        // Handle notification tap
        completionHandler()
    }
}
```

### Update App Delegate

In `debutApp.swift`:

```swift
import SwiftUI
import UserNotifications

@main
struct debutApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, 
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        NotificationManager.shared.requestAuthorization()
        return true
    }
    
    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        NotificationManager.shared.registerDeviceToken(deviceToken)
    }
    
    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("❌ Failed to register for notifications: \(error)")
    }
}
```

### Send Trade to Backend

When opening a trade, send device token + trade info to Supabase `active_trades` table:

```swift
// In MainAppView.swift, when opening a trade:
func openTrade() {
    guard let deviceToken = NotificationManager.shared.deviceToken else {
        print("⚠️ No device token available")
        return
    }
    
    // Create active trade in Supabase
    Task {
        await supabase.createActiveTrade(
            tradeId: trade.id,
            userId: userId,
            deviceToken: deviceToken,
            asset: trade.asset,
            direction: trade.direction,
            leverage: trade.leverage,
            entryPrice: entryPrice,
            betAmount: betAmount
        )
    }
}
```

---

## Part 5: Testing

### Test Locally First

1. Set `NODE_ENV=development` (uses APNs sandbox)
2. Run `npm start` locally
3. Open a trade in your app
4. Check logs for notifications being sent

### Test on Railway

1. Deploy to Railway
2. Open a trade in your app
3. Close the app
4. Wait for price to hit milestone
5. You should receive a push notification!

---

## Troubleshooting

### "Invalid device token"
- Make sure you're using the correct APNs environment (sandbox vs production)
- Device token format might be wrong

### "No notifications received"
- Check Railway logs for errors
- Verify device token is being saved correctly
- Check APNs key file is correct

### "Service not connecting to Binance"
- Check Railway logs
- Verify WebSocket connections are established

---

## Environment Variables Summary

**Railway Environment Variables:**
```
SUPABASE_URL=https://jcbzidypktjfagrdqooj.supabase.co
SUPABASE_SERVICE_KEY=your-service-role-key
APNS_KEY_ID=ABC123XYZ
APNS_TEAM_ID=DEF456UVW
APNS_KEY_PATH=/app/AuthKey.p8
APNS_BUNDLE_ID=com.hitone.debut
NODE_ENV=production
```

**What You Need from Apple:**
- ✅ APNs Key file (`.p8`)
- ✅ Key ID
- ✅ Team ID
- ✅ Bundle ID

**What You Need from Supabase:**
- ✅ Project URL
- ✅ Service Role Key (NOT anon key!)
