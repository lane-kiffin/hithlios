import {
  AbsoluteFill,
  useCurrentFrame,
  interpolate,
  Easing,
} from "remotion";

// Spinning content inside fixed container
const SlotContainer: React.FC<{
  items: string[];
  label: string;
}> = ({ items, label }) => {
  const frame = useCurrentFrame();

  // Speed ramps up then holds
  const spinSpeed = interpolate(frame, [0, 20, 60], [2, 18, 18], {
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.quad),
  });

  const spinIndex = Math.floor((frame * spinSpeed) / 6) % items.length;

  // Motion blur based on speed
  const blurAmount = interpolate(spinSpeed, [2, 18], [0, 4]);

  return (
    <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 12 }}>
      {/* Label */}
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

      {/* Container - FIXED, content spins inside */}
      <div
        style={{
          width: 140,
          height: 100,
          position: "relative",
          borderRadius: 18,
          overflow: "hidden",
          background: "rgba(0, 0, 0, 0.6)",
          border: "1px solid rgba(255, 255, 255, 0.08)",
          backdropFilter: "blur(20px)",
        }}
      >
        {/* Top gradient */}
        <div
          style={{
            position: "absolute",
            top: 0,
            left: 0,
            right: 0,
            height: "40%",
            background: "linear-gradient(180deg, rgba(255,255,255,0.04) 0%, transparent 100%)",
            pointerEvents: "none",
          }}
        />

        {/* Spinning content */}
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
              filter: `blur(${blurAmount}px)`,
            }}
          >
            {items[spinIndex]}
          </span>
        </div>
      </div>
    </div>
  );
};

export const SlotSpin: React.FC = () => {
  const frame = useCurrentFrame();

  // Container opacity
  const opacity = interpolate(frame, [0, 8], [0, 1], { extrapolateRight: "clamp" });

  const assets = ["BTC", "ETH", "SOL", "DOGE", "XRP", "AVAX"];
  const leverages = ["10x", "50x", "100x", "500x", "750x", "1000x"];
  const sides = ["LONG", "SHORT"];

  return (
    <AbsoluteFill style={{ background: "#000", justifyContent: "center", alignItems: "center" }}>
      {/* Subtle background */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          background: "radial-gradient(ellipse at center, rgba(20, 15, 25, 1) 0%, rgba(0, 0, 0, 1) 70%)",
        }}
      />

      {/* Slots row */}
      <div style={{ display: "flex", gap: 24, opacity }}>
        <SlotContainer items={assets} label="ASSET" />
        <SlotContainer items={leverages} label="LEVERAGE" />
        <SlotContainer items={sides} label="SIDE" />
      </div>
    </AbsoluteFill>
  );
};
