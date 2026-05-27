import { loadEnv } from "../config/env.js";
import { avatarUrlForUser, getOrCreateUser, getReferralStats, getUserByPrivyId, updateUsername, userHasAvatar, } from "../repositories/userRepository.js";
import { getWalletStats, countOpenHlPositions } from "./hlStats.js";
import { fetchUserBalance } from "./hyperliquid.js";
function resolvePublicBaseUrl() {
    const env = loadEnv();
    return env.API_PUBLIC_URL;
}
export async function ensureDbUser(user, referredByRefCode) {
    return getOrCreateUser({
        privyUserId: user.userId,
        walletAddress: user.walletAddress,
        referredByRefCode,
    });
}
export async function buildUserProfile(user, referredByRefCode) {
    const dbUser = await ensureDbUser(user, referredByRefCode);
    const [balanceRaw, hlStats, openPositions, referralStats] = await Promise.all([
        fetchUserBalance(user.walletAddress),
        getWalletStats(user.walletAddress),
        countOpenHlPositions(user.walletAddress),
        getReferralStats(dbUser.id),
    ]);
    const publicBaseUrl = resolvePublicBaseUrl();
    const profileImageUrl = userHasAvatar(dbUser)
        ? avatarUrlForUser(dbUser.id, publicBaseUrl)
        : null;
    const balance = {
        ...balanceRaw,
        realizedPnl: hlStats.realizedPnl,
        biggestWin: hlStats.biggestWin > 0 ? hlStats.biggestWin : null,
        biggestWinCollateral: null,
    };
    return {
        success: true,
        user: {
            userId: user.userId,
            walletAddress: user.walletAddress,
            username: dbUser.username ?? null,
            createdAt: dbUser.createdAt.getTime(),
            isNewUser: !dbUser.username,
            profileImageUrl,
        },
        balance,
        stats: {
            openPositions,
            totalTrades: hlStats.totalTrades,
            totalVolume: hlStats.totalVolume,
        },
        refCode: dbUser.refCode,
        referralStats,
        status: dbUser.status,
    };
}
export async function patchUserProfile(user, username) {
    await ensureDbUser(user);
    const updated = await updateUsername(user.userId, username);
    const publicBaseUrl = resolvePublicBaseUrl();
    return {
        success: true,
        message: "Profile updated",
        user: {
            userId: user.userId,
            walletAddress: updated.walletAddress,
            username: updated.username,
            createdAt: updated.createdAt.getTime(),
            isNewUser: !updated.username,
            profileImageUrl: userHasAvatar(updated)
                ? avatarUrlForUser(updated.id, publicBaseUrl)
                : null,
        },
    };
}
export async function getDbUserForAvatar(userId) {
    const byPrivy = await getUserByPrivyId(userId);
    if (byPrivy)
        return byPrivy;
    const { getUserById } = await import("../repositories/userRepository.js");
    return getUserById(userId);
}
//# sourceMappingURL=profileService.js.map