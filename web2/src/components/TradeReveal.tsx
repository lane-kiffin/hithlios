import { useState, useEffect, useRef } from 'react';
import { motion, AnimatePresence, useSpring, useTransform } from 'framer-motion';
// eslint-disable-next-line @typescript-eslint/no-unused-vars
import type { SpringOptions } from 'framer-motion';
import { theme, getPnlColor, formatPercent } from '../styles/theme';

interface TradeRevealProps {
  revealPhase: 'none' | 'slots' | 'data';
  revealedSlots: number[];
  asset: string;
  leverage: string;
  side: string;
  pnl: number;
  pnlPercent: number;
  betAmount: number;
  duration: number;
  priceHistory: number[];
  onContinue: () => void;
}

// Smooth counting number
function CountingNumber({ value, duration = 1.5 }: { value: number; duration?: number }) {
  const spring = useSpring(0, { 
    damping: 30, 
    stiffness: 100,
    mass: 1,
  });
  
  const display = useTransform(spring, (v) => {
    const abs = Math.abs(v);
    const sign = v >= 0 ? '+' : '-';
    return `${sign}$${abs.toFixed(2)}`;
  });

  useEffect(() => {
    spring.set(value);
  }, [value, spring]);

  return <motion.span>{display}</motion.span>;
}

// Symbol sets for each slot type
const ASSET_SYMBOLS = ['BTC', 'ETH', 'SOL', 'DOGE', 'XRP', 'ADA'];
const LEVERAGE_SYMBOLS = ['500×', '600×', '700×', '800×', '900×', '1000×'];
const SIDE_SYMBOLS = ['LONG', 'SHORT'];

// Physics-based reveal slot with deceleration and bounce (matching iOS)
function RevealSlot({ 
  title, 
  value, 
  isRevealed, 
  accentColor,
  symbols,
}: { 
  title: string; 
  value: string; 
  isRevealed: boolean; 
  accentColor: string;
  symbols: string[];
}) {
  const [isSpinning, setIsSpinning] = useState(true);
  const [showValue, setShowValue] = useState(false);
  const [currentSymbol, setCurrentSymbol] = useState(0);
  const frameRef = useRef<number>();
  
  // Spring for bounce effect
  const bounceY = useSpring(0, { damping: 12, stiffness: 400 });
  const bounceScale = useSpring(1, { damping: 15, stiffness: 300 });
  const bounceYTransform = useTransform(bounceY, v => v);
  const bounceScaleTransform = useTransform(bounceScale, v => v);

  // Spinning animation before reveal
  useEffect(() => {
    if (!isRevealed && isSpinning) {
      let lastTime = 0;
      const interval = 50; // Fast spin
      
      const animate = (time: number) => {
        if (time - lastTime >= interval) {
          setCurrentSymbol(prev => (prev + 1) % symbols.length);
          lastTime = time;
        }
        frameRef.current = requestAnimationFrame(animate);
      };
      
      frameRef.current = requestAnimationFrame(animate);
      return () => {
        if (frameRef.current) cancelAnimationFrame(frameRef.current);
      };
    }
  }, [isRevealed, isSpinning, symbols.length]);

  // Handle reveal with deceleration
  useEffect(() => {
    if (isRevealed && isSpinning) {
      // Deceleration phase
      let velocity = 20;
      let elapsed = 0;
      
      const decelerate = () => {
        velocity *= 0.82; // Friction
        elapsed += 16;
        
        if (elapsed % 60 < 20) {
          setCurrentSymbol(prev => (prev + 1) % symbols.length);
        }
        
        if (velocity < 1) {
          setIsSpinning(false);
          
          // Elastic bounce - overshoot down, bounce up, settle
          bounceY.set(-10);
          bounceScale.set(1.1);
          
          setTimeout(() => {
            bounceY.set(5);
            bounceScale.set(0.95);
          }, 100);
          
          setTimeout(() => {
            bounceY.set(-2);
            bounceScale.set(1.02);
          }, 200);
          
          setTimeout(() => {
            bounceY.set(0);
            bounceScale.set(1);
            setShowValue(true);
          }, 280);
          
          return;
        }
        
        frameRef.current = requestAnimationFrame(decelerate);
      };
      
      frameRef.current = requestAnimationFrame(decelerate);
      return () => {
        if (frameRef.current) cancelAnimationFrame(frameRef.current);
      };
    }
  }, [isRevealed, isSpinning, symbols.length, bounceY, bounceScale]);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '14px' }}>
      <motion.span
        animate={{ 
          opacity: showValue ? 1 : 0.5,
          color: showValue ? accentColor : 'rgba(255,255,255,0.5)',
        }}
        transition={{ duration: 0.3 }}
        style={{
          fontSize: '10px',
          fontWeight: 700,
          letterSpacing: '3px',
        }}
      >
        {title}
      </motion.span>
      
      <motion.div
        style={{
          width: '160px',
          height: '110px',
          borderRadius: '20px',
          background: showValue 
            ? 'linear-gradient(135deg, rgba(255,255,255,0.18) 0%, rgba(255,255,255,0.06) 100%)'
            : 'linear-gradient(135deg, rgba(255,255,255,0.1) 0%, rgba(255,255,255,0.03) 100%)',
          backdropFilter: 'blur(40px)',
          border: showValue ? `2px solid ${accentColor}50` : '1px solid rgba(255,255,255,0.12)',
          boxShadow: showValue 
            ? `0 8px 32px rgba(0,0,0,0.3), 0 0 60px ${accentColor}20, inset 0 1px 0 rgba(255,255,255,0.2)`
            : '0 8px 32px rgba(0,0,0,0.2), inset 0 1px 0 rgba(255,255,255,0.1)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          position: 'relative',
          overflow: 'hidden',
          y: bounceYTransform,
          scale: bounceScaleTransform,
        }}
      >
        {/* Top highlight */}
        <div style={{
          position: 'absolute',
          top: 0,
          left: '10%',
          right: '10%',
          height: '1px',
          background: 'linear-gradient(90deg, transparent, rgba(255,255,255,0.4), transparent)',
        }} />

        {/* Spinning blur overlay */}
        {isSpinning && (
          <div style={{
            position: 'absolute',
            inset: 0,
            background: 'linear-gradient(180deg, rgba(0,0,0,0.2) 0%, transparent 25%, transparent 75%, rgba(0,0,0,0.2) 100%)',
            pointerEvents: 'none',
          }} />
        )}

        <AnimatePresence mode="wait">
          {isSpinning ? (
            <motion.div
              key={currentSymbol}
              initial={{ y: -30, opacity: 0 }}
              animate={{ y: 0, opacity: 1 }}
              exit={{ y: 30, opacity: 0 }}
              transition={{ duration: 0.04, ease: 'linear' }}
              style={{
                fontSize: '26px',
                fontWeight: 800,
                color: theme.colors.white,
                fontFamily: theme.fonts.mono,
              }}
            >
              {symbols[currentSymbol]}
            </motion.div>
          ) : showValue ? (
            <motion.div
              key="value"
              initial={{ scale: 1.3, opacity: 0 }}
              animate={{ scale: 1, opacity: 1 }}
              transition={{ type: 'spring', damping: 15, stiffness: 300 }}
              style={{
                fontSize: '34px',
                fontWeight: 800,
                color: theme.colors.white,
                textShadow: `0 0 40px ${accentColor}, 0 4px 8px rgba(0,0,0,0.3)`,
                fontFamily: theme.fonts.mono,
              }}
            >
              {value}
            </motion.div>
          ) : (
            <motion.img
              key="logo"
              src="/hitone-logo-white.png"
              alt="HIT ONE"
              style={{ width: '70%', height: 'auto', objectFit: 'contain', opacity: 0.7 }}
            />
          )}
        </AnimatePresence>

        {/* Reveal flash effect */}
        <AnimatePresence>
          {showValue && (
            <motion.div
              initial={{ opacity: 0.8, scale: 0.5 }}
              animate={{ opacity: 0, scale: 2 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.6, ease: 'easeOut' }}
              style={{
                position: 'absolute',
                inset: -20,
                borderRadius: '50%',
                background: `radial-gradient(circle, ${accentColor}60 0%, transparent 70%)`,
                pointerEvents: 'none',
              }}
            />
          )}
        </AnimatePresence>
      </motion.div>
    </div>
  );
}

export function TradeReveal({
  revealPhase,
  revealedSlots,
  asset,
  leverage,
  side,
  pnl,
  pnlPercent,
  betAmount,
  duration,
  priceHistory,
  onContinue,
}: TradeRevealProps) {
  const isWin = pnl >= 0;
  const color = getPnlColor(pnl);
  
  // Staggered reveal states for data section
  const [dataVisible, setDataVisible] = useState({
    status: false,
    pnl: false,
    percent: false,
    chart: false,
    stats: false,
    button: false,
  });

  // Smooth data reveal sequence
  useEffect(() => {
    if (revealPhase === 'data') {
      const timers = [
        setTimeout(() => setDataVisible(v => ({ ...v, status: true })), 100),
        setTimeout(() => setDataVisible(v => ({ ...v, pnl: true })), 300),
        setTimeout(() => setDataVisible(v => ({ ...v, percent: true })), 500),
        setTimeout(() => setDataVisible(v => ({ ...v, chart: true })), 700),
        setTimeout(() => setDataVisible(v => ({ ...v, stats: true })), 1100),
        setTimeout(() => setDataVisible(v => ({ ...v, button: true })), 1500),
      ];
      return () => timers.forEach(clearTimeout);
    } else {
      setDataVisible({
        status: false,
        pnl: false,
        percent: false,
        chart: false,
        stats: false,
        button: false,
      });
    }
  }, [revealPhase]);

  const formatDuration = (seconds: number) => {
    const mins = Math.floor(seconds / 60);
    const secs = Math.floor(seconds % 10);
    return mins > 0 ? `${mins}m ${secs}s` : `${secs}s`;
  };

  // Generate smooth chart path
  const generateSmoothPath = (pts: { x: number; y: number }[]): string => {
    if (pts.length < 2) return '';
    let path = `M ${pts[0].x} ${pts[0].y}`;
    for (let i = 0; i < pts.length - 1; i++) {
      const p0 = pts[Math.max(0, i - 1)];
      const p1 = pts[i];
      const p2 = pts[i + 1];
      const p3 = pts[Math.min(pts.length - 1, i + 2)];
      const tension = 0.3;
      const cp1x = p1.x + (p2.x - p0.x) * tension;
      const cp1y = p1.y + (p2.y - p0.y) * tension;
      const cp2x = p2.x - (p3.x - p1.x) * tension;
      const cp2y = p2.y - (p3.y - p1.y) * tension;
      path += ` C ${cp1x} ${cp1y}, ${cp2x} ${cp2y}, ${p2.x} ${p2.y}`;
    }
    return path;
  };

  // Chart setup
  const chartWidth = 500;
  const chartHeight = 160;
  const padding = 25;

  const prices = priceHistory.length > 0 
    ? priceHistory 
    : Array.from({ length: 30 }, (_, i) => 50 + Math.sin(i * 0.3) * 15 + (isWin ? i * 0.8 : -i * 0.8));
  
  const minPrice = Math.min(...prices);
  const maxPrice = Math.max(...prices);
  const priceRange = maxPrice - minPrice || 1;

  const points = prices.map((price, i) => ({
    x: padding + (i / (prices.length - 1)) * (chartWidth - padding * 2),
    y: padding + (1 - (price - minPrice) / priceRange) * (chartHeight - padding * 2),
  }));

  const smoothPath = generateSmoothPath(points);
  const areaPath = points.length > 1
    ? `${smoothPath} L ${points[points.length - 1]?.x || padding} ${chartHeight - padding} L ${padding} ${chartHeight - padding} Z`
    : '';

  return (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: '40px' }}>
      {/* Progressive slot reveals */}
      <div style={{ display: 'flex', gap: '20px' }}>
        <RevealSlot 
          title="ASSET" 
          value={asset} 
          isRevealed={revealedSlots.includes(0)} 
          accentColor={theme.colors.slotAsset}
          symbols={ASSET_SYMBOLS}
        />
        <RevealSlot 
          title="LEVERAGE" 
          value={leverage} 
          isRevealed={revealedSlots.includes(1)} 
          accentColor={theme.colors.slotLeverage}
          symbols={LEVERAGE_SYMBOLS}
        />
        <RevealSlot 
          title="SIDE" 
          value={side} 
          isRevealed={revealedSlots.includes(2)} 
          accentColor={theme.colors.slotSide}
          symbols={SIDE_SYMBOLS}
        />
      </div>

      {/* Data section - only shows after slots phase */}
      <AnimatePresence>
        {revealPhase === 'data' && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.3 }}
            style={{ 
              display: 'flex', 
              flexDirection: 'column', 
              alignItems: 'center', 
              gap: '28px',
            }}
          >
            {/* Win/Loss status */}
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={dataVisible.status ? { opacity: 1, y: 0 } : {}}
              transition={{ type: 'spring', damping: 20, stiffness: 200 }}
              style={{ 
                display: 'flex', 
                alignItems: 'center', 
                gap: '12px',
              }}
            >
              <motion.div
                animate={dataVisible.status ? { scale: [0, 1.3, 1] } : {}}
                transition={{ duration: 0.5, ease: [0.34, 1.56, 0.64, 1] }}
                style={{
                  width: '14px',
                  height: '14px',
                  borderRadius: '50%',
                  background: color,
                  boxShadow: `0 0 20px ${color}`,
                }}
              />
              <span style={{ 
                fontSize: '14px', 
                fontWeight: 700, 
                letterSpacing: '3px', 
                color: 'rgba(255,255,255,0.5)',
              }}>
                TRADE {isWin ? 'WON' : 'LOST'}
              </span>
            </motion.div>

            {/* Big PnL number */}
            <motion.div
              initial={{ opacity: 0, scale: 0.5, y: 30 }}
              animate={dataVisible.pnl ? { opacity: 1, scale: 1, y: 0 } : {}}
              transition={{ 
                type: 'spring', 
                damping: 12, 
                stiffness: 150,
              }}
              style={{
                fontSize: '80px',
                fontWeight: 800,
                fontFamily: theme.fonts.mono,
                color: theme.colors.white,
                textShadow: `0 0 60px ${color}40`,
                lineHeight: 1,
              }}
            >
              <CountingNumber value={pnl} />
            </motion.div>

            {/* Percentage */}
            <motion.div
              initial={{ opacity: 0, y: 15 }}
              animate={dataVisible.percent ? { opacity: 1, y: 0 } : {}}
              transition={{ type: 'spring', damping: 20, stiffness: 200 }}
              style={{ 
                display: 'flex', 
                alignItems: 'center', 
                gap: '8px',
                color,
              }}
            >
              <motion.span
                animate={dataVisible.percent ? { x: [10, 0], opacity: [0, 1] } : {}}
                transition={{ duration: 0.4 }}
                style={{ fontSize: '28px' }}
              >
                {isWin ? '↗' : '↘'}
              </motion.span>
              <span style={{ 
                fontSize: '28px', 
                fontWeight: 700, 
                fontFamily: theme.fonts.mono,
              }}>
                {formatPercent(pnlPercent)}
              </span>
            </motion.div>

            {/* Chart */}
            <motion.div
              initial={{ opacity: 0, scale: 0.95, y: 20 }}
              animate={dataVisible.chart ? { opacity: 1, scale: 1, y: 0 } : {}}
              transition={{ type: 'spring', damping: 20, stiffness: 150 }}
              style={{
                padding: '16px 20px',
                borderRadius: '16px',
                background: 'linear-gradient(135deg, rgba(255,255,255,0.06) 0%, rgba(255,255,255,0.02) 100%)',
                backdropFilter: 'blur(20px)',
                border: '1px solid rgba(255,255,255,0.06)',
              }}
            >
              <svg width={chartWidth} height={chartHeight} style={{ display: 'block' }}>
                <defs>
                  <linearGradient id="recapGradient" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="0%" stopColor={color} stopOpacity="0.3" />
                    <stop offset="100%" stopColor={color} stopOpacity="0" />
                  </linearGradient>
                </defs>

                {/* Entry line */}
                <line 
                  x1={padding} 
                  y1={points[0]?.y || 0} 
                  x2={chartWidth - padding} 
                  y2={points[0]?.y || 0} 
                  stroke="rgba(255,255,255,0.1)" 
                  strokeDasharray="4,4" 
                />

                {/* Area fill */}
                <motion.path
                  d={areaPath}
                  fill="url(#recapGradient)"
                  initial={{ opacity: 0 }}
                  animate={{ opacity: 1 }}
                  transition={{ duration: 0.8, delay: 0.3 }}
                />

                {/* Price line */}
                <motion.path
                  d={smoothPath}
                  fill="none"
                  stroke={color}
                  strokeWidth="3"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  initial={{ pathLength: 0 }}
                  animate={{ pathLength: 1 }}
                  transition={{ duration: 1.2, ease: [0.4, 0, 0.2, 1] }}
                  style={{ filter: `drop-shadow(0 0 8px ${color}60)` }}
                />

                {/* End dot */}
                <motion.circle
                  cx={points[points.length - 1]?.x}
                  cy={points[points.length - 1]?.y}
                  r="6"
                  fill={color}
                  initial={{ scale: 0 }}
                  animate={{ scale: 1 }}
                  transition={{ delay: 1.2, type: 'spring', damping: 10 }}
                  style={{ filter: `drop-shadow(0 0 10px ${color})` }}
                />
              </svg>
            </motion.div>

            {/* Stats row */}
            <motion.div
              initial={{ opacity: 0 }}
              animate={dataVisible.stats ? { opacity: 1 } : {}}
              transition={{ duration: 0.4 }}
              style={{ display: 'flex', gap: '40px' }}
            >
              {[
                { label: 'STAKE', value: `$${betAmount.toFixed(2)}` },
                { label: 'RETURN', value: `$${(betAmount + pnl).toFixed(2)}`, color: pnl >= 0 ? theme.colors.win : theme.colors.lose },
                { label: 'DURATION', value: formatDuration(duration) },
                { label: 'ROI', value: formatPercent(pnlPercent), color },
              ].map((stat, i) => (
                <motion.div
                  key={stat.label}
                  initial={{ opacity: 0, y: 15 }}
                  animate={dataVisible.stats ? { opacity: 1, y: 0 } : {}}
                  transition={{ 
                    delay: i * 0.08,
                    type: 'spring',
                    damping: 20,
                    stiffness: 200,
                  }}
                  style={{ textAlign: 'center' }}
                >
                  <div style={{ 
                    fontSize: '10px', 
                    fontWeight: 600, 
                    letterSpacing: '1.5px', 
                    color: 'rgba(255,255,255,0.35)', 
                    marginBottom: '6px',
                  }}>
                    {stat.label}
                  </div>
                  <div style={{ 
                    fontSize: '18px', 
                    fontWeight: 700, 
                    fontFamily: theme.fonts.mono, 
                    color: stat.color || '#fff',
                  }}>
                    {stat.value}
                  </div>
                </motion.div>
              ))}
            </motion.div>

            {/* Continue button */}
            <motion.button
              initial={{ opacity: 0, y: 20, scale: 0.9 }}
              animate={dataVisible.button ? { opacity: 1, y: 0, scale: 1 } : {}}
              transition={{ type: 'spring', damping: 15, stiffness: 200 }}
              onClick={onContinue}
              style={{
                padding: '18px 60px',
                borderRadius: '16px',
                background: `linear-gradient(135deg, ${color} 0%, ${isWin ? '#00C853' : '#D32F2F'} 100%)`,
                border: 'none',
                fontSize: '15px',
                fontWeight: 700,
                letterSpacing: '2px',
                color: '#000',
                cursor: 'pointer',
                boxShadow: `0 8px 32px ${color}40`,
              }}
              whileHover={{ scale: 1.05, boxShadow: `0 12px 40px ${color}50` }}
              whileTap={{ scale: 0.97 }}
            >
              CONTINUE
            </motion.button>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
