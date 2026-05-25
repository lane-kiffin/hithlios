import {
  AbsoluteFill,
  Video,
  staticFile,
  useCurrentFrame,
  interpolate,
} from "remotion";

export const PowerStatement: React.FC = () => {
  const frame = useCurrentFrame();

  // Previous text fades out
  const prevTextOpacity = interpolate(frame, [0, 12], [1, 0], { extrapolateRight: "clamp" });

  // New text entrance - confident, strong ease-out, NO bounce
  const newTextProgress = interpolate(frame, [15, 35], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const newTextY = interpolate(newTextProgress, [0, 1], [30, 0]);
  const newTextOpacity = interpolate(newTextProgress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // Background darkens slightly behind text
  const bgDarken = interpolate(frame, [10, 25], [0, 0.4], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill style={{ background: "#000" }}>
      {/* Darken overlay on left */}
      <div
        style={{
          position: "absolute",
          left: 0,
          top: 0,
          bottom: 0,
          width: "55%",
          background: `linear-gradient(90deg, rgba(0, 0, 0, ${bgDarken}) 0%, transparent 100%)`,
        }}
      />

      {/* Previous text fading out */}
      <div
        style={{
          position: "absolute",
          left: 120,
          top: "50%",
          transform: "translateY(-50%)",
          opacity: prevTextOpacity,
        }}
      >
        <div
          style={{
            fontSize: 56,
            fontWeight: 800,
            color: "white",
            fontFamily: "Inter, system-ui, sans-serif",
            lineHeight: 1.15,
            maxWidth: 500,
          }}
        >
          You don't choose
          <br />
          <span style={{ color: "rgba(255, 255, 255, 0.6)" }}>the trade.</span>
        </div>
      </div>

      {/* New power statement */}
      <div
        style={{
          position: "absolute",
          left: 120,
          top: "50%",
          transform: `translateY(-50%) translateY(${newTextY}px)`,
          opacity: newTextOpacity,
        }}
      >
        <div
          style={{
            fontSize: 72,
            fontWeight: 900,
            color: "white",
            fontFamily: "Inter, system-ui, sans-serif",
            letterSpacing: -1,
          }}
        >
          1000x leverage.
        </div>
        <div
          style={{
            marginTop: 16,
            fontSize: 24,
            fontWeight: 500,
            color: "rgba(255, 255, 255, 0.5)",
            fontFamily: "Inter, system-ui, sans-serif",
          }}
        >
          Real positions. Real markets.
        </div>
      </div>

      {/* Video - right side (Rotato already has 3D iPhone) */}
      <div
        style={{
          position: "absolute",
          right: 80 + 100, // Offset from previous scene
          top: "50%",
          transform: "translateY(-50%)",
        }}
      >
        <Video
          src={staticFile("trade-recording.mp4")}
          startFrom={189}
          style={{
            height: 650,
          }}
        />
      </div>
    </AbsoluteFill>
  );
};
