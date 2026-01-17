import SwiftUI
import Combine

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
            Keys.autoCloseEnabled: false
        ])
        
        // Load original SettingsView values
        self.pushNotificationsEnabled = defaults.object(forKey: Keys.pushNotificationsEnabled) as? Bool ?? true
        self.liveActivitiesEnabled = defaults.object(forKey: Keys.liveActivitiesEnabled) as? Bool ?? false
        self.screenshotToCloseEnabled = defaults.object(forKey: Keys.screenshotToCloseEnabled) as? Bool ?? true
        self.pullToSpinEnabled = defaults.object(forKey: Keys.pullToSpinEnabled) as? Bool ?? false
        self.proModeEnabled = defaults.object(forKey: Keys.proModeEnabled) as? Bool ?? false
        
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
        lastBetAmount = AppConfig.defaultBetAmount
        preferredLeverage = 10
        autoCloseEnabled = false
        takeProfit = nil
        stopLoss = nil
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
            Keys.stopLoss
        ]
        
        for key in keys {
            defaults.removeObject(forKey: key)
        }
    }
}

