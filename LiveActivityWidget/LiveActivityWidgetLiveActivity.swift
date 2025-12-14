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

@available(iOS 16.1, *)
struct LiveActivityWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TradeActivityAttributes.self) { context in
            // Lock screen/banner UI goes here
            LockScreenLiveActivityView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI
                DynamicIslandExpandedRegion(.leading) {
                    // Left side - Hide details, show ???
                    VStack(alignment: .leading, spacing: 4) {
                        Text("???")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.7))
                        
                        Text("???")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                
                DynamicIslandExpandedRegion(.trailing) {
                    // Right side - PNL
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 0) {
                            Text(context.state.isProfitable ? "+" : "-")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            Text("$\(String(format: "%.2f", abs(context.state.pnl)))")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                        }
                        
                        Text("\(String(format: "%.1f", abs(context.state.pnlPercent)))%")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(context.state.isProfitable ? 
                                           Color(red: 0.2, green: 0.95, blue: 0.5) : 
                                           Color(red: 1.0, green: 0.35, blue: 0.35))
                    }
                }
                
                DynamicIslandExpandedRegion(.bottom) {
                    // Bottom - Price info
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Entry")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                            Text("$\(String(format: "%.2f", context.state.entryPrice))")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .center, spacing: 2) {
                            Text("???")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.5))
                            Text("LEVERAGE")
                                .font(.system(size: 7, weight: .medium))
                                .foregroundColor(.white.opacity(0.3))
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Current")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                            Text("$\(String(format: "%.2f", context.state.currentPrice))")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            } compactLeading: {
                // Compact leading - App icon
                // Direct Image() reference - ensure asset is in LiveActivityWidget target
                Image("Untitled-123")
                    .resizable()
                    .renderingMode(.original) // Force original rendering (not template)
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            } compactTrailing: {
                // Compact trailing - Big bold PNL text (no background pill)
                HStack(spacing: 1) {
                    Text(context.state.isProfitable ? "+" : "-")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(context.state.isProfitable ? 
                            Color(red: 0.2, green: 0.95, blue: 0.5) : 
                            Color(red: 1.0, green: 0.35, blue: 0.35))
                    Text("$\(String(format: "%.0f", abs(context.state.pnl)))")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(context.state.isProfitable ? 
                            Color(red: 0.2, green: 0.95, blue: 0.5) : 
                            Color(red: 1.0, green: 0.35, blue: 0.35))
                }
            } minimal: {
                // Minimal - Indicator dot (color based on PNL)
                Circle()
                    .fill(context.state.isProfitable ? 
                         Color(red: 0.2, green: 0.95, blue: 0.5) : 
                         Color(red: 1.0, green: 0.35, blue: 0.35))
                    .frame(width: 8, height: 8)
            }
        }
    }
}

// MARK: - Lock Screen Live Activity View
@available(iOS 16.1, *)
struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<TradeActivityAttributes>
    
    var body: some View {
        HStack(spacing: 16) {
            // Left: App icon
            Image("Untitled-123")
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Center: Hidden trade info
            VStack(alignment: .leading, spacing: 4) {
                Text("Active Trade")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))
                
                HStack(spacing: 6) {
                    Text("???")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text("•")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.3))
                    Text("???")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text("•")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.3))
                    Text("???")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            
            Spacer()
            
            // Right: PNL display
            VStack(alignment: .trailing, spacing: 4) {
                // PNL amount
                HStack(spacing: 2) {
                    Text(context.state.isProfitable ? "+" : "-")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(pnlColor)
                    Text("$\(formatPNL(context.state.pnl))")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(pnlColor)
                }
                
                // PNL percentage
                HStack(spacing: 4) {
                    Image(systemName: context.state.isProfitable ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(pnlColor.opacity(0.8))
                    Text("\(String(format: "%.2f", abs(context.state.pnlPercent)))%")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(pnlColor.opacity(0.9))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            ZStack {
                // Base dark background
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.85))
                
                // Subtle accent glow based on PNL
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                pnlColor.opacity(0.08),
                                pnlColor.opacity(0.02),
                                Color.clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                // Material overlay for depth
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial.opacity(0.3))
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
        } else if absPNL >= 1 {
            return String(format: "%.2f", absPNL)
        } else {
            return String(format: "%.3f", absPNL)
        }
    }
}
