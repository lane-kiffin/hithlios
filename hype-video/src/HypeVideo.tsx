import { AbsoluteFill, Sequence } from "remotion";
import { ColdOpen } from "./scenes/ColdOpen";
import { TensionBuild } from "./scenes/TensionBuild";
import { SlotSpin } from "./scenes/SlotSpin";
import { LockIn } from "./scenes/LockIn";
import { LiveTradeCut } from "./scenes/LiveTradeCut";
import { PNLMovement } from "./scenes/PNLMovement";
import { PowerStatement } from "./scenes/PowerStatement";
import { BigWin } from "./scenes/BigWin";
import { BrandStamp } from "./scenes/BrandStamp";
import { EndFrame } from "./scenes/EndFrame";

export const HypeVideo: React.FC = () => {
  return (
    <AbsoluteFill style={{ background: "#000" }}>
      {/* 0.00-0.80s | Cold open (0-24 frames) */}
      <Sequence from={0} durationInFrames={24}>
        <ColdOpen />
      </Sequence>

      {/* 0.80-2.20s | Brand tension build (24-66 frames) */}
      <Sequence from={24} durationInFrames={42}>
        <TensionBuild />
      </Sequence>

      {/* 2.20-4.50s | Slot machine spin (66-135 frames) */}
      <Sequence from={66} durationInFrames={69}>
        <SlotSpin />
      </Sequence>

      {/* 4.50-5.20s | Lock-in moment (135-156 frames) */}
      <Sequence from={135} durationInFrames={21}>
        <LockIn />
      </Sequence>

      {/* 5.20-6.80s | Smash cut to live trade (156-204 frames) */}
      <Sequence from={156} durationInFrames={48}>
        <LiveTradeCut />
      </Sequence>

      {/* 6.80-9.50s | PNL movement + text (204-285 frames) */}
      <Sequence from={204} durationInFrames={81}>
        <PNLMovement />
      </Sequence>

      {/* 9.50-11.50s | Power statement (285-345 frames) */}
      <Sequence from={285} durationInFrames={60}>
        <PowerStatement />
      </Sequence>

      {/* 11.50-14.50s | Big win moment (345-435 frames) */}
      <Sequence from={345} durationInFrames={90}>
        <BigWin />
      </Sequence>

      {/* 14.50-16.50s | Brand stamp (435-495 frames) */}
      <Sequence from={435} durationInFrames={60}>
        <BrandStamp />
      </Sequence>

      {/* 16.50-19.00s | End frame (495-570 frames) */}
      <Sequence from={495} durationInFrames={75}>
        <EndFrame />
      </Sequence>
    </AbsoluteFill>
  );
};
