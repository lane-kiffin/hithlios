// Collapsible Sidebar - Always toggleable on all screen sizes
// Uses white icons instead of emojis, matches iOS styling

import { useCallback } from 'react';
import styled from 'styled-components';
import { motion, AnimatePresence } from 'framer-motion';
import { usePrivy } from '@privy-io/react-auth';
import { theme } from '../../styles/theme';
import { useGameStore } from '../../stores/gameStore';
import { formatCurrency } from '../../styles/theme';

interface SidebarProps {
  isOpen: boolean;
  onClose: () => void;
  onOpen: () => void;
}

export function Sidebar({ isOpen, onClose, onOpen }: SidebarProps) {
  const { user, logout } = usePrivy();
  const { balance } = useGameStore();
  
  const walletAddress = user?.wallet?.address || '';
  const truncatedAddress = walletAddress
    ? `${walletAddress.slice(0, 6)}...${walletAddress.slice(-4)}`
    : '';

  const handleLogout = useCallback(async () => {
    await logout();
    onClose();
  }, [logout, onClose]);

  const handleCopyAddress = useCallback(() => {
    if (walletAddress) {
      navigator.clipboard.writeText(walletAddress);
    }
  }, [walletAddress]);

  return (
    <>
      {/* Toggle button - always visible */}
      <ToggleButton 
        onClick={isOpen ? onClose : onOpen}
        $isOpen={isOpen}
        whileHover={{ scale: 1.05 }}
        whileTap={{ scale: 0.95 }}
      >
        <ToggleIcon $isOpen={isOpen}>
          <span></span>
          <span></span>
          <span></span>
        </ToggleIcon>
      </ToggleButton>
      
      {/* Backdrop */}
      <AnimatePresence>
        {isOpen && (
          <Backdrop
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            onClick={onClose}
          />
        )}
      </AnimatePresence>
      
      {/* Sidebar panel */}
      <AnimatePresence>
        {isOpen && (
          <Panel
            initial={{ x: '-100%', opacity: 0 }}
            animate={{ x: 0, opacity: 1 }}
            exit={{ x: '-100%', opacity: 0 }}
            transition={{ type: 'spring', stiffness: 400, damping: 35 }}
          >
            {/* Logo header */}
            <Header>
              <LogoSection>
                <LogoImage src="/assets/logo-white.png" alt="Hit One" />
              </LogoSection>
              
              <CloseButton onClick={onClose}>
                <CloseIcon>×</CloseIcon>
              </CloseButton>
            </Header>
            
            {/* Balance card */}
            <BalanceCard>
              <BalanceLabel>AVAILABLE BALANCE</BalanceLabel>
              <BalanceValue>
                <BalanceDot />
                {formatCurrency(balance, 0)}
              </BalanceValue>
              <BalanceActions>
                <BalanceAction>
                  <ActionIcon>
                    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round">
                      <path d="M12 5v14M5 12l7 7 7-7"/>
                    </svg>
                  </ActionIcon>
                  Deposit
                </BalanceAction>
                <BalanceDivider />
                <BalanceAction>
                  <ActionIcon>
                    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round">
                      <path d="M12 19V5M5 12l7-7 7 7"/>
                    </svg>
                  </ActionIcon>
                  Withdraw
                </BalanceAction>
              </BalanceActions>
            </BalanceCard>
            
            {/* Wallet address */}
            {truncatedAddress && (
              <WalletButton onClick={handleCopyAddress}>
                <WalletIcon>
                  <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <rect x="3" y="8" width="18" height="13" rx="2"/>
                    <path d="M7 8V6a2 2 0 012-2h6a2 2 0 012 2v2"/>
                  </svg>
                </WalletIcon>
                <WalletAddress>{truncatedAddress}</WalletAddress>
                <CopyIcon>
                  <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <rect x="9" y="9" width="13" height="13" rx="2"/>
                    <path d="M5 15H4a2 2 0 01-2-2V4a2 2 0 012-2h9a2 2 0 012 2v1"/>
                  </svg>
                </CopyIcon>
              </WalletButton>
            )}
            
            <Divider />
            
            {/* Menu items */}
            <MenuSection>
              <MenuItem $active>
                <MenuIcon>
                  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <rect x="3" y="3" width="7" height="7" rx="1"/>
                    <rect x="14" y="3" width="7" height="7" rx="1"/>
                    <rect x="3" y="14" width="7" height="7" rx="1"/>
                    <rect x="14" y="14" width="7" height="7" rx="1"/>
                  </svg>
                </MenuIcon>
                <MenuLabel>Play</MenuLabel>
              </MenuItem>
              
              <MenuItem>
                <MenuIcon>
                  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <circle cx="12" cy="8" r="4"/>
                    <path d="M4 20c0-4 4-6 8-6s8 2 8 6"/>
                  </svg>
                </MenuIcon>
                <MenuLabel>Profile</MenuLabel>
                <MenuChevron>
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round">
                    <path d="M9 18l6-6-6-6"/>
                  </svg>
                </MenuChevron>
              </MenuItem>
              
              <MenuItem>
                <MenuIcon>
                  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <path d="M12 2l2.4 7.4H22l-6 4.6 2.3 7-6.3-4.6L5.7 21l2.3-7-6-4.6h7.6z"/>
                  </svg>
                </MenuIcon>
                <MenuLabel>Leaderboard</MenuLabel>
                <MenuChevron>
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round">
                    <path d="M9 18l6-6-6-6"/>
                  </svg>
                </MenuChevron>
              </MenuItem>
              
              <MenuItem>
                <MenuIcon>
                  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <circle cx="12" cy="12" r="10"/>
                    <polyline points="12 6 12 12 16 14"/>
                  </svg>
                </MenuIcon>
                <MenuLabel>History</MenuLabel>
                <MenuChevron>
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round">
                    <path d="M9 18l6-6-6-6"/>
                  </svg>
                </MenuChevron>
              </MenuItem>
            </MenuSection>
            
            <Spacer />
            
            {/* Footer */}
            <Footer>
              <SettingsButton>
                <SettingsIcon>
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <circle cx="12" cy="12" r="3"/>
                    <path d="M12 1v4M12 19v4M4.22 4.22l2.83 2.83M16.95 16.95l2.83 2.83M1 12h4M19 12h4M4.22 19.78l2.83-2.83M16.95 7.05l2.83-2.83"/>
                  </svg>
                </SettingsIcon>
                Settings
              </SettingsButton>
              
              <LogoutButton onClick={handleLogout}>
                <LogoutIcon>
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
                    <path d="M9 21H5a2 2 0 01-2-2V5a2 2 0 012-2h4"/>
                    <polyline points="16 17 21 12 16 7"/>
                    <line x1="21" y1="12" x2="9" y2="12"/>
                  </svg>
                </LogoutIcon>
                Logout
              </LogoutButton>
            </Footer>
            
            {/* Decorative edge */}
            <EdgeGlow />
          </Panel>
        )}
      </AnimatePresence>
    </>
  );
}

// Toggle button - always visible in top left
const ToggleButton = styled(motion.button)<{ $isOpen: boolean }>`
  position: fixed;
  top: ${theme.spacing.xl};
  left: ${theme.spacing.xl};
  z-index: 102;
  width: 48px;
  height: 48px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.5);
  backdrop-filter: blur(20px);
  -webkit-backdrop-filter: blur(20px);
  border: 1px solid rgba(255, 255, 255, 0.1);
  border-radius: ${theme.radii.medium};
  cursor: pointer;
  
  &:hover {
    background: rgba(0, 0, 0, 0.6);
    border-color: rgba(255, 255, 255, 0.2);
  }
`;

const ToggleIcon = styled.div<{ $isOpen: boolean }>`
  width: 20px;
  height: 14px;
  position: relative;
  
  span {
    display: block;
    position: absolute;
    left: 0;
    width: 100%;
    height: 2px;
    background: white;
    border-radius: 1px;
    transition: all 0.3s ease;
    transform-origin: center;
    
    &:nth-child(1) {
      top: 0;
      transform: ${props => props.$isOpen ? 'translateY(6px) rotate(45deg)' : 'none'};
    }
    &:nth-child(2) {
      top: 6px;
      opacity: ${props => props.$isOpen ? 0 : 1};
    }
    &:nth-child(3) {
      top: 12px;
      transform: ${props => props.$isOpen ? 'translateY(-6px) rotate(-45deg)' : 'none'};
    }
  }
`;

const Backdrop = styled(motion.div)`
  position: fixed;
  inset: 0;
  background: rgba(0, 0, 0, 0.7);
  z-index: 99;
`;

const Panel = styled(motion.aside)`
  position: fixed;
  top: 0;
  left: 0;
  bottom: 0;
  width: 300px;
  display: flex;
  flex-direction: column;
  z-index: 100;
  
  /* Glass morphism background */
  background: rgba(10, 10, 10, 0.95);
  backdrop-filter: blur(40px);
  -webkit-backdrop-filter: blur(40px);
  border-right: 1px solid rgba(255, 255, 255, 0.08);
  
  /* Subtle gradient overlay */
  &::before {
    content: '';
    position: absolute;
    inset: 0;
    background: linear-gradient(
      180deg,
      rgba(255, 255, 255, 0.03) 0%,
      transparent 30%,
      transparent 70%,
      rgba(0, 0, 0, 0.3) 100%
    );
    pointer-events: none;
  }
`;

const EdgeGlow = styled.div`
  position: absolute;
  top: 0;
  right: 0;
  bottom: 0;
  width: 1px;
  background: linear-gradient(
    180deg,
    ${theme.colors.accentGreen}40 0%,
    ${theme.colors.accentGreen}15 50%,
    transparent 100%
  );
  pointer-events: none;
`;

const Header = styled.header`
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: ${theme.spacing['2xl']} ${theme.spacing.xl};
  padding-top: ${theme.spacing['3xl']};
`;

const LogoSection = styled.div`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.md};
`;

const LogoImage = styled.img`
  height: 28px;
  width: auto;
`;

const CloseButton = styled.button`
  width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(255, 255, 255, 0.1);
  border-radius: ${theme.radii.xs};
  
  &:hover {
    background: rgba(255, 255, 255, 0.15);
  }
`;

const CloseIcon = styled.span`
  font-size: 24px;
  color: white;
  line-height: 1;
`;

const BalanceCard = styled.div`
  margin: 0 ${theme.spacing.lg};
  padding: ${theme.spacing.xl};
  background: linear-gradient(
    135deg,
    rgba(51, 242, 128, 0.12) 0%,
    rgba(51, 242, 128, 0.04) 100%
  );
  border: 1px solid ${theme.colors.accentGreen}25;
  border-radius: ${theme.radii.large};
`;

const BalanceLabel = styled.div`
  font-size: ${theme.fontSizes.xs};
  font-weight: ${theme.fontWeights.bold};
  letter-spacing: 1.5px;
  color: ${theme.colors.textMuted};
  text-transform: uppercase;
  margin-bottom: ${theme.spacing.sm};
`;

const BalanceValue = styled.div`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.sm};
  font-family: ${theme.fonts.display};
  font-size: ${theme.fontSizes['3xl']};
  font-weight: ${theme.fontWeights.black};
  color: white;
  margin-bottom: ${theme.spacing.lg};
  letter-spacing: -0.01em;
`;

const BalanceDot = styled.div`
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: ${theme.colors.accentGreen};
  box-shadow: 0 0 12px ${theme.colors.accentGreen};
`;

const BalanceActions = styled.div`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.lg};
`;

const BalanceAction = styled.button`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.sm};
  font-size: ${theme.fontSizes.sm};
  font-weight: ${theme.fontWeights.semibold};
  color: ${theme.colors.accentGreen};
  
  &:hover {
    color: white;
  }
`;

const ActionIcon = styled.span`
  display: flex;
  align-items: center;
  justify-content: center;
`;

const BalanceDivider = styled.div`
  width: 1px;
  height: 16px;
  background: ${theme.colors.border};
`;

const WalletButton = styled.button`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.sm};
  margin: ${theme.spacing.lg} ${theme.spacing.lg};
  padding: ${theme.spacing.md} ${theme.spacing.lg};
  background: rgba(255, 255, 255, 0.04);
  border: 1px solid ${theme.colors.border};
  border-radius: ${theme.radii.small};
  
  &:hover {
    background: rgba(255, 255, 255, 0.08);
    border-color: ${theme.colors.borderHover};
  }
`;

const WalletIcon = styled.span`
  display: flex;
  color: ${theme.colors.textMuted};
`;

const WalletAddress = styled.span`
  flex: 1;
  font-family: ${theme.fonts.mono};
  font-size: ${theme.fontSizes.sm};
  color: ${theme.colors.textSecondary};
`;

const CopyIcon = styled.span`
  display: flex;
  color: ${theme.colors.textMuted};
  opacity: 0.6;
`;

const Divider = styled.div`
  height: 1px;
  margin: ${theme.spacing.md} ${theme.spacing.xl};
  background: linear-gradient(
    90deg,
    transparent 0%,
    ${theme.colors.border} 20%,
    ${theme.colors.border} 80%,
    transparent 100%
  );
`;

const MenuSection = styled.nav`
  display: flex;
  flex-direction: column;
  gap: ${theme.spacing.xs};
  padding: 0 ${theme.spacing.md};
`;

const MenuItem = styled.button<{ $active?: boolean }>`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.md};
  padding: ${theme.spacing.md} ${theme.spacing.lg};
  border-radius: ${theme.radii.small};
  background: ${props => props.$active 
    ? 'linear-gradient(90deg, rgba(51, 242, 128, 0.12) 0%, transparent 100%)'
    : 'transparent'
  };
  border-left: 3px solid ${props => props.$active 
    ? theme.colors.accentGreen 
    : 'transparent'
  };
  
  &:hover {
    background: rgba(255, 255, 255, 0.05);
  }
`;

const MenuIcon = styled.span`
  display: flex;
  align-items: center;
  justify-content: center;
  width: 24px;
  color: ${theme.colors.textSecondary};
`;

const MenuLabel = styled.span`
  flex: 1;
  font-size: ${theme.fontSizes.md};
  font-weight: ${theme.fontWeights.semibold};
  color: white;
  text-align: left;
`;

const MenuChevron = styled.span`
  display: flex;
  color: ${theme.colors.textMuted};
`;

const Spacer = styled.div`
  flex: 1;
`;

const Footer = styled.footer`
  padding: ${theme.spacing.xl};
  display: flex;
  flex-direction: column;
  gap: ${theme.spacing.sm};
`;

const SettingsButton = styled.button`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.md};
  padding: ${theme.spacing.md};
  font-size: ${theme.fontSizes.sm};
  font-weight: ${theme.fontWeights.medium};
  color: ${theme.colors.textSecondary};
  border-radius: ${theme.radii.xs};
  
  &:hover {
    background: rgba(255, 255, 255, 0.05);
    color: white;
  }
`;

const SettingsIcon = styled.span`
  display: flex;
`;

const LogoutButton = styled.button`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.md};
  padding: ${theme.spacing.md};
  font-size: ${theme.fontSizes.sm};
  font-weight: ${theme.fontWeights.medium};
  color: ${theme.colors.accentRed};
  border-radius: ${theme.radii.xs};
  
  &:hover {
    background: rgba(255, 89, 89, 0.1);
  }
`;

const LogoutIcon = styled.span`
  display: flex;
`;
