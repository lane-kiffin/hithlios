# Frontend Integration Guide

API documentation for integrating with Hit One Server - a perpetual futures trading platform.

---

## Authentication (Privy)

### Flow
1. User connects wallet via Privy UI
2. Privy handles wallet signature
3. Get auth token: `await privy.getAccessToken()`
4. Include in all `/api/user/*` requests:
   ```
   Authorization: Bearer <token>
   ```

### First Request Creates Account
- Calling any authenticated endpoint auto-creates the user
- New users get **$2000 virtual balance** (testnet)
- User ID derived from wallet address

---

## API Base URL

```
Development: http://localhost:3001
Production:  https://your-domain.com
```

---

## Public Endpoints (No Auth Required)

### GET /api/prices

Returns current market prices.

```json
{
  "prices": {
    "ETH": 2500.50,
    "BTC": 45000.25,
    "SOL": 150.75
  },
  "timestamp": 1702345600000
}
```

### GET /api/markets

Returns available trading markets.

```json
{
  "markets": ["ETH", "BTC", "SOL", "DOGE"]
}
```

### GET /api/leaderboard

Returns trader rankings by realized PnL.

**Query Parameters:**
- `limit` (optional, default: 50, max: 100)
- `offset` (optional, default: 0)

```json
{
  "success": true,
  "leaderboard": [
    {
      "rank": 1,
      "username": "trader_pro",
      "walletAddress": "0x1234...5678",
      "realizedPnl": 5250.75,
      "totalTrades": 42,
      "totalVolume": 125000.00
    }
  ],
  "pagination": {
    "limit": 50,
    "offset": 0,
    "total": 187,
    "hasMore": true
  }
}
```

---

## Authenticated Endpoints

**All require:** `Authorization: Bearer <privy_token>`

### GET /api/user/profile

Get user profile, balance, and stats.

```json
{
  "success": true,
  "user": {
    "userId": "uuid",
    "walletAddress": "0x...",
    "username": "trader_name",
    "createdAt": 1702345600000,
    "isNewUser": false
  },
  "balance": {
    "total": 2500.00,
    "available": 1200.00,
    "locked": 1000.00,
    "unrealizedPnl": 150.00,
    "realizedPnl": 100.00
  },
  "stats": {
    "openPositions": 1,
    "totalTrades": 5,
    "totalVolume": 15000.00
  }
}
```

### PATCH /api/user/profile

Update username.

**Request:**
```json
{ "username": "new_name" }
```

**Response:** Updated profile object (same as GET)

### GET /api/user/balance

Get balance only.

```json
{
  "balance": {
    "total": 2500.00,
    "available": 1200.00,
    "locked": 1000.00,
    "unrealizedPnl": 150.00,
    "realizedPnl": 100.00,
    "biggestWin": 250.00,
    "biggestWinCollateral": 100.00
  },
  "walletAddress": "0x..."
}
```

**Biggest Win Fields:**
- `biggestWin` - Dollar amount of the largest single-position profit
- `biggestWinCollateral` - Collateral used for that trade (for calculating % return in UI: `biggestWin / biggestWinCollateral * 100`)

### GET /api/user/history

Get trade history (closed positions).

**Query Parameters:**
- `offset` (optional, default: 0) - Pagination offset
- `limit` (optional, default: 20, max: 100) - Number of trades to return

```json
{
  "trades": [
    {
      "positionId": "uuid",
      "userId": "uuid",
      "market": "ETH",
      "side": "LONG",
      "size": 0.5,
      "leverage": 20,
      "entryPrice": 2000.00,
      "notional": 1000.00,
      "collateral": 50.00,
      "stopLossPrice": 1950.00,
      "liquidationPrice": 1900.00,
      "unrealizedPnl": 0,
      "status": "CLOSED",
      "openedAt": 1702345600000,
      "closedAt": 1702346500000,
      "closePrice": 2100.00,
      "realizedPnl": 25.00,
      "lastUpdatedAt": 1702346500000
    }
  ],
  "total": 45,
  "offset": 0,
  "limit": 20
}
```

**Notes:**
- Returns trades in reverse chronological order (newest first)
- Includes full position details for each closed trade
- `realizedPnl` is the profit/loss for that specific trade
- Partial closes are stored as separate history entries

### GET /api/user/positions

Get all open positions with live PnL.

```json
{
  "positions": [
    {
      "positionId": "uuid",
      "market": "ETH",
      "side": "LONG",
      "size": 0.5,
      "leverage": 10,
      "entryPrice": 2500.00,
      "currentPrice": 2600.00,
      "notional": 1300.00,
      "collateral": 130.00,
      "stopLossPrice": 2375.00,
      "liquidationPrice": 2325.00,
      "unrealizedPnl": 50.00,
      "pnlPercent": 38.46,
      "openedAt": 1702345600000
    }
  ],
  "count": 1
}
```

---

## Trading Endpoints

### POST /api/user/trade/random (SPIN)

Open a random position - randomly picks market, side, and leverage.

**Important:** Users can only have ONE open position at a time. SPIN will fail if you already have an open position.

**Request:**
```json
{ "collateral": 100.00 }
```

**Response:**
```json
{
  "success": true,
  "message": "Spun LONG 0.04 ETH @ $2500.00 with 50x leverage!",
  "onChainConfirmed": true,
  "position": {
    "positionId": "uuid",
    "market": "ETH",
    "side": "LONG",
    "size": 0.04,
    "leverage": 50,
    "entryPrice": 2500.00,
    "notional": 2000.00,
    "collateral": 100.00,
    "stopLossPrice": 2451.25,
    "liquidationPrice": 2450.00
  }
}
```

**Validation Rules:**
- Minimum collateral: $2 (for $100 notional at 50x)
- Leverage range: 10-50x (random)
- **Single position constraint:** Cannot SPIN if you already have an open position

**Error (already has position):**
```json
{ "error": "You already have an open position. Close it or add to it instead." }
```

---

### POST /api/user/trade/position/:positionId/add

Add collateral to an existing position. Uses the same leverage as the original position.

**Request:**
```json
{ "collateral": 50.00 }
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

---

### POST /api/user/trade/position/:positionId/sell-half

Sell 50% of a position. Entry price and stop loss stay the same for the remaining position.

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

**Error (position too small):**
```json
{ "error": "Position too small to sell half. Minimum order: 0.01" }
```

### POST /api/user/close

Close a specific position.

**Request:**
```json
{ "positionId": "uuid" }
```

**Response:**
```json
{
  "success": true,
  "message": "Position closed: LONG 0.5 ETH",
  "onChainConfirmed": true,
  "closedPosition": {
    "positionId": "uuid",
    "market": "ETH",
    "side": "LONG",
    "size": 0.5,
    "entryPrice": 2500.00,
    "closePrice": 2600.00,
    "realizedPnl": 50.00,
    "status": "CLOSED"
  }
}
```

### POST /api/user/close/market

Close all positions for a specific market.

**Request:**
```json
{ "market": "ETH" }
```

**Response:**
```json
{
  "success": true,
  "message": "Closed 2 position(s) for ETH",
  "closedPositions": [
    {
      "positionId": "uuid",
      "side": "LONG",
      "size": 0.5,
      "entryPrice": 2500.00,
      "closePrice": 2600.00,
      "realizedPnl": 50.00
    }
  ]
}
```

---

## WebSocket (Real-time Prices)

### Connection

```javascript
const ws = new WebSocket('ws://localhost:3001');
```

### Message Types

**Price Updates (every 1 second):**
```json
{
  "type": "prices",
  "data": {
    "ETH": 2500.50,
    "BTC": 45000.25
  },
  "timestamp": 1702345600000
}
```

**Position Closed Events:**
```json
{
  "type": "position_closed",
  "data": {
    "positionId": "uuid",
    "userId": "uuid",
    "market": "ETH",
    "side": "LONG",
    "realizedPnl": 50.00,
    "reason": "STOP_LOSS"
  }
}
```

**Keep-alive:**
```javascript
// Send ping
ws.send(JSON.stringify({ type: 'ping' }));

// Server responds with pong
{ "type": "pong" }
```

---

## Error Handling

### HTTP Status Codes

| Code | Meaning |
|------|---------|
| 200 | Success |
| 400 | Validation error, insufficient balance, trade failed |
| 401 | Missing/invalid auth token |
| 403 | Not authorized (e.g., position belongs to another user) |
| 404 | Resource not found |

### Error Response Format

```json
{
  "error": "Insufficient balance. Required: $500, Available: $200"
}
```

---

## Integration Example

```javascript
// 1. Get auth token from Privy
const token = await privy.getAccessToken();

const headers = {
  'Authorization': `Bearer ${token}`,
  'Content-Type': 'application/json'
};

// 2. Make authenticated request
const profile = await fetch('http://localhost:3001/api/user/profile', {
  headers
}).then(r => r.json());

// 3. Connect WebSocket for real-time prices
const ws = new WebSocket('ws://localhost:3001');
ws.onmessage = (event) => {
  const msg = JSON.parse(event.data);
  if (msg.type === 'prices') {
    updatePriceDisplay(msg.data);
  }
  if (msg.type === 'position_closed') {
    handlePositionClosed(msg.data);
  }
};

// 4. SPIN to open a random position
const spin = await fetch('http://localhost:3001/api/user/trade/random', {
  method: 'POST',
  headers,
  body: JSON.stringify({ collateral: 100 })
}).then(r => r.json());

const positionId = spin.position.positionId;

// 5. Add more collateral to the position
const add = await fetch(`http://localhost:3001/api/user/trade/position/${positionId}/add`, {
  method: 'POST',
  headers,
  body: JSON.stringify({ collateral: 50 })
}).then(r => r.json());

// 6. Sell half of the position
const sellHalf = await fetch(`http://localhost:3001/api/user/trade/position/${positionId}/sell-half`, {
  method: 'POST',
  headers
}).then(r => r.json());

console.log('Realized PnL:', sellHalf.closedPortion.realizedPnl);
console.log('Remaining size:', sellHalf.remainingPosition.size);

// 7. Close the remaining position
const close = await fetch('http://localhost:3001/api/user/close', {
  method: 'POST',
  headers,
  body: JSON.stringify({ positionId })
}).then(r => r.json());
```

---

## Key Constants

| Constant | Value |
|----------|-------|
| Max Leverage | 50x |
| Initial Balance | $2000 (testnet) |
| Min SPIN Collateral | $2 |
| Min Notional | $100 |
| Max Open Positions | 1 per user |
| Price Update Interval | 1 second |
| Stop Loss Tolerance | 5% before liquidation |

---

## Typical User Flow

1. **Connect Wallet** - Privy handles authentication
2. **Load Profile** - `GET /api/user/profile` (auto-creates if new)
3. **Connect WebSocket** - Real-time price updates
4. **SPIN** - `POST /api/user/trade/random` to open random position
5. **Monitor Position** - `GET /api/user/positions` + WebSocket prices
6. **Add to Position** (optional) - `POST /api/user/trade/position/:id/add`
7. **Sell Half** (optional) - `POST /api/user/trade/position/:id/sell-half`
8. **Close Position** - `POST /api/user/close`
9. **View Trade History** - `GET /api/user/history`
10. **View Leaderboard** - `GET /api/leaderboard`

### Position Lifecycle

```
SPIN (open) → Add to Position* → Sell 50%* → Close
                    ↑__________________|
                    (can repeat)

* Optional steps
```
