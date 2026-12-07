# NeoPaste report relay

A tiny Cloudflare Worker that turns a report sent from the app (Settings → About → Report a Problem or Suggest a Feature) into a GitHub issue. The GitHub token stays in the Worker as a secret; the app never holds it, and people filing a report never leave the app or need a GitHub account.

Without the relay, the app falls back to a ready-to-send email (or, with no mail account, puts the report on the clipboard).

## Deploy (once, about five minutes)

1. **Make a GitHub token.** github.com → Settings → Developer settings → Fine-grained tokens → Generate new token.
   - Repository access: only `ArioMoniri/NeoPaste`.
   - Permissions: **Issues: Read and write**. Nothing else.
2. **Deploy the Worker** (needs a free Cloudflare account and Node.js):

   ```bash
   cd relay
   npx wrangler login
   npx wrangler deploy
   npx wrangler secret put GITHUB_TOKEN
   ```

   Paste the token when asked. `deploy` prints the address, like `https://neopaste-relay.<you>.workers.dev`.
3. **Check it:** `curl https://neopaste-relay.<you>.workers.dev/health` answers `ok`.
4. **Point the app at it:** in `NeoPaste/Info.plist`, put that address in `NeoPasteFeedbackRelay`.
5. **Optional rate limit:** see the comment in `wrangler.toml`.

## Email fallback

Put the address reports should go to in `NeoPaste/Info.plist` → `NeoPasteFeedbackEmail`. If it is empty, a report that can't be sent through the relay is copied to the clipboard instead.

## What it accepts

`POST /issue` with JSON `form` (`bug_report`, `feature_request` or `feedback`), `title` (up to 200 characters) and `body` (up to 20,000). Labels are chosen by the Worker from the form name, plus `from-app`; anything else in the request is ignored.
