import UIKit
import SwiftUI

// MARK: - Image Cache
/// Thread-safe actor for caching downloaded images (profile avatars, etc.)
actor ImageCache {
    static let shared = ImageCache()
    
    private var cache: [URL: UIImage] = [:]
    private var inFlightRequests: [URL: Task<UIImage?, Never>] = [:]
    
    private let maxCacheSize = 100
    
    private init() {}
    
    func image(for url: URL) async -> UIImage? {
        if let cached = cache[url] {
            return cached
        }
        
        if let existingTask = inFlightRequests[url] {
            return await existingTask.value
        }
        
        let task = Task<UIImage?, Never> {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                
                guard let httpResponse = response as? HTTPURLResponse,
                      httpResponse.statusCode == 200,
                      let image = UIImage(data: data) else {
                    return nil
                }
                
                await self.store(image, for: url)
                return image
            } catch {
                print("⚠️ ImageCache: Failed to load image from \(url): \(error.localizedDescription)")
                return nil
            }
        }
        
        inFlightRequests[url] = task
        
        let result = await task.value
        inFlightRequests[url] = nil
        
        return result
    }
    
    private func store(_ image: UIImage, for url: URL) {
        if cache.count >= maxCacheSize {
            let keysToRemove = Array(cache.keys.prefix(maxCacheSize / 2))
            for key in keysToRemove {
                cache.removeValue(forKey: key)
            }
        }
        
        cache[url] = image
    }
    
    func clearCache() {
        cache.removeAll()
        inFlightRequests.removeAll()
    }
    
    func remove(for url: URL) {
        cache.removeValue(forKey: url)
    }
    
    var cacheSize: Int {
        cache.count
    }
}

// MARK: - Cached Async Image View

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
        .onChange(of: url) { _, _ in
            loadedImage = nil
            loadImage()
        }
    }
    
    private func loadImage() {
        guard let url, loadedImage == nil, !isLoading else { return }
        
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
    }
    .padding()
    .background(Color.black)
}
