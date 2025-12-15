# Backend Changes Review Summary

## Overview
This document summarizes all changes documented in `FRONTEND.md` and the corresponding frontend integration updates.

---

## ✅ New Endpoints Added

### 1. POST /api/user/trade/position/:positionId/add
**Purpose:** Add collateral to an existing position (Double functionality)

**Key Features:**
- Uses same leverage as original position
- Calculates weighted average entry price
- Recalculates stop loss based on new average entry
- Minimum notional: $100 per add

**Frontend Integration:**
- ✅ Swift method added: `addToPosition(positionId:collateral:)`
- ✅ Response model: `AddToPositionResponse`
- ⚠️ UI integration pending (currently mock mode only)

---

### 2. POST /api/user/trade/position/:positionId/sell-half
**Purpose:** Sell exactly 50% of a position (50% button functionality)

**Key Features:**
- Closes exactly 50% (rounded to min order quantity)
- Entry price stays the same (no averaging)
- Stop loss stays the same
- Proportional collateral + realized PnL released immediately
- Returns error if position too small

**Frontend Integration:**
- ✅ Swift method added: `sellHalf(positionId:)`
- ✅ Response models: `SellHalfResponse`, `ClosedPortion`
- ⚠️ UI integration pending (currently mock mode only)

---

## 🔄 Updated Endpoint Behavior

### POST /api/user/trade/random (SPIN)
**New Constraint:**
- Users can only have **ONE open position** at a time
- SPIN will fail if user already has an open position
- Error message: `"You already have an open position. Close it or add to it instead."`

**Rationale:** This enforces the position lifecycle flow where users must manage their single position through add/sell-half/close operations.

---

## 📋 Position Lifecycle Flow

```
SPIN (open) → Add to Position* → Sell 50%* → Close
                    ↑__________________|
                    (can repeat)
```

**Notes:**
- * = Optional steps
- Can add multiple times to same position
- Can sell half multiple times (if position remains large enough)
- Must close position before opening a new one via SPIN

---

## 🔧 Frontend Code Changes

### BackendAPIManager.swift
**Added Methods:**
1. `addToPosition(positionId:collateral:)` - Calls `/api/user/trade/position/:positionId/add`
2. `sellHalf(positionId:)` - Calls `/api/user/trade/position/:positionId/sell-half`

**Added Response Models:**
1. `AddToPositionResponse` - Response from add endpoint
2. `SellHalfResponse` - Response from sell-half endpoint
3. `ClosedPortion` - Details of the closed portion from sell-half

**Updated Models:**
- `PositionResponse` - Added `unrealizedPnl` and `pnlPercent` fields to match API

---

## ⚠️ Pending Integration Work

### MainAppView.swift
The UI currently has mock implementations for:
- Double button (add to position)
- 50% button (sell half)

**Next Steps:**
1. Update `doublePosition()` method to call `backend.addToPosition()` when not in mock mode
2. Update `sellHalf()` method to call `backend.sellHalf()` when not in mock mode
3. Handle response data to update UI state
4. Update balance and position tracking based on backend responses

**Current State:**
- Mock mode: ✅ Fully functional
- Backend mode: ⚠️ Needs implementation

---

## 📊 API Response Examples

### Add to Position Response
```json
{
  "success": true,
  "message": "Added 0.02 ETH @ $2550.00 to position",
  "onChainConfirmed": true,
  "position": {
    "positionId": "uuid",
    "market": "ETH",
    "side": "LONG",
    "size": 0.06,
    "leverage": 50,
    "entryPrice": 2516.67,
    "notional": 3000.00,
    "collateral": 150.00,
    "stopLossPrice": 2466.27,
    "liquidationPrice": 2465.00,
    "unrealizedPnl": 2.00,
    "pnlPercent": 1.33
  }
}
```

### Sell Half Response
```json
{
  "success": true,
  "message": "Sold 0.03 ETH @ $2600.00 (PnL: $2.50)",
  "onChainConfirmed": true,
  "closedPortion": {
    "size": 0.03,
    "closePrice": 2600.00,
    "realizedPnl": 2.50,
    "releasedCollateral": 75.00
  },
  "remainingPosition": {
    "positionId": "uuid",
    "market": "ETH",
    "side": "LONG",
    "size": 0.03,
    "leverage": 50,
    "entryPrice": 2516.67,
    "notional": 1500.00,
    "collateral": 75.00,
    "stopLossPrice": 2466.27,
    "liquidationPrice": 2465.00,
    "unrealizedPnl": 2.50,
    "pnlPercent": 3.33
  }
}
```

---

## 🎯 Key Implementation Differences

### Add to Position vs Sell Half

| Feature | Add to Position | Sell Half |
|---------|----------------|-----------|
| Entry Price | Weighted average | Stays same |
| Stop Loss | Recalculated | Stays same |
| Position Size | Increases | Decreases by 50% |
| Collateral | Increases | Decreases by 50% |
| Balance Impact | Locks collateral | Releases collateral + PnL |

---

## 📝 Backend Implementation Notes

See `backend/BACKEND_REVIEW.md` for detailed implementation checklist and testing recommendations.

**Critical Points:**
1. Add endpoint must calculate weighted average entry price correctly
2. Sell half endpoint must preserve entry price and stop loss
3. Both endpoints should update `unrealizedPnl` and `pnlPercent` based on current market price
4. SPIN endpoint must check for existing positions before allowing new ones

---

## ✅ Completed Tasks

- [x] Reviewed FRONTEND.md changes
- [x] Added Swift API methods to BackendAPIManager
- [x] Created response models for new endpoints
- [x] Updated PositionResponse to include unrealizedPnl and pnlPercent
- [x] Created backend review document
- [x] Created summary document

## ⏳ Remaining Tasks

- [ ] Update MainAppView to use backend endpoints (currently mock only)
- [ ] Test backend endpoints (if backend is implemented)
- [ ] Handle error cases in UI (position too small, insufficient balance, etc.)
- [ ] Update balance calculations based on backend responses

---

## 🔗 Related Files

- `FRONTEND.md` - API documentation
- `backend/BACKEND_REVIEW.md` - Backend implementation guide
- `debut/BackendAPIManager.swift` - Frontend API client
- `debut/MainAppView.swift` - UI implementation (needs updates)

