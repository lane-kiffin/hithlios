// Hit One Desktop Theme - Professional Trading UI

export const theme = {
  colors: {
    // Core surfaces (dark trading vibe)
    background: '#0A0A0C',
    surface: 'rgba(18, 18, 22, 0.95)',
    surfaceElevated: 'rgba(26, 26, 32, 0.98)',
    surfaceCard: 'rgba(32, 32, 40, 0.9)',
    
    // Glass effects (controlled, not fog)
    glass: 'rgba(255, 255, 255, 0.03)',
    glassBorder: 'rgba(255, 255, 255, 0.08)',
    glassHighlight: 'rgba(255, 255, 255, 0.12)',
    
    // Accent colors
    primary: '#6366F1', // Indigo - primary action
    primaryHover: '#818CF8',
    primaryMuted: 'rgba(99, 102, 241, 0.15)',
    
    win: '#10B981', // Emerald green
    winBright: '#34D399',
    winMuted: 'rgba(16, 185, 129, 0.12)',
    
    lose: '#EF4444', // Red
    loseBright: '#F87171',
    loseMuted: 'rgba(239, 68, 68, 0.12)',
    
    warning: '#F59E0B', // Amber
    
    // Slot colors (vibrant but not overwhelming)
    slotAsset: '#F97316',    // Orange
    slotLeverage: '#FBBF24', // Amber
    slotSide: '#38BDF8',     // Sky blue
    
    // Text hierarchy (clear contrast)
    white: '#FFFFFF',
    textPrimary: '#F8FAFC',      // 95% white - main content
    textSecondary: '#94A3B8',    // 60% - secondary info
    textMuted: '#64748B',        // 40% - hints, disabled
    textDisabled: '#475569',     // 30% - truly disabled
    
    // Borders & dividers
    border: 'rgba(255, 255, 255, 0.06)',
    borderStrong: 'rgba(255, 255, 255, 0.12)',
    borderFocus: 'rgba(99, 102, 241, 0.5)',
    
    // State colors
    hover: 'rgba(255, 255, 255, 0.04)',
    selected: 'rgba(99, 102, 241, 0.12)',
    focus: 'rgba(99, 102, 241, 0.3)',
  },
  
  // Typography
  fonts: {
    display: '"Inter", -apple-system, BlinkMacSystemFont, system-ui, sans-serif',
    body: '"Inter", -apple-system, BlinkMacSystemFont, system-ui, sans-serif',
    mono: '"JetBrains Mono", "SF Mono", "Fira Code", monospace',
  },
  
  fontWeights: {
    normal: 400,
    medium: 500,
    semibold: 600,
    bold: 700,
    black: 800,
  },
  
  // Typography scale (clear hierarchy)
  fontSizes: {
    xs: '11px',    // Hints, keycaps
    sm: '13px',    // Labels, secondary
    md: '15px',    // Body text
    lg: '17px',    // Button labels
    xl: '20px',    // Section titles
    '2xl': '28px', // Card titles
    '3xl': '36px', // Feature numbers
    '4xl': '48px', // Primary value
    '5xl': '56px', // Hero number
    '6xl': '72px', // Display
  },
  
  // Letter spacing (reduce for small text)
  letterSpacing: {
    tight: '-0.02em',
    normal: '0',
    wide: '0.04em',
    wider: '0.08em',
    label: '0.06em', // For uppercase labels
  },
  
  // Border radii
  radii: {
    xs: '4px',
    sm: '6px',
    md: '10px',
    lg: '14px',
    xl: '18px',
    '2xl': '24px',
    full: '9999px',
  },
  
  // Shadows (real depth, not just blur)
  shadows: {
    sm: '0 1px 2px rgba(0, 0, 0, 0.4), 0 1px 3px rgba(0, 0, 0, 0.3)',
    md: '0 4px 8px rgba(0, 0, 0, 0.4), 0 2px 4px rgba(0, 0, 0, 0.3)',
    lg: '0 8px 24px rgba(0, 0, 0, 0.5), 0 4px 8px rgba(0, 0, 0, 0.4)',
    xl: '0 16px 48px rgba(0, 0, 0, 0.6), 0 8px 16px rgba(0, 0, 0, 0.4)',
    glow: (color: string) => `0 0 20px ${color}40, 0 0 40px ${color}20`,
    inset: 'inset 0 2px 4px rgba(0, 0, 0, 0.3)',
  },
  
  // Transitions
  transitions: {
    fast: '150ms cubic-bezier(0.4, 0, 0.2, 1)',
    normal: '200ms cubic-bezier(0.4, 0, 0.2, 1)',
    slow: '300ms cubic-bezier(0.4, 0, 0.2, 1)',
    spring: '400ms cubic-bezier(0.34, 1.56, 0.64, 1)',
  },
  
  // Layout
  layout: {
    maxWidth: '1400px',
    containerPadding: '48px',
    gap: {
      xs: '8px',
      sm: '12px',
      md: '16px',
      lg: '24px',
      xl: '32px',
      '2xl': '48px',
    },
  },
} as const;

export type Theme = typeof theme;

// Utilities
export const getPnlColor = (pnl: number) => 
  pnl >= 0 ? theme.colors.win : theme.colors.lose;

export const formatCurrency = (value: number, decimals = 2) => {
  return value.toLocaleString('en-US', { 
    minimumFractionDigits: decimals, 
    maximumFractionDigits: decimals 
  });
};

export const formatPercent = (value: number) => {
  const sign = value >= 0 ? '+' : '';
  return `${sign}${value.toFixed(1)}%`;
};
