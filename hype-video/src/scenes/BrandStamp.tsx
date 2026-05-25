import {
  AbsoluteFill,
  Img,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
} from "remotion";

export const BrandStamp: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // Phone fades/scales out
  const phoneOpacity = interpolate(frame, [0, 20], [1, 0], { extrapolateRight: "clamp" });
  const phoneScale = interpolate(frame, [0, 20], [0.9, 0.7], { extrapolateRight: "clamp" });

  // Logo fades in
  const logoSpring = spring({
    frame: frame - 15,
    fps,
    config: { damping: 14, stiffness: 60 },
  });
  const logoOpacity = interpolate(logoSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const logoScale = interpolate(logoSpring, [0, 1], [0.8, 1]);

  // Text
  const textOpacity = interpolate(frame, [30, 45], [0, 1], { extrapolateRight: "clamp" });
  const textY = interpolate(frame, [30, 45], [15, 0], { extrapolateRight: "clamp" });

  // Glow pulse
  const glowPulse = interpolate(Math.sin(frame * 0.1), [-1, 1], [0.4, 0.8]);

  return (
    <AbsoluteFill style={{ background: "#000", justifyContent: "center", alignItems: "center" }}>
      {/* Phone fading out */}
      <div
        style={{
          position: "absolute",
          left: "50%",
          top: "50%",
          transform: `translate(-50%, -50%) scale(${phoneScale})`,
          opacity: phoneOpacity,
          pointerEvents: "none",
        }}
      >
        <div
          style={{
            width: 300,
            height: 650,
            borderRadius: 42,
            background: "#1a1a1a",
            boxShadow: "0 30px 80px rgba(0, 0, 0, 0.8)",
          }}
        />
      </div>

      {/* Ambient glow */}
      <div
        style={{
          position: "absolute",
          width: 500,
          height: 500,
          borderRadius: "50%",
          background: "radial-gradient(circle, rgba(51, 242, 128, 0.15) 0%, transparent 60%)",
          filter: "blur(80px)",
          opacity: glowPulse,
        }}
      />

      {/* Logo */}
      <Img
        src={staticFile("hitone-logo.png")}
        style={{
          height: 80,
          transform: `scale(${logoScale})`,
          opacity: logoOpacity,
          filter: `drop-shadow(0 0 ${30 + glowPulse * 20}px rgba(51, 242, 128, 0.4))`,
        }}
      />

      {/* Tagline */}
      <div
        style={{
          position: "absolute",
          bottom: 280,
          fontSize: 28,
          fontWeight: 600,
          color: "rgba(255, 255, 255, 0.7)",
          fontFamily: "Inter, system-ui, sans-serif",
          letterSpacing: 2,
          opacity: textOpacity,
          transform: `translateY(${textY}px)`,
        }}
      >
        Hit once.
      </div>
    </AbsoluteFill>
  );
};
