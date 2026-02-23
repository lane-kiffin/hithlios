import Foundation
import Combine

/// Service for on-chain wallet operations
/// Handles balance fetching, transaction building, and network config
class WalletService: ObservableObject {
    static let shared = WalletService()
    
    // MARK: - Published State
    @Published var onChainBalance: Double = 0
    @Published var isLoadingBalance: Bool = false
    @Published var networkConfig: NetworkConfig?
    
    // MARK: - Private State
    private var configCache: NetworkConfig?
    private var configFetchTask: Task<NetworkConfig, Error>?
    
    private init() {}
    
    // MARK: - Network Config
    
    /// Fetch network configuration from backend (cached)
    func fetchNetworkConfig() async throws -> NetworkConfig {
        // Return cached config if available
        if let cached = configCache {
            return cached
        }
        
        // If already fetching, wait for that task
        if let existingTask = configFetchTask {
            return try await existingTask.value
        }
        
        // Start new fetch
        let task = Task<NetworkConfig, Error> {
            let health = try await BackendAPIManager.shared.fetchConfig()
            let config = try NetworkConfig(from: health)
            await MainActor.run {
                self.configCache = config
                self.networkConfig = config
            }
            return config
        }
        
        configFetchTask = task
        
        do {
            let result = try await task.value
            configFetchTask = nil
            return result
        } catch {
            configFetchTask = nil
            throw error
        }
    }
    
    /// Clear cached network config
    func clearConfigCache() {
        configCache = nil
        networkConfig = nil
    }
    
    // MARK: - On-Chain Balance
    
    /// Fetch USDM balance from on-chain
    /// - Parameter walletAddress: The wallet address to check
    /// - Returns: Balance in USDM dollars
    func fetchOnChainBalance(walletAddress: String) async throws -> Double {
        await MainActor.run {
            isLoadingBalance = true
        }
        
        defer {
            Task { @MainActor in
                isLoadingBalance = false
            }
        }
        
        // Get network config
        print("🔗 Fetching network config...")
        let config = try await fetchNetworkConfig()
        print("🔗 Config: chainId=\(config.chainId), usdmAddress=\(config.usdmAddress), rpcUrl=\(config.rpcUrl)")
        
        // Build JSON-RPC request for balanceOf
        print("🔗 Calling balanceOf for \(walletAddress)...")
        let balance = try await callBalanceOf(
            contractAddress: config.usdmAddress,
            walletAddress: walletAddress,
            rpcUrl: config.rpcUrl
        )
        
        await MainActor.run {
            self.onChainBalance = balance
        }
        
        print("💰 On-chain USDM balance: $\(String(format: "%.2f", balance)) for \(walletAddress.prefix(10))...")
        return balance
    }
    
    /// Refresh balance for the current wallet
    func refreshBalance(for walletAddress: String?) async {
        guard let address = walletAddress else { return }
        
        do {
            _ = try await fetchOnChainBalance(walletAddress: address)
        } catch {
            print("⚠️ Failed to refresh on-chain balance: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Transaction Building
    
    /// Build ERC20 transfer call data
    /// - Parameters:
    ///   - to: Recipient address (deposit address)
    ///   - amount: Amount in whole dollars
    /// - Returns: Hex-encoded call data
    func buildTransferCallData(to: String, amount: Int) -> String {
        // ERC20 transfer(address,uint256) selector: 0xa9059cbb
        let selector = "a9059cbb"
        
        // Pad recipient address to 32 bytes (remove 0x prefix, pad to 64 chars)
        let toAddress = to.hasPrefix("0x") ? String(to.dropFirst(2)) : to
        let paddedTo = String(repeating: "0", count: 64 - toAddress.count) + toAddress.lowercased()
        
        // Convert amount to wei (18 decimals) and pad to 32 bytes
        // For amounts 1-100, we can safely use string manipulation
        // amount * 10^18 = amount followed by 18 zeros
        let amountHex = amountToWeiHex(amount)
        let paddedAmount = String(repeating: "0", count: 64 - amountHex.count) + amountHex
        
        return "0x" + selector + paddedTo + paddedAmount
    }
    
    /// Convert whole dollar amount to wei as hex string
    /// For amounts 1-100, this is simply the amount followed by 18 zeros in hex
    private func amountToWeiHex(_ amount: Int) -> String {
        // amount * 10^18
        // 10^18 = 0xde0b6b3a7640000
        // We can use Decimal for this calculation
        let wei = Decimal(amount) * Decimal(sign: .plus, exponent: 18, significand: 1)
        let weiInt = NSDecimalNumber(decimal: wei).uint64Value
        
        // For amounts up to 100 USDM, this fits in UInt64
        // 100 * 10^18 = 10^20 which is ~5.4 * 10^19, exceeds UInt64
        // So we need string-based multiplication for safety
        
        // Simple approach: amount as string + "000000000000000000" (18 zeros)
        // Then convert that decimal string to hex
        let weiString = "\(amount)" + String(repeating: "0", count: 18)
        return decimalStringToHex(weiString)
    }
    
    /// Convert a decimal string to hex
    private func decimalStringToHex(_ decimalString: String) -> String {
        var result = ""
        var decimal = Array(decimalString)
        
        // Repeatedly divide by 16 and collect remainders
        while !decimal.isEmpty && !(decimal.count == 1 && decimal[0] == "0") {
            var remainder = 0
            var newDecimal: [Character] = []
            
            for digit in decimal {
                let value = remainder * 10 + Int(String(digit))!
                let quotient = value / 16
                remainder = value % 16
                
                if !newDecimal.isEmpty || quotient > 0 {
                    newDecimal.append(Character(String(quotient)))
                }
            }
            
            let hexDigit = String(remainder, radix: 16)
            result = hexDigit + result
            decimal = newDecimal.isEmpty ? ["0"] : newDecimal
        }
        
        return result.isEmpty ? "0" : result
    }
    
    /// Build transaction parameters for signing
    /// - Parameters:
    ///   - amount: Amount in whole dollars
    ///   - walletAddress: Sender wallet address
    /// - Returns: Transaction parameters dictionary
    func buildTransactionParams(amount: Int, walletAddress: String) async throws -> [String: Any] {
        // Validate amount
        guard amount >= AppConfig.minDepositAmount && amount <= AppConfig.maxDepositAmount else {
            throw WalletError.invalidAmount
        }
        
        let config = try await fetchNetworkConfig()
        
        // Build call data
        let data = buildTransferCallData(to: config.depositAddress, amount: amount)
        
        // Fetch nonce and gas prices from RPC
        let nonce = try await fetchNonce(walletAddress: walletAddress, rpcUrl: config.rpcUrl)
        let gasPrices = try await fetchGasPrices(rpcUrl: config.rpcUrl)
        
        return [
            "from": walletAddress,
            "to": config.usdmAddress,
            "data": data,
            "gas": "0x30d40", // 200,000 gas
            "nonce": "0x" + String(nonce, radix: 16),
            "chainId": "0x" + String(config.chainId, radix: 16),
            "maxFeePerGas": gasPrices.maxFeePerGas,
            "maxPriorityFeePerGas": gasPrices.maxPriorityFeePerGas
        ]
    }
    
    // MARK: - JSON-RPC Helpers
    
    /// Call ERC20 balanceOf via JSON-RPC
    private func callBalanceOf(contractAddress: String, walletAddress: String, rpcUrl: String) async throws -> Double {
        // balanceOf(address) selector: 0x70a08231
        let selector = "70a08231"
        let paddedAddress = String(repeating: "0", count: 24) + (walletAddress.hasPrefix("0x") ? String(walletAddress.dropFirst(2)) : walletAddress).lowercased()
        let data = "0x" + selector + paddedAddress
        
        print("🔗 RPC call data: \(data)")
        
        let params: [[String: String]] = [
            ["to": contractAddress, "data": data],
        ]
        
        let result = try await jsonRpcCall(
            method: "eth_call",
            params: [params[0], "latest"] as [Any],
            rpcUrl: rpcUrl
        )
        
        guard let hexBalance = result as? String else {
            throw WalletError.networkError("Invalid balance response")
        }
        
        print("🔗 RPC response: \(hexBalance)")
        
        // Parse hex balance to Double
        // Remove 0x prefix
        var hexString = hexBalance.hasPrefix("0x") ? String(hexBalance.dropFirst(2)) : hexBalance
        // Trim leading zeros
        while hexString.count > 1 && hexString.hasPrefix("0") {
            hexString = String(hexString.dropFirst())
        }
        
        print("🔗 Parsed hex: \(hexString)")
        
        // Convert hex to Decimal for precise calculation
        guard let balanceWei = UInt64(hexString, radix: 16) else {
            // For very large balances, use string-based calculation
            let balance = parseHexBalanceToDouble(hexString)
            print("🔗 Calculated balance (large): \(balance)")
            return balance
        }
        
        // Simple division for normal-sized balances (up to ~18 quintillion wei)
        let balance = Double(balanceWei) / 1_000_000_000_000_000_000.0
        
        print("🔗 Calculated balance: \(balance)")
        
        return balance
    }
    
    /// Parse large hex balance to Double when it doesn't fit in UInt64
    private func parseHexBalanceToDouble(_ hexString: String) -> Double {
        // For very large numbers, we use Decimal for precision
        var result: Decimal = 0
        let base: Decimal = 16
        
        for char in hexString.lowercased() {
            let digit: Decimal
            if let d = Int(String(char), radix: 16) {
                digit = Decimal(d)
            } else {
                continue
            }
            result = result * base + digit
        }
        
        // Divide by 10^18 (USDM decimals)
        let divisor: Decimal = 1_000_000_000_000_000_000
        let balance = result / divisor
        
        return NSDecimalNumber(decimal: balance).doubleValue
    }
    
    /// Fetch transaction count (nonce) for an address
    private func fetchNonce(walletAddress: String, rpcUrl: String) async throws -> Int {
        let result = try await jsonRpcCall(
            method: "eth_getTransactionCount",
            params: [walletAddress, "pending"],
            rpcUrl: rpcUrl
        )
        
        guard let hexNonce = result as? String else {
            throw WalletError.networkError("Invalid nonce response")
        }
        
        return Int(hexNonce.dropFirst(2), radix: 16) ?? 0
    }
    
    /// Fetch current gas prices
    private func fetchGasPrices(rpcUrl: String) async throws -> (maxFeePerGas: String, maxPriorityFeePerGas: String) {
        // Get base fee from latest block
        let blockResult = try await jsonRpcCall(
            method: "eth_getBlockByNumber",
            params: ["latest", false],
            rpcUrl: rpcUrl
        )
        
        var baseFee: UInt64 = 1_000_000_000 // 1 gwei default
        if let block = blockResult as? [String: Any],
           let baseFeeHex = block["baseFeePerGas"] as? String {
            baseFee = UInt64(baseFeeHex.dropFirst(2), radix: 16) ?? baseFee
        }
        
        // Add buffer for maxFeePerGas (2x base fee)
        let maxFee = baseFee * 2
        let maxPriorityFee = min(baseFee / 10, 1_000_000_000) // 10% of base or 1 gwei
        
        return (
            maxFeePerGas: "0x" + String(maxFee, radix: 16),
            maxPriorityFeePerGas: "0x" + String(max(maxPriorityFee, 1), radix: 16)
        )
    }
    
    /// Generic JSON-RPC call
    private func jsonRpcCall(method: String, params: [Any], rpcUrl: String) async throws -> Any {
        guard let url = URL(string: rpcUrl) else {
            throw WalletError.networkError("Invalid RPC URL")
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "jsonrpc": "2.0",
            "method": method,
            "params": params,
            "id": 1
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw WalletError.networkError("RPC request failed")
        }
        
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw WalletError.networkError("Invalid RPC response")
        }
        
        if let error = json["error"] as? [String: Any],
           let message = error["message"] as? String {
            throw WalletError.networkError(message)
        }
        
        guard let result = json["result"] else {
            throw WalletError.networkError("No result in RPC response")
        }
        
        return result
    }
}
