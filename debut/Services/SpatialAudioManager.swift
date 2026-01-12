import AVFoundation
import UIKit

// MARK: - Spatial Audio Manager
// Provides 3D positioned sound effects for enhanced immersion
class SpatialAudioManager {
    static let shared = SpatialAudioManager()
    
    private var audioEngine: AVAudioEngine?
    private var environmentNode: AVAudioEnvironmentNode?
    private var playerNodes: [String: AVAudioPlayerNode] = [:]
    private var audioBuffers: [String: AVAudioPCMBuffer] = [:]
    
    // Sound effect identifiers
    enum SoundEffect: String {
        case slotLockLeft = "slot_lock_left"
        case slotLockCenter = "slot_lock_center"
        case slotLockRight = "slot_lock_right"
        case spinStart = "spin_start"
        case winCelebration = "win_celebration"
        case lossBuzz = "loss_buzz"
        case buttonTap = "button_tap"
        case priceSpike = "price_spike"
    }
    
    // Spatial positions (left to right: -1 to 1)
    enum SpatialPosition {
        case left
        case center
        case right
        case custom(Float)
        
        var xPosition: Float {
            switch self {
            case .left: return -0.8
            case .center: return 0
            case .right: return 0.8
            case .custom(let x): return x
            }
        }
    }
    
    private init() {
        setupAudioEngine()
    }
    
    // MARK: - Setup
    private func setupAudioEngine() {
        audioEngine = AVAudioEngine()
        environmentNode = AVAudioEnvironmentNode()
        
        guard let engine = audioEngine, let environment = environmentNode else { return }
        
        // Configure environment for spatial audio
        environment.listenerPosition = AVAudio3DPoint(x: 0, y: 0, z: 0)
        environment.listenerVectorOrientation = AVAudio3DVectorOrientation(
            forward: AVAudio3DVector(x: 0, y: 0, z: -1),
            up: AVAudio3DVector(x: 0, y: 1, z: 0)
        )
        
        // Attach environment node
        engine.attach(environment)
        engine.connect(environment, to: engine.mainMixerNode, format: nil)
        
        // Start engine
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
        } catch {
            print("⚠️ Failed to start audio engine: \(error)")
        }
        
        // Preload sounds
        preloadSounds()
    }
    
    // MARK: - Preload Sounds
    private func preloadSounds() {
        // Note: These would need actual sound files in the bundle
        // For now, we'll use system sounds as fallback
        let soundNames = [
            "slot_lock", "spin_start", "win", "loss", "tap", "spike"
        ]
        
        for name in soundNames {
            if let url = Bundle.main.url(forResource: name, withExtension: "wav") {
                loadSound(from: url, identifier: name)
            }
        }
    }
    
    private func loadSound(from url: URL, identifier: String) {
        do {
            let file = try AVAudioFile(forReading: url)
            guard let format = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: file.fileFormat.sampleRate,
                channels: 1,
                interleaved: false
            ) else { return }
            
            let buffer = AVAudioPCMBuffer(
                pcmFormat: format,
                frameCapacity: AVAudioFrameCount(file.length)
            )
            
            if let buffer = buffer {
                try file.read(into: buffer)
                audioBuffers[identifier] = buffer
            }
        } catch {
            print("⚠️ Failed to load sound \(identifier): \(error)")
        }
    }
    
    // MARK: - Play Sound with Position
    func play(_ effect: SoundEffect, at position: SpatialPosition = .center, volume: Float = 1.0) {
        // For now, use system sounds with haptic as spatial audio requires actual sound files
        // This provides the framework for when sound files are added
        
        switch effect {
        case .slotLockLeft, .slotLockCenter, .slotLockRight:
            // Trigger haptic as audio feedback
            HapticManager.shared.slotLock()
            
        case .spinStart:
            HapticManager.shared.spinStart()
            
        case .winCelebration:
            HapticManager.shared.tradeComplete()
            
        case .lossBuzz:
            HapticManager.shared.positionClosed()
            
        case .buttonTap:
            HapticManager.shared.buttonPress()
            
        case .priceSpike:
            HapticManager.shared.selectionChanged()
        }
        
        // TODO: When sound files are added, play them at the spatial position
        // playSpatialSound(identifier: effect.rawValue, position: position, volume: volume)
    }
    
    // MARK: - Play Spatial Sound (for when audio files are added)
    private func playSpatialSound(identifier: String, position: SpatialPosition, volume: Float) {
        guard let engine = audioEngine,
              let environment = environmentNode,
              let buffer = audioBuffers[identifier] else { return }
        
        // Create or reuse player node
        let playerNode: AVAudioPlayerNode
        if let existing = playerNodes[identifier] {
            existing.stop()
            playerNode = existing
        } else {
            playerNode = AVAudioPlayerNode()
            engine.attach(playerNode)
            playerNodes[identifier] = playerNode
        }
        
        // Configure 3D position
        playerNode.position = AVAudio3DPoint(x: position.xPosition, y: 0, z: -1)
        playerNode.volume = volume
        
        // Connect and play
        engine.connect(playerNode, to: environment, format: buffer.format)
        playerNode.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        playerNode.play()
    }
    
    // MARK: - Slot Lock Sequence
    // Plays slot lock sounds from left to right
    func playSlotLockSequence(slotIndex: Int) {
        switch slotIndex {
        case 0:
            play(.slotLockLeft, at: .left)
        case 1:
            play(.slotLockCenter, at: .center)
        case 2:
            play(.slotLockRight, at: .right)
        default:
            play(.slotLockCenter, at: .center)
        }
    }
    
    // MARK: - Cleanup
    func stop() {
        audioEngine?.stop()
        playerNodes.values.forEach { $0.stop() }
    }
}

