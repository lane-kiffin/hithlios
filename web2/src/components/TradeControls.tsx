import { motion } from 'framer-motion';
import { theme, getPnlColor } from '../styles/theme';

interface TradeControlsProps {
  pnl: number;
  principal: number;
  balance: number;
  realizedPnl: number;
  onDoubleDown: () => void;
  onSellHalf: () => void;
  onClose: () => void;
  isClosing: boolean;
}

export function TradeControls({
  pnl,
  principal,
  balance,
  onDoubleDown,
  onSellHalf,
  onClose,
  isClosing,
}: TradeControlsProps) {
  const pnlColor = getPnlColor(pnl);
  const canDoubleDown = balance >= principal;

  return (
    <div
      style={{
        display: 'flex',
        flexDirection: 'column',
        gap: '16px',
        padding: '24px',
        borderRadius: '20px',
        background: 'linear-gradient(135deg, rgba(255,255,255,0.1) 0%, rgba(255,255,255,0.03) 100%)',
        backdropFilter: 'blur(40px)',
        border: '1px solid rgba(255,255,255,0.12)',
        boxShadow: '0 8px 32px rgba(0,0,0,0.2), inset 0 1px 0 rgba(255,255,255,0.1)',
        width: '260px',
      }}
    >
      {/* Stats */}
      <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <span style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '1.5px', color: 'rgba(255,255,255,0.4)' }}>BALANCE</span>
          <span style={{ fontSize: '16px', fontWeight: 700, fontFamily: theme.fonts.mono, color: 'rgba(255,255,255,0.9)' }}>${balance.toFixed(2)}</span>
        </div>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <span style={{ fontSize: '11px', fontWeight: 600, letterSpacing: '1.5px', color: 'rgba(255,255,255,0.4)' }}>POSITION</span>
          <span style={{ fontSize: '16px', fontWeight: 700, fontFamily: theme.fonts.mono, color: 'rgba(255,255,255,0.9)' }}>${principal.toFixed(2)}</span>
        </div>
      </div>

      <div style={{ height: '1px', background: 'rgba(255,255,255,0.1)', margin: '4px 0' }} />

      {/* Action buttons - stacked for sidebar */}
      <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
        <motion.button
          onClick={onDoubleDown}
          disabled={!canDoubleDown}
          style={{
            padding: '14px',
            borderRadius: '12px',
            background: 'linear-gradient(135deg, rgba(0, 230, 118, 0.12) 0%, rgba(0, 230, 118, 0.04) 100%)',
            border: `1px solid ${theme.colors.win}30`,
            fontSize: '12px',
            fontWeight: 700,
            letterSpacing: '1px',
            color: canDoubleDown ? theme.colors.win : 'rgba(255,255,255,0.2)',
            cursor: canDoubleDown ? 'pointer' : 'not-allowed',
            opacity: canDoubleDown ? 1 : 0.4,
          }}
          whileHover={canDoubleDown ? { background: 'linear-gradient(135deg, rgba(0, 230, 118, 0.2) 0%, rgba(0, 230, 118, 0.08) 100%)' } : {}}
          whileTap={canDoubleDown ? { scale: 0.98 } : {}}
        >
          DOUBLE DOWN
        </motion.button>

        <motion.button
          onClick={onSellHalf}
          style={{
            padding: '14px',
            borderRadius: '12px',
            background: 'linear-gradient(135deg, rgba(255, 82, 82, 0.12) 0%, rgba(255, 82, 82, 0.04) 100%)',
            border: `1px solid ${theme.colors.lose}30`,
            fontSize: '12px',
            fontWeight: 700,
            letterSpacing: '1px',
            color: theme.colors.lose,
            cursor: 'pointer',
          }}
          whileHover={{ background: 'linear-gradient(135deg, rgba(255, 82, 82, 0.2) 0%, rgba(255, 82, 82, 0.08) 100%)' }}
          whileTap={{ scale: 0.98 }}
        >
          SELL 50%
        </motion.button>
      </div>

      {/* Big close button */}
      <motion.button
        onClick={onClose}
        disabled={isClosing}
        style={{
          padding: '18px',
          borderRadius: '14px',
          background: `linear-gradient(135deg, ${pnlColor} 0%, ${pnl >= 0 ? '#00C853' : '#D32F2F'} 100%)`,
          border: 'none',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          gap: '4px',
          cursor: isClosing ? 'not-allowed' : 'pointer',
          boxShadow: `0 8px 24px ${pnlColor}40`,
        }}
        whileHover={!isClosing ? { scale: 1.02, boxShadow: `0 12px 32px ${pnlColor}50` } : {}}
        whileTap={!isClosing ? { scale: 0.98 } : {}}
      >
        <span style={{ fontSize: '12px', fontWeight: 600, color: '#000', opacity: 0.7 }}>CLOSE FOR</span>
        <span style={{ fontSize: '24px', fontWeight: 800, fontFamily: theme.fonts.mono, color: '#000' }}>
          {pnl >= 0 ? '+' : ''}${pnl.toFixed(2)}
        </span>
      </motion.button>

      {/* Keyboard hint */}
      <div style={{ fontSize: '11px', color: 'rgba(255,255,255,0.3)', textAlign: 'center' }}>
        Press <span style={{ padding: '2px 6px', borderRadius: '4px', background: 'rgba(255,255,255,0.08)', fontFamily: theme.fonts.mono, fontSize: '10px' }}>Esc</span> to close
      </div>
    </div>
  );
}
