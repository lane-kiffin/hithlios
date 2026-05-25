import SwiftUI

// MARK: - Glass Background Modifier
extension View {
    func glassBackground(cornerRadius: CGFloat = 14) -> some View {
        self.background(
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.black.opacity(0.4))
                
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)
                    .opacity(0.3)
                
                // Top highlight
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

// MARK: - Glass Button (Double Down / Sell 50%)
struct GlassButton: View {
    let icon: String
    let label: String
    let accentColor: Color
    let isEnabled: Bool
    let isLoading: Bool
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: accentColor))
                        .scaleEffect(0.8)
                } else {
                    Image(icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 20)
                }
                
                Text(label)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(isEnabled ? accentColor : .white.opacity(0.3))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .glassBackground(cornerRadius: 14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                    .stroke(
                        isEnabled ? accentColor.opacity(0.5) : Color.clear,
                        lineWidth: 1.5
                    )
            )
            .shadow(color: isEnabled ? accentColor.opacity(0.2) : .clear, radius: 8, y: 2)
            .scaleEffect(isPressed ? 0.96 : 1.0)
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.5)
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.12, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}

// MARK: - Glass Icon Button (Share)
struct GlassIconButton: View {
    let systemIcon: String
    let isEnabled: Bool
    var height: CGFloat = 60
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            Image(systemName: systemIcon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 60, height: height)
                .glassBackground(cornerRadius: 18)
                .scaleEffect(isPressed ? 0.96 : 1.0)
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.5)
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.12, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}

// MARK: - Glass Close Button
struct GlassCloseButton: View {
    let pnl: Double
    let isProfitable: Bool
    let accentColor: Color
    let isClosing: Bool
    let glowPulse: CGFloat
    let action: () -> Void
    
    @ObservedObject private var settings = SettingsManager.shared
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            ZStack {
                // Glass background
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color.black.opacity(0.4))
                
                RoundedRectangle(cornerRadius: 18)
                    .fill(.ultraThinMaterial)
                    .opacity(0.3)
                
                // Top highlight
                RoundedRectangle(cornerRadius: 18)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.15), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                
                // Accent border with glow
                RoundedRectangle(cornerRadius: 18)
                    .stroke(accentColor, lineWidth: 2)
                    .shadow(color: accentColor.opacity(glowPulse * 0.5), radius: 8)
                
                // Content
                HStack(spacing: 10) {
                    if isClosing {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: accentColor))
                            .scaleEffect(0.9)
                        Text("CLOSING...")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                    } else {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(accentColor)
                        
                        Text("CLOSE")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.8))
                        
                        // P&L - Hidden in Holy Fuck Mode
                        if !settings.holyFuckModeEnabled {
                            Text("\(isProfitable ? "+" : "")$\(String(format: "%.2f", pnl))")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundColor(accentColor)
                                .shadow(color: accentColor.opacity(0.4), radius: 6)
                                .contentTransition(.numericText())
                        }
                    }
                }
            }
            .frame(height: 60)
            .frame(maxWidth: .infinity)
            .shadow(color: accentColor.opacity(0.25), radius: 12, y: 4)
            .scaleEffect(isPressed ? 0.97 : 1.0)
                }
                .disabled(isClosing)
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.12, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}


// MARK: - Bounce Button Style (Satisfying Press Animation)
