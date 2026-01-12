#if !WIDGET_EXTENSION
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
                InfoChip(label: "BET", value: "$\(String(format: "%.0f", trade.betAmount))")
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
            // Use real data from Supabase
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
    
    // MARK: - Generate Replay Clip (Uses SlotMachineClipGenerator for Vegas-style reveal)
    private func generateReplayClip() {
        isGeneratingClip = true
        stopPlayback()
        
        Task { @MainActor in
            // Use SlotMachineClipGenerator for Vegas-style slot machine reveal
            guard let videoURL = await SlotMachineClipGenerator.generateClip(
                trade: trade,
                profileImage: profileImage
            ) else {
                print("❌ Failed to generate slot machine clip")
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

// MARK: - Replay Chart View
struct ReplayChartView: View {
    let tickHistory: [CGFloat]
    let markers: [ChartMarker]
    let betAmount: Double
    let accentColor: Color
    let isProfitable: Bool
    let animatedProgress: CGFloat  // 0.0 to 1.0
    
    // Calculate how many ticks to show based on progress
    private var visibleTickCount: Int {
        guard !tickHistory.isEmpty else { return 0 }
        let exactCount = animatedProgress * CGFloat(tickHistory.count)
        return max(1, Int(ceil(exactCount)))
    }
    
    // Calculate the fractional progress within the current tick
    private var fractionalProgress: CGFloat {
        guard !tickHistory.isEmpty else { return 0 }
        let exactPosition = animatedProgress * CGFloat(tickHistory.count - 1)
        return exactPosition - floor(exactPosition)
    }
    
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width - 32
            let height = geo.size.height - 16
            
            ZStack {
                // Grid
                gridView(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Entry line
                entryLine(width: width, height: height)
                    .offset(x: 16, y: 8)
                
                // Smooth animated chart line
                if tickHistory.count > 1 && animatedProgress > 0 {
                    smoothAnimatedChartLine(width: width, height: height)
                        .offset(x: 16, y: 8)
                }
                
                // Markers (only show markers that have been reached)
                markersView(width: width, height: height)
                    .offset(x: 16, y: 8)
            }
        }
        .padding(.bottom, 12)
    }
    
    private func gridView(width: CGFloat, height: CGFloat) -> some View {
        Canvas { context, size in
            for i in 0..<5 {
                let y = height * CGFloat(i) / 4
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
                context.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 0.5)
            }
            
            for i in 0..<8 {
                let x = width * CGFloat(i) / 7
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: height))
                context.stroke(path, with: .color(.white.opacity(0.03)), lineWidth: 0.5)
            }
        }
        .frame(width: width, height: height)
    }
    
    private func entryLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 0, y: height / 2))
                path.addLine(to: CGPoint(x: width, y: height / 2))
            }
            .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(width: width, height: height)
            
            Text("ENTRY")
                .font(.system(size: 7, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.25))
                .position(x: 24, y: height / 2 - 8)
                .frame(width: width, height: height)
        }
    }
    
    // MARK: - Smooth Animated Chart Line with Interpolation
    private func smoothAnimatedChartLine(width: CGFloat, height: CGFloat) -> some View {
        let chartPadding: CGFloat = 8
        let chartWidth = width - (chartPadding * 2)
        let totalPoints = tickHistory.count
        let stepX = chartWidth / CGFloat(max(totalPoints - 1, 1))
        
        let minTick = tickHistory.min() ?? 0
        let maxTick = tickHistory.max() ?? 0
        let maxScale = height * 0.75 // Increased for more exciting movements
        let availableHeight = maxScale / 2 // Half of maxScale above and below center
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        // Calculate exact position based on continuous progress
        let exactPosition = animatedProgress * CGFloat(totalPoints - 1)
        let currentIndex = Int(floor(exactPosition))
        let fraction = exactPosition - CGFloat(currentIndex)
        
        // Build points up to current position, including interpolated end point
        var points: [CGPoint] = []
        
        for i in 0...min(currentIndex, totalPoints - 1) {
            let x = chartPadding + CGFloat(i) * stepX
            // Clamp Y to prevent overflow
            let y = (height / 2) - (tickHistory[i] * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        // Add interpolated point for smooth animation between ticks
        if currentIndex < totalPoints - 1 && fraction > 0 {
            let currentTick = tickHistory[currentIndex]
            let nextTick = tickHistory[currentIndex + 1]
            let interpolatedTick = currentTick + (nextTick - currentTick) * fraction
            
            let x = chartPadding + exactPosition * stepX
            // Clamp Y to prevent overflow
            let y = (height / 2) - (interpolatedTick * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        guard points.count > 0 else { return AnyView(EmptyView()) }
        
        return AnyView(
            ZStack {
                // Gradient fill under the curve
                Path { path in
                    guard points.count > 1 else { return }
                    
                    path.move(to: CGPoint(x: points[0].x, y: height / 2))
                    
                    for point in points {
                        path.addLine(to: point)
                    }
                    
                    path.addLine(to: CGPoint(x: points.last!.x, y: height / 2))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            accentColor.opacity(0.35),
                            accentColor.opacity(0.1),
                            accentColor.opacity(0)
                        ],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                .frame(width: width, height: height)
                
                // Catmull-Rom spline for smooth curve
                Path { path in
                    guard points.count > 1 else { return }
                    
                    path.move(to: points[0])
                    
                    if points.count == 2 {
                        path.addLine(to: points[1])
                    } else {
                        for i in 0..<points.count {
                            let p0 = points[max(0, i - 1)]
                            let p1 = points[i]
                            let p2 = points[min(points.count - 1, i + 1)]
                            let p3 = points[min(points.count - 1, i + 2)]
                            
                            if i == 0 {
                                path.move(to: p1)
                            }
                            
                            if i < points.count - 1 {
                                let tension: CGFloat = 0.3
                                let cp1x = p1.x + (p2.x - p0.x) * tension
                                let cp1y = p1.y + (p2.y - p0.y) * tension
                                let cp2x = p2.x - (p3.x - p1.x) * tension
                                let cp2y = p2.y - (p3.y - p1.y) * tension
                                
                                path.addCurve(
                                    to: p2,
                                    control1: CGPoint(x: cp1x, y: cp1y),
                                    control2: CGPoint(x: cp2x, y: cp2y)
                                )
                            }
                        }
                    }
                }
                .stroke(
                    LinearGradient(
                        colors: [accentColor.opacity(0.5), accentColor],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.6), radius: 6)
                .frame(width: width, height: height)
                
                // Animated end dot with glow - follows the exact interpolated position
                if let lastPoint = points.last {
                    ZStack {
                        // Pulsing outer glow
                        Circle()
                            .fill(accentColor.opacity(0.25))
                            .frame(width: 22, height: 22)
                            .blur(radius: 6)
                        
                        // Main dot
                        Circle()
                            .fill(accentColor)
                            .frame(width: 12, height: 12)
                            .shadow(color: accentColor.opacity(0.9), radius: 8)
                        
                        // Inner highlight
                        Circle()
                            .fill(Color.white.opacity(0.4))
                            .frame(width: 5, height: 5)
                    }
                    .position(x: lastPoint.x, y: lastPoint.y)
                    .frame(width: width, height: height)
                }
            }
            .drawingGroup()
        )
    }
    
    private func markersView(width: CGFloat, height: CGFloat) -> some View {
        let chartPadding: CGFloat = 8
        let chartWidth = width - (chartPadding * 2)
        let totalPoints = tickHistory.count
        let stepX = chartWidth / CGFloat(max(totalPoints - 1, 1))
        
        let minTick = tickHistory.min() ?? 0
        let maxTick = tickHistory.max() ?? 0
        let maxScale = height * 0.75 // Increased for more exciting movements
        let availableHeight = maxScale / 2 // Half of maxScale above and below center
        
        // Calculate scale factor to ensure both min and max ticks fit within bounds
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        // Calculate which tick index we're at based on progress
        let exactPosition = animatedProgress * CGFloat(totalPoints - 1)
        let currentVisibleIndex = Int(floor(exactPosition))
        
        return ZStack {
            ForEach(markers) { marker in
                // Only show markers that have been reached
                if marker.tickIndex <= currentVisibleIndex && marker.tickIndex < tickHistory.count && marker.tickIndex >= 0 {
                    let tickValue = tickHistory[marker.tickIndex]
                    let x = chartPadding + CGFloat(marker.tickIndex) * stepX
                    // Clamp Y to prevent overflow
                    let y = (height / 2) - (tickValue * scaleFactor)
                    
                    Image(marker.type == .buy ? "green-hit-button" : "red-hit-button")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 24, height: 24)
                        .shadow(color: marker.type.color.opacity(0.6), radius: 4)
                        .position(x: x, y: y - 16)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .frame(width: width, height: height)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentVisibleIndex)
    }
}

// MARK: - Info Chip
struct InfoChip: View {
    let label: String
    let value: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
            
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
}

// MARK: - DisplayLink Target Helper
class DisplayLinkTarget {
    let callback: () -> Void
    
    init(_ callback: @escaping () -> Void) {
        self.callback = callback
    }
    
    @objc func update() {
        callback()
    }
}

// MARK: - Replay Clip View (for video generation)
struct ReplayClipView: View {
    let trade: TradeRecapRecord
    let tickHistory: [CGFloat]
    let markers: [ChartMarker]
    let accentColor: Color
    let isProfitable: Bool
    let animationProgress: CGFloat
    let profileImage: UIImage?
    
    private var pnlPercent: Double {
        guard trade.betAmount > 0 else { return 0 }
        return (trade.totalPnl / trade.betAmount) * 100
    }
    
    private var displayUsername: String {
        trade.username ?? "Hit Trader"
    }
    
    var body: some View {
        ZStack {
            // Background
            Image("pnlbg")
                .resizable()
                .scaledToFill()
                .frame(width: 1080, height: 1080)
                .clipped()
            
            // Dark overlay
            LinearGradient(
                colors: [
                    Color.black.opacity(0.7),
                    Color.black.opacity(0.4),
                    Color.black.opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            
            // Accent glow
            RadialGradient(
                colors: [accentColor.opacity(0.15), Color.clear],
                center: .center,
                startRadius: 100,
                endRadius: 600
            )
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    Image("logo1")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 48)
                    
                    Spacer()
                    
                    HStack(spacing: 12) {
                        Text(trade.asset)
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        
                        Text(trade.direction.uppercased())
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.15)))
                        
                        Text("\(trade.leverage)x")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.15)))
                    }
                }
                .padding(.top, 48)
                .padding(.horizontal, 48)
                
                Spacer()
                
                // PNL Display
                VStack(spacing: 8) {
                    Text("REALIZED P&L")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundColor(.white.opacity(0.5))
                    
                    HStack(spacing: 0) {
                        Text(isProfitable ? "+" : "-")
                            .font(.system(size: 72, weight: .black, design: .rounded))
                            .foregroundColor(accentColor)
                        Text("$")
                            .font(.system(size: 72, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(String(format: "%.2f", abs(trade.totalPnl)))
                            .font(.system(size: 72, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                    
                    Text(String(format: "%@%.1f%%", isProfitable ? "+" : "", pnlPercent))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(accentColor)
                }
                .padding(.horizontal, 48)
                
                Spacer()
                
                // Chart
                clipChartView
                    .frame(height: 300)
                    .padding(.horizontal, 48)
                    .padding(.bottom, 32)
                
                // Footer with profile pic and username
                HStack(spacing: 16) {
                    // Profile picture
                    if let image = profileImage {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 56, height: 56)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 2))
                    } else {
                        Circle()
                            .fill(accentColor.opacity(0.3))
                            .frame(width: 56, height: 56)
                            .overlay(
                                Text(String(displayUsername.prefix(1)).uppercased())
                                    .font(.system(size: 24, weight: .black, design: .rounded))
                                    .foregroundColor(.white)
                            )
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayUsername)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        
                        if let referral = trade.referralLink {
                            Text(referral)
                                .font(.system(size: 16, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                    
                    Spacer()
                }
                .padding(.horizontal, 48)
                .padding(.bottom, 48)
            }
        }
        .frame(width: 1080, height: 1080)
    }
    
    private var clipChartView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.4))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
            
            GeometryReader { geo in
                let width = geo.size.width - 48
                let height = geo.size.height - 48
                
                smoothClipChartLine(width: width, height: height)
                    .offset(x: 24, y: 24)
            }
        }
    }
    
    private func smoothClipChartLine(width: CGFloat, height: CGFloat) -> some View {
        guard tickHistory.count > 1 else { return AnyView(EmptyView()) }
        
        // Pre-interpolate for smoothness
        let smoothTicks = interpolatedTicks(targetCount: 300)
        let totalPoints = smoothTicks.count
        let stepX = width / CGFloat(totalPoints - 1)
        
        let minTick = smoothTicks.min() ?? 0
        let maxTick = smoothTicks.max() ?? 0
        let maxScale = height * 0.75
        let availableHeight = maxScale / 2
        
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        let easedProgress = easeInOutCubic(Double(animationProgress))
        let exactPosition = CGFloat(easedProgress) * CGFloat(totalPoints - 1)
        let currentIndex = Int(floor(exactPosition))
        let fraction = exactPosition - CGFloat(currentIndex)
        
        var points: [CGPoint] = []
        for i in 0...min(currentIndex, totalPoints - 1) {
            let x = CGFloat(i) * stepX
            let y = (height / 2) - (smoothTicks[i] * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        if currentIndex < totalPoints - 1 && fraction > 0 {
            let currentTick = smoothTicks[currentIndex]
            let nextTick = smoothTicks[currentIndex + 1]
            let interpolatedTick = currentTick + (nextTick - currentTick) * fraction
            let x = exactPosition * stepX
            let y = (height / 2) - (interpolatedTick * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        guard points.count > 1 else { return AnyView(EmptyView()) }
        
        return AnyView(
            ZStack {
                // Fill gradient
                Path { path in
                    path.move(to: CGPoint(x: points[0].x, y: height / 2))
                    for point in points { path.addLine(to: point) }
                    path.addLine(to: CGPoint(x: points.last!.x, y: height / 2))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [accentColor.opacity(0.4), accentColor.opacity(0.1), accentColor.opacity(0)],
                        startPoint: isProfitable ? .top : .bottom,
                        endPoint: isProfitable ? .bottom : .top
                    )
                )
                .frame(width: width, height: height)
                
                // Smooth line
                Path { path in
                    path.move(to: points[0])
                    for i in 1..<points.count {
                        path.addLine(to: points[i])
                    }
                }
                .stroke(
                    LinearGradient(colors: [accentColor.opacity(0.5), accentColor], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: accentColor.opacity(0.6), radius: 8)
                .frame(width: width, height: height)
                
                // End dot
                if let lastPoint = points.last {
                    ZStack {
                        Circle().fill(accentColor.opacity(0.3)).frame(width: 20, height: 20).blur(radius: 6)
                        Circle().fill(accentColor).frame(width: 12, height: 12).shadow(color: accentColor, radius: 8)
                    }
                    .position(x: lastPoint.x, y: lastPoint.y)
                    .frame(width: width, height: height)
                }
            }
            .drawingGroup()
        )
    }
    
    private func interpolatedTicks(targetCount: Int) -> [CGFloat] {
        guard tickHistory.count > 1 else { return tickHistory }
        var result: [CGFloat] = []
        let sourceCount = tickHistory.count
        for i in 0..<targetCount {
            let t = CGFloat(i) / CGFloat(targetCount - 1)
            let sourceIndex = t * CGFloat(sourceCount - 1)
            let lowerIndex = Int(floor(sourceIndex))
            let upperIndex = min(lowerIndex + 1, sourceCount - 1)
            let fraction = sourceIndex - CGFloat(lowerIndex)
            let smoothFraction = fraction * fraction * (3 - 2 * fraction)
            let value = tickHistory[lowerIndex] + (tickHistory[upperIndex] - tickHistory[lowerIndex]) * smoothFraction
            result.append(value)
        }
        return result
    }
    
    private func easeInOutCubic(_ t: Double) -> Double {
        return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }
}

// MARK: - TikTok Native Replay Clip View (9:16 format) - Clean Gradient Style
struct TikTokReplayClipView: View {
    let trade: TradeRecapRecord
    let tickHistory: [CGFloat]
    let markers: [ChartMarker]
    let accentColor: Color
    let isProfitable: Bool
    let animationProgress: CGFloat
    let profileImage: UIImage?
    
    private var pnlPercent: Double {
        guard trade.betAmount > 0 else { return 0 }
        return (trade.totalPnl / trade.betAmount) * 100
    }
    
    private var displayUsername: String {
        trade.username ?? "Hit Trader"
    }
    
    // Animation phases
    private var introProgress: Double {
        if animationProgress < 0.20 { return easeOutCubic(animationProgress / 0.20) }
        return 1.0
    }
    
    private var numberProgress: Double {
        if animationProgress < 0.20 { return 0 }
        if animationProgress < 0.50 { return easeOutCubic((animationProgress - 0.20) / 0.30) }
        return 1.0
    }
    
    private var footerProgress: Double {
        if animationProgress < 0.60 { return 0 }
        return easeOutCubic((animationProgress - 0.60) / 0.40)
    }
    
    // Animated PNL value (counts up)
    private var displayPNL: Double {
        return trade.totalPnl * numberProgress
    }
    
    var body: some View {
        ZStack {
            // Premium gradient background
            Color.black
            
            Image("gradient-1972")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 1080, height: 1920)
                .clipped()
            
            // Darkening overlay for depth
            LinearGradient(
                colors: [
                    Color.black.opacity(0.5),
                    Color.black.opacity(0.2),
                    Color.black.opacity(0.6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            
            VStack(spacing: 0) {
                // Header: Logo + User
                HStack {
                    Image("logo1")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 70)
                    
                    Spacer()
                    
                    HStack(spacing: 16) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(displayUsername)
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            
                            Text(trade.referralLink ?? "hit.one")
                                .font(.system(size: 18, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        
                        if let image = profileImage {
                            Image(uiImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 2))
                        } else {
                            Circle()
                                .fill(Color.white.opacity(0.15))
                                .frame(width: 60, height: 60)
                                .overlay(
                                    Text(String(displayUsername.prefix(1)).uppercased())
                                        .font(.system(size: 24, weight: .black, design: .rounded))
                                        .foregroundColor(.white)
                                )
                        }
                    }
                }
                .padding(.horizontal, 48)
                .padding(.top, 80)
                .opacity(introProgress)
                
                Spacer()
                
                // PNL Display - upper center
                pnlDisplay
                    .opacity(numberProgress > 0 ? 1 : 0)
                    .scaleEffect(0.6 + 0.4 * numberProgress)
                
                // Chart - below PNL, no overlap
                if numberProgress > 0 && tickHistory.count > 1 {
                    chartSection
                        .frame(height: 350)
                        .padding(.horizontal, 32)
                        .padding(.top, 40)
                        .opacity(0.7 + 0.3 * numberProgress)
                }
                
                Spacer()
                
                // Trade info at bottom - creative design
                if footerProgress > 0 {
                    tradeInfoFooter
                        .padding(.horizontal, 48)
                        .padding(.bottom, 100)
                        .opacity(footerProgress)
                        .offset(y: 30 * (1 - footerProgress))
                }
            }
        }
        .frame(width: 1080, height: 1920)
    }
    
    // MARK: - Chart Section
    private var chartSection: some View {
        GeometryReader { geo in
            smoothChartLine(width: geo.size.width, height: geo.size.height)
        }
    }
    
    private func smoothChartLine(width: CGFloat, height: CGFloat) -> some View {
        let smoothTicks = interpolatedTicks(targetCount: 150)
        guard smoothTicks.count > 1 else { return AnyView(EmptyView()) }
        
        let totalPoints = smoothTicks.count
        let padding: CGFloat = 20
        let chartWidth = width - (padding * 2)
        let stepX = chartWidth / CGFloat(totalPoints - 1)
        
        let minTick = smoothTicks.min() ?? 0
        let maxTick = smoothTicks.max() ?? 0
        let maxScale = height * 0.7
        let availableHeight = maxScale / 2
        
        let maxPositiveScale = maxTick > 0.01 ? availableHeight / maxTick : maxScale
        let maxNegativeScale = minTick < -0.01 ? availableHeight / abs(minTick) : maxScale
        let scaleFactor = min(maxPositiveScale, maxNegativeScale, maxScale)
        
        let exactPosition = CGFloat(numberProgress) * CGFloat(totalPoints - 1)
        let currentIndex = Int(floor(exactPosition))
        let fraction = exactPosition - CGFloat(currentIndex)
        
        var points: [CGPoint] = []
        for i in 0...min(currentIndex, totalPoints - 1) {
            let x = padding + CGFloat(i) * stepX
            let y = (height / 2) - (smoothTicks[i] * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        if currentIndex < totalPoints - 1 && fraction > 0 {
            let currentTick = smoothTicks[currentIndex]
            let nextTick = smoothTicks[currentIndex + 1]
            let interpolatedTick = currentTick + (nextTick - currentTick) * fraction
            let x = padding + exactPosition * stepX
            let y = (height / 2) - (interpolatedTick * scaleFactor)
            points.append(CGPoint(x: x, y: y))
        }
        
        guard points.count > 1 else { return AnyView(EmptyView()) }
        
        return AnyView(
            ZStack {
                // Strong white glow
                Path { path in
                    path.move(to: points[0])
                    if points.count == 2 {
                        path.addLine(to: points[1])
                    } else {
                        for i in 0..<points.count {
                            let p0 = points[max(0, i - 1)]
                            let p1 = points[i]
                            let p2 = points[min(points.count - 1, i + 1)]
                            let p3 = points[min(points.count - 1, i + 2)]
                            if i == 0 { path.move(to: p1) }
                            if i < points.count - 1 {
                                let tension: CGFloat = 0.3
                                path.addCurve(
                                    to: p2,
                                    control1: CGPoint(x: p1.x + (p2.x - p0.x) * tension, y: p1.y + (p2.y - p0.y) * tension),
                                    control2: CGPoint(x: p2.x - (p3.x - p1.x) * tension, y: p2.y - (p3.y - p1.y) * tension)
                                )
                            }
                        }
                    }
                }
                .stroke(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
                .blur(radius: 15)
                
                // Main thick white line
                Path { path in
                    path.move(to: points[0])
                    if points.count == 2 {
                        path.addLine(to: points[1])
                    } else {
                        for i in 0..<points.count {
                            let p0 = points[max(0, i - 1)]
                            let p1 = points[i]
                            let p2 = points[min(points.count - 1, i + 1)]
                            let p3 = points[min(points.count - 1, i + 2)]
                            if i == 0 { path.move(to: p1) }
                            if i < points.count - 1 {
                                let tension: CGFloat = 0.3
                                path.addCurve(
                                    to: p2,
                                    control1: CGPoint(x: p1.x + (p2.x - p0.x) * tension, y: p1.y + (p2.y - p0.y) * tension),
                                    control2: CGPoint(x: p2.x - (p3.x - p1.x) * tension, y: p2.y - (p3.y - p1.y) * tension)
                                )
                            }
                        }
                    }
                }
                .stroke(Color.white, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                
                // End dot
                if let lastPoint = points.last {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.6))
                            .frame(width: 32, height: 32)
                            .blur(radius: 8)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 16, height: 16)
                    }
                    .position(x: lastPoint.x, y: lastPoint.y)
                }
            }
            .drawingGroup()
        )
    }
    
    private func interpolatedTicks(targetCount: Int) -> [CGFloat] {
        guard tickHistory.count > 1 else { return tickHistory }
        var result: [CGFloat] = []
        let sourceCount = tickHistory.count
        for i in 0..<targetCount {
            let t = CGFloat(i) / CGFloat(targetCount - 1)
            let sourceIndex = t * CGFloat(sourceCount - 1)
            let lowerIndex = Int(floor(sourceIndex))
            let upperIndex = min(lowerIndex + 1, sourceCount - 1)
            let fraction = sourceIndex - CGFloat(lowerIndex)
            let smoothFraction = fraction * fraction * (3 - 2 * fraction)
            let value = tickHistory[lowerIndex] + (tickHistory[upperIndex] - tickHistory[lowerIndex]) * smoothFraction
            result.append(value)
        }
        return result
    }
    
    // MARK: - PNL Display
    private var pnlDisplay: some View {
        VStack(spacing: 16) {
            Text(isProfitable ? "YOU WON" : "YOU LOST")
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .tracking(4)
                .foregroundColor(.white.opacity(0.7))
            
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                Text(isProfitable ? "+" : "-")
                    .font(.system(size: 160, weight: .black, design: .rounded))
                    .foregroundColor(accentColor)
                Text("$")
                    .font(.system(size: 160, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                Text(formatPNLAnimated(displayPNL))
                    .font(.system(size: 160, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
            }
            .shadow(color: Color.black.opacity(0.5), radius: 20)
            .shadow(color: accentColor.opacity(0.3), radius: 30)
            
            Text(String(format: "%@%.1f%%", isProfitable ? "+" : "", pnlPercent * numberProgress))
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundColor(accentColor)
                .shadow(color: accentColor.opacity(0.5), radius: 8)
        }
        .padding(.horizontal, 48)
    }
    
    // MARK: - Creative Trade Info Footer
    private var tradeInfoFooter: some View {
        HStack(spacing: 0) {
            // Asset - Large and prominent
            VStack(alignment: .leading, spacing: 8) {
                Text(trade.asset)
                    .font(.system(size: 56, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                
                // Direction badge
                Text(trade.direction.uppercased())
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill((trade.direction.lowercased() == "long" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)).opacity(0.15))
                    )
            }
            
            Spacer()
            
            // Right side - leverage and duration stacked
            VStack(alignment: .trailing, spacing: 12) {
                // Leverage
                HStack(spacing: 8) {
                    Text("LEVERAGE")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    Text("\(trade.leverage)x")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                
                // Duration
                HStack(spacing: 8) {
                    Text("DURATION")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.4))
                    Text(formatDuration(trade.tradeDuration))
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
            }
        }
    }
    
    // MARK: - Helpers
    private func easeOutCubic(_ t: Double) -> Double { 1 - pow(1 - t, 3) }
    
    private func formatPNLAnimated(_ value: Double) -> String {
        let absValue = abs(value)
        if absValue >= 1000 { return String(format: "%.0f", absValue) }
        else if absValue >= 100 { return String(format: "%.0f", absValue) }
        else { return String(format: "%.2f", absValue) }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let totalSeconds = Int(duration)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
}
#endif

