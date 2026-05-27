import { randomBytes } from "node:crypto";
import { count, eq, isNotNull, sql } from "drizzle-orm";
import { getDb, schema } from "../db/index.js";
const REF_CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const USERNAME_PATTERN = /^[a-zA-Z0-9_]{3,20}$/;
const MAX_IMAGE_BYTES = 2 * 1024 * 1024;
const ALLOWED_IMAGE_MIMES = new Set(["image/jpeg", "image/png", "image/webp"]);
function generateRefCode() {
    const bytes = randomBytes(6);
    let code = "";
    for (let i = 0; i < 6; i++) {
        code += REF_CODE_CHARS[bytes[i] % REF_CODE_CHARS.length];
    }
    return code;
}
export function validateUsername(username) {
    const trimmed = username.trim();
    if (!USERNAME_PATTERN.test(trimmed)) {
        return "Username must be 3-20 characters and contain only letters, numbers, or underscores";
    }
    return null;
}
export function avatarUrlForUser(userId, baseUrl) {
    if (!baseUrl)
        return `/api/users/${userId}/avatar`;
    return `${baseUrl.replace(/\/$/, "")}/api/users/${userId}/avatar`;
}
export function userHasAvatar(user) {
    return Boolean(user.profileImage && user.profileImage.length > 0);
}
export async function getUserByPrivyId(privyUserId) {
    const db = getDb();
    const rows = await db
        .select()
        .from(schema.users)
        .where(eq(schema.users.privyUserId, privyUserId))
        .limit(1);
    return rows[0];
}
export async function getUserById(userId) {
    const db = getDb();
    const rows = await db
        .select()
        .from(schema.users)
        .where(eq(schema.users.id, userId))
        .limit(1);
    return rows[0];
}
export async function getUserByRefCode(refCode) {
    const db = getDb();
    const normalized = refCode.trim().toUpperCase();
    const rows = await db
        .select()
        .from(schema.users)
        .where(eq(schema.users.refCode, normalized))
        .limit(1);
    return rows[0];
}
async function createUniqueRefCode() {
    const db = getDb();
    for (let attempt = 0; attempt < 20; attempt++) {
        const refCode = generateRefCode();
        const existing = await getUserByRefCode(refCode);
        if (!existing)
            return refCode;
    }
    throw new Error("Failed to generate unique referral code");
}
export async function getOrCreateUser(input) {
    const existing = await getUserByPrivyId(input.privyUserId);
    if (existing) {
        if (input.walletAddress &&
            existing.walletAddress.toLowerCase() !== input.walletAddress.toLowerCase()) {
            const db = getDb();
            const [updated] = await db
                .update(schema.users)
                .set({
                walletAddress: input.walletAddress,
                updatedAt: new Date(),
            })
                .where(eq(schema.users.id, existing.id))
                .returning();
            return updated ?? existing;
        }
        return existing;
    }
    let referredById;
    if (input.referredByRefCode) {
        const referrer = await getUserByRefCode(input.referredByRefCode);
        if (referrer) {
            referredById = referrer.id;
        }
    }
    const db = getDb();
    const refCode = await createUniqueRefCode();
    const [created] = await db
        .insert(schema.users)
        .values({
        privyUserId: input.privyUserId,
        walletAddress: input.walletAddress,
        refCode,
        referredById,
        status: "active",
    })
        .returning();
    if (!created) {
        throw new Error("Failed to create user");
    }
    return created;
}
export async function updateUsername(privyUserId, username) {
    const validationError = validateUsername(username);
    if (validationError) {
        throw new Error(validationError);
    }
    const db = getDb();
    const trimmed = username.trim();
    try {
        const [updated] = await db
            .update(schema.users)
            .set({ username: trimmed, updatedAt: new Date() })
            .where(eq(schema.users.privyUserId, privyUserId))
            .returning();
        if (!updated) {
            throw new Error("User not found");
        }
        return updated;
    }
    catch (error) {
        if (error instanceof Error && error.message.includes("unique")) {
            throw new Error("Username is already taken");
        }
        throw error;
    }
}
export function validateProfileImage(buffer, mimeType) {
    if (!ALLOWED_IMAGE_MIMES.has(mimeType)) {
        return "Image must be JPEG, PNG, or WebP";
    }
    if (buffer.length === 0) {
        return "Image file is empty";
    }
    if (buffer.length > MAX_IMAGE_BYTES) {
        return "Image must be 2 MB or smaller";
    }
    return null;
}
export async function updateProfileImage(privyUserId, buffer, mimeType) {
    const validationError = validateProfileImage(buffer, mimeType);
    if (validationError) {
        throw new Error(validationError);
    }
    const db = getDb();
    const [updated] = await db
        .update(schema.users)
        .set({
        profileImage: buffer,
        profileImageMime: mimeType,
        updatedAt: new Date(),
    })
        .where(eq(schema.users.privyUserId, privyUserId))
        .returning();
    if (!updated) {
        throw new Error("User not found");
    }
    return updated;
}
export async function getReferralStats(userId) {
    const db = getDb();
    const [direct] = await db
        .select({ count: count() })
        .from(schema.users)
        .where(eq(schema.users.referredById, userId));
    return {
        directReferralCount: Number(direct?.count ?? 0),
        networkReferralCount: 0,
    };
}
export async function listLeaderboardUsers(limit, offset) {
    const db = getDb();
    return db
        .select()
        .from(schema.users)
        .where(isNotNull(schema.users.username))
        .orderBy(sql `${schema.users.createdAt} asc`)
        .limit(limit)
        .offset(offset);
}
export async function countLeaderboardUsers() {
    const db = getDb();
    const [row] = await db
        .select({ count: count() })
        .from(schema.users)
        .where(isNotNull(schema.users.username));
    return Number(row?.count ?? 0);
}
export async function findUserByUsernameInsensitive(username) {
    const db = getDb();
    const rows = await db
        .select()
        .from(schema.users)
        .where(sql `lower(${schema.users.username}) = lower(${username})`)
        .limit(1);
    return rows[0];
}
export async function ensureUsernameAvailable(username, privyUserId) {
    const existing = await findUserByUsernameInsensitive(username);
    if (existing && existing.privyUserId !== privyUserId) {
        throw new Error("Username is already taken");
    }
}
//# sourceMappingURL=userRepository.js.map