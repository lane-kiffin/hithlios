import Fastify from "fastify";
import cors from "@fastify/cors";
import { loadEnv } from "./config/env.js";
import { getDb } from "./db/index.js";
import { publicRoutes } from "./routes/public.js";
import { userRoutes, tradeRoutes, leaderboardRoutes } from "./routes/trades.js";
import { profileRoutes } from "./routes/profile.js";
import { avatarRoutes, assertDatabaseConfigured } from "./routes/avatar.js";
async function main() {
    const env = loadEnv();
    assertDatabaseConfigured();
    if (env.DATABASE_URL) {
        getDb();
        console.log("✅ Database connected");
    }
    else if (env.NODE_ENV !== "test") {
        console.warn("⚠️ DATABASE_URL not set — profile features will fail at runtime");
    }
    const app = Fastify({
        logger: env.NODE_ENV !== "test",
    });
    await app.register(cors, { origin: true });
    await app.register(publicRoutes);
    await app.register(avatarRoutes);
    await app.register(profileRoutes);
    await app.register(userRoutes);
    await app.register(tradeRoutes);
    await app.register(leaderboardRoutes);
    app.setErrorHandler((error, _request, reply) => {
        app.log.error(error);
        reply.code(500).send({
            success: false,
            error: error instanceof Error ? error.message : "Internal server error",
        });
    });
    const port = env.PORT;
    await app.listen({ port, host: "0.0.0.0" });
    console.log(`🚀 Hit One API listening on http://0.0.0.0:${port}`);
}
main().catch((error) => {
    console.error("Failed to start server:", error);
    process.exit(1);
});
//# sourceMappingURL=server.js.map