// RollingNumber component - matches iOS RollingDigitsView
// Animates number changes with a slot machine rolling effect

import { useEffect, useRef, useState } from 'react';
import styled from 'styled-components';
import { motion, useSpring } from 'framer-motion';
import { theme } from '../../styles/theme';

interface RollingNumberProps {
  value: number;
  prefix?: string;
  suffix?: string;
  decimals?: number;
  fontSize?: string;
  color?: string;
  showSign?: boolean;
  className?: string;
}

export function RollingNumber({
  value,
  prefix = '',
  suffix = '',
  decimals = 2,
  fontSize = '48px',
  color = 'white',
  showSign = false,
  className,
}: RollingNumberProps) {
  // Animated spring value for smooth transitions
  const springValue = useSpring(value, {
    stiffness: 100,
    damping: 20,
    mass: 0.5,
  });
  
  // Update spring when value changes
  useEffect(() => {
    springValue.set(value);
  }, [value, springValue]);
  
  const isPositive = value >= 0;
  const sign = showSign ? (isPositive ? '+' : '-') : (value < 0 ? '-' : '');
  
  return (
    <Container className={className} $fontSize={fontSize} $color={color}>
      {sign && <Sign>{sign}</Sign>}
      {prefix && <Prefix>{prefix}</Prefix>}
      <AnimatedValue fontSize={fontSize} springValue={springValue} decimals={decimals} />
      {suffix && <Suffix>{suffix}</Suffix>}
    </Container>
  );
}

// Separate component for the animated digits
function AnimatedValue({ 
  fontSize, 
  springValue, 
  decimals 
}: { 
  fontSize: string; 
  springValue: ReturnType<typeof useSpring>;
  decimals: number;
}) {
  // Initialize with the current spring value
  const [displayDigits, setDisplayDigits] = useState<string[]>(() => {
    const initial = springValue.get();
    return Math.abs(initial).toFixed(decimals).split('');
  });
  
  useEffect(() => {
    // Set initial value immediately
    const initial = springValue.get();
    setDisplayDigits(Math.abs(initial).toFixed(decimals).split(''));
    
    const unsubscribe = springValue.on('change', (v) => {
      const formatted = Math.abs(v).toFixed(decimals);
      setDisplayDigits(formatted.split(''));
    });
    
    return unsubscribe;
  }, [springValue, decimals]);
  
  return (
    <DigitsContainer>
      {displayDigits.map((char, index) => (
        <RollingDigit 
          key={`${index}-${displayDigits.length}`} 
          char={char} 
          fontSize={fontSize}
          delay={index * 0.02}
        />
      ))}
    </DigitsContainer>
  );
}

// Individual rolling digit
function RollingDigit({ 
  char, 
  fontSize,
  delay 
}: { 
  char: string; 
  fontSize: string;
  delay: number;
}) {
  const prevCharRef = useRef(char);
  const [, setIsRolling] = useState(false);
  
  useEffect(() => {
    if (char !== prevCharRef.current && !isNaN(Number(char))) {
      setIsRolling(true);
      const timer = setTimeout(() => setIsRolling(false), 150);
      prevCharRef.current = char;
      return () => clearTimeout(timer);
    }
    prevCharRef.current = char;
  }, [char]);
  
  // Non-numeric characters (like decimal point) don't roll
  if (isNaN(Number(char))) {
    return <StaticChar $fontSize={fontSize}>{char}</StaticChar>;
  }
  
  return (
    <DigitContainer $fontSize={fontSize}>
      <DigitReel
        $digit={Number(char)}
        initial={false}
        animate={{ 
          y: -Number(char) * parseFloat(fontSize) * 1.2
        }}
        transition={{
          type: 'spring',
          stiffness: 300,
          damping: 30,
          delay,
        }}
      >
        {[0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map((num) => (
          <Digit key={num} $fontSize={fontSize}>
            {num}
          </Digit>
        ))}
      </DigitReel>
    </DigitContainer>
  );
}

// ============ Styled Components ============

const Container = styled.div<{ $fontSize: string; $color: string }>`
  display: flex;
  align-items: baseline;
  font-family: ${theme.fonts.display};
  font-size: ${props => props.$fontSize};
  font-weight: ${theme.fontWeights.black};
  color: ${props => props.$color};
  line-height: 1;
  letter-spacing: -0.03em;
`;

const Sign = styled.span`
  margin-right: 2px;
`;

const Prefix = styled.span`
  opacity: 0.9;
`;

const Suffix = styled.span`
  opacity: 0.7;
  margin-left: 4px;
`;

const DigitsContainer = styled.div`
  display: flex;
  align-items: center;
`;

const DigitContainer = styled.div<{ $fontSize: string }>`
  position: relative;
  width: ${props => `calc(${props.$fontSize} * 0.65)`};
  height: ${props => `calc(${props.$fontSize} * 1.2)`};
  overflow: hidden;
`;

const DigitReel = styled(motion.div)<{ $digit: number }>`
  position: absolute;
  top: 0;
  left: 0;
  display: flex;
  flex-direction: column;
`;

const Digit = styled.span<{ $fontSize: string }>`
  display: flex;
  align-items: center;
  justify-content: center;
  width: ${props => `calc(${props.$fontSize} * 0.65)`};
  height: ${props => `calc(${props.$fontSize} * 1.2)`};
`;

const StaticChar = styled.span<{ $fontSize: string }>`
  display: flex;
  align-items: center;
  justify-content: center;
  width: ${props => `calc(${props.$fontSize} * 0.35)`};
`;

// ============ Convenience exports ============

interface PNLDisplayProps {
  pnl: number;
  showPercent?: boolean;
  pnlPercent?: number;
  size?: 'sm' | 'md' | 'lg' | 'xl';
}

const SIZE_MAP = {
  sm: '24px',
  md: '36px',
  lg: '48px',
  xl: '64px',
};

export function PNLDisplay({ pnl, showPercent, pnlPercent = 0, size = 'lg' }: PNLDisplayProps) {
  const isProfitable = pnl >= 0;
  const color = isProfitable ? theme.colors.accentGreen : theme.colors.accentRed;
  const fontSize = SIZE_MAP[size];
  const percentFontSize = `calc(${fontSize} * 0.5)`;
  
  return (
    <PNLContainer>
      <RollingNumber
        value={pnl}
        prefix="$"
        showSign
        decimals={2}
        fontSize={fontSize}
        color={color}
      />
      {showPercent && (
        <PNLPercentText $color={color} style={{ fontSize: percentFontSize }}>
          {isProfitable ? '+' : ''}{pnlPercent.toFixed(1)}%
        </PNLPercentText>
      )}
    </PNLContainer>
  );
}

const PNLContainer = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.xs};
`;

const PNLPercentText = styled.span<{ $color: string }>`
  font-family: ${theme.fonts.display};
  font-weight: ${theme.fontWeights.bold};
  color: ${props => props.$color};
  opacity: 0.85;
`;

