import {Composition} from 'remotion';
import {Launch, LAUNCH_FRAMES} from './Launch';
import {AppPreview, PREVIEW_FRAMES} from './AppPreview';

export const Root = () => (
  <>
    <Composition id="Launch" component={Launch} width={1920} height={1080} fps={30} durationInFrames={LAUNCH_FRAMES} />
    {/* Mac App Store app previews: 1920×1080, 15–30 seconds, footage of the app itself. */}
    <Composition id="AppPreview" component={AppPreview} width={1920} height={1080} fps={30} durationInFrames={PREVIEW_FRAMES} />
  </>
);
