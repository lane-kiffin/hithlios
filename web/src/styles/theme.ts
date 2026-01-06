// Theme configuration matching the Swift app's design system
// Optimized for desktop-first experience

export const theme = {
  colors: {
    // Primary colors
    background: '#000000',
    surface: 'rgba(0, 0, 0, 0.5)',
    surfaceLight: 'rgba(255, 255, 255, 0.05)',
    surfaceElevated: 'rgba(20, 20, 20, 0.95)',
    
    // Accent colors (matching Swift)
    accentGreen: '#33F280',  // Color(red: 0.2, green: 0.95, blue: 0.5)
    accentRed: '#FF5959',     // Color(red: 1.0, green: 0.35, blue: 0.35)
    accentGold: 'rgb(255, 217, 77)',   // Color(red: 1.0, green: 0.85, blue: 0.3)
    accentBlue: 'rgb(102, 217, 255)',  // Color(red: 0.4, green: 0.85, blue: 1.0)
    accentOrange: 'rgb(255, 115, 102)', // Color(red: 1.0, green: 0.45, blue: 0.4)
    accentYellow: 'rgb(255, 191, 77)', // Color(red: 1.0, green: 0.75, blue: 0.3)
    
    // Text colors
    textPrimary: 'rgba(255, 255, 255, 1)',
    textSecondary: 'rgba(255, 255, 255, 0.7)',
    textMuted: 'rgba(255, 255, 255, 0.5)',
    textDisabled: 'rgba(255, 255, 255, 0.3)',
    
    // Border colors
    border: 'rgba(255, 255, 255, 0.1)',
    borderLight: 'rgba(255, 255, 255, 0.05)',
    borderHover: 'rgba(255, 255, 255, 0.2)',
  },
  
  // Glassmorphism effects
  glass: {
    background: 'rgba(0, 0, 0, 0.5)',
    backgroundLight: 'rgba(255, 255, 255, 0.05)',
    blur: '20px',
    border: 'rgba(255, 255, 255, 0.1)',
  },
  
  // Shadows (matching Swift's premium shadows)
  shadows: {
    small: '0 1px 2px rgba(0, 0, 0, 0.2)',
    medium: '0 6px 12px rgba(0, 0, 0, 0.4)',
    large: '0 8px 24px rgba(0, 0, 0, 0.5)',
    xl: '0 12px 40px rgba(0, 0, 0, 0.6)',
    glow: (color: string) => `0 4px 24px ${color}50`,
    inset: 'inset 0 1px 0 rgba(255, 255, 255, 0.1)',
  },
  
  // Border radii
  radii: {
    xs: '8px',
    small: '12px',
    medium: '16px',
    large: '24px',
    xl: '28px',
    '2xl': '32px',
    round: '50%',
  },
  
  // Typography - SF Pro inspired with rounded display variant for numbers
  fonts: {
    primary: '-apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", system-ui, sans-serif',
    display: '-apple-system, BlinkMacSystemFont, "SF Pro Rounded", "Avenir Next Rounded", "Nunito", system-ui, sans-serif',
    mono: '"SF Mono", "Fira Code", "Consolas", monospace',
  },
  
  fontSizes: {
    xs: '10px',
    sm: '12px',
    md: '14px',
    lg: '16px',
    xl: '18px',
    '2xl': '24px',
    '3xl': '32px',
    '4xl': '48px',
    '5xl': '64px',
    '6xl': '80px',
  },
  
  fontWeights: {
    normal: 400,
    medium: 500,
    semibold: 600,
    bold: 700,
    black: 900,
  },
  
  // Spacing - 4px base
  spacing: {
    xs: '4px',
    sm: '8px',
    md: '12px',
    lg: '16px',
    xl: '24px',
    '2xl': '32px',
    '3xl': '48px',
    '4xl': '64px',
    '5xl': '96px',
  },
  
  // Transitions
  transitions: {
    fast: '0.15s ease',
    medium: '0.3s ease',
    slow: '0.5s ease',
  },
  
  // Spring animation configs for Framer Motion
  springs: {
    snappy: { type: 'spring' as const, stiffness: 400, damping: 30 },
    bouncy: { type: 'spring' as const, stiffness: 300, damping: 20 },
    gentle: { type: 'spring' as const, stiffness: 200, damping: 25 },
    reveal: { type: 'spring' as const, stiffness: 280, damping: 22 },
  },
  
  // Breakpoints - desktop first
  breakpoints: {
    sm: '640px',
    md: '768px',
    lg: '1024px',
    xl: '1280px',
    '2xl': '1536px',
  },
  
  // Desktop Layout dimensions
  layout: {
    // Sidebar
    sidebarWidth: '280px',
    sidebarCollapsedWidth: '72px',
    
    // Main content
    maxContentWidth: '1200px',
    maxCompactWidth: '600px',
    maxChartWidth: '800px',
    
    // Header
    headerHeight: '64px',
    
    // Slot machine
    slotReelWidth: '180px',
    slotReelHeight: '130px',
    slotGap: '20px',
    
    // Cards
    cardPadding: '24px',
    cardRadius: '20px',
  },
};

export type Theme = typeof theme;

// Helper to get accent color based on PNL
export const getPnlColor = (pnl: number) => 
  pnl >= 0 ? theme.colors.accentGreen : theme.colors.accentRed;

// Helper to format currency
export const formatCurrency = (value: number, decimals = 2) => 
  `$${Math.abs(value).toFixed(decimals)}`;

// Helper to format percentage
export const formatPercent = (value: number, decimals = 1) =>
  `${value >= 0 ? '+' : ''}${value.toFixed(decimals)}%`;

// Helper for responsive values
export const responsive = (mobile: string, desktop: string) => `
  ${mobile}
  @media (min-width: ${theme.breakpoints.lg}) {
    ${desktop}
  }
`;
