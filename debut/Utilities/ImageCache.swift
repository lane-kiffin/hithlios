import UIKit
import SwiftUI

// MARK: - Image Cache
/// Thread-safe actor for caching downloaded images
/// Prevents redundant network requests for profile images
actor ImageCache {
    static let shared = ImageCache()
    
    private var cache: [URL: UIImage] = [:]
    private var inFlightRequests: [URL: Task<UIImage?, Never>] = [:]
    
    /// Maximum number of cached images before eviction
    private let maxCacheSize = 100
    
    private init() {}
    
    /// Get an image from cache or download it
    /// - Parameter url: The URL of the image to fetch
    /// - Returns: The cached or downloaded image, or nil if failed
    func image(for url: URL) async -> UIImage? {
        // Check cache first
        if let cached = cache[url] {
            return cached
        }
        
        // Check if there's already an in-flight request for this URL
        if let existingTask = inFlightRequests[url] {
            return await existingTask.value
        }
        
        // Create new download task
        let task = Task<UIImage?, Never> {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                
                // Validate response
                guard let httpResponse = response as? HTTPURLResponse,
                      httpResponse.statusCode == 200 else {
                    return nil
                }
                
                guard let image = UIImage(data: data) else {
                    return nil
                }
                
                // Cache the image
                await self.store(image, for: url)
                
                return image
            } catch {
                print("⚠️ ImageCache: Failed to load image from \(url): \(error.localizedDescription)")
                return nil
            }
        }
        
        // Store the task to prevent duplicate requests
        inFlightRequests[url] = task
        
        let result = await task.value
        
        // Remove the in-flight request
        inFlightRequests[url] = nil
        
        return result
    }
    
    /// Store an image in the cache
    private func store(_ image: UIImage, for url: URL) {
        // Evict oldest entries if cache is full
        if cache.count >= maxCacheSize {
            // Simple eviction: remove first half of entries
            let keysToRemove = Array(cache.keys.prefix(maxCacheSize / 2))
            for key in keysToRemove {
                cache.removeValue(forKey: key)
            }
        }
        
        cache[url] = image
    }
    
    /// Clear the entire cache
    func clearCache() {
        cache.removeAll()
        inFlightRequests.removeAll()
    }
    
    /// Remove a specific image from cache
    func remove(for url: URL) {
        cache.removeValue(forKey: url)
    }
    
    /// Current cache size
    var cacheSize: Int {
        cache.count
    }
}

// MARK: - Cached Async Image View
/// A SwiftUI view that loads and caches images efficiently
struct CachedAsyncImage<Placeholder: View>: View {
    let url: URL?
    let placeholder: () -> Placeholder
    
    @State private var loadedImage: UIImage?
    @State private var isLoading = false
    
    init(url: URL?, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url
        self.placeholder = placeholder
    }
    
    var body: some View {
        Group {
            if let image = loadedImage {
                Image(uiImage: image)
                    .resizable()
            } else {
                placeholder()
                    .onAppear {
                        loadImage()
                    }
            }
        }
        .onChange(of: url) { oldValue, newValue in
            loadedImage = nil
            loadImage()
        }
    }
    
    private func loadImage() {
        guard let url = url, loadedImage == nil, !isLoading else { return }
        
        isLoading = true
        
        Task {
            let image = await ImageCache.shared.image(for: url)
            await MainActor.run {
                loadedImage = image
                isLoading = false
            }
        }
    }
}

// MARK: - Cached Profile Image
/// Specialized cached image for profile avatars with fallback initial
struct CachedProfileImage: View {
    let imageUrl: String?
    let size: CGFloat
    let initial: String
    
    init(imageUrl: String?, size: CGFloat = 40, initial: String = "?") {
        self.imageUrl = imageUrl
        self.size = size
        self.initial = initial
    }
    
    var body: some View {
        CachedAsyncImage(url: imageUrl.flatMap { URL(string: $0) }) {
            // Placeholder with initial
            Circle()
                .fill(Color.white.opacity(0.15))
                .frame(width: size, height: size)
                .overlay(
                    Text(initial)
                        .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                )
        }
        .scaledToFill()
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

#Preview {
    VStack(spacing: 20) {
        CachedProfileImage(imageUrl: nil, size: 60, initial: "A")
        CachedProfileImage(imageUrl: "https://example.com/image.jpg", size: 60, initial: "B")
    }
    .padding()
    .background(Color.black)
}

