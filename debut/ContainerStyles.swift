import SwiftUI

// MARK: - Premium Container Styles
// Shadow-based containers that avoid the "vibe coded" border look

struct PremiumContainer<Content: View>: View {
    let cornerRadius: CGFloat
    let shadowIntensity: ShadowIntensity
    let content: Content
    
    enum ShadowIntensity {
        case subtle, medium, elevated
        
        var outerShadow: (color: Color, radius: CGFloat, y: CGFloat) {
            switch self {
            case .subtle: return (Color.black.opacity(0.25), 12, 4)
            case .medium: return (Color.black.opacity(0.35), 16, 6)
            case .elevated: return (Color.black.opacity(0.45), 24, 10)
            }
        }
        
        var innerGlow: CGFloat {
            switch self {
            case .subtle: return 0.03
            case .medium: return 0.05
            case .elevated: return 0.07
            }
        }
    }
    
    init(
        cornerRadius: CGFloat = 20,
        shadowIntensity: ShadowIntensity = .medium,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.shadowIntensity = shadowIntensity
        self.content = content()
    }
    
    var body: some View {
        content
            .background(
                ZStack {
                    // Base dark fill
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color.black.opacity(0.4))
                    
                    // Frosted glass layer
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.ultraThinMaterial)
                        .opacity(0.3)
                    
                    // Inner highlight (top edge light catch)
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(shadowIntensity.innerGlow), location: 0),
                                    .init(color: Color.clear, location: 0.3)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
            // Multi-layered shadows for depth
            .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1) // Tight shadow
            .shadow(color: shadowIntensity.outerShadow.color, radius: shadowIntensity.outerShadow.radius, x: 0, y: shadowIntensity.outerShadow.y) // Soft diffuse shadow
    }
}

// MARK: - Glow Container (for interactive/highlighted elements)
struct GlowContainer<Content: View>: View {
    let cornerRadius: CGFloat
    let glowColor: Color
    let glowIntensity: CGFloat
    let content: Content
    
    init(
        cornerRadius: CGFloat = 16,
        glowColor: Color = .white,
        glowIntensity: CGFloat = 0.5,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.glowColor = glowColor
        self.glowIntensity = glowIntensity
        self.content = content()
    }
    
    var body: some View {
        content
            .background(
                ZStack {
                    // Ambient glow
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(glowColor)
                        .blur(radius: 20)
                        .opacity(glowIntensity * 0.4)
                        .scaleEffect(1.05)
                    
                    // Base container
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color.black.opacity(0.5))
                    
                    // Glass effect
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.ultraThinMaterial)
                        .opacity(0.35)
                    
                    // Inner edge glow
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            RadialGradient(
                                colors: [
                                    glowColor.opacity(glowIntensity * 0.08),
                                    Color.clear
                                ],
                                center: .top,
                                startRadius: 0,
                                endRadius: 150
                            )
                        )
                }
            )
            .shadow(color: glowColor.opacity(glowIntensity * 0.3), radius: 16, x: 0, y: 4)
            .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
    }
}

// MARK: - Card Container (for info cards)
struct CardContainer<Content: View>: View {
    let cornerRadius: CGFloat
    let content: Content
    
    init(
        cornerRadius: CGFloat = 20,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }
    
    var body: some View {
        content
            .background(
                ZStack {
                    // Base
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color(white: 0.08))
                    
                    // Subtle noise texture
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.ultraThinMaterial)
                        .opacity(0.25)
                    
                    // Top edge highlight
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(0.06), location: 0),
                                    .init(color: Color.clear, location: 0.15)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
            .shadow(color: Color.black.opacity(0.4), radius: 20, x: 0, y: 8)
            .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Inset Container (pressed/input fields)
struct InsetContainer<Content: View>: View {
    let cornerRadius: CGFloat
    let content: Content
    
    init(
        cornerRadius: CGFloat = 12,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }
    
    var body: some View {
        content
            .background(
                ZStack {
                    // Inset shadow effect
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color.black.opacity(0.5))
                    
                    // Inner shadow simulation
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.black.opacity(0.3), location: 0),
                                    .init(color: Color.clear, location: 0.3),
                                    .init(color: Color.clear, location: 0.7),
                                    .init(color: Color.white.opacity(0.03), location: 1)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
    }
}

// MARK: - Button Container (for action buttons)
struct ButtonContainer: ViewModifier {
    let isPressed: Bool
    let accentColor: Color
    let cornerRadius: CGFloat
    
    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    // Button fill
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(accentColor)
                    
                    // Top highlight
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(isPressed ? 0 : 0.2), location: 0),
                                    .init(color: Color.clear, location: 0.5)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
            .shadow(color: accentColor.opacity(isPressed ? 0.2 : 0.4), radius: isPressed ? 8 : 16, x: 0, y: isPressed ? 2 : 6)
            .shadow(color: Color.black.opacity(0.3), radius: 4, x: 0, y: 2)
            .scaleEffect(isPressed ? 0.98 : 1.0)
    }
}

// MARK: - View Extensions
extension View {
    func premiumCard(cornerRadius: CGFloat = 20, intensity: PremiumContainer<Self>.ShadowIntensity = .medium) -> some View {
        PremiumContainer(cornerRadius: cornerRadius, shadowIntensity: intensity) {
            self
        }
    }
    
    func glowCard(cornerRadius: CGFloat = 16, color: Color = .white, intensity: CGFloat = 0.5) -> some View {
        GlowContainer(cornerRadius: cornerRadius, glowColor: color, glowIntensity: intensity) {
            self
        }
    }
    
    func insetCard(cornerRadius: CGFloat = 12) -> some View {
        InsetContainer(cornerRadius: cornerRadius) {
            self
        }
    }
    
    func actionButton(isPressed: Bool = false, color: Color, cornerRadius: CGFloat = 14) -> some View {
        self.modifier(ButtonContainer(isPressed: isPressed, accentColor: color, cornerRadius: cornerRadius))
    }
}
