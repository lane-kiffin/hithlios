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
                    // Left side - Asset & Direction
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.attributes.asset)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        
                        HStack(spacing: 4) {
                            Image(systemName: context.attributes.direction == "LONG" ? "arrow.up" : "arrow.down")
                                .font(.system(size: 10, weight: .bold))
                            Text(context.attributes.direction)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(context.state.isProfitable ? 
                                       Color(red: 0.2, green: 0.95, blue: 0.5) : 
                                       Color(red: 1.0, green: 0.35, blue: 0.35))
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
                            Text("\(context.attributes.leverage)")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.8))
                            Text("LEVERAGE")
                                .font(.system(size: 7, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))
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
                // Compact leading - Asset
                HStack(spacing: 4) {
                    Circle()
                        .fill(context.state.isProfitable ? 
                             Color(red: 0.2, green: 0.95, blue: 0.5) : 
                             Color(red: 1.0, green: 0.35, blue: 0.35))
                        .frame(width: 6, height: 6)
                    Text(context.attributes.asset)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
            } compactTrailing: {
                // Compact trailing - PNL
                HStack(spacing: 0) {
                    Text(context.state.isProfitable ? "+" : "-")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("$\(String(format: "%.0f", abs(context.state.pnl)))")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
            } minimal: {
                // Minimal - Just indicator dot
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
            // Left: Asset & Direction
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(context.attributes.asset)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    HStack(spacing: 4) {
                        Image(systemName: context.attributes.direction == "LONG" ? "arrow.up" : "arrow.down")
                            .font(.system(size: 12, weight: .bold))
                        Text(context.attributes.direction)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(context.state.isProfitable ? 
                                   Color(red: 0.2, green: 0.95, blue: 0.5) : 
                                   Color(red: 1.0, green: 0.35, blue: 0.35))
                }
                
                Text("\(context.attributes.leverage) • $\(String(format: "%.0f", context.attributes.betAmount))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
            }
            
            Spacer()
            
            // Right: PNL
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 2) {
                    Text(context.state.isProfitable ? "+" : "-")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("$")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text(String(format: "%.2f", abs(context.state.pnl)))
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                
                Text("\(String(format: "%.1f", abs(context.state.pnlPercent)))%")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(context.state.isProfitable ? 
                                   Color(red: 0.2, green: 0.95, blue: 0.5) : 
                                   Color(red: 1.0, green: 0.35, blue: 0.35))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            ZStack {
                // Dark background
                Color.black.opacity(0.8)
                
                // Accent glow
                LinearGradient(
                    colors: [
                        context.state.isProfitable ? 
                            Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.1) :
                            Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.1),
                        Color.clear
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        )
    }
}
