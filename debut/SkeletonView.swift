import SwiftUI

// MARK: - Skeleton View Component
struct SkeletonView: View {
    @State private var shimmerOffset: CGFloat = -1
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Base color
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white.opacity(0.1))
                
                // Shimmer effect
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0),
                                Color.white.opacity(0.3),
                                Color.white.opacity(0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .offset(x: shimmerOffset * geo.size.width)
                    .mask(RoundedRectangle(cornerRadius: 8))
            }
        }
        .onAppear {
            startShimmer()
        }
    }
    
    private func startShimmer() {
        withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
            shimmerOffset = 1
        }
    }
}

// MARK: - Skeleton Row (for lists)
struct SkeletonRow: View {
    var body: some View {
        HStack(spacing: 12) {
            // Avatar/Icon skeleton
            SkeletonView()
                .frame(width: 32, height: 32)
                .clipShape(Circle())
            
            // Text skeletons
            VStack(alignment: .leading, spacing: 6) {
                SkeletonView()
                    .frame(height: 14)
                    .frame(maxWidth: .infinity)
                
                SkeletonView()
                    .frame(height: 11)
                    .frame(width: 80)
            }
            
            Spacer()
            
            // Right side skeleton
            VStack(alignment: .trailing, spacing: 6) {
                SkeletonView()
                    .frame(height: 14)
                    .frame(width: 60)
                
                SkeletonView()
                    .frame(height: 11)
                    .frame(width: 50)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.black.opacity(0.3))
                
                RoundedRectangle(cornerRadius: 14)
                    .fill(.ultraThinMaterial)
                    .opacity(0.15)
            }
        )
    }
}

// MARK: - Skeleton Card
struct SkeletonCard: View {
    var body: some View {
        VStack(spacing: 16) {
            SkeletonView()
                .frame(height: 20)
                .frame(maxWidth: .infinity)
            
            SkeletonView()
                .frame(height: 36)
                .frame(maxWidth: .infinity)
            
            HStack(spacing: 20) {
                SkeletonView()
                    .frame(height: 20)
                    .frame(maxWidth: .infinity)
                
                SkeletonView()
                    .frame(height: 20)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(20)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.black.opacity(0.45))
                
                RoundedRectangle(cornerRadius: 20)
                    .fill(.ultraThinMaterial)
                    .opacity(0.25)
            }
        )
    }
}

// MARK: - Skeleton Circle (for avatars)
struct SkeletonCircle: View {
    let size: CGFloat
    
    var body: some View {
        SkeletonView()
            .frame(width: size, height: size)
            .clipShape(Circle())
    }
}

// MARK: - Skeleton Text Line
struct SkeletonTextLine: View {
    let width: CGFloat?
    let height: CGFloat
    
    init(width: CGFloat? = nil, height: CGFloat = 14) {
        self.width = width
        self.height = height
    }
    
    var body: some View {
        SkeletonView()
            .frame(width: width, height: height)
            .cornerRadius(4)
    }
}
