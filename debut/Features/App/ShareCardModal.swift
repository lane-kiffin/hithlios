import SwiftUI
import UIKit
import Photos

// MARK: - Share Card Modal
// ShareCardRenderer, ShareTradeCard, and ShareChip are now in Views/ShareCard/ShareCardViews.swift
struct ShareCardModal: View {
    let trade: MysteryTrade
    let totalPNL: Double
    let finalPNL: Double
    let realizedPNL: Double
    let entryPrice: Double
    let closePrice: Double
    let closeTime: Date
    let betAmount: Double
    let totalBuys: Int
    let totalBuyAmount: Double
    let totalSells: Int
    let totalSellAmount: Double
    let tradeDuration: TimeInterval
    let tickHistory: [CGFloat]
    let chartMarkers: [ChartMarker]
    let onDismiss: () -> Void
    let profile: UserProfile?
    
    @State private var cardImage: UIImage? = nil
    @State private var isRendering = true
    @State private var profileImage: UIImage? = nil
    
    private var isProfit: Bool { totalPNL >= 0 }
    private var accent: Color { isProfit ? Color(red: 0.2, green: 0.95, blue: 0.5) : Color(red: 1.0, green: 0.35, blue: 0.35) }
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Header with close button
                HStack {
                    Button(action: {
                        HapticManager.shared.buttonPress()
                        onDismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    
                    Spacer()
                    
                    Text("Share Trade")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Placeholder for symmetry
                    Color.clear.frame(width: 36, height: 36)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                
                Spacer()
                
                // Card Preview (scaled to fit screen)
                GeometryReader { geo in
                    let cardAspect: CGFloat = 1.0 // Square card 1200x1200
                    let availableWidth = geo.size.width - 40
                    let availableHeight = geo.size.height
                    let cardWidth = min(availableWidth, availableHeight * cardAspect)
                    let cardHeight = cardWidth / cardAspect
                    
                    ShareTradeCard(
                        trade: trade,
                        totalPNL: totalPNL,
                        finalPNL: finalPNL,
                        realizedPNL: realizedPNL,
                        entryPrice: entryPrice,
                        closePrice: closePrice,
                        closeTime: closeTime,
                        betAmount: betAmount,
                        totalBuys: totalBuys,
                        totalBuyAmount: totalBuyAmount,
                        totalSells: totalSells,
                        totalSellAmount: totalSellAmount,
                        tradeDuration: tradeDuration,
                        profile: profile,
                        profileImage: profileImage,
                        tickHistory: tickHistory,
                        chartMarkers: chartMarkers
                    )
                    .frame(width: 1200, height: 1200)
                    .scaleEffect(cardWidth / 1200)
                    .frame(width: cardWidth, height: cardHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: accent.opacity(0.3), radius: 20, x: 0, y: 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                
                Spacer()
                
                // Share Button
                Button(action: {
                    HapticManager.shared.buttonPress()
                    shareCard()
                }) {
                    HStack(spacing: 10) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Share to...")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color(red: 0.2, green: 0.95, blue: 0.5))
                    )
                    .shadow(color: Color(red: 0.2, green: 0.95, blue: 0.5).opacity(0.4), radius: 12, x: 0, y: 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
        }
        .task {
            if profileImage == nil {
                profileImage = await ShareCardRenderer.loadProfileImage(urlString: profile?.profileImageUrl)
            }
        }
    }
    
    private func shareCard() {
        // Download the card image to Photos
        Task { @MainActor in
            if profileImage == nil {
                profileImage = await ShareCardRenderer.loadProfileImage(urlString: profile?.profileImageUrl)
            }
            
            guard let image = await renderCardToImage() else {
                print("❌ Failed to generate share card image")
                return
            }
            
            // Request photo library authorization
            let authStatus = await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    continuation.resume(returning: status)
                }
            }
            
            guard authStatus == .authorized || authStatus == .limited else {
                print("❌ Photo library authorization denied: \(authStatus.rawValue)")
                return
            }
            
            // Save to Photos
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetCreationRequest.creationRequestForAsset(from: image)
                }
                
                print("✅ Share card image saved to photo library successfully")
                HapticManager.shared.tradeComplete()
            } catch {
                print("❌ Failed to save image to photo library: \(error.localizedDescription)")
            }
        }
    }
    
    @MainActor
    private func renderCardToImage() async -> UIImage? {
        // Ensure we have the profile image before rendering
        let resolvedProfileImage: UIImage?
        if let existing = profileImage {
            resolvedProfileImage = existing
        } else {
            let loaded = await ShareCardRenderer.loadProfileImage(urlString: profile?.profileImageUrl)
            resolvedProfileImage = loaded
            profileImage = loaded
        }
        
        let view = ShareTradeCard(
            trade: trade,
            totalPNL: totalPNL,
            finalPNL: finalPNL,
            realizedPNL: realizedPNL,
            entryPrice: entryPrice,
            closePrice: closePrice,
            closeTime: closeTime,
            betAmount: betAmount,
            totalBuys: totalBuys,
            totalBuyAmount: totalBuyAmount,
            totalSells: totalSells,
            totalSellAmount: totalSellAmount,
            tradeDuration: tradeDuration,
            profile: profile,
            profileImage: resolvedProfileImage,
            tickHistory: tickHistory,
            chartMarkers: chartMarkers
        )
        
        return await ShareCardRenderer.render(view: view, size: CGSize(width: 1200, height: 1200))
    }
}