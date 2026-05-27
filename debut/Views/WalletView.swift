import SwiftUI

// MARK: - Recent Trade Activity (wallet screen)

struct RecentTradeActivity: Identifiable {
    let id: String
    let asset: String
    let direction: String
    let realizedPnl: Double
    let date: Date
}

// MARK: - Wallet View

/// Hyperliquid perps account — deposit once, trade many times.
struct WalletView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    @ObservedObject var gameState: SlotGameState

    @State private var showDeposit = false
    @State private var showWithdraw = false
    @State private var showSpotTransfer = false
    @State private var isRefreshing = false
    @State private var recentTrades: [RecentTradeActivity] = []
    @State private var spotBalance: Double = 0
    @State private var isLoadingSpot = false

    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let withdrawalOrange = Color(red: 1.0, green: 0.6, blue: 0.2)
    private let spotBlue = Color(red: 0.4, green: 0.6, blue: 1.0)

    private var balance: Double { gameState.balance }

    var body: some View {
        ZStack {
            Color.menuBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        balanceSection
                        if spotBalance > 0 {
                            spotBalanceSection
                        }
                        actionButtons
                        howItWorksCard
                        walletAddressSection
                        recentTradesSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 40)
                }
            }
        }
        .onAppear {
            refreshBalance()
            loadSpotBalance()
            loadRecentTrades()
        }
        .sheet(isPresented: $showSpotTransfer) {
            SpotToPerpsTransferSheet(
                spotBalance: spotBalance,
                onRefresh: {
                    refreshBalance()
                    loadSpotBalance()
                }
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showDeposit) {
            HyperliquidDepositSheet(
                walletAddress: privyManager.embeddedWalletAddress,
                onRefresh: refreshBalance
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showWithdraw) {
            HyperliquidWithdrawSheet(
                balance: balance,
                onDismiss: { showWithdraw = false }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Geo Restricted

    // MARK: - Header

    private var header: some View {
        HStack {
            Button(action: { HapticManager.shared.buttonPress(); dismiss() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }

            Spacer()

            Text("Wallet")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }

    // MARK: - Balance

    private var balanceSection: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Perps Balance")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))

                if isRefreshing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white.opacity(0.5)))
                        .scaleEffect(0.7)
                }

                Spacer()

                Button(action: refreshBalance) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                        .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                        .animation(isRefreshing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: isRefreshing)
                }
                .disabled(isRefreshing)
            }

            Text("$\(String(format: "%.2f", balance))")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("USDC on Hyperliquid · available to trade")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.4))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Spot Balance

    private var spotBalanceSection: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Spot Balance")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                    
                    Text("$\(String(format: "%.2f", spotBalance))")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("USDC available to transfer")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.4))
                }
                
                Spacer()
                
                Button(action: {
                    HapticManager.shared.buttonPress()
                    showSpotTransfer = true
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 16))
                        Text("Transfer")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(spotBlue)
                    .cornerRadius(10)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(spotBlue.opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(spotBlue.opacity(0.3), lineWidth: 1)
                )
        )
    }

    // MARK: - Actions

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button(action: {
                HapticManager.shared.buttonPress()
                showDeposit = true
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 18))
                    Text("Add Funds")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(profitGreen)
                .cornerRadius(12)
            }

            Button(action: {
                HapticManager.shared.buttonPress()
                showWithdraw = true
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.right.circle.fill")
                        .font(.system(size: 18))
                    Text("Withdraw")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(withdrawalOrange)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(withdrawalOrange.opacity(0.2))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(withdrawalOrange.opacity(0.4), lineWidth: 1)
                        )
                )
            }
        }
    }

    // MARK: - How It Works

    private var howItWorksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14))
                Text(HyperliquidFunding.depositHeadline)
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundColor(profitGreen)

            Text(HyperliquidFunding.depositSummary)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(profitGreen.opacity(0.12))
        )
    }

    // MARK: - Wallet Address

    private var walletAddressSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("YOUR HYPERLIQUID ADDRESS")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.45))

            if let address = privyManager.embeddedWalletAddress {
                Text(address)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))

                Button(action: {
                    UIPasteboard.general.string = address
                    HapticManager.shared.selectionChanged()
                }) {
                    Label("Copy Address", systemImage: "doc.on.doc")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.8))
                }
            } else {
                Text("Connect your wallet to see your deposit address.")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.5))
            }
        }
    }

    // MARK: - Recent Trades

    private var recentTradesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("RECENT TRADES")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))

            if recentTrades.isEmpty {
                Text("No trades yet")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                VStack(spacing: 12) {
                    ForEach(recentTrades) { trade in
                        tradeRow(trade)
                    }
                }
            }
        }
    }

    private func tradeRow(_ trade: RecentTradeActivity) -> some View {
        let isProfit = trade.realizedPnl >= 0
        let accent = isProfit ? profitGreen : Color(red: 1.0, green: 0.35, blue: 0.35)

        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(accent, lineWidth: 2)
                    .frame(width: 40, height: 40)
                Image(systemName: isProfit ? "arrow.up" : "arrow.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("\(trade.asset) · \(trade.direction)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                Text(formatDate(trade.date))
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            Text((isProfit ? "+" : "") + "$\(String(format: "%.2f", trade.realizedPnl))")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(accent)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    // MARK: - Actions

    private func refreshBalance() {
        guard !isRefreshing else { return }
        isRefreshing = true

        Task {
            if let walletAddress = privyManager.embeddedWalletAddress {
                await gameState.refreshHyperliquidBalance(wallet: walletAddress)
            }
            await MainActor.run { isRefreshing = false }
        }
    }

    private func loadRecentTrades() {
        Task {
            do {
                let history = try await BackendAPIManager.shared.fetchHistory(limit: 10)
                await MainActor.run {
                    recentTrades = history.trades.map { trade in
                        RecentTradeActivity(
                            id: trade.id,
                            asset: trade.asset,
                            direction: trade.direction,
                            realizedPnl: trade.realizedPnl,
                            date: trade.createdAt ?? Date()
                        )
                    }
                }
            } catch {
                recentTrades = []
            }
        }
    }
    
    private func loadSpotBalance() {
        guard let address = privyManager.embeddedWalletAddress else { return }
        isLoadingSpot = true
        
        Task {
            do {
                let balance = try await fetchSpotBalanceFromHL(address: address)
                await MainActor.run {
                    spotBalance = balance
                    isLoadingSpot = false
                }
            } catch {
                await MainActor.run {
                    spotBalance = 0
                    isLoadingSpot = false
                }
            }
        }
    }
    
    private func fetchSpotBalanceFromHL(address: String) async throws -> Double {
        let url = URL(string: "https://api.hyperliquid.xyz/info")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = ["type": "spotClearinghouseState", "user": address]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        struct SpotResponse: Decodable {
            struct Balance: Decodable {
                let coin: String
                let total: String
            }
            let balances: [Balance]
        }
        
        let response = try JSONDecoder().decode(SpotResponse.self, from: data)
        let usdcBalance = response.balances.first { $0.coin == "USDC" }
        return Double(usdcBalance?.total ?? "0") ?? 0
    }
}

// MARK: - Spot to Perps Transfer Sheet

struct SpotToPerpsTransferSheet: View {
    @Environment(\.dismiss) var dismiss
    let spotBalance: Double
    var onRefresh: () -> Void
    
    @State private var isTransferring = false
    @State private var transferError: String?
    @State private var transferSuccess = false
    
    private let spotBlue = Color(red: 0.4, green: 0.6, blue: 1.0)
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Transfer to Perps")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 8)
            
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Available in Spot")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.5))
                        
                        Text("$\(String(format: "%.2f", spotBalance)) USDC")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }
                    
                    if transferSuccess {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(profitGreen)
                            Text("Transfer complete!")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(profitGreen)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(profitGreen.opacity(0.12)))
                    } else if let error = transferError {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundColor(.red)
                            Text(error)
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.8))
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.red.opacity(0.12)))
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.right.circle.fill")
                                    .foregroundColor(spotBlue)
                                Text("Move to Trading")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            
                            Text("Transfer all \(String(format: "%.2f", spotBalance)) USDC from Spot to your trading (perps) wallet.")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.7))
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(spotBlue.opacity(0.12)))
                    }
                    
                    if !transferSuccess {
                        Button(action: {
                            Task { await performTransfer() }
                        }) {
                            HStack(spacing: 8) {
                                if isTransferring {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .black))
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "arrow.right.circle.fill")
                                }
                                Text(isTransferring ? "Transferring..." : "Transfer All to Perps")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(spotBalance > 0 ? profitGreen : Color.gray)
                            .cornerRadius(12)
                        }
                        .disabled(isTransferring || spotBalance <= 0)
                    }
                    
                    Button(action: {
                        HapticManager.shared.buttonPress()
                        onRefresh()
                        dismiss()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: transferSuccess ? "checkmark" : "arrow.clockwise")
                            Text(transferSuccess ? "Done" : "Refresh & Close")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(.white.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .background(Color.menuBackground)
    }
    
    private func performTransfer() async {
        guard spotBalance > 0 else { return }
        
        isTransferring = true
        transferError = nil
        
        do {
            try await SpotToPerpsTransferService.shared.transferSpotToPerps(amount: spotBalance)
            await MainActor.run {
                transferSuccess = true
                isTransferring = false
                HapticManager.shared.tradeComplete()
            }
        } catch {
            await MainActor.run {
                transferError = error.localizedDescription
                isTransferring = false
                HapticManager.shared.error()
            }
        }
    }
}

// MARK: - Spot to Perps Transfer Service

@MainActor
final class SpotToPerpsTransferService {
    static let shared = SpotToPerpsTransferService()
    private init() {}
    
    func transferSpotToPerps(amount: Double) async throws {
        let nonce = Int64(Date().timeIntervalSince1970 * 1000)
        
        let action: [String: Any] = [
            "type": "usdClassTransfer",
            "hyperliquidChain": "Mainnet",
            "signatureChainId": "0xa4b1",
            "amount": String(format: "%.8f", amount),
            "toPerp": true,
            "nonce": nonce
        ]
        
        let typedData = buildUsdClassTransferTypedData(
            hyperliquidChain: "Mainnet",
            amount: String(format: "%.8f", amount),
            toPerp: true,
            nonce: nonce
        )
        
        let signature = try await PrivyManager.shared.signTypedData(typedData)
        
        try await postTransferToHL(action: action, signature: signature, nonce: nonce)
    }
    
    private func buildUsdClassTransferTypedData(
        hyperliquidChain: String,
        amount: String,
        toPerp: Bool,
        nonce: Int64
    ) -> EIP712TypedData {
        let types: [String: [EIP712TypeDefinition]] = [
            "EIP712Domain": [
                EIP712TypeDefinition(name: "name", type: "string"),
                EIP712TypeDefinition(name: "version", type: "string"),
                EIP712TypeDefinition(name: "chainId", type: "uint256"),
                EIP712TypeDefinition(name: "verifyingContract", type: "address")
            ],
            "HyperliquidTransaction:UsdClassTransfer": [
                EIP712TypeDefinition(name: "hyperliquidChain", type: "string"),
                EIP712TypeDefinition(name: "amount", type: "string"),
                EIP712TypeDefinition(name: "toPerp", type: "bool"),
                EIP712TypeDefinition(name: "nonce", type: "uint64")
            ]
        ]
        
        let domain = EIP712Domain(
            name: "HyperliquidSignTransaction",
            version: "1",
            chainId: 42161,
            verifyingContract: "0x0000000000000000000000000000000000000000"
        )
        
        let message: [String: AnyCodable] = [
            "hyperliquidChain": AnyCodable(hyperliquidChain),
            "amount": AnyCodable(amount),
            "toPerp": AnyCodable(toPerp),
            "nonce": AnyCodable(nonce)
        ]
        
        return EIP712TypedData(
            types: types,
            primaryType: "HyperliquidTransaction:UsdClassTransfer",
            domain: domain,
            message: message
        )
    }
    
    private func postTransferToHL(action: [String: Any], signature: HyperliquidSignature, nonce: Int64) async throws {
        let url = URL(string: "https://api.hyperliquid.xyz/exchange")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let payload: [String: Any] = [
            "action": action,
            "nonce": nonce,
            "signature": [
                "r": signature.r,
                "s": signature.s,
                "v": signature.v
            ]
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SpotTransferError.invalidResponse
        }
        
        if httpResponse.statusCode != 200 {
            let body = String(data: data, encoding: .utf8) ?? "Unknown error"
            print("❌ Spot transfer failed: \(body)")
            throw SpotTransferError.apiError(body)
        }
        
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let status = json["status"] as? String, status != "ok" {
            let errorMsg = (json["response"] as? [String: Any])?["error"] as? String ?? status
            throw SpotTransferError.apiError(errorMsg)
        }
        
        print("✅ Spot to perps transfer successful")
    }
}

enum SpotTransferError: LocalizedError {
    case invalidResponse
    case apiError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from server"
        case .apiError(let message):
            return message
        }
    }
}

// MARK: - Deposit Sheet

struct HyperliquidDepositSheet: View {
    @Environment(\.dismiss) var dismiss
    let walletAddress: String?
    var onRefresh: () -> Void

    @State private var copied = false

    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)

    var body: some View {
        VStack(spacing: 0) {
            sheetHeader(title: "Add Funds")

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    Text(HyperliquidFunding.depositSummary)
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.85))

                    if let address = walletAddress {
                        addressBlock(address)
                    }

                    stepsBlock

                    Button(action: {
                        HapticManager.shared.buttonPress()
                        HyperliquidFunding.openApp()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "safari")
                            Text("Open Hyperliquid")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(profitGreen)
                        .cornerRadius(12)
                    }

                    Button(action: {
                        HapticManager.shared.buttonPress()
                        onRefresh()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.clockwise")
                            Text("Refresh Balance")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(.white.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
                    }

                    Text("Minimum deposit: $\(Int(HyperliquidFunding.minimumDepositUSDC)) USDC from \(HyperliquidFunding.depositSourceNetwork). Smaller amounts may not credit.")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.45))
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .background(Color.menuBackground)
    }

    private var stepsBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(HyperliquidFunding.depositSteps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(profitGreen))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                        Text(step.detail)
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.65))
                    }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
    }

    private func addressBlock(_ address: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your wallet address")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))

            Text(address)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundColor(.white)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))

            Button(action: {
                UIPasteboard.general.string = address
                HapticManager.shared.selectionChanged()
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                    Text(copied ? "Copied!" : "Copy Address")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(profitGreen)
                .cornerRadius(12)
            }
        }
    }

    private func sheetHeader(title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Spacer()
            Button(action: { dismiss() }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
}

// MARK: - Withdraw Sheet

struct HyperliquidWithdrawSheet: View {
    @Environment(\.dismiss) var dismiss
    let balance: Double
    var onDismiss: () -> Void

    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Withdraw")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 8)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Available to withdraw: **$\(String(format: "%.2f", balance))**")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.85))

                    Text(HyperliquidFunding.withdrawSummary)
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.7))
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(profitGreen.opacity(0.12)))

                    Button(action: {
                        HapticManager.shared.buttonPress()
                        HyperliquidFunding.openApp()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "safari")
                            Text("Withdraw on Hyperliquid")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(profitGreen)
                        .cornerRadius(12)
                    }

                    Button(action: {
                        onDismiss()
                        dismiss()
                    }) {
                        Text("Done")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white.opacity(0.8))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .background(Color.menuBackground)
    }
}

#Preview {
    WalletView(privyManager: PrivyManager(), gameState: SlotGameState())
}
