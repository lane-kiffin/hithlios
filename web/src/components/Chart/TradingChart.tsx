// Trading chart component - matches iOS SimpleChartView
// Combined PNL + Chart card with smooth area chart

import { useEffect, useRef, useCallback, useState } from 'react';
import styled from 'styled-components';
import { motion, AnimatePresence } from 'framer-motion';
import { theme, getPnlColor, formatCurrency, formatPercent } from '../../styles/theme';
import { useGameStore } from '../../stores/gameStore';
import type { ChartMarker } from '../../types';

interface TradingChartProps {
  pnl: number;
  betAmount: number;
  tradeStartTime: Date;
  balance?: number;
  positionSize?: number;
  realizedPNL?: number;
  markers?: ChartMarker[];
  onTickUpdate?: (count: number) => void;
  fullscreen?: boolean;
}

export function TradingChart({
  pnl,
  betAmount,
  tradeStartTime,
  balance = 0,
  positionSize = 0,
  realizedPNL = 0,
  markers = [],
  onTickUpdate,
  fullscreen = false,
}: TradingChartProps) {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const containerRef = useRef<HTMLDivElement>(null);
  const tickHistoryRef = useRef<Array<{ t: number; v: number }>>([]);
  const canvasSizeRef = useRef<{ width: number; height: number }>({ width: 0, height: 0 });
  const pnlRef = useRef(pnl);
  const rafRef = useRef<number | null>(null);
  const tickRafRef = useRef<number | null>(null);
  const fullscreenRef = useRef(fullscreen);

  // iOS-style micro motion refs (see `debut/TradingChart.swift` `updateTick()`)
  const pnlNoisePhaseRef = useRef(Math.random() * Math.PI * 2);
  const pnlNoiseVelocityRef = useRef(0);
  const lastRealPnlRef = useRef(pnl);
  const lastNormRef = useRef(0);
  const microNoiseRef = useRef(0);
  const microVelRef = useRef(0);
  const tickCountRef = useRef(0);
  const displayNoiseRef = useRef(0); // micro-noise for displayed PNL number
  
  const [elapsedTime, setElapsedTime] = useState(0);
  const [displayedPNL, setDisplayedPNL] = useState(pnl);
  const [displayNoise, setDisplayNoise] = useState(0); // noise component for PNL display
  const [isCanvasReady, setIsCanvasReady] = useState(false);
  const [glowIntensity, setGlowIntensity] = useState(0.5);
  
  const pendingOverlayText = useGameStore((state) => state.pendingOverlayText);
  const pendingOverlayType = useGameStore((state) => state.pendingOverlayType);
  const clearOverlay = useGameStore((state) => state.clearOverlay);
  void markers; // reserved for future marker rendering (keeps prop stable)
  
  // Combine base PNL + micro-noise for continuous movement
  const liveDisplayPNL = displayedPNL + displayNoise;
  const isProfitable = liveDisplayPNL >= 0;
  const accentColor = getPnlColor(liveDisplayPNL);
  const pnlPercent = betAmount > 0 ? (liveDisplayPNL / betAmount) * 100 : 0;

  // Format elapsed time
  const formattedTime = useCallback(() => {
    const minutes = Math.floor(elapsedTime / 60);
    const seconds = Math.floor(elapsedTime % 60);
    const tenths = Math.floor((elapsedTime % 1) * 10);
    
    if (minutes > 0) {
      return `${minutes}:${seconds.toString().padStart(2, '0')}.${tenths}`;
    }
    return `${seconds}.${tenths}s`;
  }, [elapsedTime]);

  // Keep refs in sync with prop changes
  useEffect(() => {
    pnlRef.current = pnl;
  }, [pnl]);

  useEffect(() => {
    fullscreenRef.current = fullscreen;
  }, [fullscreen]);

  // Setup canvas size on mount
  useEffect(() => {
    const setupCanvas = () => {
      const canvas = canvasRef.current;
      const container = containerRef.current;
      if (!canvas || !container) return;
      
      const dpr = window.devicePixelRatio || 1;
      const rect = container.getBoundingClientRect();
      
      if (rect.width > 0 && rect.height > 0) {
        canvas.width = rect.width * dpr;
        canvas.height = rect.height * dpr;
        canvasSizeRef.current = { width: rect.width, height: rect.height };
        
        const ctx = canvas.getContext('2d');
        if (ctx) {
          ctx.scale(dpr, dpr);
        }
        setIsCanvasReady(true);
      }
    };
    
    setupCanvas();
    
    const resizeObserver = new ResizeObserver(() => {
      setupCanvas();
    });
    
    if (containerRef.current) {
      resizeObserver.observe(containerRef.current);
    }
    
    return () => {
      resizeObserver.disconnect();
    };
  }, []);

  const drawChart = useCallback(() => {
    const canvas = canvasRef.current;
    if (!canvas || !isCanvasReady) return;
    
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    
    const { width, height } = canvasSizeRef.current;
    if (width === 0 || height === 0) return;
    
    // In fullscreen mode, chart draws in the lower portion to avoid the center PNL
    const isFullscreen = fullscreenRef.current;
    const padding = isFullscreen 
      ? { left: 50, right: 50, top: height * 0.52, bottom: height * 0.18 }
      : { left: 10, right: 10, top: 18, bottom: 18 };
    const chartWidth = width - padding.left - padding.right;
    const chartHeight = height - padding.top - padding.bottom;
    const centerY = padding.top + chartHeight / 2;
    
    // Clear
    ctx.clearRect(0, 0, width, height);
    
    // SAMPLES: time-windowed interpolation (faster, iOS-like pacing)
    const now = performance.now();
    const windowMs = 7_000; // snappier than 12s; closer to iOS perceived speed
    const startT = now - windowMs;
    const samples = tickHistoryRef.current;
    if (samples.length < 2) return;

    // Build uniformly-sampled series across the window
    const pointCount = Math.max(140, Math.floor(chartWidth / 5)); // slightly denser for smoothness
    const series: number[] = new Array(pointCount);
    let si = 0;

    const valueAt = (t: number): number => {
      // advance pointer while next sample is still before t
      while (si < samples.length - 2 && samples[si + 1].t < t) si++;
      const a = samples[si];
      const b = samples[Math.min(si + 1, samples.length - 1)];
      if (!a || !b) return 0;
      if (b.t === a.t) return b.v;
      const u = Math.min(1, Math.max(0, (t - a.t) / (b.t - a.t)));
      return a.v + (b.v - a.v) * u;
    };

    for (let i = 0; i < pointCount; i++) {
      const t = startT + (i / (pointCount - 1)) * windowMs;
      series[i] = valueAt(t);
    }

    // iOS-style fixed amplitude: values are already normalized ~[-1, 1]
    const scaleFactor = chartHeight * 0.4;
    const getX = (i: number) => padding.left + (i / (pointCount - 1)) * chartWidth;
    const getY = (v: number) => centerY - v * scaleFactor;
    
    // 1. Draw Professional Grid
    ctx.beginPath();
    ctx.strokeStyle = 'rgba(255, 255, 255, 0.035)';
    ctx.lineWidth = 1;
    
    // Horizontal lines
    for (let i = 0; i <= 4; i++) {
      const y = padding.top + (chartHeight * i) / 4;
      ctx.moveTo(padding.left, y);
      ctx.lineTo(width - padding.right, y);
    }
    
    // Vertical lines
    const vSteps = 10;
    for (let i = 0; i <= vSteps; i++) {
      const x = padding.left + (chartWidth * i) / vSteps;
      ctx.moveTo(x, padding.top);
      ctx.lineTo(x, height - padding.bottom);
    }
    ctx.stroke();
    
    // 2. Entry Reference Line
    ctx.beginPath();
    ctx.strokeStyle = 'rgba(255, 255, 255, 0.15)';
    ctx.setLineDash([8, 8]);
    ctx.lineWidth = 1.5;
    ctx.moveTo(padding.left, centerY);
    ctx.lineTo(width - padding.right, centerY);
    ctx.stroke();
    ctx.setLineDash([]);
    
    // Entry label
    ctx.fillStyle = 'rgba(255, 255, 255, 0.25)';
    ctx.font = `900 10px ${theme.fonts.primary}`;
    ctx.fillText('ENTRY', padding.left + 6, centerY - 8);

    const lastX = getX(pointCount - 1);
    const lastY = getY(series[pointCount - 1]);
    
    // 3. Draw Area Fill
    const fillGradient = ctx.createLinearGradient(0, padding.top, 0, height - padding.bottom);
    fillGradient.addColorStop(0, `${accentColor}2B`); // ~17%
    fillGradient.addColorStop(0.55, `${accentColor}08`); // ~3%
    fillGradient.addColorStop(1, 'transparent');
    
    ctx.beginPath();
    ctx.moveTo(getX(0), centerY);
    
    // Catmull-Rom -> Bezier (smooth + stable)
    const tension = 0.5;
    const pt = (i: number) => ({
      x: getX(i),
      y: getY(series[Math.min(Math.max(i, 0), pointCount - 1)]),
    });

    // Start
    const p0 = pt(0);
    ctx.lineTo(p0.x, p0.y);

    for (let i = 0; i < pointCount - 1; i++) {
      const pPrev = pt(i - 1);
      const p1 = pt(i);
      const p2 = pt(i + 1);
      const pNext = pt(i + 2);

      const cp1x = p1.x + ((p2.x - pPrev.x) / 6) * tension;
      const cp1y = p1.y + ((p2.y - pPrev.y) / 6) * tension;
      const cp2x = p2.x - ((pNext.x - p1.x) / 6) * tension;
      const cp2y = p2.y - ((pNext.y - p1.y) / 6) * tension;

      ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, p2.x, p2.y);
    }

    ctx.lineTo(lastX, lastY);
    ctx.lineTo(lastX, centerY);
    ctx.closePath();
    ctx.fillStyle = fillGradient;
    ctx.fill();
    
    // 4. Draw Glow Line
    ctx.beginPath();
    ctx.moveTo(p0.x, p0.y);
    for (let i = 0; i < pointCount - 1; i++) {
      const pPrev = pt(i - 1);
      const p1 = pt(i);
      const p2 = pt(i + 1);
      const pNext = pt(i + 2);

      const cp1x = p1.x + ((p2.x - pPrev.x) / 6) * tension;
      const cp1y = p1.y + ((p2.y - pPrev.y) / 6) * tension;
      const cp2x = p2.x - ((pNext.x - p1.x) / 6) * tension;
      const cp2y = p2.y - ((pNext.y - p1.y) / 6) * tension;

      ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, p2.x, p2.y);
    }

    // Line design - bold and glowing in fullscreen mode with ENERGY TRAIL
    const lineWidth = isFullscreen ? 4 : 3;
    
    // Draw multiple glow layers for a stronger effect in fullscreen
    if (isFullscreen) {
      // Outer energy glow (widest, most transparent)
      ctx.shadowBlur = 60;
      ctx.shadowColor = accentColor;
      ctx.strokeStyle = `${accentColor}20`;
      ctx.lineWidth = 20;
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.stroke();
      
      // Middle energy layer
      ctx.shadowBlur = 40;
      ctx.strokeStyle = `${accentColor}40`;
      ctx.lineWidth = 12;
      ctx.stroke();
      
      // Inner energy layer
      ctx.shadowBlur = 25;
      ctx.strokeStyle = `${accentColor}70`;
      ctx.lineWidth = 7;
      ctx.stroke();
    }
    
    // Main line (crisp)
    ctx.shadowBlur = isFullscreen ? 20 : 18;
    ctx.shadowColor = accentColor;
    ctx.strokeStyle = accentColor;
    ctx.lineWidth = lineWidth;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.stroke();
    ctx.shadowBlur = 0;
    
    // 5. Active Pulse with energy rings (larger in fullscreen mode)
    const time = Date.now();
    const basePulseRadius = isFullscreen ? 16 : 6.5;
    const pulseAmplitude = isFullscreen ? 8 : 3.2;
    const pulseRadius = basePulseRadius + Math.sin(time / 220) * pulseAmplitude;
    
    // Multiple expanding rings for energy effect
    if (isFullscreen) {
      for (let i = 3; i >= 0; i--) {
        const ringRadius = pulseRadius + i * 8 + Math.sin(time / 300 + i) * 3;
        const ringOpacity = (4 - i) / 20;
        ctx.beginPath();
        ctx.arc(lastX, lastY, ringRadius, 0, Math.PI * 2);
        ctx.strokeStyle = `${accentColor}${Math.round(ringOpacity * 255).toString(16).padStart(2, '0')}`;
        ctx.lineWidth = 2;
        ctx.stroke();
      }
    }
    
    // Outer pulse glow
    ctx.beginPath();
    ctx.arc(lastX, lastY, pulseRadius, 0, Math.PI * 2);
    ctx.fillStyle = `${accentColor}20`;
    ctx.fill();
    
    // Inner pulse glow
    ctx.beginPath();
    ctx.arc(lastX, lastY, pulseRadius * 0.6, 0, Math.PI * 2);
    ctx.fillStyle = `${accentColor}35`;
    ctx.fill();
    
    // Core dot with white ring
    const dotRadius = isFullscreen ? 9 : 4.5;
    ctx.beginPath();
    ctx.arc(lastX, lastY, dotRadius, 0, Math.PI * 2);
    ctx.fillStyle = accentColor;
    ctx.shadowBlur = 15;
    ctx.shadowColor = accentColor;
    ctx.fill();
    ctx.shadowBlur = 0;
    
    ctx.beginPath();
    ctx.arc(lastX, lastY, dotRadius, 0, Math.PI * 2);
    ctx.strokeStyle = 'rgba(255,255,255,0.95)';
    ctx.lineWidth = isFullscreen ? 3 : 2;
    ctx.stroke();

    // NOTE: markers can be rendered here later using time->x mapping if desired

    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [accentColor, isCanvasReady, isProfitable]);

  // Smooth displayed PNL: fast but stable
  useEffect(() => {
    const animate = () => {
      setDisplayedPNL((prev) => {
        const target = pnlRef.current;
        const diff = target - prev;
        if (Math.abs(diff) < 0.0005) return target;
        return prev + diff * 0.12;
      });
      rafRef.current = requestAnimationFrame(animate);
    };
    rafRef.current = requestAnimationFrame(animate);
    return () => {
      if (rafRef.current) cancelAnimationFrame(rafRef.current);
    };
  }, []);

  // iOS-like tick update: micro fluctuation + faster response (runs on RAF, ~60fps)
  useEffect(() => {
    const clamp = (v: number, min: number, max: number) => Math.max(min, Math.min(max, v));
    const tickLoop = () => {
      const now = performance.now();

      // elapsed time (keep UX in sync with iOS)
      const newElapsed = (Date.now() - tradeStartTime.getTime()) / 1000;
      // update state ~10fps to avoid excessive re-renders
      if ((tickCountRef.current % 6) === 0) setElapsedTime(newElapsed);

      // Detect meaningful change (iOS uses this to "feel alive" between backend updates)
      const rawPNL = pnlRef.current;
      const pnlChanged = Math.abs(rawPNL - lastRealPnlRef.current) > 0.001;
      if (pnlChanged) lastRealPnlRef.current = rawPNL;

      // Fluid PNL micro-fluctuation between updates
      // Larger amplitude so chart & number visibly move (~±0.3% of bet for chart, ±$0.01-0.05 for number)
      const chartFluctuation = betAmount * 0.003; // 3x previous for more visible chart motion
      const displayFluctuation = Math.max(0.01, betAmount * 0.0008); // visible cents wiggle
      
      const phaseAccel = (Math.random() * 0.6) - 0.3; // [-0.3..0.3]
      pnlNoiseVelocityRef.current = pnlNoiseVelocityRef.current * 0.92 + phaseAccel;
      pnlNoiseVelocityRef.current = clamp(pnlNoiseVelocityRef.current, -0.5, 0.5);
      pnlNoisePhaseRef.current += 0.15 + pnlNoiseVelocityRef.current * 0.1;

      const primary = Math.sin(pnlNoisePhaseRef.current);
      const secondary = Math.sin(pnlNoisePhaseRef.current * 1.7 + 0.5) * 0.4;
      const tertiary = Math.sin(pnlNoisePhaseRef.current * 2.3 + 1.2) * 0.2;
      const combined = (primary + secondary + tertiary) / 1.6;
      const pnlNoise = combined * chartFluctuation;
      
      // Separate noise for the displayed $ number (smoothly drifting cents)
      const displayNoiseDelta = combined * displayFluctuation;
      displayNoiseRef.current += (displayNoiseDelta - displayNoiseRef.current) * 0.08;
      // Update state every few frames to avoid excessive re-renders
      if ((tickCountRef.current % 4) === 0) {
        setDisplayNoise(displayNoiseRef.current);
      }

      // Normalize for chart: smaller divisor = more dramatic movement
      const noisyPNL = rawPNL + pnlNoise;
      const denom = Math.max(1e-6, betAmount * 0.12); // tighter for more visible swings
      const normalizedPNL = clamp(noisyPNL / denom, -1, 1);

      // Track towards normalized value (faster response)
      lastNormRef.current += (normalizedPNL - lastNormRef.current) * 0.18;

      // Additional micro noise for texture (increased for more visible jitter)
      const randomAccel = (Math.random() * 0.4) - 0.2; // [-0.2..0.2]
      microVelRef.current = microVelRef.current * 0.85 + randomAccel;
      microVelRef.current = clamp(microVelRef.current, -0.25, 0.25);
      microNoiseRef.current += microVelRef.current;
      microNoiseRef.current *= 0.90;

      const newTick = lastNormRef.current + microNoiseRef.current * 0.18;

      // Time series buffer
      tickHistoryRef.current.push({ t: now, v: newTick });
      const cutoff = now - 8_000;
      while (tickHistoryRef.current.length > 2 && tickHistoryRef.current[0].t < cutoff) {
        tickHistoryRef.current.shift();
      }

      // Glow pulsation (noisy but stable)
      if ((tickCountRef.current % 3) === 0) {
        setGlowIntensity(0.35 + Math.abs(Math.sin(Date.now() / 520)) * 0.55);
      }

      // Notify parent less frequently
      if (onTickUpdate && (tickCountRef.current % 10) === 0) {
        onTickUpdate(tickHistoryRef.current.length);
      }

      tickCountRef.current += 1;
      tickRafRef.current = requestAnimationFrame(tickLoop);
    };

    tickRafRef.current = requestAnimationFrame(tickLoop);
    return () => {
      if (tickRafRef.current) cancelAnimationFrame(tickRafRef.current);
    };
  }, [betAmount, onTickUpdate, tradeStartTime]);

  // Independent draw loop (single cancellable RAF)
  useEffect(() => {
    let rafId = 0;
    const loop = () => {
      drawChart();
      rafId = requestAnimationFrame(loop);
    };
    rafId = requestAnimationFrame(loop);
    return () => cancelAnimationFrame(rafId);
  }, [drawChart]);

  // Clear overlay after showing
  useEffect(() => {
    if (pendingOverlayText) {
      // Match iOS timing (~1.2s) so it feels punchy and doesn't linger
      const timer = setTimeout(clearOverlay, 1200);
      return () => clearTimeout(timer);
    }
  }, [pendingOverlayText, clearOverlay]);

  // FULLSCREEN MODE - Just the chart canvas filling the screen
  if (fullscreen) {
    return (
      <FullscreenContainer ref={containerRef}>
        <FullscreenCanvas ref={canvasRef} />
        
        {/* Ambient glow effect at edges */}
        <FullscreenGlow $color={accentColor} $intensity={glowIntensity} />
        
        {/* Trade Toast */}
        <AnimatePresence>
          {pendingOverlayText && (
            <ToastWrapper>
              <TradeToast
                initial={{ scale: 0.6, opacity: 0, y: 6 }}
                animate={{ scale: 1, opacity: 1, y: 0 }}
                exit={{ scale: 1.18, opacity: 0, y: -6 }}
                transition={{ type: 'spring', stiffness: 420, damping: 26 }}
                $type={pendingOverlayType}
              >
                <ToastHitMarker 
                  src={pendingOverlayType === 'buy' ? '/assets/green-hit-button.png' : '/assets/red-hit-button.png'} 
                  alt={pendingOverlayType === 'buy' ? 'Buy' : 'Sell'}
                />
                <ToastContent>
                  <ToastLabel>{pendingOverlayType === 'buy' ? 'BUYING' : 'SOLD'}</ToastLabel>
                  <ToastAmount $type={pendingOverlayType}>{pendingOverlayText}</ToastAmount>
                </ToastContent>
              </TradeToast>
            </ToastWrapper>
          )}
        </AnimatePresence>
      </FullscreenContainer>
    );
  }

  // REGULAR MODE - Card with PNL display
  return (
    <Container>
      {/* Ambient glow */}
      <GlowBackground $color={accentColor} $intensity={glowIntensity} />
      
      {/* Glass card */}
      <GlassCard>
        {/* PNL Section */}
        <PNLSection>
          <StatusRow>
            <StatusIndicator $isProfitable={isProfitable}>
              <StatusDot $color={accentColor} />
              <span>{isProfitable ? 'WINNING' : 'LOSING'}</span>
            </StatusIndicator>
            
            <TimeDisplay>
              <LiveBadge>LIVE</LiveBadge>
              <TimeText>
                <ClockIcon>⏱</ClockIcon>
                {formattedTime()}
              </TimeText>
            </TimeDisplay>
          </StatusRow>
          
          <PNLValue $color={accentColor}>
            <span>{liveDisplayPNL >= 0 ? '+' : ''}</span>
            ${Math.abs(liveDisplayPNL).toFixed(2)}
          </PNLValue>
          
          <PercentPill $isProfitable={isProfitable} $color={accentColor}>
            <span>{isProfitable ? '↗' : '↘'}</span>
            {formatPercent(Math.abs(pnlPercent))}
          </PercentPill>
        </PNLSection>
        
        {/* Chart Section */}
        <ChartSection ref={containerRef}>
          <ChartCanvas ref={canvasRef} />
          
          {/* Trade Toast - centered on chart using flex wrapper */}
          <AnimatePresence>
            {pendingOverlayText && (
              <ToastWrapper>
                <TradeToast
                  initial={{ scale: 0.6, opacity: 0, y: 6 }}
                  animate={{ scale: 1, opacity: 1, y: 0 }}
                  exit={{ scale: 1.18, opacity: 0, y: -6 }}
                  transition={{ type: 'spring', stiffness: 420, damping: 26 }}
                  $type={pendingOverlayType}
                >
                  <ToastHitMarker 
                    src={pendingOverlayType === 'buy' ? '/assets/green-hit-button.png' : '/assets/red-hit-button.png'} 
                    alt={pendingOverlayType === 'buy' ? 'Buy' : 'Sell'}
                  />
                  <ToastContent>
                    <ToastLabel>{pendingOverlayType === 'buy' ? 'BUYING' : 'SOLD'}</ToastLabel>
                    <ToastAmount $type={pendingOverlayType}>{pendingOverlayText}</ToastAmount>
                  </ToastContent>
                </TradeToast>
              </ToastWrapper>
            )}
          </AnimatePresence>
        </ChartSection>
        
        {/* Footer */}
        {(balance > 0 || positionSize > 0) && (
            <FooterSection>
              <FooterItem>
                <FooterIcon>💵</FooterIcon>
                <FooterContent>
                  <FooterLabel>Balance</FooterLabel>
                  <FooterValue>{formatCurrency(balance)}</FooterValue>
                </FooterContent>
              </FooterItem>
              
              {positionSize > 0 && (
                <>
                  <FooterDivider />
                  <FooterItem>
                  <FooterIcon style={{ opacity: 1 }}>📊</FooterIcon>
                    <FooterContent>
                      <FooterLabel>Position</FooterLabel>
                    <FooterValue $color={accentColor}>
                        {formatCurrency(positionSize)}
                        {realizedPNL !== 0 && (
                          <RealizedBadge $isProfitable={realizedPNL >= 0}>
                            {realizedPNL >= 0 ? '+' : ''}{formatCurrency(realizedPNL)}
                          </RealizedBadge>
                        )}
                      </FooterValue>
                    </FooterContent>
                  </FooterItem>
                </>
              )}
            </FooterSection>
        )}
      </GlassCard>
    </Container>
  );
}

// ============ Styled Components ============

// FULLSCREEN MODE STYLES
const FullscreenContainer = styled.div`
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
`;

const FullscreenCanvas = styled.canvas`
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  display: block;
`;

const FullscreenGlow = styled.div<{ $color: string; $intensity: number }>`
  position: absolute;
  inset: 0;
  pointer-events: none;
  background: radial-gradient(
    ellipse 80% 50% at 50% 60%,
    ${props => props.$color}${props => Math.round(props.$intensity * 25).toString(16).padStart(2, '0')} 0%,
    transparent 70%
  );
  z-index: 1;
`;

// REGULAR MODE STYLES
const Container = styled.div`
  position: relative;
  width: 100%;
  max-width: 600px;
  margin: 0 auto;
`;

const GlowBackground = styled.div<{ $color: string; $intensity: number }>`
  position: absolute;
  inset: -20px;
  background: ${props => props.$color};
  filter: blur(40px);
  opacity: ${props => props.$intensity * 0.2};
  border-radius: ${theme.radii['2xl']};
  z-index: 0;
  transition: opacity 0.3s ease;
`;

const GlassCard = styled.div`
  position: relative;
  z-index: 1;
  background: rgba(0, 0, 0, 0.55);
  backdrop-filter: blur(20px);
  -webkit-backdrop-filter: blur(20px);
  border-radius: 24px;
  overflow: hidden;
  box-shadow: 
    0 1px 2px rgba(0, 0, 0, 0.1),
    0 8px 24px rgba(0, 0, 0, 0.4),
    inset 0 1px 0 rgba(255, 255, 255, 0.06);
  border: 1px solid rgba(255, 255, 255, 0.08);
`;

const PNLSection = styled.div`
  padding: 24px 24px 12px;
  text-align: center;
`;

const StatusRow = styled.div`
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
`;

const StatusIndicator = styled.div<{ $isProfitable: boolean }>`
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 6px 12px;
  background: ${props => props.$isProfitable ? 'rgba(51, 242, 128, 0.1)' : 'rgba(255, 89, 89, 0.1)'};
  border-radius: 999px;
  border: 1px solid ${props => props.$isProfitable ? 'rgba(51, 242, 128, 0.2)' : 'rgba(255, 89, 89, 0.2)'};
  
  span {
    font-size: 10px;
  font-weight: 900;
    letter-spacing: 1.5px;
  color: ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed};
  }
`;

const StatusDot = styled.div<{ $color: string }>`
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: ${props => props.$color};
  box-shadow: 0 0 10px ${props => props.$color};
`;

const TimeDisplay = styled.div`
  display: flex;
  align-items: center;
  gap: 12px;
`;

const LiveBadge = styled.div`
  padding: 4px 8px;
  background: rgba(255, 255, 255, 0.1);
  border-radius: 4px;
  font-size: 10px;
  font-weight: 900;
  letter-spacing: 1px;
  color: rgba(255, 255, 255, 0.4);
`;

const TimeText = styled.div`
  display: flex;
  align-items: center;
  gap: 6px;
  font-family: 'JetBrains Mono', monospace;
  font-size: 14px;
  font-weight: 700;
  color: rgba(255, 255, 255, 0.6);
`;

const ClockIcon = styled.span`
  font-size: 12px;
  opacity: 0.5;
`;

const PNLValue = styled.div<{ $color: string }>`
  font-size: 48px;
  font-weight: 900;
  color: white;
  margin: 4px 0;
  text-shadow: 0 0 30px ${props => props.$color}40;
  letter-spacing: -0.04em;
  
  span {
    color: ${props => props.$color};
    margin-right: 4px;
  }
`;

const PercentPill = styled.div<{ $isProfitable: boolean; $color: string }>`
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 8px 16px;
  background: ${props => props.$color};
  border-radius: 999px;
  font-size: 16px;
  font-weight: 900;
  color: ${props => props.$isProfitable ? '#000000' : '#FFFFFF'};
  box-shadow: 0 8px 20px ${props => props.$color}40;
  margin-top: 8px;
  
  span {
    font-size: 18px;
  }
`;

const ChartSection = styled.div`
  position: relative;
  height: 180px;
  padding: 16px 0;
  margin: 12px 0;
  background: rgba(255, 255, 255, 0.02);
  border-radius: ${theme.radii.large};
  display: flex;
  align-items: center;
  justify-content: center;
  
  @media (min-width: ${theme.breakpoints.md}) {
    height: 220px;
  }
`;

const ChartCanvas = styled.canvas`
  width: 100%;
  height: 100%;
  display: block;
`;

const FooterSection = styled.div`
  display: flex;
  padding: 14px 20px;
  border-top: 1px solid rgba(255, 255, 255, 0.08);
  background: rgba(0, 0, 0, 0.2);
`;

const FooterItem = styled.div`
  flex: 1;
  display: flex;
  align-items: center;
  gap: 10px;
`;

const FooterIcon = styled.div`
  font-size: 16px;
  opacity: 0.6;
`;

const FooterContent = styled.div`
  display: flex;
  flex-direction: column;
`;

const FooterLabel = styled.div`
  font-size: 10px;
  font-weight: 700;
  text-transform: uppercase;
  letter-spacing: 1px;
  color: rgba(255, 255, 255, 0.3);
`;

const FooterValue = styled.div<{ $color?: string }>`
  font-size: 15px;
  font-weight: 900;
  color: ${props => props.$color || 'white'};
  display: flex;
  align-items: center;
  gap: 6px;
`;

const FooterDivider = styled.div`
  width: 1px;
  background: rgba(255, 255, 255, 0.08);
  margin: 0 20px;
`;

const RealizedBadge = styled.span<{ $isProfitable: boolean }>`
  font-size: 11px;
  padding: 2px 6px;
  background: ${props => props.$isProfitable ? 'rgba(51, 242, 128, 0.1)' : 'rgba(255, 89, 89, 0.1)'};
  color: ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed};
  border-radius: 4px;
`;

// Toast wrapper - centers the toast on the chart
const ToastWrapper = styled.div`
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 20;
  pointer-events: none;
`;

// Toast notification - floating over chart center
const TradeToast = styled(motion.div)<{ $type: 'buy' | 'sell' }>`
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 14px 24px 14px 16px;
  background: rgba(10, 10, 10, 0.9);
  backdrop-filter: blur(20px);
  border: 2.5px solid ${props => props.$type === 'buy' 
    ? theme.colors.accentGreen 
    : theme.colors.accentRed
  };
  border-radius: 100px;
  pointer-events: auto;
  box-shadow: 
    0 12px 40px ${props => props.$type === 'buy' 
      ? 'rgba(51, 242, 128, 0.4)' 
      : 'rgba(255, 89, 89, 0.4)'
    },
    0 4px 20px rgba(0, 0, 0, 0.6);
`;

const ToastHitMarker = styled.img`
  width: 40px;
  height: 40px;
  object-fit: contain;
  filter: drop-shadow(0 4px 12px rgba(0, 0, 0, 0.5));
`;

const ToastContent = styled.div`
  display: flex;
  flex-direction: column;
  gap: 3px;
`;

const ToastLabel = styled.div`
  font-size: 11px;
  font-weight: 900;
  letter-spacing: 2.5px;
  color: rgba(255, 255, 255, 0.5);
  text-transform: uppercase;
`;

const ToastAmount = styled.div<{ $type: 'buy' | 'sell' }>`
  font-size: 24px;
  font-weight: 900;
  color: ${props => props.$type === 'buy' ? theme.colors.accentGreen : theme.colors.accentRed};
  letter-spacing: -0.03em;
  font-family: ${theme.fonts.primary};
`;
