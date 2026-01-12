#if !WIDGET_EXTENSION
import Foundation
import SwiftUI
import Combine

// MARK: - Streak Manager
// Tracks daily login streaks using UserDefaults (no backend required)
class StreakManager: ObservableObject {
    static let shared = StreakManager()
    
    // UserDefaults keys
    private let lastLoginDateKey = "streak_lastLoginDate"
    private let currentStreakKey = "streak_currentStreak"
    private let longestStreakKey = "streak_longestStreak"
    private let monthPunchesKey = "streak_monthPunches"  // Array of day numbers punched this month
    private let monthYearKey = "streak_monthYear"  // "2024-01" format to track current month
    private let hasShownTodayKey = "streak_hasShownToday"
    private let totalDaysKey = "streak_totalDays"
    
    // Published state
    @Published var currentStreak: Int = 0
    @Published var longestStreak: Int = 0
    @Published var monthPunches: Set<Int> = []  // Day numbers (1-31) punched this month
    @Published var shouldShowPunchCard: Bool = false
    @Published var totalDaysPlayed: Int = 0
    @Published var isNewDay: Bool = false
    
    private let calendar = Calendar.current
    private let defaults = UserDefaults.standard
    
    private init() {
        loadState()
    }
    
    // MARK: - Load State
    private func loadState() {
        currentStreak = defaults.integer(forKey: currentStreakKey)
        longestStreak = defaults.integer(forKey: longestStreakKey)
        totalDaysPlayed = defaults.integer(forKey: totalDaysKey)
        
        // Load month punches
        if let punchArray = defaults.array(forKey: monthPunchesKey) as? [Int] {
            monthPunches = Set(punchArray)
        }
        
        // Check if we need to reset month punches (new month started)
        checkMonthReset()
    }
    
    // MARK: - Check and Record Login
    // Call this when user signs in or app becomes active
    // Returns true if this is the first login of the day (should show punch card)
    @discardableResult
    func recordLogin() -> Bool {
        let today = calendar.startOfDay(for: Date())
        let lastLoginDate = defaults.object(forKey: lastLoginDateKey) as? Date
        let lastShownDate = defaults.object(forKey: hasShownTodayKey) as? Date
        
        // Check if we already showed the punch card today
        if let lastShown = lastShownDate, calendar.isDate(lastShown, inSameDayAs: today) {
            isNewDay = false
            shouldShowPunchCard = false
            return false
        }
        
        // This is a new day!
        isNewDay = true
        
        // Check month reset
        checkMonthReset()
        
        // Calculate streak
        if let lastLogin = lastLoginDate {
            let lastLoginDay = calendar.startOfDay(for: lastLogin)
            let daysBetween = calendar.dateComponents([.day], from: lastLoginDay, to: today).day ?? 0
            
            if daysBetween == 1 {
                // Consecutive day - increment streak
                currentStreak += 1
            } else if daysBetween > 1 {
                // Streak broken - reset to 1
                currentStreak = 1
            }
            // daysBetween == 0 means same day (shouldn't happen due to earlier check)
        } else {
            // First ever login
            currentStreak = 1
        }
        
        // Update longest streak
        if currentStreak > longestStreak {
            longestStreak = currentStreak
        }
        
        // Increment total days
        totalDaysPlayed += 1
        
        // Punch today's card (day of month: 1-31)
        let todayDay = calendar.component(.day, from: today)
        monthPunches.insert(todayDay)
        
        // Save state
        defaults.set(today, forKey: lastLoginDateKey)
        defaults.set(today, forKey: hasShownTodayKey)
        defaults.set(currentStreak, forKey: currentStreakKey)
        defaults.set(longestStreak, forKey: longestStreakKey)
        defaults.set(totalDaysPlayed, forKey: totalDaysKey)
        defaults.set(Array(monthPunches), forKey: monthPunchesKey)
        
        // Save current month-year
        let monthYear = currentMonthYear()
        defaults.set(monthYear, forKey: monthYearKey)
        
        shouldShowPunchCard = true
        return true
    }
    
    // MARK: - Check Month Reset
    private func checkMonthReset() {
        let currentMonth = currentMonthYear()
        
        // Check if we have a stored month
        if let storedMonth = defaults.string(forKey: monthYearKey) {
            // If different month, reset punches
            if storedMonth != currentMonth {
                monthPunches = []
                defaults.set(currentMonth, forKey: monthYearKey)
                defaults.set([Int](), forKey: monthPunchesKey)
            }
        } else {
            // First time - set month
            defaults.set(currentMonth, forKey: monthYearKey)
        }
    }
    
    // MARK: - Month/Year String
    private func currentMonthYear() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"
        return formatter.string(from: Date())
    }
    
    // MARK: - Current Month Name
    var currentMonthName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter.string(from: Date()).uppercased()
    }
    
    // MARK: - Days in Current Month
    var daysInCurrentMonth: Int {
        let range = calendar.range(of: .day, in: .month, for: Date())
        return range?.count ?? 30
    }
    
    // MARK: - First Weekday of Month (0 = Sunday)
    var firstWeekdayOfMonth: Int {
        var components = calendar.dateComponents([.year, .month], from: Date())
        components.day = 1
        guard let firstDay = calendar.date(from: components) else { return 0 }
        return calendar.component(.weekday, from: firstDay) - 1  // 0 = Sunday
    }
    
    // MARK: - Today's Day Number
    var todayDayNumber: Int {
        calendar.component(.day, from: Date())
    }
    
    // MARK: - Dismiss Punch Card
    func dismissPunchCard() {
        shouldShowPunchCard = false
    }
    
    // MARK: - Check Day Status
    func isDayPunched(_ dayNumber: Int) -> Bool {
        monthPunches.contains(dayNumber)
    }
    
    func isDayMissed(_ dayNumber: Int) -> Bool {
        // A day is "missed" if it's before today and wasn't punched
        return dayNumber < todayDayNumber && !monthPunches.contains(dayNumber)
    }
    
    func isDayFuture(_ dayNumber: Int) -> Bool {
        return dayNumber > todayDayNumber
    }
    
    func isDayToday(_ dayNumber: Int) -> Bool {
        return dayNumber == todayDayNumber
    }
    
    // MARK: - Month Stats
    var daysLoggedThisMonth: Int {
        monthPunches.count
    }
    
    var daysMissedThisMonth: Int {
        max(0, todayDayNumber - 1 - monthPunches.filter { $0 < todayDayNumber }.count)
    }
    
    // MARK: - Get Streak Emoji
    var streakEmoji: String {
        switch currentStreak {
        case 1: return "🌱"
        case 2: return "🌿"
        case 3: return "🌳"
        case 4...6: return "🔥"
        case 7...13: return "⚡️"
        case 14...29: return "💎"
        case 30...59: return "👑"
        case 60...99: return "🏆"
        default: return "🌟"
        }
    }
    
    // MARK: - Get Streak Message
    var streakMessage: String {
        switch currentStreak {
        case 1: return "Welcome back!"
        case 2: return "2 days strong!"
        case 3: return "Hat trick!"
        case 4: return "On a roll!"
        case 5: return "High five!"
        case 6: return "Almost a week!"
        case 7: return "Perfect week! 🎉"
        case 8...13: return "Unstoppable!"
        case 14: return "Two weeks! 💪"
        case 15...20: return "Legend status!"
        case 21: return "Three weeks!"
        case 22...29: return "Almost a month!"
        case 30: return "30 day warrior! 🏅"
        case 31...59: return "Dedicated trader!"
        case 60: return "Two months! 🎖️"
        case 61...89: return "True champion!"
        case 90: return "90 days! 👑"
        case 91...99: return "Elite status!"
        case 100: return "💯 DAYS!"
        default: return "Legendary!"
        }
    }
    
    // MARK: - Is Month Perfect (no missed days so far)
    var isMonthPerfect: Bool {
        // All days up to today have been punched
        for day in 1..<todayDayNumber {
            if !monthPunches.contains(day) {
                return false
            }
        }
        return monthPunches.contains(todayDayNumber)
    }
    
    // MARK: - Reset (for testing)
    func resetStreak() {
        defaults.removeObject(forKey: lastLoginDateKey)
        defaults.removeObject(forKey: currentStreakKey)
        defaults.removeObject(forKey: longestStreakKey)
        defaults.removeObject(forKey: monthPunchesKey)
        defaults.removeObject(forKey: monthYearKey)
        defaults.removeObject(forKey: hasShownTodayKey)
        defaults.removeObject(forKey: totalDaysKey)
        
        currentStreak = 0
        longestStreak = 0
        monthPunches = []
        totalDaysPlayed = 0
        shouldShowPunchCard = false
        isNewDay = false
    }
}
#endif

