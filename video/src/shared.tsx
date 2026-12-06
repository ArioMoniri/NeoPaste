import React from 'react';
import {AbsoluteFill, Img, OffthreadVideo, interpolate, spring, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';

export const INK = '#141a22';
export const TEAL = '#16a8a0';
export const FONT = 'Inter, "Helvetica Neue", "DejaVu Sans", sans-serif';

/** Length of the screen recording. It was recorded and exported with Recordly (frame, shadow,
 *  cursor zooms); the key caps in it are KeyViz. */
export const SCREEN_SECONDS = 29.6;

/** What is happening in the screen recording, in seconds from its start. */
export const STEPS: {from: number; to: number; step: string; label: string}[] = [
  {from: 0.3, to: 3.9, step: '1', label: 'Copy anything. Here: formatted text'},
  {from: 3.9, to: 8.3, step: '⇧⌘S', label: 'It is a file: .rtf, formatting kept'},
  {from: 8.3, to: 13.3, step: '2', label: 'Copy an image'},
  {from: 13.3, to: 17.8, step: '⇧⌘S', label: 'Saved as a .png, next to the first file'},
  {from: 17.8, to: 26.8, step: '3', label: 'Menu bar → Review and Edit: rotate, crop, resize'},
  {from: 26.8, to: 29.5, step: '✓', label: 'The edited image is saved too'},
];

export const Backdrop: React.FC<{video?: boolean; dim?: number}> = ({video = false, dim = 0}) => (
  <AbsoluteFill style={{backgroundColor: '#dfeef2'}}>
    {video ? (
      <OffthreadVideo src={staticFile('backdrop.mp4')} muted style={{width: '100%', height: '100%', objectFit: 'cover'}} />
    ) : (
      <Img src={staticFile('backdrop.png')} style={{width: '100%', height: '100%', objectFit: 'cover'}} />
    )}
    <AbsoluteFill style={{backgroundColor: `rgba(255,255,255,${dim})`}} />
  </AbsoluteFill>
);

/** The logo on a slowly turning halo, as in the app. */
export const Logo: React.FC<{size: number}> = ({size}) => {
  const frame = useCurrentFrame();
  return (
    <div style={{width: size, height: size, position: 'relative'}}>
      <div
        style={{
          position: 'absolute',
          inset: -size * 0.18,
          borderRadius: '50%',
          background: 'conic-gradient(from 0deg, #35d6c8, #6aa8ff, #b58cff, #ffd27a, #35d6c8)',
          filter: `blur(${size * 0.2}px)`,
          opacity: 0.75,
          transform: `rotate(${frame * 1.2}deg)`,
        }}
      />
      <Img src={staticFile('logo.png')} style={{position: 'absolute', inset: 0, width: size, height: size}} />
    </div>
  );
};

/** A pill that says what the recording shows at `seconds`. */
export const StepCaption: React.FC<{seconds: number; scale?: number}> = ({seconds, scale = 1}) => {
  const {fps} = useVideoConfig();
  const current = STEPS.find((k) => seconds >= k.from && seconds < k.to);
  if (!current) return null;
  const pop = spring({frame: (seconds - current.from) * fps, fps, config: {damping: 16, stiffness: 220}});
  const out = interpolate(seconds, [current.to - 0.2, current.to], [1, 0], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});
  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: 16 * scale,
        padding: `${10 * scale}px ${28 * scale}px ${10 * scale}px ${10 * scale}px`,
        borderRadius: 999,
        background: 'rgba(20,26,34,0.88)',
        boxShadow: '0 18px 50px rgba(20,26,34,0.28)',
        fontFamily: FONT,
        opacity: Math.min(pop, 1) * out,
        transform: `scale(${0.9 + 0.1 * pop})`,
      }}
    >
      <div
        style={{
          minWidth: 52 * scale,
          height: 52 * scale,
          padding: `0 ${14 * scale}px`,
          boxSizing: 'border-box',
          borderRadius: 999,
          background: TEAL,
          color: 'white',
          fontSize: 28 * scale,
          fontWeight: 700,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        {current.step}
      </div>
      <span style={{color: 'white', fontSize: 30 * scale, fontWeight: 500}}>{current.label}</span>
    </div>
  );
};
