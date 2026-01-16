import { motion } from 'framer-motion';
import { ReactNode } from 'react';

interface ElasticButtonProps {
  children: ReactNode;
  onClick?: () => void;
  disabled?: boolean;
  style?: React.CSSProperties;
  className?: string;
  intensity?: 'soft' | 'medium' | 'bouncy';
}

const springConfigs = {
  soft: { damping: 20, stiffness: 400 },
  medium: { damping: 15, stiffness: 350 },
  bouncy: { damping: 10, stiffness: 300 },
};

export function ElasticButton({
  children,
  onClick,
  disabled = false,
  style,
  className,
  intensity = 'medium',
}: ElasticButtonProps) {
  const config = springConfigs[intensity];

  return (
    <motion.button
      onClick={onClick}
      disabled={disabled}
      className={className}
      style={{
        border: 'none',
        background: 'transparent',
        cursor: disabled ? 'not-allowed' : 'pointer',
        ...style,
      }}
      whileHover={!disabled ? { scale: 1.05 } : {}}
      whileTap={!disabled ? { scale: 0.92 } : {}}
      transition={{ type: 'spring', ...config }}
    >
      {children}
    </motion.button>
  );
}

// Rubber band stretch effect on drag
interface RubberBandProps {
  children: ReactNode;
  direction?: 'horizontal' | 'vertical' | 'both';
  maxStretch?: number;
}

export function RubberBand({ 
  children, 
  direction = 'both',
  maxStretch = 30 
}: RubberBandProps) {
  const dragConstraints = {
    horizontal: { left: -maxStretch, right: maxStretch, top: 0, bottom: 0 },
    vertical: { left: 0, right: 0, top: -maxStretch, bottom: maxStretch },
    both: { left: -maxStretch, right: maxStretch, top: -maxStretch, bottom: maxStretch },
  };

  return (
    <motion.div
      drag
      dragConstraints={dragConstraints[direction]}
      dragElastic={0.7}
      whileDrag={{ scale: 1.05 }}
      transition={{ type: 'spring', damping: 10, stiffness: 200 }}
      style={{ cursor: 'grab' }}
    >
      {children}
    </motion.div>
  );
}

// Jelly wobble effect
interface JellyProps {
  children: ReactNode;
  trigger: boolean;
}

export function Jelly({ children, trigger }: JellyProps) {
  return (
    <motion.div
      animate={trigger ? {
        scaleX: [1, 1.1, 0.9, 1.05, 0.95, 1],
        scaleY: [1, 0.9, 1.1, 0.95, 1.05, 1],
      } : {}}
      transition={{
        duration: 0.5,
        ease: 'easeInOut',
      }}
    >
      {children}
    </motion.div>
  );
}

