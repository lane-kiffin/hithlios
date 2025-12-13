import SwiftUI

// MARK: - Particle Effect View
struct ParticleEffectView: View {
    let isWin: Bool
    let intensity: Double // 0.0 to 1.0, scales with PNL percentage
    let duration: Double
    
    @State private var particles: [Particle] = []
    @State private var isAnimating = false
    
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
        .onChange(of: intensity) { _ in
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
        let frameRate: TimeInterval = 1/60
        var frameCount = 0
        let maxFrames = Int(duration * 60) // Duration in frames
        
        Timer.scheduledTimer(withTimeInterval: frameRate, repeats: true) { timer in
            frameCount += 1
            
            if frameCount >= maxFrames || particles.isEmpty {
                timer.invalidate()
                isAnimating = false
                return
            }
            
            // Update each particle
            for i in 0..<particles.count {
                // Apply physics
                particles[i].x += particles[i].velocityX
                particles[i].y += particles[i].velocityY
                
                // Gravity (stronger for losses, lighter for wins)
                let gravity = isWin ? 0.15 : 0.25
                particles[i].velocityY += gravity
                
                // Air resistance
                particles[i].velocityX *= 0.98
                particles[i].velocityY *= 0.98
                
                // Rotation
                particles[i].rotation += particles[i].rotationSpeed
                
                // Fade out over time
                let progress = Double(frameCount) / Double(maxFrames)
                particles[i].opacity = 1.0 - progress
                
                // Shrink slightly
                particles[i].size = max(2, particles[i].size * 0.999)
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
