import SwiftUI

struct TradeRecapView: View {
    let trade: SlotGameState.MysteryTrade
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let onShare: () -> Void
    let onSpinAgain: () -> Void
    
    @State private var showPNL = false
    @State private var showPrices = false
    @State private var showDuration = false
    @State private var showActivity = false
    @State private var showButtons = false
    
    // Total PNL = final unrealized + all realized from sells
    private var totalPNL: Double { finalPNL + realizedPNL }
    private var isProfitable: Bool { totalPNL >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    private var tradeDuration: TimeInterval {
        closeTime.timeIntervalSince(trade.timestamp)
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // PNL Result Card (Total = Realized + Unrealized)
            if showPNL {
                pnlCard
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.8).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
            
            // Entry / Close Prices
            if showPrices {
                pricesCard
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.8).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
            
            // Trade Duration
            if showDuration {
                durationCard
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.8).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
            
            // Trade Activity (Buys/Sells)
            if showActivity {
                activityCard
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.8).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
            
            // Action Buttons
            if showButtons {
                actionButtons
                    .transition(.asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
        }
        .padding(.horizontal, 16)
        .onAppear {
            animateIn()
        }
    }
    
    // MARK: - Staggered Animation
    private func animateIn() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.1)) {
            showPNL = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.3)) {
            showPrices = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.5)) {
            showDuration = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.7)) {
            showActivity = true
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.9)) {
            showButtons = true
        }
    }
    
    // MARK: - PNL Card (Total Realized PNL - all realized at close)
    private var pnlCard: some View {
        VStack(spacing: 8) {
            // "REALIZED P&L" label - it's all realized now
            Text("REALIZED P&L")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1)
                .foregroundColor(.white.opacity(0.5))
            
            HStack(spacing: 0) {
                Text(isProfitable ? "+" : "-")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(accentColor)
                Text("$")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(String(format: "%.2f", abs(totalPNL)))
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            
            HStack(spacing: 4) {
                Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 11, weight: .bold))
                Text(String(format: "%.1f%%", abs((totalPNL / totalBuyAmount) * 100)))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .foregroundColor(accentColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(glassBackground(color: accentColor))
    }
    
    // MARK: - Prices Card
    private var pricesCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("ENTRY")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text(formatPrice(entryPrice))
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(.white)
            }
            
            Spacer()
            
            Image(systemName: "arrow.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white.opacity(0.3))
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("CLOSE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                Text(formatPrice(closePrice))
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundColor(accentColor)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Duration Card
    private var durationCard: some View {
        HStack {
            Image(systemName: "clock")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
            
            Text("DURATION")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
            
            Spacer()
            
            Text(formatDuration(tradeDuration))
                .font(.system(size: 16, weight: .black, design: .monospaced))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Activity Card (Buys/Sells)
    private var activityCard: some View {
        HStack(spacing: 0) {
            // Buys
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
                    Text("BUYS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                }
                
                Text("\(totalBuys)")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text("$\(String(format: "%.0f", totalBuyAmount))")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.8))
            }
            .frame(maxWidth: .infinity)
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1, height: 50)
            
            // Sells
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                    Text("SELLS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white.opacity(0.5))
                }
                
                Text("\(totalSells)")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text("$\(String(format: "%.0f", totalSellAmount))")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.8))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(glassBackgroundSubtle)
    }
    
    // MARK: - Action Buttons (shadow-based)
    private var actionButtons: some View {
        HStack(spacing: 12) {
            // Share Button
            Button(action: onShare) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Share")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.12))
                        
                        // Top highlight
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(0.08), location: 0),
                                        .init(color: Color.clear, location: 0.5)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                )
                .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            
            // Spin Again Button (always green)
            Button(action: onSpinAgain) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Spin Again")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                        
                        // Top shine
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(0.25), location: 0),
                                        .init(color: Color.clear, location: 0.5)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                )
                .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 12, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
            }
        }
        .padding(.top, 4)
    }
    
    // MARK: - Backgrounds (shadow-based, no borders)
    private func glassBackground(color: Color) -> some View {
        ZStack {
            // Ambient color glow
            RoundedRectangle(cornerRadius: 16)
                .fill(color)
                .blur(radius: 24)
                .opacity(0.25)
                .scaleEffect(1.05)
            
            // Base dark fill
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.5))
            
            // Frosted glass layer
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.3)
            
            // Inner color glow
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    RadialGradient(
                        colors: [
                            color.opacity(0.12),
                            Color.clear
                        ],
                        center: .top,
                        startRadius: 0,
                        endRadius: 120
                    )
                )
        }
        .shadow(color: color.opacity(0.3), radius: 20, x: 0, y: 6)
        .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
    }
    
    private var glassBackgroundSubtle: some View {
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
    
    // MARK: - Formatters
    private func formatPrice(_ price: Double) -> String {
        if price < 0.0001 {
            return String(format: "$%.8f", price)
        } else if price < 0.01 {
            return String(format: "$%.6f", price)
        } else if price < 1 {
            return String(format: "$%.4f", price)
        } else {
            return String(format: "$%.2f", price)
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        let tenths = Int((duration.truncatingRemainder(dividingBy: 1)) * 10)
        if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%d.%ds", seconds, tenths)
        }
    }
}
