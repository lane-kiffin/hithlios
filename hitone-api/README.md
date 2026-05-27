# hitone-api

Railway-hosted Node/TypeScript backend for Hyperliquid trade execution via Privy server signing.

## Quick start

```bash
cd hitone-api
cp .env.example .env
# Fill in PRIVY_APP_ID, PRIVY_APP_SECRET, PRIVY_AUTHORIZATION_PRIVATE_KEY
npm install
npm run dev
```

Server listens on `http://localhost:3001` by default.

## Environment variables

| Variable | Required | Description |
|----------|----------|-------------|
| `PORT` | No | HTTP port (default `3001`) |
| `PRIVY_APP_ID` | Yes | Privy app ID from dashboard |
| `PRIVY_APP_SECRET` | Yes | Privy app secret |
| `PRIVY_AUTHORIZATION_PRIVATE_KEY` | Yes* | Base64 PKCS8 app authorization key for server wallet signing |
| `HYPERLIQUID_TESTNET` | No | `true` for testnet, default `false` (mainnet) |
| `TRADING_ENABLED` | No | Kill switch, default `true` |
| `DISABLED_ASSETS` | No | Comma-separated asset symbols to block (e.g. `PEPE,MOG`) |
| `MAX_NOTIONAL_USD` | No | Emergency notional cap per open/add |
| `MAX_LEVERAGE_OVERRIDE` | No | Emergency leverage ceiling (defaults to HL per-asset `maxLeverage`) |
| `DATABASE_URL` | Yes (prod) | Postgres connection string (Railway auto-injects when Postgres is linked) |
| `API_PUBLIC_URL` | No | Public base URL for avatar links (e.g. `https://hitone-api-production.up.railway.app`) |

\*Required for live execution. Without it, auth/read endpoints work but signed trades will fail.

## Leverage policy

- No arbitrary product leverage cap (e.g. no hard 10x limit).
- Each trade is validated against Hyperliquid `metaAndAssetCtxs` (`maxLeverage`, decimals, mark price).
- Operational kill switches only: `TRADING_ENABLED`, `DISABLED_ASSETS`, optional emergency caps.

## API

### Public

- `GET /api/health`
- `GET /api/prices`
- `GET /api/markets`
- `POST /api/trade/validate` — dry-run sizing validation (no HL submission)

### Authenticated (`Authorization: Bearer <privy_access_token>`)

- `GET /api/user/profile` — profile, balance, stats, ref code (supports `?ref=CODE` on first signup)
- `PATCH /api/user/profile` — update username
- `POST /api/user/profile/image` — multipart profile image upload
- `GET /api/users/:userId/avatar` — public profile image (no auth)
- `GET /api/user/balance`
- `GET /api/user/positions`
- `GET /api/user/history`
- `GET /api/leaderboard`
- `POST /api/user/trade/open/prepare` + `POST /api/user/trade/open/submit`
- `POST /api/user/trade/position/:positionId/close/prepare` + `POST /api/user/trade/position/close/submit`
- `POST /api/user/trade/position/:positionId/add/prepare` + `POST /api/user/trade/position/add/submit`
- `POST /api/user/trade/position/:positionId/sell-half/prepare` + `POST /api/user/trade/position/sell-half/submit`

Trade bodies accept optional `"dryRun": true` to validate without submitting to Hyperliquid.

## Railway deployment

1. Create a new Railway service pointing at `hitone-api/`.
2. Set environment variables from the table above.
3. Railway uses `railway.toml` with health check `GET /api/health`.
4. Point the iOS app at the deployed URL in `debut/Config/Environment.swift` when ready.

## Testing

```bash
# Terminal 1
PRIVY_APP_ID=test PRIVY_APP_SECRET=test npm run dev

# Terminal 2
npm test
```

Smoke tests cover health, prices, markets, and validate endpoint.

Live open/close requires real Privy credentials, a funded Hyperliquid account, and a valid user access token from the iOS app.

## Architecture

```
iOS → Privy access token → hitone-api
  → verify JWT → resolve embedded wallet
  → validate against HL metadata
  → Privy viem account + @nktkas/hyperliquid ExchangeClient
  → Hyperliquid /exchange
  → in-memory trade store (profile/history/leaderboard)
```

The legacy `backend/` folder (Binance price stub) is unchanged. Use `hitone-api` for all trading execution.
