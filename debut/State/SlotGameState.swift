import SwiftUI
import Combine

// MARK: - Slot Game State
/// Orchestrates slot machine UI state and delegates trading to HyperliquidTradeService
@MainActor
class SlotGameState: ObservableObject {

    // MARK: - Published State

    @Published var balance: Double = 0.0
    @Published var betAmount: Double = 10.0

    @Published var isSpinning = false
    @Published var isClosing = false
    @Published var spinProgress: SpinProgress = .idle
    
    // Multi-position support
    @Published var openPositions: [OpenPosition] = []
    @Published var selectedPositionId: UUID?
    @Published var lastTrade: MysteryTrade?
    
    // Maximum concurrent positions
    static let maxConcurrentPositions = 10
    
    // Legacy single-position computed properties (for backward compatibility)
    var currentTrade: MysteryTrade? {
        selectedPosition?.trade
    }

    @Published var finalPNL: Double = 0.0
    @Published var closePrice: Double = 0.0
    @Published var closeTime: Date = Date()
    
    // These are now computed from selectedPosition for backward compatibility
    var currentPNL: Double {
        get { selectedPosition?.pnl ?? 0 }
        set { updateSelectedPosition { $0.pnl = newValue } }
    }
    
    var currentPNLPercent: Double {
        get { selectedPosition?.pnlPercent ?? 0 }
        set { updateSelectedPosition { $0.pnlPercent = newValue } }
    }
    
    var realizedPNL: Double {
        get { selectedPosition?.realizedPNL ?? 0 }
        set { updateSelectedPosition { $0.realizedPNL = newValue } }
    }
    
    var realizedPrincipal: Double {
        get { selectedPosition?.realizedPrincipal ?? 0 }
        set { updateSelectedPosition { $0.realizedPrincipal = newValue } }
    }

    var currentPrincipal: Double {
        get { selectedPosition?.principal ?? 0 }
        set { updateSelectedPosition { $0.principal = newValue } }
    }
    
    var subPositions: [SubPosition] {
        get { selectedPosition?.subPositions ?? [] }
        set { updateSelectedPosition { $0.subPositions = newValue } }
    }
    
    var entryPrice: Double {
        get { selectedPosition?.entryPrice ?? 0 }
        set { updateSelectedPosition { $0.entryPrice = newValue } }
    }

    var totalBuys: Int {
        get { selectedPosition?.totalBuys ?? 1 }
        set { updateSelectedPosition { $0.totalBuys = newValue } }
    }
    
    var totalBuyAmount: Double {
        get { selectedPosition?.totalBuyAmount ?? 0 }
        set { updateSelectedPosition { $0.totalBuyAmount = newValue } }
    }
    
    var totalSells: Int {
        get { selectedPosition?.totalSells ?? 0 }
        set { updateSelectedPosition { $0.totalSells = newValue } }
    }
    
    var totalSellAmount: Double {
        get { selectedPosition?.totalSellAmount ?? 0 }
        set { updateSelectedPosition { $0.totalSellAmount = newValue } }
    }

    var activeTradeId: String? {
        selectedPosition?.positionId
    }
    
    var backendPositionId: String? {
        get { selectedPosition?.positionId }
        set { /* no-op, managed via openPositions */ }
    }
    
    @Published var tradeError: String?

    @Published var pendingOverlayText: String? = nil
    @Published var pendingOverlayType: ChartOverlayType = .buy
    
    var chartMarkers: [ChartMarker] {
        get { selectedPosition?.chartMarkers ?? [] }
        set { updateSelectedPosition { $0.chartMarkers = newValue } }
    }
    
    var chartTickCount: Int {
        get { selectedPosition?.chartTickCount ?? 0 }
        set { updateSelectedPosition { $0.chartTickCount = newValue } }
    }
    
    @Published var finalTickHistory: [CGFloat] = []
    
    var priceHistory: [Double] {
        get { selectedPosition?.priceHistory ?? [] }
        set { updateSelectedPosition { $0.priceHistory = newValue } }
    }

    var lastBackendPNLUpdate: Date? {
        get { selectedPosition?.lastBackendPNLUpdate }
        set { updateSelectedPosition { $0.lastBackendPNLUpdate = newValue } }
    }
    
    // MARK: - Multi-Position Helpers
    
    var selectedPosition: OpenPosition? {
        guard let id = selectedPositionId else {
            return openPositions.first
        }
        return openPositions.first { $0.id == id }
    }
    
    var selectedPositionIndex: Int? {
        guard let id = selectedPositionId else {
            return openPositions.isEmpty ? nil : 0
        }
        return openPositions.firstIndex { $0.id == id }
    }
    
    private func updateSelectedPosition(_ update: (inout OpenPosition) -> Void) {
        guard let index = selectedPositionIndex else { return }
        update(&openPositions[index])
    }
    
    func selectPosition(_ position: OpenPosition) {
        selectedPositionId = position.id
    }
    
    func selectPosition(at index: Int) {
        guard index < openPositions.count else { return }
        selectedPositionId = openPositions[index].id
    }
    
    // Aggregate PNL across all positions
    var totalPNL: Double {
        openPositions.reduce(0) { $0 + $1.pnl }
    }
    
    var totalPNLPercent: Double {
        let totalPrincipal = openPositions.reduce(0) { $0 + $1.principal }
        guard totalPrincipal > 0 else { return 0 }
        return (totalPNL / totalPrincipal) * 100
    }
    
    var totalPositionSize: Double {
        openPositions.reduce(0) { $0 + $1.principal }
    }
    
    var canOpenNewPosition: Bool {
        openPositions.count < Self.maxConcurrentPositions && !isSpinning
    }

    @Published var selectedAsset: String = "BTC"
    @Published var selectedLeverage: Int = 10
    @Published var selectedDirection: String = "LONG"

    static let availableLeverages = [1, 2, 3, 5, 10, 15, 20, 25, 30, 40, 50]
    static let availableDirections = ["LONG", "SHORT"]

    @Published var showingAssetPicker = false
    @Published var showingLeveragePicker = false

    func toggleDirection() {
        selectedDirection = selectedDirection == "LONG" ? "SHORT" : "LONG"
    }

    var currentUserId: String?

    // MARK: - Private State

    private var uiUpdateTask: Task<Void, Never>?

    private var priceFeed: PriceFeedManager { PriceFeedManager.shared }
    private var tradeService: HyperliquidTradeService { HyperliquidTradeService.shared }

    /// Sampled chart series for portfolio-first multi-position chart.
    let portfolioChartStore = PortfolioChartSeriesStore()

    @Published var chartSnapshot: ChartFrameSnapshot = .empty

    /// Data clock for position + chart sampling (~20 Hz).
    private static let monitoringIntervalMs: UInt64 = 50

    // MARK: - Computed Properties

    var displayPNL: Double { currentPNL }
    var displayFinalPNL: Double { finalPNL }
    var displayRealizedPNL: Double { realizedPNL }
    var displayPNLPercent: Double { currentPNLPercent }

    var hasActiveTrade: Bool {
        !openPositions.isEmpty &&
        (spinProgress == .complete || spinProgress == .revealing ||
         spinProgress == .assetRevealed || spinProgress == .leverageRevealed ||
         spinProgress == .directionRevealed)
    }
    
    var hasAnyOpenPosition: Bool {
        !openPositions.isEmpty
    }

    var isRevealing: Bool {
        spinProgress == .revealing || spinProgress == .assetRevealed ||
        spinProgress == .leverageRevealed || spinProgress == .directionRevealed
    }

    // MARK: - Balance

    func refreshHyperliquidBalance(wallet: String) async {
        do {
            let account = try await tradeService.fetchBalance(wallet: wallet)
            balance = account.withdrawable
        } catch {
            print("⚠️ Failed to refresh HL balance: \(error.localizedDescription)")
        }
    }

    // MARK: - Public Actions

    func getLivePrice(for asset: String) -> Double {
        priceFeed.getPrice(for: asset)
    }

    func placeBet(userId: String? = nil) {
        guard !isSpinning else { return }
        guard canOpenNewPosition else {
            tradeError = "Maximum \(Self.maxConcurrentPositions) positions allowed"
            return
        }
        currentUserId = userId

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else {
            tradeError = "Wallet not connected"
            return
        }

        beginSpin()
        Task { await performHyperliquidOpen(wallet: walletAddress) }
    }

    func closePosition(userId: String? = nil, positionId: UUID? = nil) {
        let targetId = positionId ?? selectedPositionId ?? openPositions.first?.id
        guard let id = targetId,
              let position = openPositions.first(where: { $0.id == id }),
              !isClosing else { return }
        
        currentUserId = userId
        cancelMonitoringTasks()
        isClosing = true
        HapticManager.shared.positionClosed()

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else {
            tradeError = "Wallet not connected"
            isClosing = false
            return
        }

        Task { await performHyperliquidClose(trade: position.trade, wallet: walletAddress) }
    }

    func doubleDown(positionId: UUID? = nil) {
        let targetId = positionId ?? selectedPositionId ?? openPositions.first?.id
        guard let id = targetId,
              let position = openPositions.first(where: { $0.id == id }),
              !isClosing else { return }

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else {
            tradeError = "Wallet not connected"
            return
        }

        let backendId = position.positionId ?? position.asset
        Task {
            await performHyperliquidAdd(
                positionId: id,
                backendPositionId: backendId,
                additionalAmount: position.principal,
                wallet: walletAddress
            )
        }
    }

    func sellHalfPosition(positionId: UUID? = nil) {
        let targetId = positionId ?? selectedPositionId ?? openPositions.first?.id
        guard let id = targetId,
              let position = openPositions.first(where: { $0.id == id }),
              !isClosing else { return }

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else {
            tradeError = "Wallet not connected"
            return
        }

        let backendId = position.positionId ?? position.asset
        Task {
            await performHyperliquidSellHalf(
                positionId: id,
                backendPositionId: backendId,
                wallet: walletAddress
            )
        }
    }
    
    func closeAllPositions(userId: String? = nil) {
        guard !openPositions.isEmpty, !isClosing else { return }
        closePosition(userId: userId, positionId: openPositions.first?.id)
    }

    func liquidate() {
        closePosition(userId: currentUserId)
    }

    func resetForNewSpin() {
        cancelMonitoringTasks()
        tradeService.stopPNLPolling()
        LiveActivityManager.shared.endLiveActivity()

        if let walletAddress = PrivyManager.shared.embeddedWalletAddress {
            Task { await refreshHyperliquidBalance(wallet: walletAddress) }
        }

        if let trade = currentTrade {
            lastTrade = trade
        }

        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            // Remove the currently selected/closed position
            if let id = selectedPositionId {
                openPositions.removeAll { $0.id == id }
            } else {
                openPositions.removeAll()
            }
            
            // Select next position if any remain
            selectedPositionId = openPositions.first?.id
            
            finalPNL = 0.0
            finalTickHistory = []
            isClosing = false
            
            // Reset to idle only if no positions remain
            if openPositions.isEmpty {
                spinProgress = .idle
                portfolioChartStore.reset()
                chartSnapshot = .empty
            } else {
                spinProgress = .complete
                if let walletAddress = PrivyManager.shared.embeddedWalletAddress {
                    startPositionMonitoring(wallet: walletAddress)
                }
            }
            
            tradeError = nil
        }
    }
    
    func resetAllPositions() {
        cancelMonitoringTasks()
        tradeService.stopPNLPolling()
        LiveActivityManager.shared.endLiveActivity()

        if let walletAddress = PrivyManager.shared.embeddedWalletAddress {
            Task { await refreshHyperliquidBalance(wallet: walletAddress) }
        }

        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            openPositions.removeAll()
            selectedPositionId = nil
            finalPNL = 0.0
            finalTickHistory = []
            isClosing = false
            spinProgress = .idle
            tradeError = nil
            portfolioChartStore.reset()
            chartSnapshot = .empty
        }
    }

    func restoreOpenPosition() async {
        guard openPositions.isEmpty && !isSpinning && spinProgress == .idle else {
            print("⏭️ Skip position restore - already have positions or spinning")
            return
        }

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else { return }

        do {
            // Restore all open positions
            let restoredPositions = try await tradeService.restoreAllOpenPositions(wallet: walletAddress)
            
            guard !restoredPositions.isEmpty else {
                print("✅ No open positions to restore")
                return
            }
            
            for restored in restoredPositions {
                print("🔄 Restoring HL position: \(restored.trade.asset) \(restored.trade.direction)")

                var newPosition = OpenPosition(
                    trade: restored.trade,
                    entryPrice: restored.entryPrice,
                    principal: restored.principal
                )
                newPosition.pnl = restored.pnl
                newPosition.pnlPercent = restored.pnlPercent
                newPosition.subPositions = [restored.subPosition]
                
                openPositions.append(newPosition)
            }
            
            // Select the first restored position
            selectedPositionId = openPositions.first?.id

            withAnimation(.easeInOut(duration: 0.3)) {
                spinProgress = .complete
            }

            // Start live activity for the first position
            if let position = openPositions.first,
               let tradeId = position.positionId {
                LiveActivityManager.shared.startLiveActivity(
                    tradeId: tradeId,
                    asset: position.asset,
                    direction: position.direction,
                    leverage: position.leverage,
                    betAmount: position.principal,
                    entryPrice: position.entryPrice
                )
            }

            // Start monitoring for all positions
            startPositionMonitoring(wallet: walletAddress)
            print("✅ Restored \(openPositions.count) positions")
        } catch {
            print("⚠️ Failed to restore HL positions: \(error.localizedDescription)")
        }
    }

    // MARK: - Spin Setup

    private func beginSpin() {
        isSpinning = true
        spinProgress = .spinning
        finalPNL = 0
        tradeError = nil
        currentPrincipal = betAmount
        subPositions = []
        totalBuys = 1
        totalBuyAmount = betAmount
        totalSells = 0
        totalSellAmount = 0
        realizedPNL = 0.0
        realizedPrincipal = 0.0
        HapticManager.shared.spinStart()
    }

    // MARK: - Hyperliquid Trading

    private func performHyperliquidOpen(wallet: String) async {
        do {
            let account = try await tradeService.fetchBalance(wallet: wallet)
            guard account.withdrawable >= betAmount else {
                tradeError = "Add USDC to your Hyperliquid account. Available: $\(String(format: "%.2f", account.withdrawable))"
                isSpinning = false
                spinProgress = .idle
                return
            }
            balance = account.withdrawable

            let result = try await tradeService.openPosition(
                asset: selectedAsset,
                direction: selectedDirection,
                leverage: selectedLeverage,
                collateralUSD: betAmount,
                wallet: wallet
            )

            applyOpenResult(result)
            print("✅ HL Position: \(result.direction) \(result.asset) @ $\(String(format: "%.2f", result.entryPrice))")
            await animateSlotLock(startMonitoring: true, wallet: wallet, asset: result.asset)
        } catch {
            print("❌ HL open failed: \(error.localizedDescription)")
            tradeError = error.localizedDescription
            isSpinning = false
            spinProgress = .idle
            HapticManager.shared.positionClosed()
        }
    }

    private func performHyperliquidClose(trade: MysteryTrade, wallet: String) async {
        do {
            let result = try await tradeService.closePosition(
                asset: trade.asset,
                wallet: wallet,
                currentPNL: currentPNL,
                positionId: backendPositionId ?? trade.backendPositionId
            )

            closePrice = result.closePrice
            closeTime = Date()
            finalPNL = result.finalPNL
            tradeService.stopPNLPolling()
            lastTrade = currentTrade

            print("✅ HL Close: \(trade.asset) @ $\(String(format: "%.2f", result.closePrice)), PNL: $\(String(format: "%.2f", result.finalPNL))")
            await animateReveal(trade: trade)
            isClosing = false
            await refreshHyperliquidBalance(wallet: wallet)
        } catch {
            print("❌ HL close failed: \(error.localizedDescription)")
            tradeError = error.localizedDescription
            isClosing = false
        }
    }

    private func performHyperliquidAdd(
        positionId: UUID,
        backendPositionId: String,
        additionalAmount: Double,
        wallet: String
    ) async {
        do {
            let result = try await tradeService.addToPosition(
                positionId: backendPositionId,
                additionalCollateralUSD: additionalAmount
            )

            await MainActor.run {
                guard let index = openPositions.firstIndex(where: { $0.id == positionId }) else { return }
                var position = openPositions[index]
                position.principal = result.betAmount
                position.entryPrice = result.entryPrice
                position.pnl = result.initialPNL
                position.pnlPercent = result.initialPNLPercent
                position.totalBuys += 1
                position.totalBuyAmount += additionalAmount
                position.subPositions.append(SubPosition(
                    principal: additionalAmount,
                    entryPrice: result.entryPrice,
                    timestamp: Date(),
                    coin: result.asset,
                    sizeMultiplier: 1.0
                ))
                position.chartMarkers.append(ChartMarker(type: .buy, tickIndex: position.chartTickCount, pnlValue: result.initialPNL))
                openPositions[index] = position
                tradeError = nil
            }

            await refreshHyperliquidBalance(wallet: wallet)
            HapticManager.shared.tradeComplete()
        } catch {
            await MainActor.run {
                tradeError = error.localizedDescription
            }
            print("❌ HL add failed: \(error.localizedDescription)")
        }
    }

    private func performHyperliquidSellHalf(
        positionId: UUID,
        backendPositionId: String,
        wallet: String
    ) async {
        do {
            let result = try await tradeService.sellHalf(positionId: backendPositionId)

            await MainActor.run {
                guard let index = openPositions.firstIndex(where: { $0.id == positionId }) else { return }
                var position = openPositions[index]
                position.principal = result.remainingPrincipal
                position.realizedPNL += result.realizedPnl
                position.realizedPrincipal += result.halfAmount
                position.totalSells += 1
                position.totalSellAmount += result.halfAmount
                position.chartMarkers.append(ChartMarker(type: .sell, tickIndex: position.chartTickCount, pnlValue: result.realizedPnl))
                openPositions[index] = position
                tradeError = nil
            }

            await refreshHyperliquidBalance(wallet: wallet)
            HapticManager.shared.tradeComplete()
        } catch {
            await MainActor.run {
                tradeError = error.localizedDescription
            }
            print("❌ HL sell half failed: \(error.localizedDescription)")
        }
    }

    private func applyOpenResult(_ result: HLTradeOpenResult) {
        let positionId = result.backendPositionId ?? result.asset

        let trade = MysteryTrade(
            betAmount: result.betAmount,
            asset: result.asset,
            leverage: "\(result.leverage)x",
            actualLeverage: Double(result.leverage),
            direction: result.direction,
            backendPositionId: positionId
        )

        var newPosition = OpenPosition(
            trade: trade,
            entryPrice: result.entryPrice,
            principal: result.betAmount
        )
        newPosition.pnl = result.initialPNL
        newPosition.pnlPercent = result.initialPNLPercent
        
        openPositions.append(newPosition)
        selectedPositionId = newPosition.id
    }

    // MARK: - Animation

    private func animateSlotLock(startMonitoring: Bool, wallet: String?, asset: String) async {
        try? await Task.sleep(for: .milliseconds(600))
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { spinProgress = .assetLocked }
        HapticManager.shared.slotLock()

        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { spinProgress = .leverageLocked }
        HapticManager.shared.slotLock()

        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { spinProgress = .directionLocked }
        HapticManager.shared.slotLock()

        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            spinProgress = .complete
            isSpinning = false
        }
        HapticManager.shared.tradeComplete()

        if let trade = currentTrade, let tradeId = activeTradeId ?? selectedPosition?.positionId {
            LiveActivityManager.shared.startLiveActivity(
                tradeId: tradeId,
                asset: trade.asset,
                direction: trade.direction,
                leverage: trade.leverage,
                betAmount: trade.betAmount,
                entryPrice: selectedPosition?.entryPrice ?? 0
            )
        }

        guard startMonitoring, let wallet else { return }

        startPositionMonitoring(wallet: wallet)
    }

    private func animateReveal(trade: MysteryTrade) async {
        withAnimation(.easeOut(duration: 0.3)) { spinProgress = .revealing }
        HapticManager.shared.lightTap()
        try? await Task.sleep(for: .milliseconds(500))

        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { spinProgress = .assetRevealed }
        HapticManager.shared.slotReveal()
        try? await Task.sleep(for: .milliseconds(500))

        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { spinProgress = .leverageRevealed }
        HapticManager.shared.slotReveal()
        try? await Task.sleep(for: .milliseconds(500))

        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { spinProgress = .directionRevealed }
        HapticManager.shared.slotReveal()
        try? await Task.sleep(for: .milliseconds(200))
        HapticManager.shared.revealComplete()

        LiveActivityManager.shared.endLiveActivity(finalPNL: finalPNL)
    }

    // MARK: - Monitoring

    /// Unified monitoring for all open positions: price-derived PNL + chart sampling.
    private func startPositionMonitoring(wallet: String) {
        cancelMonitoringTasks()
        tradeService.stopPNLPolling()

        portfolioChartStore.reconcile(
            positions: openPositions,
            selectedPositionId: selectedPositionId
        )
        chartSnapshot = portfolioChartStore.snapshot

        uiUpdateTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(Self.monitoringIntervalMs))
                guard !Task.isCancelled else { break }
                guard !self.openPositions.isEmpty && !self.isClosing else { continue }

                self.updateAllPositionsFromPrices()
                self.portfolioChartStore.sample(
                    from: self.openPositions,
                    selectedPositionId: self.selectedPositionId
                )
                self.chartSnapshot = self.portfolioChartStore.snapshot

                if let trade = self.currentTrade {
                    let currentPrice = self.getLivePrice(for: trade.asset)
                    self.updateLiveActivity(
                        currentPrice: currentPrice,
                        elapsedTime: Date().timeIntervalSince(trade.timestamp)
                    )
                }

                self.checkLiquidations()
            }
        }
    }

    private func updateAllPositionsFromPrices() {
        for index in openPositions.indices {
            let position = openPositions[index]
            let currentPrice = getLivePrice(for: position.asset)
            guard currentPrice > 0 else { continue }

            openPositions[index].priceHistory.append(currentPrice)
            if openPositions[index].priceHistory.count > 600 {
                openPositions[index].priceHistory.removeFirst()
            }

            let priceDelta = currentPrice - position.entryPrice
            let multiplier = position.direction == "LONG" ? 1.0 : -1.0
            let pnl = (priceDelta / position.entryPrice) * position.principal * position.actualLeverage * multiplier
            openPositions[index].pnl = pnl
            openPositions[index].pnlPercent = position.principal > 0 ? (pnl / position.principal) * 100 : 0

            openPositions[index].tickHistory.append(CGFloat(openPositions[index].pnlPercent))
            if openPositions[index].tickHistory.count > 600 {
                openPositions[index].tickHistory.removeFirst()
            }
            openPositions[index].chartTickCount += 1
        }
    }

    private func checkLiquidations() {
        for position in openPositions {
            if position.pnl <= -position.principal {
                closePosition(positionId: position.id)
                break
            }
        }
    }

    private func cancelMonitoringTasks() {
        uiUpdateTask?.cancel()
        uiUpdateTask = nil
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

    private func appendChartMarker(type: ChartOverlayType) {
        let normalizedPNL = CGFloat(max(-1, min(1, currentPNL / max(currentPrincipal * 0.25, 1))))
        chartMarkers.append(ChartMarker(type: type, tickIndex: chartTickCount, pnlValue: normalizedPNL))
    }
}
