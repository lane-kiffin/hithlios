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
  const [sidebarOpen, setSidebarOpen] = useState(true);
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
            // Active trade view
            <ActiveTradeLayout>
              {/* Closing status */}
              <AnimatePresence>
                {isClosing && !isRevealing && (
                  <ClosingBanner
                    initial={{ opacity: 0, y: -20 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -20 }}
                  >
                    <Spinner />
                    <span>CLOSING POSITION...</span>
                  </ClosingBanner>
                )}
              </AnimatePresence>
              
              {/* Slots at top */}
              <SlotSection>
                <SlotMachine />
              </SlotSection>
              
              {isRevealing ? (
                // Trade recap
                <RecapSection>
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
                      <Button variant="primary" size="lg" onClick={() => {
                        console.log('🟢 Spin Again clicked');
                        resetForNewSpin();
                      }}>
                        Spin Again
                      </Button>
                      <Button 
                        variant="ghost" 
                        size="lg" 
                        onClick={(e) => {
                          e.stopPropagation();
                          e.preventDefault();
                          console.log('🔵 Share Result clicked', { currentTrade, spinProgress });
                          if (currentTrade) {
                            const state = useGameStore.getState();
                            const data = {
                              asset: currentTrade.asset,
                              direction: currentTrade.direction,
                              leverage: currentTrade.leverage,
                              entryPrice: state.entryPrice,
                              exitPrice: state.closePrice || 0,
                              positionSize: currentPrincipal,
                              pnlAmount: currentPNL + realizedPNL,
                              pnlPercent: currentPNLPercent,
                              duration: (Date.now() - tradeStartTimeRef.current.getTime()) / 1000,
                            };
                            console.log('🔵 Setting share card data:', data);
                            setShareCardData(data);
                            setShowShareCard(true);
                          } else {
                            console.log('🔴 No currentTrade available!');
                          }
                        }}
                      >
                        Share Result
                      </Button>
                    </RecapActions>
                  </RecapCard>
                </RecapSection>
              ) : (
                <>
                  {/* Combined Chart + PNL Card */}
                  <ChartSection>
                    <TradingChart
                      pnl={currentPNL}
                      betAmount={currentPrincipal}
                      tradeStartTime={currentTrade.timestamp}
                      balance={balance}
                      positionSize={currentPrincipal}
                      realizedPNL={realizedPNL}
                      markers={chartMarkers}
                      onTickUpdate={setChartTickCount}
                    />
                  </ChartSection>
                  
                  {/* Action buttons */}
                  {!isClosing && (
                    <ActionSection>
                      <PositionButtons>
                        <HitButton
                          $variant="green"
                          onClick={canDouble ? doubleDown : undefined}
                          disabled={!canDouble}
                          as={motion.button}
                          whileTap={canDouble ? { scale: 0.95 } : undefined}
                        >
                          {isAddingToPosition ? (
                            <Spinner $small />
                          ) : (
                            <>
                              <HitButtonImage src="/assets/green-hit-button.png" alt="Add" />
                              <HitButtonLabel>+{formatCurrency(betAmount)}</HitButtonLabel>
                            </>
                          )}
                        </HitButton>
                        
                        <HitButton
                          $variant="red"
                          onClick={canSellHalf ? sellHalf : undefined}
                          disabled={!canSellHalf}
                          as={motion.button}
                          whileTap={canSellHalf ? { scale: 0.95 } : undefined}
                        >
                          {isSellingHalf ? (
                            <Spinner $small />
                          ) : (
                            <>
                              <HitButtonImage src="/assets/red-hit-button.png" alt="Sell" />
                              <HitButtonLabel>−50%</HitButtonLabel>
                            </>
                          )}
                        </HitButton>
                      </PositionButtons>
                      
                      <CloseButton
                        onClick={handleClose}
                        $isProfitable={isProfitable}
                        as={motion.button}
                        whileTap={{ scale: 0.98 }}
                      >
                        <CloseIcon>✕</CloseIcon>
                        <span>CLOSE FOR {isProfitable ? '+' : ''}{formatCurrency(currentPNL)}</span>
                      </CloseButton>
                    </ActionSection>
                  )}
                </>
              )}
            </ActiveTradeLayout>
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
  padding: ${theme.spacing.xl};
  min-height: calc(100vh - 80px);
  
  @media (min-width: ${theme.breakpoints.lg}) {
    padding: ${theme.spacing['3xl']};
    min-height: 100vh;
  }
`;

// ============ Idle State ============

const IdleLayout = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing['3xl']};
  width: 100%;
  max-width: 800px;
`;

const SlotCard = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.xl};
  padding: ${theme.spacing['2xl']} ${theme.spacing.xl};
  background: rgba(255, 255, 255, 0.06);
  backdrop-filter: blur(24px);
  -webkit-backdrop-filter: blur(24px);
  border-radius: ${theme.radii['2xl']};
  border: 1px solid rgba(255, 255, 255, 0.1);
  box-shadow: 
    0 4px 40px rgba(0, 0, 0, 0.3),
    inset 0 1px 0 rgba(255, 255, 255, 0.1);
`;

const LiveIndicator = styled.div`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.sm};
  font-size: ${theme.fontSizes.xs};
  font-weight: ${theme.fontWeights.black};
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
  font-size: ${theme.fontSizes.sm};
  font-weight: ${theme.fontWeights.medium};
  color: ${theme.colors.textMuted};
  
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

// ============ Active Trade State ============

const ActiveTradeLayout = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.xl};
  width: 100%;
  max-width: 900px;
`;

const ClosingBanner = styled(motion.div)`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.md};
  padding: ${theme.spacing.md} ${theme.spacing.xl};
  background: rgba(0, 0, 0, 0.5);
  backdrop-filter: blur(12px);
  border-radius: ${theme.radii.medium};
  font-size: ${theme.fontSizes.sm};
  font-weight: ${theme.fontWeights.bold};
  letter-spacing: 1px;
  color: ${theme.colors.textMuted};
`;

const SlotSection = styled.div`
  width: 100%;
`;

const ChartSection = styled.div`
  width: 100%;
`;

const ActionSection = styled.div`
  width: 100%;
  display: flex;
  flex-direction: column;
  gap: ${theme.spacing.lg};
`;

const PositionButtons = styled.div`
  display: flex;
  gap: ${theme.spacing.md};
`;

const HitButton = styled.button<{ $variant: 'green' | 'red' }>`
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: ${theme.spacing.sm};
  padding: ${theme.spacing.lg};
  background: ${props => props.$variant === 'green' 
    ? theme.colors.accentGreen 
    : theme.colors.accentRed
  };
  border-radius: ${theme.radii.medium};
  opacity: ${props => props.disabled ? 0.5 : 1};
  cursor: ${props => props.disabled ? 'not-allowed' : 'pointer'};
  box-shadow: ${props => `0 4px 20px ${
    props.$variant === 'green' 
      ? theme.colors.accentGreen 
      : theme.colors.accentRed
  }40`};
`;

const HitButtonImage = styled.img`
  height: 32px;
  width: auto;
  filter: drop-shadow(0 2px 4px rgba(0, 0, 0, 0.3));
`;

const HitButtonLabel = styled.span`
  font-family: ${theme.fonts.display};
  font-size: ${theme.fontSizes.lg};
  font-weight: ${theme.fontWeights.black};
  color: white;
  text-shadow: 0 1px 2px rgba(0, 0, 0, 0.3);
`;

const CloseButton = styled.button<{ $isProfitable: boolean }>`
  display: flex;
  align-items: center;
  justify-content: center;
  gap: ${theme.spacing.md};
  width: 100%;
  padding: ${theme.spacing.xl};
  font-size: ${theme.fontSizes.md};
  font-weight: ${theme.fontWeights.black};
  color: white;
  background: rgba(0, 0, 0, 0.5);
  backdrop-filter: blur(12px);
  border-radius: ${theme.radii.medium};
  border: 2px solid ${props => props.$isProfitable 
    ? theme.colors.accentGreen 
    : theme.colors.accentRed
  }80;
`;

const CloseIcon = styled.span`
  font-size: ${theme.fontSizes.lg};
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
