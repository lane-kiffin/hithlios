// Backend API client - matches Swift's BackendAPIManager

import { API_BASE_URL } from './config';
import type {
  ProfileResponse,
  BalanceResponse,
  PositionsResponse,
  SpinResponse,
  CloseResponse,
  AddToPositionResponse,
  SellHalfResponse,
  LeaderboardResponse,
  HistoryResponse,
} from '../types';

class BackendAPI {
  private tokenProvider: (() => Promise<string | null>) | null = null;

  setTokenProvider(provider: () => Promise<string | null>) {
    this.tokenProvider = provider;
  }

  private async getHeaders(): Promise<HeadersInit> {
    const headers: HeadersInit = {
      'Content-Type': 'application/json',
    };

    if (this.tokenProvider) {
      const token = await this.tokenProvider();
      if (token) {
        headers['Authorization'] = `Bearer ${token}`;
      }
    }

    return headers;
  }

  private async request<T>(
    endpoint: string,
    options: RequestInit = {}
  ): Promise<T> {
    const headers = await this.getHeaders();
    
    const response = await fetch(`${API_BASE_URL}${endpoint}`, {
      ...options,
      headers: {
        ...headers,
        ...options.headers,
      },
    });

    if (!response.ok) {
      const error = await response.json().catch(() => ({ error: 'Request failed' }));
      throw new Error(error.error || `HTTP ${response.status}`);
    }

    return response.json();
  }

  // Public endpoints (no auth required)

  async getPrices(): Promise<{ prices: Record<string, number>; timestamp: number }> {
    return this.request('/api/prices');
  }

  async getMarkets(): Promise<{ markets: string[] }> {
    return this.request('/api/markets');
  }

  async getLeaderboard(limit = 50, offset = 0): Promise<LeaderboardResponse> {
    return this.request(`/api/leaderboard?limit=${limit}&offset=${offset}`);
  }

  // Authenticated endpoints

  async fetchProfile(): Promise<ProfileResponse> {
    return this.request('/api/user/profile');
  }

  async updateProfile(username: string): Promise<ProfileResponse> {
    return this.request('/api/user/profile', {
      method: 'PATCH',
      body: JSON.stringify({ username }),
    });
  }

  async fetchBalance(): Promise<BalanceResponse> {
    return this.request('/api/user/balance');
  }

  async fetchPositions(): Promise<PositionsResponse> {
    return this.request('/api/user/positions');
  }

  async fetchHistory(limit = 20, offset = 0): Promise<HistoryResponse> {
    return this.request(`/api/user/history?limit=${limit}&offset=${offset}`);
  }

  // Trading endpoints

  async spin(collateral: number): Promise<SpinResponse> {
    return this.request('/api/user/trade/random', {
      method: 'POST',
      body: JSON.stringify({ collateral }),
    });
  }

  async addToPosition(positionId: string, collateral: number): Promise<AddToPositionResponse> {
    return this.request(`/api/user/trade/position/${positionId}/add`, {
      method: 'POST',
      body: JSON.stringify({ collateral }),
    });
  }

  async sellHalf(positionId: string): Promise<SellHalfResponse> {
    return this.request(`/api/user/trade/position/${positionId}/sell-half`, {
      method: 'POST',
    });
  }

  async closePosition(positionId: string): Promise<CloseResponse> {
    return this.request('/api/user/close', {
      method: 'POST',
      body: JSON.stringify({ positionId }),
    });
  }

  async closeByMarket(market: string): Promise<CloseResponse> {
    return this.request('/api/user/close/market', {
      method: 'POST',
      body: JSON.stringify({ market }),
    });
  }
}

// Singleton instance
export const backendAPI = new BackendAPI();

