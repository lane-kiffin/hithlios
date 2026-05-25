import Foundation
import Combine

// MARK: - Price Feed Manager
// Hyperliquid WebSocket allMids + REST bootstrap for live prices and 24h change
@MainActor
class PriceFeedManager: ObservableObject {
    static let shared = PriceFeedManager()
    
    @Published private(set) var prices: [String: Double] = [:]
    @Published private(set) var dayChangePercent: [String: Double] = [:]
    @Published private(set) var isConnected = false
    @Published private(set) var lastUpdate: Date?
    @Published private(set) var isRefreshing = false
    
    private var webSocketTask: URLSessionWebSocketTask?
    private nonisolated(unsafe) var session: URLSession?
    private var reconnectTimer: Timer?
    private var pingTimer: Timer?
    private var statsRefreshTimer: Timer?
    
    private var hyperliquidWsURL: String { HyperliquidConfig.wsUrl }
    
    private init() {}
    
    // MARK: - Public API
    
    func ensureConnected() {
        connect()
    }
    
    func refreshMarketData() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        
        do {
            let client = HyperliquidClient.shared
            if client.assetMetas.isEmpty {
                _ = try await client.fetchMeta()
            }
            
            let mids = try await client.fetchAllMids()
            applyMids(mids)
            
            let metaCtx = try await client.fetchMetaAndAssetCtxs()
            applyDayChanges(universe: metaCtx.universe, contexts: metaCtx.assetCtxs)
            HyperliquidAssetCatalog.shared.rebuild(universe: metaCtx.universe, contexts: metaCtx.assetCtxs)
            
            lastUpdate = Date()
        } catch {
            print("⚠️ Failed to refresh market data: \(error.localizedDescription)")
        }
    }
    
    func getPrice(for asset: String) -> Double {
        prices[asset] ?? 0
    }
    
    func dayChange(for asset: String) -> Double? {
        dayChangePercent[asset]
    }
    
    func hasPrice(for asset: String) -> Bool {
        if let price = prices[asset], price > 0 { return true }
        return false
    }
    
    // MARK: - Connect
    
    func connect() {
        guard webSocketTask == nil else { return }
        
        let configuration = URLSessionConfiguration.default
        configuration.waitsForConnectivity = true
        session = URLSession(configuration: configuration)
        
        guard let url = URL(string: hyperliquidWsURL) else {
            print("Invalid WebSocket URL")
            return
        }
        
        webSocketTask = session?.webSocketTask(with: url)
        webSocketTask?.resume()
        
        receiveMessage()
        startPingTimer()
        startStatsRefreshTimer()
        subscribeToAllMids()
        
        isConnected = true
        print("🟢 Connected to Hyperliquid WebSocket for prices")
        
        Task { await refreshMarketData() }
    }
    
    func disconnect() {
        pingTimer?.invalidate()
        pingTimer = nil
        statsRefreshTimer?.invalidate()
        statsRefreshTimer = nil
        reconnectTimer?.invalidate()
        reconnectTimer = nil
        
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        session = nil
        
        isConnected = false
        print("🔴 Disconnected from Hyperliquid WebSocket")
    }
    
    // MARK: - WebSocket
    
    private func subscribeToAllMids() {
        let subscribeMessage: [String: Any] = [
            "method": "subscribe",
            "subscription": ["type": "allMids"]
        ]
        
        guard let data = try? JSONSerialization.data(withJSONObject: subscribeMessage),
              let jsonString = String(data: data, encoding: .utf8) else { return }
        
        webSocketTask?.send(.string(jsonString)) { error in
            if let error = error {
                print("❌ Failed to subscribe to allMids: \(error)")
            } else {
                print("📊 Subscribed to Hyperliquid allMids")
            }
        }
    }
    
    private func receiveMessage() {
        webSocketTask?.receive { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .success(let message):
                    switch message {
                    case .string(let text):
                        self.handleMessage(text)
                    case .data(let data):
                        if let text = String(data: data, encoding: .utf8) {
                            self.handleMessage(text)
                        }
                    @unknown default:
                        break
                    }
                    self.receiveMessage()
                case .failure(let error):
                    print("❌ WebSocket error: \(error.localizedDescription)")
                    self.handleDisconnect()
                }
            }
        }
    }
    
    private func handleMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        
        if let channel = json["channel"] as? String, channel == "allMids",
           let channelData = json["data"] as? [String: Any],
           let mids = channelData["mids"] as? [String: String] {
            applyMids(mids)
            lastUpdate = Date()
            return
        }
        
        if let method = json["method"] as? String, method == "subscribe" {
            print("✅ Hyperliquid subscription confirmed")
            return
        }
        
        if json["channel"] as? String == "pong" { return }
        
        if let error = json["error"] as? String {
            print("❌ Hyperliquid WebSocket error: \(error)")
        }
    }
    
    // MARK: - Apply Updates
    
    private func applyMids(_ mids: [String: String]) {
        for (hlAsset, priceStr) in mids {
            guard let price = Double(priceStr) else { continue }
            prices[hlAsset] = price
        }
    }
    
    private func applyDayChanges(universe: [HLAssetMeta], contexts: [HLAssetContext]) {
        for (index, meta) in universe.enumerated() {
            guard meta.isActive, index < contexts.count else { continue }
            let ctx = contexts[index]
            guard let markPx = Double(ctx.markPx),
                  let prevDayPx = Double(ctx.prevDayPx),
                  let pct = HyperliquidAssets.dayChangePercent(markPx: markPx, prevDayPx: prevDayPx) else { continue }
            
            dayChangePercent[meta.name] = pct
            prices[meta.name] = markPx
        }
    }
    
    // MARK: - Timers
    
    private func startPingTimer() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: AppConfig.websocketPingInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.sendPing() }
        }
    }
    
    private func startStatsRefreshTimer() {
        statsRefreshTimer?.invalidate()
        statsRefreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refreshMarketData() }
        }
    }
    
    private func sendPing() {
        webSocketTask?.send(.string("{\"method\":\"ping\"}")) { [weak self] error in
            if error != nil {
                Task { @MainActor in self?.handleDisconnect() }
            }
        }
    }
    
    private func handleDisconnect() {
        isConnected = false
        webSocketTask = nil
        
        reconnectTimer?.invalidate()
        reconnectTimer = Timer.scheduledTimer(withTimeInterval: AppConfig.websocketReconnectDelay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                print("🔄 Attempting price feed reconnect...")
                self?.connect()
            }
        }
    }
}

// MARK: - Formatting

extension PriceFeedManager {
    func formattedPrice(for asset: String) -> String {
        TradeFormatters.formatPrice(getPrice(for: asset))
    }
    
    func formattedDayChange(for asset: String) -> String? {
        guard let pct = dayChange(for: asset) else { return nil }
        return TradeFormatters.formatPercent(pct)
    }
}
