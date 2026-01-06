// API configuration

// Use environment variables or defaults (local-first for dev)
export const API_BASE_URL = import.meta.env.VITE_API_URL || 'http://localhost:3001';
export const WS_URL = import.meta.env.VITE_WS_URL || 'ws://localhost:3001/ws';

// Privy configuration (same as iOS app)
export const PRIVY_APP_ID = import.meta.env.VITE_PRIVY_APP_ID || 'cmi3gjb0r005zjo0c6yrhhimz';

// App constants (matching Swift app)
export const APP_CONFIG = {
  // Trading limits
  MIN_BET: 2,
  MIN_NOTIONAL: 100,
  MAX_LEVERAGE: 1000,
  MAX_OPEN_POSITIONS: 1,
  
  // Timing
  PRICE_UPDATE_INTERVAL: 1000, // 1 second
  PNL_SYNC_INTERVAL: 2000,     // 2 seconds
  BALANCE_UPDATE_INTERVAL: 10000, // 10 seconds
  
  // UI
  SLOT_LOCK_DELAYS: {
    asset: 600,
    leverage: 450,
    direction: 450,
    complete: 350,
  },
  REVEAL_DELAYS: {
    asset: 400,
    leverage: 600,
    direction: 600,
  },
  
  // Initial balance for new users
  INITIAL_BALANCE: 2000,
};

