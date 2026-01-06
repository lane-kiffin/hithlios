// Desktop SlotMachine component - matches iOS SlotMachine
// Larger reels with more space for desktop

import styled from 'styled-components';
import { SlotReel } from './SlotReel';
import { useGameStore } from '../../stores/gameStore';
import { theme } from '../../styles/theme';
import type { SpinProgress } from '../../types';

// Helper to determine if slot is locked based on progress
function isSlotLocked(slot: 'asset' | 'leverage' | 'direction', progress: SpinProgress, isRevealing: boolean): boolean {
  if (isRevealing) return false;
  
  switch (slot) {
    case 'asset':
      return ['assetLocked', 'leverageLocked', 'directionLocked', 'complete'].includes(progress);
    case 'leverage':
      return ['leverageLocked', 'directionLocked', 'complete'].includes(progress);
    case 'direction':
      return ['directionLocked', 'complete'].includes(progress);
    default:
      return false;
  }
}

// Helper to determine if slot is revealed
function isSlotRevealed(slot: 'asset' | 'leverage' | 'direction', progress: SpinProgress): boolean {
  switch (slot) {
    case 'asset':
      return ['assetRevealed', 'leverageRevealed', 'directionRevealed', 'fullyRevealed'].includes(progress);
    case 'leverage':
      return ['leverageRevealed', 'directionRevealed', 'fullyRevealed'].includes(progress);
    case 'direction':
      return ['directionRevealed', 'fullyRevealed'].includes(progress);
    default:
      return false;
  }
}

// Helper to determine if slot is spinning
function isSlotSpinning(slot: 'asset' | 'leverage' | 'direction', progress: SpinProgress, isSpinning: boolean): boolean {
  if (!isSpinning) return false;
  
  switch (slot) {
    case 'asset':
      return ['idle', 'spinning'].includes(progress);
    case 'leverage':
      return ['idle', 'spinning', 'assetLocked'].includes(progress);
    case 'direction':
      return ['idle', 'spinning', 'assetLocked', 'leverageLocked'].includes(progress);
    default:
      return false;
  }
}

export function SlotMachine() {
  const { currentTrade, spinProgress, isSpinning } = useGameStore();
  
  const isRevealing = ['revealing', 'assetRevealed', 'leverageRevealed', 'directionRevealed'].includes(spinProgress);

  return (
    <Container>
      <ReelsWrapper>
        <SlotReel
          title="ASSET"
          value={currentTrade?.asset}
          isLocked={isSlotLocked('asset', spinProgress, isRevealing)}
          isRevealed={isSlotRevealed('asset', spinProgress)}
          isSpinning={isSlotSpinning('asset', spinProgress, isSpinning)}
          accentColor={theme.colors.accentOrange}
        />
        
        <SlotReel
          title="LEVERAGE"
          value={currentTrade?.leverage}
          isLocked={isSlotLocked('leverage', spinProgress, isRevealing)}
          isRevealed={isSlotRevealed('leverage', spinProgress)}
          isSpinning={isSlotSpinning('leverage', spinProgress, isSpinning)}
          accentColor={theme.colors.accentYellow}
        />
        
        <SlotReel
          title="SIDE"
          value={currentTrade?.direction}
          isLocked={isSlotLocked('direction', spinProgress, isRevealing)}
          isRevealed={isSlotRevealed('direction', spinProgress)}
          isSpinning={isSlotSpinning('direction', spinProgress, isSpinning)}
          accentColor={theme.colors.accentBlue}
        />
      </ReelsWrapper>
    </Container>
  );
}

const Container = styled.div`
  width: 100%;
`;

const ReelsWrapper = styled.div`
  display: flex;
  gap: ${theme.layout.slotGap};
  justify-content: center;
  padding: ${theme.spacing.md};
`;
