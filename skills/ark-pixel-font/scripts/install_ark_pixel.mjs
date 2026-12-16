#!/usr/bin/env node
/**
 * install_ark_pixel.mjs
 * Copies bundled Ark Pixel Font WOFF2 files + ark-pixel.css into a target game project
 * and audits CSS/HTML files for non-integer pixel font sizes or synthetic bold/anti-aliasing pitfalls.
 *
 * Usage:
 *   node install_ark_pixel.mjs --target <game-dir> [--dest assets/fonts] [--variants 12px-proportional,12px-monospaced]
 *   node install_ark_pixel.mjs --audit <game-dir>
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SKILL_ROOT = path.resolve(__dirname, "..");
const BUNDLED_FONTS_DIR = path.join(SKILL_ROOT, "assets", "fonts");
const BUNDLED_CSS = path.join(SKILL_ROOT, "assets", "ark-pixel.css");

const args = process.argv.slice(2);
function getArg(flag, fallback = null) {
  const i = args.indexOf(flag);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
}

const targetDir = getArg("--target");
const auditDir = getArg("--audit");
const relDest = getArg("--dest", "assets/fonts");
const variantArg = getArg("--variants", "12px-proportional,12px-monospaced");

if (!targetDir && !auditDir) {
  console.log("Usage:");
  console.log("  node install_ark_pixel.mjs --target <project-dir> [--dest assets/fonts] [--variants 12px-proportional,12px-monospaced,10px-monospaced]");
  console.log("  node install_ark_pixel.mjs --audit <project-dir>");
  process.exit(0);
}

if (targetDir) {
  const absTarget = path.resolve(targetDir);
  const outFontsDir = path.join(absTarget, relDest);
  fs.mkdirSync(outFontsDir, { recursive: true });

  const requested = variantArg.split(",").map((s) => s.trim()).filter(Boolean);
  const available = fs.existsSync(BUNDLED_FONTS_DIR) ? fs.readdirSync(BUNDLED_FONTS_DIR) : [];
  const copied = [];

  for (const file of available) {
    if (!file.endsWith(".woff2") && !file.endsWith(".ttf")) continue;
    const isSupp = file === "ark-pixel-12px-supplement.ttf" && (requested.includes("all") || requested.some((v) => v.startsWith("12px")));
    if (isSupp || requested.includes("all") || requested.some((v) => file.includes(v))) {
      fs.copyFileSync(path.join(BUNDLED_FONTS_DIR, file), path.join(outFontsDir, file));
      copied.push(file);
    }
  }

  const cssOutDir = path.dirname(outFontsDir);
  const cssOutPath = path.join(cssOutDir, "ark-pixel.css");
  const fontsFolderName = path.basename(outFontsDir);
  const cssContent = fs.readFileSync(BUNDLED_CSS, "utf8").replaceAll("./fonts/", `./${fontsFolderName}/`);
  fs.writeFileSync(cssOutPath, cssContent, "utf8");

  const licPath = path.join(SKILL_ROOT, "LICENSE-OFL");
  if (fs.existsSync(licPath)) {
    fs.copyFileSync(licPath, path.join(outFontsDir, "LICENSE-OFL.txt"));
  }

  console.log(JSON.stringify({
    ok: true,
    fontsCopied: copied,
    fontsDir: outFontsDir,
    stylesheet: cssOutPath,
  }, null, 2));
}

if (auditDir) {
  const absAudit = path.resolve(auditDir);
  const findings = [];
  function walk(dir) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      if (["node_modules", ".git", "dist", "build"].includes(entry.name)) continue;
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) walk(full);
      else if (/\.(css|html|js|ts|tsx)$/i.test(entry.name)) {
        const txt = fs.readFileSync(full, "utf8");
        if (!txt.includes("Ark Pixel")) continue;
        const sizeMatches = [...txt.matchAll(/font-size\s*:\s*(\d+(?:\.\d+)?)px/g)];
        for (const m of sizeMatches) {
          const px = Number(m[1]);
          if (px % 12 !== 0 && px % 10 !== 0) {
            findings.push({
              file: path.relative(absAudit, full),
              issue: `font-size: ${px}px is not an integer multiple of 12px or 10px (causes blurry subpixel staircase artifacts)`,
            });
          }
        }
        if (/font-weight\s*:\s*([6-9]00|bold)/i.test(txt) && !txt.includes("font-synthesis: none")) {
          findings.push({
            file: path.relative(absAudit, full),
            issue: "Bold font-weight detected without 'font-synthesis: none' (browsers smear 1px pixel stems when synthesizing faux-bold)",
          });
        }
      }
    }
  }
  walk(absAudit);
  console.log(JSON.stringify({ ok: findings.length === 0, findingCount: findings.length, findings }, null, 2));
}
