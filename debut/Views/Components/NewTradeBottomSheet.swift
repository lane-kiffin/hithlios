import SwiftUI

/// Bottom card for configuring and launching an additional trade while positions stay open.
struct NewTradeBottomSheet: View {
    @ObservedObject var gameState: SlotGameState
    var userId: String?
    @Binding var isPresented: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.78)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            VStack(spacing: 0) {
                Capsule()
                    .fill(Color.white.opacity(0.35))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)
                    .padding(.bottom, 14)

                HStack {
                    Text("New Trade")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: dismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white.opacity(0.6))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

                SlotMachine(gameState: gameState, allowSelectionWhenActive: true)
                    .padding(.bottom, 8)

                BetControls(gameState: gameState, userId: userId, allowWhileActive: true)
                    .padding(.bottom, 8)
            }
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.black)
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color(red: 0.06, green: 0.06, blue: 0.08))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .ignoresSafeArea(edges: .bottom)
            )
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        .onChange(of: gameState.isSpinning) { _, spinning in
            if spinning { dismiss() }
        }
    }

    private func dismiss() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            isPresented = false
        }
        gameState.showingAssetPicker = false
        gameState.showingLeveragePicker = false
    }
}
