import {
  HttpTransport,
  InfoClient,
} from "@nktkas/hyperliquid";
import { createL1ActionHash } from "@nktkas/hyperliquid/signing";
import { randomUUID } from "node:crypto";
import type { Hex } from "viem";
import { hyperliquidApiUrl, loadEnv, isAssetDisabled, type Env } from "../config/env.js";
import {
  authenticateRequest,
  type AuthenticatedUser,
} from "./privy.js";
import { tradeStore, type StoredPosition } from "./tradeStore.js";

export class TradingError extends Error {
  constructor(
    message: string,
    public readonly statusCode = 400
  ) {
    super(message);
    this.name = "TradingError";
  }
}

interface AssetMeta {
  index: number;
  name: string;
  szDecimals: number;
  maxLeverage: number;
  onlyIsolated: boolean;
  markPx: number;
}

let metaCache: { fetchedAt: number; assets: AssetMeta[] } | null = null;
const META_TTL_MS = 60_000;
const PREPARED_TRADE_TTL_MS = 30_000;

type HyperliquidSignature = { r: string; s: string; v: 27 | 28 };
type L1Action = Record<string, unknown>;

interface PreparedAction {
  action: L1Action;
  nonce: number;
  typedData: {
    types: {
      EIP712Domain: { name: string; type: string }[];
      Agent: { name: string; type: string }[];
    };
    primaryType: "Agent";
    domain: {
      name: "Exchange";
      version: "1";
      chainId: 1337;
      verifyingContract: "0x0000000000000000000000000000000000000000";
    };
    message: {
      source: "a" | "b";
      connectionId: string;
    };
  };
}

interface PreparedOpenTrade {
  requestId: string;
  userId: string;
  walletAddress: string;
  expiresAt: number;
  assetMeta: AssetMeta;
  markPx: number;
  notional: number;
  size: number;
  input: {
    asset: string;
    direction: "long" | "short";
    leverage: number;
    betAmount: number;
  };
  leverage: PreparedAction;
  order: PreparedAction;
}

interface PreparedCloseTrade {
  requestId: string;
  userId: string;
  walletAddress: string;
  expiresAt: number;
  positionId: string;
  assetName: string;
  markPx: number;
  size: number;
  stored?: StoredPosition;
  close: PreparedAction;
}

interface PreparedAddTrade {
  requestId: string;
  userId: string;
  walletAddress: string;
  expiresAt: number;
  positionId: string;
  assetName: string;
  markPx: number;
  additionalSize: number;
  additionalBetAmount: number;
  stored?: StoredPosition;
  order: PreparedAction;
}

interface PreparedSellHalfTrade {
  requestId: string;
  userId: string;
  walletAddress: string;
  expiresAt: number;
  positionId: string;
  assetName: string;
  markPx: number;
  sellSize: number;
  stored?: StoredPosition;
  order: PreparedAction;
}

const preparedOpenTrades = new Map<string, PreparedOpenTrade>();
const preparedCloseTrades = new Map<string, PreparedCloseTrade>();
const preparedAddTrades = new Map<string, PreparedAddTrade>();
const preparedSellHalfTrades = new Map<string, PreparedSellHalfTrade>();

function normalizeAsset(asset: string): string {
  return asset.toUpperCase().replace(/-PERP$/, "");
}

function marketKey(asset: string): string {
  const base = normalizeAsset(asset);
  return `${base}-PERP`;
}

function trimNumericString(value: string): string {
  if (!value.includes(".")) return value;
  return value.replace(/\.?0+$/, "");
}

function formatWirePrice(price: number, szDecimals: number): string {
  if (!Number.isFinite(price) || price <= 0) {
    throw new TradingError("Invalid order price", 400);
  }

  // Hyperliquid perp prices allow at most 5 significant figures and
  // at most 6 - szDecimals decimals. Integer prices are always valid.
  if (price > 100_000) {
    return String(Math.round(price));
  }

  const maxDecimalPlaces = Math.max(0, 6 - szDecimals);
  const roundedToSignificantFigures = Number(price.toPrecision(5));
  return trimNumericString(roundedToSignificantFigures.toFixed(maxDecimalPlaces));
}

function formatSize(size: number, szDecimals: number): string {
  const factor = 10 ** szDecimals;
  const floored = Math.floor(size * factor) / factor;
  return trimNumericString(floored.toFixed(szDecimals));
}

function calculateSize(notionalUSD: number, price: number, szDecimals: number): number {
  const raw = notionalUSD / price;
  const factor = 10 ** szDecimals;
  return Math.floor(raw * factor) / factor;
}

async function getInfoClient(): Promise<InfoClient> {
  const env = loadEnv();
  const transport = new HttpTransport({
    isTestnet: env.HYPERLIQUID_TESTNET,
  });
  return new InfoClient({ transport });
}

async function getAssetMetas(): Promise<AssetMeta[]> {
  if (metaCache && Date.now() - metaCache.fetchedAt < META_TTL_MS) {
    return metaCache.assets;
  }

  const info = await getInfoClient();
  const [meta, ctxs] = await info.metaAndAssetCtxs();
  const assets: AssetMeta[] = meta.universe.map((asset, index) => ({
    index,
    name: asset.name,
    szDecimals: asset.szDecimals,
    maxLeverage: asset.maxLeverage,
    onlyIsolated: asset.onlyIsolated ?? false,
    markPx: Number(ctxs[index]?.markPx ?? 0),
  }));

  metaCache = { fetchedAt: Date.now(), assets };
  return assets;
}

async function resolveAsset(asset: string): Promise<AssetMeta> {
  const normalized = normalizeAsset(asset);
  const assets = await getAssetMetas();
  const found = assets.find((a) => a.name.toUpperCase() === normalized);
  if (!found) {
    throw new TradingError(`Unknown asset: ${asset}`, 400);
  }
  return found;
}

function assertTradingEnabled(env: Env = loadEnv()) {
  if (!env.TRADING_ENABLED) {
    throw new TradingError("Live trading is temporarily disabled", 503);
  }
}

function validateLeverage(asset: AssetMeta, leverage: number, env: Env = loadEnv()) {
  const ceiling = env.MAX_LEVERAGE_OVERRIDE ?? asset.maxLeverage;
  if (leverage > ceiling) {
    throw new TradingError(
      `Leverage ${leverage}x exceeds allowed maximum ${ceiling}x for ${asset.name}`,
      400
    );
  }
}

function validateNotional(notionalUSD: number, env: Env = loadEnv()) {
  if (env.MAX_NOTIONAL_USD && notionalUSD > env.MAX_NOTIONAL_USD) {
    throw new TradingError(
      `Notional $${notionalUSD.toFixed(2)} exceeds emergency cap $${env.MAX_NOTIONAL_USD}`,
      400
    );
  }
}

function extractFillPrice(result: unknown): number | undefined {
  if (!result || typeof result !== "object") return undefined;
  const response = (result as { response?: { data?: { statuses?: unknown[] } } }).response;
  const statuses = response?.data?.statuses;
  if (!Array.isArray(statuses)) return undefined;

  for (const status of statuses) {
    if (status && typeof status === "object" && "filled" in status) {
      const filled = (status as { filled?: { avgPx?: string } }).filled;
      const px = Number(filled?.avgPx);
      if (Number.isFinite(px) && px > 0) return px;
    }
  }
  return undefined;
}

export async function fetchUserBalance(walletAddress: string) {
  const info = await getInfoClient();
  const state = await info.clearinghouseState({ user: walletAddress as Hex });
  const withdrawable = Number(state.withdrawable ?? 0);
  const accountValue = Number(state.marginSummary.accountValue ?? withdrawable);
  const unrealizedPnl = Number(state.marginSummary.totalNtlPos ?? 0) > 0
    ? state.assetPositions.reduce((sum, p) => sum + Number(p.position.unrealizedPnl ?? 0), 0)
    : 0;

  return {
    total: accountValue,
    available: withdrawable,
    locked: Math.max(0, accountValue - withdrawable),
    unrealizedPnl,
    realizedPnl: 0,
  };
}

async function fetchHlPosition(walletAddress: string, assetName: string) {
  const info = await getInfoClient();
  const state = await info.clearinghouseState({ user: walletAddress as Hex });
  return state.assetPositions.find((p) => p.position.coin.toUpperCase() === assetName.toUpperCase());
}

export async function getPublicPrices(): Promise<Record<string, number>> {
  const assets = await getAssetMetas();
  const prices: Record<string, number> = {};
  for (const asset of assets) {
    if (asset.markPx > 0) {
      prices[marketKey(asset.name)] = asset.markPx;
      prices[asset.name] = asset.markPx;
    }
  }
  return prices;
}

export async function getPublicMarkets(): Promise<string[]> {
  const assets = await getAssetMetas();
  return assets.map((a) => marketKey(a.name));
}

export async function validateOpenTrade(input: {
  asset: string;
  direction: "long" | "short";
  leverage: number;
  betAmount: number;
  markPrice?: number;
}) {
  const env = loadEnv();
  assertTradingEnabled(env);

  const assetMeta = await resolveAsset(input.asset);
  if (isAssetDisabled(assetMeta.name, env)) {
    throw new TradingError(`Asset ${assetMeta.name} is temporarily disabled`, 400);
  }

  validateLeverage(assetMeta, input.leverage, env);

  const markPx = input.markPrice ?? assetMeta.markPx;
  if (!markPx || markPx <= 0) {
    throw new TradingError(`No valid mark price for ${assetMeta.name}`, 400);
  }

  const notional = input.betAmount * input.leverage;
  validateNotional(notional, env);

  const size = calculateSize(notional, markPx, assetMeta.szDecimals);
  if (size <= 0) {
    throw new TradingError("Position size rounds to zero", 400);
  }

  return { assetMeta, markPx, notional, size };
}

function buildAgentTypedData(action: L1Action, nonce: number): PreparedAction["typedData"] {
  const env = loadEnv();
  const connectionId = createL1ActionHash({
    action,
    nonce,
  });

  return {
    types: {
      EIP712Domain: [
        { name: "name", type: "string" },
        { name: "version", type: "string" },
        { name: "chainId", type: "uint256" },
        { name: "verifyingContract", type: "address" },
      ],
      Agent: [
        { name: "source", type: "string" },
        { name: "connectionId", type: "bytes32" },
      ],
    },
    primaryType: "Agent",
    domain: {
      name: "Exchange",
      version: "1",
      chainId: 1337,
      verifyingContract: "0x0000000000000000000000000000000000000000",
    },
    message: {
      source: env.HYPERLIQUID_TESTNET ? "b" : "a",
      connectionId,
    },
  };
}

function prepareAction(action: L1Action, nonce: number): PreparedAction {
  return {
    action,
    nonce,
    typedData: buildAgentTypedData(action, nonce),
  };
}

function cleanupPreparedOpenTrades() {
  const now = Date.now();
  for (const [id, prepared] of preparedOpenTrades) {
    if (prepared.expiresAt <= now) {
      preparedOpenTrades.delete(id);
    }
  }
  for (const [id, prepared] of preparedCloseTrades) {
    if (prepared.expiresAt <= now) {
      preparedCloseTrades.delete(id);
    }
  }
  for (const [id, prepared] of preparedAddTrades) {
    if (prepared.expiresAt <= now) {
      preparedAddTrades.delete(id);
    }
  }
  for (const [id, prepared] of preparedSellHalfTrades) {
    if (prepared.expiresAt <= now) {
      preparedSellHalfTrades.delete(id);
    }
  }
}

async function submitSignedAction(action: PreparedAction, signature: HyperliquidSignature) {
  const env = loadEnv();
  const response = await fetch(`${hyperliquidApiUrl(env)}/exchange`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      action: action.action,
      nonce: action.nonce,
      signature,
    }),
  });

  const body: unknown = await response.json().catch(() => undefined);
  if (!response.ok) {
    throw new TradingError(
      `Hyperliquid exchange request failed (${response.status}): ${JSON.stringify(body)}`,
      502
    );
  }

  const status = body && typeof body === "object" && "status" in body
    ? (body as { status?: unknown }).status
    : undefined;
  if (status === "err") {
    const message = body && typeof body === "object" && "response" in body
      ? JSON.stringify((body as { response?: unknown }).response)
      : JSON.stringify(body);
    throw new TradingError(`Hyperliquid rejected signed action: ${message}`, 400);
  }

  const statuses = body && typeof body === "object"
    ? (body as { response?: { data?: { statuses?: unknown[] } } }).response?.data?.statuses
    : undefined;
  if (Array.isArray(statuses)) {
    const errors = statuses
      .map((item, index) => {
        if (item && typeof item === "object" && "error" in item) {
          return `Order ${index}: ${(item as { error: unknown }).error}`;
        }
        return undefined;
      })
      .filter(Boolean);
    if (errors.length > 0) {
      throw new TradingError(`Hyperliquid rejected signed action: ${errors.join(", ")}`, 400);
    }
  }

  return body;
}

export async function prepareOpenTrade(
  user: AuthenticatedUser,
  input: {
    asset: string;
    direction: "long" | "short";
    leverage: number;
    betAmount: number;
    markPrice?: number;
    dryRun?: boolean;
  }
) {
  const validation = await validateOpenTrade(input);

  if (input.dryRun) {
    return {
      dryRun: true,
      asset: validation.assetMeta.name,
      direction: input.direction,
      leverage: input.leverage,
      betAmount: input.betAmount,
      notional: validation.notional,
      size: validation.size,
      markPrice: validation.markPx,
    };
  }

  cleanupPreparedOpenTrades();

  const isCross = validation.assetMeta.onlyIsolated ? false : false;
  const leverageAction: L1Action = {
    type: "updateLeverage",
    asset: validation.assetMeta.index,
    isCross,
    leverage: input.leverage,
  };

  const slippage = input.direction === "long" ? 1.01 : 0.99;
  const limitPx = formatWirePrice(validation.markPx * slippage, validation.assetMeta.szDecimals);
  const sizeStr = formatSize(validation.size, validation.assetMeta.szDecimals);
  const orderAction: L1Action = {
    type: "order",
    orders: [
      {
        a: validation.assetMeta.index,
        b: input.direction === "long",
        p: limitPx,
        s: sizeStr,
        r: false,
        t: { limit: { tif: "Ioc" } },
      },
    ],
    grouping: "na",
  };

  const now = Date.now();
  const requestId = randomUUID();
  const prepared: PreparedOpenTrade = {
    requestId,
    userId: user.userId,
    walletAddress: user.walletAddress,
    expiresAt: now + PREPARED_TRADE_TTL_MS,
    assetMeta: validation.assetMeta,
    markPx: validation.markPx,
    notional: validation.notional,
    size: validation.size,
    input: {
      asset: validation.assetMeta.name,
      direction: input.direction,
      leverage: input.leverage,
      betAmount: input.betAmount,
    },
    leverage: prepareAction(leverageAction, now),
    order: prepareAction(orderAction, now + 1),
  };

  preparedOpenTrades.set(requestId, prepared);

  return {
    requestId,
    expiresAt: prepared.expiresAt,
    actions: [
      { kind: "updateLeverage", typedData: prepared.leverage.typedData },
      { kind: "order", typedData: prepared.order.typedData },
    ],
    preview: {
      asset: validation.assetMeta.name,
      direction: input.direction,
      leverage: input.leverage,
      betAmount: input.betAmount,
      notional: validation.notional,
      size: validation.size,
      markPrice: validation.markPx,
      limitPrice: limitPx,
    },
  };
}

export async function submitPreparedOpenTrade(
  user: AuthenticatedUser,
  input: {
    requestId: string;
    signatures: [HyperliquidSignature, HyperliquidSignature];
  }
) {
  cleanupPreparedOpenTrades();

  const prepared = preparedOpenTrades.get(input.requestId);
  if (!prepared) {
    throw new TradingError("Prepared trade expired or not found", 400);
  }
  if (prepared.userId !== user.userId || prepared.walletAddress !== user.walletAddress) {
    throw new TradingError("Prepared trade does not belong to this user", 403);
  }

  preparedOpenTrades.delete(input.requestId);

  await submitSignedAction(prepared.leverage, input.signatures[0]);
  const orderResult = await submitSignedAction(prepared.order, input.signatures[1]);

  const entryPrice = extractFillPrice(orderResult) ?? prepared.markPx;
  const hlPosition = await fetchHlPosition(user.walletAddress, prepared.assetMeta.name);
  const unrealizedPnl = Number(hlPosition?.position.unrealizedPnl ?? 0);
  const pnlPercent = prepared.input.betAmount > 0 ? (unrealizedPnl / prepared.input.betAmount) * 100 : 0;

  const stored = tradeStore.createPosition({
    userId: user.userId,
    walletAddress: user.walletAddress,
    market: marketKey(prepared.assetMeta.name),
    asset: prepared.assetMeta.name,
    side: prepared.input.direction,
    size: prepared.size,
    leverage: prepared.input.leverage,
    entryPrice,
    collateral: prepared.input.betAmount,
    notional: prepared.notional,
  });

  console.log(
    `[trade] open user=${user.userId} ${prepared.input.direction} ${prepared.assetMeta.name} size=${prepared.size} entry=${entryPrice}`
  );

  return {
    position: toPositionResponse(stored, prepared.markPx, unrealizedPnl, pnlPercent),
    onChainConfirmed: true,
  };
}

function resolveOpenPosition(
  user: AuthenticatedUser,
  positionId: string
): { stored?: StoredPosition; assetName: string } {
  let stored = tradeStore.getPosition(positionId);
  if (!stored || stored.userId !== user.userId) {
    const assetGuess = normalizeAsset(positionId);
    stored = tradeStore.listOpenPositions(user.userId).find(
      (p) => p.positionId === positionId || normalizeAsset(p.asset) === assetGuess
    );
  }
  const assetName = stored?.asset ?? normalizeAsset(positionId);
  return { stored, assetName };
}

export async function prepareCloseTrade(
  user: AuthenticatedUser,
  positionId: string,
  input: { markPrice?: number; dryRun?: boolean }
) {
  assertTradingEnabled();
  cleanupPreparedOpenTrades();

  const { stored, assetName } = resolveOpenPosition(user, positionId);
  const assetMeta = await resolveAsset(assetName);
  const markPx = input.markPrice ?? assetMeta.markPx;
  const hlPosition = await fetchHlPosition(user.walletAddress, assetName);

  if (!hlPosition) {
    throw new TradingError(`No Hyperliquid position found for ${assetName}`, 400);
  }

  const size = Math.abs(Number(hlPosition.position.szi));
  const isLong = Number(hlPosition.position.szi) > 0;

  if (input.dryRun) {
    return { dryRun: true, positionId, size, markPrice: markPx };
  }

  const slippage = isLong ? 0.99 : 1.01;
  const limitPx = formatWirePrice(markPx * slippage, assetMeta.szDecimals);
  const sizeStr = formatSize(size, assetMeta.szDecimals);
  const closeAction: L1Action = {
    type: "order",
    orders: [
      {
        a: assetMeta.index,
        b: !isLong,
        p: limitPx,
        s: sizeStr,
        r: true,
        t: { limit: { tif: "Ioc" } },
      },
    ],
    grouping: "na",
  };

  const now = Date.now();
  const requestId = randomUUID();
  const prepared: PreparedCloseTrade = {
    requestId,
    userId: user.userId,
    walletAddress: user.walletAddress,
    expiresAt: now + PREPARED_TRADE_TTL_MS,
    positionId,
    assetName,
    markPx,
    size,
    stored,
    close: prepareAction(closeAction, now),
  };

  preparedCloseTrades.set(requestId, prepared);

  return {
    requestId,
    expiresAt: prepared.expiresAt,
    action: { kind: "close", typedData: prepared.close.typedData },
    preview: {
      asset: assetName,
      size,
      markPrice: markPx,
      limitPrice: limitPx,
    },
  };
}

export async function submitPreparedCloseTrade(
  user: AuthenticatedUser,
  input: { requestId: string; signature: HyperliquidSignature }
) {
  cleanupPreparedOpenTrades();

  const prepared = preparedCloseTrades.get(input.requestId);
  if (!prepared) {
    throw new TradingError("Prepared close expired or not found", 400);
  }
  if (prepared.userId !== user.userId || prepared.walletAddress !== user.walletAddress) {
    throw new TradingError("Prepared close does not belong to this user", 403);
  }

  preparedCloseTrades.delete(input.requestId);

  const orderResult = await submitSignedAction(prepared.close, input.signature);
  const closePrice = extractFillPrice(orderResult) ?? prepared.markPx;
  const hlPosition = await fetchHlPosition(user.walletAddress, prepared.assetName);
  const unrealizedPnl = Number(hlPosition?.position.unrealizedPnl ?? 0);
  const closed = prepared.stored
    ? tradeStore.recordClose(prepared.stored.positionId, closePrice, unrealizedPnl)
    : undefined;

  console.log(
    `[trade] close user=${user.userId} position=${prepared.positionId} pnl=${unrealizedPnl}`
  );

  return {
    closePrice,
    finalPnl: unrealizedPnl,
    closedPosition: closed,
    onChainConfirmed: true,
  };
}

export async function prepareAddToPosition(
  user: AuthenticatedUser,
  positionId: string,
  input: { additionalBetAmount: number; markPrice?: number; dryRun?: boolean }
) {
  assertTradingEnabled();
  cleanupPreparedOpenTrades();

  const { stored, assetName } = resolveOpenPosition(user, positionId);
  const assetMeta = await resolveAsset(assetName);
  const markPx = input.markPrice ?? assetMeta.markPx;
  const hlPosition = await fetchHlPosition(user.walletAddress, assetName);

  if (!hlPosition) {
    throw new TradingError(`No Hyperliquid position found for ${assetName}`, 400);
  }

  const leverage = stored?.leverage ?? Number(hlPosition.position.leverage?.value ?? 10);
  const notional = input.additionalBetAmount * leverage;
  validateNotional(notional);

  const additionalSize = calculateSize(notional, markPx, assetMeta.szDecimals);
  if (additionalSize <= 0) {
    throw new TradingError("Additional size rounds to zero", 400);
  }

  const isLong = Number(hlPosition.position.szi) > 0;

  if (input.dryRun) {
    return {
      dryRun: true,
      positionId,
      additionalBetAmount: input.additionalBetAmount,
      additionalSize,
      markPrice: markPx,
    };
  }

  const slippage = isLong ? 1.01 : 0.99;
  const limitPx = formatWirePrice(markPx * slippage, assetMeta.szDecimals);
  const sizeStr = formatSize(additionalSize, assetMeta.szDecimals);
  const orderAction: L1Action = {
    type: "order",
    orders: [
      {
        a: assetMeta.index,
        b: isLong,
        p: limitPx,
        s: sizeStr,
        r: false,
        t: { limit: { tif: "Ioc" } },
      },
    ],
    grouping: "na",
  };

  const now = Date.now();
  const requestId = randomUUID();
  const prepared: PreparedAddTrade = {
    requestId,
    userId: user.userId,
    walletAddress: user.walletAddress,
    expiresAt: now + PREPARED_TRADE_TTL_MS,
    positionId,
    assetName,
    markPx,
    additionalSize,
    additionalBetAmount: input.additionalBetAmount,
    stored,
    order: prepareAction(orderAction, now),
  };

  preparedAddTrades.set(requestId, prepared);

  return {
    requestId,
    expiresAt: prepared.expiresAt,
    action: { kind: "add", typedData: prepared.order.typedData },
    preview: {
      asset: assetName,
      additionalBetAmount: input.additionalBetAmount,
      additionalSize,
      markPrice: markPx,
      limitPrice: limitPx,
    },
  };
}

export async function submitPreparedAddTrade(
  user: AuthenticatedUser,
  input: { requestId: string; signature: HyperliquidSignature }
) {
  cleanupPreparedOpenTrades();

  const prepared = preparedAddTrades.get(input.requestId);
  if (!prepared) {
    throw new TradingError("Prepared add expired or not found", 400);
  }
  if (prepared.userId !== user.userId || prepared.walletAddress !== user.walletAddress) {
    throw new TradingError("Prepared add does not belong to this user", 403);
  }

  preparedAddTrades.delete(input.requestId);

  const orderResult = await submitSignedAction(prepared.order, input.signature);
  const fillPrice = extractFillPrice(orderResult) ?? prepared.markPx;
  const hlPosition = await fetchHlPosition(user.walletAddress, prepared.assetName);
  const unrealizedPnl = Number(hlPosition?.position.unrealizedPnl ?? 0);

  let position = prepared.stored;
  if (position) {
    const newSize = position.size + prepared.additionalSize;
    const newCollateral = position.collateral + prepared.additionalBetAmount;
    const newNotional = position.notional + prepared.additionalBetAmount * position.leverage;
    const weightedEntry =
      (position.entryPrice * position.size + fillPrice * prepared.additionalSize) / newSize;

    position =
      tradeStore.updatePosition(position.positionId, {
        size: newSize,
        collateral: newCollateral,
        notional: newNotional,
        entryPrice: weightedEntry,
      }) ?? position;
  }

  const collateral = position?.collateral ?? prepared.additionalBetAmount;
  const pnlPercent = collateral > 0 ? (unrealizedPnl / collateral) * 100 : 0;

  return {
    position: position
      ? toPositionResponse(position, prepared.markPx, unrealizedPnl, pnlPercent)
      : undefined,
    onChainConfirmed: true,
  };
}

export async function prepareSellHalf(
  user: AuthenticatedUser,
  positionId: string,
  input: { markPrice?: number; dryRun?: boolean }
) {
  assertTradingEnabled();
  cleanupPreparedOpenTrades();

  const { stored, assetName } = resolveOpenPosition(user, positionId);
  const assetMeta = await resolveAsset(assetName);
  const markPx = input.markPrice ?? assetMeta.markPx;
  const hlPosition = await fetchHlPosition(user.walletAddress, assetName);

  if (!hlPosition) {
    throw new TradingError(`No Hyperliquid position found for ${assetName}`, 400);
  }

  const fullSize = Math.abs(Number(hlPosition.position.szi));
  const factor = 10 ** assetMeta.szDecimals;
  const sellSize = Math.floor((fullSize / 2) * factor) / factor;
  if (sellSize <= 0) {
    throw new TradingError("Position too small to sell half", 400);
  }

  const isLong = Number(hlPosition.position.szi) > 0;

  if (input.dryRun) {
    return { dryRun: true, positionId, sellSize, markPrice: markPx };
  }

  const slippage = isLong ? 0.99 : 1.01;
  const limitPx = formatWirePrice(markPx * slippage, assetMeta.szDecimals);
  const sizeStr = formatSize(sellSize, assetMeta.szDecimals);
  const orderAction: L1Action = {
    type: "order",
    orders: [
      {
        a: assetMeta.index,
        b: !isLong,
        p: limitPx,
        s: sizeStr,
        r: true,
        t: { limit: { tif: "Ioc" } },
      },
    ],
    grouping: "na",
  };

  const now = Date.now();
  const requestId = randomUUID();
  const prepared: PreparedSellHalfTrade = {
    requestId,
    userId: user.userId,
    walletAddress: user.walletAddress,
    expiresAt: now + PREPARED_TRADE_TTL_MS,
    positionId,
    assetName,
    markPx,
    sellSize,
    stored,
    order: prepareAction(orderAction, now),
  };

  preparedSellHalfTrades.set(requestId, prepared);

  return {
    requestId,
    expiresAt: prepared.expiresAt,
    action: { kind: "sellHalf", typedData: prepared.order.typedData },
    preview: {
      asset: assetName,
      sellSize,
      markPrice: markPx,
      limitPrice: limitPx,
    },
  };
}

export async function submitPreparedSellHalf(
  user: AuthenticatedUser,
  input: { requestId: string; signature: HyperliquidSignature }
) {
  cleanupPreparedOpenTrades();

  const prepared = preparedSellHalfTrades.get(input.requestId);
  if (!prepared) {
    throw new TradingError("Prepared sell-half expired or not found", 400);
  }
  if (prepared.userId !== user.userId || prepared.walletAddress !== user.walletAddress) {
    throw new TradingError("Prepared sell-half does not belong to this user", 403);
  }

  preparedSellHalfTrades.delete(input.requestId);

  const orderResult = await submitSignedAction(prepared.order, input.signature);
  const closePrice = extractFillPrice(orderResult) ?? prepared.markPx;
  const hlPosition = await fetchHlPosition(user.walletAddress, prepared.assetName);
  const unrealizedPnl = Number(hlPosition?.position.unrealizedPnl ?? 0);

  let remainingPosition = prepared.stored;
  let releasedCollateral = 0;
  if (remainingPosition) {
    releasedCollateral = remainingPosition.collateral / 2;
    const newSize = Math.max(0, remainingPosition.size - prepared.sellSize);
    const newCollateral = remainingPosition.collateral - releasedCollateral;
    const newNotional = remainingPosition.notional / 2;

    remainingPosition =
      tradeStore.updatePosition(remainingPosition.positionId, {
        size: newSize,
        collateral: newCollateral,
        notional: newNotional,
      }) ?? remainingPosition;
  }

  const collateral = remainingPosition?.collateral ?? 0;
  const pnlPercent = collateral > 0 ? (unrealizedPnl / collateral) * 100 : 0;

  return {
    closePrice,
    closedPortion: {
      size: prepared.sellSize,
      closePrice,
      realizedPnl: unrealizedPnl,
      releasedCollateral,
    },
    remainingPosition: remainingPosition
      ? toPositionResponse(remainingPosition, prepared.markPx, unrealizedPnl, pnlPercent)
      : undefined,
    onChainConfirmed: true,
  };
}

export function toPositionResponse(
  position: StoredPosition,
  currentPrice?: number,
  unrealizedPnl = 0,
  pnlPercent = 0
) {
  return {
    positionId: position.positionId,
    market: position.market,
    side: position.side.toUpperCase(),
    size: position.size,
    leverage: position.leverage,
    entryPrice: position.entryPrice,
    currentPrice: currentPrice ?? position.entryPrice,
    notional: position.notional,
    collateral: position.collateral,
    unrealizedPnl,
    pnlPercent,
    openedAt: position.openedAt,
  };
}

export async function getUserBalance(user: AuthenticatedUser) {
  const { getWalletStats } = await import("./hlStats.js");
  const [balanceRaw, hlStats] = await Promise.all([
    fetchUserBalance(user.walletAddress),
    getWalletStats(user.walletAddress),
  ]);
  return {
    balance: {
      ...balanceRaw,
      realizedPnl: hlStats.realizedPnl,
      biggestWin: hlStats.biggestWin > 0 ? hlStats.biggestWin : null,
      biggestWinCollateral: null,
    },
  };
}

export async function getUserPositions(user: AuthenticatedUser) {
  const open = tradeStore.listOpenPositions(user.userId);
  const assets = await getAssetMetas();
  const markByName = new Map(assets.map((a) => [a.name, a.markPx]));

  const positions = await Promise.all(
    open.map(async (p) => {
      const mark = markByName.get(p.asset) ?? p.entryPrice;
      const hlPosition = await fetchHlPosition(user.walletAddress, p.asset);
      const unrealizedPnl = Number(hlPosition?.position.unrealizedPnl ?? 0);
      const pnlPercent = p.collateral > 0 ? (unrealizedPnl / p.collateral) * 100 : 0;
      return toPositionResponse(p, mark, unrealizedPnl, pnlPercent);
    })
  );

  return { positions, count: positions.length };
}

export async function getUserHistory(user: AuthenticatedUser, offset: number, limit: number) {
  const { getWalletHistory } = await import("./hlStats.js");
  const { trades, total } = await getWalletHistory(user.walletAddress, offset, limit);
  return {
    trades,
    total,
    offset,
    limit,
  };
}

export async function getLeaderboard(limit: number, offset: number) {
  const {
    avatarUrlForUser,
    countLeaderboardUsers,
    listLeaderboardUsers,
    userHasAvatar,
  } = await import("../repositories/userRepository.js");
  const { getWalletStats } = await import("./hlStats.js");
  const { loadEnv } = await import("../config/env.js");
  const env = loadEnv();

  const allUsers = await listLeaderboardUsers(1000, 0);
  const ranked = await Promise.all(
    allUsers.map(async (user) => {
      const stats = await getWalletStats(user.walletAddress);
      return {
        user,
        stats,
      };
    })
  );

  ranked.sort((a, b) => b.stats.realizedPnl - a.stats.realizedPnl);
  const page = ranked.slice(offset, offset + limit);
  const total = await countLeaderboardUsers();

  return {
    success: true,
    leaderboard: page.map((entry, index) => ({
      rank: offset + index + 1,
      username: entry.user.username,
      walletAddress: entry.user.walletAddress,
      realizedPnl: entry.stats.realizedPnl,
      totalTrades: entry.stats.totalTrades,
      totalVolume: entry.stats.totalVolume,
      profileImageUrl: userHasAvatar(entry.user)
        ? avatarUrlForUser(entry.user.id, env.API_PUBLIC_URL)
        : null,
    })),
    pagination: {
      limit,
      offset,
      total,
      hasMore: offset + page.length < total,
    },
  };
}

export { authenticateRequest };
