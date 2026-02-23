import SwiftUI

enum TransactionType {
    case deposit
    case withdraw
}

struct DepositWithdrawView: View {
    @Environment(\.dismiss) var dismiss
    let transactionType: TransactionType
    @ObservedObject var privyManager: PrivyManager
    
    @State private var amount: String = ""
    @State private var isProcessing = false
    @State private var showSuccess = false
    @FocusState private var isAmountFocused: Bool
    
    private var isDeposit: Bool { transactionType == .deposit }
    
    var body: some View {
        ZStack {
            // Menu background (matches PWA #16161d)
            Color.menuBackground
                .ignoresSafeArea()
            
            // Geo-restricted: show "not available" instead of the form
            if GeoRestrictionManager.shared.isRestricted {
                geoRestrictedContent
            } else {
            
            VStack(spacing: 0) {
                // Header
                header
                
                VStack(spacing: 16) {
                    // Compact icon and title
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.1))
                                .frame(width: 50, height: 50)
                            
                            Image(systemName: isDeposit ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                                .font(.system(size: 24))
                                .foregroundColor(isDeposit ? .green : .orange)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isDeposit ? "Deposit USDC" : "Withdraw USDC")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            
                            Text(isDeposit ? "Add funds to your wallet" : "Send to external wallet")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    
                    // Amount input card (compact)
                    compactAmountCard
                    
                    // Quick amounts
                    quickAmountButtons
                    
                    // Compact info
                    compactInfoRow
                }
                
                Spacer()
                
                // Bottom action button
                actionButton
            }
            
            // Success overlay
            if showSuccess {
                successOverlay
            }
            
            } // end else (not geo-restricted)
        }
    }
    
    // MARK: - Geo Restricted Content
    private var geoRestrictedContent: some View {
        VStack(spacing: 24) {
            // Close button
            HStack {
                Button(action: {
                    HapticManager.shared.buttonPress()
                    dismiss()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(width: 40, height: 40)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(0.1))
                        )
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            
            Spacer()
            
            Image(systemName: "globe.americas")
                .font(.system(size: 48))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.orange, .red],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            Text("Not Available")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text("\(isDeposit ? "Deposits are" : "Withdrawals are") not available in your region.\n\nYou're currently in Demo Mode.")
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
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.1))
                    )
            }
            
            Spacer()
            
            Text(isDeposit ? "Deposit" : "Withdraw")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }
    
    // MARK: - Compact Amount Card
    private var compactAmountCard: some View {
        VStack(spacing: 12) {
            // USDC label
            HStack {
                Image(systemName: "dollarsign.circle.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.green)
                
                Text("USDC")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Spacer()
            }
            
            // Amount input
            HStack {
                Text("$")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                
                TextField("0", text: $amount)
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .keyboardType(.decimalPad)
                    .focused($isAmountFocused)
                    .multilineTextAlignment(.leading)
                    .tint(.white)
            }
            
            // Available balance (for withdraw)
            if !isDeposit {
                HStack {
                    Text("Available:")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    
                    Text("$0.00")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Button(action: {
                        HapticManager.shared.selectionChanged()
                        amount = "0"
                    }) {
                        Text("MAX")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.green)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.green.opacity(0.2)))
                    }
                }
            }
        }
        .padding(16)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.45))
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
                    .opacity(0.25)
            }
        )
        .shadow(color: Color.black.opacity(0.35), radius: 12, x: 0, y: 6)
        .padding(.horizontal, 20)
    }
    
    // MARK: - Quick Amount Buttons
    private var quickAmountButtons: some View {
        HStack(spacing: 12) {
            ForEach(["10", "50", "100", "500"], id: \.self) { value in
                Button(action: {
                    HapticManager.shared.selectionChanged()
                    amount = value
                }) {
                    Text("$\(value)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(amount == value ? .black : .white.opacity(0.7))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(amount == value ? Color.white : Color.white.opacity(0.1))
                        )
                }
            }
        }
        .padding(.horizontal, 20)
    }
    
    // MARK: - Compact Info Row
    private var compactInfoRow: some View {
        HStack(spacing: 16) {
            infoItem(icon: "clock", label: "~30s")
            infoItem(icon: "dollarsign.circle", label: isDeposit ? "Free" : "~$0.01")
        }
        .padding(.horizontal, 20)
    }
    
    private func infoItem(icon: String, label: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.4))
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Action Button
    private var actionButton: some View {
        Button(action: {
            HapticManager.shared.buttonPress()
            processTransaction()
        }) {
            HStack(spacing: 10) {
                if isProcessing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .black))
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: isDeposit ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                }
                
                Text(isProcessing ? "Processing..." : (isDeposit ? "Deposit" : "Withdraw"))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        (amount.isEmpty || Double(amount) == 0) ?
                        Color.white.opacity(0.3) : Color.white
                    )
            )
        }
        .disabled(amount.isEmpty || Double(amount) == 0 || isProcessing)
        .padding(.horizontal, 20)
        .padding(.bottom, 40)
    }
    
    // MARK: - Success Overlay
    private var successOverlay: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.2))
                        .frame(width: 100, height: 100)
                    
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.green)
                }
                
                Text(isDeposit ? "Deposit Successful!" : "Withdrawal Successful!")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Text("$\(amount) USDC")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
                
                Button(action: {
                    HapticManager.shared.buttonPress()
                    dismiss()
                }) {
                    Text("Done")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.black)
                        .frame(width: 200, height: 50)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.white)
                        )
                }
                .padding(.top, 10)
            }
        }
        .transition(.opacity)
    }
    
    // MARK: - Process Transaction
    private func processTransaction() {
        HapticManager.shared.buttonPress()
        isProcessing = true
        
        // Simulate transaction
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            isProcessing = false
            HapticManager.shared.tradeComplete()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                showSuccess = true
            }
        }
    }
}

#Preview {
    DepositWithdrawView(transactionType: .deposit, privyManager: PrivyManager())
}
