import SwiftUI

// MARK: - Particle Effect View (with Gravity Response)
struct ParticleEffectView: View {
    let isWin: Bool
    let intensity: Double // 0.0 to 1.0, scales with PNL percentage
    let duration: Double
    
    @State private var particles: [Particle] = []
    @State private var isAnimating = false
    @ObservedObject private var motion = MotionManager.shared
    
    private var colors: [Color] {
        if isWin {
            return [
                Color(red: 1.0, green: 0.85, blue: 0.3), // Gold
                Color(red: 0.2, green: 0.95, blue: 0.5), // Green
                Color(red: 1.0, green: 0.95, blue: 0.6), // Light gold
                Color(red: 0.4, green: 0.9, blue: 0.7),  // Light green
                Color.white
            ]
        } else {
            return [
                Color(red: 1.0, green: 0.35, blue: 0.35), // Red
                Color(red: 0.8, green: 0.2, blue: 0.4),   // Dark red
                Color(red: 1.0, green: 0.5, blue: 0.5),   // Light red
                Color(red: 0.6, green: 0.1, blue: 0.2),   // Deep red
                Color(red: 0.9, green: 0.3, blue: 0.3)    // Medium red
            ]
        }
    }
    
    var body: some View {
        GeometryReader { geo in
            let centerX = geo.size.width / 2
            let centerY = geo.size.height / 2
            
            ZStack {
                ForEach(particles) { particle in
                    Circle()
                        .fill(particle.color)
                        .frame(width: particle.size, height: particle.size)
                        .position(
                            x: centerX + (particle.x - 180), // Adjust from default center
                            y: centerY + (particle.y - 120)
                        )
                        .opacity(particle.opacity)
                        .blur(radius: particle.size > 8 ? 0 : 0.5)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .allowsHitTesting(false)
        }
        .onAppear {
            spawnParticles()
        }
        .onChange(of: intensity) {
            if !isAnimating {
                spawnParticles()
            }
        }
    }
    
    private func spawnParticles() {
        isAnimating = true
        particles.removeAll()
        
        // Calculate particle count based on intensity (10-50 particles)
        let particleCount = Int(10 + (intensity * 40))
        
        // We'll use GeometryReader to get actual center, but for initial spawn use a reasonable default
        // The actual positioning will be handled by the GeometryReader in the body
        let defaultCenterX: CGFloat = 180
        let defaultCenterY: CGFloat = 120
        
        for i in 0..<particleCount {
            let angle = Double(i) * (2 * .pi / Double(particleCount)) + Double.random(in: -0.3...0.3)
            let speed = CGFloat(3 + intensity * 7) // Speed scales with intensity
            let distance = CGFloat(20 + intensity * 40) // Initial spread
            
            let particle = Particle(
                id: i,
                x: defaultCenterX + cos(angle) * distance,
                y: defaultCenterY + sin(angle) * distance,
                size: CGFloat.random(in: 4...12),
                color: colors.randomElement() ?? (isWin ? .yellow : .red),
                opacity: 1.0,
                velocityX: cos(angle) * speed + CGFloat.random(in: -2...2),
                velocityY: sin(angle) * speed + CGFloat.random(in: -2...2),
                rotationSpeed: Double.random(in: -2...2)
            )
            particles.append(particle)
        }
        
        // Animate particles
        animateParticles()
    }
    
    private func animateParticles() {
        // 45fps is smooth enough for particle effects, saves CPU
        let frameRate: TimeInterval = 1/45
        var frameCount = 0
        let maxFrames = Int(duration * 45) // Duration in frames at 45fps
        
        // Start motion tracking for gravity response
        motion.start()
        
        Timer.scheduledTimer(withTimeInterval: frameRate, repeats: true) { timer in
            frameCount += 1
            
            if frameCount >= maxFrames || particles.isEmpty {
                timer.invalidate()
                isAnimating = false
                return
            }
            
            // Update each particle (physics adjusted for 45fps)
            for i in 0..<particles.count {
                // Apply physics
                particles[i].x += particles[i].velocityX
                particles[i].y += particles[i].velocityY
                
                // Gravity from device tilt (responds to how user holds device)
                // Base gravity (stronger for losses, lighter for wins) - adjusted for 45fps
                let baseGravity = isWin ? 0.16 : 0.29
                
                // Add device tilt influence (particles roll based on phone angle)
                let tiltInfluenceX = CGFloat(motion.gravityX) * 0.4  // Horizontal tilt
                let tiltInfluenceY = CGFloat(motion.gravityY) * 0.4  // Vertical tilt
                
                particles[i].velocityX += tiltInfluenceX
                particles[i].velocityY += baseGravity + tiltInfluenceY
                
                // Air resistance
                particles[i].velocityX *= 0.96
                particles[i].velocityY *= 0.96
                
                // Rotation (also influenced by tilt for organic feel)
                let tiltRotation = motion.roll * 0.6
                particles[i].rotation += particles[i].rotationSpeed + tiltRotation
                
                // Fade out over time
                let progress = Double(frameCount) / Double(maxFrames)
                particles[i].opacity = 1.0 - progress
                
                // Shrink slightly (faster at 45fps)
                particles[i].size = max(2, particles[i].size * 0.997)
            }
        }
    }
}

// MARK: - Particle Model
struct Particle: Identifiable {
    let id: Int
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var color: Color
    var opacity: Double
    var velocityX: CGFloat
    var velocityY: CGFloat
    var rotation: Double = 0
    var rotationSpeed: Double
}

// Note: ConfettiParticle is already defined in TradingChart.swift
