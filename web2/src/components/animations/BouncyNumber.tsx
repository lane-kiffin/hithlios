import { motion, useSpring, useTransform } from 'framer-motion';
import { useEffect, useRef, useState } from 'react';

interface BouncyNumberProps {
  value: number;
  prefix?: string;
  suffix?: string;
  color?: string;
  fontSize?: string;
  fontWeight?: number;
}

export function BouncyNumber({
  value,
  prefix = '',
  suffix = '',
  color = '#fff',
  fontSize = '48px',
  fontWeight = 800,
}: BouncyNumberProps) {
  const spring = useSpring(value, {
    damping: 25,
    stiffness: 300,
    mass: 0.8,
  });

  const display = useTransform(spring, (v) => {
    const abs = Math.abs(v);
    const sign = v >= 0 ? '+' : '-';
    return `${prefix}${sign}$${abs.toFixed(2)}${suffix}`;
  });

  // Bounce scale effect on significant changes
  const [bounce, setBounce] = useState(1);
  const prevValue = useRef(value);

  useEffect(() => {
    const diff = Math.abs(value - prevValue.current);
    if (diff > 0.5) {
      // Trigger bounce based on change magnitude
      const intensity = Math.min(1.15, 1 + diff * 0.01);
      setBounce(intensity);
      setTimeout(() => setBounce(1), 150);
    }
    prevValue.current = value;
    spring.set(value);
  }, [value, spring]);

  return (
    <motion.div
      animate={{ scale: bounce }}
      transition={{ type: 'spring', damping: 10, stiffness: 400 }}
      style={{
        fontSize,
        fontWeight,
        fontFamily: "'Nunito', sans-serif",
        color,
        textShadow: `0 0 30px ${color}40`,
        display: 'inline-block',
        transformOrigin: 'center',
      }}
    >
      {display}
    </motion.div>
  );
}

// Individual digit that morphs with spring physics
interface MorphDigitProps {
  digit: string;
  color?: string;
}

export function MorphDigit({ digit, color = '#fff' }: MorphDigitProps) {
  return (
    <motion.span
      key={digit}
      initial={{ y: 20, opacity: 0, scale: 0.5 }}
      animate={{ y: 0, opacity: 1, scale: 1 }}
      exit={{ y: -20, opacity: 0, scale: 0.5 }}
      transition={{
        type: 'spring',
        damping: 20,
        stiffness: 400,
      }}
      style={{ 
        display: 'inline-block',
        color,
      }}
    >
      {digit}
    </motion.span>
  );
}

// Morphing number display - each digit animates independently
interface MorphingNumberProps {
  value: number;
  decimals?: number;
  color?: string;
  fontSize?: string;
}

export function MorphingNumber({ 
  value, 
  decimals = 2, 
  color = '#fff',
  fontSize = '48px' 
}: MorphingNumberProps) {
  const formatted = Math.abs(value).toFixed(decimals);
  const sign = value >= 0 ? '+' : '-';
  const chars = `${sign}$${formatted}`.split('');

  return (
    <div style={{ 
      fontSize, 
      fontWeight: 800, 
      fontFamily: "'Nunito', sans-serif",
      display: 'flex',
      color,
    }}>
      {chars.map((char, i) => (
        <motion.span
          key={`${i}-${char}`}
          initial={{ y: 15, opacity: 0, rotateX: -90 }}
          animate={{ y: 0, opacity: 1, rotateX: 0 }}
          transition={{
            type: 'spring',
            damping: 20,
            stiffness: 350,
            delay: i * 0.02,
          }}
          style={{ display: 'inline-block' }}
        >
          {char}
        </motion.span>
      ))}
    </div>
  );
}

