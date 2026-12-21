import React from "react";
import { Composition } from "remotion";
import { FinalWrap } from "./FinalWrap";
import { defaultProps, FPS, type FinalWrapProps } from "./props";

export const RemotionRoot: React.FC = () => {
  return (
    <Composition
      id="FinalWrap"
      component={FinalWrap}
      durationInFrames={FPS * 10}
      fps={FPS}
      width={1080}
      height={1920}
      defaultProps={defaultProps}
      calculateMetadata={({ props }: { props: FinalWrapProps }) => {
        const seconds = Math.max(1, Number(props.durationInSeconds) || 10);
        return { durationInFrames: Math.max(1, Math.round(seconds * FPS)), fps: FPS };
      }}
    />
  );
};
