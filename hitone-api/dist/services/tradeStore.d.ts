export type TradeSide = "long" | "short";
export type PositionStatus = "open" | "closed";
export interface StoredPosition {
    positionId: string;
    userId: string;
    walletAddress: string;
    market: string;
    asset: string;
    side: TradeSide;
    size: number;
    leverage: number;
    entryPrice: number;
    collateral: number;
    notional: number;
    status: PositionStatus;
    openedAt: number;
    closedAt?: number;
    closePrice?: number;
    realizedPnl?: number;
    hlOid?: number;
}
export interface UserProfile {
    userId: string;
    walletAddress: string;
    username?: string;
    totalTrades: number;
    wins: number;
    losses: number;
    totalPnl: number;
    bestTrade: number;
    worstTrade: number;
}
export interface LeaderboardEntry {
    rank: number;
    userId: string;
    username: string;
    totalPnl: number;
    winRate: number;
    totalTrades: number;
}
declare class TradeStore {
    private positions;
    private positionsByUser;
    private profiles;
    createPosition(input: Omit<StoredPosition, "positionId" | "status" | "openedAt">): StoredPosition;
    getPosition(positionId: string): StoredPosition | undefined;
    updatePosition(positionId: string, patch: Partial<StoredPosition>): StoredPosition | undefined;
    listOpenPositions(userId: string): StoredPosition[];
    listHistory(userId: string, offset?: number, limit?: number): {
        trades: StoredPosition[];
        total: number;
    };
    recordClose(positionId: string, closePrice: number, realizedPnl: number): StoredPosition | undefined;
    adjustOpenPosition(positionId: string, patch: Pick<StoredPosition, "size" | "collateral" | "notional" | "leverage">): StoredPosition | undefined;
    getOrCreateProfile(userId: string, walletAddress: string): UserProfile;
    private updateProfileAfterClose;
    getLeaderboard(limit?: number): LeaderboardEntry[];
}
export declare const tradeStore: TradeStore;
export {};
