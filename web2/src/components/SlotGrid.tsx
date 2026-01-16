import { useState, useEffect, useRef, useMemo } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { theme } from '../styles/theme';

interface SlotGridProps {
  isSpinning: boolean;
  isLocked: boolean;
  isRevealing: boolean;
  revealedSlots: number[]; // indices of revealed slots (0, 1, 2 for asset, leverage, side)
  lockedAsset?: string;
  lockedLeverage?: string;
  lockedSide?: string;
}

// Generate random connected path for lightning
function generateLightningPath(start: { x: number; y: number }, end: { x: number; y: number }, segments = 8): string {
  const points: { x: number; y: number }[] = [start];
  const dx = (end.x - start.x) / segments;
  const dy = (end.y - start.y) / segments;
  
  for (let i = 1; i < segments; i++) {
    const offset = (Math.random() - 0.5) * 30;
    points.push({
      x: start.x + dx * i + offset,
      y: start.y + dy * i + offset * 0.5,
    });
  }
  points.push(end);
  
  return points.map((p, i) => `${i === 0 ? 'M' : 'L'} ${p.x} ${p.y}`).join(' ');
}

export function SlotGrid({
  isSpinning,
  isLocked,
  isRevealing,
  revealedSlots,
  lockedAsset,
  lockedLeverage,
  lockedSide,
}: SlotGridProps) {
  const gridSize = 6;
  const cellSize = 80;
  const gap = 8;
  const totalSize = gridSize * cellSize + (gridSize - 1) * gap;

  // Pick 3 random connected cells for the "winning" line
  const [winningCells] = useState<number[]>(() => {
    // Pick 3 cells that form a rough diagonal or line
    const row = Math.floor(Math.random() * 4) + 1;
    const col = Math.floor(Math.random() * 4) + 1;
    return [
      row * gridSize + col,
      row * gridSize + col + 1,
      row * gridSize + col + 2,
    ];
  });

  // Get cell center position
  const getCellCenter = (index: number) => {
    const row = Math.floor(index / gridSize);
    const col = index % gridSize;
    return {
      x: col * (cellSize + gap) + cellSize / 2,
      y: row * (cellSize + gap) + cellSize / 2,
    };
  };

  // Lightning paths between winning cells
  const [lightningPaths, setLightningPaths] = useState<string[]>([]);
  
  useEffect(() => {
    if (!isLocked) {
      setLightningPaths([]);
      return;
    }
    
    // Generate lightning paths
    const updateLightning = () => {
      const paths: string[] = [];
      for (let i = 0; i < winningCells.length - 1; i++) {
        const start = getCellCenter(winningCells[i]);
        const end = getCellCenter(winningCells[i + 1]);
        paths.push(generateLightningPath(start, end));
      }
      setLightningPaths(paths);
    };
    
    updateLightning();
    const interval = setInterval(updateLightning, 100); // Animate lightning
    return () => clearInterval(interval);
  }, [isLocked, winningCells]);

  // Get what to display in a cell
  const getCellContent = (index: number) => {
    const winningIndex = winningCells.indexOf(index);
    
    if (winningIndex !== -1 && revealedSlots.includes(winningIndex)) {
      // This is a winning cell that's been revealed
      if (winningIndex === 0) return lockedAsset || 'BTC';
      if (winningIndex === 1) return lockedLeverage || '20x';
      if (winningIndex === 2) return lockedSide || 'LONG';
    }
    
    return 'HIT';
  };

  const getCellLabel = (index: number) => {
    const winningIndex = winningCells.indexOf(index);
    if (winningIndex !== -1 && revealedSlots.includes(winningIndex)) {
      if (winningIndex === 0) return 'ASSET';
      if (winningIndex === 1) return 'LEVERAGE';
      if (winningIndex === 2) return 'SIDE';
    }
    return null;
  };

  return (
    <div style={{ position: 'relative' }}>
      {/* Grid container */}
      <div
        style={{
          display: 'grid',
          gridTemplateColumns: `repeat(${gridSize}, ${cellSize}px)`,
          gap: `${gap}px`,
          padding: '20px',
          borderRadius: '24px',
          background: 'linear-gradient(135deg, rgba(0,0,0,0.3) 0%, rgba(0,0,0,0.15) 100%)',
          backdropFilter: 'blur(20px)',
          border: '1px solid rgba(255,255,255,0.08)',
        }}
      >
        {Array.from({ length: gridSize * gridSize }).map((_, index) => {
          const isWinning = winningCells.includes(index);
          const winningIndex = winningCells.indexOf(index);
          const isRevealed = isRevealing && winningIndex !== -1 && revealedSlots.includes(winningIndex);
          const content = getCellContent(index);
          const label = getCellLabel(index);

          return (
            <SlotCell
              key={index}
              content={content}
              label={label}
              isSpinning={isSpinning}
              isWinning={isWinning && isLocked}
              isRevealed={isRevealed}
              delay={index * 0.02}
            />
          );
        })}
      </div>

      {/* Lightning overlay */}
      {isLocked && !isRevealing && (
        <svg
          style={{
            position: 'absolute',
            top: 20,
            left: 20,
            width: totalSize,
            height: totalSize,
            pointerEvents: 'none',
            zIndex: 10,
          }}
        >
          <defs>
            <filter id="glow" x="-50%" y="-50%" width="200%" height="200%">
              <feGaussianBlur stdDeviation="4" result="coloredBlur" />
              <feMerge>
                <feMergeNode in="coloredBlur" />
                <feMergeNode in="SourceGraphic" />
              </feMerge>
            </filter>
          </defs>
          {lightningPaths.map((path, i) => (
            <g key={i}>
              {/* Outer glow */}
              <path
                d={path}
                fill="none"
                stroke={theme.colors.win}
                strokeWidth="8"
                strokeLinecap="round"
                opacity="0.3"
                filter="url(#glow)"
              />
              {/* Main bolt */}
              <path
                d={path}
                fill="none"
                stroke="#fff"
                strokeWidth="3"
                strokeLinecap="round"
                filter="url(#glow)"
              />
              {/* Inner bright line */}
              <path
                d={path}
                fill="none"
                stroke={theme.colors.win}
                strokeWidth="1.5"
                strokeLinecap="round"
              />
            </g>
          ))}

          {/* Glowing dots at winning cells */}
          {winningCells.map((cellIndex, i) => {
            const pos = getCellCenter(cellIndex);
            return (
              <g key={`dot-${i}`}>
                <circle cx={pos.x} cy={pos.y} r="20" fill={theme.colors.win} opacity="0.2" filter="url(#glow)" />
                <circle cx={pos.x} cy={pos.y} r="8" fill="#fff" filter="url(#glow)" />
              </g>
            );
          })}
        </svg>
      )}
    </div>
  );
}

interface SlotCellProps {
  content: string;
  label: string | null;
  isSpinning: boolean;
  isWinning: boolean;
  isRevealed: boolean;
  delay: number;
}

function SlotCell({ content, label, isSpinning, isWinning, isRevealed, delay }: SlotCellProps) {
  const [displayContent, setDisplayContent] = useState(content);
  const spinRef = useRef<number>();

  useEffect(() => {
    if (isSpinning) {
      let frame = 0;
      const spin = () => {
        frame++;
        // Just show HIT cycling through with slight variations
        setDisplayContent('HIT');
        spinRef.current = requestAnimationFrame(spin);
      };
      spinRef.current = requestAnimationFrame(spin);
      return () => {
        if (spinRef.current) cancelAnimationFrame(spinRef.current);
      };
    } else {
      setDisplayContent(content);
    }
  }, [isSpinning, content]);

  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.8 }}
      animate={{ 
        opacity: 1, 
        scale: 1,
        borderColor: isWinning ? theme.colors.win : 'rgba(255,255,255,0.1)',
        boxShadow: isWinning 
          ? `0 0 30px ${theme.colors.win}40, inset 0 1px 0 rgba(255,255,255,0.15)` 
          : 'inset 0 1px 0 rgba(255,255,255,0.1)',
      }}
      transition={{ duration: 0.3, delay }}
      style={{
        width: '80px',
        height: '80px',
        borderRadius: '12px',
        background: isRevealed 
          ? 'linear-gradient(135deg, rgba(255,255,255,0.2) 0%, rgba(255,255,255,0.08) 100%)'
          : 'linear-gradient(135deg, rgba(255,255,255,0.08) 0%, rgba(255,255,255,0.02) 100%)',
        backdropFilter: 'blur(20px)',
        border: '1px solid rgba(255,255,255,0.1)',
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        justifyContent: 'center',
        gap: '4px',
        position: 'relative',
        overflow: 'hidden',
      }}
    >
      {/* Label for revealed cells */}
      <AnimatePresence>
        {label && (
          <motion.div
            initial={{ opacity: 0, y: -10 }}
            animate={{ opacity: 1, y: 0 }}
            style={{
              position: 'absolute',
              top: '6px',
              fontSize: '8px',
              fontWeight: 600,
              letterSpacing: '1px',
              color: 'rgba(255,255,255,0.5)',
            }}
          >
            {label}
          </motion.div>
        )}
      </AnimatePresence>

      {/* Main content */}
      <motion.div
        animate={isSpinning ? { y: [0, -20, 0] } : {}}
        transition={isSpinning ? { duration: 0.15, repeat: Infinity } : {}}
        style={{
          fontSize: isRevealed ? '18px' : '16px',
          fontWeight: 800,
          fontFamily: theme.fonts.mono,
          color: isWinning ? '#fff' : 'rgba(255,255,255,0.6)',
          textShadow: isWinning ? `0 0 20px ${theme.colors.win}` : 'none',
        }}
      >
        {displayContent}
      </motion.div>

      {/* Shine effect for winning cells */}
      {isWinning && !isRevealed && (
        <motion.div
          style={{
            position: 'absolute',
            top: 0,
            left: '-100%',
            width: '50%',
            height: '100%',
            background: 'linear-gradient(90deg, transparent, rgba(255,255,255,0.3), transparent)',
          }}
          animate={{ left: ['−100%', '200%'] }}
          transition={{ duration: 1.5, repeat: Infinity, repeatDelay: 0.5 }}
        />
      )}
    </motion.div>
  );
}

