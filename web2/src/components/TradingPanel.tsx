import { useState, useEffect, useRef, useCallback, useMemo } from 'react';
import { motion, useSpring, useTransform, AnimatePresence } from 'framer-motion';
import { theme, formatCurrency } from '../styles/theme';

interface TradingPanelProps {
  asset: string;
  leverage: string;
  side: string;
  pnl: number;
  pnlPercent: number;
  betAmount: number;
  balance: number;
  elapsedTime: number;
  onClose: () => void;
  isClosing: boolean;
  hiddenMode?: boolean;
}

// Determine emotional state
type TradeState = 'winning' | 'losing' | 'critical';

function getTradeState(pnlPercent: number): TradeState {
  if (pnlPercent <= -10) return 'critical';
  if (pnlPercent < 0) return 'losing';
  return 'winning';
}

// Animated counting number
function AnimatedPnL({ value }: { value: number }) {
  const spring = useSpring(value, { damping: 20, stiffness: 150 });
  const display = useTransform(spring, (v) => {
    const abs = Math.abs(v);
    return `${v >= 0 ? '+' : '-'}$${abs.toFixed(2)}`;
  });
  
  useEffect(() => { spring.set(value); }, [value, spring]);
  return <motion.span>{display}</motion.span>;
}

// Timer that feels ominous
function OminousTimer({ seconds }: { seconds: number }) {
  const mins = Math.floor(seconds / 60);
  const secs = Math.floor(seconds % 60);
  const display = mins > 0 ? `${mins}:${secs.toString().padStart(2, '0')}` : `${secs}s`;
  
  return (
    <motion.div
      animate={{ scale: [1, 1.02, 1] }}
      transition={{ duration: 2, repeat: Infinity }}
      style={{
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        gap: '4px',
      }}
    >
      <span style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '0.15em', color: theme.colors.textMuted }}>
        TIME ACTIVE
      </span>
      <motion.span
        style={{
          fontSize: '36px',
          fontWeight: 700,
          fontFamily: theme.fonts.mono,
          color: theme.colors.textPrimary,
          letterSpacing: '-0.02em',
        }}
      >
        {display}
      </motion.span>
    </motion.div>
  );
}

// Exposure indicator (dots instead of numbers)
function ExposureIndicator({ level }: { level: number }) {
  const dots = 5;
  const filled = Math.min(dots, Math.max(1, Math.ceil(level * dots)));
  
  return (
    <div style={{ display: 'flex', gap: '4px' }}>
      {Array.from({ length: dots }).map((_, i) => (
        <motion.div
          key={i}
          animate={i < filled ? { opacity: [0.7, 1, 0.7] } : {}}
          transition={{ duration: 1.5, repeat: Infinity, delay: i * 0.1 }}
          style={{
            width: '8px',
            height: '8px',
            borderRadius: '50%',
            background: i < filled 
              ? filled >= 4 ? theme.colors.lose : filled >= 3 ? theme.colors.warning : theme.colors.primary
              : 'rgba(255,255,255,0.1)',
          }}
        />
      ))}
    </div>
  );
}

// Stability bar (depletes over time / as loss increases)
function StabilityBar({ stability }: { stability: number }) {
  const color = stability > 0.6 ? theme.colors.win : stability > 0.3 ? theme.colors.warning : theme.colors.lose;
  
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <span style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '0.1em', color: theme.colors.textMuted }}>
          STABILITY
        </span>
        <span style={{ fontSize: '11px', fontWeight: 600, color, textTransform: 'uppercase' }}>
          {stability > 0.6 ? 'Stable' : stability > 0.3 ? 'Volatile' : 'Critical'}
        </span>
      </div>
      <div style={{ height: '4px', borderRadius: '2px', background: 'rgba(255,255,255,0.1)', overflow: 'hidden' }}>
        <motion.div
          animate={{ width: `${stability * 100}%` }}
          transition={{ duration: 0.5 }}
          style={{ height: '100%', borderRadius: '2px', background: color }}
        />
      </div>
    </div>
  );
}

// Keycap
function Keycap({ children }: { children: React.ReactNode }) {
  return (
    <span
      style={{
        display: 'inline-flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '3px 8px',
        borderRadius: '4px',
        background: 'rgba(255, 255, 255, 0.06)',
        border: '1px solid rgba(255, 255, 255, 0.1)',
        boxShadow: 'inset 0 -1px 0 rgba(0,0,0,0.2)',
        fontSize: '10px',
        fontFamily: theme.fonts.mono,
        fontWeight: 500,
        color: theme.colors.textSecondary,
      }}
    >
      {children}
    </span>
  );
}

export function TradingPanel({
  pnl,
  pnlPercent,
  betAmount,
  balance,
  elapsedTime,
  onClose,
  isClosing,
}: TradingPanelProps) {
  const isWin = pnl >= 0;
  const tradeState = getTradeState(pnlPercent);
  
  const stateColors = {
    winning: theme.colors.win,
    losing: theme.colors.lose,
    critical: theme.colors.lose,
  };
  const color = stateColors[tradeState];
  
  // Calculate stability (decreases with loss and time)
  const stability = useMemo(() => {
    const lossFactor = Math.max(0, 1 + (pnlPercent / 100) * 2);
    const timeFactor = Math.max(0.3, 1 - (elapsedTime / 120));
    return Math.min(1, Math.max(0.1, lossFactor * timeFactor));
  }, [pnlPercent, elapsedTime]);
  
  // Exposure level (based on bet relative to balance)
  const exposure = betAmount / (balance + betAmount);
  
  // Chart data
  const [prices, setPrices] = useState<number[]>([50]);
  const targetPriceRef = useRef(50);
  const currentPriceRef = useRef(50);
  const animationRef = useRef<number>();

  useEffect(() => {
    const updatePrice = () => {
      const baseTarget = 50 + (pnlPercent / 100) * 40;
      // More volatility when critical
      const volatility = tradeState === 'critical' ? 8 : tradeState === 'losing' ? 5 : 3;
      const noise = (Math.random() - 0.5) * volatility;
      targetPriceRef.current = Math.max(5, Math.min(95, baseTarget + noise));
      
      const lerp = 0.06;
      currentPriceRef.current += (targetPriceRef.current - currentPriceRef.current) * lerp;
      
      setPrices(prev => [...prev, currentPriceRef.current].slice(-200));
      animationRef.current = requestAnimationFrame(updatePrice);
    };
    
    animationRef.current = requestAnimationFrame(updatePrice);
    return () => { if (animationRef.current) cancelAnimationFrame(animationRef.current); };
  }, [pnlPercent, tradeState]);

  // Generate chart path
  const chartWidth = 600;
  const chartHeight = 200;
  const padding = 20;
  
  const minPrice = Math.min(...prices.slice(-100));
  const maxPrice = Math.max(...prices.slice(-100));
  const range = Math.max(maxPrice - minPrice, 20);
  
  const recentPrices = prices.slice(-100);
  const points = recentPrices.map((price, i) => ({
    x: padding + (i / (recentPrices.length - 1 || 1)) * (chartWidth - padding * 2),
    y: padding + (1 - (price - minPrice + range * 0.1) / (range * 1.2)) * (chartHeight - padding * 2),
  }));

  const pathD = points.length > 1
    ? `M ${points[0].x} ${points[0].y} ` + points.slice(1).map(p => `L ${p.x} ${p.y}`).join(' ')
    : '';

  const areaD = pathD 
    ? `${pathD} L ${points[points.length - 1].x} ${chartHeight - padding} L ${points[0].x} ${chartHeight - padding} Z`
    : '';

  // Hold state for dangerous actions
  const [holdingDouble, setHoldingDouble] = useState(false);
  const [holdProgress, setHoldProgress] = useState(0);
  const holdTimerRef = useRef<number>();

  const startHold = () => {
    setHoldingDouble(true);
    setHoldProgress(0);
    const startTime = Date.now();
    const duration = 800;
    
    const tick = () => {
      const elapsed = Date.now() - startTime;
      const progress = Math.min(1, elapsed / duration);
      setHoldProgress(progress);
      
      if (progress < 1) {
        holdTimerRef.current = requestAnimationFrame(tick);
      } else {
        // Action complete
        setHoldingDouble(false);
        setHoldProgress(0);
      }
    };
    holdTimerRef.current = requestAnimationFrame(tick);
  };

  const endHold = () => {
    setHoldingDouble(false);
    setHoldProgress(0);
    if (holdTimerRef.current) cancelAnimationFrame(holdTimerRef.current);
  };

  return (
    <div style={{ position: 'relative', width: '100%' }}>
      {/* Danger overlay - creeps from bottom when critical */}
      <AnimatePresence>
        {tradeState === 'critical' && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            style={{
              position: 'absolute',
              inset: 0,
              borderRadius: theme.radii.xl,
              background: `linear-gradient(0deg, ${theme.colors.lose}15 0%, transparent 40%)`,
              pointerEvents: 'none',
              zIndex: 0,
            }}
          />
        )}
      </AnimatePresence>

      <div style={{ display: 'flex', gap: '24px', position: 'relative', zIndex: 1 }}>
        {/* LEFT: Main Display */}
        <motion.div
          animate={tradeState === 'critical' ? { x: [-1, 1, -1, 0] } : {}}
          transition={tradeState === 'critical' ? { duration: 0.15, repeat: Infinity } : {}}
          style={{
            flex: 1,
            background: theme.colors.surfaceCard,
            borderRadius: theme.radii.xl,
            border: `1px solid ${tradeState === 'critical' ? `${theme.colors.lose}50` : theme.colors.borderStrong}`,
            overflow: 'hidden',
          }}
        >
          {/* Header */}
          <div
            style={{
              padding: '20px 24px',
              display: 'flex',
              justifyContent: 'space-between',
              alignItems: 'center',
              borderBottom: `1px solid ${theme.colors.border}`,
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '10px',
                  padding: '8px 16px',
                  borderRadius: theme.radii.md,
                  background: 'rgba(255,255,255,0.04)',
                  border: `1px solid ${theme.colors.border}`,
                }}
              >
                <motion.div
                  animate={{ scale: [1, 1.2, 1] }}
                  transition={{ duration: 1.5, repeat: Infinity }}
                  style={{
                    width: '8px',
                    height: '8px',
                    borderRadius: '50%',
                    background: theme.colors.primary,
                  }}
                />
                <span style={{ fontSize: '12px', fontWeight: 700, letterSpacing: '0.1em', color: theme.colors.textSecondary }}>
                  🔒 POSITION LOCKED
                </span>
              </div>

              <div
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '6px',
                  padding: '6px 12px',
                  borderRadius: '100px',
                  background: `${theme.colors.lose}15`,
                  border: `1px solid ${theme.colors.lose}30`,
                }}
              >
                <motion.div
                  animate={{ opacity: [1, 0.3, 1] }}
                  transition={{ duration: 0.8, repeat: Infinity }}
                  style={{ width: '6px', height: '6px', borderRadius: '50%', background: theme.colors.lose }}
                />
                <span style={{ fontSize: '11px', fontWeight: 700, letterSpacing: '0.08em', color: theme.colors.lose }}>
                  LIVE
                </span>
              </div>
            </div>

            <OminousTimer seconds={elapsedTime} />
          </div>

          {/* Hero PnL */}
          <motion.div
            animate={tradeState === 'losing' ? { opacity: [1, 0.9, 1] } : {}}
            transition={{ duration: 0.5, repeat: Infinity }}
            style={{
              padding: '32px 24px',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              gap: '12px',
              background: `linear-gradient(180deg, ${color}08 0%, transparent 100%)`,
            }}
          >
            {/* State label */}
            <motion.div
              key={tradeState}
              initial={{ scale: 0.8, opacity: 0 }}
              animate={{ scale: 1, opacity: 1 }}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '10px',
                padding: '8px 20px',
                borderRadius: '100px',
                background: `${color}15`,
                border: `1px solid ${color}30`,
              }}
            >
              <motion.div
                animate={
                  tradeState === 'winning' 
                    ? { y: [0, -2, 0] } 
                    : tradeState === 'critical' 
                    ? { scale: [1, 1.3, 1], opacity: [1, 0.5, 1] }
                    : { scale: [1, 1.1, 1] }
                }
                transition={{ duration: tradeState === 'critical' ? 0.3 : 1, repeat: Infinity }}
                style={{
                  width: '10px',
                  height: '10px',
                  borderRadius: '50%',
                  background: color,
                  boxShadow: `0 0 12px ${color}`,
                }}
              />
              <span
                style={{
                  fontSize: '14px',
                  fontWeight: 800,
                  letterSpacing: '0.15em',
                  color,
                }}
              >
                {tradeState === 'winning' ? 'WINNING' : tradeState === 'critical' ? 'CRITICAL' : 'LOSING'}
              </span>
            </motion.div>

            {/* Big PnL number */}
            <motion.div
              animate={tradeState === 'critical' ? { scale: [1, 1.02, 1] } : {}}
              transition={{ duration: 0.2, repeat: Infinity }}
              style={{
                fontSize: '72px',
                fontWeight: 800,
                fontFamily: theme.fonts.mono,
                color: theme.colors.textPrimary,
                lineHeight: 1,
                textShadow: `0 0 60px ${color}40`,
                letterSpacing: '-0.02em',
              }}
            >
              <AnimatedPnL value={pnl} />
            </motion.div>

            {/* Direction arrow */}
            <motion.div
              animate={{ y: isWin ? [-2, -6, -2] : [2, 6, 2] }}
              transition={{ duration: isWin ? 2 : 0.8, repeat: Infinity }}
              style={{
                fontSize: '32px',
                color,
                filter: `drop-shadow(0 0 8px ${color})`,
              }}
            >
              {isWin ? '↑' : '↓'}
            </motion.div>
          </motion.div>

          {/* Chart */}
          <div style={{ padding: '0 24px 24px' }}>
            <svg
              width={chartWidth}
              height={chartHeight}
              style={{ display: 'block', width: '100%', height: 'auto' }}
            >
              <defs>
                <linearGradient id="dangerGradient" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stopColor={color} stopOpacity="0.2" />
                  <stop offset="100%" stopColor={color} stopOpacity="0" />
                </linearGradient>
                {/* Danger zone at bottom */}
                <linearGradient id="dangerZone" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stopColor="transparent" />
                  <stop offset="70%" stopColor="transparent" />
                  <stop offset="100%" stopColor={theme.colors.lose} stopOpacity="0.15" />
                </linearGradient>
              </defs>

              {/* Danger zone overlay */}
              <rect
                x={padding}
                y={padding}
                width={chartWidth - padding * 2}
                height={chartHeight - padding * 2}
                fill="url(#dangerZone)"
                rx="8"
              />

              {/* Entry line */}
              <line
                x1={padding}
                y1={chartHeight / 2}
                x2={chartWidth - padding}
                y2={chartHeight / 2}
                stroke="rgba(255,255,255,0.1)"
                strokeDasharray="4,4"
              />

              {/* Area fill */}
              {areaD && <path d={areaD} fill="url(#dangerGradient)" />}

              {/* Line */}
              {pathD && (
                <motion.path
                  d={pathD}
                  fill="none"
                  stroke={color}
                  strokeWidth="2.5"
                  strokeLinecap="round"
                  style={{ filter: `drop-shadow(0 0 6px ${color}60)` }}
                />
              )}

              {/* Current dot */}
              {points.length > 0 && (
                <>
                  <motion.circle
                    cx={points[points.length - 1].x}
                    cy={points[points.length - 1].y}
                    r="10"
                    fill={color}
                    opacity="0.2"
                    animate={{ r: [10, 16, 10] }}
                    transition={{ duration: 1.5, repeat: Infinity }}
                  />
                  <circle
                    cx={points[points.length - 1].x}
                    cy={points[points.length - 1].y}
                    r="5"
                    fill={color}
                    style={{ filter: `drop-shadow(0 0 8px ${color})` }}
                  />
                </>
              )}

              {/* Entry marker */}
              <g transform={`translate(${padding + 8}, ${chartHeight / 2})`}>
                <rect x="0" y="-10" width="48" height="20" rx="4" fill="rgba(0,0,0,0.6)" />
                <text x="24" y="4" fill="rgba(255,255,255,0.6)" fontSize="10" fontWeight="600" textAnchor="middle">
                  ENTRY
                </text>
              </g>
            </svg>
          </div>
        </motion.div>

        {/* RIGHT: Control Panel */}
        <div
          style={{
            width: '280px',
            display: 'flex',
            flexDirection: 'column',
            gap: '16px',
          }}
        >
          {/* Position status */}
          <div
            style={{
              padding: '20px',
              borderRadius: theme.radii.lg,
              background: theme.colors.surfaceCard,
              border: `1px solid ${theme.colors.border}`,
            }}
          >
            <div style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '0.1em', color: theme.colors.textMuted, marginBottom: '16px' }}>
              POSITION
            </div>
            <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Status</span>
                <span style={{ fontSize: '13px', fontWeight: 600, color: theme.colors.win }}>Active</span>
              </div>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Risk</span>
                <span style={{ fontSize: '13px', fontWeight: 600, color: theme.colors.textMuted }}>Unknown</span>
              </div>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Exposure</span>
                <ExposureIndicator level={exposure} />
              </div>
            </div>
          </div>

          {/* Stability indicator */}
          <div
            style={{
              padding: '20px',
              borderRadius: theme.radii.lg,
              background: theme.colors.surfaceCard,
              border: `1px solid ${theme.colors.border}`,
            }}
          >
            <StabilityBar stability={stability} />
          </div>

          {/* Account */}
          <div
            style={{
              padding: '20px',
              borderRadius: theme.radii.lg,
              background: theme.colors.surfaceCard,
              border: `1px solid ${theme.colors.border}`,
            }}
          >
            <div style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '0.1em', color: theme.colors.textMuted, marginBottom: '12px' }}>
              ACCOUNT
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Balance</span>
              <span style={{ fontSize: '15px', fontWeight: 700, fontFamily: theme.fonts.mono, color: theme.colors.textPrimary }}>
                ${formatCurrency(balance)}
              </span>
            </div>
          </div>

          {/* Actions */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
            {/* Dangerous actions - require hold */}
            <div style={{ display: 'flex', gap: '8px' }}>
              <motion.button
                onMouseDown={startHold}
                onMouseUp={endHold}
                onMouseLeave={endHold}
                style={{
                  flex: 1,
                  position: 'relative',
                  padding: '14px 12px',
                  borderRadius: theme.radii.md,
                  background: theme.colors.surfaceCard,
                  border: `1px solid ${theme.colors.warning}40`,
                  fontSize: '11px',
                  fontWeight: 700,
                  letterSpacing: '0.05em',
                  color: theme.colors.warning,
                  cursor: 'pointer',
                  overflow: 'hidden',
                }}
                whileHover={{ borderColor: `${theme.colors.warning}60` }}
              >
                {/* Hold progress */}
                <motion.div
                  style={{
                    position: 'absolute',
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: `${holdProgress * 100}%`,
                    background: `${theme.colors.warning}30`,
                  }}
                />
                <span style={{ position: 'relative' }}>
                  {holdingDouble ? 'HOLD...' : '2× DOWN'}
                </span>
              </motion.button>

              <motion.button
                style={{
                  flex: 1,
                  padding: '14px 12px',
                  borderRadius: theme.radii.md,
                  background: theme.colors.surfaceCard,
                  border: `1px solid ${theme.colors.textMuted}40`,
                  fontSize: '11px',
                  fontWeight: 700,
                  letterSpacing: '0.05em',
                  color: theme.colors.textSecondary,
                  cursor: 'pointer',
                }}
                whileHover={{ borderColor: `${theme.colors.textMuted}60`, color: theme.colors.textPrimary }}
              >
                SELL 50%
              </motion.button>
            </div>

            {/* Close - primary action */}
            <motion.button
              onClick={onClose}
              disabled={isClosing}
              whileHover={{ scale: 1.01, boxShadow: `0 8px 24px ${color}40` }}
              whileTap={{ scale: 0.99 }}
              style={{
                padding: '20px',
                borderRadius: theme.radii.lg,
                background: isWin 
                  ? `linear-gradient(135deg, #0D7A3E 0%, #065F2E 100%)`  // Darker, serious green
                  : `linear-gradient(135deg, ${theme.colors.lose} 0%, #B91C1C 100%)`,
                border: 'none',
                display: 'flex',
                flexDirection: 'column',
                alignItems: 'center',
                gap: '4px',
                cursor: isClosing ? 'not-allowed' : 'pointer',
                boxShadow: `0 4px 16px ${color}30`,
              }}
            >
              <span style={{ fontSize: '11px', fontWeight: 700, letterSpacing: '0.1em', color: 'rgba(255,255,255,0.7)' }}>
                CLOSE & LOCK RESULT
              </span>
              <span style={{ fontSize: '28px', fontWeight: 800, fontFamily: theme.fonts.mono, color: '#fff' }}>
                {isWin ? '+' : ''}${pnl.toFixed(2)}
              </span>
            </motion.button>

            {/* Keyboard hint */}
            <div style={{ display: 'flex', justifyContent: 'center', gap: '8px', alignItems: 'center', color: theme.colors.textMuted, fontSize: '12px' }}>
              <Keycap>ESC</Keycap>
              <span>Close Immediately</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
