import { loadEnv } from "../config/env.js";
import { getDbUserForAvatar } from "../services/profileService.js";
export async function avatarRoutes(app) {
    app.get("/api/users/:userId/avatar", async (request, reply) => {
        const { userId } = request.params;
        const user = await getDbUserForAvatar(userId);
        if (!user?.profileImage || user.profileImage.length === 0) {
            return reply.code(404).send({ success: false, error: "Avatar not found" });
        }
        const mime = user.profileImageMime ?? "image/jpeg";
        return reply
            .header("Content-Type", mime)
            .header("Cache-Control", "public, max-age=86400")
            .send(Buffer.from(user.profileImage));
    });
}
export function assertDatabaseConfigured() {
    const env = loadEnv();
    if (env.NODE_ENV === "production" && !env.DATABASE_URL) {
        throw new Error("DATABASE_URL is required in production");
    }
}
//# sourceMappingURL=avatar.js.map