import { useEffect, useState, useCallback } from 'react';
import { motion, AnimatePresence } from 'framer-motion';

interface Coin {
  id: number;
  x: number;
  y: number;
  vx: number;
  vy: number;
  rotation: number;
  rotationSpeed: number;
  scale: number;
  opacity: number;
}

interface CoinBurstProps {
  trigger: boolean;
  originX?: number;
  originY?: number;
  count?: number;
  onComplete?: () => void;
}

export function CoinBurst({ 
  trigger, 
  originX = 50, 
  originY = 50, 
  count = 20,
  onComplete 
}: CoinBurstProps) {
  const [coins, setCoins] = useState<Coin[]>([]);

  const spawnCoins = useCallback(() => {
    const newCoins: Coin[] = [];
    for (let i = 0; i < count; i++) {
      const angle = (Math.PI * 2 * i) / count + (Math.random() - 0.5) * 0.5;
      const speed = 8 + Math.random() * 12;
      newCoins.push({
        id: Date.now() + i,
        x: originX,
        y: originY,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed - 8, // Initial upward boost
        rotation: Math.random() * 360,
        rotationSpeed: (Math.random() - 0.5) * 20,
        scale: 0.5 + Math.random() * 0.5,
        opacity: 1,
      });
    }
    setCoins(newCoins);
  }, [originX, originY, count]);

  useEffect(() => {
    if (trigger) {
      spawnCoins();
    }
  }, [trigger, spawnCoins]);

  // Physics simulation
  useEffect(() => {
    if (coins.length === 0) return;

    const gravity = 0.4;
    const friction = 0.99;
    let frame: number;

    const animate = () => {
      setCoins(prev => {
        const updated = prev.map(coin => ({
          ...coin,
          x: coin.x + coin.vx,
          y: coin.y + coin.vy,
          vx: coin.vx * friction,
          vy: coin.vy + gravity,
          rotation: coin.rotation + coin.rotationSpeed,
          opacity: coin.opacity - 0.008,
        })).filter(coin => coin.opacity > 0);

        if (updated.length === 0 && onComplete) {
          onComplete();
        }

        return updated;
      });

      frame = requestAnimationFrame(animate);
    };

    frame = requestAnimationFrame(animate);
    return () => cancelAnimationFrame(frame);
  }, [coins.length > 0, onComplete]);

  return (
    <div style={{ position: 'fixed', inset: 0, pointerEvents: 'none', zIndex: 1000, overflow: 'hidden' }}>
      <AnimatePresence>
        {coins.map(coin => (
          <motion.div
            key={coin.id}
            initial={{ scale: 0 }}
            animate={{ scale: coin.scale }}
            style={{
              position: 'absolute',
              left: `${coin.x}%`,
              top: `${coin.y}%`,
              transform: `translate(-50%, -50%) rotate(${coin.rotation}deg)`,
              opacity: coin.opacity,
              width: '32px',
              height: '32px',
              borderRadius: '50%',
              background: 'linear-gradient(135deg, #FFD700 0%, #FFA500 50%, #FF8C00 100%)',
              boxShadow: '0 2px 8px rgba(255, 165, 0, 0.6), inset 0 -2px 4px rgba(0,0,0,0.2), inset 0 2px 4px rgba(255,255,255,0.4)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontSize: '14px',
              fontWeight: 800,
              color: '#8B4513',
              textShadow: '0 1px 0 rgba(255,255,255,0.5)',
            }}
          >
            $
          </motion.div>
        ))}
      </AnimatePresence>
    </div>
  );
}

