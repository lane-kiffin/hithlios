// Reusable button components

import styled from 'styled-components';
import { motion } from 'framer-motion';
import type { HTMLMotionProps } from 'framer-motion';
import { theme } from '../../styles/theme';

interface ButtonProps extends HTMLMotionProps<'button'> {
  variant?: 'primary' | 'secondary' | 'danger' | 'ghost';
  size?: 'sm' | 'md' | 'lg';
  fullWidth?: boolean;
  isLoading?: boolean;
}

export function Button({
  variant = 'primary',
  size = 'md',
  fullWidth = false,
  isLoading = false,
  children,
  disabled,
  ...props
}: ButtonProps) {
  return (
    <StyledButton
      $variant={variant}
      $size={size}
      $fullWidth={fullWidth}
      disabled={disabled || isLoading}
      whileTap={{ scale: 0.97 }}
      {...props}
    >
      {isLoading ? <Spinner /> : children}
    </StyledButton>
  );
}

const StyledButton = styled(motion.button)<{
  $variant: 'primary' | 'secondary' | 'danger' | 'ghost';
  $size: 'sm' | 'md' | 'lg';
  $fullWidth: boolean;
}>`
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: ${theme.spacing.sm};
  font-weight: 700;
  border-radius: ${theme.radii.medium};
  cursor: pointer;
  transition: all ${theme.transitions.fast};
  width: ${props => props.$fullWidth ? '100%' : 'auto'};
  
  /* Size variants */
  ${props => {
    switch (props.$size) {
      case 'sm':
        return `
          padding: ${theme.spacing.sm} ${theme.spacing.md};
          font-size: ${theme.fontSizes.sm};
        `;
      case 'lg':
        return `
          padding: ${theme.spacing.lg} ${theme.spacing['2xl']};
          font-size: ${theme.fontSizes.lg};
        `;
      default:
        return `
          padding: ${theme.spacing.md} ${theme.spacing.xl};
          font-size: ${theme.fontSizes.md};
        `;
    }
  }}
  
  /* Color variants */
  ${props => {
    switch (props.$variant) {
      case 'secondary':
        return `
          background: rgba(255, 255, 255, 0.1);
          color: white;
          backdrop-filter: blur(12px);
          
          &:hover:not(:disabled) {
            background: rgba(255, 255, 255, 0.15);
          }
        `;
      case 'danger':
        return `
          background: ${theme.colors.accentRed};
          color: white;
          
          &:hover:not(:disabled) {
            filter: brightness(1.1);
          }
        `;
      case 'ghost':
        return `
          background: transparent;
          color: ${theme.colors.textSecondary};
          
          &:hover:not(:disabled) {
            background: rgba(255, 255, 255, 0.05);
            color: white;
          }
        `;
      default:
        return `
          background: ${theme.colors.accentGreen};
          color: black;
          
          &:hover:not(:disabled) {
            filter: brightness(1.1);
          }
        `;
    }
  }}
  
  &:disabled {
    opacity: 0.5;
    cursor: not-allowed;
  }
`;

const Spinner = styled.div`
  width: 16px;
  height: 16px;
  border: 2px solid currentColor;
  border-top-color: transparent;
  border-radius: 50%;
  animation: spin 1s linear infinite;
  
  @keyframes spin {
    to { transform: rotate(360deg); }
  }
`;

