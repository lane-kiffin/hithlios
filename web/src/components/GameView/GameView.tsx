// Desktop GameView - Main game interface optimized for wide screens
// Matches iOS SlotMachineView styling with desktop-first layout

import { useState, useEffect, useCallback, useRef } from 'react';
import styled, { keyframes } from 'styled-components';
import { motion, AnimatePresence } from 'framer-motion';
import { SlotMachine } from '../SlotMachine';
import { TradingChart } from '../Chart';
import { BetControls } from '../BetControls';
import { Sidebar } from '../Sidebar';
import { ShareCard } from '../ShareCard';
import { Button } from '../Common';
import { RollingNumber } from '../RollingNumber';
import { useGameStore } from '../../stores/gameStore';
import { usePriceFeed } from '../../hooks/usePriceFeed';
import { theme, formatCurrency } from '../../styles/theme';

// Type for share card data
interface ShareCardData {
  asset: string;
  direction: 'LONG' | 'SHORT';
  leverage: string;
  entryPrice: number;
  exitPrice: number;
  positionSize: number;
  pnlAmount: number;
  pnlPercent: number;
  duration: number;
}

export function GameView() {
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const [cinematicMode, setCinematicMode] = useState(false);
  const [showStats, setShowStats] = useState(false);
  const [screenShake, setScreenShake] = useState(0);
  const [milestoneReached, setMilestoneReached] = useState<number | null>(null);
  const [highestPNL, setHighestPNL] = useState(0);
  const [lowestPNL, setLowestPNL] = useState(0);
  const [volatility, setVolatility] = useState(0);
  const lastPNLRef = useRef(0);
  const milestoneCheckedRef = useRef<Set<number>>(new Set());
  const [showShareCard, setShowShareCard] = useState(false);
  const [shareCardData, setShareCardData] = useState<ShareCardData | null>(null);
  const tradeStartTimeRef = useRef<Date>(new Date());
  const { connect, disconnect, getPrice } = usePriceFeed();
  
  const {
    currentTrade,
    spinProgress,
    isSpinning,
    isClosing,
    currentPNL,
    currentPNLPercent,
    currentPrincipal,
    balance,
    betAmount,
    realizedPNL,
    chartMarkers,
    setChartTickCount,
    closePosition,
    doubleDown,
    sellHalf,
    resetForNewSpin,
    updatePNL,
    updateBalance,
    restoreOpenPosition,
    syncFromBackend,
    isAddingToPosition,
    isSellingHalf,
    backendPositionId,
  } = useGameStore();
  
  const hasActiveTrade = currentTrade !== null && 
    ['complete', 'revealing', 'assetRevealed', 'leverageRevealed', 'directionRevealed'].includes(spinProgress);
  
  const isRevealing = ['revealing', 'assetRevealed', 'leverageRevealed', 'directionRevealed'].includes(spinProgress);
  
  const isProfitable = currentPNL >= 0;
  // Allow add as long as we have balance; allow sell as long as we have a position
  const canDouble = backendPositionId && balance >= betAmount && !isAddingToPosition && !isSellingHalf;
  const canSellHalf = backendPositionId && currentPrincipal > 0 && !isAddingToPosition && !isSellingHalf;

  // Connect to price feed on mount
  useEffect(() => {
    connect();
    
    // Set initial balance (simulation mode handles this)
    updateBalance(2000);
    
    // Check for any open positions to restore
    restoreOpenPosition();
    
    return () => {
      disconnect();
    };
  }, [connect, disconnect, updateBalance, restoreOpenPosition]);

  // Track trade start time
  useEffect(() => {
    if (currentTrade && spinProgress === 'complete') {
      tradeStartTimeRef.current = currentTrade.timestamp;
    }
  }, [currentTrade, spinProgress]);
  
  // Sync PNL from backend periodically
  useEffect(() => {
    if (!hasActiveTrade || isClosing) return;
    
    const interval = setInterval(() => {
      syncFromBackend();
    }, 2000);
    
    return () => clearInterval(interval);
  }, [hasActiveTrade, isClosing, syncFromBackend]);
  
  // Update PNL from price feed
  useEffect(() => {
    if (!currentTrade || !hasActiveTrade || isClosing) return;
    
    const interval = setInterval(() => {
      const currentPrice = getPrice(currentTrade.asset);
      if (currentPrice === 0) return;
      
      const priceChange = currentPrice - useGameStore.getState().entryPrice;
      const direction = currentTrade.direction === 'LONG' ? 1 : -1;
      const pnl = (priceChange / useGameStore.getState().entryPrice) * currentPrincipal * currentTrade.actualLeverage * direction;
      const pnlPercent = (pnl / currentPrincipal) * 100;
      
      updatePNL(pnl, pnlPercent);
    }, 100);
    
    return () => clearInterval(interval);
  }, [currentTrade, hasActiveTrade, isClosing, currentPrincipal, getPrice, updatePNL]);

  const handleClose = useCallback(() => {
    if (!isClosing) {
      closePosition();
    }
  }, [isClosing, closePosition]);

  // Track highest/lowest PNL and volatility
  useEffect(() => {
    if (!hasActiveTrade) {
      setHighestPNL(0);
      setLowestPNL(0);
      setVolatility(0);
      milestoneCheckedRef.current.clear();
      return;
    }
    
    if (currentPNL > highestPNL) setHighestPNL(currentPNL);
    if (currentPNL < lowestPNL) setLowestPNL(currentPNL);
    
    // Calculate volatility based on PNL change rate
    const pnlDelta = Math.abs(currentPNL - lastPNLRef.current);
    setVolatility(prev => prev * 0.9 + pnlDelta * 10); // Smoothed volatility
    
    // Screen shake on big moves
    if (pnlDelta > 0.5) {
      setScreenShake(Math.min(pnlDelta * 3, 8));
      setTimeout(() => setScreenShake(0), 300);
    }
    
    lastPNLRef.current = currentPNL;
  }, [currentPNL, hasActiveTrade, highestPNL, lowestPNL]);

  // Milestone celebrations
  useEffect(() => {
    if (!hasActiveTrade || currentPrincipal === 0) return;
    
    const milestones = [10, 25, 50, 100, 200, 500];
    const currentPercent = (currentPNL / currentPrincipal) * 100;
    
    for (const milestone of milestones) {
      if (currentPercent >= milestone && !milestoneCheckedRef.current.has(milestone)) {
        milestoneCheckedRef.current.add(milestone);
        setMilestoneReached(milestone);
        setTimeout(() => setMilestoneReached(null), 2500);
        break;
      }
    }
  }, [currentPNL, currentPrincipal, hasActiveTrade]);

  // Keyboard shortcut for cinematic mode
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'c' && hasActiveTrade && !e.metaKey && !e.ctrlKey) {
        setCinematicMode(prev => !prev);
      }
      if (e.key === 's' && hasActiveTrade && !e.metaKey && !e.ctrlKey) {
        setShowStats(prev => !prev);
      }
    };
    
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [hasActiveTrade]);

  return (
    <AppContainer>
      {/* Collapsible Sidebar */}
      <Sidebar 
        isOpen={sidebarOpen} 
        onClose={() => setSidebarOpen(false)}
        onOpen={() => setSidebarOpen(true)}
      />
      
      {/* Main content area */}
      <MainContent>
        {/* Background */}
        <Background>
          <BackgroundImage />
          <BackgroundOverlay />
          <BackgroundVignette />
        </Background>
        
        {/* Logo badge - top right */}
        <TopBar>
          <LogoBadge>
            <img src="/assets/logo-white.png" alt="Hit One" />
          </LogoBadge>
        </TopBar>
        
        {/* Game content */}
        <GameContainer>
          {hasActiveTrade && currentTrade ? (
            // Active trade view - IMMERSIVE FULLSCREEN LAYOUT
            <FullscreenTradeView $shake={screenShake} $cinematic={cinematicMode}>
              {/* Volatility heatmap background */}
              <VolatilityHeatmap $volatility={volatility} $isProfitable={isProfitable} />
              
              {/* 3D Parallax layers */}
              <ParallaxLayer $depth={1} $offset={currentPNL * 2} />
              <ParallaxLayer $depth={2} $offset={currentPNL * -1.5} />
              <ParallaxLayer $depth={3} $offset={currentPNL * 1} />
              
              {/* Dynamic vignette based on P&L */}
              <DynamicVignette $isProfitable={isProfitable} $intensity={Math.min(Math.abs(currentPNLPercent) / 10, 1)} />
              
              {/* Animated background overlay */}
              <AnimatedGradientOverlay $isProfitable={isProfitable} />
              
              {/* Particle effect container */}
              {isProfitable && currentPNL > 0 && <WinParticles />}
              
              {/* Milestone celebration */}
              <AnimatePresence>
                {milestoneReached && (
                  <MilestoneCelebration
                    initial={{ scale: 0, opacity: 0 }}
                    animate={{ scale: 1, opacity: 1 }}
                    exit={{ scale: 1.5, opacity: 0 }}
                    transition={{ duration: 0.5, ease: 'backOut' }}
                  >
                    <MilestoneIcon>🎉</MilestoneIcon>
                    <MilestoneText>+{milestoneReached}%</MilestoneText>
                    <MilestoneSubtext>MILESTONE REACHED!</MilestoneSubtext>
                    <MilestoneConfetti />
                  </MilestoneCelebration>
                )}
              </AnimatePresence>
              
              {/* Chart fills entire background */}
              {!isRevealing && (
                <ChartBackground>
                  <TradingChart
                    pnl={currentPNL}
                    betAmount={currentPrincipal}
                    tradeStartTime={currentTrade.timestamp}
                    balance={balance}
                    positionSize={currentPrincipal}
                    realizedPNL={realizedPNL}
                    markers={chartMarkers}
                    onTickUpdate={setChartTickCount}
                    fullscreen
                  />
                </ChartBackground>
              )}
              
              {/* Closing overlay */}
              <AnimatePresence>
                {isClosing && !isRevealing && (
                  <ClosingOverlay
                    initial={{ opacity: 0 }}
                    animate={{ opacity: 1 }}
                    exit={{ opacity: 0 }}
                  >
                    <Spinner />
                    <span>CLOSING POSITION...</span>
                  </ClosingOverlay>
                )}
              </AnimatePresence>
              
              {isRevealing ? (
                // Trade recap - full screen
                <RecapOverlay>
                  <RecapCard>
                    <RecapEmoji>{isProfitable ? '🎉' : '💔'}</RecapEmoji>
                    <RecapTitle>{isProfitable ? 'Winner!' : 'Better luck next time'}</RecapTitle>
                    <RecapPNLWrapper $isProfitable={isProfitable}>
                      <RollingNumber
                        value={currentPNL + realizedPNL}
                        prefix="$"
                        showSign
                        decimals={2}
                        fontSize="72px"
                        color={isProfitable ? theme.colors.accentGreen : theme.colors.accentRed}
                      />
                    </RecapPNLWrapper>
                    {realizedPNL !== 0 && (
                      <RecapSubtext>
                        Including {formatCurrency(realizedPNL)} realized
                      </RecapSubtext>
                    )}
                    <RecapActions>
                      <Button variant="primary" size="lg" onClick={() => resetForNewSpin()}>
                        Spin Again
                      </Button>
                      <Button 
                        variant="ghost" 
                        size="lg" 
                        onClick={(e) => {
                          e.stopPropagation();
                          if (currentTrade) {
                            const state = useGameStore.getState();
                            setShareCardData({
                              asset: currentTrade.asset,
                              direction: currentTrade.direction,
                              leverage: currentTrade.leverage,
                              entryPrice: state.entryPrice,
                              exitPrice: state.closePrice || 0,
                              positionSize: currentPrincipal,
                              pnlAmount: currentPNL + realizedPNL,
                              pnlPercent: currentPNLPercent,
                              duration: (Date.now() - tradeStartTimeRef.current.getTime()) / 1000,
                            });
                            setShowShareCard(true);
                          }
                        }}
                      >
                        Share Result
                      </Button>
                    </RecapActions>
                  </RecapCard>
                </RecapOverlay>
              ) : (
                <>
                  {/* TOP STRIP - Centered Slots + Balance (hidden in cinematic mode) */}
                  {!cinematicMode && (
                    <TopStrip>
                      <TopStripCenter>
                        <CompactSlots>
                          <SlotMachine />
                        </CompactSlots>
                      </TopStripCenter>
                      <TopStripBalance>
                        <StatBox>
                          <StatBoxLabel>BALANCE</StatBoxLabel>
                          <StatBoxValue>${balance.toFixed(2)}</StatBoxValue>
                        </StatBox>
                      </TopStripBalance>
                    </TopStrip>
                  )}
                  
                  {/* Mode toggles - top left */}
                  <ModeToggles $cinematic={cinematicMode}>
                    <ModeButton 
                      onClick={() => setCinematicMode(!cinematicMode)}
                      $active={cinematicMode}
                      title="Cinematic Mode (C)"
                    >
                      {cinematicMode ? '🎬' : '📺'}
                    </ModeButton>
                    {!cinematicMode && (
                      <ModeButton 
                        onClick={() => setShowStats(!showStats)}
                        $active={showStats}
                        title="Stats Panel (S)"
                      >
                        📊
                      </ModeButton>
                    )}
                  </ModeToggles>
                  
                  {/* Quick Stats Dashboard */}
                  <AnimatePresence>
                    {showStats && !cinematicMode && (
                      <StatsPanel
                        initial={{ x: -100, opacity: 0 }}
                        animate={{ x: 0, opacity: 1 }}
                        exit={{ x: -100, opacity: 0 }}
                        transition={{ type: 'spring', damping: 25 }}
                      >
                        <StatsPanelTitle>TRADE STATS</StatsPanelTitle>
                        <StatsPanelRow>
                          <StatsPanelLabel>Duration</StatsPanelLabel>
                          <StatsPanelValue>
                            {Math.floor((Date.now() - tradeStartTimeRef.current.getTime()) / 1000)}s
                          </StatsPanelValue>
                        </StatsPanelRow>
                        <StatsPanelRow>
                          <StatsPanelLabel>Highest P&L</StatsPanelLabel>
                          <StatsPanelValue $positive>{highestPNL >= 0 ? '+' : ''}{formatCurrency(highestPNL)}</StatsPanelValue>
                        </StatsPanelRow>
                        <StatsPanelRow>
                          <StatsPanelLabel>Lowest P&L</StatsPanelLabel>
                          <StatsPanelValue $negative>{lowestPNL >= 0 ? '+' : ''}{formatCurrency(lowestPNL)}</StatsPanelValue>
                        </StatsPanelRow>
                        <StatsPanelRow>
                          <StatsPanelLabel>Volatility</StatsPanelLabel>
                          <VolatilityBar $level={Math.min(volatility / 5, 1)} />
                        </StatsPanelRow>
                        <StatsPanelRow>
                          <StatsPanelLabel>Position</StatsPanelLabel>
                          <StatsPanelValue>{formatCurrency(currentPrincipal)}</StatsPanelValue>
                        </StatsPanelRow>
                      </StatsPanel>
                    )}
                  </AnimatePresence>
                  
                  {/* CENTER - PNL Display */}
                  <CenterPNL>
                    <PNLDisplay $isProfitable={isProfitable}>
                      <BigPNL $isProfitable={isProfitable}>
                        {currentPNL >= 0 ? '+' : ''}${Math.abs(currentPNL).toFixed(2)}
                      </BigPNL>
                      <PNLMeta>
                        <StatusPill $isProfitable={isProfitable}>
                          <StatusDotSmall $isProfitable={isProfitable} />
                          {isProfitable ? 'WINNING' : 'LOSING'}
                        </StatusPill>
                        <PercentBadge $isProfitable={isProfitable}>
                          {isProfitable ? '↗' : '↘'} {currentPNLPercent >= 0 ? '+' : ''}{currentPNLPercent.toFixed(1)}%
                        </PercentBadge>
                        <LivePill>LIVE</LivePill>
                      </PNLMeta>
                      <PositionInfo>
                        Position: <span>${currentPrincipal.toFixed(2)}</span>
                      </PositionInfo>
                    </PNLDisplay>
                  </CenterPNL>
                  
                  {/* BOTTOM BAR - Actions stacked vertically (hidden in cinematic mode) */}
                  {!isClosing && !cinematicMode && (
                    <BottomBar>
                      <ActionStack>
                        {/* Top row - Add and Sell buttons */}
                        <ModifyRow>
                          <ModifyBtn
                          $variant="green"
                          onClick={canDouble ? doubleDown : undefined}
                          disabled={!canDouble}
                          as={motion.button}
                            whileTap={canDouble ? { scale: 0.97 } : undefined}
                        >
                            {isAddingToPosition ? <Spinner $small /> : (
                            <>
                                <span>+</span>
                                {formatCurrency(betAmount)}
                            </>
                          )}
                          </ModifyBtn>
                          <ModifyBtn
                          $variant="red"
                          onClick={canSellHalf ? sellHalf : undefined}
                          disabled={!canSellHalf}
                          as={motion.button}
                            whileTap={canSellHalf ? { scale: 0.97 } : undefined}
                        >
                            {isSellingHalf ? <Spinner $small /> : (
                            <>
                                <span>😈</span>
                                50%
                            </>
                          )}
                          </ModifyBtn>
                        </ModifyRow>
                      
                        {/* Bottom - Close button */}
                        <CloseBtn
                        onClick={handleClose}
                        $isProfitable={isProfitable}
                        as={motion.button}
                        whileTap={{ scale: 0.98 }}
                      >
                          <CloseBtnMain>
                            CLOSE FOR <span>{isProfitable ? '+' : ''}{formatCurrency(currentPNL)}</span>
                          </CloseBtnMain>
                          <CloseBtnSub>return {formatCurrency(currentPrincipal + currentPNL)}</CloseBtnSub>
                        </CloseBtn>
                      </ActionStack>
                      <ScreenshotHint>
                        <CameraIcon>📷</CameraIcon>
                        <span>or screenshot to close</span>
                      </ScreenshotHint>
                    </BottomBar>
                  )}
                </>
              )}
            </FullscreenTradeView>
          ) : isSpinning ? (
            // Spinning view
            <SpinningLayout>
              <StakeDisplay>
                <StakeLabel>STAKE</StakeLabel>
                <StakeValue>{formatCurrency(betAmount)}</StakeValue>
              </StakeDisplay>
              
              <SlotCard>
                <LiveIndicator>
                  <LiveDot />
                  LIVE MARKET
                </LiveIndicator>
                <SlotMachine />
              </SlotCard>
              
              <SpinStatus>
                <Spinner />
                <span>LOCKING POSITION...</span>
              </SpinStatus>
            </SpinningLayout>
          ) : (
            // Idle view - Ready to spin
            <IdleLayout>
              <SlotCard>
                <LiveIndicator>
                  <LiveDot />
                  LIVE MARKET
                </LiveIndicator>
                <SlotMachine />
                <HowItWorks>
                  <span>❓</span>
                  How it works
                </HowItWorks>
              </SlotCard>
              
              <BetControls />
            </IdleLayout>
          )}
        </GameContainer>
      </MainContent>
      
      {/* Share Card Modal */}
      <AnimatePresence>
        {showShareCard && shareCardData && (
          <ShareCard
            asset={shareCardData.asset}
            direction={shareCardData.direction}
            leverage={shareCardData.leverage}
            entryPrice={shareCardData.entryPrice}
            exitPrice={shareCardData.exitPrice || undefined}
            positionSize={shareCardData.positionSize}
            pnlAmount={shareCardData.pnlAmount}
            pnlPercent={shareCardData.pnlPercent}
            duration={shareCardData.duration}
            username="@HitTrader"
            isLive={false}
            onClose={() => {
              setShowShareCard(false);
              setShareCardData(null);
            }}
          />
        )}
      </AnimatePresence>
    </AppContainer>
  );
}

// ============ Styled Components ============

const AppContainer = styled.div`
  display: flex;
  min-height: 100vh;
  width: 100%;
`;

const MainContent = styled.main`
  flex: 1;
  display: flex;
  flex-direction: column;
  position: relative;
  overflow: hidden;
`;

// Background layers - matches iOS PremiumBackground
const Background = styled.div`
  position: fixed;
  inset: 0;
  z-index: 0;
`;

const BackgroundImage = styled.div`
  position: absolute;
  inset: -50px;
  background-image: url('/assets/login-gradient.png');
  background-size: cover;
  background-position: center;
`;

const BackgroundOverlay = styled.div`
  position: absolute;
  inset: 0;
  background: linear-gradient(
    180deg,
    rgba(0, 0, 0, 0.5) 0%,
    rgba(0, 0, 0, 0.2) 40%,
    rgba(0, 0, 0, 0.3) 100%
  );
`;

const BackgroundVignette = styled.div`
  position: absolute;
  inset: 0;
  background: radial-gradient(
    ellipse at center 40%,
    transparent 0%,
    rgba(0, 0, 0, 0.4) 100%
  );
`;

// Top bar with logo
const TopBar = styled.div`
  position: fixed;
  top: ${theme.spacing.xl};
  right: ${theme.spacing.xl};
  z-index: 50;
`;

const LogoBadge = styled.div`
  display: flex;
  align-items: center;
  padding: ${theme.spacing.sm} ${theme.spacing.md};
  background: rgba(0, 0, 0, 0.5);
  backdrop-filter: blur(20px);
  -webkit-backdrop-filter: blur(20px);
  border-radius: ${theme.radii.small};
  border: 1px solid ${theme.colors.border};
  
  img {
    height: 24px;
    width: auto;
  }
`;

// Main game container
const GameContainer = styled.div`
  position: relative;
  z-index: 1;
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: ${theme.spacing.lg};
  min-height: 100vh;
  max-height: 100vh;
  overflow: hidden;
  
  @media (min-width: ${theme.breakpoints.lg}) {
    padding: ${theme.spacing.xl};
  }
`;

// ============ Idle State ============

const IdleLayout = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.xl};
  width: 100%;
  max-width: 900px;
`;

const SlotCard = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.md};
  padding: ${theme.spacing.xl} ${theme.spacing['2xl']};
  background: rgba(255, 255, 255, 0.08);
  backdrop-filter: blur(30px);
  -webkit-backdrop-filter: blur(30px);
  border-radius: ${theme.radii['2xl']};
  border: 1px solid rgba(255, 255, 255, 0.12);
  box-shadow: 
    0 8px 60px rgba(0, 0, 0, 0.4),
    0 2px 4px rgba(0, 0, 0, 0.2),
    inset 0 1px 0 rgba(255, 255, 255, 0.15);
`;

const LiveIndicator = styled.div`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.sm};
  font-size: 10px;
  font-weight: 900;
  letter-spacing: 2px;
  color: ${theme.colors.textSecondary};
`;

const pulseAnimation = keyframes`
  0%, 100% { transform: scale(1); opacity: 1; }
  50% { transform: scale(1.3); opacity: 0.6; }
`;

const LiveDot = styled.div`
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: #ff4444;
  animation: ${pulseAnimation} 2s ease-in-out infinite;
`;

const HowItWorks = styled.button`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.sm};
  font-size: 12px;
  font-weight: 600;
  color: ${theme.colors.textMuted};
  margin-top: ${theme.spacing.md};
  
  &:hover {
    color: ${theme.colors.textSecondary};
  }
`;

// ============ Spinning State ============

const SpinningLayout = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing['2xl']};
`;

const StakeDisplay = styled.div`
  text-align: center;
`;

const StakeLabel = styled.div`
  font-size: ${theme.fontSizes.xs};
  font-weight: ${theme.fontWeights.black};
  letter-spacing: 2px;
  color: ${theme.colors.textMuted};
  margin-bottom: ${theme.spacing.xs};
`;

const StakeValue = styled.div`
  font-family: ${theme.fonts.display};
  font-size: 72px;
  font-weight: ${theme.fontWeights.black};
  letter-spacing: -0.03em;
  color: white;
  text-shadow: 0 0 50px rgba(255, 255, 255, 0.4);
`;

const SpinStatus = styled.div`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.md};
  font-size: ${theme.fontSizes.sm};
  font-weight: ${theme.fontWeights.bold};
  letter-spacing: 1px;
  color: ${theme.colors.textSecondary};
`;

// ============ Active Trade State - IMMERSIVE FULLSCREEN ============

// Screen shake animation
const shakeAnimation = keyframes`
  0%, 100% { transform: translate(0, 0); }
  25% { transform: translate(-4px, 2px); }
  50% { transform: translate(4px, -2px); }
  75% { transform: translate(-2px, 4px); }
`;

const FullscreenTradeView = styled.div<{ $shake?: number; $cinematic?: boolean }>`
  position: fixed;
  inset: 0;
  display: flex;
  flex-direction: column;
  z-index: 10;
  overflow: hidden;
  animation: ${props => props.$shake && props.$shake > 0 ? shakeAnimation : 'none'} 0.1s ease-in-out;
  animation-iteration-count: ${props => Math.ceil((props.$shake || 0) / 2)};
`;

// Volatility heatmap background
const heatmapPulse = keyframes`
  0%, 100% { opacity: 0.3; }
  50% { opacity: 0.6; }
`;

const VolatilityHeatmap = styled.div<{ $volatility: number; $isProfitable: boolean }>`
  position: absolute;
  inset: 0;
  z-index: 0;
  pointer-events: none;
  background: ${props => {
    const intensity = Math.min(props.$volatility / 10, 1);
    const color = props.$isProfitable ? '51, 242, 128' : '255, 89, 89';
    return `
      radial-gradient(ellipse 100% 80% at 20% 30%, rgba(${color}, ${0.05 * intensity}) 0%, transparent 50%),
      radial-gradient(ellipse 80% 100% at 80% 70%, rgba(${color}, ${0.04 * intensity}) 0%, transparent 50%),
      radial-gradient(ellipse 60% 60% at 50% 50%, rgba(${color}, ${0.03 * intensity}) 0%, transparent 60%)
    `;
  }};
  animation: ${heatmapPulse} ${props => Math.max(0.5, 3 - props.$volatility / 5)}s ease-in-out infinite;
  transition: background 0.5s ease;
`;

// 3D Parallax layers
const ParallaxLayer = styled.div<{ $depth: number; $offset: number }>`
  position: absolute;
  inset: -10%;
  z-index: 0;
  pointer-events: none;
  background: ${props => `
    radial-gradient(
      ellipse ${60 + props.$depth * 10}% ${40 + props.$depth * 10}% at ${50 + props.$offset}% ${50 + props.$offset * 0.5}%,
      rgba(255, 255, 255, ${0.01 / props.$depth}) 0%,
      transparent 70%
    )
  `};
  transform: translateZ(${props => -props.$depth * 50}px) scale(${props => 1 + props.$depth * 0.1});
  transition: transform 0.3s ease-out;
`;

// Milestone celebration
const confettiAnimation = keyframes`
  0% { transform: translateY(0) rotate(0deg); opacity: 1; }
  100% { transform: translateY(100vh) rotate(720deg); opacity: 0; }
`;

const MilestoneCelebration = styled(motion.div)`
  position: fixed;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  z-index: 1000;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 12px;
  padding: 40px 60px;
  background: rgba(0, 0, 0, 0.9);
  backdrop-filter: blur(30px);
  border-radius: 24px;
  border: 2px solid ${theme.colors.accentGreen};
  box-shadow: 
    0 0 60px ${theme.colors.accentGreen}50,
    0 0 120px ${theme.colors.accentGreen}30;
`;

const MilestoneIcon = styled.div`
  font-size: 64px;
  animation: ${keyframes`
    0%, 100% { transform: scale(1) rotate(0deg); }
    25% { transform: scale(1.2) rotate(-10deg); }
    75% { transform: scale(1.2) rotate(10deg); }
  `} 0.5s ease-in-out infinite;
`;

const MilestoneText = styled.div`
  font-family: ${theme.fonts.display};
  font-size: 72px;
  font-weight: 900;
  color: ${theme.colors.accentGreen};
  text-shadow: 0 0 40px ${theme.colors.accentGreen};
`;

const MilestoneSubtext = styled.div`
  font-size: 14px;
  font-weight: 900;
  letter-spacing: 3px;
  color: rgba(255, 255, 255, 0.7);
`;

const MilestoneConfetti = styled.div`
  position: absolute;
  inset: 0;
  pointer-events: none;
  overflow: hidden;
  
  &::before, &::after {
    content: '🎊';
    position: absolute;
    font-size: 24px;
    animation: ${confettiAnimation} 2s linear infinite;
  }
  
  &::before {
    left: 20%;
    animation-delay: 0s;
  }
  
  &::after {
    right: 20%;
    animation-delay: 0.5s;
  }
`;

// Mode toggle buttons
const ModeToggles = styled.div<{ $cinematic?: boolean }>`
  position: absolute;
  top: ${props => props.$cinematic ? '20px' : '100px'};
  left: 20px;
  z-index: 20;
  display: flex;
  flex-direction: column;
  gap: 8px;
`;

const ModeButton = styled.button<{ $active?: boolean }>`
  width: 44px;
  height: 44px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 20px;
  background: ${props => props.$active 
    ? 'rgba(255, 255, 255, 0.15)' 
    : 'rgba(0, 0, 0, 0.4)'
  };
  backdrop-filter: blur(10px);
  border: 1px solid ${props => props.$active 
    ? 'rgba(255, 255, 255, 0.3)' 
    : 'rgba(255, 255, 255, 0.1)'
  };
  border-radius: 12px;
  cursor: pointer;
  transition: all 0.2s ease;
  
  &:hover {
    background: rgba(255, 255, 255, 0.2);
    transform: scale(1.05);
  }
`;

// Stats Panel
const StatsPanel = styled(motion.div)`
  position: absolute;
  top: 160px;
  left: 20px;
  z-index: 15;
  width: 200px;
  padding: 16px;
  background: rgba(0, 0, 0, 0.6);
  backdrop-filter: blur(20px);
  border-radius: 16px;
  border: 1px solid rgba(255, 255, 255, 0.1);
`;

const StatsPanelTitle = styled.div`
  font-size: 10px;
  font-weight: 900;
  letter-spacing: 2px;
  color: rgba(255, 255, 255, 0.5);
  margin-bottom: 12px;
  padding-bottom: 8px;
  border-bottom: 1px solid rgba(255, 255, 255, 0.1);
`;

const StatsPanelRow = styled.div`
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 10px;
  
  &:last-child {
    margin-bottom: 0;
  }
`;

const StatsPanelLabel = styled.div`
  font-size: 11px;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.5);
`;

const StatsPanelValue = styled.div<{ $positive?: boolean; $negative?: boolean }>`
  font-size: 13px;
  font-weight: 800;
  color: ${props => 
    props.$positive ? theme.colors.accentGreen : 
    props.$negative ? theme.colors.accentRed : 
    'white'
  };
`;

const VolatilityBar = styled.div<{ $level: number }>`
  width: 60px;
  height: 6px;
  background: rgba(255, 255, 255, 0.1);
  border-radius: 3px;
  overflow: hidden;
  
  &::after {
    content: '';
    display: block;
    width: ${props => props.$level * 100}%;
    height: 100%;
    background: ${props => {
      if (props.$level < 0.3) return theme.colors.accentGreen;
      if (props.$level < 0.6) return '#FFA500';
      return theme.colors.accentRed;
    }};
    border-radius: 3px;
    transition: width 0.3s ease, background 0.3s ease;
  }
`;

const ChartBackground = styled.div`
  position: absolute;
  inset: 0;
  z-index: 0;
`;

// Dynamic vignette that glows based on P&L
const vignetteAnimation = keyframes`
  0%, 100% { opacity: 0.6; }
  50% { opacity: 0.9; }
`;

const DynamicVignette = styled.div<{ $isProfitable: boolean; $intensity: number }>`
  position: absolute;
  inset: 0;
  z-index: 1;
  pointer-events: none;
  background: radial-gradient(
    ellipse 80% 60% at 50% 50%,
    transparent 30%,
    ${props => props.$isProfitable 
      ? `rgba(51, 242, 128, ${0.15 * props.$intensity})` 
      : `rgba(255, 89, 89, ${0.15 * props.$intensity})`
    } 100%
  );
  animation: ${vignetteAnimation} 3s ease-in-out infinite;
`;

// Animated gradient overlay
const gradientShift = keyframes`
  0% { transform: translate(0, 0) rotate(0deg); }
  50% { transform: translate(-2%, 2%) rotate(1deg); }
  100% { transform: translate(0, 0) rotate(0deg); }
`;

const AnimatedGradientOverlay = styled.div<{ $isProfitable: boolean }>`
  position: absolute;
  inset: -20%;
  z-index: 0;
  pointer-events: none;
  background: ${props => props.$isProfitable 
    ? `radial-gradient(ellipse at 30% 20%, rgba(51, 242, 128, 0.08) 0%, transparent 50%),
       radial-gradient(ellipse at 70% 80%, rgba(51, 242, 128, 0.05) 0%, transparent 40%)`
    : `radial-gradient(ellipse at 30% 20%, rgba(255, 89, 89, 0.08) 0%, transparent 50%),
       radial-gradient(ellipse at 70% 80%, rgba(255, 89, 89, 0.05) 0%, transparent 40%)`
  };
  animation: ${gradientShift} 8s ease-in-out infinite;
`;

// Particle system for winning state
const particleFloat = keyframes`
  0% {
    transform: translateY(100vh) scale(0);
    opacity: 0;
  }
  10% {
    opacity: 1;
  }
  90% {
    opacity: 1;
  }
  100% {
    transform: translateY(-20vh) scale(1);
    opacity: 0;
  }
`;

const particleGlow = keyframes`
  0%, 100% { filter: brightness(1); }
  50% { filter: brightness(1.5); }
`;

const WinParticles = styled.div`
  position: absolute;
  inset: 0;
  z-index: 2;
  pointer-events: none;
  overflow: hidden;
  
  &::before, &::after {
    content: '';
    position: absolute;
    width: 4px;
    height: 4px;
    background: ${theme.colors.accentGreen};
    border-radius: 50%;
    box-shadow: 
      0 0 10px ${theme.colors.accentGreen},
      0 0 20px ${theme.colors.accentGreen}40;
    animation: ${particleFloat} 4s ease-out infinite, ${particleGlow} 2s ease-in-out infinite;
  }
  
  &::before {
    left: 20%;
    animation-delay: 0s;
  }
  
  &::after {
    left: 80%;
    animation-delay: 2s;
  }
  
  /* Additional particles via box-shadow trick */
  background-image: 
    radial-gradient(circle at 10% 50%, ${theme.colors.accentGreen}40 2px, transparent 2px),
    radial-gradient(circle at 30% 70%, ${theme.colors.accentGreen}30 1px, transparent 1px),
    radial-gradient(circle at 50% 30%, ${theme.colors.accentGreen}50 2px, transparent 2px),
    radial-gradient(circle at 70% 60%, ${theme.colors.accentGreen}40 1px, transparent 1px),
    radial-gradient(circle at 90% 40%, ${theme.colors.accentGreen}30 2px, transparent 2px);
  background-size: 100% 100%;
  animation: ${particleFloat} 6s linear infinite;
`;

const ClosingOverlay = styled(motion.div)`
  position: absolute;
  inset: 0;
  z-index: 100;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: ${theme.spacing.lg};
  background: rgba(0, 0, 0, 0.7);
  backdrop-filter: blur(8px);
  font-size: 16px;
  font-weight: 800;
  letter-spacing: 2px;
  color: white;
`;

const RecapOverlay = styled.div`
  position: absolute;
  inset: 0;
  z-index: 50;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.6);
  backdrop-filter: blur(12px);
`;

// TOP STRIP (Trade View) - Centered slots with balance below logo
const TopStrip = styled.div`
  position: relative;
  z-index: 10;
  display: flex;
  align-items: flex-start;
  justify-content: center;
  padding: 16px 28px;
  background: linear-gradient(180deg, rgba(0,0,0,0.4) 0%, transparent 100%);
`;

const TopStripCenter = styled.div`
  display: flex;
  justify-content: center;
`;

const TopStripBalance = styled.div`
  position: absolute;
  top: 70px;
  right: 28px;
  text-align: right;
`;

const CompactSlots = styled.div`
  transform: scale(0.85);
  transform-origin: center top;
`;

const StatBox = styled.div`
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 2px;
`;

const StatBoxLabel = styled.div`
  font-size: 10px;
  font-weight: 700;
  letter-spacing: 1px;
  color: rgba(255, 255, 255, 0.4);
`;

const StatBoxValue = styled.div<{ $highlight?: boolean }>`
  font-size: 18px;
  font-weight: 900;
  color: ${props => props.$highlight ? theme.colors.accentGreen : 'white'};
`;

// CENTER PNL - Positioned in middle of screen
const CenterPNL = styled.div`
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -70%);
  z-index: 5;
  pointer-events: none;
`;

const PNLDisplay = styled.div<{ $isProfitable: boolean }>`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 12px;
`;

// Breathing glow animation for PNL
const pnlBreathing = keyframes`
  0%, 100% { 
    text-shadow: 0 0 40px currentColor;
    transform: scale(1);
  }
  50% { 
    text-shadow: 0 0 80px currentColor, 0 0 120px currentColor;
    transform: scale(1.02);
  }
`;

const pnlPulse = keyframes`
  0%, 100% { opacity: 0.6; }
  50% { opacity: 1; }
`;

const BigPNL = styled.div<{ $isProfitable: boolean }>`
  font-family: ${theme.fonts.display};
  font-size: 80px;
  font-weight: 900;
  letter-spacing: -0.03em;
  color: ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed};
  text-shadow: 0 0 60px ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed}80;
  line-height: 1;
  animation: ${pnlBreathing} 3s ease-in-out infinite;
  
  /* Glow backdrop */
  position: relative;
  
  &::before {
    content: attr(data-value);
    position: absolute;
    inset: 0;
    color: transparent;
    background: ${props => props.$isProfitable 
      ? `radial-gradient(ellipse at 50% 50%, ${theme.colors.accentGreen}30 0%, transparent 70%)`
      : `radial-gradient(ellipse at 50% 50%, ${theme.colors.accentRed}30 0%, transparent 70%)`
    };
    filter: blur(30px);
    animation: ${pnlPulse} 2s ease-in-out infinite;
    z-index: -1;
  }
`;

const PNLMeta = styled.div`
  display: flex;
  align-items: center;
  gap: 12px;
`;

const StatusPill = styled.div<{ $isProfitable: boolean }>`
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 6px 14px;
  background: ${props => props.$isProfitable ? 'rgba(51, 242, 128, 0.2)' : 'rgba(255, 89, 89, 0.2)'};
  border: 1px solid ${props => props.$isProfitable ? 'rgba(51, 242, 128, 0.4)' : 'rgba(255, 89, 89, 0.4)'};
  border-radius: 999px;
  font-size: 11px;
  font-weight: 900;
  letter-spacing: 1px;
  color: ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed};
`;

const StatusDotSmall = styled.div<{ $isProfitable: boolean }>`
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed};
  box-shadow: 0 0 8px ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed};
`;

const PercentBadge = styled.div<{ $isProfitable: boolean }>`
  padding: 6px 14px;
  background: ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed};
  border-radius: 999px;
  font-size: 13px;
  font-weight: 900;
  color: ${props => props.$isProfitable ? '#000' : '#fff'};
`;

const LivePill = styled.div`
  padding: 6px 12px;
  background: rgba(255, 255, 255, 0.1);
  border-radius: 6px;
  font-size: 10px;
  font-weight: 900;
  letter-spacing: 1px;
  color: rgba(255, 255, 255, 0.5);
`;

const PositionInfo = styled.div`
  font-size: 14px;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.5);
  margin-top: 4px;
  
  span {
    color: ${theme.colors.accentGreen};
    font-weight: 800;
  }
`;

// BOTTOM BAR
const BottomBar = styled.div`
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  z-index: 10;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 12px;
  padding: 20px 32px 28px;
  background: linear-gradient(0deg, rgba(0,0,0,0.5) 0%, transparent 100%);
`;

const ActionStack = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 10px;
  width: 100%;
  max-width: 500px;
`;

const ModifyRow = styled.div`
  display: flex;
  gap: 12px;
  width: 100%;
`;

// Premium glassmorphism button animation
const buttonShine = keyframes`
  0% { left: -100%; }
  100% { left: 200%; }
`;

const borderGlow = keyframes`
  0%, 100% { opacity: 0.5; }
  50% { opacity: 1; }
`;

const ModifyBtn = styled.button<{ $variant: 'green' | 'red' }>`
  flex: 1;
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  padding: 16px 24px;
  background: ${props => props.$variant === 'green' 
    ? `linear-gradient(135deg, ${theme.colors.accentGreen} 0%, ${theme.colors.accentGreen}dd 100%)`
    : `linear-gradient(135deg, ${theme.colors.accentRed} 0%, ${theme.colors.accentRed}dd 100%)`
  };
  border-radius: 14px;
  font-size: 17px;
  font-weight: 900;
  color: ${props => props.$variant === 'green' ? '#000' : '#fff'};
  opacity: ${props => props.disabled ? 0.4 : 1};
  cursor: ${props => props.disabled ? 'not-allowed' : 'pointer'};
  overflow: hidden;
  box-shadow: 
    0 4px 15px ${props => props.$variant === 'green' ? theme.colors.accentGreen : theme.colors.accentRed}40,
    inset 0 1px 0 rgba(255, 255, 255, 0.2),
    inset 0 -1px 0 rgba(0, 0, 0, 0.1);
  transition: all 0.2s ease;
  
  span {
    font-size: 20px;
  }
  
  /* Shine effect on hover */
  &::before {
    content: '';
    position: absolute;
    top: 0;
    left: -100%;
    width: 50%;
    height: 100%;
    background: linear-gradient(
      90deg,
      transparent,
      rgba(255, 255, 255, 0.3),
      transparent
    );
    transform: skewX(-20deg);
    transition: none;
  }
  
  &:hover:not(:disabled)::before {
    animation: ${buttonShine} 0.6s ease;
  }
  
  &:hover:not(:disabled) {
    transform: translateY(-2px);
    box-shadow: 
      0 6px 25px ${props => props.$variant === 'green' ? theme.colors.accentGreen : theme.colors.accentRed}50,
      inset 0 1px 0 rgba(255, 255, 255, 0.3),
      inset 0 -1px 0 rgba(0, 0, 0, 0.1);
  }
  
  &:active:not(:disabled) {
    transform: translateY(0);
  }
`;

const CloseBtn = styled.button<{ $isProfitable: boolean }>`
  width: 100%;
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 20px 32px;
  background: rgba(255, 255, 255, 0.05);
  backdrop-filter: blur(20px);
  border: 2px solid transparent;
  border-radius: 16px;
  cursor: pointer;
  overflow: hidden;
  transition: all 0.2s ease;
  
  /* Animated gradient border */
  &::before {
    content: '';
    position: absolute;
    inset: -2px;
    border-radius: 18px;
    padding: 2px;
    background: ${props => props.$isProfitable 
      ? `linear-gradient(90deg, ${theme.colors.accentGreen}, ${theme.colors.accentGreen}80, ${theme.colors.accentGreen})`
      : `linear-gradient(90deg, ${theme.colors.accentRed}, ${theme.colors.accentRed}80, ${theme.colors.accentRed})`
    };
    -webkit-mask: linear-gradient(#fff 0 0) content-box, linear-gradient(#fff 0 0);
    -webkit-mask-composite: xor;
    mask-composite: exclude;
    animation: ${borderGlow} 2s ease-in-out infinite;
  }
  
  /* Inner glow */
  &::after {
    content: '';
    position: absolute;
    inset: 0;
    border-radius: 14px;
    background: ${props => props.$isProfitable 
      ? `radial-gradient(ellipse at 50% 0%, ${theme.colors.accentGreen}15 0%, transparent 70%)`
      : `radial-gradient(ellipse at 50% 0%, ${theme.colors.accentRed}15 0%, transparent 70%)`
    };
    pointer-events: none;
  }
  
  &:hover {
    background: rgba(255, 255, 255, 0.08);
    transform: translateY(-2px);
    box-shadow: 0 8px 30px ${props => props.$isProfitable ? theme.colors.accentGreen : theme.colors.accentRed}20;
  }
  
  &:active {
    transform: translateY(0);
  }
`;

const CloseBtnMain = styled.div`
  position: relative;
  z-index: 1;
  font-size: 18px;
  font-weight: 800;
  color: white;
  letter-spacing: 0.5px;
  
  span {
    color: ${theme.colors.accentGreen};
    text-shadow: 0 0 20px ${theme.colors.accentGreen}60;
  }
`;

const CloseBtnSub = styled.div`
  position: relative;
  z-index: 1;
  font-size: 13px;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.5);
`;

const HitButton = styled.button<{ $variant: 'green' | 'red' }>`
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: ${theme.spacing.md};
  padding: 18px ${theme.spacing.xl};
  background: ${props => props.$variant === 'green' 
    ? theme.colors.accentGreen 
    : theme.colors.accentRed
  };
  border-radius: 16px;
  opacity: ${props => props.disabled ? 0.5 : 1};
  cursor: ${props => props.disabled ? 'not-allowed' : 'pointer'};
  box-shadow: ${props => `0 6px 24px ${
    props.$variant === 'green' 
      ? theme.colors.accentGreen 
      : theme.colors.accentRed
  }50`};
  transition: transform 0.15s ease, box-shadow 0.15s ease;
  
  &:hover:not(:disabled) {
    box-shadow: ${props => `0 8px 32px ${
      props.$variant === 'green' 
        ? theme.colors.accentGreen 
        : theme.colors.accentRed
    }60`};
  }
`;

const HitButtonIcon = styled.span`
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
`;

const HitButtonEmoji = styled.span`
  font-size: 20px;
`;

const HitButtonLabel = styled.span`
  font-family: ${theme.fonts.display};
  font-size: 18px;
  font-weight: 900;
  color: white;
  text-shadow: 0 1px 2px rgba(0, 0, 0, 0.3);
`;

const CloseButton = styled.button<{ $isProfitable: boolean }>`
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 4px;
  width: 100%;
  padding: 20px ${theme.spacing.xl};
  background: rgba(0, 0, 0, 0.4);
  backdrop-filter: blur(16px);
  border-radius: 16px;
  border: 2px solid ${props => props.$isProfitable 
    ? theme.colors.accentGreen 
    : theme.colors.accentRed
  };
  transition: all 0.15s ease;
  
  &:hover {
    background: rgba(0, 0, 0, 0.5);
    border-color: ${props => props.$isProfitable 
      ? theme.colors.accentGreen 
      : theme.colors.accentRed
    };
    box-shadow: 0 0 24px ${props => props.$isProfitable 
      ? theme.colors.accentGreen 
      : theme.colors.accentRed
    }30;
  }
`;

const CloseButtonText = styled.div`
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 16px;
  font-weight: 900;
  color: white;
  letter-spacing: 0.5px;
`;

const CloseButtonPNL = styled.span<{ $isProfitable: boolean }>`
  color: ${props => props.$isProfitable 
    ? theme.colors.accentGreen 
    : theme.colors.accentRed
  };
`;

const CloseButtonReturn = styled.span`
  font-size: 13px;
  font-weight: 500;
  color: ${theme.colors.textMuted};
`;

const ScreenshotHint = styled.div`
  display: flex;
  align-items: center;
  justify-content: center;
  gap: ${theme.spacing.sm};
  font-size: 13px;
  font-weight: 500;
  color: ${theme.colors.textMuted};
  margin-top: ${theme.spacing.sm};
`;

const CameraIcon = styled.span`
  font-size: 14px;
  opacity: 0.7;
`;

// ============ Recap State ============

const RecapSection = styled.div`
  width: 100%;
  display: flex;
  justify-content: center;
`;

const RecapCard = styled.div`
  text-align: center;
  padding: ${theme.spacing['3xl']};
  background: rgba(0, 0, 0, 0.4);
  backdrop-filter: blur(24px);
  border-radius: ${theme.radii['2xl']};
  border: 1px solid ${theme.colors.border};
`;

const RecapEmoji = styled.div`
  font-size: 64px;
  margin-bottom: ${theme.spacing.lg};
`;

const RecapTitle = styled.h2`
  font-size: ${theme.fontSizes['2xl']};
  font-weight: ${theme.fontWeights.bold};
  color: white;
  margin-bottom: ${theme.spacing.md};
`;

const RecapPNLWrapper = styled.div<{ $isProfitable: boolean }>`
  display: flex;
  justify-content: center;
  text-shadow: 0 0 60px ${props => props.$isProfitable 
    ? theme.colors.accentGreen 
    : theme.colors.accentRed
  }60;
  margin-bottom: ${theme.spacing.sm};
`;

const RecapSubtext = styled.div`
  font-size: ${theme.fontSizes.sm};
  color: ${theme.colors.textMuted};
  margin-bottom: ${theme.spacing.xl};
`;

const RecapActions = styled.div`
  display: flex;
  flex-direction: column;
  gap: ${theme.spacing.md};
  margin-top: ${theme.spacing.xl};
`;

// ============ Utilities ============

const spinAnimation = keyframes`
  to { transform: rotate(360deg); }
`;

const Spinner = styled.div<{ $small?: boolean }>`
  width: ${props => props.$small ? '16px' : '20px'};
  height: ${props => props.$small ? '16px' : '20px'};
  border: 2px solid rgba(255, 255, 255, 0.3);
  border-top-color: white;
  border-radius: 50%;
  animation: ${spinAnimation} 0.8s linear infinite;
`;
