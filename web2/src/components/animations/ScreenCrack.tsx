import { motion, AnimatePresence } from 'framer-motion';
import { useEffect, useState } from 'react';

interface CrackLine {
  id: number;
  path: string;
  delay: number;
  strokeWidth: number;
}

interface ScreenCrackProps {
  trigger: boolean;
  duration?: number;
}

// Generate random crack paths from a center point
function generateCracks(count: number): CrackLine[] {
  const cracks: CrackLine[] = [];
  const centerX = 50;
  const centerY = 50;

  for (let i = 0; i < count; i++) {
    const angle = (Math.PI * 2 * i) / count + (Math.random() - 0.5) * 0.8;
    let x = centerX;
    let y = centerY;
    let pathD = `M ${x} ${y}`;

    // Create jagged line outward
    const segments = 4 + Math.floor(Math.random() * 4);
    for (let j = 0; j < segments; j++) {
      const segmentLength = 8 + Math.random() * 15;
      const angleVariation = (Math.random() - 0.5) * 0.6;
      x += Math.cos(angle + angleVariation) * segmentLength;
      y += Math.sin(angle + angleVariation) * segmentLength;
      pathD += ` L ${x} ${y}`;

      // Add small branches
      if (Math.random() > 0.5 && j > 0) {
        const branchAngle = angle + (Math.random() > 0.5 ? 0.5 : -0.5);
        const branchLength = 3 + Math.random() * 8;
        const bx = x + Math.cos(branchAngle) * branchLength;
        const by = y + Math.sin(branchAngle) * branchLength;
        cracks.push({
          id: Date.now() + i * 100 + j,
          path: `M ${x} ${y} L ${bx} ${by}`,
          delay: i * 0.03 + j * 0.02 + 0.1,
          strokeWidth: 0.5 + Math.random() * 0.5,
        });
      }
    }

    cracks.push({
      id: Date.now() + i,
      path: pathD,
      delay: i * 0.03,
      strokeWidth: 1 + Math.random() * 1.5,
    });
  }

  return cracks;
}

export function ScreenCrack({ trigger, duration = 2000 }: ScreenCrackProps) {
  const [cracks, setCracks] = useState<CrackLine[]>([]);
  const [isVisible, setIsVisible] = useState(false);

  useEffect(() => {
    if (trigger) {
      setCracks(generateCracks(8));
      setIsVisible(true);

      setTimeout(() => {
        setIsVisible(false);
        setTimeout(() => setCracks([]), 500);
      }, duration);
    }
  }, [trigger, duration]);

  return (
    <AnimatePresence>
      {isVisible && cracks.length > 0 && (
        <motion.div
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.3 }}
          style={{
            position: 'fixed',
            inset: 0,
            pointerEvents: 'none',
            zIndex: 1001,
          }}
        >
          {/* Flash effect */}
          <motion.div
            initial={{ opacity: 0.6 }}
            animate={{ opacity: 0 }}
            transition={{ duration: 0.3 }}
            style={{
              position: 'absolute',
              inset: 0,
              background: 'radial-gradient(circle at 50% 50%, rgba(255,100,100,0.3) 0%, transparent 70%)',
            }}
          />

          <svg
            width="100%"
            height="100%"
            viewBox="0 0 100 100"
            preserveAspectRatio="none"
            style={{ position: 'absolute', inset: 0 }}
          >
            <defs>
              <filter id="crack-glow">
                <feGaussianBlur stdDeviation="0.3" result="blur" />
                <feMerge>
                  <feMergeNode in="blur" />
                  <feMergeNode in="SourceGraphic" />
                </feMerge>
              </filter>
            </defs>

            {cracks.map(crack => (
              <motion.path
                key={crack.id}
                d={crack.path}
                fill="none"
                stroke="rgba(255,255,255,0.9)"
                strokeWidth={crack.strokeWidth}
                strokeLinecap="round"
                filter="url(#crack-glow)"
                initial={{ pathLength: 0, opacity: 0 }}
                animate={{ pathLength: 1, opacity: [0, 1, 1, 0.5] }}
                transition={{
                  pathLength: { duration: 0.15, delay: crack.delay, ease: 'easeOut' },
                  opacity: { duration: duration / 1000, delay: crack.delay },
                }}
              />
            ))}

            {/* Impact point */}
            <motion.circle
              cx="50"
              cy="50"
              r="3"
              fill="rgba(255,255,255,0.8)"
              initial={{ scale: 0, opacity: 1 }}
              animate={{ scale: [0, 2, 0], opacity: [1, 0.5, 0] }}
              transition={{ duration: 0.4 }}
            />
          </svg>
        </motion.div>
      )}
    </AnimatePresence>
  );
}

