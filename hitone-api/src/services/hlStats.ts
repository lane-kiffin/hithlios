import type { Hex } from "viem";
import { hyperliquidApiUrl, loadEnv } from "../config/env.js";
import { HttpTransport, InfoClient } from "@nktkas/hyperliquid";

export interface HlFill {
  coin: string;
  px: string;
  sz: string;
  side: string;
  time: number;
  startPosition: string;
  dir: string;
  closedPnl: string;
  hash: string;
  oid: number;
  crossed: boolean;
  fee: string;
  tid: number;
}

export interface WalletStats {
  totalTrades: number;
  totalVolume: number;
  realizedPnl: number;
  biggestWin: number;
}

const CACHE_TTL_MS = 60_000;
const fillCache = new Map<string, { fetchedAt: number; fills: HlFill[] }>();
const statsCache = new Map<string, { fetchedAt: number; stats: WalletStats }>();

async function fetchUserFills(walletAddress: string): Promise<HlFill[]> {
  const cacheKey = walletAddress.toLowerCase();
  const cached = fillCache.get(cacheKey);
  if (cached && Date.now() - cached.fetchedAt < CACHE_TTL_MS) {
    return cached.fills;
  }

  const env = loadEnv();
  const response = await fetch(`${hyperliquidApiUrl(env)}/info`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      type: "userFills",
      user: walletAddress,
    }),
  });

  if (!response.ok) {
    throw new Error(`Hyperliquid userFills failed (${response.status})`);
  }

  const fills = (await response.json()) as HlFill[];
  fillCache.set(cacheKey, { fetchedAt: Date.now(), fills });
  return fills;
}

function isClosingFill(fill: HlFill): boolean {
  const dir = fill.dir.toLowerCase();
  return dir.includes("close") || Number(fill.closedPnl) !== 0;
}

export async function getWalletStats(walletAddress: string): Promise<WalletStats> {
  const cacheKey = walletAddress.toLowerCase();
  const cached = statsCache.get(cacheKey);
  if (cached && Date.now() - cached.fetchedAt < CACHE_TTL_MS) {
    return cached.stats;
  }

  const fills = await fetchUserFills(walletAddress);
  const closingFills = fills.filter(isClosingFill);

  let totalVolume = 0;
  let realizedPnl = 0;
  let biggestWin = 0;

  for (const fill of fills) {
    const px = Number(fill.px);
    const sz = Number(fill.sz);
    if (Number.isFinite(px) && Number.isFinite(sz)) {
      totalVolume += px * sz;
    }
  }

  for (const fill of closingFills) {
    const pnl = Number(fill.closedPnl);
    if (!Number.isFinite(pnl)) continue;
    realizedPnl += pnl;
    if (pnl > biggestWin) biggestWin = pnl;
  }

  const stats: WalletStats = {
    totalTrades: closingFills.length,
    totalVolume,
    realizedPnl,
    biggestWin,
  };

  statsCache.set(cacheKey, { fetchedAt: Date.now(), stats });
  return stats;
}

export interface HistoryTradeRecord {
  positionId: string;
  market: string;
  side: string;
  size: number;
  leverage: number;
  entryPrice: number;
  closePrice: number;
  realizedPnl: number;
  collateral: number;
  notional: number;
  openedAt: number;
  closedAt: number;
}

function sideFromFill(fill: HlFill): string {
  const dir = fill.dir.toLowerCase();
  if (dir.includes("long")) return "LONG";
  if (dir.includes("short")) return "SHORT";
  return fill.side === "B" ? "LONG" : "SHORT";
}

export async function getWalletHistory(
  walletAddress: string,
  offset: number,
  limit: number
): Promise<{ trades: HistoryTradeRecord[]; total: number }> {
  const fills = await fetchUserFills(walletAddress);
  const closingFills = fills
    .filter(isClosingFill)
    .sort((a, b) => b.time - a.time);

  const total = closingFills.length;
  const page = closingFills.slice(offset, offset + limit);

  const trades: HistoryTradeRecord[] = page.map((fill) => {
    const px = Number(fill.px);
    const sz = Number(fill.sz);
    const pnl = Number(fill.closedPnl);
    const notional = px * sz;
    const collateral = notional > 0 ? notional / 10 : 0;

    return {
      positionId: `${fill.hash}-${fill.tid}`,
      market: `${fill.coin.toUpperCase()}-PERP`,
      side: sideFromFill(fill),
      size: sz,
      leverage: 10,
      entryPrice: px,
      closePrice: px,
      realizedPnl: Number.isFinite(pnl) ? pnl : 0,
      collateral,
      notional,
      openedAt: fill.time,
      closedAt: fill.time,
    };
  });

  return { trades, total };
}

export function clearHlStatsCache() {
  fillCache.clear();
  statsCache.clear();
}

export async function getWalletRealizedPnl(walletAddress: string): Promise<number> {
  const stats = await getWalletStats(walletAddress);
  return stats.realizedPnl;
}

async function getInfoClient(): Promise<InfoClient> {
  const env = loadEnv();
  const transport = new HttpTransport({ isTestnet: env.HYPERLIQUID_TESTNET });
  return new InfoClient({ transport });
}

export async function countOpenHlPositions(walletAddress: string): Promise<number> {
  const info = await getInfoClient();
  const state = await info.clearinghouseState({ user: walletAddress as Hex });
  return state.assetPositions.filter((p) => Math.abs(Number(p.position.szi)) > 0).length;
}
