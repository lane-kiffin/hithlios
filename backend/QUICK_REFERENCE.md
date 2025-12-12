# Quick Reference: Push Notifications Setup

## Railway Environment Variables

Add these in Railway Dashboard → Your Service → Variables:

```
SUPABASE_URL=https://jcbzidypktjfagrdqooj.supabase.co
SUPABASE_SERVICE_KEY=your-service-role-key-here
APNS_KEY_ID=ABC123XYZ
APNS_TEAM_ID=DEF456UVW
APNS_BUNDLE_ID=com.hitone.debut
NODE_ENV=production
```

**For APNs Key, choose ONE method:**

**Method 1: Base64 (Recommended)**
```
APNS_KEY_BASE64=<paste-base64-encoded-p8-file>
```

**Method 2: File Path**
```
APNS_KEY_PATH=/app/AuthKey.p8
```
(Then upload `AuthKey.p8` file to Railway)

---

## Apple Developer Setup Checklist

- [ ] Created APNs Key in Apple Developer Portal
- [ ] Downloaded `.p8` file (only downloadable once!)
- [ ] Copied Key ID
- [ ] Copied Team ID
- [ ] Noted Bundle ID from Xcode

---

## Xcode Setup Checklist

- [ ] Added "Push Notifications" capability
- [ ] Added "Background Modes" → "Remote notifications"
- [ ] Added notification permission request code
- [ ] Added device token registration code
- [ ] Updated app to send trades to `active_trades` table

---

## Supabase Setup Checklist

- [ ] Ran SQL migration to create `active_trades` table
- [ ] Copied Service Role Key (NOT anon key!)
- [ ] Verified RLS policies are set correctly

---

## Testing

1. Deploy backend to Railway
2. Open a trade in iOS app
3. Close the app
4. Wait for price milestone
5. Check for push notification!

---

## Common Issues

**"Invalid device token"**
→ Check APNs environment (sandbox vs production)
→ Verify device token format

**"No notifications"**
→ Check Railway logs
→ Verify device token saved correctly
→ Check APNs key is correct

**"Service not connecting"**
→ Check Railway logs
→ Verify environment variables
→ Check Supabase connection
