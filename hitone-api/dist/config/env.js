import { z } from "zod";
function normalizeSecret(value) {
    let normalized = value.trim();
    if ((normalized.startsWith('"') && normalized.endsWith('"')) ||
        (normalized.startsWith("'") && normalized.endsWith("'"))) {
        normalized = normalized.slice(1, -1).trim();
    }
    return normalized;
}
const envSchema = z.object({
    PORT: z.coerce.number().default(3001),
    NODE_ENV: z.enum(["development", "production", "test"]).default("development"),
    PRIVY_APP_ID: z.string().min(1).transform(normalizeSecret),
    PRIVY_APP_SECRET: z.string().min(1).transform(normalizeSecret),
    PRIVY_AUTHORIZATION_PRIVATE_KEY: z.string().optional().transform((v) => {
        if (!v)
            return undefined;
        return normalizeSecret(v);
    }),
    PRIVY_USE_SERVER_AUTHORIZATION_KEY: z
        .string()
        .optional()
        .transform((v) => v === "true" || v === "1"),
    HYPERLIQUID_TESTNET: z
        .string()
        .optional()
        .transform((v) => v === "true" || v === "1"),
    TRADING_ENABLED: z
        .string()
        .optional()
        .transform((v) => v !== "false" && v !== "0"),
    DISABLED_ASSETS: z
        .string()
        .optional()
        .transform((v) => (v ?? "")
        .split(",")
        .map((s) => s.trim().toUpperCase())
        .filter(Boolean)),
    MAX_NOTIONAL_USD: z
        .string()
        .optional()
        .transform((v) => (v && v.length > 0 ? Number(v) : undefined)),
    MAX_LEVERAGE_OVERRIDE: z
        .string()
        .optional()
        .transform((v) => (v && v.length > 0 ? Number(v) : undefined)),
    DATABASE_URL: z.string().optional(),
    API_PUBLIC_URL: z.string().optional(),
});
let cached = null;
export function loadEnv() {
    if (cached)
        return cached;
    const parsed = envSchema.safeParse(process.env);
    if (!parsed.success) {
        const issues = parsed.error.issues
            .map((i) => `${i.path.join(".")}: ${i.message}`)
            .join("\n");
        throw new Error(`Invalid environment configuration:\n${issues}`);
    }
    cached = parsed.data;
    return cached;
}
export function isAssetDisabled(asset, env = loadEnv()) {
    return env.DISABLED_ASSETS.includes(asset.toUpperCase());
}
export function hyperliquidApiUrl(env = loadEnv()) {
    return env.HYPERLIQUID_TESTNET
        ? "https://api.hyperliquid-testnet.xyz"
        : "https://api.hyperliquid.xyz";
}
export function hyperliquidWsUrl(env = loadEnv()) {
    return env.HYPERLIQUID_TESTNET
        ? "wss://api.hyperliquid-testnet.xyz/ws"
        : "wss://api.hyperliquid.xyz/ws";
}
//# sourceMappingURL=env.js.map