import SwiftUI

// MARK: - Confetti Particle Model
struct ConfettiParticle: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var color: Color
    var opacity: Double
    var velocityX: CGFloat
    var velocityY: CGFloat
}

struct LoginView: View {
    @EnvironmentObject var privyManager: PrivyManager
    @State private var emailInput = ""
    @State private var codeInput = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var codeSent = false
    @State private var logoScale: CGFloat = 0.9
    @State private var contentOpacity: CGFloat = 0
    @State private var showConfetti: Bool = false
    @State private var confettiParticles: [ConfettiParticle] = []
    @State private var showEmailForm = false

    /// Callback when authentication completes successfully
    /// PrivyManager is the source of truth for userId and walletAddress
    var onAuthenticated: (() -> Void)?

    var body: some View {
        ZStack {
            // Clean background - pause shader during transitions
            LoginBackground(shouldAnimate: !showEmailForm)

            VStack(spacing: 0) {
                Spacer()

                // Logo centered, positioned slightly above center
                Image("logo2")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: AdaptiveLayout.prominentScaled(100))
                    .scaleEffect(logoScale)
                    .opacity(contentOpacity)

                Spacer()

                // Bottom section with tagline above buttons
                VStack(spacing: AdaptiveLayout.sectionSpacing) {
                    // Tagline - small, elegant, just above CTAs
                    if !showEmailForm {
                        Text("one hit can change your life")
                            .font(.system(size: AdaptiveLayout.sectionTitleSize + 1, weight: .medium))
                            .foregroundColor(.white.opacity(0.9))
                            .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
                            .padding(.bottom, AdaptiveLayout.fineScaled(8))
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    }

                    // Auth buttons - use ZStack for smoother transitions
                    ZStack {
                        if !showEmailForm {
                            authMethodSelection
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        } else {
                            authForm
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                    .animation(.easeInOut(duration: 0.2), value: showEmailForm)

                    // Terms text
                    if !showEmailForm {
                        VStack(spacing: 2) {
                            Text("By signing up, you agree to our")
                                .font(.system(size: AdaptiveLayout.captionTextSize + 1, weight: .regular))
                                .foregroundColor(.white.opacity(0.5))
                            HStack(spacing: AdaptiveLayout.fineScaled(4)) {
                                Text("Terms of Service")
                                    .font(.system(size: AdaptiveLayout.captionTextSize + 1, weight: .medium))
                                    .foregroundColor(.white.opacity(0.7))
                                Text("and")
                                    .font(.system(size: AdaptiveLayout.captionTextSize + 1, weight: .regular))
                                    .foregroundColor(.white.opacity(0.5))
                                Text("Privacy Policy.")
                                    .font(.system(size: AdaptiveLayout.captionTextSize + 1, weight: .medium))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                        .multilineTextAlignment(.center)
                        .padding(.top, AdaptiveLayout.fineScaled(4))
                    }
                }
                .frame(maxWidth: AdaptiveLayout.maxContentWidth)
                .padding(.horizontal, AdaptiveLayout.scaled(50))
                .padding(.bottom, AdaptiveLayout.scaled(50))
                .opacity(contentOpacity)
            }
            
            // Confetti overlay
            if showConfetti {
                confettiView
            }
        }
        .onChange(of: privyManager.isAuthenticated) { oldValue, newValue in
            if newValue {
                isLoading = false
                // PrivyManager is the source of truth - just notify completion
                onAuthenticated?()
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) {
                logoScale = 1.0
            }
            withAnimation(.easeOut(duration: 0.4).delay(0.1)) {
                contentOpacity = 1.0
            }
        }
    }
    
    private var authMethodSelection: some View {
        VStack(spacing: AdaptiveLayout.standardSpacing + 2) {
            // Twitter/X OAuth button (white style - stands out)
            SignInButton(
                iconType: .twitter,
                title: "Sign in with X",
                style: .light
            ) {
                loginWithTwitter()
            }
            
            // Email button (dark style)
            SignInButton(
                icon: "envelope.fill",
                title: "Sign in with Email",
                style: .dark
            ) {
                // Simple, fast transition
                showEmailForm = true
            }
        }
    }
    
    private var authForm: some View {
        VStack(spacing: 14) {
            if !codeSent {
                LiquidTextField(
                    placeholder: "Enter your email",
                    text: $emailInput,
                    keyboardType: .emailAddress
                )

                LiquidPrimaryButton(
                    title: isLoading ? "Sending..." : "Send Code",
                    isLoading: isLoading,
                    isDisabled: emailInput.isEmpty,
                    action: sendCode
                )
            } else {
                VStack(spacing: 4) {
                    Text("Code sent to")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text(emailInput)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }

                LiquidTextField(placeholder: "Enter code", text: $codeInput, keyboardType: .numberPad)

                LiquidPrimaryButton(
                    title: isLoading ? "Signing in..." : "Continue",
                    isLoading: isLoading,
                    isDisabled: codeInput.isEmpty,
                    action: loginWithCode
                )

                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        codeSent = false
                        codeInput = ""
                        errorMessage = nil
                    }
                }) {
                    Text("Change email")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    showEmailForm = false
                    emailInput = ""
                    codeInput = ""
                    codeSent = false
                    errorMessage = nil
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 10, weight: .bold))
                    Text("Back")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                }
                .foregroundColor(.white.opacity(0.5))
            }

            if let error = errorMessage {
                Text(error)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.4, blue: 0.4))
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }
        }
    }

    private func sendCode() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.sendEmailCode(to: emailInput) { success, error in
            Task { @MainActor in
                isLoading = false
                if success {
                    withAnimation { codeSent = true }
                } else {
                    withAnimation { errorMessage = error ?? "Failed to send code." }
                }
            }
        }
    }

    private func loginWithGoogle() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.loginWithGoogle { success, error in
            Task { @MainActor in
                isLoading = false
                if success {
                    // Trigger confetti celebration
                    HapticManager.shared.tradeComplete()
                    spawnConfetti()
                } else {
                    withAnimation { errorMessage = error ?? "Failed to sign in with Google." }
                }
            }
        }
    }
    
    private func loginWithTwitter() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.loginWithTwitter { success, error in
            Task { @MainActor in
                isLoading = false
                if success {
                    // Trigger confetti celebration
                    HapticManager.shared.tradeComplete()
                    spawnConfetti()
                } else {
                    withAnimation { errorMessage = error ?? "Failed to sign in with X." }
                }
            }
        }
    }
    
    private func loginWithApple() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.loginWithApple { success, error in
            Task { @MainActor in
                isLoading = false
                if success {
                    // Trigger confetti celebration
                    HapticManager.shared.tradeComplete()
                    spawnConfetti()
                } else {
                    withAnimation { errorMessage = error ?? "Failed to sign in with Apple." }
                }
            }
        }
    }
    
    private func loginWithCode() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.loginWithEmailCode(codeInput, sentTo: emailInput) { success, error in
            Task { @MainActor in
                isLoading = false
                if success {
                    // Trigger confetti celebration
                    HapticManager.shared.tradeComplete()
                    spawnConfetti()
                } else {
                    withAnimation { errorMessage = error ?? "Failed to sign in." }
                }
            }
        }
    }
    
    // MARK: - Confetti View
    private var confettiView: some View {
        GeometryReader { geo in
            ForEach(confettiParticles) { particle in
                Circle()
                    .fill(particle.color)
                    .frame(width: particle.size, height: particle.size)
                    .position(x: particle.x, y: particle.y)
                    .opacity(particle.opacity)
                    .blur(radius: particle.size > 6 ? 0 : 0.5)
            }
        }
        .allowsHitTesting(false)
    }
    
    // MARK: - Confetti Spawning
    private func spawnConfetti() {
        showConfetti = true
        confettiParticles.removeAll()
        
        let colors: [Color] = [
            Color(red: 1.0, green: 0.85, blue: 0.3), // Gold
            Color(red: 0.2, green: 0.95, blue: 0.5), // Green
            Color(red: 1.0, green: 0.4, blue: 0.4),  // Red
            Color(red: 0.4, green: 0.8, blue: 1.0),  // Blue
            Color.white
        ]
        
        // Get screen center for confetti spawn point
        let screenWidth = UIScreen.main.bounds.width
        let screenHeight = UIScreen.main.bounds.height
        let centerX = screenWidth / 2
        let centerY = screenHeight / 2
        
        // Create initial particles at center
        for i in 0..<30 {
            let particle = ConfettiParticle(
                id: i,
                x: centerX + CGFloat.random(in: -30...30),
                y: centerY + CGFloat.random(in: -30...30),
                size: CGFloat.random(in: 5...12),
                color: colors.randomElement() ?? .white,
                opacity: 1.0,
                velocityX: CGFloat.random(in: -10...10),
                velocityY: CGFloat.random(in: (-15)...(-5))
            )
            confettiParticles.append(particle)
        }
        
        // Animate particles outward
        animateConfetti()
    }
    
    // MARK: - Confetti Animation Loop
    private func animateConfetti() {
        // Run animation for ~2 seconds at 45fps (plenty smooth, saves CPU)
        var frameCount = 0
        let maxFrames = 90 // ~2s at 45fps
        
        Timer.scheduledTimer(withTimeInterval: 1/45, repeats: true) { timer in
            frameCount += 1
            
            if frameCount >= maxFrames || confettiParticles.isEmpty {
                timer.invalidate()
                showConfetti = false
                confettiParticles.removeAll()
                return
            }
            
            for i in 0..<confettiParticles.count {
                // Apply physics (adjusted for 45fps)
                confettiParticles[i].x += confettiParticles[i].velocityX
                confettiParticles[i].y += confettiParticles[i].velocityY
                confettiParticles[i].velocityY += 0.4 // Gravity (stronger at 45fps)
                confettiParticles[i].velocityX *= 0.97 // Air resistance
                confettiParticles[i].opacity -= 0.016 // Fade out (faster at 45fps)
            }
        }
    }
}

// MARK: - Login Background with Animated Gradient
struct LoginBackground: View {
    @State private var startTime = Date.now
    var shouldAnimate: Bool = true

    var body: some View {
        GeometryReader { geo in
            if shouldAnimate {
                TimelineView(.animation(minimumInterval: 1/60)) { timeline in
                    let elapsedTime = timeline.date.timeIntervalSince(startTime)
                    backgroundContent(geo: geo, elapsedTime: elapsedTime)
                }
            } else {
                // Static background during transitions - no shader, no TimelineView
                backgroundContent(geo: geo, elapsedTime: 0)
            }
        }
        .ignoresSafeArea(.all)
    }
    
    @ViewBuilder
    private func backgroundContent(geo: GeometryProxy, elapsedTime: TimeInterval) -> some View {
        // Extra padding to prevent black corners from showing during warping
        let extraPadding: CGFloat = 120
        let width = geo.size.width + extraPadding * 2
        let height = geo.size.height + extraPadding * 2

        // Image-based approach: uses actual gradient image for accurate colors
        Image("LoginGradient")
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: width, height: height)
            .distortionEffect(
                ShaderLibrary.warpDistortion(
                    .float2(width, height),
                    .float(Float(elapsedTime))
                ),
                maxSampleOffset: CGSize(width: 100, height: 100)
            )
            .offset(x: -extraPadding, y: -extraPadding)
    }
}

// MARK: - Sign In Button (Apple/Google Style)
struct SignInButton: View {
    enum Style {
        case light, dark
    }
    
    enum IconType {
        case system(String)
        case apple
        case twitter
        case google
    }
    
    let iconType: IconType
    let title: String
    let style: Style
    let action: () -> Void
    
    @State private var isPressed = false
    
    // Convenience init for system icons
    init(icon: String, title: String, style: Style, action: @escaping () -> Void) {
        self.iconType = .system(icon)
        self.title = title
        self.style = style
        self.action = action
    }
    
    // Init for special icons like Twitter/X
    init(iconType: IconType, title: String, style: Style, action: @escaping () -> Void) {
        self.iconType = iconType
        self.title = title
        self.style = style
        self.action = action
    }
    
    private var backgroundColor: Color {
        style == .light ? .white : Color(red: 0.11, green: 0.11, blue: 0.12)
    }
    
    private var textColor: Color {
        style == .light ? .black : .white
    }
    
    var body: some View {
        Button(action: {
            HapticManager.shared.buttonPress()
            action()
        }) {
            HStack(spacing: 0) {
                // Fixed-width icon area for alignment
                iconView
                    .frame(width: AdaptiveLayout.scaled(56))
                
                // Left-aligned text
                Text(title)
                    .font(.system(size: AdaptiveLayout.headerTitleSize, weight: .semibold))
                    .foregroundColor(textColor)
                
                Spacer()
            }
            .padding(.horizontal, AdaptiveLayout.sectionSpacing)
            .frame(maxWidth: .infinity)
            .frame(height: AdaptiveLayout.scaled(54))
            .background(
                RoundedRectangle(cornerRadius: AdaptiveLayout.buttonCornerRadius)
                    .fill(backgroundColor)
            )
            .scaleEffect(isPressed ? 0.97 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        HapticManager.shared.selectionChanged()
                    }
                    withAnimation(.easeOut(duration: 0.08)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                        isPressed = false
                    }
                }
        )
    }
    
    @ViewBuilder
    private var iconView: some View {
        // Fixed width container for consistent alignment across buttons
        Group {
            switch iconType {
            case .system(let name):
                if !name.isEmpty {
                    Image(systemName: name)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(textColor)
                } else {
                    Color.clear
                }
            case .apple:
                Image(systemName: "apple.logo")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(textColor)
            case .twitter:
                XIcon(color: textColor)
            case .google:
                GoogleIcon(color: textColor)
            }
        }
        .frame(width: 24, height: 24)
    }
}

// MARK: - X (Twitter) Icon
struct XIcon: View {
    var color: Color = .white
    
    var body: some View {
        // X logo - stylized letter X
        Text("𝕏")
            .font(.system(size: 22, weight: .bold))
            .foregroundColor(color)
            .frame(width: 24, height: 24)
    }
}

// MARK: - Google Icon
struct GoogleIcon: View {
    var color: Color = .white
    
    var body: some View {
        // Google "G" logo - stylized letter G
        Text("G")
            .font(.system(size: 20, weight: .bold, design: .rounded))
            .foregroundColor(color)
            .frame(width: 24, height: 24)
    }
}

// MARK: - Liquid Text Field
struct LiquidTextField: View {
    let placeholder: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default
    
    var body: some View {
        TextField(placeholder, text: $text)
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundColor(.white)
            .keyboardType(keyboardType)
            .autocapitalization(.none)
            .disableAutocorrection(true)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                ZStack {
                    // Inset-style background
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(0.5))
                    
                    // Inner shadow simulation
                    RoundedRectangle(cornerRadius: 14)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.black.opacity(0.2), location: 0),
                                    .init(color: Color.clear, location: 0.3),
                                    .init(color: Color.white.opacity(0.02), location: 1)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
            .tint(.white)
    }
}

// MARK: - Liquid Primary Button
struct LiquidPrimaryButton: View {
    let title: String
    var isLoading: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            guard !isLoading && !isDisabled else { return }
            action()
        }) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.7)
                }
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(isDisabled ? .white.opacity(0.3) : .white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(isDisabled ? Color.black.opacity(0.3) : Color.white.opacity(0.15))
                    
                    RoundedRectangle(cornerRadius: 14)
                        .fill(.regularMaterial)
                        .opacity(isDisabled ? 0.08 : 0.2)
                    
                    // Top highlight
                    if !isDisabled {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(0.15), location: 0),
                                        .init(color: Color.clear, location: 0.4)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                }
            )
            .shadow(color: Color.white.opacity(isDisabled ? 0 : 0.1), radius: 12, x: 0, y: 2)
            .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
            .scaleEffect(isPressed ? 0.98 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isDisabled || isLoading)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isDisabled && !isLoading else { return }
                    withAnimation(.easeOut(duration: 0.08)) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { isPressed = false }
                }
        )
    }
}

#Preview {
    LoginView()
}
