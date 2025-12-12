import Foundation
import Combine

// MARK: - Price Feed Manager
// Connects directly to Binance Futures WebSocket for real-time perp prices
class PriceFeedManager: ObservableObject {
    static let shared = PriceFeedManager()
    
    // Published prices
    @Published var prices: [String: Double] = [
        "BTC": 0,
        "ETH": 0,
        "SOL": 0
    ]
    
    @Published var isConnected = false
    @Published var lastUpdate: Date?
    
    private var webSocketTask: URLSessionWebSocketTask?
    private var session: URLSession?
    private var reconnectTimer: Timer?
    private var pingTimer: Timer?
    
    // Binance Futures (Perp) WebSocket - Mark Price stream
    private let wsURL = "wss://fstream.binance.com/stream?streams=btcusdt@markPrice/ethusdt@markPrice/solusdt@markPrice"
    
    // Asset symbols for the game
    let availableAssets = ["BTC", "ETH", "SOL"]
    
    private init() {
        // Start with fallback prices
        prices = [
            "BTC": 97500,
            "ETH": 3450,
            "SOL": 185
        ]
    }
    
    // MARK: - Connect
    func connect() {
        guard webSocketTask == nil else { return }
        
        let configuration = URLSessionConfiguration.default
        configuration.waitsForConnectivity = true
        session = URLSession(configuration: configuration)
        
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
        
        print("🟢 Connected to Binance Futures WebSocket")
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
        
        print("🔴 Disconnected from Binance WebSocket")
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
            // Binance stream format: { "stream": "btcusdt@markPrice", "data": {...} }
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let streamData = json["data"] as? [String: Any],
               let symbol = streamData["s"] as? String,
               let priceString = streamData["p"] as? String,
               let price = Double(priceString) {
                
                // Extract asset from symbol (BTCUSDT -> BTC)
                let asset = symbol.replacingOccurrences(of: "USDT", with: "")
                
                DispatchQueue.main.async {
                    self.prices[asset] = price
                    self.lastUpdate = Date()
                }
            }
        } catch {
            print("Failed to parse message: \(error)")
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
        webSocketTask?.sendPing { [weak self] error in
            if let error = error {
                print("Ping failed: \(error)")
                self?.handleDisconnect()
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
        return availableAssets.randomElement() ?? "BTC"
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
