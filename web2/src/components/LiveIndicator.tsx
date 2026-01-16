import { motion } from 'framer-motion';

export function LiveIndicator() {
  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: '10px',
        padding: '10px 18px',
        borderRadius: '100px',
        background: 'rgba(255, 59, 48, 0.15)',
        border: '1px solid rgba(255, 59, 48, 0.3)',
      }}
    >
      {/* Pulsing dot */}
      <div style={{ position: 'relative', width: '10px', height: '10px' }}>
        <div
          style={{
            position: 'absolute',
            inset: 0,
            borderRadius: '50%',
            background: '#FF3B30',
          }}
        />
        <motion.div
          style={{
            position: 'absolute',
            inset: 0,
            borderRadius: '50%',
            background: '#FF3B30',
          }}
          animate={{
            scale: [1, 2.5],
            opacity: [0.8, 0],
          }}
          transition={{
            duration: 1.5,
            repeat: Infinity,
            ease: 'easeOut',
          }}
        />
      </div>

      <span
        style={{
          fontSize: '12px',
          fontWeight: 700,
          letterSpacing: '2px',
          color: '#FF3B30',
        }}
      >
        LIVE
      </span>
    </div>
  );
}
