import Foundation

// MARK: - Timer Manager
/// Centralized timer/task management for the app
/// Uses structured concurrency (Task) for better lifecycle management
@MainActor
final class TimerManager {
    static let shared = TimerManager()
    
    private var tasks: [String: Task<Void, Never>] = [:]
    
    private init() {}
    
    // MARK: - Timer IDs (type-safe keys)
    enum TimerID {
        static let pnlSync = "pnl-sync"
        static let balanceUpdate = "balance-update"
        static let websocketPing = "websocket-ping"
        static let chartUpdate = "chart-update"
        static let uiUpdate = "ui-update"
        static let liveActivityUpdate = "live-activity-update"
    }
    
    // MARK: - Public API
    
    /// Start a repeating task with the given ID
    /// - Parameters:
    ///   - id: Unique identifier for this timer (use TimerID constants)
    ///   - interval: Time between executions in seconds
    ///   - immediate: If true, runs the action immediately before waiting
    ///   - action: The async action to perform
    /// - Note: Automatically cancels any existing task with the same ID
    func startRepeating(
        _ id: String,
        interval: TimeInterval,
        immediate: Bool = false,
        action: @escaping @Sendable () async -> Void
    ) {
        // Cancel existing task with same ID
        cancel(id)
        
        let task = Task {
            // Run immediately if requested
            if immediate {
                await action()
            }
            
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                guard !Task.isCancelled else { break }
                await action()
            }
        }
        
        tasks[id] = task
        
        if AppConfig.verboseLogging {
            print("⏱️ Timer started: \(id) (interval: \(interval)s, immediate: \(immediate))")
        }
    }
    
    /// Start a one-shot delayed task
    /// - Parameters:
    ///   - id: Unique identifier for this timer
    ///   - delay: Time to wait before executing
    ///   - action: The async action to perform
    func startDelayed(
        _ id: String,
        delay: TimeInterval,
        action: @escaping @Sendable () async -> Void
    ) {
        cancel(id)
        
        let task = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            await action()
            
            // Remove from tasks after completion
            await MainActor.run {
                self.tasks.removeValue(forKey: id)
            }
        }
        
        tasks[id] = task
        
        if AppConfig.verboseLogging {
            print("⏱️ Delayed timer started: \(id) (delay: \(delay)s)")
        }
    }
    
    /// Start a task that runs a specific number of times
    /// - Parameters:
    ///   - id: Unique identifier for this timer
    ///   - times: Number of times to run
    ///   - interval: Time between executions
    ///   - action: The async action to perform, receives current iteration (0-based)
    func startLimited(
        _ id: String,
        times: Int,
        interval: TimeInterval,
        action: @escaping @Sendable (Int) async -> Void
    ) {
        cancel(id)
        
        let task = Task {
            for i in 0..<times {
                guard !Task.isCancelled else { break }
                await action(i)
                
                if i < times - 1 {
                    try? await Task.sleep(for: .seconds(interval))
                }
            }
            
            // Remove from tasks after completion
            await MainActor.run {
                self.tasks.removeValue(forKey: id)
            }
        }
        
        tasks[id] = task
        
        if AppConfig.verboseLogging {
            print("⏱️ Limited timer started: \(id) (times: \(times), interval: \(interval)s)")
        }
    }
    
    /// Cancel a specific task
    /// - Parameter id: The timer ID to cancel
    func cancel(_ id: String) {
        if let task = tasks[id] {
            task.cancel()
            tasks.removeValue(forKey: id)
            
            if AppConfig.verboseLogging {
                print("⏱️ Timer cancelled: \(id)")
            }
        }
    }
    
    /// Cancel multiple tasks
    /// - Parameter ids: Array of timer IDs to cancel
    func cancel(_ ids: [String]) {
        for id in ids {
            cancel(id)
        }
    }
    
    /// Cancel all tasks (call on logout or cleanup)
    func cancelAll() {
        let count = tasks.count
        for (id, task) in tasks {
            task.cancel()
            if AppConfig.verboseLogging {
                print("⏱️ Timer cancelled: \(id)")
            }
        }
        tasks.removeAll()
        
        if count > 0 {
            print("⏱️ All timers cancelled (\(count) total)")
        }
    }
    
    /// Check if a timer is currently running
    /// - Parameter id: The timer ID to check
    /// - Returns: true if the timer is active
    func isRunning(_ id: String) -> Bool {
        tasks[id] != nil
    }
    
    /// Get count of active timers
    var activeCount: Int {
        tasks.count
    }
    
    /// Get list of active timer IDs (for debugging)
    var activeTimerIds: [String] {
        Array(tasks.keys)
    }
}

// MARK: - Convenience Extensions
extension TimerManager {
    /// Cancel all trading-related timers
    func cancelTradingTimers() {
        cancel([
            TimerID.pnlSync,
            TimerID.balanceUpdate,
            TimerID.uiUpdate,
            TimerID.liveActivityUpdate
        ])
    }
    
    /// Start standard trading timers with default intervals
    func startTradingTimers(
        pnlSync: @escaping @Sendable () async -> Void,
        balanceUpdate: @escaping @Sendable () async -> Void
    ) {
        startRepeating(
            TimerID.pnlSync,
            interval: AppConfig.pnlSyncInterval,
            immediate: true,
            action: pnlSync
        )
        
        startRepeating(
            TimerID.balanceUpdate,
            interval: AppConfig.balanceUpdateInterval,
            action: balanceUpdate
        )
    }
}

