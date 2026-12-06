import React from 'react';
import {AbsoluteFill, OffthreadVideo, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {SCREEN_SECONDS, StepCaption} from './shared';

export const PREVIEW_FRAMES = Math.round(SCREEN_SECONDS * 30);

/** App Store preview: the Recordly screen recording, full frame, with each step named. */
export const AppPreview: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  return (
    <AbsoluteFill style={{backgroundColor: 'black'}}>
      <OffthreadVideo src={staticFile('screen.mp4')} muted style={{position: 'absolute', width: '100%', height: '100%'}} />
      <AbsoluteFill style={{alignItems: 'center', justifyContent: 'flex-end', paddingBottom: 26}}>
        <StepCaption seconds={frame / fps} scale={0.95} />
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
