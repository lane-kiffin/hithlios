import SwiftUI
import Combine

// MARK: - Sub Position
/// Represents a single entry in a position (for tracking multiple buys)
struct SubPosition: Identifiable {
    let id = UUID()
    let principal: Double      // Amount invested in this sub-position
    let entryPrice: Double     // Entry price for this sub-position
    let timestamp: Date        // When this sub-position was opened
    let coin: String           // Backend coin/market identifier for closing
    var sizeMultiplier: Double // Current size (1.0 = full, 0.5 = half closed, etc.)
}

// MARK: - Spin Progress
/// Represents the current state of the slot machine animation
enum SpinProgress: Equatable {
    case idle
    case spinning
    case assetLocked
    case leverageLocked
    case directionLocked
    case complete
    case revealing
    case assetRevealed
    case leverageRevealed
    case directionRevealed
    case fullyRevealed
}

// MARK: - Mystery Trade
/// Represents an active trade from the slot machine
struct MysteryTrade {
    let id = UUID()
    let betAmount: Double
    let timestamp: Date
    let asset: String
    let leverage: String       // Display leverage (e.g., "20x")
    let actualLeverage: Double // Actual leverage from backend
    let direction: String
    var backendPositionId: String?
    
    var displayLeverage: String { leverage }
    
    init(betAmount: Double, asset: String, leverage: String, actualLeverage: Double, direction: String, backendPositionId: String? = nil) {
        self.betAmount = betAmount
        self.timestamp = Date()
        self.asset = asset
        self.leverage = leverage
        self.actualLeverage = actualLeverage
        self.direction = direction
        self.backendPositionId = backendPositionId
    }
    
    init(betAmount: Double, timestamp: Date, asset: String, leverage: String, actualLeverage: Double, direction: String, backendPositionId: String? = nil) {
        self.betAmount = betAmount
        self.timestamp = timestamp
        self.asset = asset
        self.leverage = leverage
        self.actualLeverage = actualLeverage
        self.direction = direction
        self.backendPositionId = backendPositionId
    }
}

// MARK: - Slot Game State
/// Main state manager for the trading slot machine
/// Handles trade lifecycle, PNL tracking, and position management
@MainActor
class SlotGameState: ObservableObject {
    
    // MARK: - Published State
    
    // Balance & Betting
    @Published var balance: Double = 0.0
    @Published var betAmount: Double = 10.0
    
    // Spin State
    @Published var isSpinning = false
    @Published var isClosing = false
    @Published var spinProgress: SpinProgress = .idle
    @Published var currentTrade: MysteryTrade?
    @Published var lastTrade: MysteryTrade?  // Last completed trade (shown in idle state)
    
    // PNL State
    @Published var currentPNL: Double = 0.0
    @Published var currentPNLPercent: Double = 0.0
    @Published var finalPNL: Double = 0.0
    @Published var realizedPNL: Double = 0.0
    @Published var realizedPrincipal: Double = 0.0
    
    // Position State
    @Published var currentPrincipal: Double = 0.0
    @Published var subPositions: [SubPosition] = []
    @Published var entryPrice: Double = 0.0
    @Published var closePrice: Double = 0.0
    @Published var closeTime: Date = Date()
    
    // Trade Tracking
    @Published var totalBuys: Int = 1
    @Published var totalBuyAmount: Double = 0.0
    @Published var totalSells: Int = 0
    @Published var totalSellAmount: Double = 0.0
    
    // IDs & References
    @Published var activeTradeId: String?
    @Published var backendPositionId: String?
    @Published var tradeError: String?
    
    // Loading States
    @Published var isAddingToPosition: Bool = false
    @Published var isSellingHalf: Bool = false
    
    // Chart & Overlay
    @Published var pendingOverlayText: String? = nil
    @Published var pendingOverlayType: ChartOverlayType = .buy
    @Published var chartMarkers: [ChartMarker] = []
    @Published var chartTickCount: Int = 0
    @Published var finalTickHistory: [CGFloat] = []
    @Published var priceHistory: [Double] = []
    
    // Backend Sync
    @Published var lastBackendPNLUpdate: Date?
    
    // MARK: - Demo Mode (for product videos)
    // Set to true to bypass backend and simulate a winning trade
    static var demoMode: Bool = false  // DISABLED - live trading mode
    
    // Demo configuration - @_wabersky's winning SHORT trade (663% return)
    // Replays ACTUAL tick data from the real trade, compressed to 25 seconds
    private struct DemoConfig {
        static let asset = "BTC"
        static let direction = "SHORT"
        static let leverage = 767.0
        static let leverageDisplay = "767x"
        static let entryPrice = 89188.26  // Entry price from real trade
        static let closePrice = 88417.21  // Close price from real trade
        static let tradeDuration: TimeInterval = 25.0  // Compress ~12.7 hour trade into 25 seconds
        static let finalPnlPercent = 663.0  // Actual final profit: 663%
        
        // Real tick history from the trade (normalized P/L values)
        // 0 = entry (no profit), higher = more profit, ~0.85 at end = 663%
        // Includes ramp-up from entry (0) to capture the full trade journey
        static let tickHistory: [Double] = [
            // Entry ramp-up (first ~2 seconds of 25s = trade opening)
            0.000, 0.005, 0.012, 0.025, 0.042, 0.065, 0.090, 0.115,
            // Original trade data (sampled)
            0.144, 0.497, 0.715, 0.872, 0.984, 1.060, 1.031, 0.938, 0.914, 0.876,
            0.919, 0.936, 0.972, 0.943, 0.969, 0.927, 0.869, 0.874, 0.968, 1.056,
            1.098, 1.131, 1.085, 1.056, 1.027, 0.987, 0.938, 0.896, 0.863, 0.854,
            0.871, 0.863, 0.866, 0.855, 0.888, 0.887, 0.894, 0.948, 0.943, 0.951,
            0.965, 0.951, 0.981, 1.038, 1.069, 1.074, 1.116, 1.149, 1.166, 1.175,
            1.164, 1.129, 1.065, 1.047, 0.981, 0.906, 0.874, 0.892, 0.873, 0.899,
            0.901, 0.881, 0.865, 0.850, 0.886, 0.899, 0.966, 1.045, 1.023, 0.969,
            1.011, 1.029, 1.024, 0.987, 0.948, 0.895, 0.878, 0.867, 0.878, 0.893,
            0.877, 0.902, 0.917, 0.968, 1.049, 1.086, 1.081, 1.024, 0.973, 0.924,
            0.896, 0.868, 0.877, 0.908, 0.891, 0.877, 0.871, 0.886, 0.953, 1.018,
            1.043, 1.031, 1.049, 1.073, 1.097, 1.111, 1.068, 1.004, 0.948, 0.906,
            0.860, 0.880, 0.906, 0.881, 0.867, 0.709, 0.877, 0.916, 0.936, 0.945,
            0.957, 0.992, 1.034, 1.077, 1.098, 1.033, 0.994, 0.959, 0.910, 0.890,
            0.906, 0.892, 0.866, 0.850, 0.838, 0.852, 0.870, 0.860, 0.835, 0.808,
            0.813, 0.840, 0.822, 0.803, 0.782, 0.763, 0.768, 0.908, 0.970, 1.020,
            1.070, 1.113, 1.142, 1.163, 1.187, 1.153, 1.066, 0.997, 0.966, 0.939,
            0.953, 0.975, 0.991, 0.926, 0.899, 0.879, 0.874, 0.896, 0.908, 0.896,
            0.880, 0.851, 0.828, 0.813, 0.827, 0.858, 0.877, 0.909, 0.927, 0.903,
            0.867, 0.851, 0.874, 0.918, 0.971, 0.994, 1.046, 1.092, 1.125, 1.127,
            1.118, 1.138, 1.148, 1.114, 1.077, 1.056, 1.074, 1.086, 1.067, 1.019,
            0.985, 0.944, 0.920, 0.890, 0.893, 0.917, 0.878, 0.896, 0.891, 0.877,
            0.852, 0.852, 0.843, 0.817, 0.797, 0.813, 0.834, 0.822, 0.812, 0.801,
            0.792, 0.808, 0.825, 0.869, 0.884, 0.858, 0.845, 0.871, 0.880, 0.857,
            0.876, 0.835, 0.847, 0.905, 0.912, 0.907, 0.895, 0.877, 0.867, 0.850
        ]
    }
    
    // Demo state
    private var demoStartTime: Date?
    private var demoBasePrice: Double = DemoConfig.entryPrice
    private var demoTickIndex: Int = 0
    
    // MARK: - Private State
    
    private var lastBalanceUpdate: Date = Date.distantPast
    private var consecutiveBackendErrors: Int = 0
    private var backendCircuitBreakerOpen: Bool = false
    private var backendCircuitBreakerOpenTime: Date?
    var currentUserId: String?
    
    // Task handles for cancellation
    private var pnlUpdateTask: Task<Void, Never>?
    private var balanceUpdateTask: Task<Void, Never>?
    private var uiUpdateTask: Task<Void, Never>?
    
    // MARK: - Dependencies
    
    private var backend: BackendAPIManager { BackendAPIManager.shared }
    private var priceFeed: PriceFeedManager { PriceFeedManager.shared }
    
    // MARK: - Computed Properties
    
    var displayPNL: Double { currentPNL }
    var displayFinalPNL: Double { finalPNL }
    var displayRealizedPNL: Double { realizedPNL }
    var displayPNLPercent: Double { currentPNLPercent }
    
    var hasActiveTrade: Bool {
        currentTrade != nil &&
        (spinProgress == .complete || spinProgress == .revealing ||
         spinProgress == .assetRevealed || spinProgress == .leverageRevealed ||
         spinProgress == .directionRevealed)
    }
    
    var isRevealing: Bool {
        spinProgress == .revealing || spinProgress == .assetRevealed ||
        spinProgress == .leverageRevealed || spinProgress == .directionRevealed
    }
    
    // MARK: - Public Methods
    
    func getLivePrice(for asset: String) -> Double {
        let price = priceFeed.getPrice(for: asset)
        if price == 0 {
            print("⚠️ No live price for \(asset) from backend WebSocket")
        }
        return price
    }
    
    func placeBet(userId: String? = nil) {
        guard !isSpinning && !hasActiveTrade else { return }
        
        // Demo mode: Skip backend balance check
        if SlotGameState.demoMode {
            // Set a nice demo balance if not already set
            if balance < betAmount {
                balance = 1000.00  // Demo starting balance
            }
            // Deduct bet amount
            balance -= betAmount
            proceedWithBet(userId: userId)
            return
        }
        
        Task {
            do {
                let balanceResponse = try await backend.fetchBalance()
                let availableBalance = balanceResponse.balance.available
                guard availableBalance >= betAmount else {
                    tradeError = "Insufficient balance. Available: $\(String(format: "%.2f", availableBalance))"
                    return
                }
                balance = balanceResponse.balance.available
                proceedWithBet(userId: userId)
            } catch {
                tradeError = "Failed to check balance: \(error.localizedDescription)"
            }
        }
    }
    
    func closePosition(userId: String? = nil) {
        guard let trade = currentTrade, !isClosing else { return }
        
        // Cancel all update tasks
        cancelUpdateTasks()
        
        isClosing = true
        HapticManager.shared.positionClosed()
        
        Task {
            await performClosePosition(trade: trade, userId: userId)
        }
    }
    
    func doubleDown() {
        guard let trade = currentTrade, let positionId = backendPositionId else { return }
        guard balance >= betAmount else {
            tradeError = "Insufficient balance for double"
            return
        }
        
        isAddingToPosition = true
        HapticManager.shared.spinStart()
        
        Task {
            await performDoubleDown(trade: trade, positionId: positionId)
        }
    }
    
    func sellHalf() -> Double {
        guard currentTrade != nil, let positionId = backendPositionId else { return 0 }
        
        isSellingHalf = true
        HapticManager.shared.positionClosed()
        
        Task {
            await performSellHalf(positionId: positionId)
        }
        
        return 0
    }
    
    func liquidate() {
        closePosition(userId: currentUserId)
    }
    
    func resetForNewSpin() {
        cancelUpdateTasks()
        LiveActivityManager.shared.endLiveActivity()
        
        // Skip backend balance fetch in demo mode
        if !SlotGameState.demoMode {
            Task {
                if let balanceResponse = try? await backend.fetchBalance() {
                    balance = balanceResponse.balance.available
                    print("💰 Balance refreshed for new spin: $\(String(format: "%.2f", balanceResponse.balance.available))")
                }
            }
        }
        
        // Save current trade as last trade before clearing
        if let trade = currentTrade {
            lastTrade = trade
        }
        
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            currentTrade = nil
            currentPNL = 0.0
            currentPNLPercent = 0.0
            finalPNL = 0.0
            currentPrincipal = 0.0
            subPositions = []
            chartMarkers = []
            chartTickCount = 0
            finalTickHistory = []
            priceHistory = []
            realizedPNL = 0.0
            realizedPrincipal = 0.0
            isClosing = false
            spinProgress = .idle
            totalBuys = 1
            totalBuyAmount = 0.0
            totalSells = 0
            totalSellAmount = 0.0
            activeTradeId = nil
            backendPositionId = nil
            tradeError = nil
        }
    }
    
    // MARK: - Position Restoration
    
    func restoreOpenPosition() async {
        // Skip position restoration in demo mode
        if SlotGameState.demoMode {
            print("🎬 DEMO: Skipping position restore")
            return
        }
        
        guard currentTrade == nil && !isSpinning && spinProgress == .idle else {
            print("⏭️ Skip position restore - already have active trade or spinning")
            return
        }
        
        do {
            let positionsResponse = try await backend.fetchPositions()
            
            guard let position = positionsResponse.positions.first else {
                print("✅ No open positions to restore")
                return
            }
            
            print("🔄 Restoring open position: \(position.market) \(position.side)")
            
            let asset = position.market.replacingOccurrences(of: "-PERP", with: "")
            let leverageInt = Int(position.leverage)
            let leverageDisplay = "\(leverageInt)x"
            let betAmount = position.collateral ?? (position.notional ?? 0) / position.leverage
            
            let timestamp: Date
            if let openedAt = position.openedAt {
                timestamp = Date(timeIntervalSince1970: Double(openedAt) / 1000.0)
            } else {
                timestamp = Date()
            }
            
            let restoredTrade = MysteryTrade(
                betAmount: betAmount,
                timestamp: timestamp,
                asset: asset,
                leverage: leverageDisplay,
                actualLeverage: position.leverage,
                direction: position.side,
                backendPositionId: position.positionId
            )
            
            self.currentTrade = restoredTrade
            self.backendPositionId = position.positionId
            self.activeTradeId = position.positionId
            self.entryPrice = position.entryPrice
            self.currentPNL = position.unrealizedPnl
            self.currentPNLPercent = position.pnlPercent ?? 0
            self.currentPrincipal = betAmount
            self.betAmount = betAmount
            self.totalBuyAmount = betAmount
            
            self.subPositions = [SubPosition(
                principal: betAmount,
                entryPrice: position.entryPrice,
                timestamp: timestamp,
                coin: asset,
                sizeMultiplier: 1.0
            )]
            
            withAnimation(.easeInOut(duration: 0.3)) {
                self.spinProgress = .complete
            }
            
            if let tradeId = position.positionId {
                LiveActivityManager.shared.startLiveActivity(
                    tradeId: tradeId,
                    asset: asset,
                    direction: position.side,
                    leverage: leverageDisplay,
                    betAmount: betAmount,
                    entryPrice: position.entryPrice
                )
            }
            
            startPNLUpdates()
            
            print("✅ Position restored: \(asset) \(position.side) @ $\(String(format: "%.2f", position.entryPrice))")
            
        } catch {
            print("⚠️ Failed to check for open positions: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Private Implementation
    
    private func cancelUpdateTasks() {
        pnlUpdateTask?.cancel()
        balanceUpdateTask?.cancel()
        uiUpdateTask?.cancel()
        pnlUpdateTask = nil
        balanceUpdateTask = nil
        uiUpdateTask = nil
    }
    
    private func proceedWithBet(userId: String? = nil) {
        currentUserId = userId
        
        isSpinning = true
        spinProgress = .spinning
        finalPNL = 0
        tradeError = nil
        
        currentPrincipal = betAmount
        subPositions = []
        totalBuys = 1
        totalBuyAmount = betAmount
        totalSells = 0
        totalSellAmount = 0.0
        realizedPNL = 0.0
        realizedPrincipal = 0.0
        
        HapticManager.shared.spinStart()
        
        Task {
            if SlotGameState.demoMode {
                await performDemoSpin()
            } else {
                await performSpin()
            }
        }
    }
    
    private func performSpin() async {
        do {
            let response = try await backend.spin(collateral: self.betAmount)
            
            guard response.success, let trade = response.tradeOrPosition else {
                throw NSError(domain: "SlotGameState", code: 1, userInfo: [NSLocalizedDescriptionKey: response.error ?? "Spin failed"])
            }
            
            let asset = trade.market.replacingOccurrences(of: "-PERP", with: "")
            let entryPrice = response.position?.entryPrice ?? trade.price
            self.entryPrice = entryPrice
            self.backendPositionId = response.position?.positionId ?? asset
            
            let leverageInt = Int(trade.userLeverage.rounded())
            var mysteryTrade = MysteryTrade(
                betAmount: self.betAmount,
                asset: asset,
                leverage: "\(leverageInt)x",
                actualLeverage: trade.userLeverage,
                direction: trade.direction
            )
            mysteryTrade.backendPositionId = response.position?.positionId ?? asset
            self.currentTrade = mysteryTrade
            
            let backendCollateral: Double
            if let positionCollateral = response.position?.collateral {
                backendCollateral = positionCollateral
            } else if let notional = response.position?.notional {
                backendCollateral = notional / trade.userLeverage
            } else {
                backendCollateral = self.betAmount
            }
            
            let firstPosition = SubPosition(
                principal: backendCollateral,
                entryPrice: entryPrice,
                timestamp: Date(),
                coin: asset,
                sizeMultiplier: 1.0
            )
            self.subPositions = [firstPosition]
            self.currentPrincipal = backendCollateral
            self.totalBuyAmount = self.betAmount
            self.chartMarkers = [ChartMarker(type: .buy, tickIndex: 0, pnlValue: 0)]
            
            // Set initial PNL from spin response (so we don't show 0 until first sync)
            if let initialPNL = response.position?.unrealizedPnl {
                self.currentPNL = initialPNL
                if backendCollateral > 0 {
                    self.currentPNLPercent = (initialPNL / backendCollateral) * 100.0
                }
            }
            
            if let balanceResponse = try? await backend.fetchBalance() {
                self.balance = balanceResponse.balance.available
            }
            
            print("✅ Backend SPIN: \(trade.direction) \(asset) @ $\(trade.price) with \(leverageInt)x leverage")
            
            await animateSlotLock()
            
        } catch {
            print("❌ Backend trade failed: \(error.localizedDescription)")
            self.tradeError = error.localizedDescription
            self.isSpinning = false
            self.spinProgress = .idle
            HapticManager.shared.positionClosed()
        }
    }
    
    // MARK: - Demo Mode Spin (for product videos)
    private func performDemoSpin() async {
        print("🎬 DEMO MODE: Simulating winning trade...")
        
        // Initialize demo state
        demoStartTime = Date()
        demoBasePrice = DemoConfig.entryPrice
        
        let asset = DemoConfig.asset
        let entryPrice = DemoConfig.entryPrice
        self.entryPrice = entryPrice
        self.backendPositionId = "demo-\(UUID().uuidString.prefix(8))"
        
        let mysteryTrade = MysteryTrade(
            betAmount: self.betAmount,
            asset: asset,
            leverage: DemoConfig.leverageDisplay,
            actualLeverage: DemoConfig.leverage,
            direction: DemoConfig.direction,
            backendPositionId: self.backendPositionId
        )
        self.currentTrade = mysteryTrade
        
        let firstPosition = SubPosition(
            principal: self.betAmount,
            entryPrice: entryPrice,
            timestamp: Date(),
            coin: asset,
            sizeMultiplier: 1.0
        )
        self.subPositions = [firstPosition]
        self.currentPrincipal = self.betAmount
        self.totalBuyAmount = self.betAmount
        self.chartMarkers = [ChartMarker(type: .buy, tickIndex: 0, pnlValue: 0)]
        
        // Start with small initial PNL (slightly negative for tension)
        self.currentPNL = -self.betAmount * 0.03  // Start -3%
        self.currentPNLPercent = (self.currentPNL / self.betAmount) * 100.0
        
        print("🎬 DEMO SPIN: Replaying @_wabersky's \(DemoConfig.direction) \(asset) @ $\(String(format: "%.2f", entryPrice)) with \(DemoConfig.leverageDisplay) leverage → \(String(format: "%.0f", DemoConfig.finalPnlPercent))% in \(Int(DemoConfig.tradeDuration))s")
        
        await animateSlotLock()
    }
    
    private func animateSlotLock() async {
        try? await Task.sleep(for: .milliseconds(600))
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            self.spinProgress = .assetLocked
        }
        HapticManager.shared.slotLock()
        
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            self.spinProgress = .leverageLocked
        }
        HapticManager.shared.slotLock()
        
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            self.spinProgress = .directionLocked
        }
        HapticManager.shared.slotLock()
        
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            self.spinProgress = .complete
            self.isSpinning = false
        }
        HapticManager.shared.tradeComplete()
        
        self.activeTradeId = self.backendPositionId
        
        if let trade = self.currentTrade, let tradeId = self.activeTradeId ?? self.backendPositionId {
            LiveActivityManager.shared.startLiveActivity(
                tradeId: tradeId,
                asset: trade.asset,
                direction: trade.direction,
                leverage: trade.leverage,
                betAmount: trade.betAmount,
                entryPrice: self.entryPrice
            )
        }
        
        if SlotGameState.demoMode {
            startDemoPNLUpdates()
        } else {
            startPNLUpdates()
        }
    }
    
    func startPNLUpdates() {
        // Cancel any existing tasks
        cancelUpdateTasks()
        
        // PNL sync task
        pnlUpdateTask = Task { @MainActor in
            var isFirstSync = true
            while !Task.isCancelled {
                // First sync runs immediately, then every interval
                if !isFirstSync {
                    try? await Task.sleep(for: .seconds(AppConfig.pnlSyncInterval))
                }
                isFirstSync = false
                guard !Task.isCancelled else { break }
                
                guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { continue }
                
                if self.backendCircuitBreakerOpen {
                    if let openTime = self.backendCircuitBreakerOpenTime,
                       Date().timeIntervalSince(openTime) >= AppConfig.circuitBreakerCooldown {
                        self.backendCircuitBreakerOpen = false
                        self.backendCircuitBreakerOpenTime = nil
                        self.consecutiveBackendErrors = 0
                    }
                    continue
                }
                
                await self.syncPositionFromBackend(trade: trade)
            }
        }
        
        // Balance update task
        balanceUpdateTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(AppConfig.balanceUpdateInterval))
                guard !Task.isCancelled else { break }
                guard self.hasActiveTrade && !self.isClosing else { continue }
                await self.updateBalanceFromBackend()
            }
        }
        
        // UI update task
        uiUpdateTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { break }
                guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { continue }
                
                let currentPrice = self.getLivePrice(for: trade.asset)
                
                if currentPrice > 0 {
                    self.priceHistory.append(currentPrice)
                    if self.priceHistory.count > 50 {
                        self.priceHistory.removeFirst()
                    }
                }
                
                self.updateLiveActivity(
                    currentPrice: currentPrice,
                    elapsedTime: Date().timeIntervalSince(trade.timestamp)
                )
                
                if self.currentPNL <= -self.currentPrincipal {
                    self.liquidate()
                }
            }
        }
    }
    
    // MARK: - Demo Mode PNL Updates (Real Trade Replay)
    private func startDemoPNLUpdates() {
        cancelUpdateTasks()
        
        let tickCount = DemoConfig.tickHistory.count
        print("🎬 DEMO: Replaying REAL trade data (\(tickCount) ticks over \(DemoConfig.tradeDuration)s)...")
        print("🎬 DEMO: \(DemoConfig.direction) \(DemoConfig.asset) @ \(DemoConfig.leverageDisplay) leverage")
        
        // The tick values are NORMALIZED P/L values (not price ratios)
        // Last tick ~0.85 = 663% final profit, so scale factor ≈ 780
        let lastTick = DemoConfig.tickHistory.last ?? 0.85
        let pnlScaleFactor = DemoConfig.finalPnlPercent / lastTick
        
        // Single task handles PNL replay from real tick data
        pnlUpdateTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50)) // 20fps for smooth playback
                guard !Task.isCancelled else { break }
                guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { continue }
                
                let elapsed = Date().timeIntervalSince(trade.timestamp)
                
                // Map elapsed time to tick index
                let progress = min(elapsed / DemoConfig.tradeDuration, 1.0)
                let tickIndex = min(Int(progress * Double(tickCount - 1)), tickCount - 1)
                
                // Get the real tick value (normalized P/L value)
                let tickValue = DemoConfig.tickHistory[tickIndex]
                
                // Convert tick to actual P/L percentage
                // tickValue * scaleFactor = P/L percent (e.g., 0.85 * 780 = 663%)
                let pnlPercent = tickValue * pnlScaleFactor
                let simulatedPNL = self.betAmount * (pnlPercent / 100.0)
                
                // Update state
                self.currentPNL = simulatedPNL
                self.currentPNLPercent = pnlPercent
                
                // Calculate price from PNL for chart display
                // For SHORT: profit means price went down
                let priceChange = pnlPercent / 100.0 / DemoConfig.leverage
                let simulatedPrice = DemoConfig.direction == "SHORT"
                    ? DemoConfig.entryPrice * (1 - priceChange)
                    : DemoConfig.entryPrice * (1 + priceChange)
                
                self.priceHistory.append(simulatedPrice)
                if self.priceHistory.count > 200 {
                    self.priceHistory.removeFirst()
                }
                
                // Update Live Activity
                self.updateLiveActivity(
                    currentPrice: simulatedPrice,
                    elapsedTime: elapsed
                )
            }
        }
    }
    
    private func syncPositionFromBackend(trade: MysteryTrade) async {
        guard !isClosing, hasActiveTrade, currentTrade != nil else { return }
        
        do {
            let positionsResponse = try await backend.fetchPositions()
            
            consecutiveBackendErrors = 0
            backendCircuitBreakerOpen = false
            backendCircuitBreakerOpenTime = nil
            
            let asset = trade.asset
            let positionId = trade.backendPositionId ?? self.backendPositionId
            
            let matchingPosition = positionsResponse.positions.first { pos in
                if let posId = positionId, let posPositionId = pos.positionId {
                    return posPositionId == posId
                }
                return pos.market == asset || pos.coin == asset || pos.market == "\(asset)-PERP"
            }
            
            if let position = matchingPosition {
                self.currentPNL = position.unrealizedPnl
                
                if let collateral = position.collateral, collateral > 0 {
                    self.currentPNLPercent = (position.unrealizedPnl / collateral) * 100.0
                } else if let notional = position.notional, position.leverage > 0 {
                    let calculatedCollateral = notional / position.leverage
                    if calculatedCollateral > 0 {
                        self.currentPNLPercent = (position.unrealizedPnl / calculatedCollateral) * 100.0
                    }
                }
                
                let principal: Double
                if let collateral = position.collateral {
                    principal = collateral
                } else if let notional = position.notional, position.leverage > 0 {
                    principal = notional / position.leverage
                } else {
                    principal = self.currentPrincipal
                }
                
                if principal < 1000 {
                    self.currentPrincipal = principal
                }
                
                self.lastBackendPNLUpdate = Date()
                print("📊 PNL Sync: $\(String(format: "%.4f", position.unrealizedPnl)) (\(String(format: "%.2f", self.currentPNLPercent))%)")
            } else {
                print("⚠️ PNL Sync: No matching position found for \(trade.asset)")
            }
            
        } catch {
            consecutiveBackendErrors += 1
            
            if consecutiveBackendErrors >= AppConfig.maxConsecutiveErrors {
                if !backendCircuitBreakerOpen {
                    backendCircuitBreakerOpen = true
                    backendCircuitBreakerOpenTime = Date()
                    print("🔴 Circuit breaker OPENED")
                }
            }
        }
    }
    
    private func updateBalanceFromBackend() async {
        guard Date().timeIntervalSince(lastBalanceUpdate) >= 4.0 else { return }
        
        do {
            let balanceResponse = try await backend.fetchBalance()
            self.balance = balanceResponse.balance.available
            self.lastBalanceUpdate = Date()
            consecutiveBackendErrors = 0
            backendCircuitBreakerOpen = false
            backendCircuitBreakerOpenTime = nil
        } catch {
            consecutiveBackendErrors += 1
            if consecutiveBackendErrors >= AppConfig.maxConsecutiveErrors && !backendCircuitBreakerOpen {
                backendCircuitBreakerOpen = true
                backendCircuitBreakerOpenTime = Date()
            }
        }
    }
    
    private func updateLiveActivity(currentPrice: Double, elapsedTime: TimeInterval) {
        guard currentTrade != nil else { return }
        
        let tickHist = finalTickHistory.map { Double($0) }
        
        LiveActivityManager.shared.updateLiveActivity(
            pnl: displayPNL,
            pnlPercent: displayPNLPercent,
            currentPrice: currentPrice,
            entryPrice: entryPrice,
            elapsedTime: elapsedTime,
            priceHistory: priceHistory,
            tickHistory: tickHist,
            markers: chartMarkers
        )
    }
    
    private func performClosePosition(trade: MysteryTrade, userId: String?) async {
        // Demo mode: Skip backend, use real trade values
        if SlotGameState.demoMode {
            print("🎬 DEMO: Closing position with real trade data")
            
            // Use current PNL from tick replay, or the real final PNL if closed at end
            // The real trade ended at 663% profit
            let realFinalPnl = self.betAmount * (DemoConfig.finalPnlPercent / 100.0)
            self.finalPNL = max(self.currentPNL, realFinalPnl * 0.8) // At least 80% of real outcome
            
            // Use real close price from the trade
            self.closePrice = DemoConfig.closePrice
            
            // Update balance with profit (demo mode)
            self.balance += self.betAmount + self.finalPNL
            
            print("🎬 DEMO CLOSE: Final PNL $\(String(format: "%.2f", self.finalPNL)) (\(String(format: "%.1f", (self.finalPNL / self.betAmount) * 100))%)")
            
            self.closeTime = Date()
            await animateReveal(trade: trade, userId: userId)
            return
        }
        
        // Real mode: Call backend
        let positionId = backendPositionId ?? trade.backendPositionId
        
        if let posId = positionId {
            do {
                let response = try await backend.closePosition(positionId: posId)
                
                if response.success {
                    if let closedPosition = response.closedPosition {
                        self.closePrice = closedPosition.closePrice ?? getLivePrice(for: trade.asset)
                        if let backendPnL = closedPosition.realizedPnl {
                            self.finalPNL = backendPnL
                        } else {
                            self.finalPNL = self.currentPNL
                        }
                    } else if let data = response.data {
                        self.closePrice = data.price
                        self.finalPNL = self.currentPNL
                    } else {
                        self.closePrice = getLivePrice(for: trade.asset)
                        self.finalPNL = self.currentPNL
                    }
                } else {
                    self.closePrice = getLivePrice(for: trade.asset)
                    self.finalPNL = self.currentPNL
                }
                
                if let balanceResponse = try? await backend.fetchBalance() {
                    self.balance = balanceResponse.balance.available
                }
                
            } catch {
                self.closePrice = getLivePrice(for: trade.asset)
                self.finalPNL = self.currentPNL
                if let balanceResponse = try? await backend.fetchBalance() {
                    self.balance = balanceResponse.balance.available
                }
            }
        } else {
            self.closePrice = getLivePrice(for: trade.asset)
            self.finalPNL = self.currentPNL
        }
        
        self.closeTime = Date()
        
        await animateReveal(trade: trade, userId: userId)
    }
    
    private func animateReveal(trade: MysteryTrade, userId: String?) async {
        // Start reveal - subtle haptic to signal transition beginning
        withAnimation(.easeOut(duration: 0.3)) {
            self.spinProgress = .revealing
        }
        HapticManager.shared.lightTap()
        
        // Wait for UI to start transitioning
        try? await Task.sleep(for: .milliseconds(500))
        
        // ASSET unlocks - first slot reveals
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            self.spinProgress = .assetRevealed
        }
        HapticManager.shared.slotReveal()
        
        // Pause to let user see the asset
        try? await Task.sleep(for: .milliseconds(500))
        
        // LEVERAGE unlocks - second slot reveals
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            self.spinProgress = .leverageRevealed
        }
        HapticManager.shared.slotReveal()
        
        // Pause to let user see the leverage
        try? await Task.sleep(for: .milliseconds(500))
        
        // SIDE unlocks - final slot reveals + recap slides in
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            self.spinProgress = .directionRevealed
        }
        HapticManager.shared.slotReveal()
        
        // Brief pause then celebration haptic
        try? await Task.sleep(for: .milliseconds(200))
        HapticManager.shared.revealComplete()
        
        self.activeTradeId = nil
        
        await saveTradeRecapToSupabase(trade: trade, userId: userId)
        
        LiveActivityManager.shared.endLiveActivity(finalPNL: self.finalPNL)
    }
    
    private func saveTradeRecapToSupabase(trade: MysteryTrade, userId: String?) async {
        guard let userId = userId else { return }
        
        let (username, profileImageUrl) = await fetchProfileDataForRecap(userId: userId)
        let leverageInt = Int(trade.leverage.replacingOccurrences(of: "x", with: "")) ?? 1
        
        do {
            _ = try await SupabaseManager.shared.saveTradeRecap(
                userId: userId,
                username: username,
                profileImageUrl: profileImageUrl,
                asset: trade.asset,
                direction: trade.direction,
                leverage: leverageInt,
                entryPrice: self.entryPrice,
                closePrice: self.closePrice,
                betAmount: self.totalBuyAmount,
                totalPnl: self.finalPNL + self.realizedPNL,
                finalPnl: self.finalPNL,
                realizedPnl: self.realizedPNL,
                tradeDuration: self.closeTime.timeIntervalSince(trade.timestamp),
                totalBuys: self.totalBuys,
                totalBuyAmount: self.totalBuyAmount,
                totalSells: self.totalSells,
                totalSellAmount: self.totalSellAmount,
                tickHistory: self.finalTickHistory,
                chartMarkers: self.chartMarkers,
                tradeOpenedAt: trade.timestamp,
                tradeClosedAt: self.closeTime
            )
        } catch {
            print("❌ Failed to save trade recap: \(error)")
        }
    }
    
    private func fetchProfileDataForRecap(userId: String) async -> (username: String?, profileImageUrl: String?) {
        do {
            let profile = try await backend.fetchProfile()
            let username = profile.user.username
            let walletAddress = profile.user.walletAddress
            
            var profileImageUrl: String? = nil
            if !walletAddress.isEmpty {
                let profileImages = try await SupabaseManager.shared.fetchProfileImages(walletAddresses: [walletAddress.lowercased()])
                profileImageUrl = profileImages[walletAddress.lowercased()]
            }
            
            return (username, profileImageUrl)
        } catch {
            return (nil, nil)
        }
    }
    
    private func performDoubleDown(trade: MysteryTrade, positionId: String) async {
        do {
            let response = try await backend.addToPosition(positionId: positionId, collateral: self.betAmount)
            
            if response.success, let updatedPosition = response.position {
                let doubleAmount = self.betAmount
                self.pendingOverlayText = "$\(String(format: "%.2f", doubleAmount))"
                self.pendingOverlayType = .buy
                
                let asset = updatedPosition.market.replacingOccurrences(of: "-PERP", with: "")
                
                if let newPositionId = updatedPosition.positionId {
                    self.backendPositionId = newPositionId
                }
                
                let newEntryPrice = updatedPosition.entryPrice
                let totalCollateral = updatedPosition.collateral ?? (updatedPosition.notional ?? 0) / updatedPosition.leverage
                
                let consolidatedPosition = SubPosition(
                    principal: totalCollateral,
                    entryPrice: newEntryPrice,
                    timestamp: Date(),
                    coin: asset,
                    sizeMultiplier: 1.0
                )
                self.subPositions = [consolidatedPosition]
                
                self.currentPrincipal = totalCollateral
                self.totalBuys += 1
                self.totalBuyAmount += self.betAmount
                self.entryPrice = newEntryPrice
                
                let normalizedPNL = CGFloat(max(-1, min(1, self.currentPNL / max(self.currentPrincipal * 0.25, 1))))
                let marker = ChartMarker(type: .buy, tickIndex: self.chartTickCount, pnlValue: normalizedPNL)
                self.chartMarkers.append(marker)
                
                if let balanceResponse = try? await self.backend.fetchBalance() {
                    self.balance = balanceResponse.balance.available
                }
            } else {
                self.tradeError = response.error ?? "Failed to add to position"
                HapticManager.shared.positionClosed()
            }
        } catch {
            self.tradeError = error.localizedDescription
            HapticManager.shared.positionClosed()
        }
        
        self.isAddingToPosition = false
    }
    
    private func performSellHalf(positionId: String) async {
        do {
            let response = try await backend.sellHalf(positionId: positionId)
            
            if response.success {
                let totalPrincipal = self.subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
                let halfAmount = totalPrincipal * 0.5
                self.pendingOverlayText = "$\(String(format: "%.2f", halfAmount))"
                self.pendingOverlayType = .sell
                
                if let remainingPosition = response.remainingPosition {
                    if let newPositionId = remainingPosition.positionId {
                        self.backendPositionId = newPositionId
                    }
                    
                    let remainingPrincipal = totalPrincipal * 0.5
                    
                    var newSubPositions: [SubPosition] = []
                    for position in self.subPositions {
                        let newMultiplier = position.sizeMultiplier * 0.5
                        let updatedPosition = SubPosition(
                            principal: position.principal,
                            entryPrice: position.entryPrice,
                            timestamp: position.timestamp,
                            coin: position.coin,
                            sizeMultiplier: newMultiplier
                        )
                        newSubPositions.append(updatedPosition)
                    }
                    self.subPositions = newSubPositions
                    self.currentPrincipal = remainingPrincipal
                    
                    if let closedPortion = response.closedPortion {
                        self.realizedPNL += closedPortion.realizedPnl
                        self.realizedPrincipal += closedPortion.releasedCollateral
                        self.totalSells += 1
                        self.totalSellAmount += closedPortion.releasedCollateral
                        
                        let normalizedPNL = CGFloat(max(-1, min(1, self.currentPNL / max(self.currentPrincipal * 0.25, 1))))
                        let marker = ChartMarker(type: .sell, tickIndex: self.chartTickCount, pnlValue: normalizedPNL)
                        self.chartMarkers.append(marker)
                    }
                    
                    if let balanceResponse = try? await self.backend.fetchBalance() {
                        self.balance = balanceResponse.balance.available
                    }
                }
            } else {
                self.tradeError = response.error ?? "Failed to sell half"
                HapticManager.shared.positionClosed()
            }
        } catch {
            self.tradeError = error.localizedDescription
            HapticManager.shared.positionClosed()
        }
        
        self.isSellingHalf = false
    }
}
