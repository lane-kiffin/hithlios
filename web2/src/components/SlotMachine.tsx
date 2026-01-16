import { useEffect, useState, useRef, useCallback } from 'react';
import { motion, useSpring, useTransform } from 'framer-motion';
import { theme } from '../styles/theme';

// Slot reel symbols (shown during spin)
const ASSETS = ['BTC', 'ETH', 'SOL', 'DOGE', 'XRP', 'ADA'];
const LEVERAGES = ['500×', '600×', '700×', '800×', '900×', '1000×'];
const SIDES = ['LONG', 'SHORT'];

interface SlotReelProps {
  title: string;
  symbols: string[];
  accentColor: string;
  isSpinning: boolean;
  lockedValue?: string;
  showLockBadge?: boolean;
  hideValue?: boolean;
  onLockComplete?: () => void;
}

function SlotReel({
  title,
  symbols,
  accentColor,
  isSpinning,
  lockedValue,
  showLockBadge,
  hideValue = false,
  onLockComplete,
}: SlotReelProps) {
  const [currentIndex, setCurrentIndex] = useState(0);
  const [isDecelerating, setIsDecelerating] = useState(false);
  const [hasLocked, setHasLocked] = useState(false);
  const frameRef = useRef<number>();
  const velocityRef = useRef(0);
  const wasSpinningRef = useRef(false);
  
  const bounceY = useSpring(0, { damping: 12, stiffness: 400 });
  const bounceScale = useSpring(1, { damping: 15, stiffness: 300 });

  const shouldSpin = isSpinning && !lockedValue;
  const isLocked = !!lockedValue;

  useEffect(() => {
    if (shouldSpin && !wasSpinningRef.current) {
      wasSpinningRef.current = true;
      velocityRef.current = 25;
      setIsDecelerating(false);
      setHasLocked(false);
    }
  }, [shouldSpin]);

  useEffect(() => {
    if (isLocked && wasSpinningRef.current && !hasLocked) {
      setIsDecelerating(true);
      
      const decelerate = () => {
        velocityRef.current *= 0.82;
        if (velocityRef.current > 2) {
          setCurrentIndex(prev => (prev + 1) % symbols.length);
        }
        if (velocityRef.current < 1.5) {
          setIsDecelerating(false);
          setHasLocked(true);
          bounceY.set(-12);
          bounceScale.set(1.08);
          setTimeout(() => { bounceY.set(6); bounceScale.set(0.95); }, 90);
          setTimeout(() => { bounceY.set(-2); bounceScale.set(1.02); }, 180);
          setTimeout(() => { bounceY.set(0); bounceScale.set(1); onLockComplete?.(); }, 280);
          return;
        }
        frameRef.current = requestAnimationFrame(decelerate);
      };
      
      setTimeout(() => { frameRef.current = requestAnimationFrame(decelerate); }, 50);
      return () => { if (frameRef.current) cancelAnimationFrame(frameRef.current); };
    }
  }, [isLocked, hasLocked, symbols.length, bounceY, bounceScale, onLockComplete]);

  useEffect(() => {
    if (!shouldSpin || isDecelerating) return;
    let lastTime = 0;
    const baseInterval = 45;
    const animate = (time: number) => {
      const elapsed = time - lastTime;
      if (elapsed >= baseInterval) {
        setCurrentIndex(prev => (prev + 1) % symbols.length);
        lastTime = time;
      }
      frameRef.current = requestAnimationFrame(animate);
    };
    frameRef.current = requestAnimationFrame(animate);
    return () => { if (frameRef.current) cancelAnimationFrame(frameRef.current); };
  }, [shouldSpin, isDecelerating, symbols.length]);

  useEffect(() => {
    if (!isSpinning && !isLocked) {
      wasSpinningRef.current = false;
      setHasLocked(false);
      setIsDecelerating(false);
    }
  }, [isSpinning, isLocked]);

  const showSpinning = (shouldSpin || isDecelerating) && !hasLocked;
  const showLockedLogo = isLocked && hasLocked && hideValue;
  const showLockedValue = isLocked && hasLocked && !hideValue;
  const showIdleLogo = !shouldSpin && !isLocked && !isDecelerating;

  const bounceYTransform = useTransform(bounceY, v => v);
  const bounceScaleTransform = useTransform(bounceScale, v => v);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '12px' }}>
      {/* Title */}
      <span
        style={{
          fontSize: '11px',
          fontWeight: 600,
          letterSpacing: '0.1em',
          color: isLocked && hasLocked ? accentColor : theme.colors.textMuted,
          transition: 'color 200ms ease',
        }}
      >
        {title}
      </span>

      {/* Slot container - looks like a real reel window */}
      <motion.div
        style={{
          position: 'relative',
          width: '130px',
          height: '90px',
          borderRadius: theme.radii.lg,
          background: theme.colors.surfaceCard,
          border: `1px solid ${isLocked && hasLocked ? `${accentColor}50` : theme.colors.borderStrong}`,
          boxShadow: isLocked && hasLocked
            ? `${theme.shadows.md}, 0 0 20px ${accentColor}20, inset 0 2px 4px rgba(0,0,0,0.3)`
            : `${theme.shadows.sm}, inset 0 2px 4px rgba(0,0,0,0.3)`,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          overflow: 'hidden',
          y: bounceYTransform,
          scale: bounceScaleTransform,
        }}
      >
        {/* Inner shadow / reel window effect */}
        <div
          style={{
            position: 'absolute',
            inset: 0,
            borderRadius: theme.radii.lg,
            boxShadow: 'inset 0 8px 16px rgba(0,0,0,0.4), inset 0 -4px 8px rgba(0,0,0,0.2)',
            pointerEvents: 'none',
          }}
        />

        {/* Top/bottom fade for reel effect */}
        <div
          style={{
            position: 'absolute',
            top: 0,
            left: 0,
            right: 0,
            height: '20px',
            background: 'linear-gradient(180deg, rgba(32,32,40,0.9) 0%, transparent 100%)',
            pointerEvents: 'none',
            zIndex: 2,
          }}
        />
        <div
          style={{
            position: 'absolute',
            bottom: 0,
            left: 0,
            right: 0,
            height: '20px',
            background: 'linear-gradient(0deg, rgba(32,32,40,0.9) 0%, transparent 100%)',
            pointerEvents: 'none',
            zIndex: 2,
          }}
        />

        {/* Lock badge */}
        {showLockBadge && hasLocked && (
          <motion.div
            initial={{ scale: 0, opacity: 0 }}
            animate={{ scale: 1, opacity: 1 }}
            style={{
              position: 'absolute',
              top: '6px',
              right: '6px',
              width: '20px',
              height: '20px',
              borderRadius: '50%',
              background: `${accentColor}30`,
              border: `1px solid ${accentColor}50`,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontSize: '10px',
              zIndex: 10,
            }}
          >
            🔒
          </motion.div>
        )}

        {/* Content */}
        <div style={{ position: 'relative', zIndex: 1 }}>
          {showIdleLogo && (
            <motion.img
              src="/hitone-logo-white.png"
              alt="HIT ONE"
              initial={{ opacity: 0, scale: 0.8 }}
              animate={{ opacity: 0.6, scale: 1 }}
              style={{ width: '60px', height: 'auto', objectFit: 'contain' }}
            />
          )}

          {showLockedLogo && (
            <motion.img
              src="/hitone-logo-white.png"
              alt="HIT ONE"
              initial={{ scale: 1.2, opacity: 0 }}
              animate={{ scale: 1, opacity: 0.8 }}
              transition={{ type: 'spring', damping: 15, stiffness: 300 }}
              style={{ width: '60px', height: 'auto', objectFit: 'contain', filter: `drop-shadow(0 0 12px ${accentColor}40)` }}
            />
          )}

          {showSpinning && (
            <motion.div
              key={currentIndex}
              initial={{ y: -30, opacity: 0 }}
              animate={{ y: 0, opacity: 1 }}
              exit={{ y: 30, opacity: 0 }}
              transition={{ duration: 0.04, ease: 'linear' }}
              style={{
                fontSize: '24px',
                fontWeight: 700,
                color: theme.colors.textPrimary,
                fontFamily: theme.fonts.mono,
              }}
            >
              {symbols[currentIndex]}
            </motion.div>
          )}

          {showLockedValue && (
            <motion.div
              initial={{ scale: 1.3, opacity: 0 }}
              animate={{ scale: 1, opacity: 1 }}
              transition={{ type: 'spring', damping: 15, stiffness: 300 }}
              style={{
                fontSize: '26px',
                fontWeight: 700,
                color: theme.colors.textPrimary,
                fontFamily: theme.fonts.mono,
                textShadow: `0 0 20px ${accentColor}`,
              }}
            >
              {lockedValue}
            </motion.div>
          )}
        </div>

        {/* Spinning overlay */}
        {showSpinning && (
          <div
            style={{
              position: 'absolute',
              inset: 0,
              background: 'linear-gradient(180deg, rgba(0,0,0,0.15) 0%, transparent 30%, transparent 70%, rgba(0,0,0,0.15) 100%)',
              pointerEvents: 'none',
            }}
          />
        )}

        {/* Lock flash */}
        {isLocked && hasLocked && (
          <motion.div
            initial={{ opacity: 0.5, scale: 0.8 }}
            animate={{ opacity: 0, scale: 1.3 }}
            transition={{ duration: 0.4 }}
            style={{
              position: 'absolute',
              inset: -10,
              borderRadius: '50%',
              background: `radial-gradient(circle, ${accentColor}40 0%, transparent 70%)`,
              pointerEvents: 'none',
            }}
          />
        )}
      </motion.div>
    </div>
  );
}

interface SlotMachineProps {
  isSpinning: boolean;
  lockedAsset?: string;
  lockedLeverage?: string;
  lockedSide?: string;
  showLocks?: boolean;
  hideValues?: boolean;
  onLockProgress?: (slot: 'asset' | 'leverage' | 'side') => void;
}

export function SlotMachine({
  isSpinning,
  lockedAsset,
  lockedLeverage,
  lockedSide,
  showLocks = false,
  hideValues = false,
  onLockProgress,
}: SlotMachineProps) {
  const handleAssetLockComplete = useCallback(() => { onLockProgress?.('asset'); }, [onLockProgress]);
  const handleLeverageLockComplete = useCallback(() => { onLockProgress?.('leverage'); }, [onLockProgress]);
  const handleSideLockComplete = useCallback(() => { onLockProgress?.('side'); }, [onLockProgress]);

  return (
    <div style={{ display: 'flex', gap: '20px', justifyContent: 'center', alignItems: 'flex-start' }}>
      <SlotReel
        title="ASSET"
        symbols={ASSETS}
        accentColor={theme.colors.slotAsset}
        isSpinning={isSpinning}
        lockedValue={lockedAsset}
        showLockBadge={showLocks}
        hideValue={hideValues}
        onLockComplete={handleAssetLockComplete}
      />
      <SlotReel
        title="LEVERAGE"
        symbols={LEVERAGES}
        accentColor={theme.colors.slotLeverage}
        isSpinning={isSpinning}
        lockedValue={lockedLeverage}
        showLockBadge={showLocks}
        hideValue={hideValues}
        onLockComplete={handleLeverageLockComplete}
      />
      <SlotReel
        title="SIDE"
        symbols={SIDES}
        accentColor={theme.colors.slotSide}
        isSpinning={isSpinning}
        lockedValue={lockedSide}
        showLockBadge={showLocks}
        hideValue={hideValues}
        onLockComplete={handleSideLockComplete}
      />
    </div>
  );
}
