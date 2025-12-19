//
//  LiveActivityWidgetLiveActivity.swift
//  LiveActivityWidget
//
//  Created by Henry Touma on 12/11/25.
//

import ActivityKit
import WidgetKit
import SwiftUI

// MARK: - Live Activity Widget
// Note: TradeActivityAttributes is defined in LiveActivityAttributes.swift in this widget extension
// PNL data comes from the backend (position.unrealizedPnl) - no client-side calculations

@available(iOS 16.1, *)
struct LiveActivityWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TradeActivityAttributes.self) { context in
            // Lock screen/banner UI goes here
            LockScreenLiveActivityView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI - Centered content with logo and PNL
                DynamicIslandExpandedRegion(.leading) {
                    // Left side - Logo with rounded corners
                    Image("HitOne-Wordmark")
                        .resizable()
                        .renderingMode(.original)
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                
                DynamicIslandExpandedRegion(.center) {
                    // Center - Live PNL (prominent display)
                    VStack(spacing: 2) {
                        Text("Live P&L")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.6))
                        
                        HStack(spacing: 2) {
                            Text(context.state.isProfitable ? "+" : "-")
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundColor(pnlColor(context.state.isProfitable))
                            Text("$\(formatPNLExpanded(context.state.pnl))")
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundColor(pnlColor(context.state.isProfitable))
                        }
                    }
                }
                
                DynamicIslandExpandedRegion(.trailing) {
                    // Right side - PNL percentage
                    VStack(alignment: .trailing, spacing: 2) {
                        Image(systemName: context.state.isProfitable ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(pnlColor(context.state.isProfitable))
                        
                        Text("\(String(format: "%.1f", abs(context.state.pnlPercent)))%")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(pnlColor(context.state.isProfitable))
                    }
                }
                
                DynamicIslandExpandedRegion(.bottom) {
                    // Bottom - Empty (no price info since we don't show trade details)
                    EmptyView()
                }
            } compactLeading: {
                // Compact leading - HitOne logo with rounded corners
                Image("HitOne-Wordmark")
                    .resizable()
                    .renderingMode(.original)
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            } compactTrailing: {
                // Compact trailing - Live PNL (bold, colored)
                HStack(spacing: 1) {
                    Text(context.state.isProfitable ? "+" : "-")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(pnlColor(context.state.isProfitable))
                    Text("$\(formatPNLCompact(context.state.pnl))")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(pnlColor(context.state.isProfitable))
                }
            } minimal: {
                // Minimal - Small logo with rounded corners
                Image("HitOne-Wordmark")
                    .resizable()
                    .renderingMode(.original)
                    .scaledToFit()
                    .frame(width: 12, height: 12)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
        }
    }
    
    // MARK: - Helpers
    private func pnlColor(_ isProfitable: Bool) -> Color {
        isProfitable ? 
            Color(red: 0.2, green: 0.95, blue: 0.5) : 
            Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private func formatPNLCompact(_ pnl: Double) -> String {
        let absPNL = abs(pnl)
        if absPNL >= 1000 {
            return String(format: "%.0fk", absPNL / 1000)
        } else {
            return String(format: "%.0f", absPNL)
        }
    }
    
    private func formatPNLExpanded(_ pnl: Double) -> String {
        let absPNL = abs(pnl)
        if absPNL >= 1000 {
            return String(format: "%.1fk", absPNL / 1000)
        } else if absPNL >= 100 {
            return String(format: "%.0f", absPNL)
        } else {
            return String(format: "%.2f", absPNL)
        }
    }
}

// MARK: - Lock Screen Live Activity View
@available(iOS 16.1, *)
struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<TradeActivityAttributes>
    
    var body: some View {
        HStack(spacing: 16) {
            // Left: HitOne Logo with rounded corners
            Image("HitOne-Wordmark")
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Center: "Hit One" branding text
            VStack(alignment: .leading, spacing: 2) {
                Text("Hit One")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Text("Live Trade")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
            }
            
            Spacer()
            
            // Right: Live PNL display (from backend)
            VStack(alignment: .trailing, spacing: 4) {
                // PNL amount
                HStack(spacing: 2) {
                    Text(context.state.isProfitable ? "+" : "-")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(pnlColor)
                    Text("$\(formatPNL(context.state.pnl))")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(pnlColor)
                }
                
                // PNL percentage
                HStack(spacing: 4) {
                    Image(systemName: context.state.isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(pnlColor.opacity(0.85))
                    Text("\(String(format: "%.2f", abs(context.state.pnlPercent)))%")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(pnlColor.opacity(0.9))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            ZStack {
                // Base dark background
                Color.black.opacity(0.9)
                
                // Subtle accent glow based on PNL
                LinearGradient(
                    colors: [
                        pnlColor.opacity(0.12),
                        pnlColor.opacity(0.04),
                        Color.clear
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
            }
        )
    }
    
    // MARK: - Helpers
    private var pnlColor: Color {
        context.state.isProfitable ? 
            Color(red: 0.2, green: 0.95, blue: 0.5) : 
            Color(red: 1.0, green: 0.35, blue: 0.35)
    }
    
    private func formatPNL(_ pnl: Double) -> String {
        let absPNL = abs(pnl)
        if absPNL >= 1000 {
            return String(format: "%.1fk", absPNL / 1000)
        } else if absPNL >= 100 {
            return String(format: "%.0f", absPNL)
        } else if absPNL >= 1 {
            return String(format: "%.2f", absPNL)
        } else {
            return String(format: "%.3f", absPNL)
        }
    }
}
