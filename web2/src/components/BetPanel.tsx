import { motion } from 'framer-motion';

interface BetPanelProps {
  balance: number;
  betAmount: number;
  onBetChange: (amount: number) => void;
  onSpin: () => void;
  isSpinning: boolean;
}

export function BetPanel({
  balance,
  betAmount,
  onBetChange,
  onSpin,
  isSpinning,
}: BetPanelProps) {
  const minBet = 1;
  const maxBet = Math.floor(Math.max(minBet, balance));
  
  // Smart presets
  const presets = balance >= 100
    ? [10, 25, 50, 100]
    : balance >= 50
    ? [5, 10, 25, 50]
    : [1, 5, 10, 25];

  const canSpin = !isSpinning && balance >= betAmount && betAmount >= minBet;

  return (
    <div style={{
      display: 'flex',
      flexDirection: 'column',
      alignItems: 'center',
      gap: '32px',
    }}>
      {/* Bet Amount Row */}
      <div style={{
        display: 'flex',
        alignItems: 'center',
        gap: '40px',
      }}>
        {/* Minus Button */}
        <motion.button
          onClick={() => onBetChange(Math.max(minBet, betAmount - 10))}
          style={{
            width: '56px',
            height: '56px',
            borderRadius: '50%',
            background: 'rgba(255,255,255,0.06)',
            border: '1px solid rgba(255,255,255,0.1)',
            fontSize: '28px',
            color: 'rgba(255,255,255,0.6)',
            cursor: 'pointer',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
          whileHover={{ background: 'rgba(255,255,255,0.1)', color: '#fff' }}
          whileTap={{ scale: 0.95 }}
        >
          −
        </motion.button>

        {/* Amount Display */}
        <div style={{ textAlign: 'center', minWidth: '200px' }}>
          <div style={{
            fontSize: '11px',
            fontWeight: 700,
            letterSpacing: '3px',
            color: 'rgba(255,255,255,0.4)',
            marginBottom: '8px',
          }}>
            BET AMOUNT
          </div>
          <div style={{
            fontSize: '64px',
            fontWeight: 900,
            fontStyle: 'italic',
            color: '#fff',
            lineHeight: 1,
          }}>
            ${betAmount}
          </div>
        </div>

        {/* Plus Button */}
        <motion.button
          onClick={() => onBetChange(Math.min(maxBet, betAmount + 10))}
          style={{
            width: '56px',
            height: '56px',
            borderRadius: '50%',
            background: 'rgba(255,255,255,0.06)',
            border: '1px solid rgba(255,255,255,0.1)',
            fontSize: '28px',
            color: 'rgba(255,255,255,0.6)',
            cursor: 'pointer',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
          whileHover={{ background: 'rgba(255,255,255,0.1)', color: '#fff' }}
          whileTap={{ scale: 0.95 }}
        >
          +
        </motion.button>
      </div>

      {/* Preset Chips */}
      <div style={{ display: 'flex', gap: '12px' }}>
        {presets.map((amount) => (
          <motion.button
            key={amount}
            onClick={() => onBetChange(amount)}
            disabled={amount > balance}
            style={{
              padding: '12px 28px',
              borderRadius: '100px',
              background: betAmount === amount 
                ? 'rgba(255,255,255,0.15)'
                : 'rgba(255,255,255,0.04)',
              border: `1px solid ${betAmount === amount ? 'rgba(255,255,255,0.3)' : 'rgba(255,255,255,0.08)'}`,
              fontSize: '16px',
              fontWeight: 700,
              color: amount > balance ? 'rgba(255,255,255,0.2)' : '#fff',
              cursor: amount > balance ? 'not-allowed' : 'pointer',
              transition: 'all 0.15s',
            }}
            whileHover={amount <= balance ? { 
              background: 'rgba(255,255,255,0.12)',
              borderColor: 'rgba(255,255,255,0.2)',
            } : {}}
            whileTap={amount <= balance ? { scale: 0.97 } : {}}
          >
            ${amount}
          </motion.button>
        ))}
      </div>

      {/* HIT Button using actual asset */}
      <motion.button
        onClick={onSpin}
        disabled={!canSpin}
        style={{
          position: 'relative',
          width: '180px',
          height: '180px',
          padding: 0,
          background: 'transparent',
          border: 'none',
          cursor: canSpin ? 'pointer' : 'not-allowed',
          opacity: canSpin ? 1 : 0.5,
        }}
        whileHover={canSpin ? { scale: 1.05 } : {}}
        whileTap={canSpin ? { scale: 0.95 } : {}}
      >
        <img 
          src="/green-hit-button.png" 
          alt="HIT" 
          style={{
            width: '100%',
            height: '100%',
            objectFit: 'contain',
            filter: isSpinning ? 'brightness(0.7)' : undefined,
          }}
        />
        {/* Spinning overlay */}
        {isSpinning && (
          <div style={{
            position: 'absolute',
            inset: 0,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}>
            <motion.div
              animate={{ rotate: 360 }}
              transition={{ duration: 1, repeat: Infinity, ease: 'linear' }}
              style={{
                width: '40px',
                height: '40px',
                border: '3px solid rgba(255,255,255,0.2)',
                borderTopColor: '#fff',
                borderRadius: '50%',
              }}
            />
          </div>
        )}
      </motion.button>
    </div>
  );
}

