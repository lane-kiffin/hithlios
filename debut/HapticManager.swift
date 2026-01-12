import UIKit

class HapticManager {
    static let shared = HapticManager()
    
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let notification = UINotificationFeedbackGenerator()
    private let selection = UISelectionFeedbackGenerator()
    
    private init() {
        // Prepare generators for faster response
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        rigidImpact.prepare()
        softImpact.prepare()
        notification.prepare()
        selection.prepare()
    }
    
    // MARK: - Spin Start
    /// Heavy impact when user starts spinning
    func spinStart() {
        heavyImpact.impactOccurred(intensity: 1.0)
    }
    
    // MARK: - Slot Lock
    /// Rigid impact when a slot locks into place
    func slotLock() {
        rigidImpact.impactOccurred(intensity: 0.9)
    }
    
    // MARK: - Slot Reveal
    /// Medium impact with slight delay feel when revealing
    func slotReveal() {
        mediumImpact.impactOccurred(intensity: 0.8)
    }
    
    // MARK: - Trade Complete
    /// Success notification when trade is fully locked
    func tradeComplete() {
        notification.notificationOccurred(.success)
    }
    
    // MARK: - Position Closed
    /// Warning notification when position is closed
    func positionClosed() {
        notification.notificationOccurred(.warning)
    }
    
    // MARK: - Reveal Complete
    /// Success notification when all slots are revealed
    func revealComplete() {
        notification.notificationOccurred(.success)
    }
    
    // MARK: - Selection Change
    /// Light feedback for UI selections (bet amount, etc)
    func selectionChanged() {
        selection.selectionChanged()
    }
    
    // MARK: - Button Press
    /// Soft impact for button presses
    func buttonPress() {
        softImpact.impactOccurred(intensity: 0.6)
    }
    
    // MARK: - Light Tap
    /// Light impact for subtle feedback
    func lightTap() {
        lightImpact.impactOccurred(intensity: 0.5)
    }
    
    // MARK: - Error
    /// Error notification for failures
    func error() {
        notification.notificationOccurred(.error)
    }
    
    // MARK: - Dynamic Impact
    /// Dynamic impact with selectable style and intensity
    func impact(style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: Double = 1.0) {
        let clampedIntensity = min(1.0, max(0.0, intensity))
        switch style {
        case .light:
            lightImpact.impactOccurred(intensity: clampedIntensity)
        case .medium:
            mediumImpact.impactOccurred(intensity: clampedIntensity)
        case .heavy:
            heavyImpact.impactOccurred(intensity: clampedIntensity)
        case .rigid:
            rigidImpact.impactOccurred(intensity: clampedIntensity)
        case .soft:
            softImpact.impactOccurred(intensity: clampedIntensity)
        @unknown default:
            mediumImpact.impactOccurred(intensity: clampedIntensity)
        }
    }
}
