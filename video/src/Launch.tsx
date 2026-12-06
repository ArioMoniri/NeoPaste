import React from 'react';
import {AbsoluteFill, Img, OffthreadVideo, Sequence, interpolate, spring, staticFile, useCurrentFrame, useVideoConfig} from 'remotion';
import {Backdrop, FONT, INK, Logo, SCREEN_SECONDS, StepCaption} from './shared';

const INTRO = 90;
const RATE = 1.15;
const DEMO = Math.round((SCREEN_SECONDS / RATE) * 30);
const FEATURES = 150;
const OUTRO = 105;
const SHADOW = '0 2px 24px rgba(8,30,50,0.45)';
export const LAUNCH_FRAMES = INTRO + DEMO + FEATURES + OUTRO;

const fade = (frame: number, total: number, edge = 12) =>
  interpolate(frame, [0, edge, total - edge, total], [0, 1, 1, 0], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});

const Intro: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  const arrive = spring({frame, fps, config: {damping: 14, stiffness: 120}});
  const text = spring({frame: frame - 14, fps, config: {damping: 18}});
  return (
    <AbsoluteFill style={{opacity: fade(frame, INTRO, 10), alignItems: 'center', justifyContent: 'center', fontFamily: FONT}}>
      <div style={{transform: `scale(${0.7 + 0.3 * arrive})`, opacity: arrive}}>
        <Logo size={260} />
      </div>
      <div style={{marginTop: 54, fontSize: 104, fontWeight: 700, color: 'white', textShadow: SHADOW, letterSpacing: -3, opacity: text, transform: `translateY(${(1 - text) * 24}px)`}}>
        NeoPaste
      </div>
      <div style={{marginTop: 10, fontSize: 40, color: 'rgba(255,255,255,0.86)', textShadow: SHADOW, opacity: text}}>Save your clipboard as a file.</div>
    </AbsoluteFill>
  );
};

/** The screen recording inside the MacBook frame, with each step named underneath. */
const Demo: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  const seconds = (frame / fps) * RATE;
  const rise = spring({frame, fps, config: {damping: 20, stiffness: 90}});
  const width = 1420;
  const k = width / 3944;
  return (
    <AbsoluteFill style={{opacity: fade(frame, DEMO, 14), alignItems: 'center'}}>
      <div style={{position: 'relative', width, height: 2564 * k, marginTop: 10, transform: `translateY(${(1 - rise) * 60}px) scale(${0.96 + 0.04 * rise})`}}>
        <div style={{position: 'absolute', left: 458 * k, top: 298 * k, width: 3028 * k, height: 1968 * k, overflow: 'hidden', borderRadius: 16, background: 'black'}}>
          <OffthreadVideo src={staticFile('screen.mp4')} playbackRate={RATE} muted style={{width: '100%', height: '100%', objectFit: 'cover'}} />
        </div>
        <Img src={staticFile('macbook-frame.png')} style={{position: 'absolute', inset: 0, width: '100%', height: '100%'}} />
      </div>
      <div style={{position: 'absolute', bottom: 44, height: 96, display: 'flex', alignItems: 'center'}}>
        <StepCaption seconds={seconds} scale={1.1} />
      </div>
    </AbsoluteFill>
  );
};

const CARDS = [
  {image: 'menu.png', zoom: 2.6, origin: '100% 0%', title: 'Everything in the menu bar', text: 'Pick a format, reopen a recent file, append to the last one.'},
  {image: 'review.png', zoom: 1.12, origin: '50% 0%', title: 'Review before saving', text: 'Edit the text, name the file, choose the format.'},
  {image: 'batch.png', zoom: 1.4, origin: '50% 0%', title: 'Batch Mode', text: 'Every copy is saved into one dated folder.'},
];

const Features: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  return (
    <AbsoluteFill style={{opacity: fade(frame, FEATURES, 12), fontFamily: FONT, alignItems: 'center', justifyContent: 'center'}}>
      <div style={{display: 'flex', gap: 44}}>
        {CARDS.map((card, i) => {
          const s = spring({frame: frame - i * 7, fps, config: {damping: 18, stiffness: 110}});
          return (
            <div
              key={card.image}
              style={{
                width: 560,
                borderRadius: 36,
                overflow: 'hidden',
                background: 'rgba(255,255,255,0.9)',
                boxShadow: '0 30px 80px rgba(20,26,34,0.18), inset 0 0 0 1px rgba(255,255,255,0.8)',
                opacity: s,
                transform: `translateY(${(1 - s) * 50}px)`,
              }}
            >
              <div style={{width: 560, height: 350, overflow: 'hidden'}}>
                <Img src={staticFile(card.image)} style={{width: 560, height: 350, objectFit: 'cover', objectPosition: 'center top', display: 'block', transform: `scale(${card.zoom})`, transformOrigin: card.origin}} />
              </div>
              <div style={{padding: '28px 34px 36px'}}>
                <div style={{fontSize: 34, fontWeight: 650, color: INK}}>{card.title}</div>
                <div style={{marginTop: 10, fontSize: 25, lineHeight: 1.35, color: 'rgba(20,26,34,0.68)'}}>{card.text}</div>
              </div>
            </div>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};

const Outro: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  const s = spring({frame, fps, config: {damping: 16}});
  return (
    <AbsoluteFill style={{opacity: interpolate(frame, [0, 12], [0, 1], {extrapolateRight: 'clamp'}), alignItems: 'center', justifyContent: 'center', fontFamily: FONT}}>
      <div style={{transform: `scale(${0.85 + 0.15 * s})`}}>
        <Logo size={170} />
      </div>
      <div style={{marginTop: 44, fontSize: 68, fontWeight: 700, color: 'white', textShadow: SHADOW, letterSpacing: -2}}>Copy. Press ⇧⌘S. Done.</div>
      <div style={{marginTop: 14, fontSize: 32, color: 'rgba(255,255,255,0.86)', textShadow: SHADOW}}>Free for personal use · macOS 13 or later</div>
      <div style={{marginTop: 40, padding: '16px 34px', borderRadius: 999, background: 'white', color: INK, fontSize: 30, fontWeight: 600}}>
        github.com/ArioMoniri/NeoPaste
      </div>
    </AbsoluteFill>
  );
};

export const Launch: React.FC = () => (
  <AbsoluteFill>
    <Backdrop />
    <Sequence durationInFrames={INTRO + 10}>
      <Backdrop video />
    </Sequence>
    <Sequence durationInFrames={INTRO}>
      <Intro />
    </Sequence>
    <Sequence from={INTRO} durationInFrames={DEMO}>
      <Demo />
    </Sequence>
    <Sequence from={INTRO + DEMO} durationInFrames={FEATURES}>
      <Features />
    </Sequence>
    <Sequence from={INTRO + DEMO + FEATURES} durationInFrames={OUTRO}>
      <Outro />
    </Sequence>
  </AbsoluteFill>
);
