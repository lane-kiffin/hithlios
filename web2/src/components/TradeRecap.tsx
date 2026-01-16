import { useState, useEffect } from 'react';
import { motion } from 'framer-motion';
import { theme, getPnlColor, formatPercent } from '../styles/theme';

interface TradeRecapProps {
  pnl: number;
  pnlPercent: number;
  asset: string;
  leverage: string;
  side: string;
  betAmount: number;
  duration: number;
  entryPrice: number;
  exitPrice: number;
  priceHistory: number[];
  onContinue: () => void;
}

export function TradeRecap({
  pnl,
  pnlPercent,
  asset,
  leverage,
  side,
  betAmount,
  duration,
  entryPrice,
  exitPrice,
  priceHistory,
  onContinue,
}: TradeRecapProps) {
  const isWin = pnl >= 0;
  const color = getPnlColor(pnl);
  const [showChart, setShowChart] = useState(false);
  const [showStats, setShowStats] = useState(false);
  const [showButton, setShowButton] = useState(false);

  // Staggered reveal
  useEffect(() => {
    const t1 = setTimeout(() => setShowChart(true), 300);
    const t2 = setTimeout(() => setShowStats(true), 800);
    const t3 = setTimeout(() => setShowButton(true), 1200);
    return () => {
      clearTimeout(t1);
      clearTimeout(t2);
      clearTimeout(t3);
    };
  }, []);

  const formatDuration = (seconds: number) => {
    const mins = Math.floor(seconds / 60);
    const secs = Math.floor(seconds % 60);
    return mins > 0 ? `${mins}m ${secs}s` : `${secs}s`;
  };

  // Generate chart path
  const chartWidth = 500;
  const chartHeight = 200;
  const padding = 30;
  
  const prices = priceHistory.length > 0 ? priceHistory : Array.from({ length: 30 }, (_, i) => 50 + Math.sin(i * 0.3) * 20 + (isWin ? i : -i) * 0.5);
  const minPrice = Math.min(...prices);
  const maxPrice = Math.max(...prices);
  const priceRange = maxPrice - minPrice || 1;

  const points = prices.map((price, i) => ({
    x: padding + (i / (prices.length - 1)) * (chartWidth - padding * 2),
    y: padding + (1 - (price - minPrice) / priceRange) * (chartHeight - padding * 2),
  }));

  const pathD = points.length > 1
    ? `M ${points[0].x} ${points[0].y} ` + points.slice(1).map(p => `L ${p.x} ${p.y}`).join(' ')
    : '';

  const areaD = pathD + ` L ${points[points.length - 1]?.x || padding} ${chartHeight - padding} L ${padding} ${chartHeight - padding} Z`;

  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      style={{
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        gap: '40px',
        padding: '40px',
      }}
    >
      {/* Header with result */}
      <motion.div
        initial={{ scale: 0.5, opacity: 0 }}
        animate={{ scale: 1, opacity: 1 }}
        transition={{ type: 'spring', damping: 15 }}
        style={{ textAlign: 'center' }}
      >
        <div style={{ fontSize: '14px', fontWeight: 600, letterSpacing: '3px', color: 'rgba(255,255,255,0.4)', marginBottom: '12px' }}>
          TRADE {isWin ? 'WON' : 'LOST'}
        </div>
        <motion.div
          style={{
            fontSize: '120px',
            fontWeight: 800,
            fontFamily: theme.fonts.mono,
            color: theme.colors.white,
            lineHeight: 1,
            textShadow: `0 0 100px ${color}60`,
          }}
          animate={{ textShadow: [`0 0 60px ${color}40`, `0 0 120px ${color}60`, `0 0 60px ${color}40`] }}
          transition={{ duration: 2, repeat: Infinity }}
        >
          {isWin ? '+' : '-'}${Math.abs(pnl).toFixed(2)}
        </motion.div>
        <div style={{ fontSize: '28px', fontWeight: 700, fontFamily: theme.fonts.mono, color, marginTop: '8px' }}>
          {isWin ? '↗' : '↘'} {formatPercent(pnlPercent)}
        </div>
      </motion.div>

      {/* Trade info pills */}
      <motion.div
        initial={{ y: 20, opacity: 0 }}
        animate={{ y: 0, opacity: 1 }}
        transition={{ delay: 0.2 }}
        style={{ display: 'flex', gap: '16px' }}
      >
        {[
          { label: 'ASSET', value: asset },
          { label: 'LEVERAGE', value: leverage },
          { label: 'SIDE', value: side },
        ].map((item, i) => (
          <div
            key={i}
            style={{
              padding: '12px 24px',
              borderRadius: '12px',
              background: 'linear-gradient(135deg, rgba(255,255,255,0.1) 0%, rgba(255,255,255,0.03) 100%)',
              backdropFilter: 'blur(20px)',
              border: '1px solid rgba(255,255,255,0.1)',
              textAlign: 'center',
            }}
          >
            <div style={{ fontSize: '10px', fontWeight: 600, letterSpacing: '1.5px', color: 'rgba(255,255,255,0.4)', marginBottom: '4px' }}>{item.label}</div>
            <div style={{ fontSize: '18px', fontWeight: 700, fontFamily: theme.fonts.mono, color: '#fff' }}>{item.value}</div>
          </div>
        ))}
      </motion.div>

      {/* Chart */}
      {showChart && (
        <motion.div
          initial={{ y: 30, opacity: 0 }}
          animate={{ y: 0, opacity: 1 }}
          style={{
            padding: '24px',
            borderRadius: '20px',
            background: 'linear-gradient(135deg, rgba(255,255,255,0.08) 0%, rgba(255,255,255,0.02) 100%)',
            backdropFilter: 'blur(20px)',
            border: '1px solid rgba(255,255,255,0.08)',
          }}
        >
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
            <span style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '2px', color: 'rgba(255,255,255,0.4)' }}>PRICE HISTORY</span>
            <span style={{ fontSize: '13px', fontFamily: theme.fonts.mono, color: 'rgba(255,255,255,0.5)' }}>{formatDuration(duration)}</span>
          </div>
          
          <svg width={chartWidth} height={chartHeight}>
            <defs>
              <linearGradient id="recapGradient" x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor={color} stopOpacity="0.4" />
                <stop offset="100%" stopColor={color} stopOpacity="0" />
              </linearGradient>
            </defs>

            {/* Entry line */}
            <line x1={padding} y1={points[0]?.y || 0} x2={chartWidth - padding} y2={points[0]?.y || 0} stroke="rgba(255,255,255,0.1)" strokeDasharray="4,4" />
            
            {/* Area */}
            <motion.path
              d={areaD}
              fill="url(#recapGradient)"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ duration: 1 }}
            />
            
            {/* Line */}
            <motion.path
              d={pathD}
              fill="none"
              stroke={color}
              strokeWidth="3"
              strokeLinecap="round"
              initial={{ pathLength: 0 }}
              animate={{ pathLength: 1 }}
              transition={{ duration: 1.5, ease: 'easeOut' }}
            />

            {/* Start point */}
            <circle cx={points[0]?.x} cy={points[0]?.y} r="6" fill="#fff" opacity="0.8" />
            
            {/* End point */}
            <motion.circle
              cx={points[points.length - 1]?.x}
              cy={points[points.length - 1]?.y}
              r="8"
              fill={color}
              initial={{ scale: 0 }}
              animate={{ scale: 1 }}
              transition={{ delay: 1.5 }}
              style={{ filter: `drop-shadow(0 0 10px ${color})` }}
            />
          </svg>

          {/* Entry/Exit labels */}
          <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: '12px', fontSize: '11px', fontFamily: theme.fonts.mono }}>
            <div>
              <span style={{ color: 'rgba(255,255,255,0.4)' }}>ENTRY </span>
              <span style={{ color: '#fff' }}>${entryPrice.toLocaleString()}</span>
            </div>
            <div>
              <span style={{ color: 'rgba(255,255,255,0.4)' }}>EXIT </span>
              <span style={{ color }}>${exitPrice.toLocaleString()}</span>
            </div>
          </div>
        </motion.div>
      )}

      {/* Stats grid */}
      {showStats && (
        <motion.div
          initial={{ y: 20, opacity: 0 }}
          animate={{ y: 0, opacity: 1 }}
          style={{ display: 'flex', gap: '24px' }}
        >
          {[
            { label: 'STAKE', value: `$${betAmount.toFixed(2)}` },
            { label: 'RETURN', value: `$${(betAmount + pnl).toFixed(2)}` },
            { label: 'DURATION', value: formatDuration(duration) },
            { label: 'ROI', value: formatPercent(pnlPercent) },
          ].map((stat, i) => (
            <div key={i} style={{ textAlign: 'center' }}>
              <div style={{ fontSize: '10px', fontWeight: 600, letterSpacing: '1.5px', color: 'rgba(255,255,255,0.35)', marginBottom: '6px' }}>{stat.label}</div>
              <div style={{ fontSize: '20px', fontWeight: 700, fontFamily: theme.fonts.mono, color: stat.label === 'ROI' ? color : '#fff' }}>{stat.value}</div>
            </div>
          ))}
        </motion.div>
      )}

      {/* Continue button */}
      {showButton && (
        <motion.button
          initial={{ y: 20, opacity: 0 }}
          animate={{ y: 0, opacity: 1 }}
          onClick={onContinue}
          style={{
            padding: '18px 60px',
            borderRadius: '16px',
            background: `linear-gradient(135deg, ${color} 0%, ${isWin ? '#00C853' : '#D32F2F'} 100%)`,
            border: 'none',
            fontSize: '16px',
            fontWeight: 700,
            letterSpacing: '2px',
            color: '#000',
            cursor: 'pointer',
            boxShadow: `0 8px 32px ${color}50`,
          }}
          whileHover={{ scale: 1.05, boxShadow: `0 12px 40px ${color}60` }}
          whileTap={{ scale: 0.98 }}
        >
          CONTINUE
        </motion.button>
      )}
    </motion.div>
  );
}

