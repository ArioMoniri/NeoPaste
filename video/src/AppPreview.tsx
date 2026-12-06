import React from 'react';
import {AbsoluteFill, OffthreadVideo, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {KeyCaption} from './shared';

export const PREVIEW_FRAMES = Math.round(19.5 * 30);

/** App Store preview: the screen recording only, full height, with the shortcut named. */
export const AppPreview: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  return (
    <AbsoluteFill style={{backgroundColor: 'black'}}>
      {/* A blurred copy fills the sides, since the recording is 16:10. */}
      <OffthreadVideo src={staticFile('screen.mp4')} muted style={{position: 'absolute', width: '100%', height: '100%', objectFit: 'cover', filter: 'blur(40px)', transform: 'scale(1.1)'}} />
      <OffthreadVideo src={staticFile('screen.mp4')} muted style={{position: 'absolute', left: 96, top: 0, width: 1728, height: 1080}} />
      <AbsoluteFill style={{alignItems: 'center', justifyContent: 'flex-end', paddingBottom: 150}}>
        <KeyCaption seconds={frame / fps} scale={1.1} />
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
