import SwiftUI

// MARK: - Premium Background
/// Reusable gradient background used throughout the app
struct PremiumBackground: View {
    
    /// Determines which background image to use based on device and orientation
    private var backgroundImageName: String {
        // Use landscape gradient on iPad (always wider screen)
        // or on iPhone in landscape orientation
        if DeviceIdiom.isIPad {
            return "gradient-1972-landscape"
        }
        // iPhone uses portrait gradient
        return "gradient-1972"
    }
    
    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            
            ZStack {
                Color.black
                
                // Use landscape image on iPad, portrait on iPhone
                Image(DeviceIdiom.isIPad ? "gradient-1972-landscape" : "gradient-1972")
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

