import SwiftUI
import UIKit
import Combine

// MARK: - Orientation Manager
/// Manages device orientation for iPad landscape mode
class OrientationManager: ObservableObject {
    static let shared = OrientationManager()
    
    /// Current supported orientations mask
    @Published var supportedOrientations: UIInterfaceOrientationMask = .portrait
    
    private var cancellables = Set<AnyCancellable>()
    
    private init() {
        updateSupportedOrientations()
        
        // Listen for landscape mode changes from settings
        NotificationCenter.default.publisher(for: .iPadLandscapeModeChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateOrientation()
            }
            .store(in: &cancellables)
    }
    
    /// Update supported orientations based on settings
    func updateSupportedOrientations() {
        if DeviceIdiom.isIPad && SettingsManager.shared.iPadLandscapeEnabled {
            supportedOrientations = .all
        } else if DeviceIdiom.isIPad {
            supportedOrientations = [.portrait, .portraitUpsideDown]
        } else {
            supportedOrientations = .portrait
        }
    }
    
    /// Force update orientation when setting changes
    func updateOrientation() {
        updateSupportedOrientations()
        
        // Force orientation update
        if #available(iOS 16.0, *) {
            // iOS 16+ uses windowScene to set orientation
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
            
            if DeviceIdiom.isIPad && SettingsManager.shared.iPadLandscapeEnabled {
                // Allow all orientations - system will handle it
                windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: .all))
            } else {
                // Lock to portrait
                windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: DeviceIdiom.isIPad ? [.portrait, .portraitUpsideDown] : .portrait))
            }
        } else {
            // iOS 15 fallback
            UIDevice.current.setValue(UIInterfaceOrientation.portrait.rawValue, forKey: "orientation")
        }
        
        // Notify the system about the orientation change
        UIViewController.attemptRotationToDeviceOrientation()
    }
    
    /// Get the current supported interface orientations
    func currentSupportedOrientations() -> UIInterfaceOrientationMask {
        if DeviceIdiom.isIPad && SettingsManager.shared.iPadLandscapeEnabled {
            return .all
        } else if DeviceIdiom.isIPad {
            return [.portrait, .portraitUpsideDown]
        } else {
            return .portrait
        }
    }
}

// Note: DeviceIdiom is defined in Utilities/AdaptiveLayout.swift
