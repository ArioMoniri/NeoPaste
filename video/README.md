# NeoPaste videos

[Remotion](https://www.remotion.dev) sources for the two videos:

| Composition | Output | Used for |
| --- | --- | --- |
| `Launch` | `docs/media/neopaste-launch.mp4` (1920×1080, 35 s) | Launch posts and the README link |
| `AppPreview` | `fastlane/app-previews/en-US/01_save.mp4` (1920×1080, 26.7 s) | Mac App Store app preview |

`public/screen.mp4` is a real screen recording of NeoPaste on macOS 26, recorded and exported with [Recordly](https://github.com/webadderall/Recordly): the framed screen, the shadow and the zooms that follow the cursor are Recordly's. The key caps and click rings in it are drawn live by [KeyViz](https://github.com/mulaRahul/keyviz). `public/backdrop.mp4` and `backdrop.png` were generated with Higgsfield. Remotion adds the step captions (`STEPS` in `src/shared.tsx`), the intro and the outro.

The README GIF is the `AppPreview` render, scaled down:

```bash
ffmpeg -i out/neopaste-app-preview.mp4 -vf "fps=15,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=64:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" ../docs/media/demo.gif
```

```bash
npm install
```

```bash
npm run render:launch
```

```bash
npm run render:preview
```

Remotion is free for individuals and small teams; check its license before using it in a company.
