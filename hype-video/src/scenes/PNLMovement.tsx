import {
  AbsoluteFill,
  Video,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
  Easing,
} from "remotion";

export const PNLMovement: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // Text entrance - fast upward slide with blur to crisp
  const textSpring = spring({
    frame: frame - 15,
    fps,
    config: { damping: 14, stiffness: 80 },
  });
  const textY = interpolate(textSpring, [0, 1], [40, 0]);
  const textOpacity = interpolate(textSpring, [0, 0.5], [0, 1], { extrapolateRight: "clamp" });
  const textBlur = interpolate(textSpring, [0, 0.6], [8, 0], { extrapolateRight: "clamp" });

  // Video slides right
  const videoX = interpolate(frame, [0, 30], [0, 100], {
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });

  return (
    <AbsoluteFill style={{ background: "#000" }}>
      {/* Text - left side */}
      <div
        style={{
          position: "absolute",
          left: 120,
          top: "50%",
          transform: `translateY(-50%) translateY(${textY}px)`,
          opacity: textOpacity,
          filter: `blur(${textBlur}px)`,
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

      {/* Video - right side (Rotato already has 3D iPhone) */}
      <div
        style={{
          position: "absolute",
          right: 80,
          top: "50%",
          transform: `translateY(-50%) translateX(${-videoX}px)`,
        }}
      >
        <Video
          src={staticFile("trade-recording.mp4")}
          startFrom={108}
          style={{
            height: 650,
          }}
        />
      </div>
    </AbsoluteFill>
  );
};
