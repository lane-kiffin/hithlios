import { motion, AnimatePresence } from 'framer-motion';
import { useState, useEffect } from 'react';

interface Ring {
  id: number;
  delay: number;
}

interface PulseRingsProps {
  trigger: boolean;
  color?: string;
  count?: number;
}

export function PulseRings({ trigger, color = '#00E676', count = 3 }: PulseRingsProps) {
  const [rings, setRings] = useState<Ring[]>([]);

  useEffect(() => {
    if (trigger) {
      const newRings = Array.from({ length: count }, (_, i) => ({
        id: Date.now() + i,
        delay: i * 0.15,
      }));
      setRings(newRings);

      // Clean up after animation
      setTimeout(() => setRings([]), 1500);
    }
  }, [trigger, count]);

  return (
    <AnimatePresence>
      {rings.map(ring => (
        <motion.div
          key={ring.id}
          initial={{ scale: 0.3, opacity: 0.8 }}
          animate={{ scale: 2.5, opacity: 0 }}
          exit={{ opacity: 0 }}
          transition={{
            duration: 1,
            delay: ring.delay,
            ease: [0.4, 0, 0.2, 1],
          }}
          style={{
            position: 'absolute',
            inset: 0,
            borderRadius: 'inherit',
            border: `3px solid ${color}`,
            boxShadow: `0 0 20px ${color}60, inset 0 0 20px ${color}20`,
            pointerEvents: 'none',
          }}
        />
      ))}
    </AnimatePresence>
  );
}

