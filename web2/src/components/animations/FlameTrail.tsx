import { useEffect, useState } from 'react';
import { motion } from 'framer-motion';

interface FlameParticle {
  id: number;
  x: number;
  y: number;
  size: number;
  opacity: number;
  hue: number;
}

interface FlameTrailProps {
  active: boolean;
  intensity?: number; // 1-10
}

export function FlameTrail({ active, intensity = 5 }: FlameTrailProps) {
  const [particles, setParticles] = useState<FlameParticle[]>([]);

  useEffect(() => {
    if (!active) {
      setParticles([]);
      return;
    }

    let frame: number;
    const spawnRate = Math.max(1, 11 - intensity);
    let frameCount = 0;

    const animate = () => {
      frameCount++;

      setParticles(prev => {
        // Spawn new particles
        let updated = [...prev];
        
        if (frameCount % spawnRate === 0) {
          const count = Math.ceil(intensity / 3);
          for (let i = 0; i < count; i++) {
            updated.push({
              id: Date.now() + Math.random(),
              x: 45 + Math.random() * 10,
              y: 85 + Math.random() * 10,
              size: 8 + Math.random() * 12 * (intensity / 5),
              opacity: 0.8 + Math.random() * 0.2,
              hue: 20 + Math.random() * 30, // Orange to yellow
            });
          }
        }

        // Update existing particles
        return updated.map(p => ({
          ...p,
          y: p.y - (1 + Math.random() * 2),
          x: p.x + (Math.random() - 0.5) * 2,
          size: p.size * 0.96,
          opacity: p.opacity * 0.95,
        })).filter(p => p.opacity > 0.05 && p.size > 1);
      });

      frame = requestAnimationFrame(animate);
    };

    frame = requestAnimationFrame(animate);
    return () => cancelAnimationFrame(frame);
  }, [active, intensity]);

  if (!active && particles.length === 0) return null;

  return (
    <div style={{ 
      position: 'fixed', 
      inset: 0, 
      pointerEvents: 'none', 
      zIndex: 998,
      overflow: 'hidden',
    }}>
      {particles.map(p => (
        <motion.div
          key={p.id}
          style={{
            position: 'absolute',
            left: `${p.x}%`,
            top: `${p.y}%`,
            width: p.size,
            height: p.size * 1.5,
            borderRadius: '50% 50% 50% 50% / 60% 60% 40% 40%',
            background: `radial-gradient(ellipse at 50% 70%, 
              hsl(${p.hue + 20}, 100%, 70%) 0%, 
              hsl(${p.hue}, 100%, 50%) 40%, 
              hsl(${p.hue - 10}, 100%, 30%) 100%)`,
            opacity: p.opacity,
            boxShadow: `0 0 ${p.size}px hsl(${p.hue}, 100%, 50%)`,
            transform: 'translate(-50%, -50%)',
            filter: 'blur(1px)',
          }}
        />
      ))}
    </div>
  );
}

// Streak indicator with flames for winning streaks
interface StreakFlamesProps {
  streak: number;
  active: boolean;
}

export function StreakFlames({ streak, active }: StreakFlamesProps) {
  if (!active || streak < 2) return null;

  return (
    <div style={{ position: 'relative', display: 'inline-flex', alignItems: 'center', gap: '8px' }}>
      <motion.span
        initial={{ scale: 0 }}
        animate={{ scale: 1 }}
        style={{
          fontSize: '24px',
          filter: 'drop-shadow(0 0 8px #FF6B00)',
        }}
      >
        🔥
      </motion.span>
      <motion.span
        initial={{ opacity: 0, x: -10 }}
        animate={{ opacity: 1, x: 0 }}
        style={{
          fontSize: '18px',
          fontWeight: 800,
          color: '#FF6B00',
          textShadow: '0 0 10px rgba(255, 107, 0, 0.5)',
        }}
      >
        {streak}x STREAK
      </motion.span>
      {streak >= 5 && (
        <motion.span
          initial={{ scale: 0, rotate: -180 }}
          animate={{ scale: 1, rotate: 0 }}
          transition={{ type: 'spring', damping: 10 }}
          style={{ fontSize: '24px' }}
        >
          🔥
        </motion.span>
      )}
    </div>
  );
}

