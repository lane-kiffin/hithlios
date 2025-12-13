import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';
import apn from 'apn';
import WebSocket from 'ws';
import fs from 'fs';

// ============================================
// CONFIGURATION & VALIDATION
// ============================================
const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_SERVICE_KEY = process.env.SUPABASE_SERVICE_KEY;
const APNS_KEY_ID = process.env.APNS_KEY_ID;
const APNS_TEAM_ID = process.env.APNS_TEAM_ID;
const APNS_KEY_PATH = process.env.APNS_KEY_PATH;
const APNS_KEY_BASE64 = process.env.APNS_KEY_BASE64; // Alternative: base64 encoded key
const APNS_BUNDLE_ID = process.env.APNS_BUNDLE_ID || 'com.hitone.debut';
const APNS_PRODUCTION = process.env.NODE_ENV === 'production';

// Validate required environment variables
const missingVars = [];
if (!SUPABASE_URL) missingVars.push('SUPABASE_URL');
if (!SUPABASE_SERVICE_KEY) missingVars.push('SUPABASE_SERVICE_KEY');
if (!APNS_KEY_ID) missingVars.push('APNS_KEY_ID');
if (!APNS_TEAM_ID) missingVars.push('APNS_TEAM_ID');
if (!APNS_KEY_PATH && !APNS_KEY_BASE64) {
  missingVars.push('APNS_KEY_PATH or APNS_KEY_BASE64');
}

if (missingVars.length > 0) {
  console.error('❌ Missing required environment variables:');
  missingVars.forEach(v => console.error(`   - ${v}`));
  console.error('\n📖 See SETUP_GUIDE.md or QUICK_REFERENCE.md for setup instructions.');
  console.error('\n💡 Quick fix: Add these in Railway Dashboard → Your Service → Variables');
  process.exit(1);
}

// Handle APNs key (either file path, base64 encoded file, or PEM content)
let apnsKey;
let apnsKeyIsBuffer = false;

if (APNS_KEY_BASE64) {
  try {
    // Check if it's already PEM format (starts with -----BEGIN)
    if (APNS_KEY_BASE64.includes('-----BEGIN')) {
      // User pasted PEM content directly - use it as-is
      apnsKey = Buffer.from(APNS_KEY_BASE64, 'utf-8');
      apnsKeyIsBuffer = true;
      console.log('✅ Using APNs key from APNS_KEY_BASE64 (PEM format detected)');
    } else {
      // It's base64 encoded - decode it
      apnsKey = Buffer.from(APNS_KEY_BASE64, 'base64');
      apnsKeyIsBuffer = true;
      console.log('✅ Using APNs key from APNS_KEY_BASE64 (decoded from base64)');
      
      // Validate it looks like a valid .p8 key
      const keyString = apnsKey.toString('utf-8');
      if (!keyString.includes('BEGIN PRIVATE KEY') && !keyString.includes('BEGIN EC PRIVATE KEY')) {
        console.warn('⚠️ Warning: Decoded key does not appear to be a valid .p8 file format');
      }
    }
  } catch (error) {
    console.error('❌ Failed to process APNS_KEY_BASE64.');
    console.error('Error:', error.message);
    console.error('\n💡 Make sure APNS_KEY_BASE64 is either:');
    console.error('   1. Base64 encoded .p8 file content, OR');
    console.error('   2. PEM format key content (starting with -----BEGIN)');
    process.exit(1);
  }
} else if (APNS_KEY_PATH) {
  // Use file path (apn library can read from path)
  apnsKey = APNS_KEY_PATH;
  apnsKeyIsBuffer = false;
  console.log(`✅ Using APNs key from file: ${APNS_KEY_PATH}`);
} else {
  // This should never happen due to validation above, but just in case
  throw new Error('Either APNS_KEY_PATH or APNS_KEY_BASE64 must be set');
}

// PNL Milestones (as percentages)
const MILESTONES = [
  { pnlPercent: 100, title: "100% Gain", message: "You just hit one for 2x 💸", emoji: "💸" },
  { pnlPercent: 500, title: "500% Gain", message: "You just hit one for 5x 🤑", emoji: "🤑" },
  { pnlPercent: 1000, title: "1000% Gain", message: "Holy F**K, you just hit one for 10x 🤯", emoji: "🤯" },
];

const LIQUIDATION_WARNING_THRESHOLD = 0.1; // Warn when within 10% of liquidation
const HOURLY_REMINDER_INTERVAL = 60 * 60 * 1000; // 1 hour in milliseconds

// ============================================
// INITIALIZE SERVICES
// ============================================
const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

// Initialize APNs with error handling
let apnProvider;
try {
  const tokenConfig = {
    key: apnsKeyIsBuffer ? apnsKey : apnsKey, // Buffer or file path
    keyId: APNS_KEY_ID,
    teamId: APNS_TEAM_ID,
  };
  
  console.log(`[APNs] Initializing with Key ID: ${APNS_KEY_ID}, Team ID: ${APNS_TEAM_ID}`);
  console.log(`[APNs] Production mode: ${APNS_PRODUCTION}`);
  console.log(`[APNs] Key type: ${apnsKeyIsBuffer ? 'Buffer (from base64)' : 'File path'}`);
  
  apnProvider = new apn.Provider({
    token: tokenConfig,
    production: APNS_PRODUCTION,
  });
  
  console.log('✅ APNs Provider initialized successfully');
} catch (error) {
  console.error('❌ Failed to initialize APNs Provider:');
  console.error('Error:', error.message);
  console.error('Stack:', error.stack);
  console.error('\n💡 Troubleshooting:');
  console.error('   1. Verify APNS_KEY_ID is correct (from Apple Developer Portal)');
  console.error('   2. Verify APNS_TEAM_ID is correct (from Membership section)');
  console.error('   3. Verify APNS_KEY_BASE64 is valid base64 encoding of your .p8 file');
  console.error('   4. Make sure the .p8 file is for "Apple Push Notifications service (APNs)"');
  process.exit(1);
}

// Binance WebSocket connections (one per asset)
const binanceConnections = new Map();
const priceCache = new Map(); // Cache latest prices

// Active trades being monitored
const activeTrades = new Map(); // tradeId -> trade data
const notifiedMilestones = new Map(); // tradeId -> Set of milestone percentages already notified

// Track users for hourly reminders (userId -> { deviceToken, lastReminderTime })
const userReminders = new Map();

// ============================================
// BINANCE WEBSOCKET SETUP
// ============================================
function connectBinanceWebSocket(asset) {
  // Map assets to correct Binance Futures symbols
  let symbol;
  if (asset === 'FART') {
    symbol = 'FARTCOINUSDT';
  } else if (asset === 'BONK') {
    symbol = '1000BONKUSDT'; // BONK uses 1000x contract
  } else if (asset === 'WIF') {
    symbol = 'WIFUSDT';
  } else {
    symbol = `${asset}USDT`.toUpperCase();
  }
  const wsUrl = `wss://fstream.binance.com/ws/${symbol.toLowerCase()}@markPrice`;
  
  console.log(`[Binance] Connecting to ${symbol} mark price feed...`);
  
  const ws = new WebSocket(wsUrl);
  
  ws.on('open', () => {
    console.log(`[Binance] ✅ Connected to ${symbol} mark price feed`);
  });
  
  ws.on('message', (data) => {
    try {
      const message = JSON.parse(data.toString());
      if (message.p) {
        let price = parseFloat(message.p);
        // For 1000BONK, the price is already per token (Binance returns mark price per token)
        // No conversion needed - Binance handles the 1000x contract internally
        priceCache.set(asset, price);
        // Update PNL for all active trades of this asset
        updateTradesForAsset(asset, price);
        console.log(`[Binance] Price update for ${asset} (${symbol}): $${price}`);
      }
    } catch (error) {
      console.error(`[Binance] Error parsing message for ${asset}:`, error);
    }
  });
  
  ws.on('error', (error) => {
    console.error(`[Binance] WebSocket error for ${asset} (${symbol}):`, error.message);
    // Reconnect after delay
    setTimeout(() => {
      console.log(`[Binance] Reconnecting ${asset}...`);
      connectBinanceWebSocket(asset);
    }, 5000);
  });
  
  ws.on('close', () => {
    console.log(`[Binance] ⚠️ Connection closed for ${asset}, reconnecting in 5s...`);
    setTimeout(() => connectBinanceWebSocket(asset), 5000);
  });
  
  binanceConnections.set(asset, ws);
}

// Connect to FART, BONK, WIF
// Note: Binance may use different symbol formats - adjust connectBinanceWebSocket if needed
['FART', 'BONK', 'WIF'].forEach(asset => {
  connectBinanceWebSocket(asset);
});

// ============================================
// SUPABASE: FETCH ACTIVE TRADES
// ============================================
async function fetchActiveTrades() {
  try {
    const { data, error } = await supabase
      .from('active_trades')
      .select('*')
      .eq('status', 'open');
    
    if (error) {
      console.error('[Supabase] Error fetching active trades:', error);
      return;
    }
    
    if (!data || data.length === 0) {
      console.log('[Supabase] No active trades found');
      return;
    }
    
    console.log(`[Supabase] Found ${data.length} active trade(s)`);
    
    // Update active trades map
    data.forEach(trade => {
      activeTrades.set(trade.id, trade);
      // Initialize notified milestones set if not exists
      if (!notifiedMilestones.has(trade.id)) {
        notifiedMilestones.set(trade.id, new Set());
      }
      
      // Track user for hourly reminders
      if (trade.device_token && trade.user_id) {
        if (!userReminders.has(trade.user_id)) {
          userReminders.set(trade.user_id, {
            deviceToken: trade.device_token,
            lastReminderTime: 0
          });
        } else {
          // Update device token if changed
          const reminder = userReminders.get(trade.user_id);
          reminder.deviceToken = trade.device_token;
        }
      }
    });
    
    // Ensure WebSocket connections for all assets
    const uniqueAssets = [...new Set(data.map(t => t.asset))];
    uniqueAssets.forEach(asset => {
      if (!binanceConnections.has(asset)) {
        connectBinanceWebSocket(asset);
      }
    });
    
  } catch (error) {
    console.error('[Supabase] Error in fetchActiveTrades:', error);
  }
}

// ============================================
// CALCULATE PNL AND CHECK MILESTONES
// ============================================
function calculatePNL(trade, currentPrice) {
  const { entry_price, direction, leverage, bet_amount, position_multiplier = 1.0 } = trade;
  const effectiveBet = bet_amount * position_multiplier;
  
  const priceChange = (currentPrice - entry_price) / entry_price;
  const pnlPercent = direction === 'LONG' 
    ? priceChange * leverage * 100
    : -priceChange * leverage * 100;
  
  const pnl = (pnlPercent / 100) * effectiveBet;
  
  return { pnl, pnlPercent };
}

function updateTradesForAsset(asset, currentPrice) {
  activeTrades.forEach((trade, tradeId) => {
    if (trade.asset !== asset) return;
    
    const { pnl, pnlPercent } = calculatePNL(trade, currentPrice);
    const notifiedSet = notifiedMilestones.get(tradeId);
    
    // Check each milestone (only positive milestones)
    MILESTONES.forEach(milestone => {
      const threshold = milestone.pnlPercent;
      
      // Check if we've crossed this milestone (only positive milestones)
      if (pnlPercent >= threshold && threshold > 0 && !notifiedSet.has(threshold)) {
        sendNotification(trade, milestone.title, milestone.message, milestone.emoji);
        notifiedSet.add(threshold);
      }
    });
    
    // Check for liquidation (PNL <= -100%)
    if (pnlPercent <= -100 && !notifiedSet.has('liquidated')) {
      sendNotification(
        trade,
        'Tough One',
        'You got liquidated. Spin again?',
        '💀'
      );
      notifiedSet.add('liquidated');
      // Remove trade after liquidation notification
      removeTrade(tradeId);
    }
  });
}

function calculateLiquidationPrice(trade) {
  const { entry_price, direction, leverage, position_multiplier = 1.0 } = trade;
  
  if (direction === 'LONG') {
    // Long liquidation: price drops by (1 / leverage)
    return entry_price * (1 - 1 / leverage);
  } else {
    // Short liquidation: price rises by (1 / leverage)
    return entry_price * (1 + 1 / leverage);
  }
}

// ============================================
// SEND PUSH NOTIFICATION
// ============================================
async function sendNotification(trade, title, message, emoji) {
  if (!trade.device_token) {
    console.log(`[APNs] No device token for trade ${trade.id}, skipping notification`);
    return;
  }
  
  const notification = new apn.Notification();
  // Use title and body for better formatting
  notification.alert = {
    title: title,
    body: message
  };
  notification.badge = 1;
  notification.sound = 'default';
  notification.topic = APNS_BUNDLE_ID;
  notification.payload = {
    tradeId: trade.id,
    asset: trade.asset,
    timestamp: Date.now(),
  };
  
  try {
    const result = await apnProvider.send(notification, [trade.device_token]);
    
    if (result.failed.length > 0) {
      console.error(`[APNs] Failed to send notification for trade ${trade.id}:`, result.failed);
      
      // If device token is invalid, remove the trade
      result.failed.forEach(failure => {
        if (failure.status === '410' || failure.status === '403') {
          console.log(`[APNs] Invalid device token for trade ${trade.id}, removing...`);
          removeTrade(trade.id);
        }
      });
    } else {
      console.log(`[APNs] ✅ Sent notification: "${title}" - "${message}" to trade ${trade.id}`);
    }
  } catch (error) {
    console.error(`[APNs] Error sending notification for trade ${trade.id}:`, error);
  }
}

// Send notification without trade (for hourly reminders)
async function sendReminderNotification(deviceToken, userId) {
  const notification = new apn.Notification();
  notification.alert = {
    title: 'What if the next spin was the one?',
    body: 'What if the next spin was the one?'
  };
  notification.badge = 1;
  notification.sound = 'default';
  notification.topic = APNS_BUNDLE_ID;
  notification.payload = {
    type: 'reminder',
    timestamp: Date.now(),
  };
  
  try {
    const result = await apnProvider.send(notification, [deviceToken]);
    
    if (result.failed.length > 0) {
      console.error(`[APNs] Failed to send reminder to user ${userId}:`, result.failed);
    } else {
      console.log(`[APNs] ✅ Sent hourly reminder to user ${userId}`);
    }
  } catch (error) {
    console.error(`[APNs] Error sending reminder to user ${userId}:`, error);
  }
}

// ============================================
// CLEANUP: REMOVE CLOSED TRADES
// ============================================
async function removeTrade(tradeId) {
  const trade = activeTrades.get(tradeId);
  activeTrades.delete(tradeId);
  notifiedMilestones.delete(tradeId);
  
  // Note: We keep user in reminders map even after trade closes (for hourly reminders)
  
  // Update Supabase
  try {
    await supabase
      .from('active_trades')
      .update({ status: 'closed' })
      .eq('id', tradeId);
  } catch (error) {
    console.error(`[Supabase] Error removing trade ${tradeId}:`, error);
  }
}

async function cleanupClosedTrades() {
  // Remove trades that are no longer in Supabase
  const { data } = await supabase
    .from('active_trades')
    .select('id')
    .eq('status', 'open');
  
  const activeIds = new Set((data || []).map(t => t.id));
  
  activeTrades.forEach((trade, tradeId) => {
    if (!activeIds.has(tradeId)) {
      console.log(`[Cleanup] Removing closed trade ${tradeId}`);
      activeTrades.delete(tradeId);
      notifiedMilestones.delete(tradeId);
    }
  });
}

// ============================================
// MAIN LOOP
// ============================================
async function main() {
  console.log('🚀 HitOne Push Notification Service Starting...');
  console.log(`[Config] APNs Production: ${APNS_PRODUCTION}`);
  console.log(`[Config] Bundle ID: ${APNS_BUNDLE_ID}`);
  
  // Initial fetch
  await fetchActiveTrades();
  await fetchUserDeviceTokens();
  
  // Poll Supabase every 10 seconds for new trades
  setInterval(async () => {
    await fetchActiveTrades();
    await cleanupClosedTrades();
  }, 10000);
  
  // Send hourly reminders to all users
  setInterval(async () => {
    await sendHourlyReminders();
  }, HOURLY_REMINDER_INTERVAL);
  
  // Send initial reminder after 1 hour
  setTimeout(async () => {
    await sendHourlyReminders();
  }, HOURLY_REMINDER_INTERVAL);
  
  console.log('✅ Service running. Monitoring active trades...');
  console.log(`⏰ Hourly reminders enabled (every ${HOURLY_REMINDER_INTERVAL / 1000 / 60} minutes)`);
}

// Fetch device tokens from profiles for hourly reminders
async function fetchUserDeviceTokens() {
  try {
    // Get device tokens from active_trades (users with open trades)
    const { data: activeTradesData } = await supabase
      .from('active_trades')
      .select('user_id, device_token')
      .eq('status', 'open');
    
    if (activeTradesData) {
      activeTradesData.forEach(({ user_id, device_token }) => {
        if (device_token && user_id) {
          if (!userReminders.has(user_id)) {
            userReminders.set(user_id, {
              deviceToken: device_token,
              lastReminderTime: 0
            });
          } else {
            // Update device token if changed
            const reminder = userReminders.get(user_id);
            reminder.deviceToken = device_token;
          }
        }
      });
    }
    
    // Also check profiles table for device_token column (if you add it later)
    // For now, we'll use active_trades as the source
    
  } catch (error) {
    console.error('[Supabase] Error fetching user device tokens:', error);
  }
}

// Send hourly reminders to all tracked users
async function sendHourlyReminders() {
  const now = Date.now();
  let sentCount = 0;
  
  // Refresh user list before sending
  await fetchUserDeviceTokens();
  
  for (const [userId, reminder] of userReminders.entries()) {
    // Check if it's been at least 1 hour since last reminder
    if (now - reminder.lastReminderTime >= HOURLY_REMINDER_INTERVAL) {
      await sendReminderNotification(reminder.deviceToken, userId);
      reminder.lastReminderTime = now;
      sentCount++;
    }
  }
  
  if (sentCount > 0) {
    console.log(`[Reminders] ✅ Sent hourly reminders to ${sentCount} users`);
  }
}

// Start the service
main().catch(console.error);

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('🛑 Shutting down...');
  binanceConnections.forEach(ws => ws.close());
  apnProvider.shutdown();
  process.exit(0);
});
