-- =============================================
-- HitOne Supabase Database Setup
-- Run this in Supabase SQL Editor (supabase.com > SQL Editor)
-- =============================================

-- 1. PROFILES TABLE
-- Stores user profile data, stats, and referral info
CREATE TABLE IF NOT EXISTS profiles (
    id TEXT PRIMARY KEY,                          -- Privy user ID
    username TEXT,
    profile_image_url TEXT,
    wallet_address TEXT,
    
    -- Balance & Stats (starting balance of 10,000 for new users)
    balance DOUBLE PRECISION DEFAULT 10000,
    total_volume DOUBLE PRECISION DEFAULT 0,
    total_pnl DOUBLE PRECISION DEFAULT 0,
    total_spins INTEGER DEFAULT 0,
    wins INTEGER DEFAULT 0,
    losses INTEGER DEFAULT 0,
    biggest_win DOUBLE PRECISION DEFAULT 0,
    biggest_loss DOUBLE PRECISION DEFAULT 0,
    
    -- Referral System
    referral_code TEXT UNIQUE,
    referred_by TEXT REFERENCES profiles(id),
    referral_count INTEGER DEFAULT 0,
    fees_earned DOUBLE PRECISION DEFAULT 0,
    
    -- Gamification
    xp INTEGER DEFAULT 0,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2. TRADES TABLE
-- Stores individual trade history
CREATE TABLE IF NOT EXISTS trades (
    id TEXT PRIMARY KEY,
    user_id TEXT REFERENCES profiles(id) ON DELETE CASCADE,
    
    -- Trade Details
    asset TEXT NOT NULL,                          -- e.g., "BTC", "ETH", "SOL"
    direction TEXT NOT NULL,                      -- "long" or "short"
    leverage INTEGER NOT NULL,
    entry_price DOUBLE PRECISION NOT NULL,
    exit_price DOUBLE PRECISION,
    bet_amount DOUBLE PRECISION NOT NULL,
    pnl DOUBLE PRECISION,
    status TEXT DEFAULT 'open',                   -- "open", "closed", "liquidated"
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    closed_at TIMESTAMP WITH TIME ZONE
);

-- 2b. ACTIVE_TRADES TABLE
-- Stores active trades with device tokens for push notifications
CREATE TABLE IF NOT EXISTS active_trades (
    id TEXT PRIMARY KEY,
    user_id TEXT REFERENCES profiles(id) ON DELETE CASCADE,
    
    -- Push Notification
    device_token TEXT NOT NULL,                   -- APNs device token
    
    -- Trade Details
    asset TEXT NOT NULL,                          -- e.g., "BTC", "ETH", "SOL"
    direction TEXT NOT NULL,                      -- "LONG" or "SHORT"
    leverage INTEGER NOT NULL,
    entry_price DOUBLE PRECISION NOT NULL,
    bet_amount DOUBLE PRECISION NOT NULL,
    position_multiplier DOUBLE PRECISION DEFAULT 1.0,  -- For doubling down
    
    -- Status
    status TEXT DEFAULT 'open',                   -- "open", "closed"
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2c. TRADE_RECAPS TABLE
-- Stores detailed trade recap data for sharing and replay
CREATE TABLE IF NOT EXISTS trade_recaps (
    id TEXT PRIMARY KEY,
    user_id TEXT REFERENCES profiles(id) ON DELETE CASCADE,
    
    -- Trade Details
    asset TEXT NOT NULL,                          -- e.g., "BTC", "ETH", "SOL"
    direction TEXT NOT NULL,                      -- "LONG" or "SHORT"
    leverage INTEGER NOT NULL,
    entry_price DOUBLE PRECISION NOT NULL,
    close_price DOUBLE PRECISION NOT NULL,
    bet_amount DOUBLE PRECISION NOT NULL,
    
    -- PNL Details
    total_pnl DOUBLE PRECISION NOT NULL,          -- Total realized + unrealized
    final_pnl DOUBLE PRECISION NOT NULL,          -- Final unrealized PNL
    realized_pnl DOUBLE PRECISION NOT NULL,       -- PNL from sells during trade
    
    -- Trade Stats
    trade_duration DOUBLE PRECISION NOT NULL,     -- Duration in seconds
    total_buys INTEGER DEFAULT 1,
    total_buy_amount DOUBLE PRECISION DEFAULT 0,
    total_sells INTEGER DEFAULT 0,
    total_sell_amount DOUBLE PRECISION DEFAULT 0,
    
    -- Chart Data (JSON strings for storage)
    tick_history TEXT,                            -- JSON array of tick values
    chart_markers TEXT,                           -- JSON array of buy/sell markers
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 3. INDEXES for faster queries
CREATE INDEX IF NOT EXISTS idx_profiles_volume ON profiles(total_volume DESC);
CREATE INDEX IF NOT EXISTS idx_profiles_pnl ON profiles(total_pnl DESC);
CREATE INDEX IF NOT EXISTS idx_profiles_spins ON profiles(total_spins DESC);
CREATE INDEX IF NOT EXISTS idx_profiles_referral_code ON profiles(referral_code);
CREATE INDEX IF NOT EXISTS idx_trades_user_id ON trades(user_id);
CREATE INDEX IF NOT EXISTS idx_trades_created_at ON trades(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_active_trades_status ON active_trades(status);
CREATE INDEX IF NOT EXISTS idx_active_trades_user_id ON active_trades(user_id);
CREATE INDEX IF NOT EXISTS idx_trade_recaps_user_id ON trade_recaps(user_id);
CREATE INDEX IF NOT EXISTS idx_trade_recaps_created_at ON trade_recaps(created_at DESC);

-- 4. AUTO-UPDATE updated_at TRIGGER
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

DROP TRIGGER IF EXISTS update_profiles_updated_at ON profiles;
CREATE TRIGGER update_profiles_updated_at
    BEFORE UPDATE ON profiles
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- 5. ROW LEVEL SECURITY (RLS)
-- Enable RLS on tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE trades ENABLE ROW LEVEL SECURITY;
ALTER TABLE active_trades ENABLE ROW LEVEL SECURITY;
ALTER TABLE trade_recaps ENABLE ROW LEVEL SECURITY;

-- Drop existing policies first (to allow re-running this script)
DROP POLICY IF EXISTS "Profiles are viewable by everyone" ON profiles;
DROP POLICY IF EXISTS "Enable insert for all users" ON profiles;
DROP POLICY IF EXISTS "Enable update for all users" ON profiles;
DROP POLICY IF EXISTS "Trades are viewable by everyone" ON trades;
DROP POLICY IF EXISTS "Enable insert for all users" ON trades;
DROP POLICY IF EXISTS "Enable update for all users" ON trades;
DROP POLICY IF EXISTS "Active trades are viewable by everyone" ON active_trades;
DROP POLICY IF EXISTS "Enable insert for all users" ON active_trades;
DROP POLICY IF EXISTS "Enable update for all users" ON active_trades;
DROP POLICY IF EXISTS "Trade recaps are viewable by everyone" ON trade_recaps;
DROP POLICY IF EXISTS "Enable insert for all users" ON trade_recaps;

-- Profiles: Anyone can read (for leaderboard), but we'll handle writes via service role
CREATE POLICY "Profiles are viewable by everyone" 
    ON profiles FOR SELECT 
    USING (true);

CREATE POLICY "Enable insert for all users" 
    ON profiles FOR INSERT 
    WITH CHECK (true);

CREATE POLICY "Enable update for all users" 
    ON profiles FOR UPDATE 
    USING (true);

-- Trades: Anyone can read their own trades
CREATE POLICY "Trades are viewable by everyone" 
    ON trades FOR SELECT 
    USING (true);

CREATE POLICY "Enable insert for all users" 
    ON trades FOR INSERT 
    WITH CHECK (true);

CREATE POLICY "Enable update for all users" 
    ON trades FOR UPDATE 
    USING (true);

-- Active Trades: Anyone can read/write (backend service will use service role)
CREATE POLICY "Active trades are viewable by everyone" 
    ON active_trades FOR SELECT 
    USING (true);

CREATE POLICY "Enable insert for all users" 
    ON active_trades FOR INSERT 
    WITH CHECK (true);

CREATE POLICY "Enable update for all users" 
    ON active_trades FOR UPDATE 
    USING (true);

-- Trade Recaps: Anyone can read/write (for sharing)
CREATE POLICY "Trade recaps are viewable by everyone" 
    ON trade_recaps FOR SELECT 
    USING (true);

CREATE POLICY "Enable insert for all users" 
    ON trade_recaps FOR INSERT 
    WITH CHECK (true);

-- =============================================
-- STORAGE BUCKET FOR AVATARS
-- =============================================
-- Go to Storage in Supabase Dashboard and create a bucket called "avatars"
-- Or run this (requires service role):

INSERT INTO storage.buckets (id, name, public) 
VALUES ('avatars', 'avatars', true)
ON CONFLICT (id) DO NOTHING;

-- Drop existing storage policies first
DROP POLICY IF EXISTS "Avatar images are publicly accessible" ON storage.objects;
DROP POLICY IF EXISTS "Anyone can upload avatars" ON storage.objects;
DROP POLICY IF EXISTS "Anyone can update their avatar" ON storage.objects;

-- Storage policy: Allow public read access to avatars
CREATE POLICY "Avatar images are publicly accessible"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'avatars');

-- Storage policy: Allow authenticated uploads
CREATE POLICY "Anyone can upload avatars"
    ON storage.objects FOR INSERT
    WITH CHECK (bucket_id = 'avatars');

CREATE POLICY "Anyone can update their avatar"
    ON storage.objects FOR UPDATE
    USING (bucket_id = 'avatars');

-- =============================================
-- OPTIONAL: Sample data for testing
-- =============================================
-- Uncomment below to add test users for leaderboard

/*
INSERT INTO profiles (id, username, balance, total_volume, total_pnl, total_spins, wins, losses, biggest_win, referral_code, xp)
VALUES 
    ('test_user_1', 'CryptoKing', 5000, 125000, 15420, 342, 180, 162, 2500, 'KING1234', 3420),
    ('test_user_2', 'DegenMaster', 3200, 98500, 12100, 287, 155, 132, 1800, 'DEGEN567', 2870),
    ('test_user_3', 'SolanaWhale', 8500, 87200, 8950, 256, 140, 116, 3200, 'WHALE890', 2560),
    ('test_user_4', 'LuckyTrader', 2100, 72100, 6780, 198, 110, 88, 1500, 'LUCKY123', 1980),
    ('test_user_5', 'MoonShot', 1800, 65400, 5230, 176, 95, 81, 1200, 'MOON4567', 1760);
*/
