import { loadEnv } from "../config/env.js";
import { checkPrivyCredentials } from "../services/privy.js";
import { getPublicMarkets, getPublicPrices, } from "../services/hyperliquid.js";
export async function publicRoutes(app) {
    const env = loadEnv();
    app.get("/api/health", async () => {
        let pricesHealthy = true;
        let markets = [];
        const privy = await checkPrivyCredentials();
        try {
            const prices = await getPublicPrices();
            const now = Date.now();
            markets = Object.entries(prices)
                .filter(([key]) => key.endsWith("-PERP"))
                .slice(0, 20)
                .map(([market, price]) => ({
                market,
                price,
                healthy: price > 0,
                stale: false,
                ageMs: 0,
            }));
            pricesHealthy = markets.every((m) => m.healthy);
        }
        catch {
            pricesHealthy = false;
        }
        return {
            status: pricesHealthy && privy.ok ? "ok" : "degraded",
            message: pricesHealthy && privy.ok
                ? "Hit One API is healthy"
                : "One or more dependencies are degraded",
            version: "0.1.0",
            environment: env.HYPERLIQUID_TESTNET ? "testnet" : "mainnet",
            privy: {
                ok: privy.ok,
                appIdPrefix: privy.appIdPrefix,
                secretLength: privy.secretLength,
                detail: privy.detail,
            },
            prices: {
                healthy: pricesHealthy,
                markets,
            },
        };
    });
    app.get("/api/prices", async () => {
        const prices = await getPublicPrices();
        return {
            prices,
            timestamp: Date.now(),
        };
    });
    app.get("/api/markets", async () => {
        const markets = await getPublicMarkets();
        return { markets };
    });
    app.post("/api/trade/validate", async (request) => {
        const body = request.body;
        const { validateOpenTrade } = await import("../services/hyperliquid.js");
        const result = await validateOpenTrade({
            asset: body.asset ?? "BTC",
            direction: (body.direction ?? "long").toLowerCase(),
            leverage: Number(body.leverage ?? 1),
            betAmount: Number(body.betAmount ?? 1),
        });
        return {
            success: true,
            validation: result,
        };
    });
}
//# sourceMappingURL=public.js.map