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
    @Published var currentTrade: MysteryTrade?
    @Published var lastTrade: MysteryTrade?

    @Published var currentPNL: Double = 0.0
    @Published var currentPNLPercent: Double = 0.0
    @Published var finalPNL: Double = 0.0
    @Published var realizedPNL: Double = 0.0
    @Published var realizedPrincipal: Double = 0.0

    @Published var currentPrincipal: Double = 0.0
    @Published var subPositions: [SubPosition] = []
    @Published var entryPrice: Double = 0.0
    @Published var closePrice: Double = 0.0
    @Published var closeTime: Date = Date()

    @Published var totalBuys: Int = 1
    @Published var totalBuyAmount: Double = 0.0
    @Published var totalSells: Int = 0
    @Published var totalSellAmount: Double = 0.0

    @Published var activeTradeId: String?
    @Published var backendPositionId: String?
    @Published var tradeError: String?

    @Published var pendingOverlayText: String? = nil
    @Published var pendingOverlayType: ChartOverlayType = .buy
    @Published var chartMarkers: [ChartMarker] = []
    @Published var chartTickCount: Int = 0
    @Published var finalTickHistory: [CGFloat] = []
    @Published var priceHistory: [Double] = []

    @Published var lastBackendPNLUpdate: Date?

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

    static var demoMode: Bool = false

    var currentUserId: String?

    // MARK: - Demo Configuration

    private struct VideoDemoConfig {
        static let asset = "BTC"
        static let direction = "LONG"
        static let leverage = 1000.0
        static let entryPrice = 95100.00
        static let tradeDuration: TimeInterval = 30.0
        static let targetProfitPercent = 60.0
    }

    private struct GeoDemoConfig {
        static let markets = AppConfig.demoMarkets
        static let directions = ["LONG", "SHORT"]
        static let minLeverage: Double = 500
        static let maxLeverage: Double = 1000
        static let tradeDuration: TimeInterval = 25.0
        static let minTargetPercent: Double = -80.0
        static let maxTargetPercent: Double = 120.0
        static let fallbackPrices: [String: Double] = [
            "BTC": 97000, "ETH": 2700, "SOL": 180, "DOGE": 0.25,
            "kPEPE": 0.000012, "SUI": 3.5, "LINK": 18, "AAVE": 260
        ]
    }

    private var activeDemoAsset: String = "BTC"
    private var activeDemoDirection: String = "LONG"
    private var activeDemoLeverage: Double = 1000.0
    private var activeDemoEntryPrice: Double = 95100.0
    private var activeDemoTargetPercent: Double = 60.0
    private var activeDemoTradeDuration: TimeInterval = 30.0
    private var demoPriceNoise: [Double] = []

    private static let demoBalanceKey = "demo_mode_balance"

    static var isGeoDemoMode: Bool { false }

    // MARK: - Private State

    private var uiUpdateTask: Task<Void, Never>?
    private var demoPnlTask: Task<Void, Never>?

    private var priceFeed: PriceFeedManager { PriceFeedManager.shared }
    private var tradeService: HyperliquidTradeService { HyperliquidTradeService.shared }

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

    // MARK: - Balance

    func loadDemoBalance() {
        let saved = UserDefaults.standard.double(forKey: Self.demoBalanceKey)
        if saved > 0 {
            balance = saved
        } else {
            balance = AppConfig.demoInitialBalance
            saveDemoBalance()
        }
    }

    private func saveDemoBalance() {
        guard Self.demoMode else { return }
        UserDefaults.standard.set(balance, forKey: Self.demoBalanceKey)
    }

    func resetDemoBalance() {
        balance = AppConfig.demoInitialBalance
        saveDemoBalance()
    }

    func refreshHyperliquidBalance(wallet: String) async {
        guard !Self.demoMode else { return }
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
        guard !isSpinning && !hasActiveTrade else { return }
        currentUserId = userId

        if Self.demoMode {
            if balance <= 0 { loadDemoBalance() }
            guard balance >= betAmount else {
                tradeError = "Insufficient demo balance. Available: $\(String(format: "%.2f", balance))"
                return
            }
            balance -= betAmount
            saveDemoBalance()
            beginSpin()
            Task { await performDemoSpin() }
            return
        }

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else {
            tradeError = "Wallet not connected"
            return
        }

        beginSpin()
        Task { await performHyperliquidOpen(wallet: walletAddress) }
    }

    func closePosition(userId: String? = nil) {
        guard let trade = currentTrade, !isClosing else { return }
        currentUserId = userId
        cancelMonitoringTasks()
        isClosing = true
        HapticManager.shared.positionClosed()

        if Self.demoMode {
            Task { await performDemoClose(trade: trade) }
            return
        }

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else {
            tradeError = "Wallet not connected"
            isClosing = false
            return
        }

        Task { await performHyperliquidClose(trade: trade, wallet: walletAddress) }
    }

    func liquidate() {
        closePosition(userId: currentUserId)
    }

    func resetForNewSpin() {
        cancelMonitoringTasks()
        tradeService.stopPNLPolling()
        LiveActivityManager.shared.endLiveActivity()

        if Self.demoMode {
            saveDemoBalance()
        } else if let walletAddress = PrivyManager.shared.embeddedWalletAddress {
            Task { await refreshHyperliquidBalance(wallet: walletAddress) }
        }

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

    func restoreOpenPosition() async {
        if Self.demoMode {
            print("🎬 DEMO: Skipping position restore")
            return
        }

        guard currentTrade == nil && !isSpinning && spinProgress == .idle else {
            print("⏭️ Skip position restore - already have active trade or spinning")
            return
        }

        guard let walletAddress = PrivyManager.shared.embeddedWalletAddress else { return }

        do {
            guard let restored = try await tradeService.restoreOpenPosition(wallet: walletAddress) else {
                print("✅ No open positions to restore")
                return
            }

            print("🔄 Restoring HL position: \(restored.trade.asset) \(restored.trade.direction)")

            currentTrade = restored.trade
            backendPositionId = restored.trade.backendPositionId
            activeTradeId = restored.trade.backendPositionId
            entryPrice = restored.entryPrice
            currentPNL = restored.pnl
            currentPNLPercent = restored.pnlPercent
            currentPrincipal = restored.principal
            betAmount = restored.principal
            totalBuyAmount = restored.principal
            subPositions = [restored.subPosition]

            withAnimation(.easeInOut(duration: 0.3)) {
                spinProgress = .complete
            }

            if let tradeId = restored.trade.backendPositionId {
                LiveActivityManager.shared.startLiveActivity(
                    tradeId: tradeId,
                    asset: restored.trade.asset,
                    direction: restored.trade.direction,
                    leverage: restored.trade.leverage,
                    betAmount: restored.principal,
                    entryPrice: restored.entryPrice
                )
            }

            startHyperliquidMonitoring(wallet: walletAddress, asset: restored.trade.asset)
            print("✅ Position restored: \(restored.trade.asset) @ $\(String(format: "%.2f", restored.entryPrice))")
        } catch {
            print("⚠️ Failed to restore HL position: \(error.localizedDescription)")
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

    private func applyOpenResult(_ result: HLTradeOpenResult) {
        entryPrice = result.entryPrice
        let positionId = result.backendPositionId ?? result.asset
        backendPositionId = positionId

        currentTrade = MysteryTrade(
            betAmount: result.betAmount,
            asset: result.asset,
            leverage: "\(result.leverage)x",
            actualLeverage: Double(result.leverage),
            direction: result.direction,
            backendPositionId: positionId
        )

        subPositions = [SubPosition(
            principal: result.betAmount,
            entryPrice: result.entryPrice,
            timestamp: Date(),
            coin: result.asset,
            sizeMultiplier: 1.0
        )]
        currentPrincipal = result.betAmount
        totalBuyAmount = result.betAmount
        chartMarkers = [ChartMarker(type: .buy, tickIndex: 0, pnlValue: 0)]
        currentPNL = result.initialPNL
        currentPNLPercent = result.initialPNLPercent
    }

    // MARK: - Demo Mode

    private func randomizeGeoDemoParams() {
        activeDemoAsset = GeoDemoConfig.markets.randomElement() ?? "BTC"
        activeDemoDirection = GeoDemoConfig.directions.randomElement() ?? "LONG"
        let rawLeverage = Double.random(in: GeoDemoConfig.minLeverage...GeoDemoConfig.maxLeverage)
        activeDemoLeverage = (rawLeverage / 50).rounded() * 50

        let livePrice = priceFeed.getPrice(for: HyperliquidAssets.hyperliquidSymbol(for: activeDemoAsset))
        activeDemoEntryPrice = livePrice > 0 ? livePrice : (
            GeoDemoConfig.fallbackPrices[activeDemoAsset] ??
            GeoDemoConfig.fallbackPrices[HyperliquidAssets.hyperliquidSymbol(for: activeDemoAsset)] ??
            1000.0
        )
        activeDemoTargetPercent = Double.random(in: GeoDemoConfig.minTargetPercent...GeoDemoConfig.maxTargetPercent)
        activeDemoTradeDuration = GeoDemoConfig.tradeDuration
    }

    private func performDemoSpin() async {
        if Self.isGeoDemoMode {
            randomizeGeoDemoParams()
        } else {
            activeDemoAsset = VideoDemoConfig.asset
            activeDemoDirection = VideoDemoConfig.direction
            activeDemoLeverage = VideoDemoConfig.leverage
            activeDemoEntryPrice = VideoDemoConfig.entryPrice
            activeDemoTargetPercent = VideoDemoConfig.targetProfitPercent
            activeDemoTradeDuration = VideoDemoConfig.tradeDuration
        }

        demoPriceNoise = (0..<200).map { _ in Double.random(in: -0.3...0.3) }

        entryPrice = activeDemoEntryPrice
        backendPositionId = "demo-\(UUID().uuidString.prefix(8))"

        let leverageDisplay = "\(Int(activeDemoLeverage))x"
        currentTrade = MysteryTrade(
            betAmount: betAmount,
            asset: activeDemoAsset,
            leverage: leverageDisplay,
            actualLeverage: activeDemoLeverage,
            direction: activeDemoDirection,
            backendPositionId: backendPositionId
        )

        subPositions = [SubPosition(
            principal: betAmount,
            entryPrice: activeDemoEntryPrice,
            timestamp: Date(),
            coin: activeDemoAsset,
            sizeMultiplier: 1.0
        )]
        currentPrincipal = betAmount
        totalBuyAmount = betAmount
        chartMarkers = [ChartMarker(type: .buy, tickIndex: 0, pnlValue: 0)]
        currentPNL = -betAmount * 0.03
        currentPNLPercent = (currentPNL / betAmount) * 100.0

        await animateSlotLock(startMonitoring: true, wallet: nil, asset: activeDemoAsset)
    }

    private func performDemoClose(trade: MysteryTrade) async {
        let remainingPNL = currentPNL * (currentPrincipal / max(totalBuyAmount - totalSellAmount, 1))
        finalPNL = remainingPNL
        closePrice = entryPrice * (1 + finalPNL / (activeDemoLeverage * currentPrincipal))
        balance += currentPrincipal + finalPNL
        if balance < 0 { balance = 0 }
        saveDemoBalance()
        closeTime = Date()
        await animateReveal(trade: trade)
        isClosing = false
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

        activeTradeId = backendPositionId

        if let trade = currentTrade, let tradeId = activeTradeId ?? backendPositionId {
            LiveActivityManager.shared.startLiveActivity(
                tradeId: tradeId,
                asset: trade.asset,
                direction: trade.direction,
                leverage: trade.leverage,
                betAmount: trade.betAmount,
                entryPrice: entryPrice
            )
        }

        guard startMonitoring else { return }

        if Self.demoMode {
            startDemoPNLUpdates()
        } else if let wallet {
            startHyperliquidMonitoring(wallet: wallet, asset: asset)
        }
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

        activeTradeId = nil
        LiveActivityManager.shared.endLiveActivity(finalPNL: finalPNL)
    }

    // MARK: - Monitoring

    private func startHyperliquidMonitoring(wallet: String, asset: String) {
        cancelMonitoringTasks()

        tradeService.startPNLPolling(wallet: wallet, asset: asset) { [weak self] pnl, pnlPercent in
            guard let self else { return }
            self.currentPNL = pnl
            self.currentPNLPercent = pnlPercent
            self.lastBackendPNLUpdate = Date()
        }

        uiUpdateTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { break }
                guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { continue }

                let currentPrice = self.getLivePrice(for: trade.asset)
                if currentPrice > 0 {
                    self.priceHistory.append(currentPrice)
                    if self.priceHistory.count > 50 { self.priceHistory.removeFirst() }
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

    private func startDemoPNLUpdates() {
        cancelMonitoringTasks()

        let leverage = activeDemoLeverage
        let targetPercent = activeDemoTargetPercent
        let duration = activeDemoTradeDuration
        let isGeo = Self.isGeoDemoMode

        demoPnlTask = Task { @MainActor in
            var tickIndex = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { break }
                guard self.hasActiveTrade && !self.isClosing, let trade = self.currentTrade else { continue }

                let elapsed = Date().timeIntervalSince(trade.timestamp)
                let progress = min(elapsed / duration, 1.0)
                let baseProgress = 1 - pow(1 - progress, 1.8)
                let targetPNL = self.betAmount * (targetPercent / 100.0)
                var simulatedPNL = targetPNL * baseProgress

                let wave1 = sin(elapsed * 0.8) * self.betAmount * 0.25
                let wave2 = sin(elapsed * 1.5) * self.betAmount * 0.15
                let wave3 = sin(elapsed * 2.8) * self.betAmount * 0.08
                let waveStrength = max(0.2, 1.0 - progress * 0.7)
                simulatedPNL += (wave1 + wave2 + wave3) * waveStrength

                let noiseIndex = tickIndex % self.demoPriceNoise.count
                if self.demoPriceNoise.indices.contains(noiseIndex) {
                    simulatedPNL += self.demoPriceNoise[noiseIndex] * self.betAmount * 0.05
                }

                if isGeo {
                    simulatedPNL = max(simulatedPNL, -self.currentPrincipal * 0.9)
                } else {
                    if elapsed < 5.0 {
                        let earlyBoost = (elapsed / 5.0) * self.betAmount * 0.3
                        simulatedPNL = simulatedPNL - self.betAmount * 0.15 + earlyBoost
                    }
                    if elapsed >= 5.0 && elapsed < 15.0 {
                        let minPNL = self.betAmount * 0.05 * ((elapsed - 5.0) / 10.0)
                        simulatedPNL = max(simulatedPNL, minPNL)
                    }
                    if elapsed >= 15.0 {
                        let lockInProgress = (elapsed - 15.0) / 5.0
                        simulatedPNL = max(simulatedPNL, targetPNL * (0.5 + 0.5 * lockInProgress))
                    }
                }

                self.currentPNL = simulatedPNL
                self.currentPNLPercent = (simulatedPNL / self.betAmount) * 100.0

                let simulatedPrice = self.entryPrice * (1 + simulatedPNL / (leverage * self.betAmount))
                self.priceHistory.append(simulatedPrice)
                if self.priceHistory.count > 200 { self.priceHistory.removeFirst() }

                self.updateLiveActivity(currentPrice: simulatedPrice, elapsedTime: elapsed)

                if isGeo && self.currentPNL <= -self.currentPrincipal * 0.95 {
                    self.liquidate()
                }
                tickIndex += 1
            }
        }
    }

    private func cancelMonitoringTasks() {
        uiUpdateTask?.cancel()
        demoPnlTask?.cancel()
        uiUpdateTask = nil
        demoPnlTask = nil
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
