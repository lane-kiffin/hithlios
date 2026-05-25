import {
  AbsoluteFill,
  Video,
  staticFile,
  useCurrentFrame,
  interpolate,
  Easing,
} from "remotion";

export const LiveTradeCut: React.FC = () => {
  const frame = useCurrentFrame();

  // Video scales in with subtle push
  const scale = interpolate(frame, [0, 20], [0.95, 1], {
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });

  // Opacity
  const opacity = interpolate(frame, [0, 6], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill style={{ background: "#000", justifyContent: "center", alignItems: "center" }}>
      {/* Subtle ambient glow */}
      <div
        style={{
          position: "absolute",
          width: 500,
          height: 700,
          background: "radial-gradient(ellipse, rgba(51, 242, 128, 0.08) 0%, transparent 60%)",
          filter: "blur(60px)",
        }}
      />

      {/* Video from Rotato (already has 3D iPhone) */}
      <Video
        src={staticFile("trade-recording.mp4")}
        startFrom={60}
        style={{
          height: "85%",
          transform: `scale(${scale})`,
          opacity,
        }}
      />
    </AbsoluteFill>
  );
};
