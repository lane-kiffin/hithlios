import SwiftUI

// MARK: - Wallet Transaction Types (for Recent Activity UI)
struct LocalWalletTransaction: Identifiable {
    let id = UUID()
    let type: TransactionType
    let amount: Double
    let date: Date
}

// MARK: - Wallet View
/// Consolidated deposit/withdraw page with balance, Add Funds, Withdraw, Export, and Recent Activity.
struct WalletView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    @ObservedObject var gameState: SlotGameState
    @StateObject private var walletService = WalletService.shared
    
    @State private var showAddFunds = false
    @State private var showWithdraw = false
    @State private var isRefreshing = false
    @State private var recentTransactions: [LocalWalletTransaction] = []
    
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let withdrawalOrange = Color(red: 1.0, green: 0.6, blue: 0.2)
    
    private var balance: Double {
        // Use on-chain balance if available, otherwise fall back to gameState
        walletService.onChainBalance > 0 ? walletService.onChainBalance : gameState.balance
    }
    
    var body: some View {
        ZStack {
            Color.menuBackground
                .ignoresSafeArea()
            
            if GeoRestrictionManager.shared.isRestricted {
                geoRestrictedContent
            } else {
                VStack(spacing: 0) {
                    header
                    
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 24) {
                            balanceSection
                            actionButtons
                            exportWalletLink
                            recentActivitySection
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 24)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .onAppear {
            refreshBalance()
            loadRecentTransactions()
        }
        .sheet(isPresented: $showAddFunds) {
            CashInSheet(privyManager: privyManager)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showWithdraw) {
            CashOutSheet(
                balance: balance,
                onSuccess: {
                    showWithdraw = false
                    refreshBalance()
                }
            )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
    
    // MARK: - Geo Restricted
    private var geoRestrictedContent: some View {
        VStack(spacing: 24) {
            HStack {
                Button(action: { HapticManager.shared.buttonPress(); dismiss() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.white.opacity(0.1)))
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            
            Spacer()
            Image(systemName: "globe.americas")
                .font(.system(size: 48))
                .foregroundStyle(LinearGradient(colors: [.orange, .red], startPoint: .topLeading, endPoint: .bottomTrailing))
            Text("Not Available")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("Wallet features are not available in your region.\n\nYou're currently in Demo Mode.")
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
    }
    
    // MARK: - Header
    private var header: some View {
        HStack {
            Button(action: {
                HapticManager.shared.buttonPress()
                dismiss()
            }) {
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
    
    // MARK: - Balance Section
    private var balanceSection: some View {
        VStack(spacing: 8) {
            HStack {
                Text("USDM Balance")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
                
                if walletService.isLoadingBalance {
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
        }
    }
    
    // MARK: - Action Buttons
    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button(action: {
                HapticManager.shared.buttonPress()
                showAddFunds = true
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 18))
                    Text("Cash in")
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
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 18))
                    Text("Cash Out")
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
    
    // MARK: - Export Wallet Link
    private var exportWalletLink: some View {
        Button(action: {
            HapticManager.shared.buttonPress()
            if let addr = privyManager.embeddedWalletAddress {
                UIPasteboard.general.string = addr
            }
            // TODO: Full export flow (keys, etc.) when supported
        }) {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 14, weight: .medium))
                Text("Export Wallet")
                    .font(.system(size: 15, weight: .medium))
            }
            .foregroundColor(.white.opacity(0.8))
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Recent Activity
    private var recentActivitySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("RECENT ACTIVITY")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
            
            if recentTransactions.isEmpty {
                Text("No recent transactions")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                VStack(spacing: 12) {
                    ForEach(recentTransactions) { tx in
                        activityRow(tx)
                    }
                }
            }
        }
    }
    
    private func activityRow(_ tx: LocalWalletTransaction) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(tx.type == .deposit ? profitGreen : withdrawalOrange, lineWidth: 2)
                    .frame(width: 40, height: 40)
                Image(systemName: tx.type == .deposit ? "arrow.down" : "arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(tx.type == .deposit ? profitGreen : withdrawalOrange)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.type == .deposit ? "Cash in" : "Cash Out")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                Text(formatDate(tx.date))
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }
            
            Spacer()
            
            Text((tx.type == .deposit ? "+" : "-") + "$\(String(format: "%.2f", tx.amount))")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(tx.type == .deposit ? profitGreen : withdrawalOrange)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.06))
        )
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
            // Fetch on-chain balance
            if let walletAddress = privyManager.embeddedWalletAddress {
                do {
                    let onChainBalance = try await WalletService.shared.fetchOnChainBalance(walletAddress: walletAddress)
                    await MainActor.run {
                        gameState.balance = onChainBalance
                        isRefreshing = false
                    }
                } catch {
                    print("⚠️ Failed to fetch on-chain balance: \(error)")
                    await MainActor.run { isRefreshing = false }
                }
            } else {
                await MainActor.run { isRefreshing = false }
            }
        }
    }
    
    private func loadRecentTransactions() {
        // Derive transactions from trade history for now
        Task {
            do {
                let history = try await BackendAPIManager.shared.fetchHistory(limit: 10)
                await MainActor.run {
                    // Convert closed trades to wallet transactions
                    recentTransactions = history.trades.map { trade in
                        let pnl = trade.realizedPnl
                        let amount = trade.collateral + pnl
                        return LocalWalletTransaction(
                            type: pnl >= 0 ? .deposit : .withdraw,
                            amount: abs(amount),
                            date: trade.createdAt ?? Date()
                        )
                    }
                }
            } catch {
                // Fall back to placeholder data if API fails
                let cal = Calendar.current
                recentTransactions = [
                    LocalWalletTransaction(type: .deposit, amount: 100, date: cal.date(byAdding: .day, value: -1, to: Date()) ?? Date()),
                    LocalWalletTransaction(type: .withdraw, amount: 50, date: cal.date(byAdding: .day, value: -2, to: Date()) ?? Date()),
                    LocalWalletTransaction(type: .deposit, amount: 200, date: cal.date(byAdding: .day, value: -3, to: Date()) ?? Date())
                ]
            }
        }
    }
}

// MARK: - Cash In Sheet (bottom pop-up)
struct CashInSheet: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    
    @State private var copied = false
    
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    
    private var walletAddress: String {
        privyManager.embeddedWalletAddress ?? "0x..."
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Cash in")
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
                    Text("Send **$USDC** on **MegaETH** to your wallet below.")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.85))
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Your Wallet Address")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.5))
                        
                        Text(walletAddress)
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.white.opacity(0.08))
                            )
                        
                        Button(action: {
                            UIPasteboard.general.string = walletAddress
                            HapticManager.shared.selectionChanged()
                            copied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                    .font(.system(size: 16))
                                Text(copied ? "Copied!" : "Copy Address")
                                    .font(.system(size: 15, weight: .semibold))
                            }
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(profitGreen)
                            .cornerRadius(12)
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 14))
                            Text("How it works")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundColor(profitGreen)
                        
                        Text("When you spin, you sign a tx to transfer USDC from your wallet. Or pre-fund by sending USDC to the address above.")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.7))
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(profitGreen.opacity(0.15))
                    )
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .background(Color.menuBackground)
    }
}

// MARK: - Cash Out Sheet (bottom pop-up)
struct CashOutSheet: View {
    @Environment(\.dismiss) var dismiss
    let balance: Double
    var onSuccess: () -> Void
    
    @State private var amount: String = ""
    @State private var recipientAddress: String = ""
    @State private var isProcessing = false
    @State private var showSuccess = false
    @State private var errorMessage: String?
    @State private var txHash: String?
    @FocusState private var isAmountFocused: Bool
    
    private let profitGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    
    private var parsedAmount: Int { Int(amount) ?? 0 }
    private var canConfirm: Bool {
        parsedAmount >= AppConfig.minDepositAmount &&
        parsedAmount <= AppConfig.maxDepositAmount &&
        Double(parsedAmount) <= balance &&
        !recipientAddress.isEmpty &&
        recipientAddress.hasPrefix("0x") &&
        recipientAddress.count == 42
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Cash Out")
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
            
            if showSuccess {
                successOverlay
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Amount (whole dollars)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.5))
                            
                            HStack {
                                Text("$")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundColor(.white.opacity(0.5))
                                TextField("0", text: $amount)
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundColor(.white)
                                    .keyboardType(.numberPad)
                                    .focused($isAmountFocused)
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.white.opacity(0.08))
                            )
                            
                            HStack {
                                Text("Available: $\(String(format: "%.2f", balance))")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.5))
                                
                                Spacer()
                                
                                Text("Min: $\(AppConfig.minDepositAmount) • Max: $\(AppConfig.maxDepositAmount)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.4))
                            }
                        }
                        
                        HStack(spacing: 8) {
                            ForEach([10, 25, 50, 100], id: \.self) { amt in
                                Button(action: {
                                    HapticManager.shared.selectionChanged()
                                    let maxAllowed = min(amt, Int(balance), AppConfig.maxDepositAmount)
                                    amount = "\(maxAllowed)"
                                }) {
                                    Text("$\(amt)")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.9))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(Color.white.opacity(0.1))
                                        )
                                }
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Send to Address")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.5))
                            
                            TextField("0x...", text: $recipientAddress)
                                .font(.system(size: 14, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.white.opacity(0.08))
                                )
                                .autocapitalization(.none)
                            
                            if !recipientAddress.isEmpty && (!recipientAddress.hasPrefix("0x") || recipientAddress.count != 42) {
                                Text("Please enter a valid Ethereum address")
                                    .font(.system(size: 11))
                                    .foregroundColor(.red.opacity(0.8))
                            }
                        }
                        
                        if let error = errorMessage {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .foregroundColor(.red)
                                Text(error)
                                    .font(.system(size: 13))
                                    .foregroundColor(.red.opacity(0.9))
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.red.opacity(0.15))
                            )
                        }
                        
                        Button(action: processCashOut) {
                            Group {
                                if isProcessing {
                                    HStack(spacing: 8) {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                                        Text("Processing...")
                                            .font(.system(size: 16, weight: .semibold))
                                    }
                                } else {
                                    Text("Confirm Cash Out")
                                        .font(.system(size: 16, weight: .semibold))
                                }
                            }
                            .foregroundColor(canConfirm ? .black : .white.opacity(0.4))
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(canConfirm ? profitGreen : Color.white.opacity(0.1))
                            )
                        }
                        .disabled(!canConfirm || isProcessing)
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
        }
        .background(Color.menuBackground)
    }
    
    private var successOverlay: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundColor(profitGreen)
            Text("Cash Out Successful!")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
            Text("$\(parsedAmount) USDM")
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.7))
            
            if let hash = txHash {
                VStack(spacing: 4) {
                    Text("Transaction")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))
                    Text("\(hash.prefix(10))...\(hash.suffix(8))")
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            
            Button(action: {
                onSuccess()
                dismiss()
            }) {
                Text("Done")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(width: 180, height: 48)
                    .background(profitGreen)
                    .cornerRadius(12)
            }
        }
        .padding(.vertical, 32)
    }
    
    private func processCashOut() {
        isProcessing = true
        errorMessage = nil
        
        Task {
            do {
                let response = try await BackendAPIManager.shared.withdraw(
                    amount: parsedAmount,
                    recipientAddress: recipientAddress
                )
                
                await MainActor.run {
                    isProcessing = false
                    
                    if response.success {
                        txHash = response.txHash
                        HapticManager.shared.tradeComplete()
                        showSuccess = true
                    } else {
                        errorMessage = response.error ?? "Withdrawal failed"
                        HapticManager.shared.positionClosed()
                    }
                }
            } catch {
                await MainActor.run {
                    isProcessing = false
                    errorMessage = error.localizedDescription
                    HapticManager.shared.positionClosed()
                }
            }
        }
    }
}

#Preview {
    WalletView(privyManager: PrivyManager(), gameState: SlotGameState())
}
