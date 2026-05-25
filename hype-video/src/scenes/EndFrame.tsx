import {
  AbsoluteFill,
  Img,
  staticFile,
  useCurrentFrame,
  interpolate,
} from "remotion";

export const EndFrame: React.FC = () => {
  const frame = useCurrentFrame();

  // Everything fades to near-black
  const fadeOut = interpolate(frame, [0, 30], [1, 0], { extrapolateRight: "clamp" });

  // Glow line reappears (same as opening)
  const lineOpacity = interpolate(frame, [25, 50], [0, 0.6], { extrapolateRight: "clamp" });
  const lineWidth = interpolate(frame, [25, 50], [0, 350], { extrapolateRight: "clamp" });

  // Subtle pulse for loop
  const pulse = interpolate(Math.sin((frame - 50) * 0.08), [-1, 1], [0.5, 0.8]);
  const finalLineOpacity = frame >= 50 ? pulse * 0.6 : lineOpacity;

  // Glow intensity
  const glowIntensity = interpolate(frame, [40, 60], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill style={{ background: "#000", justifyContent: "center", alignItems: "center" }}>
      {/* Logo fading out */}
      <Img
        src={staticFile("hitone-logo.png")}
        style={{
          position: "absolute",
          height: 80,
          opacity: fadeOut * 0.8,
          filter: "drop-shadow(0 0 30px rgba(51, 242, 128, 0.3))",
        }}
      />

      {/* Tagline fading out */}
      <div
        style={{
          position: "absolute",
          bottom: 280,
          fontSize: 28,
          fontWeight: 600,
          color: "rgba(255, 255, 255, 0.7)",
          fontFamily: "Inter, system-ui, sans-serif",
          letterSpacing: 2,
          opacity: fadeOut,
        }}
      >
        Hit once.
      </div>

      {/* Glow line returns - same as opening for loop */}
      <div
        style={{
          position: "absolute",
          width: 500,
          height: 100,
          background: "radial-gradient(ellipse, rgba(51, 242, 128, 0.12) 0%, transparent 70%)",
          filter: "blur(30px)",
          opacity: glowIntensity * 0.5,
        }}
      />

      <div
        style={{
          width: lineWidth,
          height: 4,
          background: "linear-gradient(90deg, transparent 0%, rgba(51, 242, 128, 0.7) 20%, rgba(51, 242, 128, 0.9) 50%, rgba(51, 242, 128, 0.7) 80%, transparent 100%)",
          borderRadius: 2,
          opacity: finalLineOpacity,
          boxShadow: `0 0 20px rgba(51, 242, 128, ${glowIntensity * 0.4}), 0 0 40px rgba(51, 242, 128, ${glowIntensity * 0.2})`,
        }}
      />
    </AbsoluteFill>
  );
};
