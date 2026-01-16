import { create } from 'zustand';

export type SpinPhase = 'idle' | 'spinning' | 'locked' | 'active' | 'closing' | 'recap';

export interface Trade {
  asset: string;
  leverage: string;
  side: 'LONG' | 'SHORT';
  entryPrice: number;
  betAmount: number;
  timestamp: number;
}

interface GameState {
  // User
  balance: number;
  betAmount: number;
  
  // Game state
  phase: SpinPhase;
  currentTrade: Trade | null;
  
  // Locks (during spin animation)
  lockedAsset: string | null;
  lockedLeverage: string | null;
  lockedSide: string | null;
  
  // Live trade
  currentPnl: number;
  elapsedTime: number;
  
  // Actions
  setBetAmount: (amount: number) => void;
  spin: () => void;
  closeTrade: () => void;
  reset: () => void;
}

// Random selection helpers
const ASSETS = ['BTC', 'ETH', 'SOL', 'DOGE'];
const LEVERAGES = ['500x', '600x', '700x', '800x', '900x', '1000x'];
const SIDES: ('LONG' | 'SHORT')[] = ['LONG', 'SHORT'];

const randomFrom = <T,>(arr: T[]): T => arr[Math.floor(Math.random() * arr.length)];

// Mock prices for demo
const MOCK_PRICES: Record<string, number> = {
  BTC: 97500,
  ETH: 3450,
  SOL: 195,
  DOGE: 0.38,
};

export const useGameStore = create<GameState>((set, get) => ({
  // Initial state
  balance: 2000,
  betAmount: 50,
  phase: 'idle',
  currentTrade: null,
  lockedAsset: null,
  lockedLeverage: null,
  lockedSide: null,
  currentPnl: 0,
  elapsedTime: 0,

  setBetAmount: (amount) => set({ betAmount: Math.max(1, Math.min(amount, get().balance)) }),

  spin: () => {
    const { betAmount, balance, phase } = get();
    if (phase !== 'idle' || betAmount > balance) return;

    // Start spinning
    set({ phase: 'spinning', lockedAsset: null, lockedLeverage: null, lockedSide: null });

    // Lock asset after 800ms
    setTimeout(() => {
      const asset = randomFrom(ASSETS);
      set({ lockedAsset: asset });

      // Lock leverage after another 600ms
      setTimeout(() => {
        const leverage = randomFrom(LEVERAGES);
        set({ lockedLeverage: leverage });

        // Lock side after another 600ms
        setTimeout(() => {
          const side = randomFrom(SIDES);
          set({ lockedSide: side });

          // Transition to active trade
          setTimeout(() => {
            const trade: Trade = {
              asset,
              leverage,
              side,
              entryPrice: MOCK_PRICES[asset],
              betAmount,
              timestamp: Date.now(),
            };

            set({
              phase: 'active',
              currentTrade: trade,
              balance: balance - betAmount,
              currentPnl: 0,
              elapsedTime: 0,
            });

            // Start simulating PnL changes
            startPnlSimulation();
          }, 400);
        }, 600);
      }, 600);
    }, 800);
  },

  closeTrade: () => {
    const { phase, currentPnl, balance, betAmount } = get();
    if (phase !== 'active') return;

    // Calculate final balance
    const finalBalance = balance + betAmount + currentPnl;

    set({
      phase: 'recap',
    });

    // After recap, go back to idle
    setTimeout(() => {
      set({
        phase: 'idle',
        currentTrade: null,
        lockedAsset: null,
        lockedLeverage: null,
        lockedSide: null,
        currentPnl: 0,
        elapsedTime: 0,
        balance: finalBalance,
      });
    }, 2000);
  },

  reset: () => set({
    phase: 'idle',
    currentTrade: null,
    lockedAsset: null,
    lockedLeverage: null,
    lockedSide: null,
    currentPnl: 0,
    elapsedTime: 0,
  }),
}));

// PnL simulation (for demo purposes)
let pnlInterval: number | null = null;

function startPnlSimulation() {
  if (pnlInterval) clearInterval(pnlInterval);

  pnlInterval = window.setInterval(() => {
    const state = useGameStore.getState();
    if (state.phase !== 'active') {
      if (pnlInterval) clearInterval(pnlInterval);
      return;
    }

    // Random walk PnL
    const change = (Math.random() - 0.48) * state.betAmount * 0.02;
    const newPnl = state.currentPnl + change;

    useGameStore.setState({
      currentPnl: newPnl,
      elapsedTime: state.elapsedTime + 0.1,
    });
  }, 100);
}

