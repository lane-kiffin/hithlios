import { requireAuth } from "../middleware/auth.js";
import { getUserBalance, getUserHistory, getUserPositions, prepareAddToPosition, prepareCloseTrade, prepareOpenTrade, prepareSellHalf, submitPreparedAddTrade, submitPreparedCloseTrade, submitPreparedOpenTrade, submitPreparedSellHalf, } from "../services/hyperliquid.js";
import { addToPositionSchema, closePositionSchema, openTradeSchema, sellHalfSchema, submitPreparedOpenTradeSchema, submitPreparedSingleActionSchema, } from "../validation/tradeSchemas.js";
import { TradingError } from "../services/hyperliquid.js";
function formatExecutionError(error) {
    const parts = [];
    let current = error;
    for (let depth = 0; depth < 5 && current; depth++) {
        if (current instanceof Error) {
            parts.push(current.message);
            current = current.cause;
            continue;
        }
        parts.push(String(current));
        break;
    }
    return parts.filter(Boolean).join(" → ");
}
function handleTradeError(error) {
    if (error instanceof TradingError) {
        return { statusCode: error.statusCode, body: { success: false, error: error.message } };
    }
    const message = formatExecutionError(error);
    console.error("[trade] execution failed:", message);
    return { statusCode: 500, body: { success: false, error: message } };
}
export async function userRoutes(app) {
    app.addHook("preHandler", requireAuth);
    app.get("/api/user/balance", async (request, reply) => {
        try {
            return await getUserBalance(request.user);
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.get("/api/user/positions", async (request, reply) => {
        try {
            return await getUserPositions(request.user);
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.get("/api/user/history", async (request, reply) => {
        const query = request.query;
        const limit = Number(query.limit ?? 20);
        const offset = Number(query.offset ?? 0);
        try {
            return await getUserHistory(request.user, offset, limit);
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
}
export async function tradeRoutes(app) {
    app.addHook("preHandler", requireAuth);
    app.post("/api/user/trade/open/prepare", async (request, reply) => {
        const parsed = openTradeSchema.safeParse(request.body);
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await prepareOpenTrade(request.user, parsed.data);
            if ("dryRun" in result && result.dryRun) {
                return { success: true, message: "Dry run validation passed", dryRun: result };
            }
            return {
                success: true,
                message: "Trade prepared for wallet signature",
                ...result,
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/trade/open/submit", async (request, reply) => {
        const parsed = submitPreparedOpenTradeSchema.safeParse(request.body);
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await submitPreparedOpenTrade(request.user, {
                requestId: parsed.data.requestId,
                signatures: [parsed.data.signatures[0], parsed.data.signatures[1]],
            });
            return {
                success: true,
                message: "Position opened",
                onChainConfirmed: result.onChainConfirmed,
                position: result.position,
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/trade/position/:positionId/close/prepare", async (request, reply) => {
        const { positionId } = request.params;
        const parsed = closePositionSchema.safeParse(request.body ?? {});
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await prepareCloseTrade(request.user, positionId, parsed.data);
            if ("dryRun" in result && result.dryRun) {
                return { success: true, message: "Dry run validation passed", dryRun: result };
            }
            return {
                success: true,
                message: "Close prepared for wallet signature",
                ...result,
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/trade/position/close/submit", async (request, reply) => {
        const parsed = submitPreparedSingleActionSchema.safeParse(request.body);
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await submitPreparedCloseTrade(request.user, parsed.data);
            return {
                success: true,
                message: "Position closed",
                onChainConfirmed: result.onChainConfirmed,
                data: { coin: result.closedPosition?.asset, price: result.closePrice },
                closedPosition: {
                    positionId: result.closedPosition?.positionId,
                    market: result.closedPosition?.market,
                    side: result.closedPosition?.side.toUpperCase(),
                    size: result.closedPosition?.size,
                    entryPrice: result.closedPosition?.entryPrice,
                    closePrice: result.closePrice,
                    realizedPnl: result.finalPnl,
                    status: "closed",
                },
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/trade/position/:positionId/add/prepare", async (request, reply) => {
        const { positionId } = request.params;
        const parsed = addToPositionSchema.safeParse(request.body ?? {});
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await prepareAddToPosition(request.user, positionId, parsed.data);
            if ("dryRun" in result && result.dryRun) {
                return { success: true, message: "Dry run validation passed", dryRun: result };
            }
            return {
                success: true,
                message: "Add prepared for wallet signature",
                ...result,
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/trade/position/add/submit", async (request, reply) => {
        const parsed = submitPreparedSingleActionSchema.safeParse(request.body);
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await submitPreparedAddTrade(request.user, parsed.data);
            return {
                success: true,
                message: "Added to position",
                onChainConfirmed: result.onChainConfirmed,
                position: result.position,
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/trade/position/:positionId/sell-half/prepare", async (request, reply) => {
        const { positionId } = request.params;
        const parsed = sellHalfSchema.safeParse(request.body ?? {});
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await prepareSellHalf(request.user, positionId, parsed.data);
            if ("dryRun" in result && result.dryRun) {
                return { success: true, message: "Dry run validation passed", dryRun: result };
            }
            return {
                success: true,
                message: "Sell half prepared for wallet signature",
                ...result,
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
    app.post("/api/user/trade/position/sell-half/submit", async (request, reply) => {
        const parsed = submitPreparedSingleActionSchema.safeParse(request.body);
        if (!parsed.success) {
            return reply.code(400).send({
                success: false,
                error: parsed.error.issues.map((i) => i.message).join("; "),
            });
        }
        try {
            const result = await submitPreparedSellHalf(request.user, parsed.data);
            return {
                success: true,
                message: "Sold half of position",
                onChainConfirmed: result.onChainConfirmed,
                closedPortion: result.closedPortion,
                remainingPosition: result.remainingPosition,
            };
        }
        catch (error) {
            const { statusCode, body } = handleTradeError(error);
            return reply.code(statusCode).send(body);
        }
    });
}
export async function leaderboardRoutes(app) {
    app.get("/api/leaderboard", async (request) => {
        const query = request.query;
        const limit = Number(query.limit ?? 50);
        const offset = Number(query.offset ?? 0);
        const { getLeaderboard } = await import("../services/hyperliquid.js");
        return getLeaderboard(limit, offset);
    });
}
//# sourceMappingURL=trades.js.map