import Foundation
import ActivityKit
import WidgetKit
import SwiftUI

class LiveActivityManager {
    static let shared = LiveActivityManager()
    
    private var currentActivity: Activity<TradeActivityAttributes>?
    
    // MARK: - Enabled state from Settings
    // Controlled by user toggle in Settings
    private var isEnabled: Bool {
        return SettingsManager.shared.liveActivitiesEnabled
    }
    
    private init() {}
    
    // Check if Live Activities are available
    var isAvailable: Bool {
        guard isEnabled else { return false }
        return ActivityAuthorizationInfo().areActivitiesEnabled
    }
    
    // Start a Live Activity when a trade begins
    func startLiveActivity(
        tradeId: String,
        asset: String,
        direction: String,
        leverage: String,
        betAmount: Double,
        entryPrice: Double
    ) {
        // Skip if Live Activities are disabled
        guard isEnabled else {
            print("⏸️ Live Activities disabled - skipping start")
            return
        }
        
        // End any existing activity first
        endLiveActivity()
        
        let attributes = TradeActivityAttributes(
            tradeId: tradeId,
            asset: asset,
            direction: direction,
            leverage: leverage,
            betAmount: betAmount
        )
        
        let initialContentState = TradeActivityAttributes.ContentState(
            pnl: 0.0,
            pnlPercent: 0.0,
            currentPrice: entryPrice,
            entryPrice: entryPrice,
            isProfitable: true,
            elapsedTime: 0,
            priceHistory: [entryPrice], // Start with entry price
            tickHistory: [0.0], // Start with zero PNL
            markers: [] // No markers initially
        )
        
        let activityContent = ActivityContent(
            state: initialContentState,
            staleDate: Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        )
        
        do {
            let activity = try Activity<TradeActivityAttributes>.request(
                attributes: attributes,
                content: activityContent,
                pushType: .token
            )
            
            self.currentActivity = activity
            
            // Get push token for remote updates
            Task {
                for await token in activity.pushTokenUpdates {
                    let tokenString = token.map { String(format: "%02.2hhx", $0) }.joined()
                    print("📱 Live Activity Push Token: \(tokenString)")
                    // Send this token to your backend for remote updates
                    await sendPushTokenToBackend(tradeId: tradeId, token: tokenString)
                }
            }
            
            print("✅ Live Activity started for trade: \(tradeId)")
        } catch {
            print("❌ Failed to start Live Activity: \(error.localizedDescription)")
        }
    }
    
    // Update Live Activity with new PNL data
    func updateLiveActivity(
        pnl: Double,
        pnlPercent: Double,
        currentPrice: Double,
        entryPrice: Double,
        elapsedTime: TimeInterval,
        priceHistory: [Double] = [],
        tickHistory: [Double] = [],
        markers: [ChartMarker] = []
    ) {
        guard isEnabled else { return }
        guard let activity = currentActivity else { return }
        
        let isProfitable = pnl >= 0
        
        // Use provided price history or build from current price
        var priceHist = priceHistory
        if priceHist.isEmpty {
            // Build history from previous state
            let previousHistory = activity.content.state.priceHistory
            priceHist = Array(previousHistory.suffix(49)) // Keep last 49
            priceHist.append(currentPrice) // Add current price
        } else {
            // Limit to last 50 points
            priceHist = Array(priceHist.suffix(50))
        }
        
        // Use provided tick history or keep existing, but limit to last 50 points
        var tickHist = tickHistory
        if tickHist.isEmpty {
            // Keep existing tick history but limit it
            tickHist = activity.content.state.tickHistory
        }
        // Limit tick history to last 50 points to prevent payload size issues
        tickHist = Array(tickHist.suffix(50))
        
        // Convert ChartMarker to ActivityMarker and limit to last 20 markers
        let activityMarkers = Array(markers.suffix(20)).map { marker in
            TradeActivityAttributes.ActivityMarker(
                type: marker.type == .buy ? "buy" : "sell",
                tickIndex: marker.tickIndex,
                pnlValue: Double(marker.pnlValue)
            )
        }
        
        let updatedState = TradeActivityAttributes.ContentState(
            pnl: pnl,
            pnlPercent: pnlPercent,
            currentPrice: currentPrice,
            entryPrice: entryPrice,
            isProfitable: isProfitable,
            elapsedTime: elapsedTime,
            priceHistory: priceHist,
            tickHistory: tickHist,
            markers: activityMarkers
        )
        
        let updatedContent = ActivityContent(
            state: updatedState,
            staleDate: Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        )
        
        Task {
            await activity.update(updatedContent)
        }
    }
    
    // End Live Activity when trade closes
    func endLiveActivity(finalPNL: Double? = nil) {
        guard isEnabled else { return }
        guard let activity = currentActivity else { return }
        
        // If final PNL provided, show final state before ending
        if let finalPNL = finalPNL {
            let finalState = TradeActivityAttributes.ContentState(
                pnl: finalPNL,
                pnlPercent: activity.content.state.pnlPercent,
                currentPrice: activity.content.state.currentPrice,
                entryPrice: activity.content.state.entryPrice,
                isProfitable: finalPNL >= 0,
                elapsedTime: activity.content.state.elapsedTime,
                priceHistory: activity.content.state.priceHistory,
                tickHistory: activity.content.state.tickHistory,
                markers: activity.content.state.markers
            )
            
            let finalContent = ActivityContent(
                state: finalState,
                staleDate: Date()
            )
            
            Task {
                await activity.update(finalContent)
                // Wait a moment to show final state, then end
                try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
                await activity.end(finalContent, dismissalPolicy: .immediate)
            }
        } else {
            Task {
                let currentContent = ActivityContent(
                    state: activity.content.state,
                    staleDate: Date()
                )
                await activity.end(currentContent, dismissalPolicy: .immediate)
            }
        }
        
        currentActivity = nil
        print("✅ Live Activity ended")
    }
    
    // Send push token to backend for remote updates
    private func sendPushTokenToBackend(tradeId: String, token: String) async {
        // Send the Live Activity push token to the backend
        // This allows the backend to end the Live Activity when the position is closed
        // (e.g., via stop loss, liquidation, or server-side close)
        do {
            try await BackendAPIManager.shared.registerLiveActivityToken(
                positionId: tradeId,
                token: token
            )
        } catch {
            print("❌ Failed to register Live Activity token with backend: \(error.localizedDescription)")
        }
    }
}
