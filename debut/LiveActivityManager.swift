import Foundation
import ActivityKit
import WidgetKit

class LiveActivityManager {
    static let shared = LiveActivityManager()
    
    private var currentActivity: Activity<TradeActivityAttributes>?
    
    private init() {}
    
    // Check if Live Activities are available (iOS 16.1+)
    var isAvailable: Bool {
        if #available(iOS 16.1, *) {
            return ActivityAuthorizationInfo().areActivitiesEnabled
        }
        return false
    }
    
    // Start a Live Activity when a trade begins
    @available(iOS 16.1, *)
    func startLiveActivity(
        tradeId: String,
        asset: String,
        direction: String,
        leverage: String,
        betAmount: Double,
        entryPrice: Double
    ) {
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
            elapsedTime: 0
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
    @available(iOS 16.1, *)
    func updateLiveActivity(
        pnl: Double,
        pnlPercent: Double,
        currentPrice: Double,
        entryPrice: Double,
        elapsedTime: TimeInterval
    ) {
        guard let activity = currentActivity else { return }
        
        let isProfitable = pnl >= 0
        
        let updatedState = TradeActivityAttributes.ContentState(
            pnl: pnl,
            pnlPercent: pnlPercent,
            currentPrice: currentPrice,
            entryPrice: entryPrice,
            isProfitable: isProfitable,
            elapsedTime: elapsedTime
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
    @available(iOS 16.1, *)
    func endLiveActivity(finalPNL: Double? = nil) {
        guard let activity = currentActivity else { return }
        
        // If final PNL provided, show final state before ending
        if let finalPNL = finalPNL {
            let finalState = TradeActivityAttributes.ContentState(
                pnl: finalPNL,
                pnlPercent: activity.content.state.pnlPercent,
                currentPrice: activity.content.state.currentPrice,
                entryPrice: activity.content.state.entryPrice,
                isProfitable: finalPNL >= 0,
                elapsedTime: activity.content.state.elapsedTime
            )
            
            let finalContent = ActivityContent(
                state: finalState,
                staleDate: Date()
            )
            
            Task {
                await activity.update(finalContent)
                // Wait a moment to show final state, then end
                try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
                await activity.end(dismissalPolicy: .immediate)
            }
        } else {
            Task {
                await activity.end(dismissalPolicy: .immediate)
            }
        }
        
        currentActivity = nil
        print("✅ Live Activity ended")
    }
    
    // Send push token to backend for remote updates
    private func sendPushTokenToBackend(tradeId: String, token: String) async {
        // TODO: Implement API call to send token to your backend
        // This allows backend to push updates to Live Activity even when app is closed
        print("📤 Should send push token \(token) for trade \(tradeId) to backend")
    }
}
