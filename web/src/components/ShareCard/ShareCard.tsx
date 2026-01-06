// PNL Share Card - matches iOS TradePnLCardView
// Shareable trade card with custom background support

import { useState, useRef, useCallback } from 'react';
import { createPortal } from 'react-dom';
import styled, { keyframes } from 'styled-components';
import { motion, AnimatePresence } from 'framer-motion';
import { theme } from '../../styles/theme';
import html2canvas from 'html2canvas';

// Available backdrop images (same as iOS)
const BACKDROP_OPTIONS = [
  { id: 'pnl-backdrop-1', src: '/assets/pnl-backdrop-1.jpg' },
  { id: 'pnl-backdrop-2', src: '/assets/pnl-backdrop-2.jpg' },
  { id: 'pnl-backdrop-3', src: '/assets/pnl-backdrop-3.jpg' },
  { id: 'pnl-backdrop-4', src: '/assets/pnl-backdrop-4.png' },
  { id: 'pnl-backdrop-5', src: '/assets/pnl-backdrop-5.jpg' },
  { id: 'pnl-backdrop-6', src: '/assets/pnl-backdrop-6.jpg' },
  { id: 'pnl-backdrop-7', src: '/assets/pnl-backdrop-7.png' },
];

interface ShareCardProps {
  asset: string;
  direction: 'LONG' | 'SHORT';
  leverage: string;
  entryPrice: number;
  exitPrice?: number;
  positionSize: number;
  pnlAmount: number;
  pnlPercent: number;
  duration: number; // seconds
  username: string;
  isLive?: boolean;
  onClose: () => void;
}

export function ShareCard({
  asset,
  direction,
  leverage,
  entryPrice,
  exitPrice,
  positionSize,
  pnlAmount,
  pnlPercent,
  duration,
  username,
  isLive = false,
  onClose,
}: ShareCardProps) {
  const [selectedBackdrop, setSelectedBackdrop] = useState(0);
  const [customImage, setCustomImage] = useState<string | null>(null);
  const [isExporting, setIsExporting] = useState(false);
  const [showSuccess, setShowSuccess] = useState(false);
  const cardRef = useRef<HTMLDivElement>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const isProfitable = pnlAmount >= 0;
  const accentColor = isProfitable ? theme.colors.accentGreen : theme.colors.accentRed;
  const currentBackdrop = customImage || BACKDROP_OPTIONS[selectedBackdrop]?.src;

  // Format helpers
  const formatPrice = (price: number): string => {
    if (price >= 1000) return price.toFixed(2);
    if (price >= 1) return price.toFixed(4);
    return price.toFixed(6);
  };

  const formatDuration = (seconds: number): string => {
    const mins = Math.floor(seconds / 60);
    const secs = Math.floor(seconds % 60);
    if (mins > 0) return `${mins}m ${secs}s`;
    return `${secs}s`;
  };

  const formatPnl = (value: number): string => {
    const sign = value >= 0 ? '+' : '';
    return `${sign}$${Math.abs(value).toFixed(2)}`;
  };

  const formatPercent = (value: number): string => {
    return `${Math.abs(value).toFixed(1)}%`;
  };

  // Handle custom image upload
  const handleImageUpload = useCallback((e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (file) {
      const reader = new FileReader();
      reader.onload = (event) => {
        setCustomImage(event.target?.result as string);
      };
      reader.readAsDataURL(file);
    }
  }, []);

  // Download card as image
  const downloadCard = useCallback(async () => {
    if (!cardRef.current) return;
    
    setIsExporting(true);
    
    try {
      const canvas = await html2canvas(cardRef.current, {
        scale: 3,
        backgroundColor: '#000000',
        useCORS: true,
      });
      
      const link = document.createElement('a');
      link.download = `hit-one-${asset}-${direction}-${Date.now()}.png`;
      link.href = canvas.toDataURL('image/png');
      link.click();
      
      setShowSuccess(true);
      setTimeout(() => setShowSuccess(false), 2000);
    } catch (error) {
      console.error('Failed to export card:', error);
    }
    
    setIsExporting(false);
  }, [asset, direction]);

  // Share card (Web Share API)
  const shareCard = useCallback(async () => {
    if (!cardRef.current || !navigator.share) {
      downloadCard();
      return;
    }
    
    setIsExporting(true);
    
    try {
      const canvas = await html2canvas(cardRef.current, {
        scale: 3,
        backgroundColor: '#000000',
        useCORS: true,
      });
      
      canvas.toBlob(async (blob) => {
        if (blob) {
          const file = new File([blob], `hit-one-${asset}-trade.png`, { type: 'image/png' });
          await navigator.share({
            title: `Hit One ${isProfitable ? 'Win' : 'Loss'}: ${formatPnl(pnlAmount)}`,
            files: [file],
          });
        }
        setIsExporting(false);
      });
    } catch (error) {
      console.error('Failed to share:', error);
      setIsExporting(false);
    }
  }, [asset, pnlAmount, isProfitable, downloadCard]);
  void shareCard; // reserved for future "Share" button on web

  return createPortal(
    <Overlay
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      onClick={(e) => e.stopPropagation()}
    >
      <Container
        initial={{ scale: 0.95, opacity: 0 }}
        animate={{ scale: 1, opacity: 1 }}
        exit={{ scale: 0.95, opacity: 0 }}
        transition={theme.springs.gentle}
      >
        {/* Header */}
        <Header>
          <CloseButton onClick={onClose}>
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5">
              <path d="M18 6L6 18M6 6l12 12" />
            </svg>
          </CloseButton>
          <HeaderTitle>PnL Card</HeaderTitle>
          <PhotoButton onClick={() => fileInputRef.current?.click()}>
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
              <rect x="3" y="3" width="18" height="18" rx="2" />
              <circle cx="8.5" cy="8.5" r="1.5" />
              <path d="M21 15l-5-5L5 21" />
            </svg>
          </PhotoButton>
          <input
            ref={fileInputRef}
            type="file"
            accept="image/*"
            onChange={handleImageUpload}
            style={{ display: 'none' }}
          />
        </Header>

        {/* The Card */}
        <CardWrapper>
          <ShareableCard ref={cardRef} $accentColor={accentColor}>
            {/* Background */}
            <CardBackground $src={currentBackdrop} />
            <CardOverlay $hasImage={!!currentBackdrop} />

            {/* Content */}
            <CardContent>
              {/* Top: Logo & Username */}
              <CardHeader>
                <Logo src="/assets/logo-white.png" alt="Hit One" />
                <Username>{username}</Username>
              </CardHeader>

              {/* Trade Badges */}
              <TradeBadges>
                <TradeBadge $color="#FF9933">{isLive ? '???' : asset}</TradeBadge>
                <TradeBadge $color={isLive ? 'rgba(255,255,255,0.5)' : accentColor}>
                  {isLive ? '???' : direction}
                </TradeBadge>
                <TradeBadge $color="#FFD94D">{isLive ? '???' : leverage}</TradeBadge>
              </TradeBadges>

              {/* Hero PNL */}
              <PnlSection>
                <StatusRow>
                  {isLive && (
                    <LiveBadge>
                      <LiveDot />
                      LIVE
                    </LiveBadge>
                  )}
                  <StatusText $color={accentColor}>
                    {isLive 
                      ? (isProfitable ? 'WINNING' : 'LOSING')
                      : (isProfitable ? 'PROFIT' : 'LOSS')
                    }
                  </StatusText>
                </StatusRow>

                <PnlAmount $color={accentColor}>
                  {formatPnl(pnlAmount)}
                </PnlAmount>

                <PercentPill $isProfitable={isProfitable} $color={accentColor}>
                  <ArrowIcon $isProfitable={isProfitable}>
                    {isProfitable ? '↗' : '↘'}
                  </ArrowIcon>
                  {formatPercent(pnlPercent)}
                </PercentPill>
              </PnlSection>

              {/* Trade Details */}
              <TradeDetails>
                <DetailItem>
                  <DetailLabel>Entry</DetailLabel>
                  <DetailValue>${formatPrice(entryPrice)}</DetailValue>
                </DetailItem>
                <DetailDivider />
                <DetailItem>
                  <DetailLabel>{isLive ? 'Current' : 'Exit'}</DetailLabel>
                  <DetailValue>
                    {exitPrice ? `$${formatPrice(exitPrice)}` : '—'}
                  </DetailValue>
                </DetailItem>
                <DetailDivider />
                <DetailItem>
                  <DetailLabel>Size</DetailLabel>
                  <DetailValue>${positionSize.toFixed(2)}</DetailValue>
                </DetailItem>
              </TradeDetails>

              {/* Duration */}
              <DurationRow>
                <ClockIcon>🕐</ClockIcon>
                <DurationText>{formatDuration(duration)}</DurationText>
              </DurationRow>
            </CardContent>

            {/* Border Gradient */}
            <CardBorder $accentColor={accentColor} />
          </ShareableCard>
        </CardWrapper>

        {/* Backdrop Selector */}
        <BackdropSelector>
          {BACKDROP_OPTIONS.map((backdrop, index) => (
            <BackdropOption
              key={backdrop.id}
              $selected={selectedBackdrop === index && !customImage}
              $accentColor={accentColor}
              onClick={() => {
                setSelectedBackdrop(index);
                setCustomImage(null);
              }}
            >
              <BackdropImage src={backdrop.src} alt="" />
            </BackdropOption>
          ))}
        </BackdropSelector>

        {/* Bottom Controls */}
        <BottomControls>
          <DownloadButton onClick={downloadCard} disabled={isExporting}>
            {isExporting ? (
              <Spinner />
            ) : (
              <>
                <DownloadIcon>↓</DownloadIcon>
                Download
              </>
            )}
          </DownloadButton>
        </BottomControls>

        {/* Success Overlay */}
        <AnimatePresence>
          {showSuccess && (
            <SuccessOverlay
              initial={{ opacity: 0, scale: 0.9 }}
              animate={{ opacity: 1, scale: 1 }}
              exit={{ opacity: 0, scale: 0.9 }}
            >
              <SuccessIcon>✓</SuccessIcon>
              <SuccessText>Saved!</SuccessText>
            </SuccessOverlay>
          )}
        </AnimatePresence>
      </Container>
    </Overlay>,
    document.body
  );
}

// ============ Styled Components ============

const Overlay = styled(motion.div)`
  position: fixed;
  inset: 0;
  background: rgba(0, 0, 0, 0.9);
  backdrop-filter: blur(20px);
  z-index: 100;
  display: flex;
  align-items: center;
  justify-content: center;
`;

const Container = styled(motion.div)`
  width: 100%;
  max-width: 440px;
  max-height: 90vh;
  display: flex;
  flex-direction: column;
  padding: ${theme.spacing.lg};
`;

const Header = styled.div`
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: ${theme.spacing.lg};
`;

const CloseButton = styled.button`
  width: 44px;
  height: 44px;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.1);
  border: none;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  color: rgba(255, 255, 255, 0.7);
  transition: all 0.2s;
  
  &:hover {
    background: rgba(255, 255, 255, 0.15);
    color: white;
  }
`;

const PhotoButton = styled(CloseButton)``;

const HeaderTitle = styled.h2`
  font-size: ${theme.fontSizes.lg};
  font-weight: ${theme.fontWeights.bold};
  color: white;
  margin: 0;
`;

const CardWrapper = styled.div`
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  margin-bottom: ${theme.spacing.lg};
`;

const ShareableCard = styled.div<{ $accentColor: string }>`
  position: relative;
  width: 100%;
  max-width: 380px;
  aspect-ratio: 9 / 10;
  border-radius: 32px;
  overflow: hidden;
  box-shadow: 0 25px 50px -12px ${props => props.$accentColor}33;
`;

const CardBackground = styled.div<{ $src?: string }>`
  position: absolute;
  inset: 0;
  background: ${props => props.$src 
    ? `url(${props.$src}) center/cover no-repeat`
    : 'linear-gradient(135deg, #1a1a22 0%, #0d0d12 100%)'
  };
`;

const CardOverlay = styled.div<{ $hasImage: boolean }>`
  position: absolute;
  inset: 0;
  background: rgba(0, 0, 0, ${props => props.$hasImage ? 0.6 : 0.3});
`;

const CardContent = styled.div`
  position: relative;
  z-index: 1;
  height: 100%;
  display: flex;
  flex-direction: column;
  padding: 24px;
`;

const CardHeader = styled.div`
  display: flex;
  align-items: center;
  justify-content: space-between;
`;

const Logo = styled.img`
  height: 24px;
  width: auto;
`;

const Username = styled.span`
  font-size: 13px;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.7);
  letter-spacing: 0.5px;
`;

const TradeBadges = styled.div`
  display: flex;
  gap: 8px;
  justify-content: center;
  margin-top: 24px;
`;

const TradeBadge = styled.span<{ $color: string }>`
  font-size: 13px;
  font-weight: 700;
  color: white;
  padding: 8px 14px;
  border-radius: 999px;
  background: ${props => props.$color}40;
  border: 1px solid ${props => props.$color}80;
`;

const PnlSection = styled.div`
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 12px;
`;

const StatusRow = styled.div`
  display: flex;
  align-items: center;
  gap: 8px;
`;

const LiveBadge = styled.div`
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 11px;
  font-weight: 900;
  color: #ff4444;
  padding: 4px 10px;
  background: rgba(255, 68, 68, 0.2);
  border-radius: 999px;
  letter-spacing: 1px;
`;

const pulseAnimation = keyframes`
  0%, 100% { opacity: 1; }
  50% { opacity: 0.5; }
`;

const LiveDot = styled.div`
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: #ff4444;
  animation: ${pulseAnimation} 1.5s ease-in-out infinite;
`;

const StatusText = styled.span<{ $color: string }>`
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 3px;
  color: ${props => props.$color}cc;
`;

const PnlAmount = styled.div<{ $color: string }>`
  font-family: ${theme.fonts.display};
  font-size: 56px;
  font-weight: 900;
  color: ${props => props.$color};
  text-shadow: 0 4px 20px ${props => props.$color}80;
`;

const PercentPill = styled.div<{ $isProfitable: boolean; $color: string }>`
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 10px 20px;
  border-radius: 999px;
  background: ${props => props.$color};
  color: ${props => props.$isProfitable ? 'black' : 'white'};
  font-size: 18px;
  font-weight: 700;
`;

const ArrowIcon = styled.span<{ $isProfitable: boolean }>`
  font-size: 14px;
`;

const TradeDetails = styled.div`
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 24px;
`;

const DetailItem = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
  flex: 1;
`;

const DetailLabel = styled.span`
  font-size: 11px;
  font-weight: 500;
  color: rgba(255, 255, 255, 0.5);
`;

const DetailValue = styled.span`
  font-size: 15px;
  font-weight: 700;
  font-family: ${theme.fonts.mono};
  color: rgba(255, 255, 255, 0.9);
`;

const DetailDivider = styled.div`
  width: 1px;
  height: 40px;
  background: rgba(255, 255, 255, 0.1);
`;

const DurationRow = styled.div`
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  margin-top: 20px;
`;

const ClockIcon = styled.span`
  font-size: 12px;
  opacity: 0.4;
`;

const DurationText = styled.span`
  font-size: 13px;
  font-weight: 500;
  color: rgba(255, 255, 255, 0.5);
`;

const CardBorder = styled.div<{ $accentColor: string }>`
  position: absolute;
  inset: 0;
  border-radius: 32px;
  border: 1.5px solid transparent;
  background: linear-gradient(135deg, 
    rgba(255, 255, 255, 0.2) 0%, 
    ${props => props.$accentColor}4D 50%, 
    rgba(255, 255, 255, 0.1) 100%
  ) border-box;
  -webkit-mask: linear-gradient(#fff 0 0) padding-box, linear-gradient(#fff 0 0);
  -webkit-mask-composite: xor;
  mask-composite: exclude;
  pointer-events: none;
`;

const BackdropSelector = styled.div`
  display: flex;
  gap: 12px;
  overflow-x: auto;
  padding: ${theme.spacing.sm} 0;
  margin-bottom: ${theme.spacing.lg};
  
  &::-webkit-scrollbar {
    display: none;
  }
`;

const BackdropOption = styled.button<{ $selected: boolean; $accentColor: string }>`
  flex-shrink: 0;
  width: 60px;
  height: 80px;
  border-radius: 12px;
  overflow: hidden;
  border: 3px solid ${props => props.$selected ? props.$accentColor : 'transparent'};
  cursor: pointer;
  transition: all 0.2s;
  padding: 0;
  background: transparent;
  
  &:hover {
    transform: scale(1.05);
  }
`;

const BackdropImage = styled.img`
  width: 100%;
  height: 100%;
  object-fit: cover;
`;

const BottomControls = styled.div`
  display: flex;
  flex-direction: column;
  gap: ${theme.spacing.md};
`;

const DownloadButton = styled.button`
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 12px;
  width: 100%;
  height: 56px;
  border-radius: 999px;
  background: linear-gradient(180deg, white 0%, rgba(255, 255, 255, 0.9) 100%);
  border: none;
  color: black;
  font-size: 17px;
  font-weight: 700;
  cursor: pointer;
  transition: all 0.2s;
  box-shadow: 0 10px 20px rgba(255, 255, 255, 0.2);
  
  &:hover:not(:disabled) {
    transform: translateY(-2px);
    box-shadow: 0 15px 30px rgba(255, 255, 255, 0.25);
  }
  
  &:disabled {
    opacity: 0.7;
    cursor: not-allowed;
  }
`;

const DownloadIcon = styled.span`
  font-size: 18px;
  font-weight: 600;
`;

const spinAnimation = keyframes`
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
`;

const Spinner = styled.div`
  width: 20px;
  height: 20px;
  border: 2px solid rgba(0, 0, 0, 0.2);
  border-top-color: black;
  border-radius: 50%;
  animation: ${spinAnimation} 0.8s linear infinite;
`;

const SuccessOverlay = styled(motion.div)`
  position: absolute;
  inset: 0;
  background: rgba(0, 0, 0, 0.7);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 16px;
  border-radius: 24px;
`;

const SuccessIcon = styled.div`
  width: 56px;
  height: 56px;
  border-radius: 50%;
  background: ${theme.colors.accentGreen};
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 28px;
  color: black;
`;

const SuccessText = styled.span`
  font-size: 20px;
  font-weight: 700;
  color: white;
`;

export default ShareCard;

