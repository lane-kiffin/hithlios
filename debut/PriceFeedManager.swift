import Foundation
import Combine

// MARK: - Price Feed Manager
// Supports both Backend WebSocket and direct Binance Futures WebSocket
class PriceFeedManager: ObservableObject {
    static let shared = PriceFeedManager()
    
    // Published prices
    @Published var prices: [String: Double] = [
        "FART": 0,
        "BONK": 0,
        "WIF": 0
    ]
    
    @Published var isConnected = false
    @Published var lastUpdate: Date?
    
    private var webSocketTask: URLSessionWebSocketTask?
    private var session: URLSession?
    private var reconnectTimer: Timer?
    private var pingTimer: Timer?
    
    // Backend WebSocket - Production Railway
    private let backendWsURL = "wss://1000x-production-b76c.up.railway.app"
    // private let backendWsURL = "ws://localhost:3001"  // Local development
    // Binance Futures symbols:
    // - BONK: 1000BONKUSDT (1000x contract)
    // - FARTCOIN: FARTCOINUSDT
    // - WIF: WIFUSDT
    private let binanceWsURL = "wss://fstream.binance.com/stream?streams=fartcoinusdt@markPrice/1000bonkusdt@markPrice/wifusdt@markPrice"
    
    // Use backend WebSocket for price feeds (production Railway)
    var useBackend = true  // true = Backend WebSocket, false = Binance direct
    
    // Asset symbols for the game
    var availableAssets = ["FART", "BONK", "WIF"]
    
    private init() {
        // Start with fallback prices
        prices = [
            "FART": 0.0001,
            "BONK": 0.00002,
            "WIF": 2.5
        ]
    }
    
    // MARK: - Update Price (called from BackendAPIManager)
    func updatePrice(asset: String, price: Double) {
        DispatchQueue.main.async {
            self.prices[asset] = price
            self.lastUpdate = Date()
        }
    }
    
    // Update all prices at once
    func updatePrices(_ newPrices: [String: Double]) {
        DispatchQueue.main.async {
            for (asset, price) in newPrices {
                self.prices[asset] = price
            }
            self.lastUpdate = Date()
        }
    }
    
    // MARK: - Connect
    func connect() {
        guard webSocketTask == nil else { return }
        
        let configuration = URLSessionConfiguration.default
        configuration.waitsForConnectivity = true
        session = URLSession(configuration: configuration)
        
        let wsURL = useBackend ? backendWsURL : binanceWsURL
        
        guard let url = URL(string: wsURL) else {
            print("Invalid WebSocket URL")
            return
        }
        
        webSocketTask = session?.webSocketTask(with: url)
        webSocketTask?.resume()
        
        receiveMessage()
        startPingTimer()
        
        DispatchQueue.main.async {
            self.isConnected = true
        }
        
        print("🟢 Connected to \(self.useBackend ? "Backend" : "Binance") WebSocket")
    }
    
    // MARK: - Disconnect
    func disconnect() {
        pingTimer?.invalidate()
        pingTimer = nil
        reconnectTimer?.invalidate()
        reconnectTimer = nil
        
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        session = nil
        
        DispatchQueue.main.async {
            self.isConnected = false
        }
        
        print("🔴 Disconnected from \(useBackend ? "Backend" : "Binance") WebSocket")
    }
    
    // MARK: - Receive Messages
    private func receiveMessage() {
        webSocketTask?.receive { [weak self] result in
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    self?.handleMessage(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        self?.handleMessage(text)
                    }
                @unknown default:
                    break
                }
                // Continue receiving
                self?.receiveMessage()
                
            case .failure(let error):
                print("❌ WebSocket error: \(error.localizedDescription)")
                self?.handleDisconnect()
            }
        }
    }
    
    // MARK: - Handle Price Message
    private func handleMessage(_ text: String) {
        guard let data = text.data(using: .utf8) else { return }
        
        do {
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                
                // Backend format: { "type": "prices", "data": { "ETH-PERP": 2500.50, ... } }
                if let type = json["type"] as? String, type == "prices",
                   let priceData = json["data"] as? [String: Double] {
                    DispatchQueue.main.async {
                        for (key, price) in priceData {
                            // Strip "-PERP" suffix to get asset name (ETH-PERP -> ETH)
                            let asset = key.replacingOccurrences(of: "-PERP", with: "")
                            self.prices[asset] = price
                        }
                        self.lastUpdate = Date()
                    }
                    return
                }
                
                // Backend pong
                if let type = json["type"] as? String, type == "pong" {
                    return
                }
                
                // Backend position_closed event
                if let type = json["type"] as? String, type == "position_closed",
                   let positionData = json["data"] as? [String: Any] {
                    DispatchQueue.main.async {
                        NotificationCenter.default.post(
                            name: Notification.Name("positionClosed"),
                            object: nil,
                            userInfo: positionData
                        )
                    }
                    return
                }
                
                // Binance stream format: { "stream": "btcusdt@markPrice", "data": { "s": "BTCUSDT", "p": "50000.00", ... } }
                if let streamData = json["data"] as? [String: Any],
                   let symbol = streamData["s"] as? String,
                   let priceString = streamData["p"] as? String,
                   let price = Double(priceString) {
                    
                    // Map Binance symbols to our asset names
                    var asset: String?
                    let upperSymbol = symbol.uppercased()
                    if upperSymbol == "FARTCOINUSDT" {
                        asset = "FART"
                    } else if upperSymbol == "1000BONKUSDT" {
                        asset = "BONK"
                        // For 1000BONK, the price is already per token (not per 1000)
                        // Binance returns the mark price per token
                    } else if upperSymbol == "WIFUSDT" {
                        asset = "WIF"
                    }
                    
                    if let asset = asset {
                        DispatchQueue.main.async {
                            self.prices[asset] = price
                            self.lastUpdate = Date()
                            print("📊 Price update: \(asset) (\(symbol)) = $\(price)")
                        }
                    } else {
                        print("⚠️ Unknown symbol received: \(symbol)")
                    }
                }
            }
        } catch {
            print("❌ Failed to parse message: \(error)")
            print("Raw message: \(text)")
        }
    }
    
    // MARK: - Ping/Pong to keep alive
    private func startPingTimer() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.sendPing()
        }
    }
    
    private func sendPing() {
        if useBackend {
            // Backend expects JSON ping
            let pingMessage = "{\"type\":\"ping\"}"
            webSocketTask?.send(.string(pingMessage)) { [weak self] error in
                if let error = error {
                    print("Ping failed: \(error)")
                    self?.handleDisconnect()
                }
            }
        } else {
            // Binance uses WebSocket ping/pong
            webSocketTask?.sendPing { [weak self] error in
                if let error = error {
                    print("Ping failed: \(error)")
                    self?.handleDisconnect()
                }
            }
        }
    }
    
    // MARK: - Reconnection
    private func handleDisconnect() {
        DispatchQueue.main.async {
            self.isConnected = false
        }
        
        webSocketTask = nil
        
        // Auto-reconnect after 3 seconds
        reconnectTimer?.invalidate()
        reconnectTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
            print("🔄 Attempting to reconnect...")
            self?.connect()
        }
    }
    
    // MARK: - Get Current Price
    func getPrice(for asset: String) -> Double {
        return prices[asset] ?? 0
    }
    
    // MARK: - Get Random Asset
    func getRandomAsset() -> String {
        return availableAssets.randomElement() ?? "FART"
    }
}

// MARK: - Price Display Helper
extension PriceFeedManager {
    func formattedPrice(for asset: String) -> String {
        let price = getPrice(for: asset)
        if price < 1 {
            return String(format: "$%.4f", price)
        } else if price < 100 {
            return String(format: "$%.2f", price)
        } else {
            return String(format: "$%.2f", price)
        }
    }
}
