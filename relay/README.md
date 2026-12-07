# NeoPaste report relay

A tiny Cloudflare Worker that turns a report sent from the app (Settings → About → Report a Problem or Suggest a Feature) into a GitHub issue. The GitHub token stays in the Worker as a secret; the app never holds it, and people filing a report never leave the app or need a GitHub account.

Without the relay, the app falls back to a ready-to-send email (or, with no mail account, puts the report on the clipboard).

## Deploy in the browser (once, about ten minutes, no Terminal)

1. **Make a GitHub token** at https://github.com/settings/personal-access-tokens/new
   - Token name: `NeoPaste relay`. Expiration: the longest offered (a year); renew it when GitHub emails you.
   - Repository access: **Only select repositories** → `ArioMoniri/NeoPaste`.
   - Permissions → Repository permissions → **Issues: Read and write**. Leave everything else as it is.
   - **Generate token**, and copy it (it starts with `github_pat_`). It is shown only once.
2. **Make a Cloudflare account** at https://dash.cloudflare.com/sign-up (free; no card needed).
3. **Create the Worker:** https://dash.cloudflare.com → **Workers & Pages** (left side) → **Create** → **Create Worker** (or "Start with Hello World") → name it `neopaste-relay` → **Deploy**.
4. **Put the code in:** on the Worker's page, **Edit code**. Select everything in `worker.js` there, delete it, paste the whole of [`relay/worker.js`](worker.js) from this repository (open it on GitHub, press the **Copy raw file** button), then **Deploy**.
5. **Give it the token:** on the Worker's page → **Settings** → **Variables and Secrets** → **Add** → Type **Secret**, Variable name `GITHUB_TOKEN`, Value: the token from step 1 → **Deploy**.
6. **Check it:** open `https://neopaste-relay.<your-subdomain>.workers.dev/health` (the address is shown on the Worker's page under **Domains & Routes**). It should say `ok`.
7. **Point the app at it:** put that address (without `/health`) in `NeoPaste/Info.plist` → `NeoPasteFeedbackRelay`, or send it to whoever builds the app.

## Deploy from Terminal (alternative)

Needs Node.js. With the token from step 1 above:

```bash
cd relay
npx wrangler login
npx wrangler deploy
npx wrangler secret put GITHUB_TOKEN
```

Paste the token when asked. `deploy` prints the address. The rate limit uses the KV namespace bound as `RATE_LIMIT` in `wrangler.toml`.

## Email fallback

The address reports should go to is in `NeoPaste/Info.plist` → `NeoPasteFeedbackEmail`. If it is empty, a report that can't be sent through the relay is copied to the clipboard instead.

## What it accepts

`POST /issue` with JSON `form` (`bug_report`, `feature_request` or `feedback`), `title` (up to 200 characters) and `body` (up to 20,000). Labels are chosen by the Worker from the form name, plus `from-app`; anything else in the request is ignored.
