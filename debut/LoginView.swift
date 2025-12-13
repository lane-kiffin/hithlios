import SwiftUI

struct LoginView: View {
    @EnvironmentObject var privyManager: PrivyManager
    @State private var selectedMethod: AuthMethod? = nil
    @State private var emailInput = ""
    @State private var codeInput = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var codeSent = false
    @State private var logoScale: CGFloat = 0.9
    @State private var contentOpacity: CGFloat = 0

    enum AuthMethod { case email, google }

    var onAuthenticated: ((String?, String?) -> Void)?

    var body: some View {
        ZStack {
            // Clean background
            LoginBackground()

            VStack(spacing: 0) {
                Spacer()
                
                // Header
                VStack(spacing: 20) {
                    Image("logo1")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 44)
                        .scaleEffect(logoScale)

                    VStack(spacing: 6) {
                        Text("Welcome")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        
                        Text("Sign in to start trading")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                .padding(.bottom, 36)
                .opacity(contentOpacity)

                // Auth buttons (no container)
                VStack(spacing: 0) {
                    if selectedMethod == nil {
                        authMethodSelection
                    } else {
                        authForm
                    }
                }
                .padding(.horizontal, 32)
                .opacity(contentOpacity)
                
                Spacer()
                Spacer()
            }
        }
        .onChange(of: privyManager.isAuthenticated) { oldValue, newValue in
            if newValue {
                isLoading = false
                onAuthenticated?(privyManager.userId, privyManager.embeddedWalletAddress)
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
        VStack(spacing: 12) {
            // Google button (white/light style)
            SignInButton(
                iconType: .google,
                title: "Sign up with Google",
                style: .light
            ) {
                loginWithGoogle()
            }
            
            // Email button (dark style)
            SignInButton(
                icon: "envelope.fill",
                title: "Sign up with Email",
                style: .dark
            ) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedMethod = .email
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
                if !success {
                    withAnimation { errorMessage = error ?? "Failed to sign in with Google." }
                }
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
                    selectedMethod = nil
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

    private func loginWithCode() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.loginWithEmailCode(codeInput, sentTo: emailInput) { success, error in
            Task { @MainActor in
                isLoading = false
                if !success {
                    withAnimation { errorMessage = error ?? "Failed to sign in." }
                }
            }
        }
    }
}

// MARK: - Login Background
struct LoginBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                
                Image("gradient-1972")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                
                LinearGradient(
                    colors: [Color.black.opacity(0.4), Color.clear, Color.black.opacity(0.5)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Sign In Button (Apple/Google Style)
struct SignInButton: View {
    enum Style {
        case light, dark
    }
    
    enum IconType {
        case system(String)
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
    
    // Init for special icons like Google
    init(iconType: IconType, title: String, style: Style, action: @escaping () -> Void) {
        self.iconType = iconType
        self.title = title
        self.style = style
        self.action = action
    }
    
    private var backgroundColor: Color {
        style == .light ? .white : Color(white: 0.12)
    }
    
    private var textColor: Color {
        style == .light ? .black : .white
    }
    
    var body: some View {
        Button(action: {
            HapticManager.shared.buttonPress()
            action()
        }) {
            HStack(spacing: 12) {
                iconView
                
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(textColor)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(style == .light ? Color.black.opacity(0.08) : Color.white.opacity(0.1), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .opacity(isPressed ? 0.9 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        HapticManager.shared.selectionChanged()
                    }
                    withAnimation(.easeOut(duration: 0.1)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        isPressed = false
                    }
                }
        )
    }
    
    @ViewBuilder
    private var iconView: some View {
        switch iconType {
        case .system(let name):
            Image(systemName: name)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(textColor)
        case .google:
            GoogleIcon()
        }
    }
}

// MARK: - Google Icon
struct GoogleIcon: View {
    var body: some View {
        ZStack {
            // Google "G" logo colors
            Text("G")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 0.26, green: 0.52, blue: 0.96), // Blue
                            Color(red: 0.92, green: 0.26, blue: 0.21), // Red
                            Color(red: 0.98, green: 0.74, blue: 0.02), // Yellow
                            Color(red: 0.20, green: 0.66, blue: 0.33)  // Green
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .frame(width: 20, height: 20)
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
