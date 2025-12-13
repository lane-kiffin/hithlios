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
                // Compact leading - App icon only (no background)
                Image("Untitled-123")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            } compactTrailing: {
                // Compact trailing - PNL with colored background
                ZStack {
                    // Background color based on PNL
                    Capsule()
                        .fill(context.state.isProfitable ? 
                             Color(red: 0.2, green: 0.95, blue: 0.5) : 
                             Color(red: 1.0, green: 0.35, blue: 0.35))
                        .frame(height: 24)
                    
                    // PNL text
                    HStack(spacing: 0) {
                        Text(context.state.isProfitable ? "+" : "-")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text("$\(String(format: "%.0f", abs(context.state.pnl)))")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 8)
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
        VStack(spacing: 12) {
            // Top: Header with app branding and PNL
            HStack(spacing: 12) {
                // App icon
                Image("Untitled-123")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                
                // Hidden trade details
                VStack(alignment: .leading, spacing: 2) {
                    Text("???")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                    Text("??? • ???")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.3))
                }
                
                Spacer()
                
                // PNL
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 2) {
                        Text(context.state.isProfitable ? "+" : "-")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text("$")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text(String(format: "%.2f", abs(context.state.pnl)))
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                    
                    Text("\(String(format: "%.1f", abs(context.state.pnlPercent)))%")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(context.state.isProfitable ? 
                                       Color(red: 0.2, green: 0.95, blue: 0.5) : 
                                       Color(red: 1.0, green: 0.35, blue: 0.35))
                }
            }
            
            // Bottom: Full chart (matches in-app chart)
            if context.state.tickHistory.count > 1 {
                simplifiedChart
                    .frame(height: 80)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            ZStack {
                // Background color based on PNL (green for profit, red for loss)
                (context.state.isProfitable ? 
                    Color(red: 0.2, green: 0.95, blue: 0.5) : 
                    Color(red: 1.0, green: 0.35, blue: 0.35)).opacity(0.15)
                
                // Dark overlay
                Color.black.opacity(0.7)
                
                // Accent glow based on PNL
                LinearGradient(
                    colors: [
                        (context.state.isProfitable ? 
                            Color(red: 0.2, green: 0.95, blue: 0.5) : 
                            Color(red: 1.0, green: 0.35, blue: 0.35)).opacity(0.2),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        )
    }
    
    // MARK: - Full Chart (matches in-app chart)
    private var simplifiedChart: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let ticks = context.state.tickHistory
            let minTicksForDisplay = 30
            let pointCount = max(ticks.count, minTicksForDisplay)
            let stepX = width / CGFloat(max(pointCount - 1, 1))
            
            // Calculate dynamic scaling (same as in-app chart)
            let minTick = ticks.min() ?? 0
            let maxTick = ticks.max() ?? 0
            let tickRange = max(abs(minTick), abs(maxTick), 0.01)
            let maxScale = height * 0.6 // Use 60% of height max (same as in-app)
            let scaleFactor = min(maxScale / tickRange, maxScale)
            
            let accentColor = context.state.isProfitable ? 
                Color(red: 0.2, green: 0.95, blue: 0.5) : 
                Color(red: 1.0, green: 0.35, blue: 0.35)
            
            ZStack {
                // Grid lines (same as in-app chart)
                Canvas { context, size in
                    // Horizontal grid lines
                    for i in 0..<5 {
                        let y = height * CGFloat(i) / 4
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: width, y: y))
                        context.stroke(path, with: .color(.white.opacity(0.04)), lineWidth: 0.5)
                    }
                    
                    // Vertical grid lines
                    for i in 0..<8 {
                        let x = width * CGFloat(i) / 7
                        var path = Path()
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: height))
                        context.stroke(path, with: .color(.white.opacity(0.03)), lineWidth: 0.5)
                    }
                }
                
                // Entry line (zero line) - same as in-app chart
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height / 2))
                    path.addLine(to: CGPoint(x: width, y: height / 2))
                }
                .stroke(Color.white.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                
                // Chart fill (same as in-app chart)
                if ticks.count > 1 {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: height / 2))
                        
                        for (index, tick) in ticks.enumerated() {
                            let x = CGFloat(index) * stepX
                            let y = (height / 2) - (CGFloat(tick) * scaleFactor)
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                        
                        let lastX = CGFloat(ticks.count - 1) * stepX
                        path.addLine(to: CGPoint(x: lastX, y: height / 2))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [
                                accentColor.opacity(0.3),
                                accentColor.opacity(0.05),
                                accentColor.opacity(0)
                            ],
                            startPoint: context.state.isProfitable ? .top : .bottom,
                            endPoint: context.state.isProfitable ? .bottom : .top
                        )
                    )
                }
                
                // Chart line (same as in-app chart)
                if ticks.count > 1 {
                    Path { path in
                        for (index, tick) in ticks.enumerated() {
                            let x = CGFloat(index) * stepX
                            let y = (height / 2) - (CGFloat(tick) * scaleFactor)
                            
                            if index == 0 {
                                path.move(to: CGPoint(x: x, y: y))
                            } else {
                                path.addLine(to: CGPoint(x: x, y: y))
                            }
                        }
                    }
                    .stroke(
                        LinearGradient(
                            colors: [accentColor.opacity(0.4), accentColor],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                    )
                    .shadow(color: accentColor.opacity(0.6), radius: 5)
                }
                
                // Buy/Sell markers (same as in-app chart)
                ForEach(context.state.markers, id: \.tickIndex) { marker in
                    if marker.tickIndex < ticks.count && marker.tickIndex >= 0 {
                        let x = CGFloat(marker.tickIndex) * stepX
                        let y = (height / 2) - (CGFloat(marker.pnlValue) * scaleFactor)
                        let markerColor = marker.type == "buy" ? 
                            Color(red: 0.2, green: 0.95, blue: 0.5) : 
                            Color(red: 1.0, green: 0.35, blue: 0.35)
                        
                        // Marker image (using system icons since we can't use custom images in widget)
                        ZStack {
                            Circle()
                                .fill(markerColor.opacity(0.2))
                                .frame(width: 20, height: 20)
                                .blur(radius: 2)
                            
                            Image(systemName: marker.type == "buy" ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(markerColor)
                                .shadow(color: markerColor.opacity(0.6), radius: 4)
                        }
                        .position(x: x, y: y - 12) // Position above chart line
                    }
                }
                
                // Focused dot at end (same as in-app chart)
                if ticks.count > 0 {
                    let currentTick = ticks.last ?? 0
                    let x = CGFloat(ticks.count - 1) * stepX
                    let y = (height / 2) - (CGFloat(currentTick) * scaleFactor)
                    
                    ZStack {
                        Circle()
                            .fill(accentColor.opacity(0.3))
                            .frame(width: 12, height: 12)
                            .blur(radius: 4)
                        
                        Circle()
                            .fill(accentColor)
                            .frame(width: 6, height: 6)
                    }
                    .position(x: x, y: y)
                }
            }
        }
    }
}
