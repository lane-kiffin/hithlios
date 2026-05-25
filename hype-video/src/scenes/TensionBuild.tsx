import {
  AbsoluteFill,
  useCurrentFrame,
  interpolate,
  Easing,
} from "remotion";

export const TensionBuild: React.FC = () => {
  const frame = useCurrentFrame();

  // Line splits into 3 containers
  const splitProgress = interpolate(frame, [0, 25], [0, 1], {
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });

  // Container positions (spread from center)
  const containerSpread = 180; // pixels from center
  const leftX = interpolate(splitProgress, [0, 1], [0, -containerSpread]);
  const rightX = interpolate(splitProgress, [0, 1], [0, containerSpread]);

  // Container dimensions grow
  const containerWidth = interpolate(splitProgress, [0, 0.3, 1], [100, 120, 140]);
  const containerHeight = interpolate(splitProgress, [0, 0.5, 1], [4, 40, 100]);
  const borderRadius = interpolate(splitProgress, [0, 1], [2, 18]);

  // Opacity
  const containerOpacity = interpolate(frame, [5, 15], [0.8, 1], { extrapolateRight: "clamp" });

  // Background gradient fades in
  const bgOpacity = interpolate(frame, [15, 35], [0, 1], { extrapolateRight: "clamp" });

  // Subtle text fade in at the end
  const textOpacity = interpolate(frame, [30, 40], [0, 0.4], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill style={{ background: "#000", justifyContent: "center", alignItems: "center" }}>
      {/* Very subtle background gradient */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          background: "radial-gradient(ellipse at center, rgba(20, 15, 25, 1) 0%, rgba(0, 0, 0, 1) 70%)",
          opacity: bgOpacity,
        }}
      />

      {/* Three slot containers */}
      <div style={{ display: "flex", gap: 24, alignItems: "center" }}>
        {/* Left container */}
        <div
          style={{
            width: containerWidth,
            height: containerHeight,
            background: "rgba(255, 255, 255, 0.03)",
            border: "1px solid rgba(255, 255, 255, 0.08)",
            borderRadius,
            transform: `translateX(${leftX}px)`,
            opacity: containerOpacity,
            backdropFilter: "blur(10px)",
          }}
        />

        {/* Middle container */}
        <div
          style={{
            width: containerWidth,
            height: containerHeight,
            background: "rgba(255, 255, 255, 0.03)",
            border: "1px solid rgba(255, 255, 255, 0.08)",
            borderRadius,
            opacity: containerOpacity,
            backdropFilter: "blur(10px)",
          }}
        />

        {/* Right container */}
        <div
          style={{
            width: containerWidth,
            height: containerHeight,
            background: "rgba(255, 255, 255, 0.03)",
            border: "1px solid rgba(255, 255, 255, 0.08)",
            borderRadius,
            transform: `translateX(${rightX}px)`,
            opacity: containerOpacity,
            backdropFilter: "blur(10px)",
          }}
        />
      </div>

      {/* Faint text */}
      <div
        style={{
          position: "absolute",
          bottom: 200,
          fontSize: 16,
          fontWeight: 500,
          color: "rgba(255, 255, 255, 0.4)",
          letterSpacing: 4,
          fontFamily: "Inter, system-ui, sans-serif",
          fontStyle: "italic",
          opacity: textOpacity,
        }}
      >
        Fate decides.
      </div>
    </AbsoluteFill>
  );
};
