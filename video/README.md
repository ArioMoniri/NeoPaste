# NeoPaste videos

[Remotion](https://www.remotion.dev) sources for the two videos:

| Composition | Output | Used for |
| --- | --- | --- |
| `Launch` | `docs/media/neopaste-launch.mp4` (1920×1080, 35 s) | Launch posts and the README link |
| `AppPreview` | `fastlane/app-previews/en-US/01_save.mp4` (1920×1080, 26.5 s) | Mac App Store app preview |

`public/screen.mp4` is a real screen recording of NeoPaste 1.5.0 on macOS 26, made with [Recordly](https://github.com/webadderall/Recordly); the key caps in it are drawn live by [KeyViz](https://github.com/mulaRahul/keyviz). `public/backdrop.mp4` and `backdrop.png` were generated with Higgsfield. The step captions are added in Remotion (`STEPS` in `src/shared.tsx`).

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
