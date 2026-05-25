import Foundation

// MARK: - Result Types

struct HLTradeOpenResult {
    let asset: String
    let direction: String
    let leverage: Int
    let entryPrice: Double
    let betAmount: Double
    let initialPNL: Double
    let initialPNLPercent: Double
    let backendPositionId: String?
}

struct HLTradeCloseResult {
    let closePrice: Double
    let finalPNL: Double
}

struct HLRestoredPosition {
    let trade: MysteryTrade
    let entryPrice: Double
    let principal: Double
    let pnl: Double
    let pnlPercent: Double
    let subPosition: SubPosition
}

struct HLSellHalfResult {
    let halfAmount: Double
    let realizedPnl: Double
    let remainingPrincipal: Double
}

struct HLAccountBalance {
    let withdrawable: Double
    let accountValue: Double
}

// MARK: - Hyperliquid Trade Service

/// Live trade execution goes through hitone-api; HyperliquidClient is read-only.
@MainActor
final class HyperliquidTradeService {
    static let shared = HyperliquidTradeService()

    private var hlClient: HyperliquidClient { HyperliquidClient.shared }
    private var backend: BackendAPIManager { BackendAPIManager.shared }
    private var pnlPollingTask: Task<Void, Never>?

    private init() {}

    // MARK: - Balance

    func fetchBalance(wallet: String) async throws -> HLAccountBalance {
        let state = try await hlClient.fetchUserState(address: wallet)
        let withdrawable = Double(state.withdrawable) ?? 0
        let accountValue = Double(state.marginSummary.accountValue) ?? withdrawable
        return HLAccountBalance(withdrawable: withdrawable, accountValue: accountValue)
    }

    // MARK: - Open / Close

    func openPosition(
        asset: String,
        direction: String,
        leverage: Int,
        collateralUSD: Double,
        wallet: String
    ) async throws -> HLTradeOpenResult {
        _ = wallet
        let prepared = try await backend.prepareOpenTrade(
            asset: asset,
            direction: direction,
            leverage: leverage,
            betAmount: collateralUSD
        )

        guard prepared.actions.count == 2 else {
            throw BackendError.validationError("Backend did not return the expected Hyperliquid actions to sign")
        }

        var signatures: [HyperliquidSignature] = []
        for action in prepared.actions {
            print("🔐 Signing prepared HL action: \(action.kind)")
            let signature = try await PrivyManager.shared.signTypedData(action.typedData)
            signatures.append(signature)
        }

        let response = try await backend.submitPreparedOpenTrade(
            requestId: prepared.requestId,
            signatures: signatures
        )

        guard let position = response.position else {
            throw BackendError.validationError(response.message)
        }

        let marketAsset = position.market.replacingOccurrences(of: "-PERP", with: "")
        let resolvedAsset = marketAsset.isEmpty ? asset : marketAsset
        let pnl = position.unrealizedPnl ?? 0
        let pnlPercent = position.pnlPercent ?? (collateralUSD > 0 ? (pnl / collateralUSD) * 100.0 : 0)

        return HLTradeOpenResult(
            asset: resolvedAsset,
            direction: position.side,
            leverage: Int(position.leverage),
            entryPrice: position.entryPrice,
            betAmount: position.collateral ?? collateralUSD,
            initialPNL: pnl,
            initialPNLPercent: pnlPercent,
            backendPositionId: position.positionId ?? resolvedAsset
        )
    }

    func closePosition(
        asset: String,
        wallet: String,
        currentPNL: Double,
        positionId: String? = nil
    ) async throws -> HLTradeCloseResult {
        _ = wallet
        let id = positionId ?? asset
        let prepared = try await backend.prepareCloseTrade(positionId: id)
        print("🔐 Signing prepared HL action: \(prepared.action.kind)")
        let signature = try await PrivyManager.shared.signTypedData(prepared.action.typedData)
        let response = try await backend.submitPreparedCloseTrade(
            requestId: prepared.requestId,
            signature: signature
        )

        let closePx = response.data?.price
            ?? response.closedPosition?.closePrice
            ?? 0
        let finalPnl = response.closedPosition?.realizedPnl ?? currentPNL

        return HLTradeCloseResult(closePrice: closePx, finalPNL: finalPnl)
    }

    // MARK: - Restore

    func restoreOpenPosition(wallet: String) async throws -> HLRestoredPosition? {
        let userState = try await hlClient.fetchUserState(address: wallet)

        guard let assetPosition = userState.assetPositions.first(where: {
            let (size, _) = $0.position.parsedSize
            return size > 0
        }) else {
            return nil
        }

        let position = assetPosition.position
        let (size, isLong) = position.parsedSize
        guard size > 0 else { return nil }

        let asset = position.coin
        let leverageInt = position.leverage.value
        let leverageDisplay = "\(leverageInt)x"
        let direction = isLong ? "LONG" : "SHORT"
        let entryPrice = position.entryPriceValue ?? 0
        let marginUsed = Double(position.marginUsed) ?? 0
        let principal = marginUsed > 0 ? marginUsed : (Double(position.positionValue) ?? 0) / Double(max(leverageInt, 1))
        let pnl = position.unrealizedPnlValue
        let pnlPercent = principal > 0 ? (pnl / principal) * 100.0 : 0

        var backendPositionId = asset
        if let matched = try? await backend.fetchPositions().positions.first(where: {
            $0.coin == asset || $0.market.replacingOccurrences(of: "-PERP", with: "") == asset
        }) {
            backendPositionId = matched.positionId ?? asset
        }

        let trade = MysteryTrade(
            betAmount: principal,
            timestamp: Date(),
            asset: asset,
            leverage: leverageDisplay,
            actualLeverage: Double(leverageInt),
            direction: direction,
            backendPositionId: backendPositionId
        )

        let subPosition = SubPosition(
            principal: principal,
            entryPrice: entryPrice,
            timestamp: Date(),
            coin: asset,
            sizeMultiplier: 1.0
        )

        return HLRestoredPosition(
            trade: trade,
            entryPrice: entryPrice,
            principal: principal,
            pnl: pnl,
            pnlPercent: pnlPercent,
            subPosition: subPosition
        )
    }

    // MARK: - PNL Polling

    func startPNLPolling(
        wallet: String,
        asset: String,
        onUpdate: @escaping @MainActor (Double, Double) -> Void
    ) {
        stopPNLPolling()
        pnlPollingTask = Task {
            while !Task.isCancelled {
                await pollPNL(wallet: wallet, asset: asset, onUpdate: onUpdate)
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func stopPNLPolling() {
        pnlPollingTask?.cancel()
        pnlPollingTask = nil
    }

    private func pollPNL(
        wallet: String,
        asset: String,
        onUpdate: @escaping @MainActor (Double, Double) -> Void
    ) async {
        do {
            let userState = try await hlClient.fetchUserState(address: wallet)
            if let assetPosition = userState.assetPositions.first(where: {
                $0.position.coin == asset || $0.position.coin == HyperliquidAssets.hyperliquidSymbol(for: asset)
            }) {
                let position = assetPosition.position
                let pnl = position.unrealizedPnlValue
                let marginUsed = Double(position.marginUsed) ?? 0
                let principal = marginUsed > 0 ? marginUsed : 1
                let pnlPercent = (pnl / principal) * 100.0
                await onUpdate(pnl, pnlPercent)
            }
        } catch {
            print("⚠️ HL PNL poll error: \(error.localizedDescription)")
        }
    }
}
