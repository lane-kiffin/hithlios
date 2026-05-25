import {
  AbsoluteFill,
  Img,
  Video,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
  Easing,
} from "remotion";

export const HitOfTheDay: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // === ANIMATION TIMINGS (60fps) ===
  const headerDelay = 10;
  const phoneDelay = 30;
  const percentDelay = 50;
  const statsDelay = 80;
  const footerDelay = 120;

  // === HEADER ANIMATIONS ===
  const liveTradeSpring = spring({
    frame: frame - headerDelay,
    fps,
    config: { damping: 14, stiffness: 80 },
  });
  const liveTradeOpacity = interpolate(liveTradeSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const liveTradeY = interpolate(liveTradeSpring, [0, 1], [-20, 0]);

  const titleSpring = spring({
    frame: frame - headerDelay - 8,
    fps,
    config: { damping: 12, stiffness: 70 },
  });
  const titleOpacity = interpolate(titleSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const titleY = interpolate(titleSpring, [0, 1], [30, 0]);

  // === PHONE PLACEHOLDER ===
  const phoneSpring = spring({
    frame: frame - phoneDelay,
    fps,
    config: { damping: 14, stiffness: 60 },
  });
  const phoneOpacity = interpolate(phoneSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const phoneX = interpolate(phoneSpring, [0, 1], [-50, 0]);

  // === BIG PERCENTAGE ===
  const percentSpring = spring({
    frame: frame - percentDelay,
    fps,
    config: { damping: 10, stiffness: 80, mass: 1.1 },
  });
  const percentScale = interpolate(percentSpring, [0, 1], [0.6, 1]);
  const percentOpacity = interpolate(percentSpring, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // === TRADE DATA ===
  const tradeData = {
    username: "johnnyfootball",
    asset: "BTC",
    direction: "LONG",
    leverage: 1000,
    betAmount: 100,
    finalPnl: 3170, // 100 + 3069.80 profit
    percentGain: 3070,
    durationSeconds: 32, // Match video length
  };

  // Video is ~32 seconds (1920 frames at 60fps)
  const videoEndFrame = 1800;

  // Animated percentage value (counts up over full video)
  const percentValue = interpolate(
    frame,
    [percentDelay, videoEndFrame],
    [0, tradeData.percentGain],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.out(Easing.cubic) }
  );

  // === STATS ANIMATIONS ===
  const statsStagger = 12;
  
  // Direction
  const directionSpring = spring({
    frame: frame - statsDelay,
    fps,
    config: { damping: 14, stiffness: 80 },
  });
  const directionOpacity = interpolate(directionSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const directionY = interpolate(directionSpring, [0, 1], [20, 0]);

  // P&L
  const pnlSpring = spring({
    frame: frame - statsDelay - statsStagger,
    fps,
    config: { damping: 14, stiffness: 80 },
  });
  const pnlOpacity = interpolate(pnlSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const pnlY = interpolate(pnlSpring, [0, 1], [20, 0]);

  // Animated P&L values (counts up over full video)
  const pnlStart = tradeData.betAmount;
  const pnlEnd = interpolate(
    frame,
    [statsDelay, videoEndFrame],
    [tradeData.betAmount, tradeData.finalPnl],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.out(Easing.cubic) }
  );

  // Leverage
  const leverageSpring = spring({
    frame: frame - statsDelay - statsStagger * 2,
    fps,
    config: { damping: 14, stiffness: 80 },
  });
  const leverageOpacity = interpolate(leverageSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const leverageY = interpolate(leverageSpring, [0, 1], [20, 0]);

  // Duration
  const durationSpring = spring({
    frame: frame - statsDelay - statsStagger * 3,
    fps,
    config: { damping: 14, stiffness: 80 },
  });
  const durationOpacity = interpolate(durationSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const durationY = interpolate(durationSpring, [0, 1], [20, 0]);

  // Animated duration (counts up in sync with video - linear to match real time)
  const durationValue = interpolate(
    frame,
    [statsDelay + statsStagger * 3, videoEndFrame],
    [0, tradeData.durationSeconds],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );

  // Trader
  const traderSpring = spring({
    frame: frame - statsDelay - statsStagger * 4,
    fps,
    config: { damping: 14, stiffness: 80 },
  });
  const traderOpacity = interpolate(traderSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const traderY = interpolate(traderSpring, [0, 1], [20, 0]);

  // === FOOTER ===
  const footerOpacity = interpolate(frame, [footerDelay, footerDelay + 15], [0, 1], { extrapolateRight: "clamp" });

  // === GLOW EFFECTS ===
  const glowPulse = interpolate(Math.sin(frame * 0.08), [-1, 1], [0.7, 1]);

  // Live indicator pulse
  const livePulse = interpolate(Math.sin(frame * 0.15), [-1, 1], [0.6, 1]);

  return (
    <AbsoluteFill>
      {/* Background gradient - warm orange/amber with blue corner */}
      <AbsoluteFill
        style={{
          background: "linear-gradient(135deg, #1a1210 0%, #2a1a12 25%, #3d2815 45%, #1a1520 70%, #101525 100%)",
        }}
      />

      {/* Ambient glow - orange */}
      <div
        style={{
          position: "absolute",
          top: "20%",
          left: "25%",
          width: 500,
          height: 500,
          borderRadius: "50%",
          background: "radial-gradient(circle, rgba(255, 150, 50, 0.25) 0%, transparent 60%)",
          filter: "blur(80px)",
          opacity: glowPulse,
        }}
      />

      {/* Ambient glow - blue */}
      <div
        style={{
          position: "absolute",
          bottom: "10%",
          right: "5%",
          width: 400,
          height: 400,
          borderRadius: "50%",
          background: "radial-gradient(circle, rgba(60, 100, 200, 0.2) 0%, transparent 60%)",
          filter: "blur(70px)",
        }}
      />

      {/* === HEADER === */}
      {/* LIVE TRADE indicator */}
      <div
        style={{
          position: "absolute",
          top: 50,
          left: "50%",
          transform: `translateX(-50%) translateY(${liveTradeY}px)`,
          opacity: liveTradeOpacity,
          display: "flex",
          alignItems: "center",
          gap: 8,
        }}
      >
        <div
          style={{
            width: 10,
            height: 10,
            borderRadius: "50%",
            background: "rgb(51, 242, 128)",
            boxShadow: `0 0 ${8 + livePulse * 6}px rgb(51, 242, 128)`,
            opacity: livePulse,
          }}
        />
        <span
          style={{
            fontSize: 14,
            fontWeight: 800,
            color: "rgb(51, 242, 128)",
            letterSpacing: 2,
            fontFamily: "Base Neue, system-ui, sans-serif",
          }}
        >
          LIVE TRADE
        </span>
      </div>

      {/* HIT OF THE DAY title */}
      <div
        style={{
          position: "absolute",
          top: 85,
          left: "50%",
          transform: `translateX(-50%) translateY(${titleY}px)`,
          opacity: titleOpacity,
          fontSize: 52,
          fontWeight: 800,
          color: "white",
          letterSpacing: 4,
          fontFamily: "Base Neue, system-ui, sans-serif",
          textShadow: "0 4px 30px rgba(0, 0, 0, 0.5)",
        }}
      >
        HIT OF THE DAY
      </div>

      {/* === PRODUCT VIDEO === */}
      <div
        style={{
          position: "absolute",
          left: -80,
          top: 180,
          opacity: phoneOpacity,
          transform: `translateX(${phoneX}px)`,
        }}
      >
        <Video
          src={staticFile("trade-video.webm")}
          style={{
            height: 650,
          }}
        />
      </div>

      {/* === RIGHT CONTENT AREA === */}
      <div
        style={{
          position: "absolute",
          left: 480,
          top: 260,
          right: 80,
          display: "flex",
          flexDirection: "column",
        }}
      >
        {/* BIG PERCENTAGE */}
        <div
          style={{
            transform: `scale(${percentScale})`,
            opacity: percentOpacity,
            transformOrigin: "left center",
          }}
        >
          <span
            style={{
              fontSize: 140,
              fontWeight: 900,
              color: "#FFC740",
              fontFamily: "SF Pro Rounded, system-ui, sans-serif",
              textShadow: "0 0 60px rgba(255, 199, 64, 0.4), 0 4px 20px rgba(0, 0, 0, 0.5)",
              letterSpacing: -4,
            }}
          >
            +{Math.round(percentValue)}%
          </span>
        </div>

        {/* STATS GRID */}
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 1fr",
            gap: "18px 40px",
            marginTop: 24,
          }}
        >
        {/* DIRECTION */}
        <div
          style={{
            opacity: directionOpacity,
            transform: `translateY(${directionY}px)`,
          }}
        >
          <div style={{ fontSize: 11, fontWeight: 600, color: "rgba(255, 255, 255, 0.4)", letterSpacing: 2, marginBottom: 6, fontFamily: "Base Neue, system-ui, sans-serif" }}>
            DIRECTION
          </div>
          <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
            <div
              style={{
                width: 28,
                height: 28,
                borderRadius: 6,
                background: "rgb(51, 242, 128)",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
              }}
            >
              <span style={{ fontSize: 16, color: "#000" }}>↑</span>
            </div>
            <span style={{ fontSize: 20, fontWeight: 800, color: "white", fontFamily: "Base Neue, system-ui, sans-serif" }}>
              {tradeData.direction} {tradeData.asset}
            </span>
          </div>
        </div>

        {/* P&L */}
        <div
          style={{
            opacity: pnlOpacity,
            transform: `translateY(${pnlY}px)`,
          }}
        >
          <div style={{ fontSize: 11, fontWeight: 600, color: "rgba(255, 255, 255, 0.4)", letterSpacing: 2, marginBottom: 6, fontFamily: "Base Neue, system-ui, sans-serif" }}>
            P&L
          </div>
          <span style={{ fontSize: 20, fontWeight: 900, color: "#FFC740", fontFamily: "SF Pro Rounded, system-ui, sans-serif" }}>
            ${pnlStart} → ${Math.round(pnlEnd)}
          </span>
        </div>

        {/* LEVERAGE */}
        <div
          style={{
            opacity: leverageOpacity,
            transform: `translateY(${leverageY}px)`,
          }}
        >
          <div style={{ fontSize: 11, fontWeight: 600, color: "rgba(255, 255, 255, 0.4)", letterSpacing: 2, marginBottom: 6, fontFamily: "Base Neue, system-ui, sans-serif" }}>
            LEVERAGE
          </div>
          <span style={{ fontSize: 24, fontWeight: 900, color: "white", fontFamily: "SF Pro Rounded, system-ui, sans-serif" }}>
            {tradeData.leverage}x
          </span>
        </div>

        {/* DURATION */}
        <div
          style={{
            opacity: durationOpacity,
            transform: `translateY(${durationY}px)`,
          }}
        >
          <div style={{ fontSize: 11, fontWeight: 600, color: "rgba(255, 255, 255, 0.4)", letterSpacing: 2, marginBottom: 6, fontFamily: "Base Neue, system-ui, sans-serif" }}>
            DURATION
          </div>
          <span style={{ fontSize: 24, fontWeight: 900, color: "white", fontFamily: "SF Pro Rounded, system-ui, sans-serif" }}>
            {Math.round(durationValue)} seconds
          </span>
        </div>

        {/* TRADER */}
        <div
          style={{
            gridColumn: "span 2",
            opacity: traderOpacity,
            transform: `translateY(${traderY}px)`,
          }}
        >
          <div style={{ fontSize: 11, fontWeight: 600, color: "rgba(255, 255, 255, 0.4)", letterSpacing: 2, marginBottom: 6, fontFamily: "Base Neue, system-ui, sans-serif" }}>
            TRADER
          </div>
          <span style={{ fontSize: 20, fontWeight: 800, color: "white", fontFamily: "Base Neue, system-ui, sans-serif" }}>
            @{tradeData.username}
          </span>
        </div>
        </div>
      </div>

      {/* === FOOTER === */}
      <div
        style={{
          position: "absolute",
          bottom: 50,
          left: 60,
          right: 60,
          display: "flex",
          justifyContent: "space-between",
          alignItems: "center",
          opacity: footerOpacity,
        }}
      >
        {/* HIT ONE logo */}
        <Img
          src={staticFile("hitone-logo.png")}
          style={{
            height: 28,
          }}
        />

        {/* Play Now CTA */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            gap: 6,
            fontSize: 16,
            fontWeight: 800,
            color: "rgb(51, 242, 128)",
            fontFamily: "Base Neue, system-ui, sans-serif",
          }}
        >
          Play Now
          <span style={{ fontSize: 18 }}>→</span>
        </div>
      </div>
    </AbsoluteFill>
  );
};
