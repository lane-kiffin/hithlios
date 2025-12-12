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
                
                // Header
                VStack(spacing: 20) {
                    Image("HitOne-Logo-White")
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

                // Auth card - Liquid glass
                VStack(spacing: 0) {
                    if selectedMethod == nil {
                        authMethodSelection
                    } else {
                        authForm
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color.black.opacity(0.45))
                        
                        RoundedRectangle(cornerRadius: 24)
                            .fill(.regularMaterial)
                            .opacity(0.2)
                        
                        // Top highlight
                        RoundedRectangle(cornerRadius: 24)
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.white.opacity(0.08), location: 0),
                                        .init(color: Color.clear, location: 0.3)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                    .shadow(color: Color.black.opacity(0.4), radius: 20, x: 0, y: 10)
                )
                .padding(.horizontal, 24)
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
        VStack(spacing: 10) {
            LiquidAuthButton(icon: "envelope.fill", title: "Continue with Email") {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedMethod = .email
                }
            }
            
            LiquidAuthButton(icon: "phone.fill", title: "Continue with Phone") {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedMethod = .phone
                }
            }
        }
    }
    
    private var authForm: some View {
        VStack(spacing: 14) {
            if !codeSent {
                LiquidTextField(
                    placeholder: selectedMethod == .email ? "Enter your email" : "Enter your phone number",
                    text: selectedMethod == .email ? $emailInput : $phoneInput,
                    keyboardType: selectedMethod == .email ? .emailAddress : .phonePad
                )

                LiquidPrimaryButton(
                    title: isLoading ? "Sending..." : "Send Code",
                    isLoading: isLoading,
                    isDisabled: selectedMethod == .email ? emailInput.isEmpty : phoneInput.isEmpty,
                    action: sendCode
                )
            } else {
                VStack(spacing: 4) {
                    Text("Code sent to")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text(selectedMethod == .email ? emailInput : phoneInput)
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
                    Text("Change \(selectedMethod == .email ? "email" : "phone")")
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

        if selectedMethod == .email {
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
        } else {
            var formattedPhone = phoneInput
            if !formattedPhone.hasPrefix("+") {
                formattedPhone = "+1" + formattedPhone.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
            }
            
            privyManager.sendSMSCode(to: formattedPhone) { success, error in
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
    }

    private func loginWithCode() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        if selectedMethod == .email {
            privyManager.loginWithEmailCode(codeInput, sentTo: emailInput) { success, error in
                Task { @MainActor in
                    isLoading = false
                    if !success {
                        withAnimation { errorMessage = error ?? "Failed to sign in." }
                    }
                }
            }
        } else {
            var formattedPhone = phoneInput
            if !formattedPhone.hasPrefix("+") {
                formattedPhone = "+1" + formattedPhone.replacingOccurrences(of: "[^0-9]", with: "", options: .regularExpression)
            }
            
            privyManager.loginWithSMSCode(codeInput, sentTo: formattedPhone) { success, error in
                Task { @MainActor in
                    isLoading = false
                    if !success {
                        withAnimation { errorMessage = error ?? "Failed to sign in." }
                    }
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

// MARK: - Liquid Auth Button
struct LiquidAuthButton: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 20)
                
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))
                
                Spacer()
                
                Image(systemName: "arrow.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(0.35))
                    
                    RoundedRectangle(cornerRadius: 14)
                        .fill(.regularMaterial)
                        .opacity(0.12)
                    
                    // Top highlight
                    RoundedRectangle(cornerRadius: 14)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(0.06), location: 0),
                                    .init(color: Color.clear, location: 0.4)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            )
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
            .scaleEffect(isPressed ? 0.98 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in withAnimation(.easeOut(duration: 0.08)) { isPressed = true } }
                .onEnded { _ in withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { isPressed = false } }
        )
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
