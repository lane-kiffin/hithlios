// Game state store - matches Swift's SlotGameState

import { create } from 'zustand';
import { backendAPI } from '../api/backend';
import { mockBackendAPI } from '../api/mockBackend';
import { usePriceFeedStore } from '../hooks/usePriceFeed';
import { APP_CONFIG } from '../api/config';
import type {
  SpinProgress,
  MysteryTrade,
  SubPosition,
  ChartMarker,
  Asset,
} from '../types';

// Enable simulation mode - uses mock backend instead of real API
const SIMULATION_MODE = true;

// Use mock or real backend based on mode
const api = SIMULATION_MODE ? mockBackendAPI : backendAPI;

// Helper to generate unique IDs
const generateId = () => Math.random().toString(36).substr(2, 9);

// Delay helper
const delay = (ms: number) => new Promise(resolve => setTimeout(resolve, ms));

interface GameState {
  // Balance & Betting
  balance: number;
  betAmount: number;
  
  // Spin State
  isSpinning: boolean;
  isClosing: boolean;
  spinProgress: SpinProgress;
  currentTrade: MysteryTrade | null;
  
  // PNL State
  currentPNL: number;
  currentPNLPercent: number;
  finalPNL: number;
  realizedPNL: number;
  realizedPrincipal: number;
  
  // Position State
  currentPrincipal: number;
  subPositions: SubPosition[];
  entryPrice: number;
  closePrice: number;
  closeTime: Date | null;
  
  // Trade Tracking
  totalBuys: number;
  totalBuyAmount: number;
  totalSells: number;
  totalSellAmount: number;
  
  // IDs & References
  activeTradeId: string | null;
  backendPositionId: string | null;
  tradeError: string | null;
  
  // Loading States
  isAddingToPosition: boolean;
  isSellingHalf: boolean;
  
  // Chart Data
  pendingOverlayText: string | null;
  pendingOverlayType: 'buy' | 'sell';
  chartMarkers: ChartMarker[];
  chartTickCount: number;
  tickHistory: number[];
  
  // Computed
  hasActiveTrade: boolean;
  isRevealing: boolean;
  
  // Actions
  setBetAmount: (amount: number) => void;
  placeBet: () => Promise<void>;
  closePosition: () => Promise<void>;
  doubleDown: () => Promise<void>;
  sellHalf: () => Promise<void>;
  resetForNewSpin: () => void;
  updatePNL: (pnl: number, pnlPercent: number) => void;
  updateBalance: (balance: number) => void;
  addTickToHistory: (value: number) => void;
  setChartTickCount: (count: number) => void;
  restoreOpenPosition: () => Promise<void>;
  syncFromBackend: () => Promise<void>;
  clearOverlay: () => void;
}

export const useGameStore = create<GameState>((set, get) => ({
  // Initial state
  balance: 0,
  betAmount: 10,
  isSpinning: false,
  isClosing: false,
  spinProgress: 'idle',
  currentTrade: null,
  currentPNL: 0,
  currentPNLPercent: 0,
  finalPNL: 0,
  realizedPNL: 0,
  realizedPrincipal: 0,
  currentPrincipal: 0,
  subPositions: [],
  entryPrice: 0,
  closePrice: 0,
  closeTime: null,
  totalBuys: 1,
  totalBuyAmount: 0,
  totalSells: 0,
  totalSellAmount: 0,
  activeTradeId: null,
  backendPositionId: null,
  tradeError: null,
  isAddingToPosition: false,
  isSellingHalf: false,
  pendingOverlayText: null,
  pendingOverlayType: 'buy',
  chartMarkers: [],
  chartTickCount: 0,
  tickHistory: [],
  
  // Computed getters
  get hasActiveTrade() {
    const state = get();
    return (
      state.currentTrade !== null &&
      ['complete', 'revealing', 'assetRevealed', 'leverageRevealed', 'directionRevealed'].includes(state.spinProgress)
    );
  },
  
  get isRevealing() {
    const state = get();
    return ['revealing', 'assetRevealed', 'leverageRevealed', 'directionRevealed'].includes(state.spinProgress);
  },

  // Actions
  setBetAmount: (amount) => set({ betAmount: amount }),

  placeBet: async () => {
    const state = get();
    console.log('🎲 placeBet called!', {
      isSpinning: state.isSpinning,
      hasActiveTrade: state.hasActiveTrade,
      currentTrade: !!state.currentTrade,
      spinProgress: state.spinProgress,
      isClosing: state.isClosing,
    });
    if (state.isSpinning || state.hasActiveTrade) {
      console.log('🚫 placeBet blocked - active trade or spinning');
      return;
    }
    console.log('✅ placeBet proceeding...');
    
    try {
      // Check balance first
      const balanceResponse = await api.fetchBalance();
      if (balanceResponse.balance.available < state.betAmount) {
        set({ tradeError: `Insufficient balance. Available: $${balanceResponse.balance.available.toFixed(2)}` });
        return;
      }
      
      set({
        isSpinning: true,
        spinProgress: 'spinning',
        tradeError: null,
        currentPrincipal: state.betAmount,
        subPositions: [],
        totalBuys: 1,
        totalBuyAmount: state.betAmount,
        totalSells: 0,
        totalSellAmount: 0,
        realizedPNL: 0,
        realizedPrincipal: 0,
        chartMarkers: [],
        chartTickCount: 0,
        tickHistory: [],
      });
      
      // Call backend
      const response = await api.spin(state.betAmount);
      
      if (!response.success || !response.tradeOrPosition) {
        throw new Error(response.error || 'Spin failed');
      }
      
      const trade = response.tradeOrPosition;
      const asset = trade.market.replace('-PERP', '') as Asset;
      const entryPrice = response.position?.entryPrice || trade.price;
      const leverageInt = Math.round(trade.userLeverage);
      
      const mysteryTrade: MysteryTrade = {
        id: generateId(),
        betAmount: state.betAmount,
        timestamp: new Date(),
        asset,
        leverage: `${leverageInt}x`,
        actualLeverage: trade.userLeverage,
        direction: trade.direction,
        backendPositionId: response.position?.positionId,
      };
      
      const backendCollateral = response.position?.collateral ||
        (response.position?.notional ? response.position.notional / trade.userLeverage : state.betAmount);
      
      const firstPosition: SubPosition = {
        id: generateId(),
        principal: backendCollateral,
        entryPrice,
        timestamp: new Date(),
        coin: asset,
        sizeMultiplier: 1.0,
      };
      
      // Update balance
      const newBalanceResponse = await api.fetchBalance().catch(() => null);
      
      set({
        currentTrade: mysteryTrade,
        backendPositionId: response.position?.positionId || asset,
        entryPrice,
        subPositions: [firstPosition],
        currentPrincipal: backendCollateral,
        totalBuyAmount: state.betAmount,
        chartMarkers: [{ id: generateId(), type: 'buy', tickIndex: 0, pnlValue: 0 }],
        balance: newBalanceResponse?.balance.available || state.balance - state.betAmount,
      });
      
      console.log(`✅ SPIN: ${trade.direction} ${asset} @ $${trade.price} with ${leverageInt}x`);
      
      // Animate slot locks
      await delay(APP_CONFIG.SLOT_LOCK_DELAYS.asset);
      set({ spinProgress: 'assetLocked' });
      
      await delay(APP_CONFIG.SLOT_LOCK_DELAYS.leverage);
      set({ spinProgress: 'leverageLocked' });
      
      await delay(APP_CONFIG.SLOT_LOCK_DELAYS.direction);
      set({ spinProgress: 'directionLocked' });
      
      await delay(APP_CONFIG.SLOT_LOCK_DELAYS.complete);
      set({
        spinProgress: 'complete',
        isSpinning: false,
        activeTradeId: response.position?.positionId,
      });
      
    } catch (error) {
      console.error('❌ Spin failed:', error);
      set({
        tradeError: error instanceof Error ? error.message : 'Spin failed',
        isSpinning: false,
        spinProgress: 'idle',
      });
    }
  },

  closePosition: async () => {
    const state = get();
    if (!state.currentTrade || state.isClosing) return;
    
    set({ isClosing: true });
    
    try {
      const positionId = state.backendPositionId || state.currentTrade.backendPositionId;
      
      if (positionId) {
        const response = await api.closePosition(positionId);
        
        if (response.success) {
          const closePrice = response.closedPosition?.closePrice ||
            usePriceFeedStore.getState().getPrice(state.currentTrade.asset);
          const finalPnl = response.closedPosition?.realizedPnl ?? state.currentPNL;
          
          set({ closePrice, finalPNL: finalPnl });
          
          // Update balance
          const balanceResponse = await api.fetchBalance().catch(() => null);
          if (balanceResponse) {
            set({ balance: balanceResponse.balance.available });
          }
        } else {
          set({
            closePrice: usePriceFeedStore.getState().getPrice(state.currentTrade.asset),
            finalPNL: state.currentPNL,
          });
        }
      } else {
        set({
          closePrice: usePriceFeedStore.getState().getPrice(state.currentTrade.asset),
          finalPNL: state.currentPNL,
        });
      }
      
      set({ closeTime: new Date() });
      
      // Animate reveal
      set({ spinProgress: 'revealing' });
      
      await delay(APP_CONFIG.REVEAL_DELAYS.asset);
      set({ spinProgress: 'assetRevealed' });
      
      await delay(APP_CONFIG.REVEAL_DELAYS.leverage);
      set({ spinProgress: 'leverageRevealed' });
      
      await delay(APP_CONFIG.REVEAL_DELAYS.direction);
      set({ spinProgress: 'directionRevealed', activeTradeId: null });
      
    } catch (error) {
      console.error('❌ Close failed:', error);
      set({
        closePrice: usePriceFeedStore.getState().getPrice(state.currentTrade?.asset || 'BTC'),
        finalPNL: state.currentPNL,
        closeTime: new Date(),
      });
    }
  },

  doubleDown: async () => {
    const state = get();
    if (!state.currentTrade || !state.backendPositionId) return;
    if (state.balance < state.betAmount) {
      set({ tradeError: 'Insufficient balance for double' });
      return;
    }
    
    set({ isAddingToPosition: true });
    
    try {
      const response = await api.addToPosition(state.backendPositionId, state.betAmount);
      
      if (response.success && response.position) {
        const asset = response.position.market.replace('-PERP', '');
        const newEntryPrice = response.position.entryPrice;
        const totalCollateral = response.position.collateral ||
          (response.position.notional ? response.position.notional / response.position.leverage : state.currentPrincipal + state.betAmount);
        
        // Consolidate into single position
        const consolidatedPosition: SubPosition = {
          id: generateId(),
          principal: totalCollateral,
          entryPrice: newEntryPrice,
          timestamp: new Date(),
          coin: asset,
          sizeMultiplier: 1.0,
        };
        
        // Calculate normalized PNL for marker
        const normalizedPNL = Math.max(-1, Math.min(1, state.currentPNL / Math.max(state.currentPrincipal * 0.25, 1)));
        
        // Get updated PNL from response
        const newPnl = response.position.unrealizedPnl ?? state.currentPNL;
        const newPnlPercent = response.position.pnlPercent ?? (newPnl / totalCollateral) * 100;
        
        set({
          subPositions: [consolidatedPosition],
          currentPrincipal: totalCollateral,
          currentPNL: newPnl,
          currentPNLPercent: newPnlPercent,
          totalBuys: state.totalBuys + 1,
          totalBuyAmount: state.totalBuyAmount + state.betAmount,
          entryPrice: newEntryPrice,
          backendPositionId: response.position.positionId || state.backendPositionId,
          chartMarkers: [...state.chartMarkers, {
            id: generateId(),
            type: 'buy',
            tickIndex: state.chartTickCount,
            pnlValue: normalizedPNL,
          }],
          pendingOverlayText: `+$${state.betAmount.toFixed(0)}`,
          pendingOverlayType: 'buy',
        });
        
        // Update balance
        const balanceResponse = await api.fetchBalance().catch(() => null);
        if (balanceResponse) {
          set({ balance: balanceResponse.balance.available });
        }
      } else {
        set({ tradeError: response.error || 'Failed to add to position' });
      }
    } catch (error) {
      set({ tradeError: error instanceof Error ? error.message : 'Failed to add to position' });
    }
    
    set({ isAddingToPosition: false });
  },

  sellHalf: async () => {
    const state = get();
    if (!state.currentTrade || !state.backendPositionId) return;
    
    set({ isSellingHalf: true });
    
    try {
      const response = await api.sellHalf(state.backendPositionId);
      
      if (response.success && response.remainingPosition) {
        const remainingCollateral = response.remainingPosition.collateral || state.currentPrincipal * 0.5;
        const realizedPnlFromSale = response.closedPortion?.realizedPnl || 0;
        const releasedCollateral = response.closedPortion?.releasedCollateral || state.currentPrincipal * 0.5;
        
        // Update sub positions (halve each)
        const newSubPositions = state.subPositions.map(pos => ({
          ...pos,
          id: generateId(),
          sizeMultiplier: pos.sizeMultiplier * 0.5,
        }));
        
        const normalizedPNL = Math.max(-1, Math.min(1, state.currentPNL / Math.max(state.currentPrincipal * 0.25, 1)));
        
        // Get updated PNL from remaining position
        const newPnl = response.remainingPosition.unrealizedPnl ?? state.currentPNL * 0.5;
        const newPnlPercent = response.remainingPosition.pnlPercent ?? (newPnl / remainingCollateral) * 100;
        
        set({
          subPositions: newSubPositions,
          currentPrincipal: remainingCollateral,
          currentPNL: newPnl,
          currentPNLPercent: newPnlPercent,
          backendPositionId: response.remainingPosition.positionId || state.backendPositionId,
          realizedPNL: state.realizedPNL + realizedPnlFromSale,
          realizedPrincipal: state.realizedPrincipal + releasedCollateral,
          totalSells: state.totalSells + 1,
          totalSellAmount: state.totalSellAmount + releasedCollateral,
          chartMarkers: [...state.chartMarkers, {
            id: generateId(),
            type: 'sell',
            tickIndex: state.chartTickCount,
            pnlValue: normalizedPNL,
          }],
          pendingOverlayText: `-$${releasedCollateral.toFixed(0)}`,
          pendingOverlayType: 'sell',
        });
        
        // Update balance
        const balanceResponse = await api.fetchBalance().catch(() => null);
        if (balanceResponse) {
          set({ balance: balanceResponse.balance.available });
        }
      } else {
        set({ tradeError: response.error || 'Failed to sell half' });
      }
    } catch (error) {
      set({ tradeError: error instanceof Error ? error.message : 'Failed to sell half' });
    }
    
    set({ isSellingHalf: false });
  },

  resetForNewSpin: () => {
    set({
      currentTrade: null,
      currentPNL: 0,
      currentPNLPercent: 0,
      finalPNL: 0,
      currentPrincipal: 0,
      subPositions: [],
      chartMarkers: [],
      chartTickCount: 0,
      tickHistory: [],
      realizedPNL: 0,
      realizedPrincipal: 0,
      isClosing: false,
      spinProgress: 'idle',
      totalBuys: 1,
      totalBuyAmount: 0,
      totalSells: 0,
      totalSellAmount: 0,
      activeTradeId: null,
      backendPositionId: null,
      tradeError: null,
      pendingOverlayText: null,
    });
    
    // Refresh balance
    api.fetchBalance().then(response => {
      set({ balance: response.balance.available });
    }).catch(console.error);
  },

  updatePNL: (pnl, pnlPercent) => {
    const state = get();
    const collateral = state.currentPrincipal || 0;

    // Liquidation rules: cap at -100% collateral.
    const cappedPnl = collateral > 0 ? Math.max(-collateral, pnl) : pnl;
    const cappedPercent = Math.max(-100, pnlPercent);

    set({ currentPNL: cappedPnl, currentPNLPercent: cappedPercent });

    // Auto-liquidate at -100% (trades still simulated).
    if (state.currentTrade && !state.isClosing && collateral > 0 && cappedPercent <= -100) {
      // Kick off close flow (reveal recap etc).
      void get().closePosition();
    }
  },

  updateBalance: (balance) => set({ balance }),

  addTickToHistory: (value) => set((state) => ({
    tickHistory: [...state.tickHistory, value],
  })),

  setChartTickCount: (count) => set({ chartTickCount: count }),

  clearOverlay: () => set({ pendingOverlayText: null }),

  restoreOpenPosition: async () => {
    const state = get();
    if (state.currentTrade || state.isSpinning || state.spinProgress !== 'idle') {
      return;
    }
    
    try {
      const response = await api.fetchPositions();
      const position = response.positions[0];
      
      if (!position) {
        console.log('✅ No open positions to restore');
        return;
      }
      
      console.log(`🔄 Restoring: ${position.market} ${position.side}`);
      
      const asset = position.market.replace('-PERP', '') as Asset;
      const leverageInt = Math.round(position.leverage);
      const betAmount = position.collateral || (position.notional || 0) / position.leverage;
      const timestamp = position.openedAt
        ? new Date(position.openedAt)
        : new Date();
      
      const restoredTrade: MysteryTrade = {
        id: generateId(),
        betAmount,
        timestamp,
        asset,
        leverage: `${leverageInt}x`,
        actualLeverage: position.leverage,
        direction: position.side,
        backendPositionId: position.positionId,
      };
      
      set({
        currentTrade: restoredTrade,
        backendPositionId: position.positionId,
        activeTradeId: position.positionId,
        entryPrice: position.entryPrice,
        currentPNL: position.unrealizedPnl,
        currentPNLPercent: position.pnlPercent || 0,
        currentPrincipal: betAmount,
        betAmount,
        totalBuyAmount: betAmount,
        subPositions: [{
          id: generateId(),
          principal: betAmount,
          entryPrice: position.entryPrice,
          timestamp,
          coin: asset,
          sizeMultiplier: 1.0,
        }],
        spinProgress: 'complete',
      });
      
      console.log(`✅ Position restored: ${asset} ${position.side} @ $${position.entryPrice.toFixed(2)}`);
      
    } catch (error) {
      console.error('⚠️ Failed to restore position:', error);
    }
  },

  syncFromBackend: async () => {
    const state = get();
    if (!state.currentTrade || state.isClosing) return;
    
    try {
      const response = await api.fetchPositions();
      const position = response.positions.find(p =>
        p.positionId === state.backendPositionId ||
        p.market.includes(state.currentTrade!.asset)
      );
      
      if (position) {
        set({
          currentPNL: position.unrealizedPnl,
          currentPNLPercent: position.pnlPercent || (position.unrealizedPnl / state.currentPrincipal) * 100,
        });
        
        const principal = position.collateral ||
          (position.notional && position.leverage ? position.notional / position.leverage : state.currentPrincipal);
        if (principal < 1000) {
          set({ currentPrincipal: principal });
        }
      }
    } catch (error) {
      console.error('Sync failed:', error);
    }
  },
}));

