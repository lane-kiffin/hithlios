// Desktop BetControls - Horizontal layout optimized for wide screens
// Matches iOS BetControls visual style

import { useState, useCallback, useEffect } from 'react';
import styled, { keyframes } from 'styled-components';
import { motion } from 'framer-motion';
import { theme } from '../../styles/theme';
import { useGameStore } from '../../stores/gameStore';

const BET_PRESETS = [10, 50, 100];
const MIN_BET = 1;

export function BetControls() {
  const { balance, betAmount, setBetAmount, isSpinning, placeBet, spinProgress } = useGameStore();
  const hasActiveTrade = useGameStore((state) => state.currentTrade !== null);
  
  const maxBet = Math.max(MIN_BET, balance);
  const [sliderValue, setSliderValue] = useState(betAmount);
  const [isHovering, setIsHovering] = useState(false);
  
  // Only allow spin when in idle state and no active trade
  const isInIdleState = spinProgress === 'idle' && !hasActiveTrade && !isSpinning;
  
  // Sync slider with bet amount
  useEffect(() => {
    setSliderValue(Math.min(betAmount, maxBet));
  }, [betAmount, maxBet]);
  
  // Clamp slider when balance changes
  useEffect(() => {
    if (sliderValue > maxBet) {
      setSliderValue(maxBet);
      setBetAmount(maxBet);
    }
  }, [maxBet, sliderValue, setBetAmount]);
  
  const handleSliderChange = useCallback((e: React.ChangeEvent<HTMLInputElement>) => {
    const value = parseFloat(e.target.value);
    setSliderValue(value);
    setBetAmount(Math.round(value));
  }, [setBetAmount]);
  
  const handlePresetClick = useCallback((amount: number) => {
    setSliderValue(amount);
    setBetAmount(amount);
  }, [setBetAmount]);
  
  const handleSpin = useCallback(() => {
    // More robust check - only spin when in true idle state
    if (isInIdleState && balance >= betAmount) {
      placeBet();
    }
  }, [isInIdleState, balance, betAmount, placeBet]);

  // Keyboard shortcut for spin - only active in idle state
  useEffect(() => {
    // Don't add listener if we're not in idle state
    if (!isInIdleState) return;
    
    const handleKeyDown = (e: KeyboardEvent) => {
      // Extra safety: check state again at event time
      const state = useGameStore.getState();
      const canSpin = state.spinProgress === 'idle' && 
                      !state.currentTrade && 
                      !state.isSpinning &&
                      state.balance >= state.betAmount;
      
      if (e.code === 'Space' && !e.repeat && canSpin) {
        e.preventDefault();
        placeBet();
      }
    };
    
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isInIdleState, placeBet]);
  
  const sliderProgress = maxBet > MIN_BET ? (sliderValue - MIN_BET) / (maxBet - MIN_BET) : 0;
  const canSpin = isInIdleState && balance >= betAmount;

  return (
    <Container>
      {/* Bet Amount Section */}
      <BetSection>
        <BetHeader>
          <BetLabel>BET AMOUNT</BetLabel>
          <BetValue>
            <span>$</span>
            <BetNumber>{Math.round(sliderValue)}</BetNumber>
          </BetValue>
        </BetHeader>
        
        {/* Slider */}
        <SliderContainer>
          <SliderTrack>
            <SliderFill style={{ width: `${sliderProgress * 100}%` }} />
            <SliderThumb style={{ left: `${sliderProgress * 100}%` }} />
            <SliderInput
              type="range"
              min={MIN_BET}
              max={maxBet}
              step={1}
              value={sliderValue}
              onChange={handleSliderChange}
            />
          </SliderTrack>
          
          <SliderMarkers>
            <MarkerLabel>$1</MarkerLabel>
            <MarkerLabel>${Math.round(maxBet)}</MarkerLabel>
          </SliderMarkers>
        </SliderContainer>
        
        {/* Preset buttons */}
        <PresetRow>
          {BET_PRESETS.map((amount) => (
            <PresetButton
              key={amount}
              $isSelected={Math.abs(betAmount - amount) < 0.01}
              $isDisabled={balance < amount}
              onClick={() => handlePresetClick(amount)}
              disabled={balance < amount}
              whileTap={{ scale: 0.95 }}
            >
              ${amount}
            </PresetButton>
          ))}
        </PresetRow>
      </BetSection>
      
      {/* Spin Button Section */}
      <SpinSection>
        <SpinButton
          onClick={handleSpin}
          disabled={!canSpin}
          $canSpin={canSpin}
          onMouseEnter={() => setIsHovering(true)}
          onMouseLeave={() => setIsHovering(false)}
          whileHover={canSpin ? { scale: 1.02 } : undefined}
          whileTap={canSpin ? { scale: 0.95 } : undefined}
        >
          {/* Glow ring */}
          {canSpin && <SpinGlow $isHovering={isHovering} />}
          
          {/* Inner button */}
          <SpinButtonInner $isSpinning={isSpinning}>
            {isSpinning ? (
              <Spinner />
            ) : (
              <SpinLogo src="/assets/spin-logo.png" alt="HIT" />
            )}
          </SpinButtonInner>
        </SpinButton>
        
        <SpinHint>
          {canSpin ? (
            <>Press <KeyboardHint>Space</KeyboardHint> to spin</>
          ) : isSpinning ? (
            'Spinning...'
          ) : hasActiveTrade ? (
            'Close position first'
          ) : (
            'Insufficient balance'
          )}
        </SpinHint>
      </SpinSection>
    </Container>
  );
}

const Container = styled.div`
  display: flex;
  align-items: center;
  justify-content: center;
  gap: ${theme.spacing['3xl']};
  width: 100%;
  max-width: 700px;
  margin: 0 auto;
`;

const BetSection = styled.div`
  flex: 1;
  max-width: 400px;
`;

const BetHeader = styled.div`
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
  margin-bottom: ${theme.spacing.lg};
`;

const BetLabel = styled.span`
  font-size: ${theme.fontSizes.xs};
  font-weight: ${theme.fontWeights.bold};
  letter-spacing: 1.5px;
  color: ${theme.colors.textMuted};
`;

const BetValue = styled.div`
  display: flex;
  align-items: baseline;
  gap: 4px;
  color: ${theme.colors.textMuted};
  
  span {
    font-family: ${theme.fonts.display};
    font-size: ${theme.fontSizes['2xl']};
    font-weight: ${theme.fontWeights.bold};
  }
`;

const BetNumber = styled.span`
  font-family: ${theme.fonts.display};
  font-size: 56px;
  font-weight: ${theme.fontWeights.black};
  color: white;
  line-height: 1;
  letter-spacing: -0.03em;
`;

const SliderContainer = styled.div`
  margin-bottom: ${theme.spacing.lg};
`;

const SliderTrack = styled.div`
  position: relative;
  height: 8px;
  background: rgba(255, 255, 255, 0.1);
  border-radius: 4px;
`;

const SliderFill = styled.div`
  position: absolute;
  left: 0;
  top: 0;
  height: 100%;
  background: linear-gradient(90deg, 
    rgba(255, 255, 255, 0.4) 0%, 
    rgba(255, 255, 255, 0.6) 100%
  );
  border-radius: 4px;
`;

const SliderThumb = styled.div`
  position: absolute;
  top: 50%;
  transform: translate(-50%, -50%);
  width: 24px;
  height: 24px;
  background: white;
  border-radius: 50%;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.4);
  pointer-events: none;
  transition: transform 0.1s ease;
  
  &:hover {
    transform: translate(-50%, -50%) scale(1.1);
  }
`;

const SliderInput = styled.input`
  position: absolute;
  inset: -10px 0;
  width: 100%;
  height: 28px;
  opacity: 0;
  cursor: pointer;
  margin: 0;
`;

const SliderMarkers = styled.div`
  display: flex;
  justify-content: space-between;
  margin-top: ${theme.spacing.xs};
`;

const MarkerLabel = styled.span`
  font-size: ${theme.fontSizes.xs};
  color: ${theme.colors.textMuted};
`;

const PresetRow = styled.div`
  display: flex;
  gap: ${theme.spacing.sm};
`;

const PresetButton = styled(motion.button)<{ $isSelected: boolean; $isDisabled: boolean }>`
  flex: 1;
  padding: ${theme.spacing.md} ${theme.spacing.lg};
  font-family: ${theme.fonts.display};
  font-size: ${theme.fontSizes.lg};
  font-weight: ${props => props.$isSelected ? theme.fontWeights.bold : theme.fontWeights.semibold};
  letter-spacing: -0.01em;
  color: ${props => props.$isDisabled 
    ? theme.colors.textDisabled 
    : props.$isSelected 
      ? 'white' 
      : theme.colors.textSecondary
  };
  background: ${props => props.$isSelected 
    ? 'rgba(255, 255, 255, 0.12)' 
    : 'rgba(255, 255, 255, 0.04)'
  };
  border: 1px solid ${props => props.$isSelected 
    ? 'rgba(255, 255, 255, 0.15)' 
    : 'rgba(255, 255, 255, 0.08)'
  };
  border-radius: ${theme.radii.medium};
  opacity: ${props => props.$isDisabled ? 0.5 : 1};
  cursor: ${props => props.$isDisabled ? 'not-allowed' : 'pointer'};
  transition: all ${theme.transitions.fast};
  
  &:hover:not(:disabled) {
    background: rgba(255, 255, 255, 0.1);
    border-color: rgba(255, 255, 255, 0.12);
  }
`;

const SpinSection = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.md};
`;

const SpinButton = styled(motion.button)<{ $canSpin: boolean }>`
  position: relative;
  width: 140px;
  height: 140px;
  border-radius: 50%;
  cursor: ${props => props.$canSpin ? 'pointer' : 'not-allowed'};
  opacity: ${props => props.$canSpin ? 1 : 0.5};
`;

const pulseAnimation = keyframes`
  0%, 100% {
    transform: scale(1);
    opacity: 0.5;
  }
  50% {
    transform: scale(1.05);
    opacity: 0.8;
  }
`;

const SpinGlow = styled.div<{ $isHovering: boolean }>`
  position: absolute;
  inset: -4px;
  border-radius: 50%;
  background: ${theme.colors.accentGreen};
  opacity: ${props => props.$isHovering ? 0.4 : 0.2};
  filter: blur(16px);
  animation: ${pulseAnimation} 2s ease-in-out infinite;
  transition: opacity ${theme.transitions.fast};
`;

const SpinButtonInner = styled.div<{ $isSpinning: boolean }>`
  position: relative;
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.6);
  backdrop-filter: blur(20px);
  -webkit-backdrop-filter: blur(20px);
  border-radius: 50%;
  border: 2px solid rgba(255, 255, 255, 0.15);
  
  /* Top shine */
  &::before {
    content: '';
    position: absolute;
    top: 0;
    left: 10%;
    right: 10%;
    height: 40%;
    background: linear-gradient(
      to bottom,
      rgba(255, 255, 255, 0.15) 0%,
      transparent 100%
    );
    border-radius: 50% 50% 30% 30%;
    pointer-events: none;
  }
`;

const SpinLogo = styled.img`
  width: 50%;
  height: auto;
  object-fit: contain;
`;

const spinAnimation = keyframes`
  to { transform: rotate(360deg); }
`;

const Spinner = styled.div`
  width: 40px;
  height: 40px;
  border: 3px solid rgba(255, 255, 255, 0.2);
  border-top-color: white;
  border-radius: 50%;
  animation: ${spinAnimation} 0.8s linear infinite;
`;

const SpinHint = styled.span`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.xs};
  font-size: ${theme.fontSizes.sm};
  font-weight: ${theme.fontWeights.medium};
  color: ${theme.colors.textMuted};
`;

const KeyboardHint = styled.kbd`
  padding: 2px 8px;
  font-size: ${theme.fontSizes.xs};
  font-family: ${theme.fonts.mono};
  background: rgba(255, 255, 255, 0.1);
  border: 1px solid rgba(255, 255, 255, 0.2);
  border-radius: 4px;
`;
