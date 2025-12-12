# Live Activities Setup Guide

This guide explains how to set up Live Activities for displaying real-time trade updates on the lock screen and Dynamic Island.

## Overview

Live Activities allow your app to show real-time updates on:
- **Lock Screen** - Persistent banner showing trade status
- **Dynamic Island** (iPhone 14 Pro+) - Compact, expanded, and minimal views
- **Status Bar** - Minimal indicator when collapsed

## Requirements

- iOS 16.1 or later
- Xcode 14.1 or later
- ActivityKit framework
- WidgetKit framework

## Step 1: Add ActivityKit Capability

1. Open your project in Xcode
2. Select your app target
3. Go to **Signing & Capabilities**
4. Click **+ Capability**
5. Add **Push Notifications** (if not already added)
6. Add **Background Modes** → Enable **Remote notifications**

## Step 2: Create Widget Extension Target

1. In Xcode: **File** → **New** → **Target**
2. Select **Widget Extension**
3. Name it: `LiveActivityWidget`
4. **Important**: Check ✅ **Include Live Activity**
5. Uncheck ❌ **Include Configuration Intent** (we don't need user configuration)
6. Click **Finish**

## Step 3: Widget Files Already in Place

The widget files are already in the `LiveActivityWidget` target folder:
- ✅ `LiveActivityWidget/LiveActivityWidgetLiveActivity.swift` - Main Live Activity widget UI
- ✅ `LiveActivityWidget/LiveActivityWidgetBundle.swift` - Widget bundle entry point

**Important**: The `LiveActivityAttributes.swift` file is in the main app target (`debut/` folder). You need to add it to both targets:

### Method 1: Using File Inspector
1. In Xcode, select `debut/LiveActivityAttributes.swift` in the Project Navigator
2. Open the **File Inspector** panel:
   - Press `⌥⌘1` (Option + Command + 1), OR
   - Go to **View** → **Inspectors** → **File**, OR
   - Click the rightmost icon in the top toolbar (looks like a document with lines)
3. In the File Inspector (right sidebar), scroll to **Target Membership**
4. Check ✅ both:
   - `debut` (main app)
   - `LiveActivityWidget` (widget extension)

### Method 2: Using Build Phases (Alternative)
1. Select your project in the Project Navigator (top item)
2. Select the `LiveActivityWidget` target
3. Go to **Build Phases** tab
4. Expand **Compile Sources**
5. Click the **+** button
6. Find and add `LiveActivityAttributes.swift`

This allows both targets to access the shared `TradeActivityAttributes` struct.

## Step 4: Configure Widget Extension

1. Select the `LiveActivityWidget` target
2. Go to **Signing & Capabilities**
3. Ensure it uses the same Team/Bundle Identifier prefix as your main app
4. Set **Deployment Target** to iOS 16.1

## Step 5: Update Info.plist (Widget Extension)

Add to `LiveActivityWidget/Info.plist`:

```xml
<key>NSSupportsLiveActivities</key>
<true/>
```

## Step 6: Update Main App Info.plist

Add to `debut/Info.plist`:

```xml
<key>NSSupportsLiveActivities</key>
<true/>
```

## Step 7: Import ActivityKit

Ensure your main app files import ActivityKit:

```swift
import ActivityKit
```

The files are already set up:
- ✅ `LiveActivityAttributes.swift` - Data model
- ✅ `LiveActivityManager.swift` - Manager class
- ✅ `MainAppView.swift` - Integration (already updated)

## Step 8: Request Live Activities Permission

Add this to your app initialization (e.g., in `debutApp.swift`):

```swift
import ActivityKit

@main
struct debutApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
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
}
```

## Step 9: Test Live Activities

1. Build and run on a physical device (iOS 16.1+)
   - Live Activities don't work in Simulator reliably
2. Start a trade - Live Activity should appear on lock screen
3. Lock your device - You should see the trade banner
4. On iPhone 14 Pro+: Swipe up on Dynamic Island to see expanded view

## Step 10: Remote Updates (Optional)

To enable remote updates via push notifications:

1. In `LiveActivityManager.swift`, implement `sendPushTokenToBackend()`:
   ```swift
   private func sendPushTokenToBackend(tradeId: String, token: String) async {
       // Send token to your backend API
       // Backend can then push updates using APNs
   }
   ```

2. Configure your backend to send ActivityKit push notifications:
   - Use the push token received from the Live Activity
   - Send updates via APNs with ActivityKit payload format
   - See Apple's documentation for ActivityKit push format

## How It Works

1. **Trade Starts**: `LiveActivityManager.startLiveActivity()` is called
   - Creates Live Activity with initial state
   - Shows on lock screen and Dynamic Island

2. **Trade Updates**: `LiveActivityManager.updateLiveActivity()` is called every 200ms
   - Updates PNL, price, elapsed time
   - UI automatically refreshes

3. **Trade Ends**: `LiveActivityManager.endLiveActivity()` is called
   - Shows final PNL for 2 seconds
   - Dismisses Live Activity

## Troubleshooting

### Live Activity doesn't appear
- ✅ Ensure iOS 16.1+ on physical device
- ✅ Check Live Activities are enabled in Settings → Face ID & Passcode → Allow Access When Locked → Live Activities
- ✅ Verify widget extension is properly signed
- ✅ Check console for ActivityKit errors

### Widget Extension build errors
- ✅ Ensure `LiveActivityAttributes.swift` is included in both app and widget targets
- ✅ Check imports: `import ActivityKit` and `import WidgetKit`
- ✅ Verify deployment target is iOS 16.1+

### Updates not showing
- ✅ Check `updateLiveActivity()` is being called regularly
- ✅ Verify state updates are on main thread
- ✅ Check for ActivityKit errors in console

## Files Created

- `debut/LiveActivityAttributes.swift` - Activity data model
- `debut/LiveActivityManager.swift` - Manager for starting/updating/ending
- `LiveActivityWidget/TradeLiveActivityWidget.swift` - UI for lock screen & Dynamic Island
- `LiveActivityWidget/LiveActivityWidgetBundle.swift` - Widget bundle entry point

## Next Steps

1. Customize the UI in `TradeLiveActivityWidget.swift` to match your app design
2. Add remote push updates for when app is closed
3. Test on various iPhone models (especially Dynamic Island on iPhone 14 Pro+)
4. Consider adding haptic feedback when PNL changes significantly
