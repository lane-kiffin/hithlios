// Login page - matches Swift's LoginView

import { useState, useCallback } from 'react';
import styled, { keyframes } from 'styled-components';
import { motion } from 'framer-motion';
import { usePrivy } from '@privy-io/react-auth';
import { theme } from '../../styles/theme';

export function LoginPage() {
  const { login, ready } = usePrivy();
  const [isLoading, setIsLoading] = useState(false);

  const handleLogin = useCallback(async () => {
    if (isLoading || !ready) return;
    setIsLoading(true);
    
    try {
      await login();
    } catch (error) {
      console.error('Login failed:', error);
    } finally {
      setIsLoading(false);
    }
  }, [login, isLoading, ready]);

  return (
    <Container>
      {/* Animated gradient background - using actual iOS asset */}
      <AnimatedBackground />
      
      <Content
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ duration: 0.4, delay: 0.1 }}
      >
        {/* Logo - using actual iOS asset */}
        <LogoContainer
          initial={{ scale: 0.9 }}
          animate={{ scale: 1 }}
          transition={theme.springs.gentle}
        >
          <LogoImage src="/assets/logo-black.png" alt="Hit One" />
        </LogoContainer>
        
        {/* Tagline */}
        <Tagline
          initial={{ opacity: 0, y: 10 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.2 }}
        >
          one hit can change your life
        </Tagline>
        
        <Spacer />
        
        {/* Login button */}
        <LoginSection>
          <LoginButton
            onClick={handleLogin}
            disabled={isLoading || !ready}
            whileTap={{ scale: 0.97 }}
          >
            <ButtonContent>
              <XIcon>𝕏</XIcon>
              <span>{isLoading ? 'Connecting...' : 'Sign in with X'}</span>
            </ButtonContent>
          </LoginButton>
          
          <Terms>
            <span>By signing up, you agree to our </span>
            <TermsLink href="#">Terms of Service</TermsLink>
            <span> and </span>
            <TermsLink href="#">Privacy Policy.</TermsLink>
          </Terms>
        </LoginSection>
      </Content>
    </Container>
  );
}

const warpAnimation = keyframes`
  0% {
    transform: scale(1) rotate(0deg);
  }
  33% {
    transform: scale(1.02) rotate(0.5deg);
  }
  66% {
    transform: scale(0.99) rotate(-0.5deg);
  }
  100% {
    transform: scale(1) rotate(0deg);
  }
`;

const Container = styled.div`
  position: relative;
  width: 100%;
  height: 100vh;
  overflow: hidden;
`;

const AnimatedBackground = styled.div`
  position: absolute;
  inset: -20%;
  background-image: url('/assets/login-gradient.png');
  background-size: cover;
  background-position: center;
  animation: ${warpAnimation} 12s ease-in-out infinite;
  filter: brightness(0.9);
`;

const Content = styled(motion.div)`
  position: relative;
  z-index: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  height: 100%;
  padding: ${theme.spacing['3xl']};
`;

const LogoContainer = styled(motion.div)`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.md};
`;

const LogoImage = styled.img`
  height: 100px;
  width: auto;
  /* Add subtle white glow behind dark logo for better visibility */
  filter: drop-shadow(0 0 60px rgba(255, 255, 255, 0.4))
          drop-shadow(0 0 30px rgba(255, 255, 255, 0.3));
  
  @media (min-width: ${theme.breakpoints.md}) {
    height: 120px;
  }
`;

const Tagline = styled(motion.p)`
  font-size: ${theme.fontSizes.lg};
  font-weight: 500;
  color: rgba(255, 255, 255, 0.95);
  margin-top: ${theme.spacing.xl};
  /* Stronger text shadow for visibility on varied background */
  text-shadow: 
    0 2px 8px rgba(0, 0, 0, 0.5),
    0 4px 16px rgba(0, 0, 0, 0.3);
  letter-spacing: 0.5px;
`;

const Spacer = styled.div`
  flex: 1;
`;

const LoginSection = styled.div`
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: ${theme.spacing.lg};
  width: 100%;
  max-width: 320px;
`;

const LoginButton = styled(motion.button)`
  width: 100%;
  padding: ${theme.spacing.lg};
  background: rgba(255, 255, 255, 0.95);
  backdrop-filter: blur(8px);
  border-radius: ${theme.radii.medium};
  cursor: pointer;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.2);
  
  &:disabled {
    opacity: 0.7;
    cursor: not-allowed;
  }
  
  &:hover:not(:disabled) {
    background: white;
    transform: translateY(-1px);
    box-shadow: 0 6px 25px rgba(0, 0, 0, 0.25);
  }
`;

const ButtonContent = styled.div`
  display: flex;
  align-items: center;
  gap: ${theme.spacing.lg};
  color: black;
`;

const XIcon = styled.span`
  font-size: 22px;
  font-weight: 700;
  width: 24px;
`;

const Terms = styled.div`
  text-align: center;
  font-size: ${theme.fontSizes.sm};
  color: rgba(255, 255, 255, 0.7);
  line-height: 1.6;
  text-shadow: 0 1px 4px rgba(0, 0, 0, 0.3);
`;

const TermsLink = styled.a`
  color: rgba(255, 255, 255, 0.85);
  font-weight: 600;
  
  &:hover {
    text-decoration: underline;
    color: white;
  }
`;

