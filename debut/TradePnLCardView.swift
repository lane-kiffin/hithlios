import SwiftUI
import PhotosUI
import UIKit

// MARK: - Trade P&L Card View
// Shareable single trade card with custom background support

struct TradePnLCardView: View {
    @Environment(\.dismiss) var dismiss

    // MARK: - Trade Data
    let asset: String
    let direction: String
    let leverage: String
    let entryPrice: Double
    let exitPrice: Double?  // Optional for live trades
    let positionSize: Double
    let pnlAmount: Double
    let pnlPercent: Double
    let duration: TimeInterval
    let username: String
    let isLive: Bool  // True when sharing an active trade

    private var initialBackground: UIImage?

    // MARK: - State
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var backgroundImage: UIImage?
    @State private var isExporting = false
    @State private var showExportSuccess = false
    @State private var showShareSheet = false
    @State private var exportedImage: UIImage?
    @State private var cardScale: CGFloat = 0.95
    @State private var cardOpacity: Double = 0
    @State private var selectedBackdropIndex: Int = 0

    // Available backdrop images
    private let backdropOptions = ["test-backdrop", "pnl-backdrop-1", "pnl-backdrop-2", "pnl-backdrop-3", "pnl-backdrop-4", "pnl-backdrop-5", "pnl-backdrop-6", "pnl-backdrop-7"]

    // MARK: - Computed
    private var isProfitable: Bool { pnlAmount >= 0 }
    private var accentColor: Color {
        isProfitable ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }

    init(
        asset: String = "BTC",
        direction: String = "LONG",
        leverage: String = "20x",
        entryPrice: Double = 104250.50,
        exitPrice: Double? = 105890.25,
        positionSize: Double = 50.00,
        pnlAmount: Double = 157.35,
        pnlPercent: Double = 31.47,
        duration: TimeInterval = 245,
        username: String = "@Comfortloot",
        initialBackground: UIImage? = nil,
        isLive: Bool = false
    ) {
        self.asset = asset
        self.direction = direction
        self.leverage = leverage
        self.entryPrice = entryPrice
        self.exitPrice = exitPrice
        self.positionSize = positionSize
        self.pnlAmount = pnlAmount
        self.pnlPercent = pnlPercent
        self.duration = duration
        self.username = username
        self.isLive = isLive
        self.initialBackground = initialBackground
        // Set initial background state - default to test-backdrop if not provided
        if let bg = initialBackground {
            _backgroundImage = State(initialValue: bg)
        } else if let defaultBg = UIImage(named: "test-backdrop") {
            _backgroundImage = State(initialValue: defaultBg)
            _selectedBackdropIndex = State(initialValue: 0) // test-backdrop is first in array
        }
    }

    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header with controls
                headerControls
                    .padding(.top, 10)

                Spacer()

                // The shareable card
                shareableCard
                    .scaleEffect(cardScale)
                    .opacity(cardOpacity)
                    .padding(.horizontal, 20)

                // Backdrop selector
                backdropSelector
                    .padding(.top, 16)

                Spacer()

                // Bottom controls
                bottomControls
                    .padding(.bottom, 40)
            }

            // Export success overlay
            if showExportSuccess {
                exportSuccessOverlay
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.1)) {
                cardScale = 1.0
                cardOpacity = 1.0
            }
        }
        .onChange(of: selectedPhoto) { oldValue, newItem in
            Task {
                await loadSelectedImage(from: newItem)
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if let image = exportedImage {
                ShareSheet(items: [image]) { completed in
                    showShareSheet = false
                    isExporting = false
                    if completed {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                            showExportSuccess = true
                        }
                        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            withAnimation {
                                showExportSuccess = false
                            }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: - Header Controls
    private var headerControls: some View {
        HStack {
            Button(action: {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                dismiss()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }

            Spacer()

            Text("PnL Card")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            Spacer()

            // Photo picker for background
            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Shareable Card (this gets exported)
    private var shareableCard: some View {
        ZStack {
            // Background layer
            RoundedRectangle(cornerRadius: 32)
                .fill(Color.black)
                .overlay(
                    Group {
                        if let bgImage = backgroundImage {
                            Image(uiImage: bgImage)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            // Default gradient
                            LinearGradient(
                                colors: [
                                    Color(red: 0.1, green: 0.1, blue: 0.15),
                                    Color(red: 0.05, green: 0.05, blue: 0.1)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        }
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 32))

            // Dark overlay for readability
            RoundedRectangle(cornerRadius: 32)
                .fill(Color.black.opacity(backgroundImage != nil ? 0.6 : 0.3))

            // Content
            VStack(spacing: 0) {
                // Top: Logo & branding
                HStack {
                    Image("HitOne-Logo-White")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 24)

                    Spacer()

                    Text(username)
                        .font(.custom("SFCompactDisplay-Semibold", size: 13))
                        .foregroundColor(.white.opacity(0.7))
                        .tracking(0.5)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)

                Spacer().frame(height: 24)

                // Trade badges (show ??? for live trades since user doesn't know yet)
                HStack(spacing: 8) {
                    TradeBadge(text: isLive ? "???" : asset, color: Color(red: 1.0, green: 0.6, blue: 0.2))
                    TradeBadge(text: isLive ? "???" : direction, color: isLive ? Color.white.opacity(0.5) : (direction == "LONG" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)))
                    TradeBadge(text: isLive ? "???" : leverage, color: Color(red: 1.0, green: 0.85, blue: 0.3))
                }

                Spacer().frame(height: 28)

                // Hero P&L
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        if isLive {
                            // Live indicator
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(Color.red)
                                    .frame(width: 8, height: 8)
                                Text("LIVE")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .tracking(1)
                            }
                            .foregroundColor(.red)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(Color.red.opacity(0.2))
                            )
                        }
                        
                        Text(isLive ? (isProfitable ? "WINNING" : "LOSING") : (isProfitable ? "PROFIT" : "LOSS"))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .tracking(3)
                            .foregroundColor(accentColor.opacity(0.8))
                    }

                    Text("\(isProfitable ? "+" : "")$\(formatCurrency(pnlAmount))")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .foregroundColor(accentColor)
                        .shadow(color: accentColor.opacity(0.5), radius: 20, x: 0, y: 4)

                    // Percentage pill
                    HStack(spacing: 6) {
                        Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 14, weight: .bold))
                        Text("\(String(format: "%.1f", abs(pnlPercent)))%")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(isProfitable ? .black : .white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(accentColor)
                    )
                }

                Spacer().frame(height: 32)

                // Trade details grid
                HStack(spacing: 16) {
                    TradeDetailItem(label: "Entry", value: "$\(formatPrice(entryPrice))")

                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 1, height: 40)

                    if let price = exitPrice {
                        TradeDetailItem(label: isLive ? "Current" : "Exit", value: "$\(formatPrice(price))")
                    } else {
                        TradeDetailItem(label: "Current", value: "—")
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 1, height: 40)

                    TradeDetailItem(label: "Size", value: "$\(formatCurrency(positionSize))")
                }
                .padding(.horizontal, 24)

                Spacer().frame(height: 20)

                // Duration
                HStack {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.4))
                    Text(formatDuration(duration))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer().frame(height: 24)
            }

            // Border
            RoundedRectangle(cornerRadius: 32)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.2),
                            accentColor.opacity(0.3),
                            Color.white.opacity(0.1)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        }
        .frame(height: 420)
        .shadow(color: accentColor.opacity(0.2), radius: 30, x: 0, y: 15)
    }

    // MARK: - Bottom Controls
    private var bottomControls: some View {
        VStack(spacing: 16) {
            // Background hint
            if backgroundImage == nil {
                HStack(spacing: 8) {
                    Image(systemName: "photo")
                        .font(.system(size: 14))
                    Text("Tap the photo icon to add a background")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                }
                .foregroundColor(.white.opacity(0.4))
            }

            // Download button - saves to photos
            Button(action: downloadCard) {
                HStack(spacing: 12) {
                    if isExporting {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            .scaleEffect(0.9)
                    } else {
                        Image(systemName: "arrow.down.to.line")
                            .font(.system(size: 18, weight: .semibold))
                    }

                    Text(isExporting ? "Saving..." : "Download")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white,
                                    Color.white.opacity(0.9)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .shadow(color: Color.white.opacity(0.2), radius: 20, x: 0, y: 10)
            }
            .disabled(isExporting)
            .padding(.horizontal, 40)
        }
    }

    // MARK: - Backdrop Selector
    private var backdropSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(0..<backdropOptions.count, id: \.self) { index in
                    Button(action: {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.easeOut(duration: 0.2)) {
                            selectedBackdropIndex = index
                            if let img = UIImage(named: backdropOptions[index]) {
                                backgroundImage = img
                            }
                        }
                    }) {
                        ZStack {
                            if let img = UIImage(named: backdropOptions[index]) {
                                Image(uiImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 60, height: 80)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            } else {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.gray.opacity(0.3))
                                    .frame(width: 60, height: 80)
                            }

                            if selectedBackdropIndex == index {
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(accentColor, lineWidth: 3)
                                    .frame(width: 60, height: 80)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Export Success Overlay
    private var exportSuccessOverlay: some View {
        ZStack {
            Color.black.opacity(0.7)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundColor(Color(red: 0.2, green: 0.95, blue: 0.5))

                Text("Saved to Photos!")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            .padding(40)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.black.opacity(0.9))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.5), lineWidth: 2)
                    )
            )
            .transition(.scale.combined(with: .opacity))
        }
        .onTapGesture {
            withAnimation {
                showExportSuccess = false
            }
        }
    }

    // MARK: - Load Image
    private func loadSelectedImage(from item: PhotosPickerItem?) async {
        guard let item = item else { return }

        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            return
        }

        await MainActor.run {
            withAnimation(.easeOut(duration: 0.3)) {
                backgroundImage = image
            }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }

    // MARK: - Download Card (save to photos)
    private func downloadCard() {
        isExporting = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        // Render the card to image
        let renderer = ImageRenderer(content: renderableCard)
        renderer.scale = 3.0 // High quality

        guard let image = renderer.uiImage else {
            isExporting = false
            return
        }

        // Save directly to photo library
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        
        // Show success feedback
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            isExporting = false
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                showExportSuccess = true
            }
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation {
                    showExportSuccess = false
                }
            }
        }
    }
    
    // MARK: - Share Card (show share sheet)
    private func exportCard() {
        isExporting = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        // Render the card to image
        let renderer = ImageRenderer(content: renderableCard)
        renderer.scale = 3.0 // High quality

        guard let image = renderer.uiImage else {
            isExporting = false
            return
        }

        // Store image and show share sheet
        exportedImage = image
        showShareSheet = true
    }

    // MARK: - Renderable Card (for export)
    private var renderableCard: some View {
        ZStack {
            // Background
            RoundedRectangle(cornerRadius: 32)
                .fill(Color.black)
                .overlay(
                    Group {
                        if let bgImage = backgroundImage {
                            Image(uiImage: bgImage)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            LinearGradient(
                                colors: [
                                    Color(red: 0.1, green: 0.1, blue: 0.15),
                                    Color(red: 0.05, green: 0.05, blue: 0.1)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        }
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 32))

            // Overlay
            RoundedRectangle(cornerRadius: 32)
                .fill(Color.black.opacity(backgroundImage != nil ? 0.6 : 0.3))

            // Content (same as shareableCard but without animations)
            VStack(spacing: 0) {
                HStack {
                    Image("HitOne-Logo-White")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 24)

                    Spacer()

                    Text(username)
                        .font(.custom("SFCompactDisplay-Semibold", size: 13))
                        .foregroundColor(.white.opacity(0.7))
                        .tracking(0.5)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)

                Spacer().frame(height: 24)

                HStack(spacing: 8) {
                    TradeBadge(text: isLive ? "???" : asset, color: Color(red: 1.0, green: 0.6, blue: 0.2))
                    TradeBadge(text: isLive ? "???" : direction, color: isLive ? Color.white.opacity(0.5) : (direction == "LONG" ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35)))
                    TradeBadge(text: isLive ? "???" : leverage, color: Color(red: 1.0, green: 0.85, blue: 0.3))
                }

                Spacer().frame(height: 28)

                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        if isLive {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(Color.red)
                                    .frame(width: 8, height: 8)
                                Text("LIVE")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .tracking(1)
                            }
                            .foregroundColor(.red)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.red.opacity(0.2)))
                        }
                        
                        Text(isLive ? (isProfitable ? "WINNING" : "LOSING") : (isProfitable ? "PROFIT" : "LOSS"))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .tracking(3)
                            .foregroundColor(accentColor.opacity(0.8))
                    }

                    Text("\(isProfitable ? "+" : "")$\(formatCurrency(pnlAmount))")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .foregroundColor(accentColor)

                    HStack(spacing: 6) {
                        Image(systemName: isProfitable ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 14, weight: .bold))
                        Text("\(String(format: "%.1f", abs(pnlPercent)))%")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(isProfitable ? .black : .white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(accentColor))
                }

                Spacer().frame(height: 32)

                HStack(spacing: 16) {
                    TradeDetailItem(label: "Entry", value: "$\(formatPrice(entryPrice))")
                    Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1, height: 40)
                    if let price = exitPrice {
                        TradeDetailItem(label: isLive ? "Current" : "Exit", value: "$\(formatPrice(price))")
                    } else {
                        TradeDetailItem(label: "Current", value: "—")
                    }
                    Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1, height: 40)
                    TradeDetailItem(label: "Size", value: "$\(formatCurrency(positionSize))")
                }
                .padding(.horizontal, 24)

                Spacer().frame(height: 20)

                HStack {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.4))
                    Text(formatDuration(duration))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer().frame(height: 24)
            }

            RoundedRectangle(cornerRadius: 32)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.2), accentColor.opacity(0.3), Color.white.opacity(0.1)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        }
        .frame(width: 380, height: 420)
    }

    // MARK: - Formatters
    private func formatCurrency(_ value: Double) -> String {
        let absValue = abs(value)
        if absValue >= 1000 {
            return String(format: "%.2f", value)
        }
        return String(format: "%.2f", value)
    }

    private func formatPrice(_ value: Double) -> String {
        if value >= 1000 {
            return String(format: "%.2f", value)
        } else if value >= 1 {
            return String(format: "%.4f", value)
        } else {
            return String(format: "%.6f", value)
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        if mins > 0 {
            return "\(mins)m \(secs)s"
        }
        return "\(secs)s"
    }

}

// MARK: - Share Sheet Presenter (SwiftUI wrapper)

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    let completion: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            completion(completed)
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Supporting Components

struct TradeBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(color.opacity(0.25))
                    .overlay(
                        Capsule()
                            .stroke(color.opacity(0.5), lineWidth: 1)
                    )
            )
    }
}

struct TradeDetailItem: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.5))

            Text(value)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.9))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Previews

#Preview("Profit Trade") {
    TradePnLCardView(
        asset: "BTC",
        direction: "LONG",
        leverage: "20x",
        entryPrice: 104250.50,
        exitPrice: 105890.25,
        positionSize: 50.00,
        pnlAmount: 157.35,
        pnlPercent: 31.47,
        duration: 245,
        username: "@COMFORTLOOT"
    )
}

#Preview("Loss Trade") {
    TradePnLCardView(
        asset: "ETH",
        direction: "SHORT",
        leverage: "10x",
        entryPrice: 3890.25,
        exitPrice: 3945.80,
        positionSize: 100.00,
        pnlAmount: -142.50,
        pnlPercent: -14.25,
        duration: 180,
        username: "@TRADER123"
    )
}

#Preview("SOL Trade") {
    TradePnLCardView(
        asset: "SOL",
        direction: "LONG",
        leverage: "50x",
        entryPrice: 225.45,
        exitPrice: 248.90,
        positionSize: 25.00,
        pnlAmount: 260.15,
        pnlPercent: 104.06,
        duration: 892,
        username: "@SOLWHALE"
    )
}

#Preview("With Custom Background") {
    TradePnLCardView(
        asset: "BTC",
        direction: "LONG",
        leverage: "50x",
        pnlAmount: 425.80,
        pnlPercent: 85.16,
        username: "@COMFORTLOOT"
    )
}
