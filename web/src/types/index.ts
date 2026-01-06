// Type definitions matching the Swift app's data models

export type SpinProgress =
  | 'idle'
  | 'spinning'
  | 'assetLocked'
  | 'leverageLocked'
  | 'directionLocked'
  | 'complete'
  | 'revealing'
  | 'assetRevealed'
  | 'leverageRevealed'
  | 'directionRevealed'
  | 'fullyRevealed';

export type TradeDirection = 'LONG' | 'SHORT';

// Desktop web wheel assets
export type Asset = 'PEPE' | 'MOG' | 'FARTCOIN';

export type ChartMarkerType = 'buy' | 'sell';

export interface ChartMarker {
  id: string;
  type: ChartMarkerType;
  tickIndex: number;
  pnlValue: number;
}

export interface SubPosition {
  id: string;
  principal: number;
  entryPrice: number;
  timestamp: Date;
  coin: string;
  sizeMultiplier: number;
}

export interface MysteryTrade {
  id: string;
  betAmount: number;
  timestamp: Date;
  asset: Asset;
  leverage: string;       // Display leverage (e.g., "20x")
  actualLeverage: number; // Actual leverage from backend
  direction: TradeDirection;
  backendPositionId?: string;
}

// API Response Types (matching FRONTEND.md)

export interface UserProfile {
  userId: string;
  walletAddress: string;
  username?: string;
  createdAt: number;
  isNewUser?: boolean;
}

export interface Balance {
  total: number;
  available: number;
  locked: number;
  unrealizedPnl: number;
  realizedPnl: number;
  biggestWin?: number;
  biggestWinCollateral?: number;
}

export interface ProfileResponse {
  success: boolean;
  user: UserProfile;
  balance: Balance;
  stats: {
    openPositions: number;
    totalTrades: number;
    totalVolume: number;
  };
}

export interface BalanceResponse {
  balance: Balance;
  walletAddress: string;
}

export interface Position {
  positionId: string;
  market: string;
  coin?: string;
  side: TradeDirection;
  size: number;
  leverage: number;
  entryPrice: number;
  currentPrice?: number;
  notional?: number;
  collateral?: number;
  stopLossPrice?: number;
  liquidationPrice?: number;
  unrealizedPnl: number;
  pnlPercent?: number;
  openedAt?: number;
}

export interface PositionsResponse {
  positions: Position[];
  count: number;
}

export interface SpinResponse {
  success: boolean;
  message?: string;
  error?: string;
  onChainConfirmed?: boolean;
  position?: Position;
  tradeOrPosition?: {
    market: string;
    direction: TradeDirection;
    price: number;
    userLeverage: number;
  };
}

export interface CloseResponse {
  success: boolean;
  message?: string;
  error?: string;
  onChainConfirmed?: boolean;
  closedPosition?: {
    positionId: string;
    market: string;
    side: TradeDirection;
    size: number;
    entryPrice: number;
    closePrice?: number;
    realizedPnl?: number;
    status: string;
  };
  data?: {
    price: number;
  };
}

export interface AddToPositionResponse {
  success: boolean;
  message?: string;
  error?: string;
  onChainConfirmed?: boolean;
  position?: Position;
}

export interface SellHalfResponse {
  success: boolean;
  message?: string;
  error?: string;
  onChainConfirmed?: boolean;
  closedPortion?: {
    size: number;
    closePrice: number;
    realizedPnl: number;
    releasedCollateral: number;
  };
  remainingPosition?: Position;
}

export interface LeaderboardEntry {
  rank: number;
  username?: string;
  walletAddress: string;
  realizedPnl: number;
  totalTrades: number;
  totalVolume: number;
}

export interface LeaderboardResponse {
  success: boolean;
  leaderboard: LeaderboardEntry[];
  pagination: {
    limit: number;
    offset: number;
    total: number;
    hasMore: boolean;
  };
}

export interface TradeHistoryEntry {
  positionId: string;
  userId: string;
  market: string;
  side: TradeDirection;
  size: number;
  leverage: number;
  entryPrice: number;
  notional: number;
  collateral: number;
  stopLossPrice?: number;
  liquidationPrice?: number;
  unrealizedPnl: number;
  status: string;
  openedAt: number;
  closedAt?: number;
  closePrice?: number;
  realizedPnl?: number;
  lastUpdatedAt: number;
}

export interface HistoryResponse {
  trades: TradeHistoryEntry[];
  total: number;
  offset: number;
  limit: number;
}

// WebSocket message types
export interface PriceUpdateMessage {
  type: 'prices';
  data: Record<string, number>;
  timestamp: number;
}

export interface PositionClosedMessage {
  type: 'position_closed';
  data: {
    positionId: string;
    userId: string;
    market: string;
    side: TradeDirection;
    realizedPnl: number;
    reason: string;
  };
}

export type WebSocketMessage = PriceUpdateMessage | PositionClosedMessage | { type: 'pong' };

