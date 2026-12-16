#!/usr/bin/env node
/**
 * Zero-dependency Deterministic HTML Gameplay Trailer Validator & Starter Scaffolder.
 *
 * Cleanroom local verifier (zero telemetry, zero external account sign-in):
 *   - Enforces deterministic frame-seeking contract (`window.__seekTrailer(t)` + `#trailer-root[data-duration]`)
 *   - Rejects non-deterministic runtime calls (`Date.now()`, `performance.now()`, unseeded `Math.random()`, `setInterval`)
 *   - Verifies 0-2s cold-open gameplay hook, clip coverage (no accidental >0.15s black gaps), and final 2.5s+ endslate
 *   - Scaffolds a ready-to-render 16:9 or 9:16 HTML5 trailer composition + FFmpeg H.264/loudnorm delivery command
 *
 * Usage:
 *   node scripts/verify_trailer_timeline.mjs --self-test
 *   node scripts/verify_trailer_timeline.mjs --file trailer/index.html
 *   node scripts/verify_trailer_timeline.mjs --scaffold trailer --aspect 16:9 --duration 18 --title "SKY CITADEL"
 */
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const BANNED_PATTERNS = [
  { re: /\bDate\.now\s*\(/, reason: "Date.now() breaks frame-accurate deterministic video rendering" },
  { re: /\bperformance\.now\s*\(/, reason: "performance.now() breaks deterministic frame seeking" },
  { re: /\bMath\.random\s*\(/, reason: "Unseeded Math.random() causes flicker across frame renders; use a seeded PRNG" },
  { re: /\bsetInterval\s*\(/, reason: "setInterval() runs independently of timeline seek time t" },
];

export function auditTrailerHtml(htmlText, fileLabel = "index.html") {
  const issues = [];
  const warnings = [];
  const cleanHtml = htmlText.replace(/<!--[\s\S]*?-->/g, "");

  const rootMatch = /<[^>]*id=["']trailer-root["'][^>]*>/i.exec(cleanHtml);
  if (!rootMatch) {
    issues.push(`${fileLabel}: missing #trailer-root container with data-duration, data-width, and data-height`);
    return { ok: false, duration: 0, clips: [], issues, warnings };
  }
  const attr = (tag, name) => {
    const m = new RegExp(`\\b${name}=["']([^"']+)["']`, "i").exec(tag);
    return m ? m[1] : "";
  };
  const duration = Number(attr(rootMatch[0], "data-duration"));
  const width = Number(attr(rootMatch[0], "data-width") || "1920");
  const height = Number(attr(rootMatch[0], "data-height") || "1080");
  if (!Number.isFinite(duration) || duration < 5 || duration > 180) {
    issues.push(`${fileLabel}: #trailer-root data-duration="${attr(rootMatch[0], "data-duration")}" must be between 5 and 180 seconds`);
  }

  if (!/__seekTrailer\b/.test(cleanHtml) && !/__timelines\b/.test(cleanHtml)) {
    issues.push(`${fileLabel}: missing deterministic seek hook window.__seekTrailer = (timeSec) => { ... }`);
  }

  for (const { re, reason } of BANNED_PATTERNS) {
    if (re.test(cleanHtml)) issues.push(`${fileLabel}: ${reason}`);
  }

  const clips = [];
  for (const m of cleanHtml.matchAll(/<([a-z0-9-]+)\b([^>]*\bclass=["'][^"']*\bclip\b[^"']*["'][^>]*)>/gi)) {
    const tagAttrs = m[2];
    const id = attr(tagAttrs, "id") || "(unnamed-clip)";
    const start = Number(attr(tagAttrs, "data-start"));
    const len = Number(attr(tagAttrs, "data-duration"));
    const role = attr(tagAttrs, "data-role") || "visual";
    if (!attr(tagAttrs, "id")) issues.push(`${fileLabel}: every .clip element needs a stable id attribute`);
    if (!Number.isFinite(start) || start < 0) issues.push(`${fileLabel}: clip #${id} has invalid data-start`);
    if (!Number.isFinite(len) || len <= 0) issues.push(`${fileLabel}: clip #${id} has invalid data-duration`);
    if (Number.isFinite(start) && Number.isFinite(len)) {
      if (Number.isFinite(duration) && start + len > duration + 0.05) {
        issues.push(`${fileLabel}: clip #${id} [${start}s..${(start + len).toFixed(2)}s] overruns root data-duration (${duration}s)`);
      }
      clips.push({ id, role, start, duration: len, end: start + len });
    }
  }

  if (!clips.length) {
    issues.push(`${fileLabel}: no .clip elements found (tag timed shots/cards with class="clip" data-start="..." data-duration="...")`);
  } else {
    clips.sort((a, b) => a.start - b.start);
    const hasColdOpen = clips.some((c) => c.start <= 0.05 && c.role !== "studio-logo");
    if (!hasColdOpen) {
      issues.push(`${fileLabel}: 0.0s cold-open hook missing — open directly on gameplay at data-start="0", never black screen or slow studio logo`);
    }
    if (clips[0].role === "studio-logo") {
      issues.push(`${fileLabel}: first clip (#${clips[0].id}) is a studio-logo; open on real gameplay in 0-2s to preserve viewer retention`);
    }
    let coveredUntil = 0;
    for (const c of clips) {
      if (c.start - coveredUntil > 0.15) {
        issues.push(`${fileLabel}: timeline has an uncovered black gap between ${coveredUntil.toFixed(2)}s and ${c.start.toFixed(2)}s before #${c.id}`);
      }
      coveredUntil = Math.max(coveredUntil, c.end);
    }
    if (Number.isFinite(duration) && duration - coveredUntil > 0.15) {
      issues.push(`${fileLabel}: timeline ends early at ${coveredUntil.toFixed(2)}s leaving trailing dead air before ${duration}s`);
    }
    const endslate = clips.find((c) => c.end >= duration - 0.1 && (c.role === "endslate" || /end|title|cta/i.test(c.id)));
    if (!endslate) {
      warnings.push(`${fileLabel}: no explicit endslate/CTA clip detected in the final 2.5-3.5s (use data-role="endslate")`);
    }
  }

  return {
    ok: issues.length === 0,
    width,
    height,
    duration,
    clipsCount: clips.length,
    clips,
    issues,
    warnings,
    ffmpegCommand: `ffmpeg -y -framerate 30 -i frames/frame_%05d.png -i audio/mix.wav -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -movflags +faststart -af "loudnorm=I=-14:TP=-1.0:LRA=11" -c:a aac -b:a 192k -shortest trailer-${width}x${height}.mp4`,
  };
}

export function scaffoldTrailerProject(targetDir, { aspect = "16:9", duration = 18, title = "GAME TITLE", cta = "PLAY NOW ON OHMYGAME" } = {}) {
  fs.mkdirSync(path.join(targetDir, "assets"), { recursive: true });
  const isVertical = aspect === "9:16";
  const width = isVertical ? 1080 : 1920;
  const height = isVertical ? 1920 : 1080;
  const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

  const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <title>${esc(title)} — Deterministic Gameplay Trailer (${width}x${height})</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { background: #050811; overflow: hidden; width: ${width}px; height: ${height}px; font-family: system-ui, -apple-system, sans-serif; }
    #trailer-root { position: relative; width: ${width}px; height: ${height}px; overflow: hidden; background: #090e1a; color: #fff; }
    .clip { position: absolute; inset: 0; will-change: transform, opacity; display: flex; align-items: center; justify-content: center; }
    .shot-media { width: 100%; height: 100%; object-fit: cover; }
    .kinetic-badge {
      position: absolute;
      left: ${isVertical ? "84px" : "192px"};
      right: ${isVertical ? "180px" : "192px"};
      bottom: ${isVertical ? "460px" : "136px"};
      padding: 18px 28px;
      border-left: 6px solid #f59e0b;
      background: rgba(8, 13, 26, 0.82);
      backdrop-filter: blur(10px);
      font-size: ${isVertical ? "44px" : "48px"};
      font-weight: 900;
      letter-spacing: 0.03em;
    }
    .endslate-box {
      display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 24px;
      padding: ${isVertical ? "220px 100px 440px" : "120px 192px"};
      text-align: center;
      background: radial-gradient(circle at 50% 38%, #1d4ed8 0%, #090d18 72%);
      width: 100%; height: 100%;
    }
    .endslate-box h1 { font-size: ${isVertical ? "82px" : "104px"}; font-weight: 900; letter-spacing: 0.04em; }
    .endslate-box .cta { padding: 14px 34px; border-radius: 999px; background: #f59e0b; color: #0f172a; font-size: 30px; font-weight: 800; }
    #safe-guide {
      display: none; position: absolute; pointer-events: none; z-index: 99;
      left: ${isVertical ? "84px" : "192px"}; top: ${isVertical ? "220px" : "108px"};
      width: ${isVertical ? "816px" : "1536px"}; height: ${isVertical ? "1220px" : "832px"};
      border: 3px dashed #22c55e;
    }
    body.guides #safe-guide { display: block; }
  </style>
</head>
<body>
  <div id="trailer-root" data-duration="${duration}" data-width="${width}" data-height="${height}" data-fps="30">
    <section class="clip" id="shot-hook" data-role="gameplay-hook" data-start="0" data-duration="2.4">
      <img class="shot-media" src="assets/shot-01-hook.webp" alt="" onerror="this.style.display='none'" />
      <div class="kinetic-badge">INSTANT ACTION HOOK</div>
    </section>

    <section class="clip" id="shot-core-loop" data-role="gameplay" data-start="2.4" data-duration="4.6">
      <img class="shot-media" src="assets/shot-02-core.webp" alt="" onerror="this.style.display='none'" />
      <div class="kinetic-badge">MASTER THE CORE LOOP</div>
    </section>

    <section class="clip" id="shot-escalation" data-role="gameplay" data-start="7.0" data-duration="4.5">
      <img class="shot-media" src="assets/shot-03-synergy.webp" alt="" onerror="this.style.display='none'" />
      <div class="kinetic-badge">BUILD SYNERGIES &amp; UPGRADES</div>
    </section>

    <section class="clip" id="shot-climax" data-role="gameplay-climax" data-start="11.5" data-duration="3.5">
      <img class="shot-media" src="assets/shot-04-climax.webp" alt="" onerror="this.style.display='none'" />
      <div class="kinetic-badge">CONQUER THE BOSS</div>
    </section>

    <section class="clip" id="shot-endslate" data-role="endslate" data-start="15.0" data-duration="${Math.max(3, duration - 15).toFixed(1)}">
      <div class="endslate-box">
        <h1>${esc(title)}</h1>
        <div class="cta">${esc(cta)}</div>
      </div>
    </section>

    <div id="safe-guide"></div>
  </div>

  <script>
    function mulberry32(seed) {
      let a = seed >>> 0;
      return function () {
        a |= 0; a = (a + 0x6d2b79f5) | 0;
        let t = Math.imul(a ^ (a >>> 15), 1 | a);
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
      };
    }

    const clips = [...document.querySelectorAll(".clip")].map((el) => ({
      el,
      badge: el.querySelector(".kinetic-badge"),
      start: Number(el.dataset.start),
      duration: Number(el.dataset.duration),
    }));

    window.__seekTrailer = function (timeSec) {
      const t = Math.max(0, timeSec);
      for (const c of clips) {
        const active = t >= c.start && t < c.start + c.duration;
        c.el.style.opacity = active ? "1" : "0";
        c.el.style.pointerEvents = active ? "auto" : "none";
        if (active) {
          const p = (t - c.start) / c.duration;
          const zoom = 1 + p * 0.06;
          const rng = mulberry32(Math.floor(t * 30) + 17);
          const kick = t - c.start < 0.12 ? (rng() - 0.5) * 8 : 0;
          c.el.style.transform = "translate3d(" + kick.toFixed(2) + "px, 0, 0) scale(" + zoom.toFixed(4) + ")";
          if (c.badge) {
            const enter = Math.min(1, (t - c.start) / 0.22);
            c.badge.style.opacity = enter.toFixed(3);
            c.badge.style.transform = "translate3d(0, " + ((1 - enter) * 24).toFixed(1) + "px, 0)";
          }
        }
      }
      return { timeSec: t, activeClip: clips.find((c) => t >= c.start && t < c.start + c.duration)?.el.id ?? null };
    };

    if (new URLSearchParams(location.search).get("guides") === "1") document.body.classList.add("guides");
    window.__seekTrailer(0);
  </script>
</body>
</html>
`;
  const indexPath = path.join(targetDir, "index.html");
  fs.writeFileSync(indexPath, html, "utf8");
  return { indexPath, width, height, duration };
}

function runSelfTest() {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "promo-trailer-test-"));
  try {
    const built = scaffoldTrailerProject(tmp, { aspect: "9:16", duration: 18, title: "STARFORGE" });
    const goodReport = auditTrailerHtml(fs.readFileSync(built.indexPath, "utf8"), "index.html");
    assert.equal(goodReport.ok, true, `Expected scaffolded trailer to pass audit: ${goodReport.issues.join("; ")}`);
    assert.equal(goodReport.width, 1080);
    assert.equal(goodReport.height, 1920);

    const badHtml = `<div id="trailer-root" data-duration="15"><div class="clip" id="logo" data-role="studio-logo" data-start="1.0" data-duration="4"></div><script>const x = Math.random() + Date.now();</script></div>`;
    const badReport = auditTrailerHtml(badHtml, "bad.html");
    assert.equal(badReport.ok, false);
    assert.ok(badReport.issues.length >= 4, "Expected deterministic + cold-open + gap violations to be caught");
    console.log("PASS: game-promo-trailer verify_trailer_timeline self-test passed (deterministic seek audit + 0-2s hook gate + 9:16/16:9 scaffold).");
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
}

const args = process.argv.slice(2);
const getArg = (flag, fallback = "") => {
  const idx = args.indexOf(flag);
  return idx >= 0 && args[idx + 1] ? args[idx + 1] : fallback;
};

if (args.includes("--self-test")) {
  runSelfTest();
} else if (getArg("--scaffold")) {
  const res = scaffoldTrailerProject(path.resolve(getArg("--scaffold")), {
    aspect: getArg("--aspect", "16:9"),
    duration: Number(getArg("--duration", "18")),
    title: getArg("--title", "GAME TITLE"),
    cta: getArg("--cta", "PLAY NOW ON OHMYGAME"),
  });
  const audit = auditTrailerHtml(fs.readFileSync(res.indexPath, "utf8"), res.indexPath);
  console.log(JSON.stringify({ ok: audit.ok, ...res, ffmpegCommand: audit.ffmpegCommand }, null, 2));
} else if (getArg("--file")) {
  const target = path.resolve(getArg("--file"));
  const report = auditTrailerHtml(fs.readFileSync(target, "utf8"), path.basename(target));
  console.log(JSON.stringify(report, null, 2));
  if (!report.ok) process.exit(1);
} else {
  console.log("Usage: node scripts/verify_trailer_timeline.mjs [--self-test | --file <trailer/index.html> | --scaffold <dir> --aspect 16:9|9:16 --duration 18 --title <name>]");
}
