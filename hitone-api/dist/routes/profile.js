import multipart from "@fastify/multipart";
import { z } from "zod";
import { requireAuth } from "../middleware/auth.js";
import { buildUserProfile, ensureDbUser, patchUserProfile, } from "../services/profileService.js";
import { updateProfileImage } from "../repositories/userRepository.js";
import { TradingError } from "../services/hyperliquid.js";
const patchProfileSchema = z.object({
    username: z.string().min(1),
});
function handleProfileError(error) {
    if (error instanceof TradingError) {
        return { statusCode: error.statusCode, body: { success: false, error: error.message } };
    }
    const message = error instanceof Error ? error.message : "Profile update failed";
    const statusCode = message.includes("taken") || message.includes("Username") ? 400 : 500;
    return { statusCode, body: { success: false, error: message } };
}
export async function profileRoutes(app) {
    await app.register(multipart, {
        limits: {
            fileSize: 2 * 1024 * 1024,
            files: 1,
        },
    });
    app.addHook("preHandler", requireAuth);
    app.get("/api/user/profile", async (request, reply) => {
        const query = request.query;
        const headerRef = request.headers["x-referral-code"];
        const referredByRefCode = query.ref ??
            (typeof headerRef === "string" ? headerRef : undefined);
        try {
            return await buildUserProfile(request.user, referredByRefCode);
        }
        catch (error) {
            const { statusCode, body } = handleProfileError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.patch("/api/user/profile", async (request, reply) => {
        const parsed = patchProfileSchema.safeParse(request.body ?? {});
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            return await patchUserProfile(request.user, parsed.data.username);
        }
        catch (error) {
            const { statusCode, body } = handleProfileError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/profile/image", async (request, reply) => {
        try {
            const file = await request.file();
            if (!file) {
                return reply.code(400).send({ success: false, error: "No image uploaded" });
            }
            const buffer = await file.toBuffer();
            const mimeType = file.mimetype || "application/octet-stream";
            await ensureDbUser(request.user);
            const updated = await updateProfileImage(request.user.userId, buffer, mimeType);
            const { loadEnv } = await import("../config/env.js");
            const { avatarUrlForUser, userHasAvatar } = await import("../repositories/userRepository.js");
            const env = loadEnv();
            return {
                success: true,
                message: "Profile image updated",
                profileImageUrl: userHasAvatar(updated)
                    ? avatarUrlForUser(updated.id, env.API_PUBLIC_URL)
                    : null,
            };
        }
        catch (error) {
            const { statusCode, body } = handleProfileError(error);
            return reply.code(statusCode).send(body);
        }
    });
}
//# sourceMappingURL=profile.js.map