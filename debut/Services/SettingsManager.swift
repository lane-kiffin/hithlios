import SwiftUI
import Combine

// MARK: - Notification Names
extension Notification.Name {
    static let iPadLandscapeModeChanged = Notification.Name("iPadLandscapeModeChanged")
}

// MARK: - Settings Manager
/// Centralized settings and preferences management
/// Uses UserDefaults for persistence
class SettingsManager: ObservableObject {
    static let shared = SettingsManager()
    
    private let defaults = UserDefaults.standard
    
    // MARK: - Keys
    private enum Keys {
        static let hapticsEnabled = "settings.hapticsEnabled"
        static let soundEnabled = "settings.soundEnabled"
        static let lastBetAmount = "settings.lastBetAmount"
        static let preferredLeverage = "settings.preferredLeverage"
        static let theme = "settings.theme"
        static let hasSeenOnboarding = "settings.hasSeenOnboarding"
        static let autoCloseEnabled = "settings.autoCloseEnabled"
        static let takeProfit = "settings.takeProfit"
        static let stopLoss = "settings.stopLoss"
        // Original SettingsView keys (kept for compatibility)
        static let pushNotificationsEnabled = "pushNotificationsEnabled"
        static let liveActivitiesEnabled = "liveActivitiesEnabled"
        static let screenshotToCloseEnabled = "screenshotToCloseEnabled"
        static let pullToSpinEnabled = "settings.pullToSpinEnabled"
        static let proModeEnabled = "settings.proModeEnabled"
        // Bet presets
        static let betPresetsUsePercent = "settings.betPresetsUsePercent"
        static let betPreset1 = "settings.betPreset1"
        static let betPreset2 = "settings.betPreset2"
        static let betPreset3 = "settings.betPreset3"
        // iPad landscape mode
        static let iPadLandscapeEnabled = "settings.iPadLandscapeEnabled"
        // Holy Fuck Mode
        static let holyFuckModeEnabled = "settings.holyFuckModeEnabled"
    }
    
    // MARK: - Published Settings (from original SettingsView.swift)
    
    @Published var pushNotificationsEnabled: Bool {
        didSet { defaults.set(pushNotificationsEnabled, forKey: Keys.pushNotificationsEnabled) }
    }
    
    @Published var liveActivitiesEnabled: Bool {
        didSet { defaults.set(liveActivitiesEnabled, forKey: Keys.liveActivitiesEnabled) }
    }
    
    @Published var screenshotToCloseEnabled: Bool {
        didSet { defaults.set(screenshotToCloseEnabled, forKey: Keys.screenshotToCloseEnabled) }
    }
    
    @Published var pullToSpinEnabled: Bool {
        didSet { defaults.set(pullToSpinEnabled, forKey: Keys.pullToSpinEnabled) }
    }
    
    @Published var proModeEnabled: Bool {
        didSet { defaults.set(proModeEnabled, forKey: Keys.proModeEnabled) }
    }
    
    @Published var holyFuckModeEnabled: Bool {
        didSet { defaults.set(holyFuckModeEnabled, forKey: Keys.holyFuckModeEnabled) }
    }
    
    // MARK: - Additional Settings
    
    @Published var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled)
            AppConfig.hapticsEnabled = hapticsEnabled
        }
    }
    
    @Published var soundEnabled: Bool {
        didSet {
            defaults.set(soundEnabled, forKey: Keys.soundEnabled)
        }
    }
    
    @Published var lastBetAmount: Double {
        didSet {
            defaults.set(lastBetAmount, forKey: Keys.lastBetAmount)
        }
    }
    
    @Published var preferredLeverage: Int {
        didSet {
            defaults.set(preferredLeverage, forKey: Keys.preferredLeverage)
        }
    }
    
    @Published var hasSeenOnboarding: Bool {
        didSet {
            defaults.set(hasSeenOnboarding, forKey: Keys.hasSeenOnboarding)
        }
    }
    
    @Published var autoCloseEnabled: Bool {
        didSet {
            defaults.set(autoCloseEnabled, forKey: Keys.autoCloseEnabled)
        }
    }
    
    @Published var takeProfit: Double? {
        didSet {
            if let value = takeProfit {
                defaults.set(value, forKey: Keys.takeProfit)
            } else {
                defaults.removeObject(forKey: Keys.takeProfit)
            }
        }
    }
    
    @Published var stopLoss: Double? {
        didSet {
            if let value = stopLoss {
                defaults.set(value, forKey: Keys.stopLoss)
            } else {
                defaults.removeObject(forKey: Keys.stopLoss)
            }
        }
    }
    
    // MARK: - Bet Preset Settings
    
    /// If true, presets are percentages of balance (e.g., 25%, 50%, 100%)
    /// If false, presets are fixed dollar amounts (e.g., $10, $50, $100)
    @Published var betPresetsUsePercent: Bool {
        didSet { defaults.set(betPresetsUsePercent, forKey: Keys.betPresetsUsePercent) }
    }
    
    /// First preset value (either dollar amount or percentage based on betPresetsUsePercent)
    @Published var betPreset1: Double {
        didSet { defaults.set(betPreset1, forKey: Keys.betPreset1) }
    }
    
    /// Second preset value
    @Published var betPreset2: Double {
        didSet { defaults.set(betPreset2, forKey: Keys.betPreset2) }
    }
    
    /// Third preset value
    @Published var betPreset3: Double {
        didSet { defaults.set(betPreset3, forKey: Keys.betPreset3) }
    }
    
    // MARK: - iPad Settings
    
    /// Enable landscape mode on iPad
    @Published var iPadLandscapeEnabled: Bool {
        didSet {
            defaults.set(iPadLandscapeEnabled, forKey: Keys.iPadLandscapeEnabled)
            // Post notification for orientation update (OrientationManager observes this)
            NotificationCenter.default.post(name: .iPadLandscapeModeChanged, object: nil)
        }
    }
    
    // MARK: - Initialization
    
    private init() {
        // Register defaults for new installs
        defaults.register(defaults: [
            Keys.hapticsEnabled: true,
            Keys.soundEnabled: true,
            Keys.pushNotificationsEnabled: true,
            Keys.liveActivitiesEnabled: false,
            Keys.screenshotToCloseEnabled: true,
            Keys.pullToSpinEnabled: false,
            Keys.proModeEnabled: false,  // Default to beginner-friendly inline controls
            Keys.lastBetAmount: AppConfig.defaultBetAmount,
            Keys.preferredLeverage: 10,
            Keys.hasSeenOnboarding: false,
            Keys.autoCloseEnabled: false,
            Keys.betPresetsUsePercent: false,  // Default to fixed dollar amounts
            Keys.betPreset1: 10.0,   // $10
            Keys.betPreset2: 50.0,   // $50
            Keys.betPreset3: 100.0,  // $100
            Keys.iPadLandscapeEnabled: false,  // Default to portrait on iPad
            Keys.holyFuckModeEnabled: false  // Default to normal mode
        ])
        
        // Load original SettingsView values
        self.pushNotificationsEnabled = defaults.object(forKey: Keys.pushNotificationsEnabled) as? Bool ?? true
        self.liveActivitiesEnabled = defaults.object(forKey: Keys.liveActivitiesEnabled) as? Bool ?? false
        self.screenshotToCloseEnabled = defaults.object(forKey: Keys.screenshotToCloseEnabled) as? Bool ?? true
        self.pullToSpinEnabled = defaults.object(forKey: Keys.pullToSpinEnabled) as? Bool ?? false
        self.proModeEnabled = defaults.object(forKey: Keys.proModeEnabled) as? Bool ?? false
        self.holyFuckModeEnabled = defaults.object(forKey: Keys.holyFuckModeEnabled) as? Bool ?? false
        
        // Load additional values
        self.hapticsEnabled = defaults.bool(forKey: Keys.hapticsEnabled)
        self.soundEnabled = defaults.bool(forKey: Keys.soundEnabled)
        self.lastBetAmount = defaults.double(forKey: Keys.lastBetAmount)
        self.preferredLeverage = defaults.integer(forKey: Keys.preferredLeverage)
        self.hasSeenOnboarding = defaults.bool(forKey: Keys.hasSeenOnboarding)
        self.autoCloseEnabled = defaults.bool(forKey: Keys.autoCloseEnabled)
        
        // Optional values
        if defaults.object(forKey: Keys.takeProfit) != nil {
            self.takeProfit = defaults.double(forKey: Keys.takeProfit)
        } else {
            self.takeProfit = nil
        }
        
        if defaults.object(forKey: Keys.stopLoss) != nil {
            self.stopLoss = defaults.double(forKey: Keys.stopLoss)
        } else {
            self.stopLoss = nil
        }
        
        // Bet preset settings
        self.betPresetsUsePercent = defaults.object(forKey: Keys.betPresetsUsePercent) as? Bool ?? false
        self.betPreset1 = defaults.object(forKey: Keys.betPreset1) as? Double ?? 10.0
        self.betPreset2 = defaults.object(forKey: Keys.betPreset2) as? Double ?? 50.0
        self.betPreset3 = defaults.object(forKey: Keys.betPreset3) as? Double ?? 100.0
        
        // iPad settings
        self.iPadLandscapeEnabled = defaults.object(forKey: Keys.iPadLandscapeEnabled) as? Bool ?? false
        
        // Sync global configs
        AppConfig.hapticsEnabled = self.hapticsEnabled
    }
    
    // MARK: - Reset
    
    /// Reset all settings to defaults
    func resetToDefaults() {
        hapticsEnabled = true
        soundEnabled = true
        pushNotificationsEnabled = true
        liveActivitiesEnabled = false
        screenshotToCloseEnabled = true
        pullToSpinEnabled = false
        proModeEnabled = false
        holyFuckModeEnabled = false
        lastBetAmount = AppConfig.defaultBetAmount
        preferredLeverage = 10
        autoCloseEnabled = false
        takeProfit = nil
        stopLoss = nil
        betPresetsUsePercent = false
        betPreset1 = 10.0
        betPreset2 = 50.0
        betPreset3 = 100.0
        iPadLandscapeEnabled = false
        // Note: hasSeenOnboarding is intentionally not reset
    }
    
    /// Clear all stored data (for logout)
    func clearAll() {
        let keys = [
            Keys.hapticsEnabled,
            Keys.soundEnabled,
            Keys.pushNotificationsEnabled,
            Keys.liveActivitiesEnabled,
            Keys.screenshotToCloseEnabled,
            Keys.pullToSpinEnabled,
            Keys.proModeEnabled,
            Keys.lastBetAmount,
            Keys.preferredLeverage,
            Keys.theme,
            Keys.hasSeenOnboarding,
            Keys.autoCloseEnabled,
            Keys.takeProfit,
            Keys.stopLoss,
            Keys.betPresetsUsePercent,
            Keys.betPreset1,
            Keys.betPreset2,
            Keys.betPreset3,
            Keys.iPadLandscapeEnabled,
            Keys.holyFuckModeEnabled
        ]
        
        for key in keys {
            defaults.removeObject(forKey: key)
        }
    }
}

