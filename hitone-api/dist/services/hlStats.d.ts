export interface HlFill {
    coin: string;
    px: string;
    sz: string;
    side: string;
    time: number;
    startPosition: string;
    dir: string;
    closedPnl: string;
    hash: string;
    oid: number;
    crossed: boolean;
    fee: string;
    tid: number;
}
export interface WalletStats {
    totalTrades: number;
    totalVolume: number;
    realizedPnl: number;
    biggestWin: number;
}
export declare function getWalletStats(walletAddress: string): Promise<WalletStats>;
export interface HistoryTradeRecord {
    positionId: string;
    market: string;
    side: string;
    size: number;
    leverage: number;
    entryPrice: number;
    closePrice: number;
    realizedPnl: number;
    collateral: number;
    notional: number;
    openedAt: number;
    closedAt: number;
}
export declare function getWalletHistory(walletAddress: string, offset: number, limit: number): Promise<{
    trades: HistoryTradeRecord[];
    total: number;
}>;
export declare function clearHlStatsCache(): void;
export declare function getWalletRealizedPnl(walletAddress: string): Promise<number>;
export declare function countOpenHlPositions(walletAddress: string): Promise<number>;
