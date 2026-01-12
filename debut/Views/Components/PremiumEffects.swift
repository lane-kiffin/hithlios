import SwiftUI

// MARK: - Premium Visual Effects
// Holographic shimmer, chromatic aberration, volumetric shadows, breathing borders, 3D parallax

// MARK: - Holographic Card Shimmer (Device-Reactive)
/// Creates an iridescent, angle-dependent color shift effect like premium trading cards
struct HolographicEffect: ViewModifier {
    @ObservedObject private var motion = MotionManager.shared
    var intensity: CGFloat = 1.0
    var colors: [Color] = [
        Color.cyan.opacity(0.4),
        Color.purple.opacity(0.3),
        Color(red: 1.0, green: 0.6, blue: 0.2).opacity(0.35),
        Color.cyan.opacity(0.4)
    ]
    
    func body(content: Content) -> some View {
        content.overlay(
            ZStack {
                // Primary holographic layer - responds to horizontal tilt
                LinearGradient(
                    colors: colors,
                    startPoint: UnitPoint(
                        x: 0.3 + CGFloat(motion.smoothRoll) * 0.4,
                        y: 0.0 + CGFloat(motion.smoothPitch) * 0.2
                    ),
                    endPoint: UnitPoint(
                        x: 0.7 - CGFloat(motion.smoothRoll) * 0.4,
                        y: 1.0 - CGFloat(motion.smoothPitch) * 0.2
                    )
                )
                .blendMode(.overlay)
                .opacity(intensity * 0.7)
                
                // Secondary shimmer layer - faster response
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.0),
                        Color.white.opacity(0.25),
                        Color.white.opacity(0.0)
                    ],
                    startPoint: UnitPoint(
                        x: 0.0 + CGFloat(motion.smoothRoll) * 0.8,
                        y: 0.3
                    ),
                    endPoint: UnitPoint(
                        x: 0.4 + CGFloat(motion.smoothRoll) * 0.8,
                        y: 0.7
                    )
                )
                .blendMode(.softLight)
                .opacity(intensity * 0.5)
            }
            .allowsHitTesting(false)
        )
    }
}

extension View {
    /// Adds holographic shimmer effect that responds to device tilt
    /// - Parameters:
    ///   - intensity: Effect strength (0-1)
    ///   - colors: Custom gradient colors for the holographic effect
    func holographicShimmer(intensity: CGFloat = 1.0, colors: [Color]? = nil) -> some View {
        modifier(HolographicEffect(
            intensity: intensity,
            colors: colors ?? [
                Color.cyan.opacity(0.4),
                Color.purple.opacity(0.3),
                Color(red: 1.0, green: 0.6, blue: 0.2).opacity(0.35),
                Color.cyan.opacity(0.4)
            ]
        ))
    }
}

// MARK: - Chromatic Aberration Effect
/// RGB split effect for dramatic moments (wins/losses)
struct ChromaticAberrationEffect: ViewModifier {
    let intensity: CGFloat  // 0-1 range, controls split distance
    let isActive: Bool
    
    @State private var animatedIntensity: CGFloat = 0
    
    func body(content: Content) -> some View {
        ZStack {
            // Red channel - shifted left
            content
                .offset(x: -animatedIntensity * 3, y: -animatedIntensity * 0.5)
                .colorMultiply(Color(red: 1, green: 0.3, blue: 0.3))
                .blendMode(.screen)
                .opacity(animatedIntensity > 0.01 ? 0.8 : 0)
            
            // Original content (green-ish center)
            content
            
            // Cyan channel - shifted right
            content
                .offset(x: animatedIntensity * 3, y: animatedIntensity * 0.5)
                .colorMultiply(Color(red: 0.3, green: 0.9, blue: 1.0))
                .blendMode(.screen)
                .opacity(animatedIntensity > 0.01 ? 0.8 : 0)
        }
        .onChange(of: isActive) { _, active in
            if active {
                // Quick in, slow fade out
                withAnimation(.easeOut(duration: 0.1)) {
                    animatedIntensity = intensity
                }
                withAnimation(.easeOut(duration: 0.6).delay(0.1)) {
                    animatedIntensity = 0
                }
            }
        }
        .onChange(of: intensity) { _, newIntensity in
            if isActive {
                animatedIntensity = newIntensity
            }
        }
    }
}

extension View {
    /// Adds chromatic aberration (RGB split) effect
    /// - Parameters:
    ///   - intensity: Split distance (0-1)
    ///   - isActive: Whether the effect should trigger
    func chromaticAberration(intensity: CGFloat = 1.0, isActive: Bool) -> some View {
        modifier(ChromaticAberrationEffect(intensity: intensity, isActive: isActive))
    }
}

// MARK: - Volumetric Contact Shadows (Tilt-Reactive)
/// Shadows that move as if the device is being tilted under a light source
struct VolumetricShadowEffect: ViewModifier {
    @ObservedObject private var motion = MotionManager.shared
    let color: Color
    let radius: CGFloat
    let intensity: CGFloat
    
    func body(content: Content) -> some View {
        content
            // Primary shadow - follows tilt closely
            .shadow(
                color: color.opacity(0.35 * intensity),
                radius: radius * 0.6,
                x: CGFloat(motion.smoothRoll) * 12,
                y: CGFloat(motion.smoothPitch) * 12 + 8
            )
            // Secondary shadow - softer, more diffuse, follows slower
            .shadow(
                color: color.opacity(0.2 * intensity),
                radius: radius,
                x: CGFloat(motion.smoothRoll) * 20,
                y: CGFloat(motion.smoothPitch) * 20 + 12
            )
            // Tertiary ambient shadow - very soft, creates depth
            .shadow(
                color: color.opacity(0.1 * intensity),
                radius: radius * 1.5,
                x: CGFloat(motion.smoothRoll) * 30,
                y: CGFloat(motion.smoothPitch) * 30 + 16
            )
    }
}

extension View {
    /// Adds volumetric shadows that respond to device tilt
    /// - Parameters:
    ///   - color: Shadow color (default: black)
    ///   - radius: Base blur radius
    ///   - intensity: Overall shadow intensity (0-1)
    func volumetricShadow(
        color: Color = .black,
        radius: CGFloat = 20,
        intensity: CGFloat = 1.0
    ) -> some View {
        modifier(VolumetricShadowEffect(color: color, radius: radius, intensity: intensity))
    }
}

// MARK: - Breathing Border Gradient
/// Animated gradient that flows around card edges
struct BreathingBorderEffect: ViewModifier {
    let color: Color
    let lineWidth: CGFloat
    let cornerRadius: CGFloat
    let speed: Double
    
    @State private var rotation: Double = 0
    
    func body(content: Content) -> some View {
        content.overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            color.opacity(0.9),
                            color.opacity(0.2),
                            color.opacity(0.5),
                            color.opacity(0.1),
                            color.opacity(0.9)
                        ]),
                        center: .center,
                        angle: .degrees(rotation)
                    ),
                    lineWidth: lineWidth
                )
                .onAppear {
                    withAnimation(.linear(duration: speed).repeatForever(autoreverses: false)) {
                        rotation = 360
                    }
                }
        )
    }
}

extension View {
    /// Adds animated breathing border gradient
    /// - Parameters:
    ///   - color: Primary gradient color
    ///   - lineWidth: Border thickness
    ///   - cornerRadius: Border corner radius
    ///   - speed: Rotation duration in seconds (lower = faster)
    func breathingBorder(
        color: Color,
        lineWidth: CGFloat = 2,
        cornerRadius: CGFloat = 24,
        speed: Double = 3.0
    ) -> some View {
        modifier(BreathingBorderEffect(
            color: color,
            lineWidth: lineWidth,
            cornerRadius: cornerRadius,
            speed: speed
        ))
    }
}

// MARK: - 3D Parallax Card Effect
/// Cards that rotate in 3D space based on device tilt
struct Card3DParallaxEffect: ViewModifier {
    @ObservedObject private var motion = MotionManager.shared
    let maxRotation: Double  // Maximum rotation in degrees
    let perspective: CGFloat
    
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(motion.smoothRoll * maxRotation),
                axis: (x: 0, y: 1, z: 0),
                perspective: perspective
            )
            .rotation3DEffect(
                .degrees(-motion.smoothPitch * maxRotation),
                axis: (x: 1, y: 0, z: 0),
                perspective: perspective
            )
    }
}

extension View {
    /// Adds 3D parallax rotation based on device tilt
    /// - Parameters:
    ///   - maxRotation: Maximum rotation angle in degrees (5-15 recommended)
    ///   - perspective: Perspective depth (0.3-0.8 typical)
    func card3DParallax(maxRotation: Double = 8, perspective: CGFloat = 0.5) -> some View {
        modifier(Card3DParallaxEffect(maxRotation: maxRotation, perspective: perspective))
    }
}

// MARK: - Elastic Overshoot Animation
/// Satisfying overshoot/settle animation for slot locks
struct ElasticOvershootEffect: ViewModifier {
    @Binding var trigger: Bool
    let overshootAmount: CGFloat  // How much to overshoot (0.1 = 10%)
    let bounces: Int
    
    @State private var scale: CGFloat = 1.0
    @State private var rotation: Double = 0
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .rotationEffect(.degrees(rotation))
            .onChange(of: trigger) { _, triggered in
                if triggered {
                    performElasticAnimation()
                }
            }
    }
    
    private func performElasticAnimation() {
        let totalDuration = 0.4
        let bounceDecay: CGFloat = 0.6  // Each bounce is 60% of previous
        
        var currentOvershoot = overshootAmount
        var currentDelay: Double = 0
        
        for i in 0..<bounces {
            let bounceDuration = totalDuration / Double(bounces * 2)
            let isExpand = i % 2 == 0
            
            DispatchQueue.main.asyncAfter(deadline: .now() + currentDelay) {
                withAnimation(.easeOut(duration: bounceDuration)) {
                    if isExpand {
                        scale = 1.0 + currentOvershoot
                        rotation = Double(currentOvershoot) * 3
                    } else {
                        scale = 1.0 - currentOvershoot * 0.3
                        rotation = -Double(currentOvershoot) * 2
                    }
                }
            }
            
            currentDelay += bounceDuration
            if !isExpand {
                currentOvershoot *= bounceDecay
            }
        }
        
        // Final settle
        DispatchQueue.main.asyncAfter(deadline: .now() + currentDelay) {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.7)) {
                scale = 1.0
                rotation = 0
            }
            
            // Reset trigger
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                trigger = false
            }
        }
    }
}

extension View {
    /// Adds elastic overshoot animation when triggered
    /// - Parameters:
    ///   - trigger: Binding that triggers the animation when set to true
    ///   - overshootAmount: How much to overshoot (0.1-0.2 recommended)
    ///   - bounces: Number of bounce oscillations
    func elasticOvershoot(
        trigger: Binding<Bool>,
        overshootAmount: CGFloat = 0.15,
        bounces: Int = 4
    ) -> some View {
        modifier(ElasticOvershootEffect(
            trigger: trigger,
            overshootAmount: overshootAmount,
            bounces: bounces
        ))
    }
}

// MARK: - Particle Trail Effect
/// Trailing particles that dissipate behind moving elements
struct ParticleTrailView: View {
    let position: CGPoint
    let color: Color
    let isActive: Bool
    
    @State private var particles: [TrailParticle] = []
    @State private var particleId = 0
    
    var body: some View {
        ZStack {
            ForEach(particles) { particle in
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [color, color.opacity(0)],
                            center: .center,
                            startRadius: 0,
                            endRadius: particle.size
                        )
                    )
                    .frame(width: particle.size * 2, height: particle.size * 2)
                    .position(x: particle.x, y: particle.y)
                    .opacity(particle.opacity)
                    .blur(radius: particle.size * 0.2)
            }
        }
        .onChange(of: position) { oldPos, newPos in
            guard isActive else { return }
            spawnParticle(at: oldPos, velocity: CGSize(
                width: (newPos.x - oldPos.x) * -0.3,
                height: (newPos.y - oldPos.y) * -0.3
            ))
        }
    }
    
    private func spawnParticle(at pos: CGPoint, velocity: CGSize) {
        particleId += 1
        let id = particleId
        
        let particle = TrailParticle(
            id: id,
            x: pos.x + CGFloat.random(in: -3...3),
            y: pos.y + CGFloat.random(in: -3...3),
            size: CGFloat.random(in: 4...8),
            opacity: 0.8,
            velocityX: velocity.width + CGFloat.random(in: -1...1),
            velocityY: velocity.height + CGFloat.random(in: -1...1)
        )
        
        particles.append(particle)
        
        // Animate particle
        animateParticle(id: id)
        
        // Limit particle count
        if particles.count > 15 {
            particles.removeFirst()
        }
    }
    
    private func animateParticle(id: Int) {
        // Fade out and drift
        withAnimation(.easeOut(duration: 0.6)) {
            if let index = particles.firstIndex(where: { $0.id == id }) {
                particles[index].opacity = 0
                particles[index].size *= 1.5
            }
        }
        
        // Remove after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            particles.removeAll { $0.id == id }
        }
    }
}

struct TrailParticle: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var opacity: Double
    var velocityX: CGFloat
    var velocityY: CGFloat
}

// MARK: - Native iOS Spring Animations
/// Apple's native spring timing parameters for authentic iOS feel
extension Animation {
    /// Matches iOS system small element spring (buttons, icons)
    static let systemSpringSmall = Animation.spring(
        response: 0.35,
        dampingFraction: 0.86,
        blendDuration: 0.25
    )
    
    /// Matches iOS system medium element spring (cards, modals)
    static let systemSpringMedium = Animation.spring(
        response: 0.55,
        dampingFraction: 0.825,
        blendDuration: 0.4
    )
    
    /// Matches iOS system large element spring (full-screen transitions)
    static let systemSpringLarge = Animation.spring(
        response: 0.7,
        dampingFraction: 0.78,
        blendDuration: 0.5
    )
    
    /// Bouncy spring like iOS keyboard appearance
    static let bouncyKeyboard = Animation.interpolatingSpring(
        mass: 3,
        stiffness: 1000,
        damping: 500,
        initialVelocity: 0
    )
    
    /// Snappy spring for quick UI responses
    static let snappy = Animation.spring(
        response: 0.25,
        dampingFraction: 0.9,
        blendDuration: 0.15
    )
    
    /// Heavy spring for dramatic reveals
    static let dramaticReveal = Animation.interpolatingSpring(
        mass: 1.5,
        stiffness: 200,
        damping: 18,
        initialVelocity: 0
    )
    
    /// Slot machine lock animation - quick with overshoot
    static let slotLock = Animation.interpolatingSpring(
        mass: 0.8,
        stiffness: 400,
        damping: 15,
        initialVelocity: 0
    )
}

// MARK: - Preview
#Preview("Premium Effects") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack(spacing: 30) {
            // Holographic Card
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(red: 0.1, green: 0.1, blue: 0.15))
                .frame(width: 200, height: 120)
                .holographicShimmer()
                .overlay(
                    Text("Holographic")
                        .foregroundColor(.white)
                        .font(.headline)
                )
            
            // 3D Parallax Card
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(red: 0.15, green: 0.1, blue: 0.2))
                .frame(width: 200, height: 120)
                .card3DParallax(maxRotation: 10)
                .volumetricShadow(radius: 15)
                .overlay(
                    Text("3D Parallax")
                        .foregroundColor(.white)
                        .font(.headline)
                )
            
            // Breathing Border
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.black.opacity(0.5))
                .frame(width: 200, height: 120)
                .breathingBorder(
                    color: Color(red: 0.2, green: 0.95, blue: 0.5),
                    cornerRadius: 20,
                    speed: 2.0
                )
                .overlay(
                    Text("Breathing Border")
                        .foregroundColor(.white)
                        .font(.headline)
                )
        }
    }
}

