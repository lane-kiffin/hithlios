# Redundant/Unused Code Analysis

## Summary
This document lists all redundant and unused code found in the codebase that can potentially be removed.

---

## 🗑️ COMPLETE FILES TO REMOVE

### 1. **StatsView.swift** - Entire file unused
- **Location**: `debut/StatsView.swift`
- **Reason**: Not referenced anywhere in the app (only has its own preview)
- **Size**: ~534 lines
- **Risk**: Low - completely unused

---

## 🔧 UNUSED METHODS/FUNCTIONS

### 2. **SupabaseManager.swift** - Unused methods

#### `recordTrade()` - Lines 210-291
- **Reason**: Backend handles all trade recording via API. This method is never called.
- **Risk**: Low - backend is the source of truth for trades

#### `fetchTradeHistory()` - Lines 295-312
- **Reason**: Only `fetchTradeRecaps()` is used. This method fetches from `trades` table which isn't used.
- **Risk**: Low - `fetchTradeRecaps()` is the actual method being used

#### `applyReferralCode()` - Lines 396-427
- **Reason**: Not called anywhere in the codebase
- **Risk**: Low - feature not implemented

#### `updateBalance()` - Lines 191-204
- **Reason**: Backend handles all balance updates. This method is never called.
- **Risk**: Low - backend manages balance

#### `updateProfileImage()` - Lines 176-187
- **Reason**: ProfileView has its own stub implementation that doesn't call this
- **Risk**: Low - not used

#### `uploadProfileImage()` - Lines 371-390
- **Reason**: ProfileView has its own stub that doesn't call this method
- **Risk**: Low - not used

#### `saveTradeRecap()` - Lines 479-563
- **Reason**: Not directly called anywhere. TradeRecapView might save recaps differently or not at all.
- **Risk**: Medium - verify TradeRecapView doesn't need this before removing

---

### 3. **PrivyManager.swift** - Unused OAuth methods

#### `handleNetworkRestored()` - Lines 127-130
- **Reason**: Not called anywhere
- **Risk**: Low - Privy SDK handles this automatically

#### `loginWithDiscord()` - Lines 345-398
- **Reason**: Not used in LoginView (only Google and Email are used)
- **Risk**: Low - Discord login not implemented in UI

#### `loginWithTwitter()` - Lines 276-342
- **Reason**: Not used in LoginView (only Google and Email are used)
- **Risk**: Low - Twitter login not implemented in UI

---

### 4. **DepositWithdrawView.swift** - Stub implementation

#### `processTransaction()` - Lines 312-324
- **Reason**: Just simulates a transaction with a 2-second delay. Doesn't actually process anything.
- **Risk**: Medium - This is a placeholder. Either implement real functionality or remove the view entirely if not needed.

---

## 🐛 BUGS / INCOMPLETE CODE

### 5. **MainAppView.swift** - Empty fullScreenCover
- **Line 128-130**: Empty `fullScreenCover` for leaderboard
  ```swift
  .fullScreenCover(isPresented: $showLeaderboard) {
      // Empty - should be LeaderboardView()
  }
  ```
- **Fix**: Should be `LeaderboardView()` (line 129 shows it's missing)
- **Risk**: High - This is a bug that needs fixing

---

## 📝 COMMENTED CODE / DEAD CODE

### 6. **BackendAPIManager.swift**
- **Line 14**: Commented production URL
  ```swift
  // private let baseURL = "https://1000x-production-b76c.up.railway.app"  // Production Railway
  ```
- **Risk**: Low - Keep for reference or remove if not needed

### 7. **PriceFeedManager.swift**
- **Line 26**: Commented production WebSocket URL
  ```swift
  // private let backendWsURL = "wss://1000x-production-b76c.up.railway.app"  // Production Railway
  ```
- **Risk**: Low - Keep for reference or remove if not needed

### 8. **ParticleEffectView.swift**
- **Line 154**: Comment about duplicate definition
  ```swift
  // Note: ConfettiParticle is already defined in TradingChart.swift
  ```
- **Risk**: Low - Just a note, but verify if ParticleEffectView is actually used

---

## 🔍 POTENTIALLY UNUSED MODELS/STRUCTS

### 9. **BackendAPIManager.swift** - Response models

#### `SpinTrade` and `SpinTradeData` - Lines 359-380
- **Reason**: Legacy format. Backend now returns `PositionResponse` in `SpinResponse.position`
- **Risk**: Medium - Check if any code still uses `trade` property in `SpinResponse`

#### `CloseData` - Lines 417-420
- **Reason**: `CloseResponse` has `closedPosition` property. `data` property might be legacy.
- **Risk**: Low - Verify `CloseResponse.data` is never used

#### `SpinAttempted` - Lines 401-405
- **Reason**: Part of `SpinResponse` but might not be used
- **Risk**: Low - Check if `SpinResponse.attempted` is ever accessed

---

## 📦 UNUSED IMPORTS

### 10. Check for unused imports in:
- **debutApp.swift**: Verify all imports are used
- **MainAppView.swift**: Large file, check for unused imports
- **TradeRecapView.swift**: Check Photos, AVFoundation, CoreVideo usage

---

## 🎯 RECOMMENDATIONS BY PRIORITY

### **HIGH PRIORITY** (Fix bugs)
1. Fix empty `fullScreenCover` in MainAppView.swift line 128-130
2. Verify `saveTradeRecap()` is not needed by TradeRecapView

### **MEDIUM PRIORITY** (Clean up)
3. Remove `StatsView.swift` (entire file)
4. Remove unused SupabaseManager methods:
   - `recordTrade()`
   - `fetchTradeHistory()`
   - `applyReferralCode()`
   - `updateBalance()`
   - `updateProfileImage()`
   - `uploadProfileImage()`
5. Remove unused PrivyManager methods:
   - `handleNetworkRestored()`
   - `loginWithDiscord()`
   - `loginWithTwitter()`
6. Either implement `processTransaction()` properly or remove DepositWithdrawView if not needed

### **LOW PRIORITY** (Nice to have)
7. Clean up commented production URLs (or keep for reference)
8. Verify and remove unused response models if confirmed unused
9. Check for unused imports across files

---

## 📊 ESTIMATED CODE REDUCTION

- **Complete files**: ~534 lines (StatsView.swift)
- **Unused methods**: ~400-500 lines
- **Total potential reduction**: ~900-1000 lines

---

## ⚠️ NOTES

- Before removing `saveTradeRecap()`, verify TradeRecapView doesn't need it
- Before removing DepositWithdrawView, confirm if deposit/withdraw functionality is needed
- Some commented code might be kept for reference (production URLs)
- Test thoroughly after removing any code to ensure nothing breaks

