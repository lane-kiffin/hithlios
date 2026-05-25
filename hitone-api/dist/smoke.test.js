/**
 * Smoke tests for public endpoints.
 * Run: npm test
 *
 * Does not require Privy credentials for health/prices/markets/validate.
 */
const BASE_URL = process.env.TEST_BASE_URL ?? "http://localhost:3001";
async function fetchJson(path, init) {
    const res = await fetch(`${BASE_URL}${path}`, init);
    const body = await res.json();
    return { status: res.status, body };
}
async function run() {
    console.log(`Running smoke tests against ${BASE_URL}`);
    const health = await fetchJson("/api/health");
    if (health.status !== 200)
        throw new Error(`Health failed: ${health.status}`);
    if (!health.body.status)
        throw new Error("Health missing status");
    console.log("✅ GET /api/health");
    const prices = await fetchJson("/api/prices");
    if (prices.status !== 200)
        throw new Error(`Prices failed: ${prices.status}`);
    if (!prices.body.prices || typeof prices.body.prices !== "object") {
        throw new Error("Prices missing prices object");
    }
    console.log("✅ GET /api/prices");
    const markets = await fetchJson("/api/markets");
    if (markets.status !== 200)
        throw new Error(`Markets failed: ${markets.status}`);
    if (!Array.isArray(markets.body.markets))
        throw new Error("Markets missing array");
    console.log("✅ GET /api/markets");
    const validate = await fetchJson("/api/trade/validate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
            asset: "BTC",
            direction: "long",
            leverage: 5,
            betAmount: 10,
        }),
    });
    if (validate.status !== 200)
        throw new Error(`Validate failed: ${validate.status}`);
    console.log("✅ POST /api/trade/validate");
    const unauthorized = await fetchJson("/api/user/trade/open/prepare", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
            asset: "BTC",
            direction: "long",
            leverage: 5,
            betAmount: 10,
        }),
    });
    if (unauthorized.status !== 401) {
        throw new Error(`Expected 401 for unauthenticated trade, got ${unauthorized.status}`);
    }
    console.log("✅ POST /api/user/trade/open/prepare requires auth");
    console.log("\nAll smoke tests passed.");
}
run().catch((error) => {
    console.error("Smoke tests failed:", error.message ?? error);
    process.exit(1);
});
export {};
//# sourceMappingURL=smoke.test.js.map