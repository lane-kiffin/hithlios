import { Composition } from "remotion";
import { HypeVideo } from "./HypeVideo";
import { HitOfTheDay } from "./HitOfTheDay";
import { CoinFlip } from "./CoinFlip";

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="HypeVideo"
        component={HypeVideo}
        durationInFrames={570}
        fps={30}
        width={1920}
        height={1080}
        defaultProps={{}}
      />
      <Composition
        id="HitOfTheDay"
        component={HitOfTheDay}
        durationInFrames={1920}
        fps={60}
        width={1080}
        height={1080}
        defaultProps={{}}
      />
      <Composition
        id="CoinFlip"
        component={CoinFlip}
        durationInFrames={900}
        fps={60}
        width={1920}
        height={1080}
        defaultProps={{}}
      />
    </>
  );
};
