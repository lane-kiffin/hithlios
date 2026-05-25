import {
  AbsoluteFill,
  useCurrentFrame,
  interpolate,
} from "remotion";

export const ColdOpen: React.FC = () => {
  const frame = useCurrentFrame();

  // Glow line fades in
  const lineOpacity = interpolate(frame, [0, 15], [0, 0.8], { extrapolateRight: "clamp" });
  
  // Subtle width animation
  const lineWidth = interpolate(frame, [0, 15], [0, 400], { extrapolateRight: "clamp" });

  // Micro jitter at the end
  const jitterX = frame >= 18 && frame <= 22 
    ? interpolate(frame, [18, 20, 22], [0, 3, -2]) 
    : 0;

  // Glow intensity
  const glowIntensity = interpolate(frame, [10, 20], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill style={{ background: "#000", justifyContent: "center", alignItems: "center" }}>
      {/* Ambient glow behind line */}
      <div
        style={{
          position: "absolute",
          width: lineWidth * 1.5,
          height: 100,
          background: "radial-gradient(ellipse, rgba(51, 242, 128, 0.15) 0%, transparent 70%)",
          filter: "blur(30px)",
          opacity: glowIntensity * 0.6,
        }}
      />

      {/* The glow line */}
      <div
        style={{
          width: lineWidth,
          height: 4,
          background: "linear-gradient(90deg, transparent 0%, rgba(51, 242, 128, 0.8) 20%, rgba(51, 242, 128, 1) 50%, rgba(51, 242, 128, 0.8) 80%, transparent 100%)",
          borderRadius: 2,
          opacity: lineOpacity,
          transform: `translateX(${jitterX}px)`,
          boxShadow: `0 0 20px rgba(51, 242, 128, ${glowIntensity * 0.5}), 0 0 40px rgba(51, 242, 128, ${glowIntensity * 0.3})`,
        }}
      />
    </AbsoluteFill>
  );
};
