// Fullscreen gradient background - pushed back to let UI shine

interface BackgroundProps {
  isLiveTrade?: boolean;
}

export function Background({ isLiveTrade = false }: BackgroundProps) {
  return (
    <div
      style={{
        position: 'fixed',
        top: 0,
        left: 0,
        right: 0,
        bottom: 0,
        zIndex: 0,
        backgroundColor: '#0A0A0C',
        pointerEvents: 'none',
        overflow: 'hidden',
        transition: 'all 500ms ease',
      }}
    >
      {/* Main gradient image - more muted during live trade */}
      <img
        src="/Asset1920x1080.png"
        alt=""
        style={{
          position: 'absolute',
          top: '-5%',
          left: '-5%',
          width: '110%',
          height: '110%',
          objectFit: 'cover',
          objectPosition: 'center',
          opacity: isLiveTrade ? 0.25 : 0.45,
          filter: isLiveTrade 
            ? 'saturate(0.2) brightness(0.4) blur(2px)'
            : 'saturate(0.5) brightness(0.7)',
          transition: 'all 800ms ease',
        }}
      />
      
      {/* Strong dark overlay - even darker during live trade */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          background: isLiveTrade
            ? `linear-gradient(180deg, rgba(10, 10, 12, 0.7) 0%, rgba(10, 10, 12, 0.85) 50%, rgba(10, 10, 12, 0.95) 100%)`
            : `linear-gradient(180deg, rgba(10, 10, 12, 0.3) 0%, rgba(10, 10, 12, 0.5) 50%, rgba(10, 10, 12, 0.7) 100%)`,
          pointerEvents: 'none',
          transition: 'all 500ms ease',
        }}
      />
      
      {/* Heavy edge vignette - tighter during live trade */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          background: isLiveTrade
            ? `radial-gradient(ellipse 70% 60% at 50% 45%, transparent 0%, transparent 20%, rgba(10, 10, 12, 0.8) 60%, rgba(10, 10, 12, 1) 100%)`
            : `radial-gradient(ellipse 85% 75% at 50% 45%, transparent 0%, transparent 30%, rgba(10, 10, 12, 0.6) 70%, rgba(10, 10, 12, 0.95) 100%)`,
          pointerEvents: 'none',
          transition: 'all 500ms ease',
        }}
      />
      
      {/* Subtle noise texture */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          opacity: isLiveTrade ? 0.06 : 0.04,
          backgroundImage: `url("data:image/svg+xml,%3Csvg viewBox='0 0 256 256' xmlns='http://www.w3.org/2000/svg'%3E%3Cfilter id='noise'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='0.65' numOctaves='3' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='100%25' height='100%25' filter='url(%23noise)'/%3E%3C/svg%3E")`,
          backgroundSize: '200px 200px',
          pointerEvents: 'none',
          transition: 'opacity 500ms ease',
        }}
      />
      
      {/* Top fade for header area */}
      <div
        style={{
          position: 'absolute',
          top: 0,
          left: 0,
          right: 0,
          height: '120px',
          background: 'linear-gradient(180deg, rgba(10, 10, 12, 0.9) 0%, transparent 100%)',
          pointerEvents: 'none',
        }}
      />
    </div>
  );
}
