#if !WIDGET_EXTENSION
import SwiftUI
import Foundation

struct HistoryView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var privyManager: PrivyManager
    @State private var trades: [TradeRecapRecord] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    private let accentGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let accentRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    
    var body: some View {
        ZStack {
            // Background
            ProfileBackground()
            
            VStack(spacing: 0) {
                // Header
                header
                
                if isLoading {
                    // Skeleton loading state
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(0..<10, id: \.self) { _ in
                                SkeletonTradeCard()
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 40)
                    }
                } else if let error = errorMessage {
                    Spacer()
                    errorView(message: error)
                    Spacer()
                } else if trades.isEmpty {
                    Spacer()
                    emptyView
                    Spacer()
                } else {
                    // Trade list
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(trades) { trade in
                                TradeRecapCard(trade: trade) {
                                    // Replay disabled for now
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .onAppear {
            fetchTradeHistory()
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
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.1))
                    )
            }
            
            Spacer()
            
            Text("HISTORY")
                .font(.system(size: 18, weight: .black, design: .rounded))
                .tracking(2)
                .foregroundColor(.white)
            
            Spacer()
            
            // Spacer for balance
            Color.clear
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 20)
    }
    
    // MARK: - Fetch Trade History
    private func fetchTradeHistory() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                // Fetch history from backend API
                let historyResponse = try await BackendAPIManager.shared.fetchHistory(limit: 100, offset: 0)
                
                // Convert backend HistoryTrade to TradeRecapRecord
                let convertedTrades = historyResponse.trades.map { historyTrade -> TradeRecapRecord in
                    TradeRecapRecord(
                        id: historyTrade.positionId,
                        userId: historyTrade.userId,
                        asset: historyTrade.asset,
                        direction: historyTrade.direction,
                        leverage: Int(historyTrade.leverage),
                        entryPrice: historyTrade.entryPrice,
                        closePrice: historyTrade.closePrice,
                        betAmount: historyTrade.betAmount,
                        totalPnl: historyTrade.totalPnl,
                        finalPnl: historyTrade.totalPnl, // Backend doesn't separate final/realized
                        realizedPnl: historyTrade.totalPnl,
                        tradeDuration: historyTrade.tradeDuration,
                        totalBuys: 1, // Backend doesn't track this
                        totalBuyAmount: historyTrade.betAmount,
                        totalSells: 0, // Backend doesn't track this
                        totalSellAmount: 0.0,
                        tickHistory: nil, // Backend doesn't store tick history
                        chartMarkers: nil, // Backend doesn't store chart markers
                        createdAt: historyTrade.createdAt
                    )
                }
                
                await MainActor.run {
                    self.trades = convertedTrades.sorted { 
                        ($0.createdAt ?? Date.distantPast) > ($1.createdAt ?? Date.distantPast) 
                    }
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                    print("❌ Failed to fetch trade history: \(error.localizedDescription)")
                }
            }
        }
    }
    
    // MARK: - Error View
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48, weight: .light))
                .foregroundColor(.white.opacity(0.5))
            
            Text("Error")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text(message)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Button(action: {
                fetchTradeHistory()
            }) {
                Text("Retry")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.black)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 12)
                    .background(accentGreen)
                    .cornerRadius(12)
            }
        }
    }
    
    // MARK: - Empty View
    private var emptyView: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 48, weight: .light))
                .foregroundColor(.white.opacity(0.5))
            
            Text("No Trades Yet")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Text("Your completed trades will appear here")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
    }
}

// MARK: - Trade Recap Card
struct TradeRecapCard: View {
    let trade: TradeRecapRecord
    let onReplay: () -> Void
    
    private var isProfitable: Bool {
        trade.totalPnl >= 0
    }
    
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private var pnlPercent: Double {
        guard trade.betAmount > 0 else { return 0 }
        return (trade.totalPnl / trade.betAmount) * 100
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Left side: Trade recap info
            VStack(alignment: .leading, spacing: 8) {
                // Asset and direction
                HStack(spacing: 8) {
                    Text(trade.asset)
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text(trade.direction.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.6))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.15))
                        )
                    
                    Text("\(trade.leverage)x")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.15))
                        )
                }
                
                // PNL
                HStack(spacing: 4) {
                    Text(isProfitable ? "+" : "-")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(accentColor)
                    Text("$")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text(String(format: "%.2f", abs(trade.totalPnl)))
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text(String(format: "(%.1f%%)", abs(pnlPercent)))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(accentColor)
                }
                
                // Duration and date
                HStack(spacing: 8) {
                    // Duration
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.5))
                        Text(formatDuration(trade.tradeDuration))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    
                    // Date
                    Text(formatDate(trade.createdAt ?? Date()))
                        .font(.system(size: 11, weight: .regular, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            
            Spacer()
            
            // Right side: Replay button (disabled/greyed out)
            Button(action: {
                // Replay disabled for now - do nothing
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("Replay")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .foregroundColor(.white.opacity(0.3))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.1))
                .cornerRadius(10)
            }
            .disabled(true)
        }
        .padding(16)
        .background(glassBackground)
    }
    
    private var glassBackground: some View {
        ZStack {
            // Base dark fill
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.4))
            
            // Frosted glass layer
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.2)
            
            // Inner top highlight
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.04), location: 0),
                            .init(color: Color.clear, location: 0.3)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 6)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatDuration(_ duration: Double) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        }
        return "\(seconds)s"
    }
}

// MARK: - Skeleton Trade Card
struct SkeletonTradeCard: View {
    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                SkeletonTextLine(width: 120, height: 16)
                SkeletonTextLine(width: 100, height: 18)
                SkeletonTextLine(width: 80, height: 11)
            }
            
            Spacer()
            
            SkeletonView()
                .frame(width: 80, height: 36)
                .cornerRadius(10)
        }
        .padding(16)
        .background(glassBackground)
    }
    
    private var glassBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.4))
            
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.2)
        }
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 6)
    }
}
#endif

