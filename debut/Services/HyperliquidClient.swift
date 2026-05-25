import Foundation
import Combine
import SwiftUI

/// Read-only Hyperliquid client for public market data and account state.
/// Live trade execution is routed through hitone-api (see HyperliquidTradeService).
@MainActor
class HyperliquidClient: ObservableObject {
    
    static let shared = HyperliquidClient()
    private static let executionRoutedToBackend = "Live trade execution is handled by hitone-api. Use HyperliquidTradeService."
    
    // MARK: - Published State
    
    @Published private(set) var assetMetas: [HLAssetMeta] = []
    @Published private(set) var assetIndexByName: [String: Int] = [:]
    @Published private(set) var isLoading = false
    @Published private(set) var lastError: String?
    
    // MARK: - Private Properties
    
    private let urlSession: URLSession
    private var cachedUserState: HLUserState?
    
    // MARK: - Initialization
    
    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.urlSession = URLSession(configuration: config)
    }
    
    // MARK: - Info API (Public Data)
    
    /// Fetch asset metadata (symbols, leverage limits, decimals)
    func fetchMeta() async throws -> [HLAssetMeta] {
        let request = HLInfoRequest(type: "meta", user: nil)
        let meta: HLMetaResponse = try await postInfo(request)
        
        // Build index lookup
        var indexMap: [String: Int] = [:]
        for (index, asset) in meta.universe.enumerated() {
            indexMap[asset.name] = index
        }
        
        assetMetas = meta.universe
        assetIndexByName = indexMap
        
        print("📊 Loaded \(meta.universe.count) assets from Hyperliquid")
        return meta.universe
    }
    
    /// Fetch user's current state (positions, margin, withdrawable)
    func fetchUserState(address: String) async throws -> HLUserState {
        let request: [String: Any] = [
            "type": "clearinghouseState",
            "user": address
        ]
        
        let state: HLUserState = try await postInfoRaw(request)
        cachedUserState = state
        return state
    }
    
    /// Fetch current mid prices for all assets
    func fetchAllMids() async throws -> [String: String] {
        let request = HLInfoRequest(type: "allMids", user: nil)
        let mids: [String: String] = try await postInfo(request)
        return mids
    }
    
    /// Fetch meta + 24h context (markPx, prevDayPx) for all assets
    func fetchMetaAndAssetCtxs() async throws -> HLMetaAndAssetCtxs {
        let request = HLInfoRequest(type: "metaAndAssetCtxs", user: nil)
        return try await postInfo(request)
    }
    
    /// Fetch OHLC candles for chart preview
    func fetchCandles(
        coin: String,
        interval: String = "1h",
        lookbackDays: Int = 7
    ) async throws -> [HLCandle] {
        let hlCoin = HyperliquidAssets.hyperliquidSymbol(for: coin)
        let endTime = Int(Date().timeIntervalSince1970 * 1000)
        let startTime = endTime - (lookbackDays * 24 * 60 * 60 * 1000)
        
        let body: [String: Any] = [
            "type": "candleSnapshot",
            "req": [
                "coin": hlCoin,
                "interval": interval,
                "startTime": startTime,
                "endTime": endTime
            ] as [String: Any]
        ]
        
        return try await postInfoRaw(body)
    }
    
    /// Get asset index by name (e.g., "BTC" -> 0, "PEPE" -> kPEPE index)
    func assetIndex(for name: String) -> Int? {
        assetIndexByName[HyperliquidAssets.hyperliquidSymbol(for: name)]
    }
    
    /// Get asset meta by name
    func assetMeta(for name: String) -> HLAssetMeta? {
        guard let index = assetIndex(for: name), index < assetMetas.count else {
            return nil
        }
        return assetMetas[index]
    }
    
    // MARK: - Exchange API (Signed Actions)
    
    /// Place a market order (IOC at far limit price)
    /// - Parameters:
    ///   - asset: Asset name (e.g., "BTC", "ETH")
    ///   - isBuy: true for long, false for short
    ///   - size: Position size in base asset units
    ///   - slippageBps: Slippage tolerance in basis points (default 50 = 0.5%)
    ///   - reduceOnly: If true, only reduce existing position
    ///   - wallet: User's wallet address for signing
    /// - Returns: Order response with fill details
    func placeMarketOrder(
        asset: String,
        isBuy: Bool,
        size: Double,
        slippageBps: Int = 50,
        reduceOnly: Bool = false,
        wallet: String
    ) async throws -> HLOrderResponse {
        throw HyperliquidError.apiError(Self.executionRoutedToBackend)
    }
    
    /// Place a limit order (not used for retail opens — market/FOK-style only)
    func placeLimitOrder(
        asset: String,
        isBuy: Bool,
        size: Double,
        price: Double,
        reduceOnly: Bool = false,
        postOnly: Bool = false,
        wallet: String
    ) async throws -> HLOrderResponse {
        throw HyperliquidError.apiError(Self.executionRoutedToBackend)
    }
    
    /// Close an entire position at market
    func closePosition(asset: String, wallet: String) async throws -> HLOrderResponse {
        throw HyperliquidError.apiError(Self.executionRoutedToBackend)
    }
    
    /// Update leverage for an asset (isolated margin by default for retail)
    func updateLeverage(asset: String, leverage: Int, isCross: Bool = false, wallet: String) async throws {
        throw HyperliquidError.apiError(Self.executionRoutedToBackend)
    }
    
    /// Cancel order by ID
    func cancelOrder(asset: String, orderId: Int, wallet: String) async throws {
        throw HyperliquidError.apiError(Self.executionRoutedToBackend)
    }
    
    // MARK: - Private Helpers
    
    /// Place orders through the exchange API
    private func placeOrders(_ orders: [HLOrderWire], grouping: String, wallet: String) async throws -> HLOrderResponse {
        let wirePayloads = orders.map { order -> HLOrderWirePayload in
            let tif: HLOrderTIF
            if let limit = order.t.limit {
                tif = limit.tif
            } else {
                tif = .frontendMarket
            }
            return HLOrderWirePayload(
                asset: order.a,
                isBuy: order.b,
                price: order.p,
                size: order.s,
                reduceOnly: order.r,
                tif: tif
            )
        }
        
        let payload = HLOrderActionPayload(orders: wirePayloads, grouping: grouping)
        return try await signAndSendAction(payload, wallet: wallet)
    }
    
    /// Sign an action with EIP-712 and send to exchange API.
    /// Action JSON field order must match Python SDK insertion order for hash verification.
    private func signAndSendAction<T: Encodable & HLActionMsgPackRepresentable & HLActionJSONRepresentable, R: Decodable>(
        _ action: T,
        wallet: String
    ) async throws -> R {
        throw HyperliquidError.apiError(Self.executionRoutedToBackend)
    }
    
    /// Retail market orders must fully fill or fail (no partial resting size).
    private func validateFullMarketFill(_ response: HLOrderResponse, requestedSize: String) throws {
        guard response.status == "ok" else {
            throw HyperliquidError.orderRejected(response.status)
        }
        
        guard let statuses = response.response?.data?.statuses, !statuses.isEmpty else {
            throw HyperliquidError.orderRejected("No fill status returned")
        }
        
        let requested = Double(requestedSize) ?? 0
        var filledTotal = 0.0
        
        for status in statuses {
            switch status {
            case .filled(let filled):
                filledTotal += Double(filled.filled.totalSz) ?? 0
            case .resting:
                throw HyperliquidError.orderRejected("Order did not fully fill — no partial positions for retail trades")
            case .error(let message):
                throw HyperliquidError.orderRejected(message)
            }
        }
        
        guard requested > 0, filledTotal >= requested * 0.999 else {
            throw HyperliquidError.orderRejected(
                "Order only partially filled (\(filledTotal) / \(requestedSize)) — trade canceled"
            )
        }
    }
    
    /// POST to info endpoint
    private func postInfo<T: Decodable>(_ request: HLInfoRequest) async throws -> T {
        let url = URL(string: "\(HyperliquidConfig.apiUrl)/info")!
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        let (data, response) = try await urlSession.data(for: urlRequest)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw HyperliquidError.apiError(errorBody)
        }
        
        let decoder = JSONDecoder()
        return try decoder.decode(T.self, from: data)
    }
    
    /// POST raw dictionary to info endpoint
    private func postInfoRaw<T: Decodable>(_ body: [String: Any]) async throws -> T {
        let url = URL(string: "\(HyperliquidConfig.apiUrl)/info")!
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await urlSession.data(for: urlRequest)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw HyperliquidError.apiError(errorBody)
        }
        
        let decoder = JSONDecoder()
        return try decoder.decode(T.self, from: data)
    }
    
    /// Format price for HL order wire
    private func formatPrice(_ price: Double) -> String {
        TradeFormatters.formatWirePrice(price)
    }
}

// MARK: - Convenience Extensions for Trading

extension HyperliquidClient {
    
    /// Calculate position size from USD notional and price
    func calculateSize(usdAmount: Double, price: Double, asset: String) -> Double {
        guard let meta = assetMeta(for: asset) else { return 0 }
        let rawSize = usdAmount / price
        let multiplier = pow(10.0, Double(meta.szDecimals))
        return floor(rawSize * multiplier) / multiplier
    }
    
    /// Open a leveraged position with USD collateral amount
    /// - Parameters:
    ///   - asset: Asset to trade (e.g., "BTC")
    ///   - direction: "LONG" or "SHORT"
    ///   - leverage: Leverage multiplier (e.g., 5 for 5x)
    ///   - collateralUSD: Collateral in USD
    ///   - wallet: User's wallet address
    /// - Returns: Order response
    func openPosition(
        asset: String,
        direction: String,
        leverage: Int,
        collateralUSD: Double,
        wallet: String
    ) async throws -> HLOrderResponse {
        throw HyperliquidError.apiError(Self.executionRoutedToBackend)
    }
}
