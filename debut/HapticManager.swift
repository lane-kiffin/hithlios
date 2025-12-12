import SwiftUI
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
    
    // MARK: - Error
    /// Error notification for failures
    func error() {
        notification.notificationOccurred(.error)
    }
}
