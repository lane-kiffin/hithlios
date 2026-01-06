// Glass card component - reusable glassmorphism card

import styled from 'styled-components';
import { motion } from 'framer-motion';
import type { HTMLMotionProps } from 'framer-motion';
import { theme } from '../../styles/theme';

interface GlassCardProps extends HTMLMotionProps<'div'> {
  glowColor?: string;
  padding?: 'none' | 'sm' | 'md' | 'lg';
}

export function GlassCard({
  glowColor,
  padding = 'md',
  children,
  ...props
}: GlassCardProps) {
  return (
    <Container
      $glowColor={glowColor}
      $padding={padding}
      {...props}
    >
      {children}
    </Container>
  );
}

const Container = styled(motion.div)<{
  $glowColor?: string;
  $padding: 'none' | 'sm' | 'md' | 'lg';
}>`
  position: relative;
  background: rgba(0, 0, 0, 0.5);
  backdrop-filter: blur(12px);
  -webkit-backdrop-filter: blur(12px);
  border-radius: ${theme.radii.xl};
  overflow: hidden;
  
  /* Box shadow with optional glow */
  box-shadow: 
    0 1px 2px rgba(0, 0, 0, 0.15),
    0 8px 16px rgba(0, 0, 0, 0.35)
    ${props => props.$glowColor ? `, 0 4px 20px ${props.$glowColor}40` : ''};
  
  /* Top highlight */
  &::before {
    content: '';
    position: absolute;
    inset: 0;
    border-radius: ${theme.radii.xl};
    background: linear-gradient(
      to bottom,
      rgba(255, 255, 255, 0.06) 0%,
      transparent 30%
    );
    pointer-events: none;
  }
  
  /* Border */
  &::after {
    content: '';
    position: absolute;
    inset: 0;
    border-radius: ${theme.radii.xl};
    border: 1px solid rgba(255, 255, 255, 0.08);
    pointer-events: none;
  }
  
  /* Padding variants */
  ${props => {
    switch (props.$padding) {
      case 'none':
        return '';
      case 'sm':
        return `padding: ${theme.spacing.md};`;
      case 'lg':
        return `padding: ${theme.spacing['2xl']};`;
      default:
        return `padding: ${theme.spacing.lg};`;
    }
  }}
`;

