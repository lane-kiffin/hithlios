# HitOne Push Notification Service

Backend service for monitoring active trades and sending push notifications when PNL milestones are hit.

## Features

- 🔥 Monitors active trades in real-time via Binance WebSocket
- 📱 Sends native iOS push notifications via APNs
- 🎯 Milestone notifications:
  - +50% PNL: "Your trade is heating up!"
  - +100% PNL (2x): "You just hit one!"
  - +200% PNL (3x): "TRIPLE!"
  - +300% PNL (4x): "QUADRUPLE!"
  - -50% PNL: Warning notification
  - Liquidation warning: When within 10% of liquidation

## Setup

### 1. Install Dependencies

```bash
npm install
```

### 2. Environment Variables

Copy `.env.example` to `.env` and fill in:

```bash
cp .env.example .env
```

Required variables:
- `SUPABASE_URL` - Your Supabase project URL
- `SUPABASE_SERVICE_KEY` - Supabase service role key (not anon key!)
- `APNS_KEY_ID` - Apple Push Notification Key ID
- `APNS_TEAM_ID` - Apple Developer Team ID
- `APNS_KEY_PATH` - Path to your APNs AuthKey.p8 file
- `APNS_BUNDLE_ID` - Your app's bundle ID (e.g., `com.hitone.debut`)
- `NODE_ENV` - Set to `production` for production APNs

### 3. Run Locally

```bash
npm start
```

Or for development with auto-reload:

```bash
npm run dev
```

## Railway Deployment

1. Connect this repository to Railway
2. Add all environment variables in Railway dashboard
3. Upload `AuthKey.p8` file as a secret/file in Railway
4. Set `APNS_KEY_PATH` to the path Railway provides for the uploaded file
5. Deploy!

## Database Schema

This service requires an `active_trades` table in Supabase:

```sql
CREATE TABLE active_trades (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    device_token TEXT NOT NULL,
    asset TEXT NOT NULL,
    direction TEXT NOT NULL,
    leverage INTEGER NOT NULL,
    entry_price DOUBLE PRECISION NOT NULL,
    bet_amount DOUBLE PRECISION NOT NULL,
    position_multiplier DOUBLE PRECISION DEFAULT 1.0,
    status TEXT DEFAULT 'open',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

## How It Works

1. Service polls Supabase every 10 seconds for active trades
2. Connects to Binance WebSocket for real-time price feeds (BTC, ETH, SOL)
3. Calculates PNL for each active trade
4. Sends push notification when milestone is crossed
5. Tracks which milestones have been notified to avoid duplicates

## Monitoring

The service logs:
- Binance WebSocket connections
- Active trades found
- Notifications sent
- Errors

Check Railway logs for real-time monitoring.
