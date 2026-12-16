#!/usr/bin/env node
/**
 * 2D Skeletal Locomotion Quality Gate (inspired by spine-hero-skill).
 * Audits exported frame telemetry JSON for:
 *  1. Planted-foot ground slip (`slidePxMax <= maxSlidePx`)
 *  2. Near vs Far limb value separation (`lumaDiffMin >= minLumaGap`)
 *
 * Input JSON format:
 * {
 *   "clip": "walk",
 *   "nearLimbLuma": 0.62,
 *   "farLimbLuma": 0.48,
 *   "contacts": [
 *     { "foot": "left", "frames": [{ "frame": 0, "worldX": 12.0, "rootX": 0 }, { "frame": 4, "worldX": 13.4, "rootX": 14 }] }
 *   ]
 * }
 */
import fs from "node:fs";

const args = process.argv.slice(2);
const file = args.find((a) => !a.startsWith("--"));
if (!file) {
  console.error("Usage: node check_foot_slide.mjs <metrics.json> [--max-slide-px 2.0] [--min-luma-gap 0.08]");
  process.exit(2);
}

const getOpt = (flag, def) => {
  const i = args.indexOf(flag);
  return i >= 0 && args[i + 1] ? Number(args[i + 1]) : def;
};

const maxSlidePx = getOpt("--max-slide-px", 2.0);
const minLumaGap = getOpt("--min-luma-gap", 0.08);
const data = JSON.parse(fs.readFileSync(file, "utf8"));

const failures = [];
let slidePxMax = 0;

for (const span of data.contacts ?? []) {
  const frames = span.frames ?? [];
  if (frames.length < 2) continue;
  const anchorX = frames[0].worldX;
  for (const f of frames) {
    const slip = Math.abs(f.worldX - anchorX);
    if (slip > slidePxMax) slidePxMax = slip;
  }
}

if (slidePxMax > maxSlidePx) {
  failures.push(`Foot slip slidePxMax=${slidePxMax.toFixed(2)}px exceeds limit ${maxSlidePx}px (land foot flat during ground contact; move heel peel to air phase).`);
}

if (typeof data.nearLimbLuma === "number" && typeof data.farLimbLuma === "number") {
  const gap = data.nearLimbLuma - data.farLimbLuma;
  if (gap < minLumaGap) {
    failures.push(`Far limb value separation (${gap.toFixed(3)}) < ${minLumaGap}; darken far arm/leg by 12-18% so side-view silhouettes read clearly.`);
  }
}

const result = {
  clip: data.clip ?? "unknown",
  passed: failures.length === 0,
  slidePxMax: Number(slidePxMax.toFixed(2)),
  failures,
};

console.log(JSON.stringify(result, null, 2));
process.exit(result.passed ? 0 : 1);
