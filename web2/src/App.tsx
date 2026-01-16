import { useEffect, useState, useRef, useCallback, useMemo } from 'react';
import { motion, AnimatePresence, useAnimation } from 'framer-motion';
import { Background } from './components/Background';
import { SlotMachine } from './components/SlotMachine';
import { TradingPanel } from './components/TradingPanel';
import { TradeReveal } from './components/TradeReveal';
import { CoinBurst, Confetti, ScreenCrack } from './components/animations';
import { useGameStore } from './stores/gameStore';
import { theme, formatCurrency } from './styles/theme';

// Keycap component for keyboard hints
function Keycap({ children }: { children: React.ReactNode }) {
  return (
    <span
      style={{
        display: 'inline-flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '4px 10px',
        borderRadius: '6px',
        background: 'rgba(255, 255, 255, 0.06)',
        border: '1px solid rgba(255, 255, 255, 0.1)',
        boxShadow: 'inset 0 -2px 0 rgba(0,0,0,0.2)',
        fontSize: '11px',
        fontFamily: theme.fonts.mono,
        fontWeight: 500,
        color: theme.colors.textSecondary,
        letterSpacing: '0.02em',
      }}
    >
      {children}
    </span>
  );
}

// Status badge component
function StatusBadge({ status, label }: { status: 'live' | 'connected'; label: string }) {
  const color = status === 'live' ? theme.colors.win : theme.colors.primary;
  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: '8px',
        padding: '6px 12px',
        borderRadius: '100px',
        background: `${color}15`,
        border: `1px solid ${color}30`,
      }}
    >
      <motion.div
        animate={{ scale: [1, 1.2, 1], opacity: [1, 0.7, 1] }}
        transition={{ duration: 1.5, repeat: Infinity }}
        style={{
          width: '8px',
          height: '8px',
          borderRadius: '50%',
          background: color,
          boxShadow: `0 0 8px ${color}`,
        }}
      />
      <span style={{ fontSize: '12px', fontWeight: 600, color, letterSpacing: '0.02em' }}>
        {label}
      </span>
    </div>
  );
}

function App() {
  const {
    balance,
    betAmount,
    phase,
    currentTrade,
    lockedAsset,
    lockedLeverage,
    lockedSide,
    currentPnl,
    elapsedTime,
    setBetAmount,
    spin,
    closeTrade,
  } = useGameStore();

  const isSpinning = phase === 'spinning';
  const isActive = phase === 'active';
  const isIdle = phase === 'idle';

  const allSlotsLocked = !!lockedAsset && !!lockedLeverage && !!lockedSide;
  const [showTradingPanel, setShowTradingPanel] = useState(false);

  const shakeControls = useAnimation();
  const [showCoinBurst, setShowCoinBurst] = useState(false);
  const [showConfetti, setShowConfetti] = useState(false);
  const [showCrack, setShowCrack] = useState(false);
  const [winStreak, setWinStreak] = useState(0);

  // Slider progress for filled track
  const sliderProgress = useMemo(() => {
    return ((betAmount - 1) / (Math.max(1, balance) - 1)) * 100;
  }, [betAmount, balance]);

  const triggerShake = useCallback((intensity: 'light' | 'medium' | 'heavy' = 'medium') => {
    const intensityMap = {
      light: { x: [-2, 2, -1, 1, 0], y: [-1, 1, 0], duration: 0.15 },
      medium: { x: [-4, 4, -3, 3, -2, 2, 0], y: [-2, 2, -1, 1, 0], duration: 0.3 },
      heavy: { x: [-8, 8, -6, 6, -4, 4, -2, 2, 0], y: [-4, 4, -2, 2, 0], duration: 0.5 },
    };
    const config = intensityMap[intensity];
    shakeControls.start({ x: config.x, y: config.y, transition: { duration: config.duration } });
  }, [shakeControls]);

  // Reveal flow state
  const [revealPhase, setRevealPhase] = useState<'none' | 'slots' | 'data'>('none');
  const [revealedSlots, setRevealedSlots] = useState<number[]>([]);
  const [finalPnl, setFinalPnl] = useState(0);
  const [finalPnlPercent, setFinalPnlPercent] = useState(0);
  const [finalDuration, setFinalDuration] = useState(0);
  const [priceHistory, setPriceHistory] = useState<number[]>([]);
  const priceHistoryRef = useRef<number[]>([]);

  useEffect(() => {
    if (isActive) {
      const interval = setInterval(() => {
        const newPrice = 50 + (currentPnl / (currentTrade?.betAmount || 50)) * 30 + (Math.random() - 0.5) * 5;
        priceHistoryRef.current = [...priceHistoryRef.current, newPrice].slice(-100);
      }, 200);
      return () => clearInterval(interval);
    }
  }, [isActive, currentPnl, currentTrade?.betAmount]);

  useEffect(() => {
    if (isActive && allSlotsLocked) {
      const timer = setTimeout(() => setShowTradingPanel(true), 400);
      return () => clearTimeout(timer);
    } else if (!isActive) {
      setShowTradingPanel(false);
    }
  }, [isActive, allSlotsLocked]);

  const handleLockProgress = useCallback((slot: 'asset' | 'leverage' | 'side') => {
    triggerShake('medium');
    if (slot === 'side') setTimeout(() => triggerShake('heavy'), 100);
  }, [triggerShake]);

  const handleSpin = useCallback(() => {
    triggerShake('heavy');
    setShowTradingPanel(false);
    spin();
  }, [spin, triggerShake]);

  const handleCloseTrade = useCallback(() => {
    const wasWin = currentPnl >= 0;
    const pnlPercent = (currentPnl / (currentTrade?.betAmount || 50)) * 100;
    triggerShake('heavy');
    
    if (wasWin) {
      setWinStreak(prev => prev + 1);
      if (pnlPercent > 10) {
        setShowCoinBurst(true);
        setShowConfetti(true);
        setTimeout(() => { setShowCoinBurst(false); setShowConfetti(false); }, 3000);
      } else {
        setShowCoinBurst(true);
        setTimeout(() => setShowCoinBurst(false), 2000);
      }
    } else {
      setWinStreak(0);
      if (pnlPercent < -15) {
        setShowCrack(true);
        setTimeout(() => setShowCrack(false), 2000);
      }
    }
    
    setFinalPnl(currentPnl);
    setFinalPnlPercent(pnlPercent);
    setFinalDuration(elapsedTime);
    setPriceHistory([...priceHistoryRef.current]);
    setShowTradingPanel(false);
    closeTrade();
    setRevealPhase('slots');
    setTimeout(() => { setRevealedSlots([0]); triggerShake('medium'); }, 500);
    setTimeout(() => { setRevealedSlots([0, 1]); triggerShake('medium'); }, 1000);
    setTimeout(() => { setRevealedSlots([0, 1, 2]); triggerShake('heavy'); }, 1500);
    setTimeout(() => setRevealPhase('data'), 2200);
  }, [closeTrade, currentPnl, currentTrade?.betAmount, elapsedTime, triggerShake]);

  const handleRevealComplete = useCallback(() => {
    triggerShake('light');
    setRevealPhase('none');
    setRevealedSlots([]);
    priceHistoryRef.current = [];
    setPriceHistory([]);
  }, [triggerShake]);

  const handlePresetClick = useCallback((amount: number) => {
    triggerShake('light');
    setBetAmount(amount);
  }, [setBetAmount, triggerShake]);

  useEffect(() => {
    if (isSpinning) {
      setRevealPhase('none');
      setRevealedSlots([]);
      priceHistoryRef.current = [];
    }
  }, [isSpinning]);

  const presets = [
    { label: '$10', value: 10 },
    { label: '$50', value: 50 },
    { label: '$100', value: 100 },
    { label: 'HALF', value: Math.floor(balance / 2) },
    { label: 'MAX', value: Math.floor(balance) },
  ];
  
  const canSpin = !isSpinning && !isActive && revealPhase === 'none' && balance >= betAmount && betAmount >= 1;

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.code === 'Space' && canSpin) {
        e.preventDefault();
        handleSpin();
      }
      if (e.code === 'Escape' && isActive) {
        e.preventDefault();
        handleCloseTrade();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [canSpin, isActive, handleSpin, handleCloseTrade]);

  const slotsAtTop = isActive && showTradingPanel;

  return (
    <motion.div animate={shakeControls} style={{ minHeight: '100vh', position: 'relative', overflow: 'hidden' }}>
      <Background isLiveTrade={isActive || isSpinning} />
      <CoinBurst trigger={showCoinBurst} originX={50} originY={40} count={25} />
      <Confetti trigger={showConfetti} duration={4000} />
      <ScreenCrack trigger={showCrack} duration={2000} />

      {/* TOP BAR */}
      <header
        style={{
          position: 'fixed',
          top: 0,
          left: 0,
          right: 0,
          padding: '16px 32px',
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
          zIndex: 100,
          background: 'linear-gradient(180deg, rgba(10,10,12,0.9) 0%, transparent 100%)',
        }}
      >
        <img src="/hitone-logo-white.png" alt="Hit One" style={{ height: '28px', width: 'auto', opacity: 0.95 }} />
        
        <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
          {isActive && <StatusBadge status="live" label="LIVE TRADE" />}
          {!isActive && <StatusBadge status="connected" label="CONNECTED" />}
          
          {winStreak >= 2 && (
            <motion.div
              initial={{ scale: 0 }}
              animate={{ scale: 1 }}
          style={{
            display: 'flex',
            alignItems: 'center',
                gap: '6px',
                padding: '6px 12px',
                borderRadius: '100px',
                background: 'rgba(249, 115, 22, 0.15)',
                border: '1px solid rgba(249, 115, 22, 0.3)',
              }}
            >
              <span>🔥</span>
              <span style={{ fontSize: '13px', fontWeight: 700, color: '#F97316' }}>{winStreak}x streak</span>
            </motion.div>
          )}

          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '12px',
              padding: '8px 16px',
              borderRadius: '12px',
              background: theme.colors.surface,
              border: `1px solid ${theme.colors.border}`,
            }}
          >
            <span style={{ fontSize: '13px', fontWeight: 500, color: theme.colors.textSecondary }}>Balance</span>
            <span style={{ fontSize: '16px', fontWeight: 700, fontFamily: theme.fonts.mono, color: theme.colors.textPrimary }}>
              ${formatCurrency(balance)}
            </span>
          </div>
        </div>
      </header>

      {/* MAIN CONTENT */}
      <main
        style={{
          position: 'relative',
          zIndex: 10,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          minHeight: '100vh',
          padding: '80px 32px 32px',
        }}
      >
        {/* REVEAL SEQUENCE */}
        <AnimatePresence>
          {revealPhase !== 'none' && (
            <motion.div
              key="reveal"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              style={{
                position: 'absolute',
                inset: 0,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                zIndex: 50,
                padding: '32px',
              }}
            >
              <TradeReveal
                revealPhase={revealPhase}
                revealedSlots={revealedSlots}
                asset={lockedAsset || 'BTC'}
                leverage={lockedLeverage || '500x'}
                side={lockedSide || 'LONG'}
                pnl={finalPnl}
                pnlPercent={finalPnlPercent}
                betAmount={currentTrade?.betAmount || 50}
                duration={finalDuration}
                priceHistory={priceHistory}
                onContinue={handleRevealComplete}
              />
            </motion.div>
          )}
        </AnimatePresence>

        {/* MAIN TRADING VIEW */}
        <AnimatePresence>
          {revealPhase === 'none' && (
            <motion.div
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              style={{
                display: 'flex',
                flexDirection: 'column',
                alignItems: 'center',
                width: '100%',
                maxWidth: theme.layout.maxWidth,
              }}
            >
              {/* MAIN SURFACE PANEL */}
              <motion.div
                layout
                style={{
                  width: '100%',
                  background: theme.colors.surface,
                  borderRadius: theme.radii['2xl'],
                  border: `1px solid ${theme.colors.borderStrong}`,
                  boxShadow: theme.shadows.xl,
                  overflow: 'hidden',
                }}
              >
                {/* SLOTS - Always at top of panel */}
              <motion.div
                  animate={{ scale: slotsAtTop ? 0.9 : 1 }}
                  transition={{ type: 'spring', damping: 25, stiffness: 200 }}
                style={{
                    padding: slotsAtTop ? '24px 32px 16px' : '40px 32px 32px',
                    borderBottom: `1px solid ${theme.colors.border}`,
                    background: 'linear-gradient(180deg, rgba(255,255,255,0.02) 0%, transparent 100%)',
                  }}
                >
                  <SlotMachine
                    isSpinning={isSpinning}
                    lockedAsset={lockedAsset ?? undefined}
                    lockedLeverage={lockedLeverage ?? undefined}
                    lockedSide={lockedSide ?? undefined}
                    showLocks={isActive}
                    hideValues={isSpinning || isActive}
                    onLockProgress={handleLockProgress}
                  />
                </motion.div>

                {/* SPINNING STATE */}
                <AnimatePresence>
                  {isSpinning && (
                    <motion.div
                      initial={{ opacity: 0, height: 0 }}
                      animate={{ opacity: 1, height: 'auto' }}
                      exit={{ opacity: 0, height: 0 }}
                      style={{ padding: '32px', textAlign: 'center', borderBottom: `1px solid ${theme.colors.border}` }}
                    >
                      <motion.div
                        animate={{ scale: [1, 1.02, 1] }}
                        transition={{ duration: 0.6, repeat: Infinity }}
                        style={{ fontSize: '48px', fontWeight: 800, fontFamily: theme.fonts.mono, color: theme.colors.textPrimary, marginBottom: '12px' }}
                      >
                        ${formatCurrency(betAmount)}
                      </motion.div>
                      <motion.div
                animate={{ opacity: [0.5, 1, 0.5] }}
                transition={{ duration: 1.5, repeat: Infinity }}
                        style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '10px', color: theme.colors.textSecondary }}
                      >
                        <motion.div
                          animate={{ rotate: 360 }}
                          transition={{ duration: 1, repeat: Infinity, ease: 'linear' }}
                          style={{ width: '16px', height: '16px', border: '2px solid currentColor', borderTopColor: 'transparent', borderRadius: '50%' }}
                        />
                        <span style={{ fontSize: '14px', fontWeight: 600, letterSpacing: '0.05em' }}>OPENING POSITION...</span>
              </motion.div>
            </motion.div>
          )}
                </AnimatePresence>

                {/* ACTIVE TRADE - Trading Panel */}
                <AnimatePresence>
                  {showTradingPanel && currentTrade && (
            <motion.div
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -20 }}
                      transition={{ type: 'spring', damping: 22, stiffness: 180 }}
                    >
                      <TradingPanel
                        asset="???"
                        leverage="???"
                        side="???"
                pnl={currentPnl}
                pnlPercent={(currentPnl / currentTrade.betAmount) * 100}
                        betAmount={currentTrade.betAmount}
                        balance={balance}
                elapsedTime={elapsedTime}
                        onClose={handleCloseTrade}
                isClosing={phase === 'closing'}
                        hiddenMode={true}
              />
            </motion.div>
          )}
                </AnimatePresence>

                {/* IDLE STATE - Bet Controls */}
                <AnimatePresence>
                  {isIdle && (
                    <motion.div
                      initial={{ opacity: 0 }}
                      animate={{ opacity: 1 }}
                      exit={{ opacity: 0, y: -20 }}
                      style={{ padding: '32px' }}
                    >
                      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '32px', alignItems: 'start' }}>
                        {/* LEFT: Bet Controls */}
                        <div style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
                          {/* Amount Display */}
                          <div>
                            <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: theme.colors.textMuted, letterSpacing: '0.08em', marginBottom: '8px' }}>
                              BET AMOUNT
                            </label>
            <motion.div
                              key={betAmount}
                              initial={{ scale: 1.05 }}
                              animate={{ scale: 1 }}
                              style={{ fontSize: '44px', fontWeight: 800, fontFamily: theme.fonts.mono, color: theme.colors.textPrimary, lineHeight: 1 }}
                            >
                              ${formatCurrency(betAmount, 0)}
                            </motion.div>
                          </div>

                          {/* Slider */}
                          <div>
                            <input
                              type="range"
                              min={1}
                              max={Math.max(1, balance)}
                              value={betAmount}
                              onChange={(e) => setBetAmount(Math.round(Number(e.target.value)))}
                              style={{ width: '100%', ['--slider-progress' as string]: `${sliderProgress}%` }}
                            />
                            <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: '8px', fontSize: '12px', fontFamily: theme.fonts.mono, color: theme.colors.textMuted }}>
                              <span>$1</span>
                              <span>${formatCurrency(balance, 0)}</span>
                            </div>
                          </div>

                          {/* Quick Amount Buttons - Segmented Control Style */}
                          <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                            {presets.map((preset) => {
                              const isSelected = betAmount === preset.value;
                              const isDisabled = preset.value > balance || preset.value < 1;
                              return (
                                <motion.button
                                  key={preset.label}
                                  onClick={() => !isDisabled && handlePresetClick(preset.value)}
                                  disabled={isDisabled}
                                  whileHover={!isDisabled ? { y: -2, boxShadow: theme.shadows.md } : {}}
                                  whileTap={!isDisabled ? { scale: 0.96 } : {}}
                                  style={{
                                    padding: '10px 18px',
                                    borderRadius: theme.radii.md,
                                    background: isSelected ? theme.colors.primary : theme.colors.surfaceCard,
                                    border: `1px solid ${isSelected ? theme.colors.primary : theme.colors.borderStrong}`,
                                    fontSize: '14px',
                                    fontWeight: 600,
                                    fontFamily: theme.fonts.mono,
                                    color: isSelected ? '#fff' : isDisabled ? theme.colors.textDisabled : theme.colors.textSecondary,
                                    cursor: isDisabled ? 'not-allowed' : 'pointer',
                                    opacity: isDisabled ? 0.4 : 1,
                                    boxShadow: isSelected ? `0 0 20px ${theme.colors.primary}40` : 'none',
                                    transition: theme.transitions.fast,
                                  }}
                                >
                                  {preset.label}
                                </motion.button>
                              );
                            })}
                          </div>
                        </div>

                        {/* RIGHT: Spin Button + Trade Preview */}
                        <div style={{ display: 'flex', flexDirection: 'column', gap: '24px', alignItems: 'center' }}>
                          {/* SPIN BUTTON - Primary Action */}
                          <motion.button
                            onClick={handleSpin}
                            disabled={!canSpin}
                            whileHover={canSpin ? { scale: 1.02, boxShadow: `0 0 40px ${theme.colors.primary}50` } : {}}
                            whileTap={canSpin ? { scale: 0.98 } : {}}
                            animate={canSpin ? { boxShadow: [`0 0 20px ${theme.colors.primary}30`, `0 0 30px ${theme.colors.primary}50`, `0 0 20px ${theme.colors.primary}30`] } : {}}
                            transition={{ duration: 2, repeat: Infinity }}
              style={{
                              width: '100%',
                              maxWidth: '280px',
                              padding: '20px 32px',
                              borderRadius: theme.radii.xl,
                              background: canSpin
                                ? `linear-gradient(135deg, ${theme.colors.primary} 0%, #4F46E5 100%)`
                                : theme.colors.surfaceCard,
                              border: `1px solid ${canSpin ? theme.colors.primaryHover : theme.colors.border}`,
                              fontSize: '18px',
                              fontWeight: 700,
                              color: canSpin ? '#fff' : theme.colors.textDisabled,
                              cursor: canSpin ? 'pointer' : 'not-allowed',
                display: 'flex',
                alignItems: 'center',
                              justifyContent: 'center',
                              gap: '12px',
                              boxShadow: canSpin ? `0 8px 32px ${theme.colors.primary}40` : 'none',
                            }}
                          >
                            <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round">
                              <path d="M21 12a9 9 0 11-6.219-8.56" />
                              <polyline points="21 3 21 9 15 9" />
                            </svg>
                            OPEN POSITION
                          </motion.button>

                          {/* Keyboard Hint */}
                          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', color: theme.colors.textMuted, fontSize: '13px' }}>
                            Press <Keycap>Space</Keycap> to spin
                          </div>

                          {/* Trade Preview Card */}
              <div
                style={{
                              width: '100%',
                              maxWidth: '280px',
                              padding: '20px',
                              borderRadius: theme.radii.lg,
                              background: theme.colors.surfaceCard,
                              border: `1px solid ${theme.colors.border}`,
                            }}
                          >
                            <div style={{ fontSize: '11px', fontWeight: 600, color: theme.colors.textMuted, letterSpacing: '0.08em', marginBottom: '16px' }}>
                              TRADE PREVIEW
                            </div>
                            <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
                              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                                <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Asset</span>
                                <span style={{ fontSize: '13px', fontWeight: 600, color: theme.colors.textPrimary, fontFamily: theme.fonts.mono }}>???</span>
                              </div>
                              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                                <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Leverage</span>
                                <span style={{ fontSize: '13px', fontWeight: 600, color: theme.colors.warning, fontFamily: theme.fonts.mono }}>500-1000×</span>
                              </div>
                              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                                <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Side</span>
                                <span style={{ fontSize: '13px', fontWeight: 600, color: theme.colors.textPrimary, fontFamily: theme.fonts.mono }}>???</span>
                              </div>
                              <div style={{ height: '1px', background: theme.colors.border, margin: '4px 0' }} />
                              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                                <span style={{ fontSize: '13px', color: theme.colors.textSecondary }}>Stake</span>
                                <span style={{ fontSize: '15px', fontWeight: 700, color: theme.colors.textPrimary, fontFamily: theme.fonts.mono }}>
                                  ${formatCurrency(betAmount, 0)}
                                </span>
                              </div>
                            </div>
                          </div>
                        </div>
              </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </motion.div>

              {/* RECENT ACTIVITY STRIP */}
              {isIdle && (
                <motion.div
                  initial={{ opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ delay: 0.2 }}
                  style={{
                    marginTop: '24px',
                    padding: '16px 24px',
                    borderRadius: theme.radii.lg,
                    background: theme.colors.glass,
                    border: `1px solid ${theme.colors.border}`,
                    display: 'flex',
                    alignItems: 'center',
                    gap: '24px',
                  }}
                >
                  <span style={{ fontSize: '11px', fontWeight: 600, color: theme.colors.textMuted, letterSpacing: '0.08em' }}>
                    RECENT
                  </span>
                  <div style={{ display: 'flex', gap: '16px' }}>
                    {[
                      { asset: 'BTC', pnl: +12.50, time: '2m ago' },
                      { asset: 'ETH', pnl: -8.20, time: '5m ago' },
                      { asset: 'SOL', pnl: +45.00, time: '12m ago' },
                    ].map((trade, i) => (
                      <div key={i} style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <span style={{ fontSize: '12px', fontWeight: 600, color: theme.colors.textSecondary }}>{trade.asset}</span>
                        <span
                style={{
                            fontSize: '12px',
                            fontWeight: 700,
                            fontFamily: theme.fonts.mono,
                            color: trade.pnl >= 0 ? theme.colors.win : theme.colors.lose,
                          }}
                        >
                          {trade.pnl >= 0 ? '+' : ''}{formatCurrency(trade.pnl)}
                        </span>
                        <span style={{ fontSize: '11px', color: theme.colors.textMuted }}>{trade.time}</span>
                      </div>
                    ))}
              </div>
                </motion.div>
              )}
            </motion.div>
          )}
        </AnimatePresence>
      </main>
    </motion.div>
  );
}

export default App;
