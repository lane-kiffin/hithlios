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
    static var demoMode: Bool = false
    
    // Demo configuration
    private struct DemoConfig {
        static let asset = "BTC"
        static let direction = "LONG"
        static let leverage = 1000.0
        static let leverageDisplay = "1000x"
        static let entryPrice = 95100.00  // Starting BTC price
        static let tradeDuration: TimeInterval = 30.0  // Seconds to hit target (more gradual)
        static let targetProfitPercent = 60.0  // Target 60% profit - realistic but still impressive
    }
    
    // Demo state
    private var demoStartTime: Date?
    private var demoBasePrice: Double = DemoConfig.entryPrice
    private var demoPriceNoise: [Double] = []
    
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
        
        // Demo mode: simulate add to position
        if SlotGameState.demoMode {
            Task { @MainActor in
                await performDemoDoubleDown()
            }
            return
        }
        
        Task {
            await performDoubleDown(trade: trade, positionId: positionId)
        }
    }
    
    func sellHalf() -> Double {
        guard currentTrade != nil, let positionId = backendPositionId else { return 0 }
        
        isSellingHalf = true
        HapticManager.shared.positionClosed()
        
        // Demo mode: simulate sell half
        if SlotGameState.demoMode {
            Task { @MainActor in
                await performDemoSellHalf()
            }
            return 0
        }
        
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
        
        // Pre-generate noise for smooth price movement
        demoPriceNoise = (0..<200).map { _ in Double.random(in: -0.3...0.3) }
        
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
        
        print("🎬 DEMO SPIN: \(DemoConfig.direction) \(asset) @ $\(String(format: "%.2f", entryPrice)) with \(DemoConfig.leverageDisplay) leverage → targeting +60% in 30s")
        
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
    
    // MARK: - Demo Mode Add/Sell
    private func performDemoDoubleDown() async {
        print("🎬 DEMO: Adding to position...")
        
        // Deduct from balance
        balance -= betAmount
        
        // Calculate new weighted average entry price
        let currentPrice = entryPrice * (1 + currentPNL / (DemoConfig.leverage * currentPrincipal))
        let totalOldValue = currentPrincipal
        let newTotalPrincipal = currentPrincipal + betAmount
        let newEntryPrice = ((entryPrice * totalOldValue) + (currentPrice * betAmount)) / newTotalPrincipal
        
        // Update position
        let doubleAmount = betAmount
        pendingOverlayText = "$\(String(format: "%.2f", doubleAmount))"
        pendingOverlayType = .buy
        
        // Create consolidated position
        let consolidatedPosition = SubPosition(
            principal: newTotalPrincipal,
            entryPrice: newEntryPrice,
            timestamp: Date(),
            coin: currentTrade?.asset ?? "BTC",
            sizeMultiplier: 1.0
        )
        subPositions = [consolidatedPosition]
        
        currentPrincipal = newTotalPrincipal
        totalBuys += 1
        totalBuyAmount += betAmount
        entryPrice = newEntryPrice
        
        // Add chart marker
        let normalizedPNL = CGFloat(max(-1, min(1, currentPNL / max(currentPrincipal * 0.25, 1))))
        let marker = ChartMarker(type: .buy, tickIndex: chartTickCount, pnlValue: normalizedPNL)
        chartMarkers.append(marker)
        
        HapticManager.shared.tradeComplete()
        
        // Short delay for visual feedback
        try? await Task.sleep(for: .milliseconds(300))
        isAddingToPosition = false
        
        print("🎬 DEMO: Position increased to $\(String(format: "%.2f", newTotalPrincipal)) @ $\(String(format: "%.2f", newEntryPrice))")
    }
    
    private func performDemoSellHalf() async {
        print("🎬 DEMO: Selling half position...")
        
        let totalPrincipal = subPositions.reduce(0.0) { $0 + ($1.principal * $1.sizeMultiplier) }
        let halfAmount = totalPrincipal * 0.5
        
        // Calculate realized PNL for the sold half
        let pnlPerDollar = currentPNL / currentPrincipal
        let realizedFromSell = halfAmount * pnlPerDollar
        
        pendingOverlayText = "$\(String(format: "%.2f", halfAmount))"
        pendingOverlayType = .sell
        
        // Update sub positions - halve each
        var newSubPositions: [SubPosition] = []
        for position in subPositions {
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
        subPositions = newSubPositions
        currentPrincipal = halfAmount
        
        // Update realized PNL
        realizedPNL += realizedFromSell
        realizedPrincipal += halfAmount
        totalSells += 1
        totalSellAmount += halfAmount
        
        // Add to balance (principal + profit from sold portion)
        balance += halfAmount + realizedFromSell
        
        // Add chart marker
        let normalizedPNL = CGFloat(max(-1, min(1, currentPNL / max(currentPrincipal * 0.25, 1))))
        let marker = ChartMarker(type: .sell, tickIndex: chartTickCount, pnlValue: normalizedPNL)
        chartMarkers.append(marker)
        
        HapticManager.shared.impact(style: .heavy)
        
        // Short delay for visual feedback
        try? await Task.sleep(for: .milliseconds(300))
        isSellingHalf = false
        
        print("🎬 DEMO: Sold $\(String(format: "%.2f", halfAmount)), realized PNL: $\(String(format: "%.2f", realizedFromSell))")
    }
    
    // MARK: - Demo Mode PNL Updates
    private func startDemoPNLUpdates() {
        cancelUpdateTasks()
        
        print("🎬 DEMO: Starting simulated PNL updates (1000x leverage, targeting 3x in 20s)...")
        
        // Single task handles both PNL simulation and UI updates
        pnlUpdateTask = Task { @MainActor in
            var tickIndex = 0
            
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { break }
                guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { continue }
                
                let elapsed = Date().timeIntervalSince(trade.timestamp)
                
                // Progress towards target (20 seconds to 3x)
                let progress = min(elapsed / DemoConfig.tradeDuration, 1.0)
                
                // Base trajectory - gentle ease-out for overall upward trend
                let baseProgress = 1 - pow(1 - progress, 1.8)
                
                // Target PNL at full progress (200% = 3x return)
                let targetPNL = self.betAmount * (DemoConfig.targetProfitPercent / 100.0)
                
                // Base PNL following the upward trajectory
                var simulatedPNL = targetPNL * baseProgress
                
                // Add wave oscillation for natural up/down movement
                // Multiple sine waves at different frequencies for organic feel
                let wave1 = sin(elapsed * 0.8) * self.betAmount * 0.25  // Slow wave
                let wave2 = sin(elapsed * 1.5) * self.betAmount * 0.15  // Medium wave
                let wave3 = sin(elapsed * 2.8) * self.betAmount * 0.08  // Fast ripple
                
                // Waves diminish as we approach target (settle into profit)
                let waveStrength = max(0.2, 1.0 - progress * 0.7)
                simulatedPNL += (wave1 + wave2 + wave3) * waveStrength
                
                // Add small random noise for texture
                let noiseIndex = tickIndex % demoPriceNoise.count
                let noise = demoPriceNoise.indices.contains(noiseIndex)
                    ? demoPriceNoise[noiseIndex] * self.betAmount * 0.05
                    : 0
                simulatedPNL += noise
                
                // Early phase: allow dips into negative for drama (first 5 seconds)
                if elapsed < 5.0 {
                    // Can go negative early, but trend upward
                    let earlyBoost = (elapsed / 5.0) * self.betAmount * 0.3
                    simulatedPNL = simulatedPNL - self.betAmount * 0.15 + earlyBoost
                }
                
                // Mid phase (5-15s): ensure we stay positive but allow pullbacks
                if elapsed >= 5.0 && elapsed < 15.0 {
                    let minPNL = self.betAmount * 0.05 * ((elapsed - 5.0) / 10.0)
                    simulatedPNL = max(simulatedPNL, minPNL)
                }
                
                // Final phase (15-20s): lock in gains, reduce volatility
                if elapsed >= 15.0 {
                    let lockInProgress = (elapsed - 15.0) / 5.0
                    let minPNL = targetPNL * (0.5 + 0.5 * lockInProgress)
                    simulatedPNL = max(simulatedPNL, minPNL)
                }
                
                // Update state
                self.currentPNL = simulatedPNL
                self.currentPNLPercent = (simulatedPNL / self.betAmount) * 100.0
                
                // Simulate price based on PNL (for chart)
                let simulatedPrice = self.entryPrice * (1 + simulatedPNL / (DemoConfig.leverage * self.betAmount))
                
                self.priceHistory.append(simulatedPrice)
                if self.priceHistory.count > 200 {
                    self.priceHistory.removeFirst()
                }
                
                // Update Live Activity
                self.updateLiveActivity(
                    currentPrice: simulatedPrice,
                    elapsedTime: elapsed
                )
                
                tickIndex += 1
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
        // Demo mode: Skip backend, use simulated values
        if SlotGameState.demoMode {
            print("🎬 DEMO: Closing position with simulated profit")
            
            // Calculate final unrealized PNL based on remaining position
            // Use current PNL scaled to remaining principal
            let remainingPNL = currentPNL * (currentPrincipal / max(totalBuyAmount - totalSellAmount, 1))
            self.finalPNL = remainingPNL
            
            // Calculate close price from PNL
            self.closePrice = self.entryPrice * (1 + self.finalPNL / (DemoConfig.leverage * currentPrincipal))
            
            // Update balance with remaining principal + remaining PNL
            self.balance += currentPrincipal + self.finalPNL
            
            // Total PNL includes realized from sells
            let totalPNL = self.finalPNL + self.realizedPNL
            
            print("🎬 DEMO CLOSE: Final PNL $\(String(format: "%.2f", self.finalPNL)), Realized $\(String(format: "%.2f", self.realizedPNL)), Total $\(String(format: "%.2f", totalPNL))")
            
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
