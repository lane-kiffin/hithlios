import SwiftUI

// MARK: - Premium Background
/// Reusable gradient background used throughout the app
struct PremiumBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                
                Image("gradient-1972")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                
                // Stronger darkening for better component visibility
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.5),
                        Color.black.opacity(0.25),
                        Color.black.opacity(0.4)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                
                // Center vignette for focus
                RadialGradient(
                    gradient: Gradient(colors: [
                        Color.black.opacity(0.15),
                        Color.black.opacity(0.4)
                    ]),
                    center: .center,
                    startRadius: geo.size.height * 0.2,
                    endRadius: geo.size.height * 0.7
                )
            }
        }
        .ignoresSafeArea()
    }
}

#Preview("Premium Background") {
    PremiumBackground()
}

