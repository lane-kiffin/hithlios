# Backend API Review - New Endpoints

## Overview
This document reviews the new backend endpoints documented in `FRONTEND.md` and provides implementation guidance for connecting them to the iOS frontend.

## New Endpoints Added

### 1. POST /api/user/trade/position/:positionId/add

**Purpose:** Add collateral to an existing position (Double functionality)

**Request:**
```json
{
  "collateral": 50.00
}
```

**Response:**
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

**Key Behaviors:**
- Uses **same leverage** as original position
- Calculates **weighted average entry price**
- **Recalculates stop loss** based on new average entry
- Minimum notional: $100 per add

**Implementation Notes:**
- Entry price should be calculated as weighted average: `(oldEntryPrice * oldSize + newEntryPrice * newSize) / totalSize`
- Stop loss should be recalculated based on new average entry price
- Position size increases proportionally
- Collateral increases by the amount added

---

### 2. POST /api/user/trade/position/:positionId/sell-half

**Purpose:** Sell exactly 50% of a position (50% button functionality)

**Request:** None (always exactly 50%)

**Response:**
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

**Key Behaviors:**
- Closes exactly 50% (rounded to min order quantity)
- **Entry price stays the same** (no averaging on partial close)
- **Stop loss stays the same**
- Proportional collateral + realized PnL released to available balance immediately
- Position too small? Use full close instead

**Error Response:**
```json
{
  "error": "Position too small to sell half. Minimum order: 0.01"
}
```

**Implementation Notes:**
- Entry price should NOT change (unlike add functionality)
- Stop loss should NOT change
- Size should be exactly 50% (rounded to minimum order size)
- Realized PnL should be calculated based on current price vs entry price for the closed portion
- Released collateral = original collateral * 0.5
- Remaining position should have 50% of original size and collateral

---

## Frontend Integration Status

### ✅ Completed
- Swift API methods added to `BackendAPIManager.swift`:
  - `addToPosition(positionId:collateral:)`
  - `sellHalf(positionId:)`
- Response models created:
  - `AddToPositionResponse`
  - `SellHalfResponse`
  - `ClosedPortion`

### ⚠️ Pending
- Frontend UI (`MainAppView.swift`) currently only uses mock mode for these features
- Need to update `MainAppView.swift` to call backend endpoints when not in mock mode
- Backend server implementation (if not already deployed)

---

## Additional Changes in FRONTEND.md

### Updated SPIN Endpoint Behavior
- **Single position constraint:** Users can only have ONE open position at a time
- SPIN will fail if user already has an open position
- Error message: `"You already have an open position. Close it or add to it instead."`

### Position Lifecycle Flow
```
SPIN (open) → Add to Position* → Sell 50%* → Close
                    ↑__________________|
                    (can repeat)
```

---

## Backend Implementation Checklist

If implementing these endpoints from scratch:

- [ ] **Add to Position Endpoint**
  - [ ] Validate position exists and belongs to user
  - [ ] Validate sufficient balance for collateral
  - [ ] Calculate new size based on added collateral and leverage
  - [ ] Calculate weighted average entry price
  - [ ] Recalculate stop loss based on new entry price
  - [ ] Update position in database
  - [ ] Update user balance (lock new collateral)
  - [ ] Return updated position with new values

- [ ] **Sell Half Endpoint**
  - [ ] Validate position exists and belongs to user
  - [ ] Validate position is large enough to sell half (minimum order size)
  - [ ] Calculate 50% of position size (rounded to min order size)
  - [ ] Get current market price
  - [ ] Calculate realized PnL for closed portion
  - [ ] Release 50% of collateral + realized PnL to available balance
  - [ ] Update position size and collateral (keep entry price and stop loss unchanged)
  - [ ] Create trade history record for closed portion
  - [ ] Return closed portion details and remaining position

- [ ] **SPIN Endpoint Updates**
  - [ ] Check if user already has an open position
  - [ ] Return error if position exists: "You already have an open position. Close it or add to it instead."

- [ ] **Database Schema**
  - [ ] Ensure positions table supports partial closes
  - [ ] Ensure trade history table can track partial closes
  - [ ] Ensure balance calculations handle partial position closes correctly

---

## Testing Recommendations

1. **Add to Position:**
   - Test with various collateral amounts
   - Verify weighted average entry price calculation
   - Verify stop loss recalculation
   - Test with insufficient balance
   - Test with invalid position ID

2. **Sell Half:**
   - Test with positions of various sizes
   - Verify entry price and stop loss remain unchanged
   - Verify realized PnL calculation
   - Verify balance updates correctly
   - Test with position too small to sell half
   - Test multiple sell-half operations on same position

3. **Integration:**
   - Test full flow: SPIN → Add → Sell Half → Close
   - Test SPIN fails when position already exists
   - Verify WebSocket updates position data correctly

---

## Notes

- The push notification service (`backend/index.js`) monitors active trades but doesn't need changes for these endpoints
- These endpoints modify existing positions rather than creating new ones
- Both endpoints should update the position's `unrealizedPnl` and `pnlPercent` based on current market price
- Consider rate limiting these endpoints to prevent abuse

