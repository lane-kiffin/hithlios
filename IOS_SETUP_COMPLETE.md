# ✅ iOS Push Notifications Setup - Complete!

## What's Been Added

### 1. **NotificationManager.swift** ✅
- Handles notification permissions
- Gets device token
- Stores device token
- Handles notification taps

### 2. **Updated debutApp.swift** ✅
- Added AppDelegate for push notifications
- Requests permissions on app launch
- Registers device token with Apple

### 3. **Updated SupabaseManager.swift** ✅
- Added `createActiveTrade()` function
- Added `closeActiveTrade()` function

### 4. **Updated MainAppView.swift** ✅
- Creates active trade when trade opens
- Closes active trade when trade closes
- Stores trade ID for tracking

---

## Next Steps

### 1. ✅ Xcode - Add Capabilities

1. Open Xcode
2. Select your **project** ("debut")
3. Select **app target** ("debut" under TARGETS)
4. Go to **"Signing & Capabilities"** tab
5. Click **"+ Capability"**
6. Add **"Push Notifications"**
7. Click **"+ Capability"** again
8. Add **"Background Modes"**
9. Check ✅ **"Remote notifications"**

### 2. ✅ Apple Developer Portal - Get APNs Key

1. Go to https://developer.apple.com/account/resources/authkeys/list
2. Click **"+"** to create new key
3. Name: `HitOne Push Notifications`
4. Check ✅ **"Apple Push Notifications service (APNs)"**
5. Click **"Continue"** → **"Register"**
6. **Download `.p8` file** (only downloadable once!)
7. **Copy Key ID** (shown on page)
8. **Get Team ID** from Membership section

### 3. ✅ Railway - Add Environment Variables

Add these to Railway Dashboard → Your Service → Variables:

```
SUPABASE_URL=https://jcbzidypktjfagrdqooj.supabase.co
SUPABASE_SERVICE_KEY=<your-service-role-key>
APNS_KEY_ID=<key-id-from-apple>
APNS_TEAM_ID=HU8F8FVF9G
APNS_BUNDLE_ID=one.hit.debut
APNS_KEY_BASE64=<base64-encoded-p8-file>
NODE_ENV=production
```

**To convert .p8 to base64:**
```bash
base64 -i AuthKey_XXXXXXXXXX.p8
```
(Paste the entire output as `APNS_KEY_BASE64`)

### 4. ✅ Supabase - Run Migration

Run the updated `supabase_setup.sql` in Supabase SQL Editor to create `active_trades` table.

---

## Testing

1. Build and run app on device (push notifications don't work in simulator)
2. Grant notification permissions when prompted
3. Open a trade
4. Close the app
5. Wait for price to hit milestone (50%, 100%, etc.)
6. You should receive a push notification! 🎉

---

## How It Works

1. **App opens** → Requests notification permissions
2. **User grants permission** → Device token registered
3. **User opens trade** → Trade + device token sent to `active_trades` table
4. **Backend monitors** → Railway service watches `active_trades` table
5. **Price hits milestone** → Backend sends push notification via APNs
6. **User receives notification** → Native iOS notification appears!
7. **Trade closes** → Active trade marked as closed in database

---

## Troubleshooting

**No device token?**
→ Make sure you're testing on a real device (not simulator)
→ Check notification permissions are granted

**No notifications received?**
→ Check Railway logs for errors
→ Verify device token is saved correctly
→ Check APNs key is correct in Railway

**"Invalid bundle ID" error?**
→ Make sure `APNS_BUNDLE_ID` in Railway matches Xcode Bundle Identifier exactly (`one.hit.debut`)

---

## Files Modified

- ✅ `debut/NotificationManager.swift` (new)
- ✅ `debut/debutApp.swift` (updated)
- ✅ `debut/SupabaseManager.swift` (updated)
- ✅ `debut/MainAppView.swift` (updated)
- ✅ `supabase_setup.sql` (updated - adds `active_trades` table)

All code is ready! Just complete the Xcode capabilities and Railway setup steps above.
