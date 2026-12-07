// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//
// Files reports sent from the NeoPaste app as GitHub issues, so people never have to leave the
// app or have a GitHub account. The GitHub token lives here, as a secret, never in the app.
//
// POST /issue  {"form": "bug_report", "title": "...", "body": "...", "labels": ["bug"], "version": "1.8.0"}
//   -> 201 {"number": 42}
// GET  /health -> 200 ok

const REPO = "ArioMoniri/NeoPaste";
const FORMS = { bug_report: ["bug"], feature_request: ["enhancement"], feedback: [] };
const EXTRA_LABEL = "from-app";
const LIMITS = { title: 200, body: 20000 };
// Per address: at most this many reports in the window.
const RATE = { count: 5, seconds: 3600 };

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === "GET" && url.pathname === "/health") return new Response("ok");
    if (request.method !== "POST" || url.pathname !== "/issue") return json({ error: "not found" }, 404);
    if (!env.GITHUB_TOKEN) return json({ error: "relay is not configured" }, 503);

    let report;
    try {
      report = await request.json();
    } catch {
      return json({ error: "expected JSON" }, 400);
    }
    const form = String(report.form || "");
    const title = String(report.title || "").trim();
    const body = String(report.body || "").trim();
    if (!(form in FORMS)) return json({ error: "unknown form" }, 400);
    if (!title || title.length > LIMITS.title) return json({ error: "title missing or too long" }, 400);
    if (!body || body.length > LIMITS.body) return json({ error: "body missing or too long" }, 400);

    if (await limited(request, env)) return json({ error: "too many reports, try again later" }, 429);

    // Labels come from this list, never from the request, so nobody can add arbitrary ones.
    const labels = [...FORMS[form], EXTRA_LABEL];
    const response = await fetch(`https://api.github.com/repos/${REPO}/issues`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: "application/vnd.github+json",
        "User-Agent": "neopaste-relay",
        "X-GitHub-Api-Version": "2022-11-28",
      },
      body: JSON.stringify({ title, body, labels }),
    });
    if (!response.ok) return json({ error: `GitHub answered ${response.status}` }, 502);
    const issue = await response.json();
    return json({ number: issue.number }, 201);
  },
};

/// Counts reports per address with the optional RATE_LIMIT KV namespace; without it, no limit.
async function limited(request, env) {
  if (!env.RATE_LIMIT) return false;
  const address = request.headers.get("CF-Connecting-IP") || "unknown";
  const key = `r:${address}`;
  const count = parseInt((await env.RATE_LIMIT.get(key)) || "0", 10);
  if (count >= RATE.count) return true;
  await env.RATE_LIMIT.put(key, String(count + 1), { expirationTtl: RATE.seconds });
  return false;
}

function json(value, status = 200) {
  return new Response(JSON.stringify(value), { status, headers: { "Content-Type": "application/json" } });
}
