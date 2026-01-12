import SwiftUI
import CoreMotion
import Combine

// MARK: - Motion Manager
// Provides device motion data for parallax effects and gravity-based animations
class MotionManager: ObservableObject {
    static let shared = MotionManager()
    
    private let motionManager = CMMotionManager()
    private var timer: Timer?
    
    // Published values for SwiftUI binding
    @Published var pitch: Double = 0  // Forward/backward tilt (-1 to 1)
    @Published var roll: Double = 0   // Left/right tilt (-1 to 1)
    @Published var yaw: Double = 0    // Rotation around vertical axis
    
    // Gravity vector for physics (normalized)
    @Published var gravityX: Double = 0
    @Published var gravityY: Double = 1  // Default gravity pointing down
    
    // Smoothed values for parallax (less jittery)
    @Published var smoothPitch: Double = 0
    @Published var smoothRoll: Double = 0
    
    // Parallax offsets (ready to use)
    @Published var parallaxOffset: CGSize = .zero
    
    private var isRunning = false
    private let smoothingFactor: Double = 0.15  // Lower = smoother, slower response
    
    private init() {}
    
    // MARK: - Start Motion Updates
    func start() {
        guard !isRunning else { return }
        guard motionManager.isDeviceMotionAvailable else {
            print("⚠️ Device motion not available")
            return
        }
        
        isRunning = true
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0  // 60fps
        
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self = self, let motion = motion else { return }
            
            // Raw attitude values
            let rawPitch = motion.attitude.pitch
            let rawRoll = motion.attitude.roll
            
            // Clamp and normalize to -1 to 1 range (±45° = full range)
            self.pitch = max(-1, min(1, rawPitch / (.pi / 4)))
            self.roll = max(-1, min(1, rawRoll / (.pi / 4)))
            self.yaw = motion.attitude.yaw
            
            // Gravity vector (for physics)
            self.gravityX = motion.gravity.x
            self.gravityY = -motion.gravity.y  // Flip Y for screen coordinates
            
            // Smooth values using exponential moving average
            self.smoothPitch += (self.pitch - self.smoothPitch) * self.smoothingFactor
            self.smoothRoll += (self.roll - self.smoothRoll) * self.smoothingFactor
            
            // Calculate parallax offset (configurable multiplier)
            let maxOffset: CGFloat = 15  // Maximum pixel offset
            self.parallaxOffset = CGSize(
                width: CGFloat(self.smoothRoll) * maxOffset,
                height: CGFloat(self.smoothPitch) * maxOffset
            )
        }
    }
    
    // MARK: - Stop Motion Updates
    func stop() {
        guard isRunning else { return }
        isRunning = false
        motionManager.stopDeviceMotionUpdates()
    }
    
    // MARK: - Parallax Offset for Layer
    // Returns offset scaled by depth (0 = no movement, 1 = full movement)
    func parallaxOffset(depth: CGFloat) -> CGSize {
        CGSize(
            width: parallaxOffset.width * depth,
            height: parallaxOffset.height * depth
        )
    }
    
    // MARK: - Gravity-Affected Velocity
    // Returns velocity adjustment for particles based on device tilt
    func gravityVelocity(strength: CGFloat = 1.0) -> CGSize {
        CGSize(
            width: CGFloat(gravityX) * strength,
            height: CGFloat(gravityY) * strength
        )
    }
}

// MARK: - Parallax View Modifier
struct ParallaxEffect: ViewModifier {
    @ObservedObject private var motion = MotionManager.shared
    let depth: CGFloat  // 0 to 1, how much this layer moves
    let maxOffset: CGFloat
    
    init(depth: CGFloat = 0.5, maxOffset: CGFloat = 10) {
        self.depth = depth
        self.maxOffset = maxOffset
    }
    
    func body(content: Content) -> some View {
        content
            .offset(
                x: CGFloat(motion.smoothRoll) * maxOffset * depth,
                y: CGFloat(motion.smoothPitch) * maxOffset * depth
            )
    }
}

extension View {
    /// Adds parallax effect based on device tilt
    /// - Parameters:
    ///   - depth: How much this layer moves (0 = none, 1 = full). Background should be ~0.3, foreground ~0
    ///   - maxOffset: Maximum pixel offset at full tilt
    func parallax(depth: CGFloat = 0.5, maxOffset: CGFloat = 10) -> some View {
        modifier(ParallaxEffect(depth: depth, maxOffset: maxOffset))
    }
}

// MARK: - Screen Shake Modifier
struct ScreenShake: ViewModifier {
    @Binding var trigger: Bool
    let intensity: CGFloat
    let duration: Double
    
    @State private var offset: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .onChange(of: trigger) { _, newValue in
                if newValue {
                    performShake()
                }
            }
    }
    
    private func performShake() {
        let shakeCount = 4
        let shakeDuration = duration / Double(shakeCount * 2)
        
        // Shake sequence: right, left, right, left, center
        for i in 0..<(shakeCount * 2) {
            DispatchQueue.main.asyncAfter(deadline: .now() + shakeDuration * Double(i)) {
                withAnimation(.linear(duration: shakeDuration)) {
                    if i == (shakeCount * 2) - 1 {
                        offset = 0
                    } else {
                        let direction: CGFloat = i % 2 == 0 ? 1 : -1
                        let decay = 1.0 - (CGFloat(i) / CGFloat(shakeCount * 2))
                        offset = intensity * direction * decay
                    }
                }
            }
        }
        
        // Reset trigger after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.05) {
            trigger = false
        }
    }
}

extension View {
    /// Adds screen shake effect when trigger becomes true
    /// - Parameters:
    ///   - trigger: Binding that triggers the shake when set to true
    ///   - intensity: Maximum shake offset in points (2-5 for subtle, 10+ for dramatic)
    ///   - duration: Total duration of shake sequence
    func screenShake(trigger: Binding<Bool>, intensity: CGFloat = 4, duration: Double = 0.3) -> some View {
        modifier(ScreenShake(trigger: trigger, intensity: intensity, duration: duration))
    }
}

// MARK: - Ink Press Effect
struct InkPressEffect: ViewModifier {
    let isPressed: Bool
    let color: Color
    @State private var rippleScale: CGFloat = 0
    @State private var rippleOpacity: Double = 0.3
    
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { geo in
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [color.opacity(rippleOpacity), color.opacity(0)],
                                center: .center,
                                startRadius: 0,
                                endRadius: max(geo.size.width, geo.size.height)
                            )
                        )
                        .scaleEffect(rippleScale)
                        .opacity(rippleOpacity)
                }
                .allowsHitTesting(false)
            )
            .clipShape(RoundedRectangle(cornerRadius: 100))  // Clip to button shape
            .onChange(of: isPressed) { _, pressed in
                if pressed {
                    // Start ripple
                    rippleScale = 0.3
                    rippleOpacity = 0.25
                    withAnimation(.easeOut(duration: 0.4)) {
                        rippleScale = 2.5
                        rippleOpacity = 0
                    }
                }
            }
    }
}

extension View {
    /// Adds ink press ripple effect
    func inkPress(isPressed: Bool, color: Color = .white) -> some View {
        modifier(InkPressEffect(isPressed: isPressed, color: color))
    }
}

// MARK: - Staggered Appearance Modifier
struct StaggeredAppearance: ViewModifier {
    let index: Int
    let baseDelay: Double
    let animation: Animation
    
    @State private var isVisible = false
    
    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 20)
            .scaleEffect(isVisible ? 1 : 0.95)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + baseDelay * Double(index)) {
                    withAnimation(animation) {
                        isVisible = true
                    }
                }
            }
    }
}

extension View {
    /// Staggers appearance of elements in a list
    /// - Parameters:
    ///   - index: Position in the sequence (0, 1, 2...)
    ///   - baseDelay: Delay between each element
    ///   - animation: Animation to use
    func staggeredAppearance(
        index: Int,
        baseDelay: Double = 0.05,
        animation: Animation = .spring(response: 0.4, dampingFraction: 0.8)
    ) -> some View {
        modifier(StaggeredAppearance(index: index, baseDelay: baseDelay, animation: animation))
    }
}

// MARK: - Flash Effect (for chart price spikes)
struct FlashOverlay: View {
    let isFlashing: Bool
    let isPositive: Bool
    let duration: Double
    
    @State private var opacity: Double = 0
    @State private var offset: CGFloat = -100
    
    private var flashColor: Color {
        isPositive ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    var body: some View {
        GeometryReader { geo in
            // Horizontal light streak
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.clear,
                            flashColor.opacity(0.4),
                            Color.white.opacity(0.6),
                            flashColor.opacity(0.4),
                            Color.clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: 80, height: geo.size.height)
                .blur(radius: 20)
                .offset(x: isPositive ? offset : geo.size.width - offset - 80)
                .opacity(opacity)
        }
        .allowsHitTesting(false)
        .onChange(of: isFlashing) { _, flashing in
            if flashing {
                triggerFlash()
            }
        }
    }
    
    private func triggerFlash() {
        offset = -100
        opacity = 1
        
        withAnimation(.easeOut(duration: duration)) {
            offset = UIScreen.main.bounds.width + 100
            opacity = 0
        }
    }
}

// MARK: - Morphing Symbol
struct MorphingSymbol: View {
    let fromSymbol: String
    let toSymbol: String
    let isTransitioned: Bool
    let color: Color
    let size: CGFloat
    
    var body: some View {
        Image(systemName: isTransitioned ? toSymbol : fromSymbol)
            .font(.system(size: size, weight: .bold))
            .foregroundColor(color)
            .contentTransition(.symbolEffect(.replace))
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: isTransitioned)
    }
}

// MARK: - Unfold Animation Modifier
struct UnfoldAnimation: ViewModifier {
    @Binding var isUnfolded: Bool
    let duration: Double
    
    @State private var rotation: Double = -90
    @State private var opacity: Double = 0
    @State private var scaleY: CGFloat = 0.1
    
    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .scaleEffect(y: scaleY, anchor: .top)
            .rotation3DEffect(
                .degrees(rotation),
                axis: (x: 1, y: 0, z: 0),
                anchor: .top,
                perspective: 0.5
            )
            .onChange(of: isUnfolded) { _, unfold in
                if unfold {
                    performUnfold()
                } else {
                    performFold()
                }
            }
            .onAppear {
                if isUnfolded {
                    rotation = 0
                    opacity = 1
                    scaleY = 1
                }
            }
    }
    
    private func performUnfold() {
        withAnimation(.spring(response: duration, dampingFraction: 0.7)) {
            rotation = 0
            opacity = 1
            scaleY = 1
        }
    }
    
    private func performFold() {
        withAnimation(.spring(response: duration * 0.7, dampingFraction: 0.8)) {
            rotation = -90
            opacity = 0
            scaleY = 0.1
        }
    }
}

extension View {
    /// Adds paper unfold animation
    func unfoldAnimation(isUnfolded: Binding<Bool>, duration: Double = 0.5) -> some View {
        modifier(UnfoldAnimation(isUnfolded: isUnfolded, duration: duration))
    }
}

// MARK: - Native iOS Spring Animation Presets
/// Apple's native spring timing parameters for authentic iOS feel
extension Animation {
    /// Matches iOS system small element spring (buttons, icons)
    static let iosSpringSmall = Animation.spring(
        response: 0.35,
        dampingFraction: 0.86,
        blendDuration: 0.25
    )
    
    /// Matches iOS system medium element spring (cards, modals)
    static let iosSpringMedium = Animation.spring(
        response: 0.55,
        dampingFraction: 0.825,
        blendDuration: 0.4
    )
    
    /// Matches iOS system large element spring (full-screen transitions)
    static let iosSpringLarge = Animation.spring(
        response: 0.7,
        dampingFraction: 0.78,
        blendDuration: 0.5
    )
    
    /// Bouncy spring like iOS keyboard appearance
    static let iosKeyboardBounce = Animation.interpolatingSpring(
        mass: 3,
        stiffness: 1000,
        damping: 500,
        initialVelocity: 0
    )
    
    /// Ultra-snappy for quick micro-interactions
    static let iosSnappy = Animation.spring(
        response: 0.25,
        dampingFraction: 0.9,
        blendDuration: 0.15
    )
    
    /// Heavy, dramatic reveal spring
    static let iosDramaticReveal = Animation.interpolatingSpring(
        mass: 1.5,
        stiffness: 200,
        damping: 18,
        initialVelocity: 0
    )
    
    /// Slot machine lock - quick with satisfying overshoot
    static let iosSlotLock = Animation.interpolatingSpring(
        mass: 0.8,
        stiffness: 400,
        damping: 15,
        initialVelocity: 0
    )
    
    /// Gentle float for ambient elements
    static let iosGentleFloat = Animation.spring(
        response: 1.2,
        dampingFraction: 0.65,
        blendDuration: 0.6
    )
    
    /// Sharp pop for notifications/toasts
    static let iosSharpPop = Animation.spring(
        response: 0.3,
        dampingFraction: 0.6,
        blendDuration: 0.2
    )
}

// MARK: - Rubber Band Overscroll
struct RubberBandScrollView<Content: View>: View {
    let axes: Axis.Set
    let showsIndicators: Bool
    let onOverscrollTop: (() -> Void)?
    let onOverscrollBottom: (() -> Void)?
    let content: () -> Content
    
    @State private var overscrollOffset: CGFloat = 0
    @State private var isOverscrolling = false
    private let triggerThreshold: CGFloat = 80
    
    init(
        _ axes: Axis.Set = .vertical,
        showsIndicators: Bool = false,
        onOverscrollTop: (() -> Void)? = nil,
        onOverscrollBottom: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.axes = axes
        self.showsIndicators = showsIndicators
        self.onOverscrollTop = onOverscrollTop
        self.onOverscrollBottom = onOverscrollBottom
        self.content = content
    }
    
    var body: some View {
        ScrollView(axes, showsIndicators: showsIndicators) {
            content()
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: ScrollOffsetPreferenceKey.self,
                            value: geo.frame(in: .named("scrollView")).minY
                        )
                    }
                )
        }
        .coordinateSpace(name: "scrollView")
        .onPreferenceChange(ScrollOffsetPreferenceKey.self) { offset in
            handleOverscroll(offset: offset)
        }
    }
    
    private func handleOverscroll(offset: CGFloat) {
        // Top overscroll (pulling down)
        if offset > triggerThreshold && !isOverscrolling {
            isOverscrolling = true
            HapticManager.shared.selectionChanged()
            onOverscrollTop?()
            
            // Reset after delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                isOverscrolling = false
            }
        }
    }
}

struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

