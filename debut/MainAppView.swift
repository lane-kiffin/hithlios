import SwiftUI
import Combine
import UIKit
import Photos

// MARK: - Milestone Confetti Particle for celebrations
struct MilestoneConfettiParticle: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var rotation: Double
    var scale: CGFloat
    var opacity: Double
    var color: Color
    var velocityX: CGFloat
    var velocityY: CGFloat
    var rotationSpeed: Double
}

struct MainAppView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        SlotMachineView(appState: appState)
    }
}

