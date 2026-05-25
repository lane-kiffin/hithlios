import SwiftUI
import Foundation
import AVFoundation
import Photos

struct TradeReplayView: View {
    let trade: TradeRecapRecord
    let onDismiss: () -> Void
    
    // Continuous animated progress (0.0 to 1.0) for smooth playback
    @State private var animatedProgress: CGFloat = 0.0
    @State private var isPlaying: Bool = false
    @State private var playbackSpeed: Double = 1.0
    @State private var replayTickHistory: [CGFloat] = []
    @State private var replayMarkers: [ChartMarker] = []
    @State private var displayLink: CADisplayLink?
    @State private var lastUpdateTime: CFTimeInterval = 0
    
    // Clip generation state
    @State private var isGeneratingClip: Bool = false
    @State private var showClipSuccess: Bool = false
    @State private var profileImage: UIImage? = nil
    
    // Computed current tick index based on progress
    private var currentTickIndex: Int {
        guard !replayTickHistory.isEmpty else { return 0 }
        return min(Int(animatedProgress * CGFloat(replayTickHistory.count - 1)), replayTickHistory.count - 1)
    }
    
    private var isProfitable: Bool {
        trade.totalPnl >= 0
    }
    
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private var finalPNL: Double {
        trade.totalPnl
    }
    
    private var tradeDuration: TimeInterval {
        trade.tradeDuration
    }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                header
                    .padding(.top, 10)
                
                // Chart replay area
                chartReplayArea
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                
                // Controls
                controls
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 40)
            }
        }
        .onAppear {
            generateSimulatedHistory()
            loadProfileImage()
        }
        .onDisappear {
            cleanup()
        }
    }
    
    // MARK: - Header
    private var header: some View {
        HStack {
            Button(action: {
                HapticManager.shared.buttonPress()
                onDismiss()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white.opacity(0.8))
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.1))
                    )
            }
            
            Spacer()
            
            VStack(spacing: 4) {
                Text("TRADE REPLAY")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundColor(.white)
                
                HStack(spacing: 8) {
                    Text(trade.asset)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.8))
                    
                    Text(trade.direction.uppercased())
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.15))
                        )
                    
                    Text("\(trade.leverage)x")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.15))
                        )
                }
            }
            
            Spacer()
            
            // PNL display
            VStack(alignment: .trailing, spacing: 2) {
                Text("PNL")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.4))
                
                HStack(spacing: 0) {
                    Text(isProfitable ? "+" : "-")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(accentColor)
                    Text("$")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text(String(format: "%.2f", abs(finalPNL)))
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
    }
    
    // MARK: - Chart Replay Area
    private var chartReplayArea: some View {
        VStack(spacing: 16) {
            // PNL Display
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("LIVE PNL")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.white.opacity(0.4))
                    
                    HStack(spacing: 0) {
                        let currentPNL = currentTickIndex < replayTickHistory.count ? 
                            Double(replayTickHistory[currentTickIndex]) * trade.betAmount * 0.25 : finalPNL
                        let isCurrentProfitable = currentPNL >= 0
                        
                        Text(isCurrentProfitable ? "+" : "-")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text("$")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(String(format: "%.2f", abs(currentPNL)))
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                }
                
                Spacer()
                
                // Percentage
                VStack(alignment: .trailing, spacing: 2) {
                    Text("PERCENTAGE")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    
                    let currentPNL = currentTickIndex < replayTickHistory.count ? 
                        Double(replayTickHistory[currentTickIndex]) * trade.betAmount * 0.25 : finalPNL
                    let pnlPercent = (currentPNL / trade.betAmount) * 100
                    
                    HStack(spacing: 4) {
                        Image(systemName: currentPNL >= 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 12, weight: .bold))
                        Text(String(format: "%.1f%%", abs(pnlPercent)))
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(currentPNL >= 0 ? 
                        Color(red: 0.2, green: 0.95, blue: 0.5) : 
                        Color(red: 1.0, green: 0.35, blue: 0.35))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(glassBackground)
            
            // Chart with smooth animated progress
            ReplayChartView(
                tickHistory: replayTickHistory,
                markers: replayMarkers,
                betAmount: trade.betAmount,
                accentColor: accentColor,
                isProfitable: isProfitable,
                animatedProgress: animatedProgress
            )
            .frame(height: 300)
            .background(glassBackground)
        }
    }
    
    // MARK: - Controls
    private var controls: some View {
        VStack(spacing: 16) {
            // Playback controls
            HStack(spacing: 16) {
                // Play/Pause button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    togglePlayback()
                }) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 56, height: 56)
                        .background(accentColor)
                        .clipShape(Circle())
                }
                
                // Progress bar with scrubbing
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            // Track
                            Capsule()
                                .fill(Color.white.opacity(0.1))
                                .frame(height: 6)
                            
                            // Progress
                            Capsule()
                                .fill(accentColor)
                                .frame(width: geo.size.width * progress, height: 6)
                            
                            // Scrubber dot
                            Circle()
                                .fill(accentColor)
                                .frame(width: 16, height: 16)
                                .shadow(color: accentColor.opacity(0.5), radius: 4)
                                .position(x: geo.size.width * progress, y: 3)
                        }
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let newProgress = max(0, min(1, value.location.x / geo.size.width))
                                    stopPlayback()
                                    isPlaying = false
                                    animatedProgress = CGFloat(newProgress)
                                }
                        )
                    }
                    .frame(height: 20)
                    
                    HStack {
                        Text(formatTime(currentTime))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                        
                        Spacer()
                        
                        Text(formatTime(tradeDuration))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
                
                // Speed control
                Menu {
                    Button("0.5x") { playbackSpeed = 0.5 }
                    Button("1x") { playbackSpeed = 1.0 }
                    Button("2x") { playbackSpeed = 2.0 }
                    Button("4x") { playbackSpeed = 4.0 }
                } label: {
                    Text("\(String(format: "%.1f", playbackSpeed))x")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(8)
                }
            }
            
            // Trade info
            HStack(spacing: 0) {
                InfoChip(label: "ENTRY", value: formatPrice(trade.entryPrice))
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 1)
                InfoChip(label: "EXIT", value: formatPrice(trade.closePrice))
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 1)
                InfoChip(label: "TRADE", value: "$\(String(format: "%.0f", trade.betAmount))")
            }
            .background(glassBackground)
            .cornerRadius(12)
            
            // Clip It button
            Button(action: {
                HapticManager.shared.buttonPress()
                generateReplayClip()
            }) {
                HStack(spacing: 8) {
                    if isGeneratingClip {
                        ProgressView()
                            .scaleEffect(0.8)
                            .tint(.white)
                    } else {
                        Image(systemName: "video.fill")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    Text(isGeneratingClip ? "Creating Clip..." : "Clip It")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.5, green: 0.3, blue: 0.9).opacity(0.4),
                                        Color(red: 0.4, green: 0.2, blue: 0.7).opacity(0.3)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color(red: 0.6, green: 0.4, blue: 1.0).opacity(0.3), lineWidth: 1)
                    }
                )
                .shadow(color: Color(red: 0.5, green: 0.3, blue: 0.9).opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .disabled(isGeneratingClip)
        }
    }
    
    private var progress: Double {
        Double(animatedProgress)
    }
    
    private var currentTime: TimeInterval {
        Double(animatedProgress) * tradeDuration
    }
    
    private var glassBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.4))
            
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.2)
        }
        .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 6)
    }
    
    // MARK: - Load or Generate History
    private func generateSimulatedHistory() {
        // Try to use real tick history from the trade recap
        let realTickHistory = trade.getTickHistory()
        let realMarkers = trade.getChartMarkers()
        
        if !realTickHistory.isEmpty {
            // Use recap data passed from parent view
            replayTickHistory = realTickHistory
            replayMarkers = realMarkers
            print("✅ Using real tick history with \(realTickHistory.count) ticks and \(realMarkers.count) markers")
        } else {
            // Fallback: Generate simulated history
            let targetPNL = finalPNL / (trade.betAmount * 0.25) // Normalize
            let tickCount = max(60, Int(tradeDuration)) // At least 60 ticks
            
            var ticks: [CGFloat] = []
            
            // Create a smooth curve with some volatility
            for i in 0..<tickCount {
                let progress = Double(i) / Double(tickCount - 1)
                
                // Use easing function for smooth animation
                let easedProgress = easeInOutCubic(progress)
                
                // Add some volatility/noise
                let noise = sin(Double(i) * 0.1) * 0.1 + cos(Double(i) * 0.15) * 0.05
                
                let tick = CGFloat(easedProgress * targetPNL + noise)
                ticks.append(tick)
            }
            
            replayTickHistory = ticks
            
            // Add entry marker
            replayMarkers.append(ChartMarker(
                type: ChartOverlayType.buy,
                tickIndex: 0,
                pnlValue: 0
            ))
            
            // Add exit marker
            replayMarkers.append(ChartMarker(
                type: ChartOverlayType.sell,
                tickIndex: tickCount - 1,
                pnlValue: CGFloat(targetPNL)
            ))
            
            print("⚠️ No real tick history, using simulated data with \(tickCount) ticks")
        }
    }
    
    private func easeInOutCubic(_ t: Double) -> Double {
        return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }
    
    // MARK: - Playback Control
    private func togglePlayback() {
        isPlaying.toggle()
        
        if isPlaying {
            startPlayback()
        } else {
            stopPlayback()
        }
    }
    
    private func startPlayback() {
        stopPlayback()
        lastUpdateTime = CACurrentMediaTime()
        
        // Use DisplayLink for buttery smooth 60fps animation
        let link = CADisplayLink(target: DisplayLinkTarget { [self] in
            updateAnimation()
        }, selector: #selector(DisplayLinkTarget.update))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }
    
    private func updateAnimation() {
        guard isPlaying else {
            stopPlayback()
            return
        }
        
        let currentTime = CACurrentMediaTime()
        let deltaTime = currentTime - lastUpdateTime
        lastUpdateTime = currentTime
        
        // Calculate progress increment based on trade duration and playback speed
        // Playback completes in tradeDuration seconds at 1x speed
        let progressIncrement = CGFloat(deltaTime * playbackSpeed / max(tradeDuration, 1))
        
        withAnimation(.linear(duration: 0.016)) {
            animatedProgress = min(1.0, animatedProgress + progressIncrement)
        }
        
        // Stop at the end
        if animatedProgress >= 1.0 {
            isPlaying = false
            stopPlayback()
        }
    }
    
    private func stopPlayback() {
        displayLink?.invalidate()
        displayLink = nil
    }
    
    // Cleanup on disappear
    private func cleanup() {
        stopPlayback()
    }
    
    // Load profile image from URL
    private func loadProfileImage() {
        guard let urlString = trade.profileImageUrl,
              let url = URL(string: urlString) else { return }
        
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                await MainActor.run {
                    profileImage = UIImage(data: data)
                }
            } catch {
                print("⚠️ Failed to load profile image: \(error)")
            }
        }
    }
    
    // Seek to position (for scrubbing)
    private func seekTo(_ progress: CGFloat) {
        withAnimation(.easeOut(duration: 0.15)) {
            animatedProgress = max(0, min(1, progress))
        }
    }
    
    // MARK: - Generate Replay Clip (Uses HypeClipGenerator for streetwear drop style)
    private func generateReplayClip() {
        isGeneratingClip = true
        stopPlayback()
        
        Task { @MainActor in
            // Use HypeClipGenerator for hypebeast/streetwear drop style
            guard let videoURL = await HypeClipGenerator.generateClip(
                trade: trade,
                profileImage: profileImage
            ) else {
                print("❌ Failed to generate hype clip")
                isGeneratingClip = false
                return
            }
            
            // Save to Photos
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                guard status == .authorized || status == .limited else {
                    DispatchQueue.main.async {
                        isGeneratingClip = false
                    }
                    return
                }
                
                PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: videoURL)
                } completionHandler: { success, error in
                    DispatchQueue.main.async {
                        isGeneratingClip = false
                        if success {
                            HapticManager.shared.tradeComplete()
                            showClipSuccess = true
                            Task { @MainActor in
                                try? await Task.sleep(for: .seconds(2))
                                showClipSuccess = false
                            }
                        }
                        // Clean up temp file
                        try? FileManager.default.removeItem(at: videoURL)
                    }
                }
            }
        }
    }
    
    @MainActor
    private func generateClipVideo() async -> URL? {
        let size = CGSize(width: 1080, height: 1920) // TikTok/Reels 9:16 vertical format
        let fps: Int32 = 60
        let duration: Double = 5.0 // 5 second video for dramatic reveals
        let totalFrames = Int(duration * Double(fps))
        
        let tempDir = FileManager.default.temporaryDirectory
        let videoURL = tempDir.appendingPathComponent("replay_clip_\(UUID().uuidString).mp4")
        
        guard let videoWriter = try? AVAssetWriter(outputURL: videoURL, fileType: .mp4) else {
            return nil
        }
        
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size.width,
            AVVideoHeightKey: size.height
        ]
        
        let videoWriterInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoWriterInput.expectsMediaDataInRealTime = false
        
        let sourcePixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: size.width,
            kCVPixelBufferHeightKey as String: size.height
        ]
        
        let pixelBufferAdaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoWriterInput,
            sourcePixelBufferAttributes: sourcePixelBufferAttributes
        )
        
        guard videoWriter.canAdd(videoWriterInput) else { return nil }
        videoWriter.add(videoWriterInput)
        guard videoWriter.startWriting() else { return nil }
        videoWriter.startSession(atSourceTime: .zero)
        
        var frameCount: Int64 = 0
        
        for frame in 0..<totalFrames {
            let progress = CGFloat(frame) / CGFloat(totalFrames - 1)
            let presentationTime = CMTime(value: frameCount, timescale: fps)
            
            let clipView = TikTokReplayClipView(
                trade: trade,
                tickHistory: replayTickHistory,
                markers: replayMarkers,
                accentColor: accentColor,
                isProfitable: isProfitable,
                animationProgress: progress,
                profileImage: profileImage
            )
            
            var frameImage: UIImage?
            if #available(iOS 16.0, *) {
                let renderer = ImageRenderer(content: clipView)
                renderer.scale = 1.0
                frameImage = renderer.uiImage
            }
            
            guard let image = frameImage,
                  let pixelBufferPool = pixelBufferAdaptor.pixelBufferPool else {
                continue
            }
            
            var pixelBuffer: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pixelBufferPool, &pixelBuffer)
            guard status == kCVReturnSuccess, let buffer = pixelBuffer else { continue }
            
            CVPixelBufferLockBaseAddress(buffer, [])
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            
            let context = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer),
                width: Int(size.width),
                height: Int(size.height),
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
            )
            
            if let context = context, let cgImage = image.cgImage {
                context.draw(cgImage, in: CGRect(origin: .zero, size: size))
            }
            
            while !videoWriterInput.isReadyForMoreMediaData {
                try? await Task.sleep(for: .milliseconds(10))
            }
            
            pixelBufferAdaptor.append(buffer, withPresentationTime: presentationTime)
            frameCount += 1
        }
        
        videoWriterInput.markAsFinished()
        
        await withCheckedContinuation { continuation in
            videoWriter.finishWriting {
                continuation.resume()
            }
        }
        
        guard videoWriter.status == .completed else {
            try? FileManager.default.removeItem(at: videoURL)
            return nil
        }
        
        return videoURL
    }
    
    // MARK: - Formatters
    private func formatPrice(_ price: Double) -> String {
        if price < 0.0001 {
            return String(format: "$%.8f", price)
        } else if price < 0.01 {
            return String(format: "$%.6f", price)
        } else if price < 1 {
            return String(format: "$%.4f", price)
        } else {
            return String(format: "$%.2f", price)
        }
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        if minutes > 0 {
            return String(format: "%d:%02d", minutes, seconds)
        } else {
            return String(format: "0:%02d", seconds)
        }
    }
}
