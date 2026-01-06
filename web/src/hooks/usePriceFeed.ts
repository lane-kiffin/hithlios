// Price feed hook with simulation mode
// Connects to WebSocket for live prices or simulates for testing

import { create } from 'zustand';
import { mockBackendAPI } from '../api/mockBackend';
import { WS_URL } from '../api/config';
import type { Asset } from '../types';

const ASSETS: Asset[] = ['PEPE', 'MOG', 'FARTCOIN'];

// Fallback base prices (only used if Binance doesn't stream a symbol)
const FALLBACK_BASE: Record<Asset, number> = {
  PEPE: 0.00001,
  MOG: 0.000001,
  FARTCOIN: 0.01,
};

const VOLATILITY: Record<Asset, number> = {
  PEPE: 0.004,
  MOG: 0.005,
  FARTCOIN: 0.01,
};

interface PriceFeedState {
  prices: Record<string, number>;
  isConnected: boolean;
  connect: () => void;
  disconnect: () => void;
  getPrice: (asset: string) => number;
}

export const usePriceFeedStore = create<PriceFeedState>((set, get) => {
  let ws: WebSocket | null = null;
  let reconnectTimeout: ReturnType<typeof setTimeout> | null = null;
  let simulationInterval: ReturnType<typeof setInterval> | null = null;
  let lastUpdateByAsset: Record<string, number> = {};
  let shouldReconnect = false;
  
  // Initialize with base prices
  const initialPrices: Record<string, number> = { ...FALLBACK_BASE };
  
  // Simulate price movement with random walk
  const simulatePrices = () => {
    const currentPrices = get().prices;
    const newPrices = { ...currentPrices };
    
    ASSETS.forEach((asset) => {
      // If Binance has been updating this asset recently, don't simulate it.
      const last = lastUpdateByAsset[asset] || 0;
      if (Date.now() - last < 2000) return;

      const currentPrice = newPrices[asset] || FALLBACK_BASE[asset];
      const volatility = VOLATILITY[asset];
      
      // Random walk with mean reversion towards base price
      const randomChange = (Math.random() - 0.5) * 2 * volatility;
      const meanReversion = (FALLBACK_BASE[asset] - currentPrice) / FALLBACK_BASE[asset] * 0.001;
      
      const newPrice = currentPrice * (1 + randomChange + meanReversion);
      newPrices[asset] = newPrice;
      
      // Update mock backend position if it matches this asset
      mockBackendAPI.updatePrice(asset, newPrice);
    });
    
    set({ prices: newPrices });
  };
  
  return {
    prices: initialPrices,
    isConnected: false,
    
    connect: () => {
      if (ws && (ws.readyState === WebSocket.OPEN || ws.readyState === WebSocket.CONNECTING)) return;

      shouldReconnect = true;
      if (reconnectTimeout) {
        clearTimeout(reconnectTimeout);
        reconnectTimeout = null;
      }
      
      try {
        ws = new WebSocket(WS_URL);
        console.log('🔌 Connecting to local price feed', WS_URL);
        
        ws.onopen = () => {
          console.log('🔌 Price feed connected');
          set({ isConnected: true });
          // Always run a lightweight fallback simulation so missing symbols don't freeze UI
          simulationInterval = setInterval(simulatePrices, 150);
        };
        
        ws.onmessage = (event) => {
          try {
            const json = JSON.parse(event.data);
            // Local backend WS: { type: "prices", ts, prices: { PEPE, MOG, FARTCOIN } }
            if (json?.type === 'prices' && json?.prices) {
              const incoming = json.prices as Partial<Record<Asset, number>>;
              const next = { ...get().prices };

              ASSETS.forEach((a) => {
                const p = incoming[a];
                if (!Number.isFinite(p) || !p || p <= 0) return;
                next[a] = p;
                lastUpdateByAsset[a] = Date.now();
                mockBackendAPI.updatePrice(a, p);
              });

              set({ prices: next });
              return;
            }

            // Back-compat: { prices, timestamp }
            if (json?.prices && typeof json?.timestamp === 'number') {
              const incoming = json.prices as Partial<Record<Asset, number>>;
              const next = { ...get().prices };
              ASSETS.forEach((a) => {
                const p = incoming[a];
                if (!Number.isFinite(p) || !p || p <= 0) return;
                next[a] = p;
                lastUpdateByAsset[a] = Date.now();
                mockBackendAPI.updatePrice(a, p);
              });
              set({ prices: next });
            }
          } catch (e) {
            console.error('Failed to parse WS message:', e);
          }
        };
        
        ws.onclose = () => {
          console.log('🔌 Price feed disconnected');
          set({ isConnected: false });

          // Reconnect after 3 seconds unless we intentionally disconnected (React StrictMode mounts/unmounts twice in dev).
          if (shouldReconnect) {
            reconnectTimeout = setTimeout(() => {
              get().connect();
            }, 3000);
          }
        };
        
        ws.onerror = (error) => {
          console.error('WebSocket error:', error);
          ws?.close();
        };
      } catch (error) {
        console.error('Failed to connect to price feed:', error);
      }
    },
    
    disconnect: () => {
      shouldReconnect = false;
      if (simulationInterval) {
        clearInterval(simulationInterval);
        simulationInterval = null;
      }
      
      if (reconnectTimeout) {
        clearTimeout(reconnectTimeout);
        reconnectTimeout = null;
      }
      
      if (ws) {
        // Prevent an intentional close from triggering the auto-reconnect onclose handler.
        ws.onopen = null;
        ws.onmessage = null;
        ws.onerror = null;
        ws.onclose = null;
        ws.close();
        ws = null;
      }
      
      set({ isConnected: false });
    },
    
    getPrice: (asset: string) => {
      const prices = get().prices;
      return prices[asset] || prices[asset.replace('-PERP', '')] || 0;
    },
  };
});

// React hook wrapper
export function usePriceFeed() {
  const { connect, disconnect, getPrice, isConnected, prices } = usePriceFeedStore();
  return { connect, disconnect, getPrice, isConnected, prices };
}
