# Complete APNs Setup Guide for HitOne

## Part 1: Apple Developer Portal - APNs Authentication Key

### Step 1: Create APNs Authentication Key

1. Go to [Apple Developer Portal - Keys](https://developer.apple.com/account/resources/authkeys/list)
2. Click the **"+"** button (top left) to create a new key
3. **Key Name**: Enter `HitOne Push Notifications`
4. **Enable Services**: Check ✅ **"Apple Push Notifications service (APNs)"**
5. Click **"Continue"** → **"Register"**
6. **IMPORTANT**: Download the `.p8` file immediately (you can only download it once!)
   - File will be named: `AuthKey_XXXXXXXXXX.p8` (where X is your Key ID)
7. **Copy the Key ID** shown on the page (e.g., `ABC123XYZ`)
8. **Save the `.p8` file** somewhere safe - you'll need it for Railway

### Step 2: Get Your Team ID

1. In Apple Developer Portal, go to **Membership** section (left sidebar)
2. Find your **Team ID** (e.g., `HU8F8FVF9G` - looks like this)
3. Copy it - you'll need this for Railway

### Step 3: Verify Your Bundle ID

Your Bundle ID is: **`one.hit.debut`**

Make sure this matches in:
- Xcode → Project → Signing & Capabilities → Bundle Identifier
- Apple Developer Portal → Identifiers → Your App ID

---

## Part 2: Xcode Setup - Signing & Capabilities

### Step 1: Enable Push Notifications Capability

1. Open your project in **Xcode**
2. Click on your **project** (top of left sidebar - "debut")
3. Select your **app target** ("debut" under TARGETS)
4. Click **"Signing & Capabilities"** tab
5. Click **"+ Capability"** button (top left)
6. Search for **"Push Notifications"**
7. Click to add it
8. ✅ Xcode will automatically configure it (you should see "Push Notifications" added)

### Step 2: Add Background Modes (Recommended)

1. Still in **"Signing & Capabilities"** tab
2. Click **"+ Capability"** again
3. Search for **"Background Modes"**
4. Click to add it
5. Check ✅ **"Remote notifications"** checkbox

### Step 3: Verify Signing

Make sure:
- ✅ **Automatically manage signing** is checked
- ✅ **Team** is selected (your Apple Developer team)
- ✅ **Bundle Identifier** is `one.hit.debut`

---

## Part 3: Railway Environment Variables

After you get the APNs key, add these to Railway:

1. Convert your `.p8` file to base64:
   ```bash
   base64 -i AuthKey_XXXXXXXXXX.p8
   ```
   (Copy the entire output)

2. In Railway Dashboard → Your Service → Variables, add:

```
SUPABASE_URL=https://jcbzidypktjfagrdqooj.supabase.co
SUPABASE_SERVICE_KEY=<your-service-role-key>
APNS_KEY_ID=<the-key-id-from-step-1>
APNS_TEAM_ID=HU8F8FVF9G
APNS_BUNDLE_ID=one.hit.debut
APNS_KEY_BASE64=<paste-base64-string-from-above>
NODE_ENV=production
```

---

## Part 4: iOS Code Setup

The code files have been created. See `NotificationManager.swift` and updated `debutApp.swift`.

---

## Quick Checklist

- [ ] Created APNs Authentication Key in Apple Developer Portal
- [ ] Downloaded `.p8` file
- [ ] Copied Key ID
- [ ] Copied Team ID
- [ ] Added "Push Notifications" capability in Xcode
- [ ] Added "Background Modes" → "Remote notifications" in Xcode
- [ ] Added environment variables to Railway
- [ ] Converted `.p8` to base64 and added to Railway
- [ ] Added iOS notification code (see next steps)

---

## Troubleshooting

**"Invalid Key ID"**
→ Make sure you copied the Key ID correctly (not the Team ID)

**"Invalid Team ID"**
→ Get it from Membership section, not from the key page

**"Bundle ID mismatch"**
→ Make sure `APNS_BUNDLE_ID` in Railway matches your Xcode Bundle Identifier exactly
