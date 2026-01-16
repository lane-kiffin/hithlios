import { motion } from 'framer-motion';
import { ReactNode } from 'react';

interface PopRevealProps {
  children: ReactNode;
  delay?: number;
  duration?: number;
}

// Premium pop-in with overshoot bounce
export function PopReveal({ children, delay = 0, duration = 0.5 }: PopRevealProps) {
  return (
    <motion.div
      initial={{ scale: 0, opacity: 0 }}
      animate={{ scale: 1, opacity: 1 }}
      exit={{ scale: 0, opacity: 0 }}
      transition={{
        type: 'spring',
        damping: 12,
        stiffness: 200,
        delay,
        duration,
      }}
    >
      {children}
    </motion.div>
  );
}

// Staggered pop reveal for lists
interface StaggeredPopProps {
  children: ReactNode[];
  staggerDelay?: number;
}

export function StaggeredPop({ children, staggerDelay = 0.1 }: StaggeredPopProps) {
  return (
    <>
      {children.map((child, i) => (
        <motion.div
          key={i}
          initial={{ scale: 0, opacity: 0, y: 20 }}
          animate={{ scale: 1, opacity: 1, y: 0 }}
          transition={{
            type: 'spring',
            damping: 15,
            stiffness: 250,
            delay: i * staggerDelay,
          }}
        >
          {child}
        </motion.div>
      ))}
    </>
  );
}

// Flip reveal (card flip effect)
interface FlipRevealProps {
  children: ReactNode;
  isFlipped: boolean;
  front?: ReactNode;
}

export function FlipReveal({ children, isFlipped, front }: FlipRevealProps) {
  return (
    <motion.div
      style={{
        perspective: '1000px',
        transformStyle: 'preserve-3d',
      }}
    >
      <motion.div
        animate={{ rotateY: isFlipped ? 180 : 0 }}
        transition={{
          type: 'spring',
          damping: 20,
          stiffness: 150,
        }}
        style={{
          transformStyle: 'preserve-3d',
          position: 'relative',
        }}
      >
        {/* Front */}
        <div
          style={{
            backfaceVisibility: 'hidden',
            position: isFlipped ? 'absolute' : 'relative',
            inset: 0,
          }}
        >
          {front}
        </div>

        {/* Back */}
        <div
          style={{
            backfaceVisibility: 'hidden',
            transform: 'rotateY(180deg)',
            position: isFlipped ? 'relative' : 'absolute',
            inset: 0,
          }}
        >
          {children}
        </div>
      </motion.div>
    </motion.div>
  );
}

// Slam down effect (heavy impact)
interface SlamDownProps {
  children: ReactNode;
  trigger: boolean;
}

export function SlamDown({ children, trigger }: SlamDownProps) {
  return (
    <motion.div
      initial={false}
      animate={trigger ? {
        y: [-50, 0],
        scale: [1.2, 1],
        opacity: [0, 1],
      } : {}}
      transition={{
        type: 'spring',
        damping: 8,
        stiffness: 500,
      }}
    >
      {children}
    </motion.div>
  );
}

// Zoom blur entrance (speed lines effect)
interface ZoomBlurProps {
  children: ReactNode;
  isActive: boolean;
}

export function ZoomBlur({ children, isActive }: ZoomBlurProps) {
  return (
    <motion.div
      animate={isActive ? {
        scale: [0.5, 1],
        filter: ['blur(20px)', 'blur(0px)'],
        opacity: [0, 1],
      } : {}}
      transition={{
        duration: 0.3,
        ease: [0.16, 1, 0.3, 1],
      }}
    >
      {children}
    </motion.div>
  );
}

