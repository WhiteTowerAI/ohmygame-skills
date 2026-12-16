#!/usr/bin/env node
/**
 * Deterministic Screen Readability, HUD Overlap & Mobile Viewport Clipping Auditor.
 * Input JSON format:
 * {
 *   "viewport": { "width": 390, "height": 844, "safeArea": { "top": 44, "bottom": 34, "left": 0, "right": 0 } },
 *   "playerRect": { "x": 175, "y": 400, "width": 40, "height": 48 },
 *   "elements": [
 *     { "id": "score", "x": 16, "y": 50, "width": 120, "height": 28, "fontSizePx": 18, "interactive": false, "layer": "hud" }
 *   ]
 * }
 */
import fs from "node:fs";

const file = process.argv[2];
if (!file) {
  console.error("Usage: node audit_hud_layout.mjs <hud-snapshot.json>");
  process.exit(2);
}

const snap = JSON.parse(fs.readFileSync(file, "utf8"));
const vp = snap.viewport ?? { width: 1280, height: 720 };
const safe = vp.safeArea ?? { top: 0, bottom: 0, left: 0, right: 0 };
const elements = (snap.elements ?? []).filter((e) => e.width > 0 && e.height > 0 && e.visible !== false);

const issues = [];

function overlapArea(a, b) {
  const xOverlap = Math.max(0, Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x));
  const yOverlap = Math.max(0, Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y));
  return xOverlap * yOverlap;
}

for (let i = 0; i < elements.length; i++) {
  const el = elements[i];
  const right = el.x + el.width;
  const bottom = el.y + el.height;

  if (el.x < -1 || el.y < -1 || right > vp.width + 1 || bottom > vp.height + 1) {
    issues.push({
      type: "OFFSCREEN_CLIP",
      id: el.id,
      detail: `Bounds [${el.x}, ${el.y}, ${right}, ${bottom}] exceed viewport ${vp.width}x${vp.height}.`,
    });
  }

  if (el.interactive && (el.y < safe.top || bottom > vp.height - safe.bottom || el.x < safe.left || right > vp.width - safe.right)) {
    issues.push({
      type: "SAFE_AREA_INTRUSION",
      id: el.id,
      detail: `Interactive control "${el.id}" intrudes into mobile notch/home-bar safe area.`,
    });
  }

  if (el.interactive && (el.width < 40 || el.height < 40) && vp.width <= 500) {
    issues.push({
      type: "SMALL_TOUCH_TARGET",
      id: el.id,
      detail: `Touch target "${el.id}" is ${el.width}x${el.height}px (< 40x40px mobile minimum).`,
    });
  }

  if (typeof el.fontSizePx === "number" && el.fontSizePx < 12) {
    issues.push({
      type: "MICRO_TEXT",
      id: el.id,
      detail: `Font size ${el.fontSizePx}px on "${el.id}" is below 12px readability floor.`,
    });
  }

  if (snap.playerRect && (el.layer ?? "hud") === "hud") {
    const area = overlapArea(el, snap.playerRect);
    if (area > snap.playerRect.width * snap.playerRect.height * 0.25) {
      issues.push({
        type: "PLAYER_OCCLUSION",
        id: el.id,
        detail: `HUD element "${el.id}" covers >25% of the active player silhouette.`,
      });
    }
  }

  for (let j = i + 1; j < elements.length; j++) {
    const other = elements[j];
    if ((el.layer ?? "hud") !== (other.layer ?? "hud")) continue;
    const area = overlapArea(el, other);
    if (area > 16) {
      issues.push({
        type: "HUD_OVERLAP",
        id: `${el.id} <-> ${other.id}`,
        detail: `Elements "${el.id}" and "${other.id}" overlap by ${Math.round(area)}px².`,
      });
    }
  }
}

const report = {
  viewport: `${vp.width}x${vp.height}`,
  checkedElements: elements.length,
  passed: issues.length === 0,
  issues,
};

console.log(JSON.stringify(report, null, 2));
process.exit(report.passed ? 0 : 1);
