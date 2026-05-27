import type { UserRow } from "../db/schema.js";
export declare function validateUsername(username: string): string | null;
export declare function avatarUrlForUser(userId: string, baseUrl?: string): string | null;
export declare function userHasAvatar(user: UserRow): boolean;
export declare function getUserByPrivyId(privyUserId: string): Promise<UserRow | undefined>;
export declare function getUserById(userId: string): Promise<UserRow | undefined>;
export declare function getUserByRefCode(refCode: string): Promise<UserRow | undefined>;
export declare function getOrCreateUser(input: {
    privyUserId: string;
    walletAddress: string;
    referredByRefCode?: string;
}): Promise<UserRow>;
export declare function updateUsername(privyUserId: string, username: string): Promise<UserRow>;
export declare function validateProfileImage(buffer: Buffer, mimeType: string): string | null;
export declare function updateProfileImage(privyUserId: string, buffer: Buffer, mimeType: string): Promise<UserRow>;
export declare function getReferralStats(userId: string): Promise<{
    directReferralCount: number;
    networkReferralCount: number;
}>;
export declare function listLeaderboardUsers(limit: number, offset: number): Promise<{
    id: string;
    privyUserId: string;
    walletAddress: string;
    username: string | null;
    profileImage: Buffer<ArrayBufferLike> | null;
    profileImageMime: string | null;
    refCode: string;
    referredById: string | null;
    status: string;
    createdAt: Date;
    updatedAt: Date;
}[]>;
export declare function countLeaderboardUsers(): Promise<number>;
export declare function findUserByUsernameInsensitive(username: string): Promise<{
    id: string;
    privyUserId: string;
    walletAddress: string;
    username: string | null;
    profileImage: Buffer<ArrayBufferLike> | null;
    profileImageMime: string | null;
    refCode: string;
    referredById: string | null;
    status: string;
    createdAt: Date;
    updatedAt: Date;
}>;
export declare function ensureUsernameAvailable(username: string, privyUserId: string): Promise<void>;
