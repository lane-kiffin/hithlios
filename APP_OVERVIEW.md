# Hit One — App Overview (LLM Context Document)

A concise technical overview for sharing with another LLM. Use this when onboarding or handing off context.

---

## What Is Hit One?

**Hit One** is a mobile-first perpetual futures trading app with a **slot-machine style UX**. Users "spin" to get a random crypto position (asset, leverage, direction) instead of manually configuring trades. The experience is gamified: mystery outcome, pull-to-spin, live PnL chart, milestone celebrations, and trade recaps.

**TL;DR:** Like a slot machine, but your bet goes into a real crypto futures position (ETH, BTC, SOL, etc.) with 10–1000x leverage. Users trade with virtual money; the backend hedges net exposure on-chain.

---

## Tech Stack

| Layer | Tech |
|-------|------|
| **Frontend** | iOS native (Swift/SwiftUI) — project: `debut` |
| **Backend** | Hono + Bun — project: `hitone-server` |
| **Auth** | Privy (wallet-based auth) |
| **Data** | Redis (positions, balances, aggregates) |
| **Exchange** | WCM (World Capital Markets) on Sonic L2 |
| **Real-time** | WebSocket (prices, position-closed events) |
| **Storage** | Supabase (trade recaps, profile images) |

---

## Repositories

- **`debut`** — iOS app (Xcode project). Contains Swift app, web variants, JSX scripts for After Effects.
- **`hitone-server`** — Backend API + WebSocket server. Runs trading logic, stop loss, reconciliation.

---

## Core User Flow

1. **Login** — Privy wallet connect (embedded wallet or external)
2. **Profile** — New users set username; backend creates account with $2000 virtual balance
3. **Main screen** — Slot machine UI: balance, bet amount, pull-to-spin
4. **Spin** — User pulls, picks bet amount → backend `POST /api/user/trade/random` → random market, leverage (10–50x), direction (LONG/SHORT)
5. **Active trade** — Slot reveals asset → leverage → direction. Live chart shows PnL. Actions: Double Down (add collateral), Sell 50%, Close
6. **Close** — Position closes, reveal animation, trade recap saved to Supabase
7. **History / Leaderboard** — Past trades, realized PnL rankings

---

## Key Concepts

### Virtual Money vs Real Hedging

- Users have **virtual balances** ($2000 on signup, testnet).
- Positions are **real** — backend executes on WCM via a master wallet.
- **Aggregate positions** — Sum of all user positions per market (LONG + SHORT held separately, no netting).
- **Reconciliation** — Every ~10s, backend syncs aggregate positions to on-chain.

### One Position at a Time

- Users can only have **one open position** at a time.
- Must close or sell half before spinning again.

### SPIN = Random Position

- `POST /api/user/trade/random` with `{ "collateral": 100 }`
- Backend randomly picks: market (ETH, BTC, SOL, DOGE…), leverage (10–50x), direction (LONG/SHORT)
- Returns position details; frontend shows slot reveal animation

### Demo Mode

- **Geo-restricted users** (e.g. US) get demo mode — simulated trades, no backend execution.
- **Product videos** use hardcoded demo config (fixed outcome for consistency).
- Demo balance persisted in UserDefaults.

---

## Backend Architecture (hitone-server)

### Clean Architecture

```
Routes → Services → Repositories → Redis
           ↓
       Domain Functions (Pure)
```

- **Domain** — Pure math: PnL, stop loss, validation, aggregation
- **Repositories** — Redis access (positions, balances, aggregates)
- **Services** — `positionService`, `priceCache`, `stopLossMonitor`, `reconciliationService`, `tradeExecutor`

### Background Services

1. **Price Cache** — Fetches prices, broadcasts via WebSocket, notifies stop loss monitor
2. **Stop Loss Monitor** — Price-triggered + 30s fallback; closes positions when stop loss hit
3. **PnL Broadcaster** — Milestone notifications (2x, 3x gains), balance updates
4. **Reconciliation** — Syncs aggregate positions to on-chain

### Key Endpoints

| Endpoint | Method | Auth | Description |
|----------|---------|------|-------------|
| `/api/prices` | GET | — | Current market prices |
| `/api/markets` | GET | — | Available markets |
| `/api/leaderboard` | GET | — | Rankings by realized PnL |
| `/api/user/profile` | GET | Bearer | Profile + balance + stats |
| `/api/user/balance` | GET | Bearer | Balance only |
| `/api/user/positions` | GET | Bearer | Open positions |
| `/api/user/trade/random` | POST | Bearer | SPIN — open random position |
| `/api/user/trade/position/:id/add` | POST | Bearer | Add collateral (double down) |
| `/api/user/trade/position/:id/sell-half` | POST | Bearer | Sell 50% of position |
| `/api/user/close` | POST | Bearer | Close position |
| `/api/user/history` | GET | Bearer | Trade history |

---

## Frontend Architecture (debut)

### Main Views

- **LoginView** — Privy connect
- **ProfileSetupView** — Username for new users
- **WaitlistView** — For waitlisted users
- **BannedView** — For banned users
- **MainAppView** — Wraps `SlotMachineView` (the core trading UI)

### Key State

- **`SlotGameState`** — Trade lifecycle, PnL, balance, spin progress, demo mode
- **`PrivyManager`** — Auth state, token provider
- **`AppState`** — User status (waitlist/active/banned), profile setup, ref code
- **`PriceFeedManager`** — WebSocket prices
- **`BackendAPIManager`** — HTTP API client

### Slot Machine Flow

1. **Idle** — Bet amount, pull-to-spin, last trade recap
2. **Spinning** — Slot animation (asset → leverage → direction)
3. **Active** — Chart, PnL, Double Down / Sell 50% / Close

### Spin Progress Enum

`idle` → `spinning` → `assetLocked` → `leverageLocked` → `directionLocked` → `complete` → (on close) `revealing` → `assetRevealed` → `leverageRevealed` → `directionRevealed`

---

## Configuration

### Environment (debut)

- **`Environment.swift`** — `AppEnvironment` (development/staging/production)
- **`AppConfig`** — API URL, WebSocket URL, Privy IDs, Supabase, feature flags, limits

### Backend URL

- Dev: `http://localhost:3001`
- Staging/Prod: `https://hitone-server-1000x-demo.up.railway.app`

---

## Important Limits

| Constant | Value |
|----------|-------|
| Max leverage | 50x (random in SPIN) |
| Initial balance | $2000 (testnet) |
| Min SPIN collateral | $2 |
| Max open positions | 1 per user |
| Stop loss tolerance | ~5% before liquidation |

---

## Features to Know

- **Geo restriction** — US users get demo mode; `GeoRestrictionManager` checks region
- **Referrals** — `refCode` in profile, `ReferralsView`, `https://hit.one/r/{code}`
- **Live Activities** — iOS Lock Screen / Dynamic Island during active trade
- **Push notifications** — APNS for stop loss alerts, etc.
- **Trade recaps** — Saved to Supabase with chart data, shared as images

---

## File Landmarks

### debut (iOS)

- `debutApp.swift` — App entry, Privy init, splash, auth flow
- `MainAppView.swift` / `SlotMachineView` — Main trading UI
- `SlotGameState.swift` — Trade state, PnL, demo mode
- `BackendAPIManager.swift` — API client
- `Config/Environment.swift` — AppConfig
- `Services/GeoRestrictionManager.swift` — Region check

### hitone-server

- `src/index.ts` — Server entry
- `src/routes/user/trade.ts` — SPIN, add, sell-half
- `src/services/positionService.ts` — Position lifecycle
- `src/services/tradeExecutor.ts` — All on-chain trades
- `src/adapters/wcm.ts` — WCM exchange adapter
- `CLAUDE.md` — Detailed architecture and conventions

---

## Quick Start (for dev)

**Backend:**
```bash
cd hitone-server
bun install
cp .env.example .env  # fill Redis, Privy, WCM keys
bun run dev  # http://localhost:3001
```

**iOS:**
```bash
cd debut
# Open Hit\ One.xcodeproj or debut.xcodeproj
# Set Environment.swift to .development
# Run on simulator/device
```

---

*Last updated: Feb 2025*
