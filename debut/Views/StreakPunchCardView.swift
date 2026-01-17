#if !WIDGET_EXTENSION
import SwiftUI

// MARK: - Streak Punch Card Popup (Monthly Calendar)
struct StreakPunchCardView: View {
    @ObservedObject var streakManager = StreakManager.shared
    @State private var animateIn = false
    @State private var showConfetti = false
    @State private var dayAnimations: [Int: Bool] = [:]  // Day number -> animated
    @State private var streakCounterValue: Int = 0
    
    let onDismiss: () -> Void
    
    private let accentGreen = Color(red: 0.2, green: 0.95, blue: 0.5)
    private let accentRed = Color(red: 1.0, green: 0.35, blue: 0.35)
    private let accentGold = Color(red: 1.0, green: 0.85, blue: 0.3)
    
    // Calendar grid layout
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    private let weekdays = ["S", "M", "T", "W", "T", "F", "S"]
    
    var body: some View {
        ZStack {
            // Dimmed background
            Color.black.opacity(animateIn ? 0.75 : 0)
                .ignoresSafeArea()
                .onTapGesture {
                    dismissCard()
                }
            
            // Confetti for milestones
            if showConfetti {
                StreakConfettiView()
                    .allowsHitTesting(false)
            }
            
            // Main card
            VStack(spacing: 0) {
                // Header with streak emoji and count
                VStack(spacing: 16) {
                    // Streak emoji
                    Text(streakManager.streakEmoji)
                        .font(.system(size: 56))
                        .scaleEffect(animateIn ? 1.0 : 0.3)
                        .animation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.2), value: animateIn)
                    
                    // Streak counter
                    HStack(spacing: 6) {
                        Text("\(streakCounterValue)")
                            .font(.system(size: 48, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .contentTransition(.numericText(countsDown: false))
                        
                        Text("DAY\nSTREAK")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .lineSpacing(2)
                            .multilineTextAlignment(.leading)
                            .foregroundColor(.white.opacity(0.45))
                    }
                    
                    // Message
                    Text(streakManager.streakMessage)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(accentGold)
                        .opacity(animateIn ? 1 : 0)
                        .animation(.easeOut(duration: 0.4).delay(0.5), value: animateIn)
                }
                .padding(.top, 32)
                .padding(.bottom, 24)
                
                // Month name
                Text(streakManager.currentMonthName)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .tracking(3)
                    .foregroundColor(.white.opacity(0.4))
                    .padding(.bottom, 8)
                
                // Calendar grid
                VStack(spacing: 4) {
                    // Weekday headers
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { index in
                            Text(weekdays[index])
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(.white.opacity(0.3))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
                    
                    // Day grid
                    LazyVGrid(columns: columns, spacing: 4) {
                        // Empty cells for offset (days before 1st)
                        ForEach(0..<streakManager.firstWeekdayOfMonth, id: \.self) { _ in
                            Color.clear
                                .frame(width: 36, height: 36)
                        }
                        
                        // Day cells
                        ForEach(1...streakManager.daysInCurrentMonth, id: \.self) { day in
                            dayCell(day: day)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.03))
                .cornerRadius(16)
                .padding(.horizontal, 16)
                
                // Stats row
                HStack(spacing: 0) {
                    // Days logged this month
                    VStack(spacing: 2) {
                        HStack(spacing: 4) {
                            Image("green-hit-button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 14, height: 14)
                            Text("\(streakManager.daysLoggedThisMonth)")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(accentGreen)
                        }
                        Text("LOGGED")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1)
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .frame(maxWidth: .infinity)
                    
                    // Divider
                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 1, height: 36)
                    
                    // Days missed
                    VStack(spacing: 2) {
                        HStack(spacing: 4) {
                            Image("red-hit-button")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 14, height: 14)
                            Text("\(streakManager.daysMissedThisMonth)")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(accentRed)
                        }
                        Text("MISSED")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1)
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .frame(maxWidth: .infinity)
                    
                    // Divider
                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 1, height: 36)
                    
                    // Best streak
                    VStack(spacing: 2) {
                        Text("\(streakManager.longestStreak)")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                        Text("BEST")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1)
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, 8)
                
                // Perfect month badge
                if streakManager.isMonthPerfect && streakManager.todayDayNumber > 1 {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill")
                            .foregroundColor(accentGold)
                        Text("PERFECT SO FAR!")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .foregroundColor(accentGold)
                        Image(systemName: "flame.fill")
                            .foregroundColor(accentGold)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 16)
                    .background(
                        Capsule()
                            .fill(accentGold.opacity(0.15))
                    )
                    .padding(.bottom, 12)
                }
                
                // Continue button
                Button(action: dismissCard) {
                    Text("LET'S GO")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .tracking(1)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(accentGreen)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .background(
                ZStack {
                    // Base
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color(red: 0.06, green: 0.06, blue: 0.1))
                    
                    // Gradient overlay
                    RoundedRectangle(cornerRadius: 24)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.06),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    
                    // Border
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                }
            )
            .frame(maxWidth: 360)
            .scaleEffect(animateIn ? 1.0 : 0.85)
            .opacity(animateIn ? 1.0 : 0)
            .offset(y: animateIn ? 0 : 40)
        }
        .onAppear {
            startAnimations()
        }
    }
    
    // MARK: - Day Cell
    @ViewBuilder
    private func dayCell(day: Int) -> some View {
        let isPunched = streakManager.isDayPunched(day)
        let isMissed = streakManager.isDayMissed(day)
        let isToday = streakManager.isDayToday(day)
        let isFuture = streakManager.isDayFuture(day)
        let isAnimated = dayAnimations[day] ?? false
        
        ZStack {
            if isPunched {
                // Green hit marker for logged days
                Image("green-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 32, height: 32)
                    .scaleEffect(isAnimated ? 1.0 : 0.3)
                    .opacity(isAnimated ? 1.0 : 0)
                
                // Day number overlay
                Text("\(day)")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .opacity(isAnimated ? 1.0 : 0)
            } else if isMissed {
                // Red hit marker for missed days
                Image("red-hit-button")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 32, height: 32)
                    .opacity(0.7)
                    .scaleEffect(isAnimated ? 1.0 : 0.3)
                    .opacity(isAnimated ? 0.7 : 0)
                
                // Day number overlay
                Text("\(day)")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(.white.opacity(0.6))
                    .opacity(isAnimated ? 1.0 : 0)
            } else if isToday {
                // Today (current - highlighted)
                Circle()
                    .stroke(accentGold, lineWidth: 2)
                    .frame(width: 32, height: 32)
                
                Text("\(day)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(accentGold)
            } else if isFuture {
                // Future day - subtle
                Circle()
                    .fill(Color.white.opacity(0.05))
                    .frame(width: 32, height: 32)
                
                Text("\(day)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.25))
            }
        }
        .frame(width: 36, height: 36)
    }
    
    // MARK: - Animations
    private func startAnimations() {
        // Initial card animation
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            animateIn = true
        }
        
        // Counter animation
        animateCounter()
        
        // Staggered day cell animations (only for punched and missed days up to today)
        let daysToAnimate = min(streakManager.todayDayNumber, streakManager.daysInCurrentMonth)
        for day in 1...daysToAnimate {
            let delay = 0.4 + Double(day) * 0.03  // Staggered by day
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.65)) {
                    dayAnimations[day] = true
                }
                
                // Haptic on punched days
                if streakManager.isDayPunched(day) {
                    HapticManager.shared.selectionChanged()
                }
            }
        }
        
        // Confetti for milestones
        let milestones = [7, 14, 21, 30, 60, 90, 100]
        if milestones.contains(streakManager.currentStreak) || streakManager.isMonthPerfect {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                showConfetti = true
                HapticManager.shared.tradeComplete()
            }
        }
    }
    
    private func animateCounter() {
        let target = streakManager.currentStreak
        let duration: Double = 0.6
        let steps = min(target, 15)
        let interval = duration / Double(max(steps, 1))
        
        for i in 0...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + interval * Double(i)) {
                withAnimation(.easeOut(duration: 0.08)) {
                    streakCounterValue = steps > 0 ? Int(Double(target) * (Double(i) / Double(steps))) : target
                }
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + duration + 0.1) {
            streakCounterValue = target
        }
    }
    
    private func dismissCard() {
        HapticManager.shared.buttonPress()
        
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            animateIn = false
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            streakManager.dismissPunchCard()
            onDismiss()
        }
    }
}

// MARK: - Streak Confetti View
struct StreakConfettiView: View {
    @State private var particles: [StreakConfettiParticle] = []
    
    private let colors: [Color] = [
        Color(red: 0.2, green: 0.95, blue: 0.5),
        Color(red: 1.0, green: 0.85, blue: 0.3),
        Color(red: 0.4, green: 0.8, blue: 1.0),
        Color(red: 1.0, green: 0.5, blue: 0.5),
        .white
    ]
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(particles) { particle in
                    particle.shape
                        .fill(particle.color)
                        .frame(width: particle.size, height: particle.size * particle.aspectRatio)
                        .rotationEffect(.degrees(particle.rotation))
                        .position(x: particle.x, y: particle.y)
                        .opacity(particle.opacity)
                }
            }
            .onAppear {
                spawnParticles(in: geo.size)
            }
        }
    }
    
    private func spawnParticles(in size: CGSize) {
        for _ in 0..<50 {
            let particle = StreakConfettiParticle(
                x: CGFloat.random(in: 0...size.width),
                y: -20,
                size: CGFloat.random(in: 6...12),
                aspectRatio: CGFloat.random(in: 0.5...2.0),
                color: colors.randomElement() ?? .white,
                velocityX: CGFloat.random(in: -2...2),
                velocityY: CGFloat.random(in: 3...8),
                rotation: Double.random(in: 0...360),
                rotationSpeed: Double.random(in: -10...10),
                opacity: 1.0
            )
            particles.append(particle)
        }
        
        animateParticles(screenHeight: size.height)
    }
    
    private func animateParticles(screenHeight: CGFloat) {
        // 45fps is smooth enough for falling particles, saves CPU
        Timer.scheduledTimer(withTimeInterval: 1/45, repeats: true) { timer in
            var allOffscreen = true
            
            for i in 0..<particles.count {
                // Physics adjusted for 45fps
                particles[i].x += particles[i].velocityX
                particles[i].y += particles[i].velocityY
                particles[i].velocityY += 0.20  // Stronger gravity at 45fps
                particles[i].velocityX *= 0.985
                particles[i].rotation += particles[i].rotationSpeed * 1.3
                
                if particles[i].y > screenHeight * 0.7 {
                    particles[i].opacity = max(0, particles[i].opacity - 0.027)  // Faster fade at 45fps
                }
                
                if particles[i].y < screenHeight + 50 {
                    allOffscreen = false
                }
            }
            
            if allOffscreen {
                timer.invalidate()
            }
        }
    }
}

// MARK: - Confetti Particle
struct StreakConfettiParticle: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    var size: CGFloat
    var aspectRatio: CGFloat
    var color: Color
    var velocityX: CGFloat
    var velocityY: CGFloat
    var rotation: Double
    var rotationSpeed: Double
    var opacity: Double
    
    var shape: some Shape {
        if Int.random(in: 0...2) == 0 {
            return AnyShape(Circle())
        } else {
            return AnyShape(RoundedRectangle(cornerRadius: 2))
        }
    }
}

struct AnyShape: Shape {
    private let pathBuilder: (CGRect) -> Path
    
    init<S: Shape>(_ shape: S) {
        pathBuilder = { rect in
            shape.path(in: rect)
        }
    }
    
    func path(in rect: CGRect) -> Path {
        pathBuilder(rect)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        StreakPunchCardView(onDismiss: {})
    }
}
#endif
