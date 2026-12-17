#!/usr/bin/env node
/**
 * Zero-dependency Game Cover & Multi-Store Capsule Validator + Style-Matched HTML Artboard Scaffolder.
 *
 * Usage:
 *   node scripts/verify_capsule_specs.mjs --self-test
 *   node scripts/verify_capsule_specs.mjs --file assets/covers/ohmygame.webp --preset ohmygame
 *   node scripts/verify_capsule_specs.mjs --dir assets/covers
 *   node scripts/verify_capsule_specs.mjs --audit-html assets/covers/capsules-board.html
 *   node scripts/verify_capsule_specs.mjs --scaffold assets/covers --title "SKY CITADEL" --subtitle "Tactical Roguelite" --font-style arcade-action [--font-file ../css/GameFont.ttf --font-family GameFont]
 */
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

export const PRESETS = {
  ohmygame: { width: 1200, height: 800, minWidth: 900, minHeight: 600, aspect: 1.5, maxBytes: 2 * 1024 * 1024, label: "OhMyGame Cover (3:2)" },
  "ohmygame-icon": { width: 512, height: 512, minWidth: 256, minHeight: 256, aspect: 1.0, maxBytes: 1024 * 1024, label: "OhMyGame Icon (1:1)" },
  "steam-header": { width: 920, height: 430, minWidth: 920, minHeight: 430, aspect: 920 / 430, maxBytes: 2 * 1024 * 1024, label: "Steam Header Capsule (920x430)" },
  "steam-main": { width: 1232, height: 706, minWidth: 1232, minHeight: 706, aspect: 1232 / 706, maxBytes: 3 * 1024 * 1024, label: "Steam Main Capsule (1232x706)" },
  "steam-vertical": { width: 748, height: 896, minWidth: 748, minHeight: 896, aspect: 748 / 896, maxBytes: 2 * 1024 * 1024, label: "Steam Vertical Capsule (748x896)" },
  "steam-small": { width: 462, height: 174, minWidth: 462, minHeight: 174, aspect: 462 / 174, maxBytes: 1024 * 1024, label: "Steam Small Capsule (462x174)" },
  itch: { width: 630, height: 500, minWidth: 630, minHeight: 500, aspect: 630 / 500, maxBytes: 3 * 1024 * 1024, label: "itch.io Cover (630x500)" },
  taptap: { width: 1920, height: 1080, minWidth: 1280, minHeight: 720, aspect: 16 / 9, maxBytes: 4 * 1024 * 1024, label: "TapTap Landscape Banner (16:9)" },
  xiaohongshu: { width: 1242, height: 1660, minWidth: 900, minHeight: 1200, aspect: 1242 / 1660, maxBytes: 4 * 1024 * 1024, label: "Xiaohongshu Feed Cover (3:4)" },
};

/** Bilingual (Latin + CJK) style-matched font stacks keyed by game visual style. */
export const FONT_STYLE_STACKS = {
  "hand-drawn": "'Long Cang', 'ZCOOL KuaiLe', 'Patrick Hand', 'HanziPen SC', 'Hannotate SC', 'Wawati SC', 'Bradley Hand', 'Noteworthy', 'Kaiti SC', 'STKaiti', cursive",
  pixel: "'Fusion Pixel', 'Zpix', 'Ark Pixel', 'Press Start 2P', 'Silkscreen', 'BoutiqueBitmap9x9', 'Menlo', 'Monaco', 'Consolas', monospace",
  "serif-fantasy": "'Cinzel', 'Playfair Display', 'Noto Serif SC', 'Songti SC', 'STSong', 'Kaiti SC', 'STKaiti', 'Georgia', serif",
  "arcade-action": "'Impact', 'Avenir Next Condensed', 'Arial Black', 'ZCOOL QingKe HuangYou', 'Hiragino Sans GB', 'Heiti SC', 'STHeiti', sans-serif",
  "scifi-hud": "'Orbitron', 'Rajdhani', 'JetBrains Mono', 'SF Mono', 'Menlo', 'PingFang SC', 'Hiragino Sans GB', monospace",
  "modern-clean": "'Futura', 'Avenir Next', 'Plus Jakarta Sans', 'PingFang SC', 'Hiragino Sans GB', sans-serif",
};

/** Build a temporary fontconfig XML string (pair with `process.env.PANGOCAIRO_BACKEND = "fc"` on macOS before loading `sharp`) so offline `sharp`/`librsvg` pipelines load both project-local .ttf/.otf files and macOS downloadable CJK fonts (`HanziPen SC`, `Hannotate SC`, `Wawati SC`, `Kaiti SC`). */
export function buildFontconfigXml(fontDirs = []) {
  const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  const dirsXml = fontDirs.map((d) => `  <dir>${esc(path.resolve(d))}</dir>`).join("\n");
  return `<?xml version="1.0"?>\n<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">\n<fontconfig>\n  <include ignore_missing="yes">/opt/homebrew/etc/fonts/fonts.conf</include>\n  <include ignore_missing="yes">/opt/homebrew/etc/fonts/conf.d/05-macos.conf</include>\n  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>\n${dirsXml}\n</fontconfig>\n`;
}

/** Extract exact width & height from PNG, JPEG, WebP (VP8/VP8L/VP8X), or GIF headers without external libraries. */
export function readImageDimensions(buf) {
  if (buf.length >= 24 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) {
    return { format: "png", width: buf.readUInt32BE(16), height: buf.readUInt32BE(20) };
  }
  if (buf.length >= 10 && (buf.subarray(0, 6).toString("ascii") === "GIF87a" || buf.subarray(0, 6).toString("ascii") === "GIF89a")) {
    return { format: "gif", width: buf.readUInt16LE(6), height: buf.readUInt16LE(8) };
  }
  if (buf.length >= 30 && buf.subarray(0, 4).toString("ascii") === "RIFF" && buf.subarray(8, 12).toString("ascii") === "WEBP") {
    const chunk = buf.subarray(12, 16).toString("ascii");
    if (chunk === "VP8X") {
      const width = 1 + buf.readUIntLE(24, 3);
      const height = 1 + buf.readUIntLE(27, 3);
      return { format: "webp", width, height };
    }
    if (chunk === "VP8L") {
      const b0 = buf[21], b1 = buf[22], b2 = buf[23], b3 = buf[24];
      const width = 1 + (((b1 & 0x3f) << 8) | b0);
      const height = 1 + (((b3 & 0x0f) << 10) | (b2 << 2) | ((b1 & 0xc0) >> 6));
      return { format: "webp", width, height };
    }
    if (chunk === "VP8 " && buf[23] === 0x9d && buf[24] === 0x01 && buf[25] === 0x2a) {
      return { format: "webp", width: buf.readUInt16LE(26) & 0x3fff, height: buf.readUInt16LE(28) & 0x3fff };
    }
  }
  if (buf.length >= 4 && buf[0] === 0xff && buf[1] === 0xd8) {
    let offset = 2;
    while (offset + 9 < buf.length) {
      if (buf[offset] !== 0xff) { offset++; continue; }
      const marker = buf[offset + 1];
      if (marker === 0xd9 || marker === 0xda) break;
      const segLen = buf.readUInt16BE(offset + 2);
      if (segLen < 2) break;
      if ((marker >= 0xc0 && marker <= 0xc3) || (marker >= 0xc5 && marker <= 0xc7) || (marker >= 0xc9 && marker <= 0xcb) || (marker >= 0xcd && marker <= 0xcf)) {
        return { format: "jpeg", height: buf.readUInt16BE(offset + 5), width: buf.readUInt16BE(offset + 7) };
      }
      offset += 2 + segLen;
    }
  }
  throw new Error("Unsupported or truncated image header (expected PNG, JPEG, WebP, or GIF)");
}

export function verifyCapsuleFile(filePath, presetKey) {
  const spec = PRESETS[presetKey];
  if (!spec) throw new Error(`Unknown preset "${presetKey}". Valid presets: ${Object.keys(PRESETS).join(", ")}`);
  const buf = fs.readFileSync(filePath);
  const { format, width, height } = readImageDimensions(buf);
  const issues = [];
  const actualAspect = width / height;

  if (Math.abs(actualAspect - spec.aspect) > 0.025) {
    issues.push(`aspect ratio ${actualAspect.toFixed(3)} (${width}x${height}) deviates from ${spec.label} target ${spec.aspect.toFixed(3)} (${spec.width}x${spec.height})`);
  }
  if (width < spec.minWidth || height < spec.minHeight) {
    issues.push(`resolution ${width}x${height} is smaller than minimum ${spec.minWidth}x${spec.minHeight}`);
  }
  if (buf.length > spec.maxBytes) {
    issues.push(`file size ${(buf.length / 1024).toFixed(0)} KB exceeds ${(spec.maxBytes / 1024 / 1024).toFixed(1)} MB cap`);
  }
  return { file: filePath, preset: presetKey, format, width, height, bytes: buf.length, ok: issues.length === 0, issues };
}

/** Audit an HTML capsule artboard to ensure capsule titles inherit game fonts or declare an explicit game font style. */
export function auditCapsuleHtml(htmlText, fileLabel = "capsules-board.html") {
  const issues = [];
  const warnings = [];
  const clean = htmlText.replace(/<!--[\s\S]*?-->/g, "");
  const hasFontFace = /@font-face\b/i.test(clean);
  const styleMatch = /\bdata-font-style=["']([^"']+)["']/i.exec(clean);
  const declaredStyle = styleMatch ? styleMatch[1] : "";
  const hasCustomTitleVar = /--title-font\s*:/i.test(clean);

  if (declaredStyle && !FONT_STYLE_STACKS[declaredStyle]) {
    issues.push(`${fileLabel}: unknown data-font-style="${declaredStyle}" (expected one of: ${Object.keys(FONT_STYLE_STACKS).join(", ")})`);
  }
  if (!hasFontFace && !declaredStyle && !hasCustomTitleVar) {
    warnings.push(
      `${fileLabel}: no @font-face, data-font-style, or --title-font detected — capsule lettering may fall back to generic system-ui sans-serif instead of matching the game's typography`
    );
  }
  if (/\.capsule\b[^}]*font-family\s*:\s*(?:system-ui|-apple-system|sans-serif)/i.test(clean)) {
    issues.push(`${fileLabel}: .capsule uses generic system-ui/-apple-system font-family; bind the game's bundled font or a style-matched FONT_STYLE_STACKS preset`);
  }

  // Reject synthetic flat-SVG scene stand-ins replacing real engine/raster key art inside .capsule blocks
  const allowVectorArt = /\bdata-allow-vector-art=["']true["']/i.test(clean);
  if (!allowVectorArt) {
    for (const capMatch of clean.matchAll(/<([a-z0-9-]+)\b[^>]*\bclass=["'][^"']*\bcapsule\b[^"']*["'][^>]*>([\s\S]*?)<\/\1>/gi)) {
      const inner = capMatch[2];
      const hasRasterOrCanvas = /<(?:img|canvas|picture|video)\b/i.test(inner) || /url\([^)]+\.(?:webp|png|jpe?g)\)/i.test(inner);
      const svgShapes = (inner.match(/<(?:circle|polygon|polyline|ellipse|rect)\b/gi) || []).length;
      if (!hasRasterOrCanvas && svgShapes >= 6) {
        issues.push(
          `${fileLabel}: synthetic inline <svg> scene (${svgShapes} shapes) detected inside .capsule without raster/engine key art — never fake 3D/textured game art with flat 2D SVG shapes`
        );
        break;
      }
    }
  }
  return { ok: issues.length === 0, fontStyle: declaredStyle || (hasFontFace ? "custom-font-face" : "unspecified"), hasFontFace, issues, warnings };
}

export function scaffoldCapsuleBoard(
  targetDir,
  { title = "GAME TITLE", subtitle = "PLAY NOW", fontStyle = "arcade-action", fontFile = "", fontFamily = "" } = {}
) {
  if (!FONT_STYLE_STACKS[fontStyle]) {
    throw new Error(`Unknown --font-style "${fontStyle}". Valid styles: ${Object.keys(FONT_STYLE_STACKS).join(", ")}`);
  }
  fs.mkdirSync(targetDir, { recursive: true });
  const escapeHtml = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
  const inferredFamily = fontFamily || (fontFile ? path.basename(fontFile, path.extname(fontFile)) : "");
  const ext = fontFile ? path.extname(fontFile).toLowerCase() : "";
  const fmt = ext === ".woff2" ? "woff2" : ext === ".woff" ? "woff" : ext === ".otf" ? "opentype" : "truetype";
  const fontFaceCss =
    fontFile && inferredFamily
      ? `    @font-face {\n      font-family: '${escapeHtml(inferredFamily)}';\n      src: url('${escapeHtml(fontFile)}') format('${fmt}');\n      font-display: block;\n    }\n`
      : "";
  const fullStack = inferredFamily ? `'${escapeHtml(inferredFamily)}', ${FONT_STYLE_STACKS[fontStyle]}` : FONT_STYLE_STACKS[fontStyle];
  const isHand = fontStyle === "hand-drawn";
  const isPixel = fontStyle === "pixel";
  const titleShadow = isPixel
    ? "4px 4px 0 #000000"
    : isHand
      ? "3px 3px 0 rgba(38, 34, 32, 0.32)"
      : "0 6px 22px rgba(0,0,0,0.75)";

  const htmlPath = path.join(targetDir, "capsules-board.html");
  const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <title>${escapeHtml(title)} - Multi-Store Capsule Artboard</title>
  <style>
${fontFaceCss}    :root {
      --accent: #f59e0b;
      --ink: ${isHand ? "#262220" : "#ffffff"};
      --title-font: ${fullStack};
      --ui-font: ${fullStack};
    }
    * { box-sizing: border-box; }
    body { margin: 0; padding: 32px; background: #0f172a; color: #e2e8f0; font-family: system-ui, -apple-system, sans-serif; display: flex; flex-wrap: wrap; gap: 36px; align-items: flex-start; }
    .capsule-wrap { display: flex; flex-direction: column; gap: 8px; }
    .capsule-meta { font-size: 13px; color: #94a3b8; letter-spacing: 0.04em; }
    .capsule { position: relative; overflow: hidden; font-family: var(--title-font); background: ${isHand ? "radial-gradient(circle at 52% 42%, #fff8d6 0%, #faf7ef 62%, #f1eadc 100%)" : "radial-gradient(circle at 62% 38%, #38bdf8 0%, #1e3a8a 52%, #090d16 100%)"}; box-shadow: 0 16px 40px rgba(0,0,0,0.4); }
    .capsule .bg-art { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; }
    .capsule .hero-cutout { position: absolute; right: 6%; bottom: 0; height: 92%; object-fit: contain; filter: drop-shadow(0 12px 24px rgba(0,0,0,0.55)); }
    .capsule .scrim { position: absolute; inset: 0; background: ${isHand ? "none" : "linear-gradient(90deg, rgba(6,10,22,0.78) 0%, rgba(6,10,22,0.28) 54%, rgba(6,10,22,0.05) 100%)"}; }
    .capsule .copy { position: absolute; inset: 11% 10%; display: flex; flex-direction: column; justify-content: center; align-items: flex-start; gap: 10px; z-index: 2; }
    .capsule h1 { margin: 0; font-family: var(--title-font); font-weight: ${isHand ? "700" : "900"}; letter-spacing: 0.03em; line-height: 1.05; color: var(--ink); text-shadow: ${titleShadow}; }
    .capsule .tag { font-family: var(--ui-font); padding: 6px 14px; border-radius: ${isPixel ? "4px" : "999px"}; background: var(--accent); color: #111827; font-weight: 800; font-size: 16px; letter-spacing: 0.04em; ${isHand ? "border: 2.5px solid #262220; box-shadow: 3px 3px 0 #262220;" : ""} }
    body.guides .capsule .copy { outline: 2px dashed #22c55e; }
    #cap-ohmygame { width: 1200px; height: 800px; }
    #cap-ohmygame h1 { font-size: 86px; max-width: 62%; }
    #cap-steam-header { width: 920px; height: 430px; }
    #cap-steam-header h1 { font-size: 58px; max-width: 60%; }
    #cap-steam-vertical { width: 748px; height: 896px; }
    #cap-steam-vertical .scrim { background: ${isHand ? "none" : "linear-gradient(180deg, rgba(6,10,22,0.76) 0%, rgba(6,10,22,0.12) 48%, rgba(6,10,22,0.82) 100%)"}; }
    #cap-steam-vertical .copy { justify-content: space-between; align-items: center; text-align: center; }
    #cap-steam-vertical h1 { font-size: 64px; max-width: 92%; }
  </style>
</head>
<body data-font-style="${escapeHtml(fontStyle)}">
  <div class="capsule-wrap">
    <div class="capsule-meta">ohmygame (1200x800, 3:2) — font-style: ${escapeHtml(fontStyle)} — bind via: omg project cover assets/covers/ohmygame.webp</div>
    <section class="capsule" id="cap-ohmygame" data-preset="ohmygame">
      <img class="bg-art" src="key-art-bg.webp" alt="" onerror="this.style.display='none'" />
      <img class="hero-cutout" src="hero-cutout.png" alt="" onerror="this.style.display='none'" />
      <div class="scrim"></div>
      <div class="copy">
        <h1>${escapeHtml(title)}</h1>
        <span class="tag">${escapeHtml(subtitle)}</span>
      </div>
    </section>
  </div>

  <div class="capsule-wrap">
    <div class="capsule-meta">steam-header (920x430)</div>
    <section class="capsule" id="cap-steam-header" data-preset="steam-header">
      <img class="bg-art" src="key-art-bg.webp" alt="" onerror="this.style.display='none'" />
      <img class="hero-cutout" src="hero-cutout.png" alt="" onerror="this.style.display='none'" />
      <div class="scrim"></div>
      <div class="copy">
        <h1>${escapeHtml(title)}</h1>
      </div>
    </section>
  </div>

  <div class="capsule-wrap">
    <div class="capsule-meta">steam-vertical (748x896)</div>
    <section class="capsule" id="cap-steam-vertical" data-preset="steam-vertical">
      <img class="bg-art" src="key-art-bg.webp" alt="" onerror="this.style.display='none'" />
      <img class="hero-cutout" src="hero-cutout.png" alt="" onerror="this.style.display='none'" />
      <div class="scrim"></div>
      <div class="copy">
        <h1>${escapeHtml(title)}</h1>
        <span class="tag">${escapeHtml(subtitle)}</span>
      </div>
    </section>
  </div>
  <script>
    if (new URLSearchParams(location.search).get("guides") === "1") document.body.classList.add("guides");
  </script>
</body>
</html>
`;
  fs.writeFileSync(htmlPath, html, "utf8");
  return htmlPath;
}

function runSelfTest() {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "cover-studio-test-"));
  try {
    // 1. Minimal PNG header for 1200x800
    const png = Buffer.alloc(32);
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]).copy(png, 0);
    png.writeUInt32BE(13, 8);
    png.write("IHDR", 12, "ascii");
    png.writeUInt32BE(1200, 16);
    png.writeUInt32BE(800, 20);
    const pngFile = path.join(tmp, "ohmygame.png");
    fs.writeFileSync(pngFile, png);
    const passRes = verifyCapsuleFile(pngFile, "ohmygame");
    assert.equal(passRes.ok, true, `Expected valid 1200x800 PNG to pass: ${passRes.issues.join("; ")}`);

    // 2. Wrong aspect ratio check (1200x1200 against 3:2 ohmygame)
    png.writeUInt32BE(1200, 20);
    const badFile = path.join(tmp, "bad.png");
    fs.writeFileSync(badFile, png);
    const failRes = verifyCapsuleFile(badFile, "ohmygame");
    assert.equal(failRes.ok, false, "Expected 1:1 image to fail 3:2 ohmygame preset");

    // 3. VP8X WebP header for 920x430 (Steam Header)
    const webp = Buffer.alloc(32);
    webp.write("RIFF", 0, "ascii");
    webp.writeUInt32LE(24, 4);
    webp.write("WEBP", 8, "ascii");
    webp.write("VP8X", 12, "ascii");
    webp.writeUInt32LE(10, 16);
    webp.writeUIntLE(920 - 1, 24, 3);
    webp.writeUIntLE(430 - 1, 27, 3);
    const webpFile = path.join(tmp, "steam-header.webp");
    fs.writeFileSync(webpFile, webp);
    const webpRes = verifyCapsuleFile(webpFile, "steam-header");
    assert.equal(webpRes.ok, true);
    assert.equal(webpRes.width, 920);
    assert.equal(webpRes.height, 430);

    // 4. Style-matched HTML scaffold + @font-face + typography audit
    const board = scaffoldCapsuleBoard(path.join(tmp, "board"), {
      title: "信任的进化",
      subtitle: "THE EVOLUTION OF TRUST",
      fontStyle: "hand-drawn",
      fontFile: "../../css/FuturaHandwritten.ttf",
      fontFamily: "FuturaHandwritten",
    });
    assert.equal(fs.existsSync(board), true);
    const boardText = fs.readFileSync(board, "utf8");
    assert.match(boardText, /@font-face/);
    assert.match(boardText, /FuturaHandwritten/);
    assert.match(boardText, /HanziPen SC/);
    const auditGood = auditCapsuleHtml(boardText);
    assert.equal(auditGood.ok, true);
    assert.equal(auditGood.warnings.length, 0);

    const auditBad = auditCapsuleHtml(`<style>.capsule { font-family: system-ui, sans-serif; }</style><div class="capsule"></div>`);
    assert.equal(auditBad.ok, false);

    const auditFakeSvg = auditCapsuleHtml(`<body data-font-style="serif-fantasy"><section class="capsule"><svg><rect/><circle/><circle/><polygon/><polygon/><ellipse/></svg></section></body>`);
    assert.equal(auditFakeSvg.ok, false);
    assert.ok(auditFakeSvg.issues.some((i) => /synthetic inline <svg>/i.test(i)));

    const fcXml = buildFontconfigXml([tmp]);
    assert.match(fcXml, /<fontconfig>/);
    console.log("PASS: game-cover-studio verify_capsule_specs self-test passed (PNG/WebP header check + aspect gate + style-matched font scaffold & audit).");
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
  const out = scaffoldCapsuleBoard(path.resolve(getArg("--scaffold")), {
    title: getArg("--title", "GAME TITLE"),
    subtitle: getArg("--subtitle", "PLAY NOW"),
    fontStyle: getArg("--font-style", "arcade-action"),
    fontFile: getArg("--font-file", ""),
    fontFamily: getArg("--font-family", ""),
  });
  console.log(JSON.stringify({ ok: true, artboard: out }, null, 2));
} else if (getArg("--audit-html")) {
  const htmlFile = path.resolve(getArg("--audit-html"));
  const report = auditCapsuleHtml(fs.readFileSync(htmlFile, "utf8"), path.basename(htmlFile));
  console.log(JSON.stringify(report, null, 2));
  if (!report.ok) process.exit(1);
} else if (getArg("--file")) {
  const preset = getArg("--preset", "ohmygame");
  const report = verifyCapsuleFile(path.resolve(getArg("--file")), preset);
  console.log(JSON.stringify(report, null, 2));
  if (!report.ok) process.exit(1);
} else if (getArg("--dir")) {
  const dir = path.resolve(getArg("--dir"));
  const reports = [];
  for (const entry of fs.readdirSync(dir)) {
    const ext = path.extname(entry).toLowerCase();
    if (![".png", ".webp", ".jpg", ".jpeg", ".gif"].includes(ext)) continue;
    const stem = path.basename(entry, ext);
    const presetKey = Object.keys(PRESETS).sort((a, b) => b.length - a.length).find((k) => stem === k || stem.startsWith(`${k}-`));
    if (presetKey) reports.push(verifyCapsuleFile(path.join(dir, entry), presetKey));
  }
  console.log(JSON.stringify({ checked: reports.length, reports }, null, 2));
  if (!reports.length || reports.some((r) => !r.ok)) process.exit(1);
} else {
  console.log("Usage: node scripts/verify_capsule_specs.mjs [--self-test | --file <imgPath> --preset <id> | --dir <folder> | --audit-html <board.html> | --scaffold <folder> --title <name> --font-style <style>]");
}
