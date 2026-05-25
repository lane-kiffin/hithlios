import {
  AbsoluteFill,
  useCurrentFrame,
  useVideoConfig,
  interpolate,
  spring,
} from "remotion";

// Locked slot with punch animation
const LockedSlot: React.FC<{
  value: string;
  label: string;
  lockFrame: number;
  color: string;
}> = ({ value, label, lockFrame, color }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const isLocked = frame >= lockFrame;

  // Scale punch on lock
  const lockSpring = spring({
    frame: frame - lockFrame,
    fps,
    config: { damping: 12, stiffness: 300 },
  });
  const scale = isLocked ? interpolate(lockSpring, [0, 1], [1.04, 1]) : 1;

  // Flash on lock
  const flashOpacity = interpolate(
    frame,
    [lockFrame, lockFrame + 1, lockFrame + 4],
    [0, 0.8, 0],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );

  // Glow after lock
  const glowOpacity = isLocked
    ? interpolate(frame, [lockFrame, lockFrame + 8], [0, 0.6], { extrapolateRight: "clamp" })
    : 0;

  return (
    <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
      <span
        style={{
          fontSize: 11,
          fontWeight: 700,
          color: "rgba(255, 255, 255, 0.4)",
          letterSpacing: 3,
          fontFamily: "Inter, system-ui, sans-serif",
        }}
      >
        {label}
      </span>

      <div style={{ position: "relative" }}>
        {/* Glow behind */}
        <div
          style={{
            position: "absolute",
            inset: -10,
            borderRadius: 28,
            background: color,
            filter: "blur(20px)",
            opacity: glowOpacity * 0.4,
          }}
        />

        {/* Container */}
        <div
          style={{
            width: 140,
            height: 100,
            position: "relative",
            borderRadius: 18,
            overflow: "hidden",
            background: "rgba(0, 0, 0, 0.6)",
            border: isLocked ? `2px solid ${color}` : "1px solid rgba(255, 255, 255, 0.08)",
            backdropFilter: "blur(20px)",
            transform: `scale(${scale})`,
            boxShadow: isLocked ? `0 0 30px ${color}40` : "none",
          }}
        >
          {/* Flash overlay */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              background: color,
              opacity: flashOpacity,
              borderRadius: 16,
            }}
          />

          {/* Value */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
            }}
          >
            <span
              style={{
                fontSize: 28,
                fontWeight: 900,
                color: "white",
                fontFamily: "Inter, system-ui, sans-serif",
              }}
            >
              {value}
            </span>
          </div>
        </div>
      </div>
    </div>
  );
};

export const LockIn: React.FC = () => {
  const frame = useCurrentFrame();

  return (
    <AbsoluteFill style={{ background: "#000", justifyContent: "center", alignItems: "center" }}>
      {/* Background */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          background: "radial-gradient(ellipse at center, rgba(20, 15, 25, 1) 0%, rgba(0, 0, 0, 1) 70%)",
        }}
      />

      {/* Slots - lock left → middle → right */}
      <div style={{ display: "flex", gap: 24 }}>
        <LockedSlot value="BTC" label="ASSET" lockFrame={3} color="rgba(255, 150, 100, 0.8)" />
        <LockedSlot value="1000x" label="LEVERAGE" lockFrame={9} color="rgba(255, 200, 100, 0.8)" />
        <LockedSlot value="LONG" label="SIDE" lockFrame={15} color="rgba(51, 242, 128, 0.8)" />
      </div>
    </AbsoluteFill>
  );
};
