import { useEffect, useState, useCallback } from 'react';

interface Particle {
  id: number;
  x: number;
  y: number;
  vx: number;
  vy: number;
  rotation: number;
  rotationSpeed: number;
  color: string;
  size: number;
  shape: 'square' | 'circle' | 'ribbon';
  wobble: number;
  wobbleSpeed: number;
}

interface ConfettiProps {
  trigger: boolean;
  duration?: number;
  colors?: string[];
}

const DEFAULT_COLORS = [
  '#00E676', '#00C853', '#FFD700', '#FF6B6B', 
  '#4FC3F7', '#BA68C8', '#FF8A65', '#81C784'
];

export function Confetti({ 
  trigger, 
  duration = 4000,
  colors = DEFAULT_COLORS 
}: ConfettiProps) {
  const [particles, setParticles] = useState<Particle[]>([]);
  const [isActive, setIsActive] = useState(false);

  const spawnConfetti = useCallback(() => {
    const newParticles: Particle[] = [];
    const count = 80;

    for (let i = 0; i < count; i++) {
      const shapes: Array<'square' | 'circle' | 'ribbon'> = ['square', 'circle', 'ribbon'];
      newParticles.push({
        id: Date.now() + i,
        x: Math.random() * 100,
        y: -10 - Math.random() * 20,
        vx: (Math.random() - 0.5) * 3,
        vy: 2 + Math.random() * 3,
        rotation: Math.random() * 360,
        rotationSpeed: (Math.random() - 0.5) * 15,
        color: colors[Math.floor(Math.random() * colors.length)],
        size: 6 + Math.random() * 8,
        shape: shapes[Math.floor(Math.random() * shapes.length)],
        wobble: 0,
        wobbleSpeed: 0.1 + Math.random() * 0.1,
      });
    }
    setParticles(newParticles);
    setIsActive(true);

    setTimeout(() => setIsActive(false), duration);
  }, [colors, duration]);

  useEffect(() => {
    if (trigger) {
      spawnConfetti();
    }
  }, [trigger, spawnConfetti]);

  // Physics simulation
  useEffect(() => {
    if (!isActive && particles.length === 0) return;

    const gravity = 0.08;
    const windResistance = 0.995;
    let frame: number;

    const animate = () => {
      setParticles(prev => {
        return prev.map(p => ({
          ...p,
          x: p.x + p.vx + Math.sin(p.wobble) * 0.5,
          y: p.y + p.vy,
          vx: p.vx * windResistance,
          vy: Math.min(p.vy + gravity, 4),
          rotation: p.rotation + p.rotationSpeed,
          wobble: p.wobble + p.wobbleSpeed,
        })).filter(p => p.y < 120);
      });

      frame = requestAnimationFrame(animate);
    };

    frame = requestAnimationFrame(animate);
    return () => cancelAnimationFrame(frame);
  }, [isActive, particles.length > 0]);

  const getShapeStyle = (particle: Particle): React.CSSProperties => {
    const base: React.CSSProperties = {
      position: 'absolute',
      left: `${particle.x}%`,
      top: `${particle.y}%`,
      transform: `rotate(${particle.rotation}deg)`,
      backgroundColor: particle.color,
      boxShadow: `0 2px 4px ${particle.color}40`,
    };

    switch (particle.shape) {
      case 'circle':
        return { ...base, width: particle.size, height: particle.size, borderRadius: '50%' };
      case 'ribbon':
        return { ...base, width: particle.size * 0.4, height: particle.size * 2, borderRadius: '2px' };
      default:
        return { ...base, width: particle.size, height: particle.size, borderRadius: '2px' };
    }
  };

  if (particles.length === 0) return null;

  return (
    <div style={{ position: 'fixed', inset: 0, pointerEvents: 'none', zIndex: 999, overflow: 'hidden' }}>
      {particles.map(particle => (
        <div key={particle.id} style={getShapeStyle(particle)} />
      ))}
    </div>
  );
}

