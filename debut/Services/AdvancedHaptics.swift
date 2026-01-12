import UIKit
import CoreHaptics

// MARK: - Advanced Haptics Manager
// Custom Core Haptics patterns for signature feedback experiences

class AdvancedHaptics {
    static let shared = AdvancedHaptics()
    
    private var engine: CHHapticEngine?
    private var supportsHaptics: Bool
    
    private init() {
        supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        setupEngine()
    }
    
    // MARK: - Engine Setup
    private func setupEngine() {
        guard supportsHaptics else { return }
        
        do {
            engine = try CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            
            // Handle engine reset
            engine?.resetHandler = { [weak self] in
                do {
                    try self?.engine?.start()
                } catch {
                    print("⚠️ Haptic engine reset failed: \(error)")
                }
            }
            
            // Handle engine stopped
            engine?.stoppedHandler = { [weak self] reason in
                print("⚠️ Haptic engine stopped: \(reason.rawValue)")
                self?.setupEngine()
            }
            
        } catch {
            print("⚠️ Failed to create haptic engine: \(error)")
        }
    }
    
    private func startEngineIfNeeded() {
        guard supportsHaptics, let engine = engine else { return }
        
        do {
            try engine.start()
        } catch {
            print("⚠️ Failed to start haptic engine: \(error)")
        }
    }
    
    // MARK: - Win Pattern
    /// Rising celebration pattern for profitable trades
    func playWinPattern() {
        guard supportsHaptics else {
            // Fallback to basic haptics
            HapticManager.shared.tradeComplete()
            return
        }
        
        startEngineIfNeeded()
        
        var events: [CHHapticEvent] = []
        
        // Rising intensity taps (building excitement)
        for i in 0..<5 {
            let intensity = CHHapticEventParameter(
                parameterID: .hapticIntensity,
                value: Float(i + 1) / 5.0
            )
            let sharpness = CHHapticEventParameter(
                parameterID: .hapticSharpness,
                value: 0.3 + Float(i) * 0.1
            )
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity, sharpness],
                relativeTime: TimeInterval(i) * 0.07
            )
            events.append(event)
        }
        
        // Final sustained celebration
        let finalIntensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: 0.9
        )
        let finalSharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: 0.4
        )
        let sustained = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [finalIntensity, finalSharpness],
            relativeTime: 0.35,
            duration: 0.25
        )
        events.append(sustained)
        
        playPattern(events: events)
    }
    
    // MARK: - Loss Pattern
    /// Heavy, descending pattern for losses
    func playLossPattern() {
        guard supportsHaptics else {
            HapticManager.shared.positionClosed()
            return
        }
        
        startEngineIfNeeded()
        
        var events: [CHHapticEvent] = []
        
        // Heavy initial thud
        let thudIntensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: 1.0
        )
        let thudSharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: 0.2  // Deep, heavy feel
        )
        let thud = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [thudIntensity, thudSharpness],
            relativeTime: 0
        )
        events.append(thud)
        
        // Descending rumble
        let rumbleIntensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: 0.6
        )
        let rumbleSharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: 0.1
        )
        let rumble = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [rumbleIntensity, rumbleSharpness],
            relativeTime: 0.05,
            duration: 0.3
        )
        events.append(rumble)
        
        // Final weak tap
        let finalIntensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: 0.3
        )
        let finalTap = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [finalIntensity, thudSharpness],
            relativeTime: 0.4
        )
        events.append(finalTap)
        
        playPattern(events: events)
    }
    
    // MARK: - Milestone Pattern
    /// Exciting burst pattern for hitting milestones (25%, 50%, 100%, etc.)
    func playMilestonePattern(multiplier: Double) {
        guard supportsHaptics else {
            HapticManager.shared.tradeComplete()
            return
        }
        
        startEngineIfNeeded()
        
        var events: [CHHapticEvent] = []
        
        // Burst count scales with multiplier
        let burstCount = min(8, 3 + Int(multiplier))
        
        // Starburst pattern - radiating taps
        for i in 0..<burstCount {
            let angle = Double(i) * (2.0 * .pi / Double(burstCount))
            let delay = TimeInterval(i) * 0.04
            
            let intensity = CHHapticEventParameter(
                parameterID: .hapticIntensity,
                value: 0.7 + Float(sin(angle)) * 0.3
            )
            let sharpness = CHHapticEventParameter(
                parameterID: .hapticSharpness,
                value: 0.5 + Float(cos(angle)) * 0.2
            )
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity, sharpness],
                relativeTime: delay
            )
            events.append(event)
        }
        
        // Final powerful sustained
        let peakIntensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: min(1.0, 0.6 + Float(multiplier) * 0.2)
        )
        let peakSharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: 0.6
        )
        let peak = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [peakIntensity, peakSharpness],
            relativeTime: TimeInterval(burstCount) * 0.04 + 0.05,
            duration: 0.2
        )
        events.append(peak)
        
        playPattern(events: events)
    }
    
    // MARK: - Slot Lock Pattern
    /// Satisfying click-lock pattern when a slot locks
    func playSlotLockPattern(slotIndex: Int) {
        guard supportsHaptics else {
            HapticManager.shared.slotLock()
            return
        }
        
        startEngineIfNeeded()
        
        var events: [CHHapticEvent] = []
        
        // Quick double-tap lock feel
        // First tap - soft anticipation
        let softIntensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: 0.4
        )
        let softSharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: 0.7
        )
        let soft = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [softIntensity, softSharpness],
            relativeTime: 0
        )
        events.append(soft)
        
        // Second tap - solid lock
        // Intensity increases with each slot (asset -> leverage -> direction)
        let lockIntensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: 0.6 + Float(slotIndex) * 0.15
        )
        let lockSharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: 0.9
        )
        let lock = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [lockIntensity, lockSharpness],
            relativeTime: 0.05
        )
        events.append(lock)
        
        playPattern(events: events)
    }
    
    // MARK: - Spin Start Pattern
    /// Motor-like acceleration pattern when spin begins
    func playSpinStartPattern() {
        guard supportsHaptics else {
            HapticManager.shared.spinStart()
            return
        }
        
        startEngineIfNeeded()
        
        var events: [CHHapticEvent] = []
        
        // Accelerating motor feel
        for i in 0..<6 {
            let progress = Float(i) / 5.0
            
            let intensity = CHHapticEventParameter(
                parameterID: .hapticIntensity,
                value: 0.3 + progress * 0.5
            )
            let sharpness = CHHapticEventParameter(
                parameterID: .hapticSharpness,
                value: 0.2 + progress * 0.4
            )
            
            // Interval gets shorter as speed increases
            let interval = 0.12 - Double(progress) * 0.06
            let totalDelay = (0..<i).map { 0.12 - Double(Float($0) / 5.0) * 0.06 }.reduce(0, +)
            
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity, sharpness],
                relativeTime: totalDelay
            )
            events.append(event)
        }
        
        playPattern(events: events)
    }
    
    // MARK: - PNL Change Proportional Haptic
    /// Haptic intensity proportional to PNL change magnitude
    func playPNLChangeHaptic(percent: Double, isPositive: Bool) {
        guard supportsHaptics else {
            if abs(percent) > 5 {
                HapticManager.shared.selectionChanged()
            }
            return
        }
        
        startEngineIfNeeded()
        
        // Only trigger for significant changes
        guard abs(percent) > 2 else { return }
        
        let normalizedIntensity = min(1.0, abs(percent) / 50.0)
        
        var events: [CHHapticEvent] = []
        
        let intensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: Float(0.3 + normalizedIntensity * 0.7)
        )
        
        // Positive = sharper, lighter feel; Negative = duller, heavier feel
        let sharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: isPositive ? Float(0.5 + normalizedIntensity * 0.4) : Float(0.2)
        )
        
        let event = CHHapticEvent(
            eventType: isPositive ? .hapticTransient : .hapticContinuous,
            parameters: [intensity, sharpness],
            relativeTime: 0,
            duration: isPositive ? 0 : 0.1
        )
        events.append(event)
        
        playPattern(events: events)
    }
    
    // MARK: - Button Press (Enhanced)
    /// Premium button press with nuanced feedback
    func playButtonPress(style: ButtonPressStyle = .standard) {
        guard supportsHaptics else {
            HapticManager.shared.buttonPress()
            return
        }
        
        startEngineIfNeeded()
        
        var events: [CHHapticEvent] = []
        
        switch style {
        case .standard:
            let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5)
            let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)
            events.append(CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity, sharpness],
                relativeTime: 0
            ))
            
        case .primary:
            // Two-tap feel for important actions
            let intensity1 = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4)
            let sharpness1 = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.7)
            events.append(CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity1, sharpness1],
                relativeTime: 0
            ))
            
            let intensity2 = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7)
            let sharpness2 = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
            events.append(CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity2, sharpness2],
                relativeTime: 0.04
            ))
            
        case .destructive:
            // Heavy, warning feel
            let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8)
            let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
            events.append(CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity, sharpness],
                relativeTime: 0
            ))
            
        case .success:
            // Quick, light confirmation
            let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6)
            let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9)
            events.append(CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensity, sharpness],
                relativeTime: 0
            ))
        }
        
        playPattern(events: events)
    }
    
    // MARK: - Countdown Tick
    /// Rhythmic tick for countdown timers
    func playCountdownTick(remaining: Int, total: Int) {
        guard supportsHaptics else {
            if remaining <= 3 {
                HapticManager.shared.selectionChanged()
            }
            return
        }
        
        // Only tick for last few seconds
        guard remaining <= 5 else { return }
        
        startEngineIfNeeded()
        
        // Intensity increases as countdown approaches zero
        let urgency = 1.0 - (Double(remaining) / Double(total))
        
        var events: [CHHapticEvent] = []
        
        let intensity = CHHapticEventParameter(
            parameterID: .hapticIntensity,
            value: Float(0.3 + urgency * 0.5)
        )
        let sharpness = CHHapticEventParameter(
            parameterID: .hapticSharpness,
            value: Float(0.5 + urgency * 0.4)
        )
        
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [intensity, sharpness],
            relativeTime: 0
        )
        events.append(event)
        
        playPattern(events: events)
    }
    
    // MARK: - Helper
    private func playPattern(events: [CHHapticEvent]) {
        guard let engine = engine else { return }
        
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
        } catch {
            print("⚠️ Failed to play haptic pattern: \(error)")
        }
    }
}

// MARK: - Button Press Styles
enum ButtonPressStyle {
    case standard    // Normal buttons
    case primary     // Main CTAs (spin, close position)
    case destructive // Warning actions
    case success     // Confirmations
}

// MARK: - Extended HapticManager Integration
extension HapticManager {
    /// Fine-tuned impact with specific intensity (0.0-1.0)
    func impact(style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred(intensity: intensity)
    }
    
    /// Proportional haptic based on PNL change percentage
    func pnlChangeHaptic(percent: Double) {
        let normalizedIntensity = min(1.0, abs(percent) / 50.0)
        
        if percent > 0 {
            // Lighter, sharper feel for gains
            impact(style: .light, intensity: normalizedIntensity)
        } else {
            // Heavier, deeper feel for losses
            impact(style: .heavy, intensity: normalizedIntensity * 0.7)
        }
    }
}

