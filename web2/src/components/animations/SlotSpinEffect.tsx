import { motion, AnimatePresence } from 'framer-motion';
import { useEffect, useState } from 'react';

interface SlotSpinEffectProps {
  isSpinning: boolean;
  children: React.ReactNode;
}

// Motion blur trail effect during spin
export function SlotSpinEffect({ isSpinning, children }: SlotSpinEffectProps) {
  const [trails, setTrails] = useState<number[]>([]);

  useEffect(() => {
    if (isSpinning) {
      setTrails([1, 2, 3, 4]);
    } else {
      setTrails([]);
    }
  }, [isSpinning]);

  return (
    <div style={{ position: 'relative' }}>
      {/* Ghost trails */}
      <AnimatePresence>
        {trails.map((t, i) => (
          <motion.div
            key={t}
            initial={{ opacity: 0 }}
            animate={{ 
              opacity: [0.3 - i * 0.05, 0],
              y: [0, -20 - i * 10],
            }}
            transition={{
              duration: 0.15,
              repeat: Infinity,
              delay: i * 0.03,
            }}
            style={{
              position: 'absolute',
              inset: 0,
              filter: `blur(${2 + i * 2}px)`,
              pointerEvents: 'none',
            }}
          >
            {children}
          </motion.div>
        ))}
      </AnimatePresence>

      {/* Main content with motion blur during spin */}
      <motion.div
        animate={isSpinning ? {
          filter: ['blur(0px)', 'blur(2px)', 'blur(0px)'],
        } : { filter: 'blur(0px)' }}
        transition={isSpinning ? {
          duration: 0.1,
          repeat: Infinity,
        } : {}}
      >
        {children}
      </motion.div>
    </div>
  );
}

// Speed lines radiating from center
interface SpeedLinesProps {
  active: boolean;
  color?: string;
}

export function SpeedLines({ active, color = 'rgba(255,255,255,0.3)' }: SpeedLinesProps) {
  const lineCount = 12;
  const lines = Array.from({ length: lineCount }, (_, i) => ({
    angle: (360 / lineCount) * i,
    length: 30 + Math.random() * 40,
    delay: i * 0.02,
  }));

  return (
    <AnimatePresence>
      {active && (
        <motion.div
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          style={{
            position: 'absolute',
            inset: 0,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            pointerEvents: 'none',
          }}
        >
          {lines.map((line, i) => (
            <motion.div
              key={i}
              initial={{ scaleX: 0, opacity: 0 }}
              animate={{ 
                scaleX: [0, 1, 0],
                opacity: [0, 0.8, 0],
              }}
              transition={{
                duration: 0.4,
                repeat: Infinity,
                delay: line.delay,
                ease: 'easeOut',
              }}
              style={{
                position: 'absolute',
                width: `${line.length}%`,
                height: '2px',
                background: `linear-gradient(90deg, transparent, ${color}, transparent)`,
                transform: `rotate(${line.angle}deg)`,
                transformOrigin: 'left center',
                left: '50%',
              }}
            />
          ))}
        </motion.div>
      )}
    </AnimatePresence>
  );
}

// Lock-in flash effect
interface LockFlashProps {
  trigger: boolean;
  color?: string;
}

export function LockFlash({ trigger, color = '#00E676' }: LockFlashProps) {
  const [isFlashing, setIsFlashing] = useState(false);

  useEffect(() => {
    if (trigger) {
      setIsFlashing(true);
      setTimeout(() => setIsFlashing(false), 400);
    }
  }, [trigger]);

  return (
    <AnimatePresence>
      {isFlashing && (
        <motion.div
          initial={{ opacity: 0.8, scale: 0.8 }}
          animate={{ opacity: 0, scale: 1.5 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.4, ease: 'easeOut' }}
          style={{
            position: 'absolute',
            inset: -20,
            borderRadius: 'inherit',
            background: `radial-gradient(circle, ${color}60 0%, transparent 70%)`,
            pointerEvents: 'none',
          }}
        />
      )}
    </AnimatePresence>
  );
}

