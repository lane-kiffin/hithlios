import SwiftUI
import PhotosUI
import UIKit

struct ProfileSetupView: View {
    @EnvironmentObject var privyManager: PrivyManager
    @State private var username: String = ""
    @State private var selectedImage: UIImage?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isUploading = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var contentOpacity: CGFloat = 0
    @State private var logoScale: CGFloat = 0.9
    
    var onComplete: () -> Void
    
    // Track if we've loaded Twitter data
    @State private var hasLoadedTwitterData = false
    
    var body: some View {
        ZStack {
            // Background - use static glass background like rest of app
            PremiumBackground()
            
            VStack(spacing: 0) {
                Spacer()
                    .frame(height: 60)
                
                // Title
                VStack(spacing: 8) {
                    Text("Set Up Your Profile")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text("Add a photo and username so others can recognize you")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
                .opacity(contentOpacity)
                
                Spacer()
                    .frame(height: 40)
                
                // Profile Photo Picker
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    ZStack {
                        // Background circle with better contrast - darker background
                        Circle()
                            .fill(Color.black.opacity(0.4))
                            .frame(width: 140, height: 140)
                        
                        // Border for better visibility
                        Circle()
                            .stroke(Color.white.opacity(0.3), lineWidth: 2)
                            .frame(width: 140, height: 140)
                        
                        // Inner shadow for depth
                        Circle()
                            .fill(
                                LinearGradient(
                                    stops: [
                                        .init(color: Color.black.opacity(0.3), location: 0),
                                        .init(color: Color.clear, location: 0.4)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 140, height: 140)
                        
                        if let image = selectedImage {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 140, height: 140)
                                .clipShape(Circle())
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 32, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.9))
                                Text("Add Photo")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.9))
                            }
                        }
                        
                        // Loading overlay
                        if isUploading {
                            Circle()
                                .fill(Color.black.opacity(0.6))
                                .frame(width: 140, height: 140)
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .scaleEffect(1.2)
                        }
                    }
                }
                .disabled(isUploading || isSaving)
                .scaleEffect(logoScale)
                .opacity(contentOpacity)
                .onChange(of: selectedPhotoItem) { _, newItem in
                    loadSelectedPhoto(newItem)
                }
                
                Spacer()
                    .frame(height: 32)
                
                // Username Input
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Username")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                        
                        HStack {
                            Text("@")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))
                            
                            TextField("username", text: $username)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.white)
                                .autocapitalization(.none)
                                .autocorrectionDisabled()
                                .textContentType(.username)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(
                            ZStack {
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.black.opacity(0.5))
                                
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
                    }
                    
                    // Error message
                    if let error = errorMessage {
                        Text(error)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(red: 1.0, green: 0.4, blue: 0.4))
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 50)
                .opacity(contentOpacity)
                
                Spacer()
                
                // Bottom buttons
                VStack(spacing: 14) {
                    // Continue button
                    Button(action: saveProfile) {
                        HStack(spacing: 8) {
                            if isSaving {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .black))
                                    .scaleEffect(0.8)
                            }
                            Text(isSaving ? "Saving..." : "Continue")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.black)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.white)
                        )
                    }
                    .disabled(isSaving || isUploading)
                    .opacity(isSaving || isUploading ? 0.6 : 1.0)
                    
                    // Skip button
                    Button(action: {
                        HapticManager.shared.buttonPress()
                        onComplete()
                    }) {
                        Text("Skip for now")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .disabled(isSaving || isUploading)
                }
                .padding(.horizontal, 50)
                .padding(.bottom, 50)
                .opacity(contentOpacity)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) {
                logoScale = 1.0
            }
            withAnimation(.easeOut(duration: 0.4).delay(0.1)) {
                contentOpacity = 1.0
            }
            
            // Pre-populate with Twitter data if available
            loadTwitterDataIfAvailable()
        }
    }
    
    private func loadSelectedPhoto(_ item: PhotosPickerItem?) {
        guard let item = item else { return }
        
        isUploading = true
        errorMessage = nil
        
        Task {
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await MainActor.run {
                        selectedImage = image
                        isUploading = false
                    }
                } else {
                    await MainActor.run {
                        errorMessage = "Could not load image"
                        isUploading = false
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Failed to load image"
                    isUploading = false
                }
            }
        }
    }
    
    private func saveProfile() {
        guard !isSaving else { return }
        
        HapticManager.shared.buttonPress()
        isSaving = true
        errorMessage = nil
        
        Task {
            do {
                // Upload profile image if selected (either from picker or Twitter)
                if let image = selectedImage,
                   let walletAddress = privyManager.embeddedWalletAddress {
                    // Compress image
                    if let imageData = image.jpegData(compressionQuality: 0.8) {
                        _ = try await SupabaseManager.shared.uploadProfileImage(imageData, for: walletAddress)
                        print("✅ Profile image uploaded")
                    }
                } else if let twitterImageUrl = privyManager.twitterProfileImageUrl,
                          let walletAddress = privyManager.embeddedWalletAddress {
                    // If no selected image but we have Twitter profile URL, save that URL directly
                    try await SupabaseManager.shared.updateProfileImage(url: twitterImageUrl, for: walletAddress)
                    print("✅ Twitter profile image URL saved")
                }
                
                // Update username if provided
                let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedUsername.isEmpty {
                    _ = try await BackendAPIManager.shared.updateUsername(trimmedUsername)
                    print("✅ Username updated: \(trimmedUsername)")
                }
                
                await MainActor.run {
                    isSaving = false
                    HapticManager.shared.tradeComplete()
                    onComplete()
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    if let backendError = error as? BackendError {
                        errorMessage = backendError.errorDescription
                    } else {
                        errorMessage = "Failed to save profile. Please try again."
                    }
                    print("❌ Profile save error: \(error)")
                }
            }
        }
    }
    
    /// Load Twitter profile data if the user signed in with Twitter
    private func loadTwitterDataIfAvailable() {
        guard !hasLoadedTwitterData else { return }
        hasLoadedTwitterData = true
        
        // Pre-fill username from Twitter (without @ symbol)
        if let twitterUsername = privyManager.twitterUsername, username.isEmpty {
            username = twitterUsername
            print("🐦 Pre-filled username from Twitter: @\(twitterUsername)")
        }
        
        // Load Twitter profile image
        if let twitterImageUrl = privyManager.twitterProfileImageUrl, selectedImage == nil {
            loadTwitterProfileImage(from: twitterImageUrl)
        }
    }
    
    /// Download Twitter profile image and display it
    private func loadTwitterProfileImage(from urlString: String) {
        guard let url = URL(string: urlString) else { return }
        
        isUploading = true
        
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run {
                        selectedImage = image
                        isUploading = false
                        print("🐦 Loaded Twitter profile image")
                    }
                } else {
                    await MainActor.run {
                        isUploading = false
                    }
                }
            } catch {
                await MainActor.run {
                    isUploading = false
                    print("⚠️ Could not load Twitter profile image: \(error)")
                }
            }
        }
    }
}

#Preview {
    ProfileSetupView {
        print("Profile setup complete")
    }
    .environmentObject(PrivyManager.shared)
}

