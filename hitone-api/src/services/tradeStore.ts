export type TradeSide = "long" | "short";

export type PositionStatus = "open" | "closed";

export interface StoredPosition {
  positionId: string;
  userId: string;
  walletAddress: string;
  market: string;
  asset: string;
  side: TradeSide;
  size: number;
  leverage: number;
  entryPrice: number;
  collateral: number;
  notional: number;
  status: PositionStatus;
  openedAt: number;
  closedAt?: number;
  closePrice?: number;
  realizedPnl?: number;
  hlOid?: number;
}

export interface UserProfile {
  userId: string;
  walletAddress: string;
  username?: string;
  totalTrades: number;
  wins: number;
  losses: number;
  totalPnl: number;
  bestTrade: number;
  worstTrade: number;
}

export interface LeaderboardEntry {
  rank: number;
  userId: string;
  username: string;
  totalPnl: number;
  winRate: number;
  totalTrades: number;
}

class TradeStore {
  private positions = new Map<string, StoredPosition>();
  private positionsByUser = new Map<string, Set<string>>();
  private profiles = new Map<string, UserProfile>();

  createPosition(input: Omit<StoredPosition, "positionId" | "status" | "openedAt">): StoredPosition {
    const positionId = `pos_${Date.now()}_${Math.random().toString(36).slice(2, 9)}`;
    const position: StoredPosition = {
      ...input,
      positionId,
      status: "open",
      openedAt: Date.now(),
    };
    this.positions.set(positionId, position);
    const userSet = this.positionsByUser.get(input.userId) ?? new Set();
    userSet.add(positionId);
    this.positionsByUser.set(input.userId, userSet);
    return position;
  }

  getPosition(positionId: string): StoredPosition | undefined {
    return this.positions.get(positionId);
  }

  updatePosition(positionId: string, patch: Partial<StoredPosition>): StoredPosition | undefined {
    const existing = this.positions.get(positionId);
    if (!existing) return undefined;
    const updated = { ...existing, ...patch };
    this.positions.set(positionId, updated);
    return updated;
  }

  listOpenPositions(userId: string): StoredPosition[] {
    const ids = this.positionsByUser.get(userId) ?? new Set();
    return [...ids]
      .map((id) => this.positions.get(id))
      .filter((p): p is StoredPosition => !!p && p.status === "open");
  }

  listHistory(userId: string, offset = 0, limit = 50): { trades: StoredPosition[]; total: number } {
    const ids = this.positionsByUser.get(userId) ?? new Set();
    const closed = [...ids]
      .map((id) => this.positions.get(id))
      .filter((p): p is StoredPosition => !!p && p.status === "closed")
      .sort((a, b) => (b.closedAt ?? 0) - (a.closedAt ?? 0));
    return {
      trades: closed.slice(offset, offset + limit),
      total: closed.length,
    };
  }

  recordClose(
    positionId: string,
    closePrice: number,
    realizedPnl: number
  ): StoredPosition | undefined {
    const position = this.positions.get(positionId);
    if (!position) return undefined;
    const closed: StoredPosition = {
      ...position,
      status: "closed",
      closePrice,
      realizedPnl,
      closedAt: Date.now(),
    };
    this.positions.set(positionId, closed);
    this.updateProfileAfterClose(closed);
    return closed;
  }

  adjustOpenPosition(
    positionId: string,
    patch: Pick<StoredPosition, "size" | "collateral" | "notional" | "leverage">
  ): StoredPosition | undefined {
    const position = this.positions.get(positionId);
    if (!position || position.status !== "open") return undefined;
    const updated = { ...position, ...patch };
    this.positions.set(positionId, updated);
    return updated;
  }

  getOrCreateProfile(userId: string, walletAddress: string): UserProfile {
    const existing = this.profiles.get(userId);
    if (existing) {
      if (walletAddress && !existing.walletAddress) {
        existing.walletAddress = walletAddress;
        this.profiles.set(userId, existing);
      }
      return existing;
    }
    const profile: UserProfile = {
      userId,
      walletAddress,
      totalTrades: 0,
      wins: 0,
      losses: 0,
      totalPnl: 0,
      bestTrade: 0,
      worstTrade: 0,
    };
    this.profiles.set(userId, profile);
    return profile;
  }

  private updateProfileAfterClose(position: StoredPosition) {
    const profile = this.getOrCreateProfile(position.userId, position.walletAddress);
    const pnl = position.realizedPnl ?? 0;
    profile.totalTrades += 1;
    profile.totalPnl += pnl;
    if (pnl >= 0) profile.wins += 1;
    else profile.losses += 1;
    profile.bestTrade = Math.max(profile.bestTrade, pnl);
    profile.worstTrade = Math.min(profile.worstTrade, pnl);
    this.profiles.set(position.userId, profile);
  }

  getLeaderboard(limit = 50): LeaderboardEntry[] {
    const entries = [...this.profiles.values()]
      .map((p) => ({
        rank: 0,
        userId: p.userId,
        username: p.username ?? p.walletAddress.slice(0, 8),
        totalPnl: p.totalPnl,
        winRate: p.totalTrades > 0 ? p.wins / p.totalTrades : 0,
        totalTrades: p.totalTrades,
      }))
      .sort((a, b) => b.totalPnl - a.totalPnl)
      .slice(0, limit)
      .map((entry, index) => ({ ...entry, rank: index + 1 }));
    return entries;
  }
}

export const tradeStore = new TradeStore();
