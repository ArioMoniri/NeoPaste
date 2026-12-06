import React from 'react';
import {AbsoluteFill, Img, OffthreadVideo, interpolate, spring, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';

export const INK = '#141a22';
export const TEAL = '#16a8a0';
export const FONT = 'Inter, "Helvetica Neue", "DejaVu Sans", sans-serif';

/** Shortcuts pressed in the screen recording, in seconds from its start. */
export const KEYS: {from: number; to: number; keys: string[]; label: string}[] = [
  {from: 1.5, to: 2.6, keys: ['⌘', 'A'], label: 'Select'},
  {from: 2.6, to: 3.9, keys: ['⌘', 'C'], label: 'Copy'},
  {from: 3.9, to: 6.6, keys: ['⇧', '⌘', 'S'], label: 'Saved as a file'},
  {from: 8.5, to: 9.8, keys: ['⌘', 'C'], label: 'Copy a link'},
  {from: 9.8, to: 12.5, keys: ['⇧', '⌘', 'S'], label: 'Saved as a file'},
  {from: 14.4, to: 15.7, keys: ['⇧', '⌃', '⌘', '4'], label: 'Copy a screenshot'},
  {from: 15.7, to: 18.4, keys: ['⇧', '⌘', 'S'], label: 'Saved as a file'},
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

const Key: React.FC<{children: string; scale: number}> = ({children, scale}) => (
  <div
    style={{
      minWidth: 58 * scale,
      height: 58 * scale,
      padding: `0 ${12 * scale}px`,
      boxSizing: 'border-box',
      borderRadius: 14 * scale,
      background: 'linear-gradient(#ffffff, #eef1f4)',
      boxShadow: `0 ${2 * scale}px 0 rgba(0,0,0,0.25), inset 0 0 0 1px rgba(20,26,34,0.12)`,
      color: INK,
      fontSize: 30 * scale,
      fontWeight: 600,
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
    }}
  >
    {children}
  </div>
);

/** A pill that names the shortcut being pressed at `seconds` of the recording. */
export const KeyCaption: React.FC<{seconds: number; scale?: number}> = ({seconds, scale = 1}) => {
  const {fps} = useVideoConfig();
  const current = KEYS.find((k) => seconds >= k.from && seconds < k.to);
  if (!current) return null;
  const local = (seconds - current.from) * fps;
  const pop = spring({frame: local, fps, config: {damping: 16, stiffness: 220}});
  const out = interpolate(seconds, [current.to - 0.2, current.to], [1, 0], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});
  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: 12 * scale,
        padding: `${12 * scale}px ${26 * scale}px ${12 * scale}px ${14 * scale}px`,
        borderRadius: 999,
        background: 'rgba(20,26,34,0.86)',
        boxShadow: '0 18px 50px rgba(20,26,34,0.28)',
        fontFamily: FONT,
        opacity: Math.min(pop, 1) * out,
        transform: `scale(${0.9 + 0.1 * pop})`,
      }}
    >
      {current.keys.map((k, i) => (
        <Key key={i} scale={scale}>{k}</Key>
      ))}
      <span style={{color: 'white', fontSize: 30 * scale, fontWeight: 500, marginLeft: 8 * scale}}>{current.label}</span>
    </div>
  );
};
