import { CSSProperties, ReactNode } from 'react';
import { theme } from '../styles/theme';

interface GlassCardProps {
  children: ReactNode;
  className?: string;
  style?: CSSProperties;
  padding?: keyof typeof theme.spacing | string;
  radius?: keyof typeof theme.radii | string;
  glow?: string; // accent color for glow effect
  hover?: boolean;
  onClick?: () => void;
}

// Glassmorphism card component matching iOS design
export function GlassCard({
  children,
  style,
  padding = 'lg',
  radius = 'xl',
  glow,
  hover = false,
  onClick,
}: GlassCardProps) {
  const paddingValue = theme.spacing[padding as keyof typeof theme.spacing] || padding;
  const radiusValue = theme.radii[radius as keyof typeof theme.radii] || radius;

  return (
    <div
      onClick={onClick}
      style={{
        position: 'relative',
        padding: paddingValue,
        borderRadius: radiusValue,
        background: theme.colors.glass,
        backdropFilter: 'blur(20px)',
        WebkitBackdropFilter: 'blur(20px)',
        border: `1px solid ${theme.colors.glassBorder}`,
        boxShadow: `
          0 8px 32px rgba(0, 0, 0, 0.3),
          inset 0 1px 0 rgba(255, 255, 255, 0.1)
          ${glow ? `, 0 0 40px ${glow}40` : ''}
        `,
        cursor: onClick ? 'pointer' : 'default',
        transition: hover ? theme.transitions.fast : undefined,
        ...style,
      }}
      onMouseEnter={(e) => {
        if (hover) {
          e.currentTarget.style.background = theme.colors.glassHover;
          e.currentTarget.style.borderColor = theme.colors.borderHover;
        }
      }}
      onMouseLeave={(e) => {
        if (hover) {
          e.currentTarget.style.background = theme.colors.glass;
          e.currentTarget.style.borderColor = theme.colors.glassBorder;
        }
      }}
    >
      {/* Inner highlight gradient */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          borderRadius: radiusValue,
          background: `linear-gradient(
            180deg,
            rgba(255, 255, 255, 0.08) 0%,
            transparent 40%
          )`,
          pointerEvents: 'none',
        }}
      />
      
      {/* Content */}
      <div style={{ position: 'relative', zIndex: 1 }}>
        {children}
      </div>
    </div>
  );
}


