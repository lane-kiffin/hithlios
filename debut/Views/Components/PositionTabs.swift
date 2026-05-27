import SwiftUI

/// Horizontal scrolling tabs showing all open positions
struct PositionTabs: View {
    let positions: [OpenPosition]
    let selectedPositionId: UUID?
    var onSelect: ((OpenPosition) -> Void)?
    var onNewTrade: (() -> Void)?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                NewTradeButton(action: onNewTrade)

                ForEach(positions) { position in
                    PositionPill(
                        position: position,
                        isSelected: position.id == selectedPositionId,
                        onTap: { onSelect?(position) }
                    )
                    .id(position.id)
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .frame(height: 48)
    }
}

/// "+ New Trade" button
struct NewTradeButton: View {
    var action: (() -> Void)?

    var body: some View {
        Button(action: { action?() }) {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                Text("New Trade")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }
            .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5), lineWidth: 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.1))
                    )
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

/// Individual position pill/tab
struct PositionPill: View {
    let position: OpenPosition
    let isSelected: Bool
    var onTap: (() -> Void)?

    private var isProfitable: Bool { position.pnl >= 0 }

    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }

    private var pnlText: String {
        let prefix = isProfitable ? "+" : ""
        return "\(prefix)$\(String(format: "%.2f", position.pnl))"
    }

    var body: some View {
        Button(action: { onTap?() }) {
            HStack(spacing: 8) {
                Text("\(position.asset) \(position.direction.prefix(1)). \(position.leverage)")
                    .font(.system(size: 12, weight: isSelected ? .bold : .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(isSelected ? 1.0 : 0.7))
                    .lineLimit(1)

                Text(pnlText)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(accentColor)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? Color.white.opacity(0.15) : Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(
                                isSelected ? accentColor.opacity(0.5) : Color.white.opacity(0.1),
                                lineWidth: isSelected ? 1.5 : 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

/// Bottom action buttons (Double, 50%, Close) for the selected position
struct PositionActionButtons: View {
    let position: OpenPosition
    let isClosing: Bool
    var onDouble: (() -> Void)?
    var onSellHalf: (() -> Void)?
    var onClose: (() -> Void)?
    var onShare: (() -> Void)?

    @State private var doublePressed = false
    @State private var halfPressed = false
    @State private var closePressed = false

    private var isProfitable: Bool { position.pnl >= 0 }

    private var accentColor: Color {
        isProfitable ? Color(red: 0.14, green: 0.58, blue: 0.34) : Color(red: 0.82, green: 0.28, blue: 0.30)
    }

    private var closeLabelColor: Color {
        isProfitable ? Color(red: 0.12, green: 0.48, blue: 0.28) : Color(red: 0.75, green: 0.24, blue: 0.28)
    }

    private let doubleGreen = Color(red: 0.18, green: 0.92, blue: 0.48)
    private let halfRed = Color(red: 0.82, green: 0.38, blue: 0.38)

    private var closeAmountText: String {
        isProfitable
            ? "+$\(String(format: "%.2f", position.pnl))"
            : "-$\(String(format: "%.2f", abs(position.pnl)))"
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(action: { onDouble?() }) {
                    HStack(spacing: 8) {
                        Image("green-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 22, height: 22)
                        Text("Double")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.black.opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(RoundedRectangle(cornerRadius: 14).fill(doubleGreen))
                }
                .buttonStyle(.plain)
                .scaleEffect(doublePressed ? 0.96 : 1.0)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in withAnimation(.spring(response: 0.1)) { doublePressed = true } }
                        .onEnded { _ in withAnimation(.spring(response: 0.2)) { doublePressed = false } }
                )

                Button(action: { onSellHalf?() }) {
                    HStack(spacing: 8) {
                        Image("red-hit-button")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 22, height: 22)
                        Text("50%")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(RoundedRectangle(cornerRadius: 14).fill(halfRed))
                }
                .buttonStyle(.plain)
                .scaleEffect(halfPressed ? 0.96 : 1.0)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in withAnimation(.spring(response: 0.1)) { halfPressed = true } }
                        .onEnded { _ in withAnimation(.spring(response: 0.2)) { halfPressed = false } }
                )
            }

            HStack(spacing: 0) {
                Button(action: { onClose?() }) {
                    HStack(spacing: 8) {
                        if isClosing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: accentColor))
                                .scaleEffect(0.85)
                            Text("CLOSING...")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(accentColor.opacity(0.7))
                        } else {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(closeLabelColor)
                            Text("CLOSE")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(closeLabelColor)
                            Text(closeAmountText)
                                .font(.system(size: 16, weight: .black, design: .rounded))
                                .foregroundColor(accentColor)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                }
                .disabled(isClosing)

                Rectangle()
                    .fill(Color.black.opacity(0.08))
                    .frame(width: 1, height: 28)

                Button(action: { onShare?() }) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(.black.opacity(0.35))
                        .frame(width: 54, height: 54)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(red: 0.94, green: 0.94, blue: 0.93))
            )
            .scaleEffect(closePressed ? 0.98 : 1.0)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in withAnimation(.spring(response: 0.1)) { closePressed = true } }
                    .onEnded { _ in withAnimation(.spring(response: 0.2)) { closePressed = false } }
            )
        }
        .padding(.horizontal, 16)
    }
}

/// Bottom info row showing Balance, Position, Realized
struct PositionInfoRow: View {
    let balance: Double
    let totalPositionSize: Double
    let totalRealizedPNL: Double

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Balance")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.45))
                Text("$\(String(format: "%.2f", balance))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1, height: 28)

            VStack(spacing: 2) {
                Text("Position")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.45))
                Text("$\(String(format: "%.2f", totalPositionSize))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))
            }
            .frame(maxWidth: .infinity)

            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1, height: 28)

            VStack(alignment: .trailing, spacing: 2) {
                Text("Realized")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.45))
                let color: Color = totalRealizedPNL >= 0
                    ? Color(red: 0.2, green: 0.95, blue: 0.5)
                    : Color(red: 1.0, green: 0.35, blue: 0.35)
                Text("\(totalRealizedPNL >= 0 ? "+" : "")$\(String(format: "%.2f", totalRealizedPNL))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(color.opacity(0.8))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()

        VStack(spacing: 20) {
            Spacer()

            PositionInfoRow(
                balance: 97.39,
                totalPositionSize: 50.80,
                totalRealizedPNL: 0
            )

            PositionTabs(
                positions: [],
                selectedPositionId: nil
            )

            Spacer()
        }
    }
}
