import { useState, useEffect, useRef } from 'react';
import { theme } from '../styles/theme';

interface PriceChartProps {
  isWinning: boolean;
  elapsedTime: number;
  pnlPercent: number;
}

// Generate smooth bezier curve path from points using Catmull-Rom splines
function generateSmoothPath(points: { x: number; y: number }[]): string {
  if (points.length < 2) return '';
  
  let path = `M ${points[0].x} ${points[0].y}`;
  
  for (let i = 0; i < points.length - 1; i++) {
    const p0 = points[Math.max(0, i - 1)];
    const p1 = points[i];
    const p2 = points[i + 1];
    const p3 = points[Math.min(points.length - 1, i + 2)];
    
    // Catmull-Rom to Bezier conversion with tension
    const tension = 0.3;
    const cp1x = p1.x + (p2.x - p0.x) * tension;
    const cp1y = p1.y + (p2.y - p0.y) * tension;
    const cp2x = p2.x - (p3.x - p1.x) * tension;
    const cp2y = p2.y - (p3.y - p1.y) * tension;
    
    path += ` C ${cp1x} ${cp1y}, ${cp2x} ${cp2y}, ${p2.x} ${p2.y}`;
  }
  
  return path;
}

export function PriceChart({ isWinning, pnlPercent }: PriceChartProps) {
  const color = isWinning ? theme.colors.win : theme.colors.lose;
  const [prices, setPrices] = useState<number[]>([50]);
  const targetPriceRef = useRef(50);
  const currentPriceRef = useRef(50);
  const animationRef = useRef<number>();

  useEffect(() => {
    const updatePrice = () => {
      // Set target based on PnL with some noise
      const baseTarget = 50 + (pnlPercent / 100) * 35;
      const noise = (Math.random() - 0.5) * 2;
      targetPriceRef.current = Math.max(10, Math.min(90, baseTarget + noise));
      
      // Smooth interpolation towards target (lerp)
      const lerp = 0.06;
      currentPriceRef.current += (targetPriceRef.current - currentPriceRef.current) * lerp;
      
      setPrices(prev => {
        const newPrices = [...prev, currentPriceRef.current];
        return newPrices.slice(-80);
      });
      
      animationRef.current = requestAnimationFrame(updatePrice);
    };
    
    animationRef.current = requestAnimationFrame(updatePrice);
    return () => {
      if (animationRef.current) cancelAnimationFrame(animationRef.current);
    };
  }, [pnlPercent]);

  // Chart dimensions
  const width = 360;
  const height = 180;
  const padding = 24;
  const chartWidth = width - padding * 2;
  const chartHeight = height - padding * 2;

  const points = prices.map((price, i) => {
    const x = padding + (i / (prices.length - 1 || 1)) * chartWidth;
    const y = padding + (1 - price / 100) * chartHeight;
    return { x, y };
  });

  const smoothPath = generateSmoothPath(points);

  // Area fill path
  const areaPath = points.length > 1
    ? `${smoothPath} L ${points[points.length - 1]?.x || padding} ${height - padding} L ${padding} ${height - padding} Z`
    : '';

  // Entry line position (where trade started)
  const entryY = padding + chartHeight * 0.5;

  return (
    <div style={{ position: 'relative' }}>
      <svg width={width} height={height} style={{ display: 'block' }}>
        <defs>
          <linearGradient id={`chartGradient-${isWinning ? 'win' : 'lose'}`} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor={color} stopOpacity="0.25" />
            <stop offset="100%" stopColor={color} stopOpacity="0" />
          </linearGradient>
          <filter id="lineGlow" x="-20%" y="-20%" width="140%" height="140%">
            <feGaussianBlur stdDeviation="3" result="blur" />
            <feMerge>
              <feMergeNode in="blur" />
              <feMergeNode in="SourceGraphic" />
            </feMerge>
          </filter>
        </defs>

        {/* Entry line */}
        <line x1={padding} y1={entryY} x2={width - padding} y2={entryY} stroke="rgba(255,255,255,0.12)" strokeWidth="1" strokeDasharray="4,4" />

        {/* Area fill */}
        {points.length > 1 && (
          <path d={areaPath} fill={`url(#chartGradient-${isWinning ? 'win' : 'lose'})`} />
        )}

        {/* Smooth line */}
        {points.length > 1 && (
          <path 
            d={smoothPath} 
            fill="none" 
            stroke={color} 
            strokeWidth="2" 
            strokeLinecap="round" 
            strokeLinejoin="round" 
            filter="url(#lineGlow)"
          />
        )}

        {/* Current point with glow */}
        {points.length > 0 && (
          <>
            <circle cx={points[points.length - 1].x} cy={points[points.length - 1].y} r="10" fill={color} opacity="0.15" />
            <circle cx={points[points.length - 1].x} cy={points[points.length - 1].y} r="5" fill={color} style={{ filter: `drop-shadow(0 0 6px ${color})` }} />
            <circle cx={points[points.length - 1].x} cy={points[points.length - 1].y} r="2.5" fill="#fff" />
          </>
        )}
      </svg>

      {/* Entry label */}
      <div
        style={{
          position: 'absolute',
          left: padding + 4,
          top: entryY - 10,
          transform: 'translateY(-50%)',
          display: 'flex',
          alignItems: 'center',
          gap: '4px',
          padding: '3px 8px',
          borderRadius: '4px',
          background: 'rgba(0,0,0,0.6)',
          fontSize: '10px',
          fontWeight: 600,
          color: 'rgba(255,255,255,0.7)',
        }}
      >
        <span style={{ width: '4px', height: '4px', borderRadius: '50%', background: '#fff' }} />
        ENTRY
      </div>
    </div>
  );
}
