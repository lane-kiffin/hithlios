import SwiftUI

// MARK: - Adaptive Layout System for iPhone/iPad Support
// Provides responsive sizing that scales appropriately across device sizes

/// Device idiom detection
enum DeviceIdiom {
    case phone
    case pad
    
    static var current: DeviceIdiom {
        UIDevice.current.userInterfaceIdiom == .pad ? .pad : .phone
    }
    
    static var isIPad: Bool {
        current == .pad
    }
    
    static var isIPhone: Bool {
        current == .phone
    }
}

/// Adaptive layout configuration
struct AdaptiveLayout {
    
    // MARK: - Screen Info
    
    static var screenWidth: CGFloat {
        UIScreen.main.bounds.width
    }
    
    static var screenHeight: CGFloat {
        UIScreen.main.bounds.height
    }
    
    static var isLandscape: Bool {
        screenWidth > screenHeight
    }
    
    // MARK: - Content Max Widths
    // Prevents content from stretching too wide on iPad
    
    /// Max width for main content area (cards, forms, etc.)
    static var maxContentWidth: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 750 : 680) : .infinity
    }
    
    /// Max width for full-screen modals
    static var maxModalWidth: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 850 : 780) : .infinity
    }
    
    /// Max width for compact content (slots, buttons)
    static var maxCompactWidth: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 600 : 550) : .infinity
    }
    
    /// Max width for charts
    static var maxChartWidth: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 800 : 720) : .infinity
    }
    
    // MARK: - Scale Factor
    // Used to proportionally scale elements based on device
    
    /// Base scale factor for sizing (1.0 for iPhone, ~1.4-1.5 for iPad)
    static var scaleFactor: CGFloat {
        if DeviceIdiom.isIPad {
            // Scale up elements on iPad, but not linearly
            // This provides larger tap targets without making everything huge
            return isLandscape ? 1.35 : 1.45
        }
        return 1.0
    }
    
    /// Smaller scale for fine elements (icons, small text)
    static var fineScaleFactor: CGFloat {
        if DeviceIdiom.isIPad {
            return isLandscape ? 1.2 : 1.25
        }
        return 1.0
    }
    
    /// Larger scale for primary elements (main PNL, big buttons)
    static var prominentScaleFactor: CGFloat {
        if DeviceIdiom.isIPad {
            return isLandscape ? 1.4 : 1.5
        }
        return 1.0
    }
    
    // MARK: - Adaptive Sizing Functions
    
    /// Scale a size value for the current device
    static func scaled(_ value: CGFloat) -> CGFloat {
        value * scaleFactor
    }
    
    /// Scale a size with fine (smaller) scaling
    static func fineScaled(_ value: CGFloat) -> CGFloat {
        value * fineScaleFactor
    }
    
    /// Scale a size with prominent (larger) scaling
    static func prominentScaled(_ value: CGFloat) -> CGFloat {
        value * prominentScaleFactor
    }
    
    // MARK: - Padding & Spacing
    
    /// Standard horizontal padding
    static var horizontalPadding: CGFloat {
        DeviceIdiom.isIPad ? 40 : 20
    }
    
    /// Large horizontal padding for cards
    static var cardPadding: CGFloat {
        DeviceIdiom.isIPad ? 32 : 20
    }
    
    /// Spacing between elements
    static var standardSpacing: CGFloat {
        DeviceIdiom.isIPad ? 18 : 12
    }
    
    /// Larger spacing for sections
    static var sectionSpacing: CGFloat {
        DeviceIdiom.isIPad ? 28 : 16
    }
    
    // MARK: - Slot Machine Specific
    
    /// Slot container width
    static var slotWidth: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 160 : 155) : 100
    }
    
    /// Slot container height
    static var slotHeight: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 110 : 105) : 75
    }
    
    /// Slot font size for values
    static var slotValueFontSize: CGFloat {
        DeviceIdiom.isIPad ? 28 : 20
    }
    
    /// Slot title font size
    static var slotTitleFontSize: CGFloat {
        DeviceIdiom.isIPad ? 13 : 10
    }
    
    // MARK: - Button Sizes
    
    /// Main action button size (spin button)
    static var mainButtonSize: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 150 : 145) : 100
    }
    
    /// Standard button height
    static var buttonHeight: CGFloat {
        DeviceIdiom.isIPad ? 60 : 44
    }
    
    /// Close button frame size
    static var closeButtonSize: CGFloat {
        DeviceIdiom.isIPad ? 52 : 40
    }
    
    // MARK: - Chart Sizes
    
    /// Chart card height - made larger for better visibility during live trades
    static var chartHeight: CGFloat {
        DeviceIdiom.isIPad ? (isLandscape ? 480 : 450) : 340
    }
    
    /// PNL display font size (main number)
    static var pnlFontSize: CGFloat {
        DeviceIdiom.isIPad ? 60 : 42
    }
    
    /// PNL percent font size
    static var pnlPercentFontSize: CGFloat {
        DeviceIdiom.isIPad ? 24 : 18
    }
    
    // MARK: - Typography
    
    /// Header title font size
    static var headerTitleSize: CGFloat {
        DeviceIdiom.isIPad ? 24 : 18
    }
    
    /// Section title font size
    static var sectionTitleSize: CGFloat {
        DeviceIdiom.isIPad ? 20 : 16
    }
    
    /// Body text font size
    static var bodyTextSize: CGFloat {
        DeviceIdiom.isIPad ? 17 : 14
    }
    
    /// Caption/small text font size
    static var captionTextSize: CGFloat {
        DeviceIdiom.isIPad ? 14 : 11
    }
    
    /// Tiny text (labels, tags) font size
    static var tinyTextSize: CGFloat {
        DeviceIdiom.isIPad ? 12 : 9
    }
    
    // MARK: - Corner Radii
    
    /// Standard corner radius for cards
    static var cardCornerRadius: CGFloat {
        DeviceIdiom.isIPad ? 32 : 24
    }
    
    /// Button corner radius
    static var buttonCornerRadius: CGFloat {
        DeviceIdiom.isIPad ? 18 : 14
    }
    
    /// Small element corner radius
    static var smallCornerRadius: CGFloat {
        DeviceIdiom.isIPad ? 16 : 12
    }
}

// MARK: - View Modifiers for Adaptive Layout

extension View {
    /// Centers content with max width constraint for iPad
    func adaptiveFrame(maxWidth: CGFloat = AdaptiveLayout.maxContentWidth) -> some View {
        self
            .frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity) // Centers within parent
    }
    
    /// Applies max width for modal/full screen content
    func adaptiveModalFrame() -> some View {
        self
            .frame(maxWidth: AdaptiveLayout.maxModalWidth)
            .frame(maxWidth: .infinity)
    }
    
    /// Horizontal padding that adapts to device
    func adaptivePadding() -> some View {
        self.padding(.horizontal, AdaptiveLayout.horizontalPadding)
    }
    
    /// Card-style padding that adapts to device
    func adaptiveCardPadding() -> some View {
        self.padding(AdaptiveLayout.cardPadding)
    }
}

// MARK: - Adaptive Font Modifier

struct AdaptiveFont: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    
    func body(content: Content) -> some View {
        content
            .font(.system(size: AdaptiveLayout.fineScaled(size), weight: weight, design: design))
    }
}

extension View {
    /// Creates an adaptive font that scales for iPad
    func adaptiveFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(AdaptiveFont(size: size, weight: weight, design: design))
    }
}

// MARK: - Preview Helper

#Preview("Adaptive Layout Test") {
    VStack(spacing: 20) {
        Text("Device: \(DeviceIdiom.isIPad ? "iPad" : "iPhone")")
            .font(.headline)
        
        Text("Scale Factor: \(AdaptiveLayout.scaleFactor, specifier: "%.2f")")
        
        Text("Screen: \(Int(AdaptiveLayout.screenWidth)) x \(Int(AdaptiveLayout.screenHeight))")
        
        RoundedRectangle(cornerRadius: AdaptiveLayout.cardCornerRadius)
            .fill(Color.blue.opacity(0.3))
            .frame(width: AdaptiveLayout.slotWidth, height: AdaptiveLayout.slotHeight)
            .overlay(
                Text("Slot Size")
                    .adaptiveFont(size: 14, weight: .bold)
            )
        
        Circle()
            .fill(Color.green.opacity(0.3))
            .frame(width: AdaptiveLayout.mainButtonSize, height: AdaptiveLayout.mainButtonSize)
            .overlay(
                Text("Button")
                    .adaptiveFont(size: 14, weight: .bold)
            )
    }
    .padding()
}











