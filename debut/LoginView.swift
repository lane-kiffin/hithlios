import SwiftUI

struct LoginView: View {
    @EnvironmentObject var privyManager: PrivyManager
    @State private var selectedMethod: AuthMethod? = nil
    @State private var emailInput = ""
    @State private var phoneInput = ""
    @State private var codeInput = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var codeSent = false
    @State private var logoScale: CGFloat = 0.9
    @State private var contentOpacity: CGFloat = 0

    enum AuthMethod { case email, phone }

    var onAuthenticated: ((String?, String?) -> Void)?

    var body: some View {
        ZStack {
            // Clean background
            LoginBackground()

            VStack(spacing: 0) {
                Spacer()
                
                // Logo centered in the middle of the screen
                VStack(spacing: 20) {
                    Image("logo1")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 90)
                        .scaleEffect(logoScale)
                    
                    // Tagline directly under logo
                    Text("one hit can change\nyour life")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }
                .opacity(contentOpacity)
                
                Spacer()
                
                // Bottom section with buttons only
                VStack(spacing: 16) {
                    // Auth buttons
                    if selectedMethod == nil {
                        authMethodSelection
                    } else {
                        authForm
                    }
                    
                    // Terms text
                    if selectedMethod == nil {
                        VStack(spacing: 2) {
                            Text("By signing up, you agree to our")
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(.white.opacity(0.6))
                            HStack(spacing: 4) {
                                Text("Terms of Service")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.white.opacity(0.85))
                                Text("and")
                                    .font(.system(size: 13, weight: .regular))
                                    .foregroundColor(.white.opacity(0.6))
                                Text("Privacy Policy.")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.white.opacity(0.85))
                            }
                        }
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 50)
                .padding(.bottom, 50)
                .opacity(contentOpacity)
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
        VStack(spacing: 14) {
            // Phone button (light/white style - like Apple button)
            SignInButton(
                icon: "",
                title: "Sign in with 📱",
                style: .light
            ) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedMethod = .phone
                }
            }
            
            // Email button (dark style - like Google button)
            SignInButton(
                icon: "envelope.fill",
                title: "Sign in with Email",
                style: .dark
            ) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedMethod = .email
                }
            }
        }
    }
    
    private var authForm: some View {
        VStack(spacing: 14) {
            if !codeSent {
                if selectedMethod == .phone {
                    LiquidTextField(
                        placeholder: "Enter your phone number",
                        text: $phoneInput,
                        keyboardType: .phonePad
                    )

                    LiquidPrimaryButton(
                        title: isLoading ? "Sending..." : "Send Code",
                        isLoading: isLoading,
                        isDisabled: phoneInput.isEmpty,
                        action: sendPhoneCode
                    )
                } else {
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
                }
            } else {
                VStack(spacing: 4) {
                    Text("Code sent to")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text(selectedMethod == .phone ? phoneInput : emailInput)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }

                LiquidTextField(placeholder: "Enter code", text: $codeInput, keyboardType: .numberPad)

                LiquidPrimaryButton(
                    title: isLoading ? "Signing in..." : "Continue",
                    isLoading: isLoading,
                    isDisabled: codeInput.isEmpty,
                    action: {
                        if selectedMethod == .phone {
                            loginWithPhoneCode()
                        } else {
                            loginWithCode()
                        }
                    }
                )

                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        codeSent = false
                        codeInput = ""
                        errorMessage = nil
                    }
                }) {
                    Text(selectedMethod == .phone ? "Change phone" : "Change email")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedMethod = nil
                    emailInput = ""
                    phoneInput = ""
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

    private func sendPhoneCode() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.sendSMSCode(to: phoneInput) { success, error in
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
    
    private func loginWithPhoneCode() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        privyManager.loginWithSMSCode(codeInput, sentTo: phoneInput) { success, error in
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
                    colors: [Color.black.opacity(0.2), Color.clear, Color.black.opacity(0.3)],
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
        case twitter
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
            HStack(spacing: 12) {
                iconView
                
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(textColor)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 14)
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
        switch iconType {
        case .system(let name):
            if !name.isEmpty {
                Image(systemName: name)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(textColor)
            }
        case .twitter:
            XIcon(color: textColor)
        }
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
