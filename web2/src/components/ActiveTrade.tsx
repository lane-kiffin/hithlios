import { motion } from 'framer-motion';

interface ActiveTradeProps {
  pnl: number;
  pnlPercent: number;
  principal: number;
  balance: number;
  elapsedTime: number;
  onClose: () => void;
}

export function ActiveTrade({
  pnl,
  pnlPercent,
  principal,
  balance,
  elapsedTime,
  onClose,
}: ActiveTradeProps) {
  const isProfit = pnl >= 0;
  const color = isProfit ? '#33F280' : '#FF5959';
  
  // Format time
  const seconds = Math.floor(elapsedTime);
  const tenths = Math.floor((elapsedTime % 1) * 10);

  return (
    <div style={{
      display: 'flex',
      flexDirection: 'column',
      alignItems: 'center',
      gap: '40px',
    }}>
      {/* PnL Hero */}
      <div style={{ textAlign: 'center' }}>
        {/* Status Row */}
        <div style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          gap: '24px',
          marginBottom: '16px',
        }}>
          {/* Win/Lose */}
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <motion.div
              style={{
                width: '10px',
                height: '10px',
                borderRadius: '50%',
                background: color,
              }}
              animate={{
                boxShadow: [`0 0 10px ${color}`, `0 0 25px ${color}`, `0 0 10px ${color}`],
              }}
              transition={{ duration: 1.2, repeat: Infinity }}
            />
            <span style={{
              fontSize: '13px',
              fontWeight: 800,
              letterSpacing: '2px',
              color: color,
            }}>
              {isProfit ? 'WINNING' : 'LOSING'}
            </span>
          </div>

          {/* Timer */}
          <div style={{
            display: 'flex',
            alignItems: 'center',
            gap: '6px',
            padding: '6px 14px',
            background: 'rgba(255,255,255,0.05)',
            borderRadius: '100px',
          }}>
            <span style={{ fontSize: '12px', color: 'rgba(255,255,255,0.4)' }}>⏱</span>
            <span style={{
              fontSize: '14px',
              fontWeight: 700,
              fontFamily: 'monospace',
              color: 'rgba(255,255,255,0.6)',
            }}>
              {seconds}.{tenths}s
            </span>
          </div>
        </div>

        {/* Main PnL */}
        <motion.div
          style={{
            fontSize: '96px',
            fontWeight: 900,
            fontStyle: 'italic',
            color: '#fff',
            textShadow: `0 0 80px ${color}50`,
            lineHeight: 1,
          }}
          animate={{
            textShadow: [`0 0 60px ${color}30`, `0 0 100px ${color}50`, `0 0 60px ${color}30`],
          }}
          transition={{ duration: 2, repeat: Infinity }}
        >
          {isProfit ? '+' : '-'}${Math.abs(pnl).toFixed(2)}
        </motion.div>

        {/* Percentage */}
        <div style={{
          fontSize: '24px',
          fontWeight: 700,
          color: color,
          marginTop: '8px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          gap: '8px',
        }}>
          <span>{isProfit ? '↗' : '↘'}</span>
          <span>{isProfit ? '+' : ''}{pnlPercent.toFixed(1)}%</span>
        </div>
      </div>

      {/* Trade Stats Row */}
      <div style={{
        display: 'flex',
        gap: '48px',
        padding: '24px 48px',
        background: 'rgba(0,0,0,0.3)',
        borderRadius: '16px',
        border: '1px solid rgba(255,255,255,0.06)',
      }}>
        <div style={{ textAlign: 'center' }}>
          <div style={{
            fontSize: '11px',
            fontWeight: 700,
            letterSpacing: '2px',
            color: 'rgba(255,255,255,0.4)',
            marginBottom: '6px',
          }}>
            BALANCE
          </div>
          <div style={{
            fontSize: '22px',
            fontWeight: 800,
            color: '#fff',
          }}>
            ${balance.toFixed(2)}
          </div>
        </div>
        <div style={{ textAlign: 'center' }}>
          <div style={{
            fontSize: '11px',
            fontWeight: 700,
            letterSpacing: '2px',
            color: 'rgba(255,255,255,0.4)',
            marginBottom: '6px',
          }}>
            POSITION
          </div>
          <div style={{
            fontSize: '22px',
            fontWeight: 800,
            color: '#fff',
          }}>
            ${principal.toFixed(2)}
          </div>
        </div>
        <div style={{ textAlign: 'center' }}>
          <div style={{
            fontSize: '11px',
            fontWeight: 700,
            letterSpacing: '2px',
            color: 'rgba(255,255,255,0.4)',
            marginBottom: '6px',
          }}>
            RETURN
          </div>
          <div style={{
            fontSize: '22px',
            fontWeight: 800,
            color: color,
          }}>
            ${(principal + pnl).toFixed(2)}
          </div>
        </div>
      </div>

      {/* Action Buttons */}
      <div style={{
        display: 'flex',
        gap: '20px',
        alignItems: 'center',
      }}>
        {/* Double Down */}
        <motion.button
          style={{
            padding: '16px 32px',
            borderRadius: '12px',
            background: 'rgba(255,255,255,0.05)',
            border: '1px solid rgba(51, 242, 128, 0.3)',
            fontSize: '14px',
            fontWeight: 700,
            color: '#33F280',
            cursor: 'pointer',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
          }}
          whileHover={{ 
            background: 'rgba(51, 242, 128, 0.1)',
            borderColor: 'rgba(51, 242, 128, 0.5)',
          }}
          whileTap={{ scale: 0.97 }}
        >
          <span style={{ fontSize: '16px' }}>↑</span>
          DOUBLE DOWN
        </motion.button>

        {/* Close Button */}
        <motion.button
          onClick={onClose}
          style={{
            position: 'relative',
            width: '140px',
            height: '140px',
            padding: 0,
            background: 'transparent',
            border: 'none',
            cursor: 'pointer',
          }}
          whileHover={{ scale: 1.05 }}
          whileTap={{ scale: 0.95 }}
        >
          <img 
            src="/red-hit-button.png" 
            alt="CLOSE" 
            style={{
              width: '100%',
              height: '100%',
              objectFit: 'contain',
            }}
          />
        </motion.button>

        {/* Sell Half */}
        <motion.button
          style={{
            padding: '16px 32px',
            borderRadius: '12px',
            background: 'rgba(255,255,255,0.05)',
            border: '1px solid rgba(255, 89, 89, 0.3)',
            fontSize: '14px',
            fontWeight: 700,
            color: '#FF5959',
            cursor: 'pointer',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
          }}
          whileHover={{ 
            background: 'rgba(255, 89, 89, 0.1)',
            borderColor: 'rgba(255, 89, 89, 0.5)',
          }}
          whileTap={{ scale: 0.97 }}
        >
          <span style={{ fontSize: '16px' }}>↓</span>
          SELL 50%
        </motion.button>
      </div>
    </div>
  );
}

