import {
  AbsoluteFill,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
  Easing,
} from "remotion";

// Floating particles
const Particles: React.FC<{ frame: number }> = ({ frame }) => {
  const particles = Array.from({ length: 40 }, (_, i) => {
    const baseX = (i * 137.5) % 100;
    const baseY = (i * 73.3) % 100;
    const speed = 0.3 + (i % 5) * 0.15;
    const size = 2 + (i % 4) * 2;
    const drift = Math.sin(frame * 0.02 + i) * 30;
    const y = (baseY + frame * speed) % 120 - 10;
    const opacity = interpolate(y, [-10, 20, 80, 110], [0, 0.6, 0.6, 0]);
    
    return (
      <div
        key={i}
        style={{
          position: "absolute",
          left: `${baseX + drift * 0.1}%`,
          top: `${y}%`,
          width: size,
          height: size,
          borderRadius: "50%",
          background: i % 3 === 0 ? "#FFD700" : i % 3 === 1 ? "#33F280" : "#FF4757",
          opacity: opacity * 0.5,
          filter: "blur(1px)",
        }}
      />
    );
  });
  return <>{particles}</>;
};

// Speed lines
const SpeedLines: React.FC<{ frame: number; intensity: number }> = ({ frame, intensity }) => {
  if (intensity < 0.1) return null;
  
  const lines = Array.from({ length: 15 }, (_, i) => {
    const angle = (i / 15) * 360;
    const length = 200 + Math.random() * 300;
    
    return (
      <div
        key={i}
        style={{
          position: "absolute",
          left: "50%",
          top: "50%",
          width: length,
          height: 2,
          background: `linear-gradient(90deg, transparent, rgba(255,255,255,${intensity * 0.3}), transparent)`,
          transformOrigin: "left center",
          transform: `rotate(${angle}deg)`,
        }}
      />
    );
  });
  
  return <div style={{ position: "absolute", inset: 0 }}>{lines}</div>;
};

export const CoinFlip: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // === SPRING CONFIGS ===
  const snap = { damping: 25, stiffness: 800 };
  const bounce = { damping: 10, stiffness: 400 };

  // === SCENE TIMINGS (15 seconds = 900 frames @ 60fps) ===
  const scenes = {
    s1: 0,     // "The greatest trick" (0-1.5s)
    s2: 90,    // "the devil" (1.5-2.5s)  
    s3: 150,   // "ever pulled" (2.5-3.5s)
    s4: 210,   // "was convincing" (3.5-4.5s)
    s5: 270,   // "high leverage" (4.5-5.5s)
    s6: 360,   // "COINFLIP" - big moment (6-7.5s)
    s7: 450,   // "better payout" (7.5-9s)
    s8: 540,   // Math flash (9-12s)
    s9: 720,   // Brand (12-15s)
  };

  // === DYNAMIC CAMERA ===
  const camX = interpolate(frame, 
    [0, 90, 150, 270, 360, 540, 720],
    [0, 30, -20, 15, 0, -25, 0],
    { extrapolateRight: "clamp" }
  );
  const camY = interpolate(frame,
    [0, 90, 210, 360, 450, 720],
    [0, -20, 25, -15, 20, 0],
    { extrapolateRight: "clamp" }
  );
  const camZoom = interpolate(frame,
    [0, 45, 90, 150, 270, 360, 400, 450, 540, 720, 900],
    [1.1, 1, 1.15, 0.95, 1.1, 1.3, 1, 1.1, 1, 1.05, 1],
    { extrapolateRight: "clamp" }
  );
  const camRotate = interpolate(frame,
    [0, 90, 210, 360, 540, 720],
    [0, -1, 1.5, -2, 1, 0],
    { extrapolateRight: "clamp" }
  );

  // === BACKGROUND ANIMATION ===
  const bgHue = interpolate(frame, [0, 300, 600, 900], [0, 30, -20, 0]);
  const bgPulse = 0.5 + Math.sin(frame * 0.05) * 0.3;
  const gradientPos = interpolate(frame, [0, 900], [30, 70]);

  // === FLASH FRAMES ===
  const flash1 = frame >= 88 && frame < 92 ? interpolate(frame, [88, 90, 92], [0, 1, 0]) : 0;
  const flash2 = frame >= 358 && frame < 365 ? interpolate(frame, [358, 360, 365], [0, 1, 0]) : 0;
  const flash3 = frame >= 538 && frame < 544 ? interpolate(frame, [538, 540, 544], [0, 0.8, 0]) : 0;

  // === SPEED LINE INTENSITY ===
  const speedIntensity = interpolate(frame, 
    [85, 95, 355, 370, 535, 550],
    [0, 1, 0, 1, 0, 0.8],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );

  // === TEXT ANIMATIONS ===
  
  // Scene 1: "The greatest trick"
  const s1Active = frame >= scenes.s1 && frame < scenes.s2;
  const s1In = spring({ frame: frame - scenes.s1 - 5, fps, config: snap });
  const s1Out = interpolate(frame, [scenes.s2 - 15, scenes.s2], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 2: "the devil"
  const s2Active = frame >= scenes.s2 && frame < scenes.s3;
  const s2In = spring({ frame: frame - scenes.s2, fps, config: bounce });
  const s2Out = interpolate(frame, [scenes.s3 - 10, scenes.s3], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 3: "ever pulled"
  const s3Active = frame >= scenes.s3 && frame < scenes.s4;
  const s3In = spring({ frame: frame - scenes.s3, fps, config: snap });
  const s3Out = interpolate(frame, [scenes.s4 - 10, scenes.s4], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 4: "was convincing the world"
  const s4Active = frame >= scenes.s4 && frame < scenes.s5;
  const s4In = spring({ frame: frame - scenes.s4, fps, config: snap });
  const s4Out = interpolate(frame, [scenes.s5 - 10, scenes.s5], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 5: "high leverage is just"
  const s5Active = frame >= scenes.s5 && frame < scenes.s6;
  const s5In = spring({ frame: frame - scenes.s5, fps, config: snap });
  const s5Out = interpolate(frame, [scenes.s6 - 15, scenes.s6], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 6: "A COINFLIP" - THE BIG ONE
  const s6Active = frame >= scenes.s6 && frame < scenes.s7;
  const s6In = spring({ frame: frame - scenes.s6, fps, config: { damping: 8, stiffness: 600 } });
  const s6Scale = interpolate(s6In, [0, 1], [3, 1]);
  const s6Shake = Math.sin(frame * 0.8) * interpolate(frame, [scenes.s6, scenes.s6 + 40], [15, 0], { extrapolateRight: "clamp" });
  const s6Out = interpolate(frame, [scenes.s7 - 20, scenes.s7], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 7: "with a better payout"
  const s7Active = frame >= scenes.s7 && frame < scenes.s8;
  const s7In = spring({ frame: frame - scenes.s7, fps, config: snap });
  const s7Out = interpolate(frame, [scenes.s8 - 15, scenes.s8], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 8: The Math
  const s8Active = frame >= scenes.s8 && frame < scenes.s9;
  const mathStagger = 20;
  const betIn = spring({ frame: frame - scenes.s8, fps, config: snap });
  const winIn = spring({ frame: frame - scenes.s8 - mathStagger, fps, config: bounce });
  const loseIn = spring({ frame: frame - scenes.s8 - mathStagger * 2, fps, config: bounce });
  const winAmount = interpolate(frame, [scenes.s8 + mathStagger, scenes.s8 + 100], [100, 3000], { 
    extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.out(Easing.cubic) 
  });
  const s8Out = interpolate(frame, [scenes.s9 - 30, scenes.s9], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });

  // Scene 9: Branding
  const s9Active = frame >= scenes.s9;
  const logoIn = spring({ frame: frame - scenes.s9, fps, config: { damping: 15, stiffness: 300 } });
  const ctaIn = spring({ frame: frame - scenes.s9 - 25, fps, config: snap });

  return (
    <AbsoluteFill>
      {/* Animated gradient background */}
      <AbsoluteFill
        style={{
          background: `
            radial-gradient(ellipse at ${gradientPos}% ${50 + Math.sin(frame * 0.02) * 20}%, 
              hsl(${260 + bgHue}, 80%, 8%) 0%,
              hsl(${280 + bgHue}, 90%, 4%) 50%,
              #000 100%)
          `,
        }}
      />

      {/* Moving gradient orbs */}
      <div
        style={{
          position: "absolute",
          left: `${30 + Math.sin(frame * 0.015) * 20}%`,
          top: `${40 + Math.cos(frame * 0.02) * 15}%`,
          width: 600,
          height: 600,
          borderRadius: "50%",
          background: `radial-gradient(circle, rgba(255, 50, 50, ${bgPulse * 0.25}) 0%, transparent 60%)`,
          filter: "blur(80px)",
          transform: `scale(${0.8 + bgPulse * 0.4})`,
        }}
      />
      <div
        style={{
          position: "absolute",
          right: `${20 + Math.cos(frame * 0.018) * 15}%`,
          bottom: `${30 + Math.sin(frame * 0.025) * 20}%`,
          width: 500,
          height: 500,
          borderRadius: "50%",
          background: `radial-gradient(circle, rgba(255, 200, 0, ${bgPulse * 0.2}) 0%, transparent 60%)`,
          filter: "blur(100px)",
        }}
      />

      {/* Particles */}
      <Particles frame={frame} />

      {/* Speed lines */}
      <SpeedLines frame={frame} intensity={speedIntensity} />

      {/* Flash overlays */}
      <AbsoluteFill style={{ background: "white", opacity: flash1 * 0.7 }} />
      <AbsoluteFill style={{ background: "#FFD700", opacity: flash2 * 0.6 }} />
      <AbsoluteFill style={{ background: "#33F280", opacity: flash3 * 0.5 }} />

      {/* Camera container */}
      <AbsoluteFill
        style={{
          transform: `
            translate(${camX}px, ${camY}px)
            scale(${camZoom})
            rotate(${camRotate}deg)
          `,
          transformOrigin: "center center",
        }}
      >
        {/* Scene 1 */}
        {s1Active && (
          <AbsoluteFill style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div
              style={{
                fontSize: 80,
                fontWeight: 800,
                color: "white",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: s1In * s1Out,
                transform: `translateY(${interpolate(s1In, [0, 1], [60, 0])}px)`,
              }}
            >
              The greatest trick
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 2 */}
        {s2Active && (
          <AbsoluteFill style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div
              style={{
                fontSize: 120,
                fontWeight: 900,
                color: "#FF3333",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: s2Out,
                transform: `scale(${interpolate(s2In, [0, 1], [0.5, 1])}) rotate(${interpolate(s2In, [0, 1], [-10, 0])}deg)`,
                textShadow: "0 0 100px rgba(255, 50, 50, 0.8)",
              }}
            >
              the devil
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 3 */}
        {s3Active && (
          <AbsoluteFill style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div
              style={{
                fontSize: 90,
                fontWeight: 800,
                color: "white",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: s3Out,
                transform: `translateX(${interpolate(s3In, [0, 1], [-100, 0])}px)`,
              }}
            >
              ever pulled
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 4 */}
        {s4Active && (
          <AbsoluteFill style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div
              style={{
                fontSize: 60,
                fontWeight: 600,
                color: "rgba(255,255,255,0.7)",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: s4Out,
                transform: `scale(${interpolate(s4In, [0, 1], [1.5, 1])})`,
                textAlign: "center",
              }}
            >
              was convincing the world<br />
              <span style={{ fontSize: 50, color: "rgba(255,255,255,0.4)" }}>high leverage is more than</span>
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 5 */}
        {s5Active && (
          <AbsoluteFill style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div
              style={{
                fontSize: 50,
                fontWeight: 500,
                color: "rgba(255,255,255,0.5)",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: s5Out,
                transform: `translateY(${interpolate(s5In, [0, 1], [50, 0])}px)`,
              }}
            >
              just...
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 6 - THE BIG MOMENT */}
        {s6Active && (
          <AbsoluteFill style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div
              style={{
                fontSize: 200,
                fontWeight: 900,
                color: "#FFD700",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: s6Out,
                transform: `scale(${s6Scale}) translateX(${s6Shake}px)`,
                textShadow: "0 0 120px rgba(255, 215, 0, 0.9), 0 0 200px rgba(255, 215, 0, 0.5)",
                letterSpacing: -8,
              }}
            >
              A COINFLIP
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 7 */}
        {s7Active && (
          <AbsoluteFill style={{ display: "flex", alignItems: "center", justifyContent: "center" }}>
            <div
              style={{
                fontSize: 100,
                fontWeight: 900,
                color: "#33F280",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: s7Out,
                transform: `translateY(${interpolate(s7In, [0, 1], [-80, 0])}px) rotate(${interpolate(s7In, [0, 1], [5, 0])}deg)`,
                textShadow: "0 0 80px rgba(51, 242, 128, 0.8)",
              }}
            >
              with a better payout
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 8 - Math */}
        {s8Active && (
          <AbsoluteFill 
            style={{ 
              display: "flex", 
              alignItems: "center", 
              justifyContent: "center",
              opacity: s8Out,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 100 }}>
              {/* Win */}
              <div
                style={{
                  textAlign: "center",
                  opacity: winIn,
                  transform: `scale(${interpolate(winIn, [0, 1], [0.3, 1])}) translateX(${interpolate(winIn, [0, 1], [-50, 0])}px)`,
                }}
              >
                <div style={{ fontSize: 28, color: "rgba(255,255,255,0.4)", marginBottom: 10, fontFamily: "SF Pro Rounded" }}>
                  HEADS
                </div>
                <div
                  style={{
                    fontSize: 110,
                    fontWeight: 900,
                    color: "#33F280",
                    fontFamily: "SF Pro Rounded, system-ui",
                    textShadow: "0 0 60px rgba(51, 242, 128, 0.6)",
                  }}
                >
                  +${Math.round(winAmount)}
                </div>
              </div>

              {/* Divider */}
              <div style={{ fontSize: 60, color: "rgba(255,255,255,0.2)", fontWeight: 300 }}>/</div>

              {/* Lose */}
              <div
                style={{
                  textAlign: "center",
                  opacity: loseIn,
                  transform: `scale(${interpolate(loseIn, [0, 1], [0.3, 1])}) translateX(${interpolate(loseIn, [0, 1], [50, 0])}px)`,
                }}
              >
                <div style={{ fontSize: 28, color: "rgba(255,255,255,0.4)", marginBottom: 10, fontFamily: "SF Pro Rounded" }}>
                  TAILS
                </div>
                <div
                  style={{
                    fontSize: 110,
                    fontWeight: 900,
                    color: "#FF4757",
                    fontFamily: "SF Pro Rounded, system-ui",
                    textShadow: "0 0 50px rgba(255, 71, 87, 0.5)",
                  }}
                >
                  -$100
                </div>
              </div>
            </div>
          </AbsoluteFill>
        )}

        {/* Scene 9 - Brand */}
        {s9Active && (
          <AbsoluteFill style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 20 }}>
            <div
              style={{
                fontSize: 90,
                fontWeight: 900,
                color: "white",
                fontFamily: "Base Neue, system-ui",
                letterSpacing: 8,
                opacity: logoIn,
                transform: `scale(${interpolate(logoIn, [0, 1], [0.6, 1])})`,
              }}
            >
              HIT ONE
            </div>
            <div
              style={{
                fontSize: 32,
                fontWeight: 700,
                color: "#33F280",
                fontFamily: "SF Pro Rounded, system-ui",
                opacity: ctaIn,
                transform: `translateY(${interpolate(ctaIn, [0, 1], [30, 0])}px)`,
              }}
            >
              Flip the script →
            </div>
          </AbsoluteFill>
        )}
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
