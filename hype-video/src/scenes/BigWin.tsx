import {
  AbsoluteFill,
  Video,
  staticFile,
  useCurrentFrame,
  interpolate,
} from "remotion";

// Directional streak particle
const Streak: React.FC<{ id: number; startFrame: number }> = ({ id, startFrame }) => {
  const frame = useCurrentFrame();
  const localFrame = frame - startFrame;
  if (localFrame < 0) return null;

  const angle = -15 + (id % 3) * 15;
  const speed = 25 + (id % 5) * 8;
  const startX = 960 + (id % 7 - 3) * 100;
  const startY = 540 + (id % 5 - 2) * 80;

  const x = startX + Math.cos((angle * Math.PI) / 180) * localFrame * speed;
  const y = startY + Math.sin((angle * Math.PI) / 180) * localFrame * speed;

  const opacity = interpolate(localFrame, [0, 3, 15, 25], [0, 0.8, 0.6, 0], { extrapolateRight: "clamp" });
  const length = interpolate(localFrame, [0, 5, 15], [10, 60, 40], { extrapolateRight: "clamp" });

  const colors = ["rgba(51, 242, 128, 0.8)", "rgba(255, 255, 255, 0.6)", "rgba(102, 217, 255, 0.7)"];

  return (
    <div
      style={{
        position: "absolute",
        left: x,
        top: y,
        width: length,
        height: 2,
        background: `linear-gradient(90deg, ${colors[id % 3]}, transparent)`,
        transform: `rotate(${angle}deg)`,
        opacity,
        borderRadius: 1,
      }}
    />
  );
};

export const BigWin: React.FC = () => {
  const frame = useCurrentFrame();

  // Green glow radiates outward
  const glowScale = interpolate(frame, [0, 40], [0.8, 1.5], { extrapolateRight: "clamp" });
  const glowOpacity = interpolate(frame, [0, 20, 60, 90], [0, 0.5, 0.4, 0.2], { extrapolateRight: "clamp" });

  // Video scales down slightly
  const videoScale = interpolate(frame, [20, 50], [1, 0.9], { extrapolateRight: "clamp" });

  // Pulse
  const pulseIntensity = interpolate(Math.sin(frame * 0.15), [-1, 1], [0.8, 1.2]);

  // Generate streaks
  const streaks = Array.from({ length: 20 }, (_, i) => ({
    id: i,
    startFrame: 10 + (i % 8) * 3,
  }));

  return (
    <AbsoluteFill style={{ background: "#000" }}>
      {/* Radial glow from center */}
      <div
        style={{
          position: "absolute",
          left: "50%",
          top: "50%",
          transform: `translate(-50%, -50%) scale(${glowScale})`,
          width: 800,
          height: 800,
          borderRadius: "50%",
          background: "radial-gradient(circle, rgba(51, 242, 128, 0.4) 0%, rgba(51, 242, 128, 0.1) 40%, transparent 70%)",
          filter: "blur(60px)",
          opacity: glowOpacity * pulseIntensity,
        }}
      />

      {/* Directional streaks */}
      {streaks.map((s) => (
        <Streak key={s.id} {...s} />
      ))}

      {/* Video centered (Rotato already has 3D iPhone) */}
      <div
        style={{
          position: "absolute",
          left: "50%",
          top: "50%",
          transform: `translate(-50%, -50%) scale(${videoScale})`,
        }}
      >
        <Video
          src={staticFile("trade-recording.mp4")}
          startFrom={249}
          style={{
            height: 700,
          }}
        />
      </div>
    </AbsoluteFill>
  );
};
