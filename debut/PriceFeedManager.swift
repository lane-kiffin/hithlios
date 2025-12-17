import Foundation
import Combine

// MARK: - Price Feed Manager
// Uses Backend WebSocket exclusively for real-time prices
// Backend (hitone-server) handles all price feeds from venue adapter
class PriceFeedManager: ObservableObject {
    static let shared = PriceFeedManager()
    
    // Published prices - dynamically populated from backend
    @Published var prices: [String: Double] = [:]
    
    @Published var isConnected = false
    @Published var lastUpdate: Date?
    
    private var webSocketTask: URLSessionWebSocketTask?
    private var session: URLSession?
    private var reconnectTimer: Timer?
    private var pingTimer: Timer?
    
    // Backend WebSocket - hitone-server (Railway deployment)
    private let backendWsURL = "wss://hitone-server-1000x-demo.up.railway.app"
    
    private init() {
        // Prices are populated dynamically from backend WebSocket
        // No hardcoded fallback prices - trust the backend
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
        
        guard let url = URL(string: backendWsURL) else {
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
        
        print("🟢 Connected to Backend WebSocket for prices")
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
        
        print("🔴 Disconnected from Backend WebSocket")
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
                
                // Backend format: { "type": "prices", "data": { "ETH": 2500.50, "BTC": 100000, ... } }
                if let type = json["type"] as? String, type == "prices",
                   let priceData = json["data"] as? [String: Double] {
                    DispatchQueue.main.async {
                        for (key, price) in priceData {
                            // Backend sends clean asset names (ETH, BTC, etc.)
                            // Also handle legacy "-PERP" suffix just in case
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
            }
        } catch {
            print("❌ Failed to parse WebSocket message: \(error)")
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
        // Backend expects JSON ping
        let pingMessage = "{\"type\":\"ping\"}"
        webSocketTask?.send(.string(pingMessage)) { [weak self] error in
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
    
    // MARK: - Check if price is available
    func hasPrice(for asset: String) -> Bool {
        return prices[asset] != nil && prices[asset]! > 0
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
