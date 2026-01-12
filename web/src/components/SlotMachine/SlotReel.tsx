// Desktop-optimized Slot Reel - matches iOS ModernSlotContainer
// Clean design with lock indicator icons

import { useEffect, useState, useRef } from 'react';
import styled, { keyframes } from 'styled-components';
import { motion, AnimatePresence } from 'framer-motion';
import { theme } from '../../styles/theme';

interface SlotReelProps {
  title: string;
  value: string | null | undefined;
  isLocked: boolean;
  isRevealed: boolean;
  isSpinning: boolean;
  accentColor: string;
}

// Spinning symbols for each slot type
const SPIN_SYMBOLS: Record<string, string[]> = {
  ASSET: ['PEPE', 'MOG', 'FARTCOIN', 'PEPE', 'MOG', 'FARTCOIN', '???'],
  LEVERAGE: ['500x', '650x', '750x', '900x', '1000x', '???'],
  SIDE: ['LONG', 'SHORT', '???', 'LONG', 'SHORT', '???'],
};

export function SlotReel({
  title,
  value,
  isLocked,
  isRevealed,
  isSpinning,
  accentColor,
}: SlotReelProps) {
  const symbols = SPIN_SYMBOLS[title] || ['???'];
  const [currentIndex, setCurrentIndex] = useState(0);
  const [scrollOffset, setScrollOffset] = useState(0);
  const animationRef = useRef<number | null>(null);
  const lastTimeRef = useRef<number>(0);

  // Smooth vertical scrolling animation - SLOWER speed
  useEffect(() => {
    if (!isSpinning) {
      setScrollOffset(0);
      return;
    }

    const SCROLL_SPEED = 3; // Slower - was 8
    const LINE_HEIGHT = 50; // taller lines
    
    const animate = (timestamp: number) => {
      if (!lastTimeRef.current) lastTimeRef.current = timestamp;
      
      setScrollOffset((prev) => {
        const next = prev + SCROLL_SPEED;
        if (next >= LINE_HEIGHT) {
          setCurrentIndex((i) => (i + 1) % symbols.length);
          return next - LINE_HEIGHT;
        }
        return next;
      });
      
      animationRef.current = requestAnimationFrame(animate);
    };
    
    animationRef.current = requestAnimationFrame(animate);
    
    return () => {
      if (animationRef.current !== null) {
        cancelAnimationFrame(animationRef.current);
      }
      lastTimeRef.current = 0;
    };
  }, [isSpinning, symbols.length]);

  const isActive = isLocked || isRevealed;
  const showLockIndicator = isLocked && !isRevealed;

  // Track when slot just locked for celebration effect
  const [justLocked, setJustLocked] = useState(false);
  const prevLockedRef = useRef(isLocked);
  
  useEffect(() => {
    if (isLocked && !prevLockedRef.current) {
      setJustLocked(true);
      const timer = setTimeout(() => setJustLocked(false), 600);
      return () => clearTimeout(timer);
    }
    prevLockedRef.current = isLocked;
  }, [isLocked]);

  return (
    <Container>
      <Title>{title}</Title>
      <SlotBox $isActive={isActive} $accentColor={accentColor}>
        {/* CELEBRATION FLASH when slot locks */}
        <AnimatePresence>
          {justLocked && (
            <CelebrationFlash
              initial={{ opacity: 0, scale: 0.8 }}
              animate={{ opacity: [0, 1, 0], scale: [0.8, 1.1, 1.2] }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.5, ease: 'easeOut' }}
              $accentColor={accentColor}
            />
          )}
        </AnimatePresence>
        
        {/* Lock indicator icon - top center like iOS */}
        <AnimatePresence>
          {showLockIndicator && (
            <LockIndicator
              initial={{ opacity: 0, scale: 0.5, y: -10 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              exit={{ opacity: 0, scale: 0.5 }}
              transition={{ type: 'spring', stiffness: 400, damping: 25 }}
            >
              <LockIcon />
            </LockIndicator>
          )}
        </AnimatePresence>
        
        {/* Simple inner shadow for depth */}
        <InnerShadow />
        
        {/* Top highlight */}
        <TopHighlight $isActive={isActive} />
        
        {/* Border when active - with glow pulse */}
        <AnimatePresence>
          {isActive && (
            <ActiveBorder
              $accentColor={accentColor}
              $justLocked={justLocked}
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
            />
          )}
        </AnimatePresence>
        
        {/* Content */}
        <Content>
          {/* Symbol display */}
          <AnimatePresence mode="wait">
            {isRevealed && value ? (
              <RevealedValue
                key="revealed"
                $accentColor={accentColor}
                initial={{ scale: 0.6, opacity: 0, y: 20 }}
                animate={{ scale: 1, opacity: 1, y: 0 }}
                transition={theme.springs.reveal}
              >
                {value}
              </RevealedValue>
            ) : isSpinning ? (
              <SpinningText 
                key="spinning"
                style={{ transform: `translateY(-${scrollOffset}px)` }}
              >
                <SpinSymbol $opacity={0.2}>
                  {symbols[(currentIndex - 1 + symbols.length) % symbols.length]}
                </SpinSymbol>
                <SpinSymbol $opacity={0.8}>
                  {symbols[currentIndex]}
                </SpinSymbol>
                <SpinSymbol $opacity={0.2}>
                  {symbols[(currentIndex + 1) % symbols.length]}
                </SpinSymbol>
              </SpinningText>
            ) : (
              <PlaceholderText key="placeholder">???</PlaceholderText>
            )}
          </AnimatePresence>
        </Content>
      </SlotBox>
    </Container>
  );
}

// Lock icon SVG component
function LockIcon() {
  return (
    <svg width="10" height="12" viewBox="0 0 10 12" fill="none">
      <path
        d="M8 4.5V3.5C8 1.84315 6.65685 0.5 5 0.5C3.34315 0.5 2 1.84315 2 3.5V4.5"
        stroke="currentColor"
        strokeWidth="1.5"
        strokeLinecap="round"
      />
      <rect
        x="0.75"
        y="4.5"
        width="8.5"
        height="7"
        rx="1.5"
        fill="currentColor"
      />
    </svg>
  );
}

// Celebration flash effect
const celebrationPulse = keyframes`
  0% { box-shadow: 0 0 0 0 currentColor; }
  50% { box-shadow: 0 0 30px 10px currentColor; }
  100% { box-shadow: 0 0 0 0 transparent; }
`;

const CelebrationFlash = styled(motion.div)<{ $accentColor: string }>`
  position: absolute;
  inset: -4px;
  border-radius: calc(${theme.radii.medium} + 4px);
  background: radial-gradient(
    ellipse at 50% 50%,
    ${props => props.$accentColor}40 0%,
    transparent 70%
  );
  pointer-events: none;
  z-index: 10;
  
  &::after {
    content: '';
    position: absolute;
    inset: 4px;
    border-radius: ${theme.radii.medium};
    border: 2px solid ${props => props.$accentColor};
    animation: ${celebrationPulse} 0.5s ease-out;
    color: ${props => props.$accentColor};
  }
`;

const Container = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.sm};
`;

const Title = styled.span`
  font-size: 10px;
  font-weight: 900;
  letter-spacing: 2px;
  color: ${theme.colors.textSecondary};
  text-transform: uppercase;
`;

const SlotBox = styled.div<{ $isActive: boolean; $accentColor: string }>`
  position: relative;
  width: ${theme.layout.slotReelWidth};
  height: ${theme.layout.slotReelHeight};
  border-radius: ${theme.radii.large};
  overflow: hidden;
  background: rgba(0, 0, 0, 0.45);
  backdrop-filter: blur(12px);
  -webkit-backdrop-filter: blur(12px);
  box-shadow: 
    inset 0 2px 4px rgba(0, 0, 0, 0.3),
    0 8px 24px rgba(0, 0, 0, 0.4);
  transition: box-shadow 0.3s ease;
  
  ${props => props.$isActive && `
    box-shadow: 
      inset 0 2px 4px rgba(0, 0, 0, 0.3),
      0 8px 32px ${props.$accentColor}40,
      0 12px 24px rgba(0, 0, 0, 0.5);
  `}
`;

const lockPulse = keyframes`
  0%, 100% { opacity: 0.8; }
  50% { opacity: 1; }
`;

const LockIndicator = styled(motion.div)`
  position: absolute;
  top: 8px;
  left: 50%;
  transform: translateX(-50%);
  display: flex;
  align-items: center;
  justify-content: center;
  width: 20px;
  height: 20px;
  color: rgba(255, 255, 255, 0.6);
  z-index: 10;
  animation: ${lockPulse} 2s ease-in-out infinite;
`;

const InnerShadow = styled.div`
  position: absolute;
  inset: 0;
  border-radius: ${theme.radii.large};
  box-shadow: inset 0 4px 12px rgba(0, 0, 0, 0.4);
  pointer-events: none;
  z-index: 1;
`;

const TopHighlight = styled.div<{ $isActive: boolean }>`
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  height: 50%;
  background: linear-gradient(
    to bottom,
    rgba(255, 255, 255, ${props => props.$isActive ? 0.1 : 0.05}) 0%,
    transparent 100%
  );
  pointer-events: none;
  z-index: 2;
`;

const borderGlowAnim = keyframes`
  0%, 100% { box-shadow: 0 0 10px currentColor, inset 0 0 10px currentColor; }
  50% { box-shadow: 0 0 20px currentColor, inset 0 0 15px currentColor; }
`;

const ActiveBorder = styled(motion.div)<{ $accentColor: string; $justLocked?: boolean }>`
  position: absolute;
  inset: 0;
  border-radius: ${theme.radii.large};
  border: 2px solid ${props => props.$accentColor}80;
  pointer-events: none;
  z-index: 3;
  color: ${props => props.$accentColor}40;
  animation: ${props => props.$justLocked ? borderGlowAnim : 'none'} 0.5s ease-out;
  box-shadow: ${props => props.$justLocked 
    ? `0 0 20px ${props.$accentColor}60, inset 0 0 15px ${props.$accentColor}30`
    : `0 0 8px ${props.$accentColor}30`
  };
  transition: box-shadow 0.3s ease;
`;

const Content = styled.div`
  position: relative;
  z-index: 4;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  height: 100%;
  overflow: hidden;
`;

const baseTextStyle = `
  font-weight: 900;
  font-family: ${theme.fonts.primary};
  text-align: center;
`;

const RevealedValue = styled(motion.span)<{ $accentColor: string }>`
  ${baseTextStyle}
  font-size: ${theme.fontSizes['2xl']};
  color: white;
  text-shadow: 0 0 20px ${props => props.$accentColor};
`;

// Simple spinning text - no extra container
const SpinningText = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
  will-change: transform;
`;

const SpinSymbol = styled.span<{ $opacity: number }>`
  ${baseTextStyle}
  font-size: ${theme.fontSizes['xl']};
  color: rgba(255, 255, 255, ${props => props.$opacity});
  height: 50px;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: opacity 0.1s ease;
`;

const PlaceholderText = styled(motion.span)`
  ${baseTextStyle}
  font-size: ${theme.fontSizes['3xl']};
  color: rgba(255, 255, 255, 0.9);
`;
