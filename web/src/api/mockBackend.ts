// Mock backend for simulation mode
// Simulates the real backend API responses for testing without a server

import type {
  SpinResponse,
  CloseResponse,
  BalanceResponse,
  PositionsResponse,
  AddToPositionResponse,
  SellHalfResponse,
  Position,
  Asset,
  TradeDirection,
} from '../types';

// Simulation state
let mockBalance = 2000;
let mockPosition: Position | null = null;
let latestPrices: Record<Asset, number> = {
  PEPE: 0.000010,
  MOG: 0.000001,
  FARTCOIN: 0.01,
};

// Random helpers
const randomAsset = (): Asset => {
  const assets: Asset[] = ['PEPE', 'MOG', 'FARTCOIN'];
  return assets[Math.floor(Math.random() * assets.length)];
};

const randomDirection = (): TradeDirection => {
  return Math.random() > 0.5 ? 'LONG' : 'SHORT';
};

const randomLeverage = (): number => {
  // Meme leverage: 500–1000x
  const min = 500;
  const max = 1000;
  return Math.floor(min + Math.random() * (max - min + 1));
};

const randomPrice = (asset: Asset): number => {
  // Prefer latest live price from feed if available
  const live = latestPrices[asset];
  if (live && live > 0) return live;
  return latestPrices[asset];
};

// Simulated API delay
const delay = (ms: number) => new Promise(resolve => setTimeout(resolve, ms));

export const mockBackendAPI = {
  async fetchBalance(): Promise<BalanceResponse> {
    await delay(100);
    return {
      balance: {
        total: mockBalance + (mockPosition ? mockPosition.unrealizedPnl : 0),
        available: mockBalance,
        locked: mockPosition ? mockPosition.collateral || 0 : 0,
        unrealizedPnl: mockPosition ? mockPosition.unrealizedPnl : 0,
        realizedPnl: 0,
      },
      walletAddress: '0x1234...5678',
    };
  },

  async fetchPositions(): Promise<PositionsResponse> {
    await delay(100);
    return {
      positions: mockPosition ? [mockPosition] : [],
      count: mockPosition ? 1 : 0,
    };
  },

  async spin(collateral: number): Promise<SpinResponse> {
    await delay(300);
    
    if (mockBalance < collateral) {
      return {
        success: false,
        error: 'Insufficient balance',
      };
    }
    
    if (mockPosition) {
      return {
        success: false,
        error: 'Position already open',
      };
    }

    const asset = randomAsset();
    const direction = randomDirection();
    const leverage = randomLeverage();
    const entryPrice = randomPrice(asset);
    const positionId = `pos_${Date.now()}`;
    
    mockPosition = {
      positionId,
      market: `${asset}-PERP`,
      coin: asset,
      side: direction,
      size: (collateral * leverage) / entryPrice,
      leverage,
      entryPrice,
      currentPrice: entryPrice,
      notional: collateral * leverage,
      collateral,
      unrealizedPnl: 0,
      pnlPercent: 0,
      openedAt: Date.now(),
    };
    
    mockBalance -= collateral;
    
    console.log(`🎰 MOCK SPIN: ${direction} ${asset} @ $${entryPrice.toFixed(2)} with ${leverage}x`);
    
    return {
      success: true,
      message: 'Position opened',
      position: mockPosition,
      tradeOrPosition: {
        market: `${asset}-PERP`,
        direction,
        price: entryPrice,
        userLeverage: leverage,
      },
    };
  },

  async closePosition(positionId: string): Promise<CloseResponse> {
    await delay(200);
    
    if (!mockPosition || mockPosition.positionId !== positionId) {
      return {
        success: false,
        error: 'Position not found',
      };
    }
    
    const closePrice = mockPosition.currentPrice || mockPosition.entryPrice;
    const realizedPnl = mockPosition.unrealizedPnl;
    
    // Return collateral + PNL to balance
    mockBalance += (mockPosition.collateral || 0) + realizedPnl;
    
    const closedPosition = {
      positionId: mockPosition.positionId,
      market: mockPosition.market,
      side: mockPosition.side,
      size: mockPosition.size,
      entryPrice: mockPosition.entryPrice,
      closePrice,
      realizedPnl,
      status: 'closed',
    };
    
    console.log(`✅ MOCK CLOSE: PNL ${realizedPnl >= 0 ? '+' : ''}$${realizedPnl.toFixed(2)}`);
    
    mockPosition = null;
    
    return {
      success: true,
      message: 'Position closed',
      closedPosition,
    };
  },

  async addToPosition(positionId: string, additionalCollateral: number): Promise<AddToPositionResponse> {
    await delay(200);
    
    if (!mockPosition || mockPosition.positionId !== positionId) {
      return {
        success: false,
        error: 'Position not found',
      };
    }
    
    if (mockBalance < additionalCollateral) {
      return {
        success: false,
        error: 'Insufficient balance',
      };
    }
    
    const currentPrice = mockPosition.currentPrice || mockPosition.entryPrice;
    const leverage = mockPosition.leverage;
    const direction = mockPosition.side === 'LONG' ? 1 : -1;
    
    // Get existing collateral
    const oldCollateral = mockPosition.collateral || 0;
    
    // New add is a fresh sub-position at current price with same leverage
    // Keep the original entry price for the old portion, current price for new portion
    const oldNotional = mockPosition.notional || 0;
    const newNotional = additionalCollateral * leverage;
    const totalNotional = oldNotional + newNotional;
    const newTotalCollateral = oldCollateral + additionalCollateral;
    
    // Weighted average entry price
    const newEntryPrice = (mockPosition.entryPrice * oldCollateral + currentPrice * additionalCollateral) / newTotalCollateral;
    
    mockPosition = {
      ...mockPosition,
      collateral: newTotalCollateral,
      notional: totalNotional,
      entryPrice: newEntryPrice,
      currentPrice: currentPrice,
      size: totalNotional / currentPrice,
    };
    
    // Immediately recalculate PNL with new position state
    const priceChange = currentPrice - newEntryPrice;
    const pnl = (priceChange / newEntryPrice) * newTotalCollateral * leverage * direction;
    const cappedPnl = Math.max(-newTotalCollateral, pnl);
    
    mockPosition.unrealizedPnl = cappedPnl;
    mockPosition.pnlPercent = (cappedPnl / newTotalCollateral) * 100;
    
    mockBalance -= additionalCollateral;
    
    console.log(`➕ MOCK ADD: +$${additionalCollateral} at $${currentPrice.toFixed(8)} | New entry: $${newEntryPrice.toFixed(8)} | PNL: $${cappedPnl.toFixed(2)}`);
    
    return {
      success: true,
      message: 'Added to position',
      position: mockPosition,
    };
  },

  async sellHalf(positionId: string): Promise<SellHalfResponse> {
    await delay(200);
    
    if (!mockPosition || mockPosition.positionId !== positionId) {
      return {
        success: false,
        error: 'Position not found',
      };
    }
    
    const currentPrice = mockPosition.currentPrice || mockPosition.entryPrice;
    const direction = mockPosition.side === 'LONG' ? 1 : -1;
    const leverage = mockPosition.leverage;
    
    // Calculate current PNL before splitting
    const oldCollateral = mockPosition.collateral || 0;
    const priceChange = currentPrice - mockPosition.entryPrice;
    const totalPnl = (priceChange / mockPosition.entryPrice) * oldCollateral * leverage * direction;
    const cappedTotalPnl = Math.max(-oldCollateral, totalPnl);
    
    // Half the position
    const halfCollateral = oldCollateral / 2;
    const halfPnl = cappedTotalPnl / 2;
    const remainingCollateral = halfCollateral;
    const remainingPnl = cappedTotalPnl - halfPnl;
    
    // Update remaining position (entry price stays the same)
    mockPosition = {
      ...mockPosition,
      collateral: remainingCollateral,
      notional: (mockPosition.notional || 0) / 2,
      size: mockPosition.size / 2,
      unrealizedPnl: remainingPnl,
      pnlPercent: (remainingPnl / remainingCollateral) * 100,
    };
    
    // Return half collateral + half PNL to balance
    mockBalance += halfCollateral + halfPnl;
    
    console.log(`➗ MOCK SELL HALF: Released $${halfCollateral.toFixed(2)} + $${halfPnl.toFixed(2)} PNL | Remaining: $${remainingCollateral.toFixed(2)} collateral, $${remainingPnl.toFixed(2)} PNL`);
    
    return {
      success: true,
      message: 'Sold half',
      closedPortion: {
        size: mockPosition.size, // size after halving
        closePrice: currentPrice,
        realizedPnl: halfPnl,
        releasedCollateral: halfCollateral,
      },
      remainingPosition: mockPosition,
    };
  },

  // Helper to update simulated price (called by price feed simulation)
  updatePrice(asset: Asset, price: number) {
    latestPrices[asset] = price;
    if (!mockPosition || !mockPosition.market.startsWith(asset)) return;
    
    const priceChange = price - mockPosition.entryPrice;
    const direction = mockPosition.side === 'LONG' ? 1 : -1;
    const pnl = (priceChange / mockPosition.entryPrice) * (mockPosition.collateral || 0) * mockPosition.leverage * direction;
    const collateral = (mockPosition.collateral || 0);
    // Liquidation cap: -100% of collateral
    const cappedPnl = Math.max(-collateral, pnl);
    
    mockPosition = {
      ...mockPosition,
      currentPrice: price,
      unrealizedPnl: cappedPnl,
      pnlPercent: ((cappedPnl / (collateral || 1)) * 100),
    };
  },

  // Get current mock position for price simulation
  getPosition(): Position | null {
    return mockPosition;
  },

  // Reset mock state
  reset() {
    mockBalance = 2000;
    mockPosition = null;
  },
};

export type MockBackendAPI = typeof mockBackendAPI;

