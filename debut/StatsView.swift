import SwiftUI

struct StatsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var backend = BackendAPIManager.shared
    
    var body: some View {
        ZStack {
            ProfileBackground()
            
            VStack(spacing: 0) {
                header
                    .padding(.top, 10)
                
                Spacer()
                
                // Stats content
                VStack(spacing: 20) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.blue.opacity(0.6))
                    
                    Text("Your Stats")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    // Account NAV
                    VStack(spacing: 8) {
                        Text("Account Value")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.6))
                        
                        Text("$\(String(format: "%.2f", backend.accountNav))")
                            .font(.system(size: 36, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                    .padding(.top, 16)
                    
                    // Current Leverage
                    HStack(spacing: 32) {
                        VStack(spacing: 4) {
                            Text("\(String(format: "%.0f", backend.currentLeverage * 10))x")  // Display 10x real
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Leverage")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        
                        VStack(spacing: 4) {
                            Text("\(backend.positions.count)")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("Positions")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(32)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color.black.opacity(0.3))
                        .background(
                            RoundedRectangle(cornerRadius: 24)
                                .fill(.ultraThinMaterial)
                                .opacity(0.2)
                        )
                )
                .padding(.horizontal, 32)
                
                Spacer()
            }
        }
        .onAppear {
            // Refresh stats
            Task {
                _ = try? await backend.fetchPositions()
            }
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
            
            Text("Stats")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 20)
    }
}

#Preview {
    StatsView()
}
