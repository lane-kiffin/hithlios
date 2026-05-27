import type { AuthenticatedUser } from "./privy.js";
export declare function ensureDbUser(user: AuthenticatedUser, referredByRefCode?: string): Promise<{
    status: string;
    id: string;
    privyUserId: string;
    walletAddress: string;
    username: string | null;
    profileImage: Buffer<ArrayBufferLike> | null;
    profileImageMime: string | null;
    refCode: string;
    referredById: string | null;
    createdAt: Date;
    updatedAt: Date;
}>;
export declare function buildUserProfile(user: AuthenticatedUser, referredByRefCode?: string): Promise<{
    success: boolean;
    user: {
        userId: string;
        walletAddress: string;
        username: string | null;
        createdAt: number;
        isNewUser: boolean;
        profileImageUrl: string | null;
    };
    balance: {
        realizedPnl: number;
        biggestWin: number | null;
        biggestWinCollateral: null;
        total: number;
        available: number;
        locked: number;
        unrealizedPnl: number;
    };
    stats: {
        openPositions: number;
        totalTrades: number;
        totalVolume: number;
    };
    refCode: string;
    referralStats: {
        directReferralCount: number;
        networkReferralCount: number;
    };
    status: string;
}>;
export declare function patchUserProfile(user: AuthenticatedUser, username: string): Promise<{
    success: boolean;
    message: string;
    user: {
        userId: string;
        walletAddress: string;
        username: string | null;
        createdAt: number;
        isNewUser: boolean;
        profileImageUrl: string | null;
    };
}>;
export declare function getDbUserForAvatar(userId: string): Promise<{
    status: string;
    id: string;
    privyUserId: string;
    walletAddress: string;
    username: string | null;
    profileImage: Buffer<ArrayBufferLike> | null;
    profileImageMime: string | null;
    refCode: string;
    referredById: string | null;
    createdAt: Date;
    updatedAt: Date;
} | undefined>;
