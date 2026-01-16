import { motion } from 'framer-motion';
import { theme, getPnlColor, formatPercent } from '../styles/theme';
import { PriceChart } from './PriceChart';

interface PnLDisplayProps {
  pnl: number;
  pnlPercent: number;
  principal: number;
  elapsedTime: number;
}

export function PnLDisplay({ pnl, pnlPercent, elapsedTime }: PnLDisplayProps) {
  const isProfit = pnl >= 0;
  const color = getPnlColor(pnl);

  const minutes = Math.floor(elapsedTime / 60);
  const seconds = Math.floor(elapsedTime % 60);
  const tenths = Math.floor((elapsedTime % 1) * 10);
  const timeString = minutes > 0 ? `${minutes}:${seconds.toString().padStart(2, '0')}.${tenths}` : `${seconds}.${tenths}s`;

  return (
    <div style={{ display: 'flex', gap: '32px', alignItems: 'stretch' }}>
      {/* Left: Chart */}
      <div
        style={{
          padding: '24px',
          borderRadius: '24px',
          background: 'linear-gradient(135deg, rgba(255,255,255,0.1) 0%, rgba(255,255,255,0.03) 100%)',
          backdropFilter: 'blur(40px)',
          border: '1px solid rgba(255,255,255,0.1)',
          boxShadow: '0 8px 32px rgba(0,0,0,0.2)',
          display: 'flex',
          flexDirection: 'column',
          gap: '16px',
          minWidth: '400px',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
          <span style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '2px', color: 'rgba(255,255,255,0.4)' }}>PRICE</span>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color }}>
            <span style={{ fontSize: '16px' }}>{isProfit ? '↗' : '↘'}</span>
            <span style={{ fontSize: '14px', fontWeight: 700, fontFamily: theme.fonts.mono }}>{formatPercent(pnlPercent)}</span>
          </div>
        </div>
        <PriceChart isWinning={isProfit} elapsedTime={elapsedTime} pnlPercent={pnlPercent} />
      </div>

      {/* Right: PnL display */}
      <div
        style={{
          padding: '32px 48px',
          borderRadius: '24px',
          background: 'linear-gradient(135deg, rgba(255,255,255,0.12) 0%, rgba(255,255,255,0.04) 100%)',
          backdropFilter: 'blur(40px)',
          border: `1px solid ${color}20`,
          boxShadow: `0 8px 32px rgba(0,0,0,0.2), 0 0 60px ${color}10`,
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: '20px',
          minWidth: '320px',
          position: 'relative',
        }}
      >
        {/* Glass highlight */}
        <div style={{ position: 'absolute', top: 0, left: '20%', right: '20%', height: '1px', background: 'linear-gradient(90deg, transparent, rgba(255,255,255,0.25), transparent)' }} />

        {/* Status row */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <motion.div
              style={{ width: '8px', height: '8px', borderRadius: '50%', background: color, boxShadow: `0 0 16px ${color}` }}
              animate={{ scale: [1, 1.3, 1] }}
              transition={{ duration: 1, repeat: Infinity }}
            />
            <span style={{ fontSize: '12px', fontWeight: 700, letterSpacing: '1.5px', color }}>{isProfit ? 'WINNING' : 'LOSING'}</span>
          </div>
          
          <div style={{ display: 'flex', alignItems: 'center', gap: '5px', padding: '5px 10px', borderRadius: '100px', background: 'rgba(255, 59, 48, 0.1)', border: '1px solid rgba(255, 59, 48, 0.2)' }}>
            <motion.div style={{ width: '5px', height: '5px', borderRadius: '50%', background: '#FF3B30' }} animate={{ opacity: [1, 0.4, 1] }} transition={{ duration: 1, repeat: Infinity }} />
            <span style={{ fontSize: '10px', fontWeight: 700, letterSpacing: '1px', color: '#FF3B30' }}>LIVE</span>
          </div>
        </div>

        {/* Timer */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <span style={{ fontSize: '13px', opacity: 0.4 }}>⏱</span>
          <span style={{ fontSize: '16px', fontWeight: 600, fontFamily: theme.fonts.mono, color: 'rgba(255,255,255,0.5)' }}>{timeString}</span>
        </div>

        {/* Main PnL */}
        <motion.div
          style={{
            fontSize: '72px',
            fontWeight: 800,
            fontFamily: theme.fonts.mono,
            color: theme.colors.white,
            lineHeight: 1,
            textShadow: `0 0 60px ${color}40, 0 4px 8px rgba(0,0,0,0.3)`,
          }}
          animate={{ textShadow: [`0 0 40px ${color}25, 0 4px 8px rgba(0,0,0,0.3)`, `0 0 80px ${color}45, 0 4px 8px rgba(0,0,0,0.3)`, `0 0 40px ${color}25, 0 4px 8px rgba(0,0,0,0.3)`] }}
          transition={{ duration: 2, repeat: Infinity }}
        >
          {isProfit ? '+' : '-'}${Math.abs(pnl).toFixed(2)}
        </motion.div>

        {/* Percentage */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color }}>
          <span style={{ fontSize: '20px' }}>{isProfit ? '↗' : '↘'}</span>
          <span style={{ fontSize: '22px', fontWeight: 700, fontFamily: theme.fonts.mono }}>{formatPercent(pnlPercent)}</span>
        </div>
      </div>
    </div>
  );
}
