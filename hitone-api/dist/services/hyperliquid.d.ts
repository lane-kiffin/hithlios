import { authenticateRequest, type AuthenticatedUser } from "./privy.js";
import { type StoredPosition } from "./tradeStore.js";
export declare class TradingError extends Error {
    readonly statusCode: number;
    constructor(message: string, statusCode?: number);
}
interface AssetMeta {
    index: number;
    name: string;
    szDecimals: number;
    maxLeverage: number;
    onlyIsolated: boolean;
    markPx: number;
}
type HyperliquidSignature = {
    r: string;
    s: string;
    v: 27 | 28;
};
export declare function fetchUserBalance(walletAddress: string): Promise<{
    total: number;
    available: number;
    locked: number;
    unrealizedPnl: number;
    realizedPnl: number;
}>;
export declare function getPublicPrices(): Promise<Record<string, number>>;
export declare function getPublicMarkets(): Promise<string[]>;
export declare function validateOpenTrade(input: {
    asset: string;
    direction: "long" | "short";
    leverage: number;
    betAmount: number;
    markPrice?: number;
}): Promise<{
    assetMeta: AssetMeta;
    markPx: number;
    notional: number;
    size: number;
}>;
export declare function prepareOpenTrade(user: AuthenticatedUser, input: {
    asset: string;
    direction: "long" | "short";
    leverage: number;
    betAmount: number;
    markPrice?: number;
    dryRun?: boolean;
}): Promise<{
    dryRun: boolean;
    asset: string;
    direction: "long" | "short";
    leverage: number;
    betAmount: number;
    notional: number;
    size: number;
    markPrice: number;
    requestId?: undefined;
    expiresAt?: undefined;
    actions?: undefined;
    preview?: undefined;
} | {
    requestId: `${string}-${string}-${string}-${string}-${string}`;
    expiresAt: number;
    actions: {
        kind: string;
        typedData: {
            types: {
                EIP712Domain: {
                    name: string;
                    type: string;
                }[];
                Agent: {
                    name: string;
                    type: string;
                }[];
            };
            primaryType: "Agent";
            domain: {
                name: "Exchange";
                version: "1";
                chainId: 1337;
                verifyingContract: "0x0000000000000000000000000000000000000000";
            };
            message: {
                source: "a" | "b";
                connectionId: string;
            };
        };
    }[];
    preview: {
        asset: string;
        direction: "long" | "short";
        leverage: number;
        betAmount: number;
        notional: number;
        size: number;
        markPrice: number;
        limitPrice: string;
    };
    dryRun?: undefined;
    asset?: undefined;
    direction?: undefined;
    leverage?: undefined;
    betAmount?: undefined;
    notional?: undefined;
    size?: undefined;
    markPrice?: undefined;
}>;
export declare function submitPreparedOpenTrade(user: AuthenticatedUser, input: {
    requestId: string;
    signatures: [HyperliquidSignature, HyperliquidSignature];
}): Promise<{
    position: {
        positionId: string;
        market: string;
        side: string;
        size: number;
        leverage: number;
        entryPrice: number;
        currentPrice: number;
        notional: number;
        collateral: number;
        unrealizedPnl: number;
        pnlPercent: number;
        openedAt: number;
    };
    onChainConfirmed: boolean;
}>;
export declare function prepareCloseTrade(user: AuthenticatedUser, positionId: string, input: {
    markPrice?: number;
    dryRun?: boolean;
}): Promise<{
    dryRun: boolean;
    positionId: string;
    size: number;
    markPrice: number;
    requestId?: undefined;
    expiresAt?: undefined;
    action?: undefined;
    preview?: undefined;
} | {
    requestId: `${string}-${string}-${string}-${string}-${string}`;
    expiresAt: number;
    action: {
        kind: string;
        typedData: {
            types: {
                EIP712Domain: {
                    name: string;
                    type: string;
                }[];
                Agent: {
                    name: string;
                    type: string;
                }[];
            };
            primaryType: "Agent";
            domain: {
                name: "Exchange";
                version: "1";
                chainId: 1337;
                verifyingContract: "0x0000000000000000000000000000000000000000";
            };
            message: {
                source: "a" | "b";
                connectionId: string;
            };
        };
    };
    preview: {
        asset: string;
        size: number;
        markPrice: number;
        limitPrice: string;
    };
    dryRun?: undefined;
    positionId?: undefined;
    size?: undefined;
    markPrice?: undefined;
}>;
export declare function submitPreparedCloseTrade(user: AuthenticatedUser, input: {
    requestId: string;
    signature: HyperliquidSignature;
}): Promise<{
    closePrice: number;
    finalPnl: number;
    closedPosition: StoredPosition | undefined;
    onChainConfirmed: boolean;
}>;
export declare function prepareAddToPosition(user: AuthenticatedUser, positionId: string, input: {
    additionalBetAmount: number;
    markPrice?: number;
    dryRun?: boolean;
}): Promise<{
    dryRun: boolean;
    positionId: string;
    additionalBetAmount: number;
    additionalSize: number;
    markPrice: number;
    requestId?: undefined;
    expiresAt?: undefined;
    action?: undefined;
    preview?: undefined;
} | {
    requestId: `${string}-${string}-${string}-${string}-${string}`;
    expiresAt: number;
    action: {
        kind: string;
        typedData: {
            types: {
                EIP712Domain: {
                    name: string;
                    type: string;
                }[];
                Agent: {
                    name: string;
                    type: string;
                }[];
            };
            primaryType: "Agent";
            domain: {
                name: "Exchange";
                version: "1";
                chainId: 1337;
                verifyingContract: "0x0000000000000000000000000000000000000000";
            };
            message: {
                source: "a" | "b";
                connectionId: string;
            };
        };
    };
    preview: {
        asset: string;
        additionalBetAmount: number;
        additionalSize: number;
        markPrice: number;
        limitPrice: string;
    };
    dryRun?: undefined;
    positionId?: undefined;
    additionalBetAmount?: undefined;
    additionalSize?: undefined;
    markPrice?: undefined;
}>;
export declare function submitPreparedAddTrade(user: AuthenticatedUser, input: {
    requestId: string;
    signature: HyperliquidSignature;
}): Promise<{
    position: {
        positionId: string;
        market: string;
        side: string;
        size: number;
        leverage: number;
        entryPrice: number;
        currentPrice: number;
        notional: number;
        collateral: number;
        unrealizedPnl: number;
        pnlPercent: number;
        openedAt: number;
    } | undefined;
    onChainConfirmed: boolean;
}>;
export declare function prepareSellHalf(user: AuthenticatedUser, positionId: string, input: {
    markPrice?: number;
    dryRun?: boolean;
}): Promise<{
    dryRun: boolean;
    positionId: string;
    sellSize: number;
    markPrice: number;
    requestId?: undefined;
    expiresAt?: undefined;
    action?: undefined;
    preview?: undefined;
} | {
    requestId: `${string}-${string}-${string}-${string}-${string}`;
    expiresAt: number;
    action: {
        kind: string;
        typedData: {
            types: {
                EIP712Domain: {
                    name: string;
                    type: string;
                }[];
                Agent: {
                    name: string;
                    type: string;
                }[];
            };
            primaryType: "Agent";
            domain: {
                name: "Exchange";
                version: "1";
                chainId: 1337;
                verifyingContract: "0x0000000000000000000000000000000000000000";
            };
            message: {
                source: "a" | "b";
                connectionId: string;
            };
        };
    };
    preview: {
        asset: string;
        sellSize: number;
        markPrice: number;
        limitPrice: string;
    };
    dryRun?: undefined;
    positionId?: undefined;
    sellSize?: undefined;
    markPrice?: undefined;
}>;
export declare function submitPreparedSellHalf(user: AuthenticatedUser, input: {
    requestId: string;
    signature: HyperliquidSignature;
}): Promise<{
    closePrice: number;
    closedPortion: {
        size: number;
        closePrice: number;
        realizedPnl: number;
        releasedCollateral: number;
    };
    remainingPosition: {
        positionId: string;
        market: string;
        side: string;
        size: number;
        leverage: number;
        entryPrice: number;
        currentPrice: number;
        notional: number;
        collateral: number;
        unrealizedPnl: number;
        pnlPercent: number;
        openedAt: number;
    } | undefined;
    onChainConfirmed: boolean;
}>;
export declare function toPositionResponse(position: StoredPosition, currentPrice?: number, unrealizedPnl?: number, pnlPercent?: number): {
    positionId: string;
    market: string;
    side: string;
    size: number;
    leverage: number;
    entryPrice: number;
    currentPrice: number;
    notional: number;
    collateral: number;
    unrealizedPnl: number;
    pnlPercent: number;
    openedAt: number;
};
export declare function getUserBalance(user: AuthenticatedUser): Promise<{
    balance: {
        realizedPnl: number;
        biggestWin: number | null;
        biggestWinCollateral: null;
        total: number;
        available: number;
        locked: number;
        unrealizedPnl: number;
    };
}>;
export declare function getUserPositions(user: AuthenticatedUser): Promise<{
    positions: {
        positionId: string;
        market: string;
        side: string;
        size: number;
        leverage: number;
        entryPrice: number;
        currentPrice: number;
        notional: number;
        collateral: number;
        unrealizedPnl: number;
        pnlPercent: number;
        openedAt: number;
    }[];
    count: number;
}>;
export declare function getUserHistory(user: AuthenticatedUser, offset: number, limit: number): Promise<{
    trades: import("./hlStats.js").HistoryTradeRecord[];
    total: number;
    offset: number;
    limit: number;
}>;
export declare function getLeaderboard(limit: number, offset: number): Promise<{
    success: boolean;
    leaderboard: {
        rank: number;
        username: string | null;
        walletAddress: string;
        realizedPnl: number;
        totalTrades: number;
        totalVolume: number;
        profileImageUrl: string | null;
    }[];
    pagination: {
        limit: number;
        offset: number;
        total: number;
        hasMore: boolean;
    };
}>;
export { authenticateRequest };
