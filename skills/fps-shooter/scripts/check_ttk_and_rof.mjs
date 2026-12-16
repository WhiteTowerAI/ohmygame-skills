#!/usr/bin/env node
/**
 * FPS Weapon TTK Band, ADS Sensitivity Ratio & 30/60/144 FPS Fire-Rate Invariance Verifier.
 * Usage:
 *   node scripts/check_ttk_and_rof.mjs --self-test
 *   node scripts/check_ttk_and_rof.mjs ./weapons.json
 */
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

export function simulateFullAutoRounds(rpm, durationSec, fps) {
  const interval = 60 / rpm;
  const dt = 1 / fps;
  let cooldown = 0;
  let shots = 0;
  const steps = Math.round(durationSec * fps);
  for (let i = 0; i < steps; i++) {
    cooldown -= dt;
    while (cooldown <= 1e-9) {
      shots++;
      cooldown += interval;
    }
  }
  return shots;
}

export function adsSensitivityScale(hipFovDeg, adsFovDeg) {
  const toRad = (d) => (d * Math.PI) / 180;
  return Number((Math.tan(toRad(adsFovDeg) / 2) / Math.tan(toRad(hipFovDeg) / 2)).toFixed(4));
}

export function auditWeapons(weapons, targetHp = 150) {
  const rows = [];
  const warnings = [];
  for (const w of weapons) {
    const interval = 60 / w.rpm;
    const bodyShots = Math.ceil(targetHp / w.bodyDamage);
    const headShots = Math.ceil(targetHp / (w.bodyDamage * (w.headMultiplier ?? 2)));
    const bodyTtkSec = Number(((bodyShots - 1) * interval).toFixed(3));
    const headTtkSec = Number(((headShots - 1) * interval).toFixed(3));

    const expected10s = 1 + Math.floor(10 / interval);
    const s30 = simulateFullAutoRounds(w.rpm, 10, 30);
    const s60 = simulateFullAutoRounds(w.rpm, 10, 60);
    const s144 = simulateFullAutoRounds(w.rpm, 10, 144);
    if (Math.abs(s30 - expected10s) > 1 || Math.abs(s60 - expected10s) > 1 || Math.abs(s144 - expected10s) > 1) {
      warnings.push(`${w.name}: ROF drift across 30/60/144 FPS (${s30}/${s60}/${s144} vs ${expected10s}).`);
    }
    if (bodyTtkSec > 2.5) {
      warnings.push(`${w.name}: body TTK ${bodyTtkSec}s vs ${targetHp} HP feels spongy (>2.5s).`);
    }

    rows.push({
      name: w.name,
      rpm: w.rpm,
      bodyShots,
      bodyTtkSec,
      headShots,
      headTtkSec,
      rounds10s_30_60_144fps: `${s30}/${s60}/${s144}`,
      adsScaleFrom90Deg: adsSensitivityScale(90, w.adsFovDeg ?? 55),
    });
  }
  return { ok: warnings.length === 0, targetHp, rows, warnings };
}

const SAMPLE_WEAPONS = [
  { name: "Pulse Rifle", rpm: 600, bodyDamage: 38, headMultiplier: 2.5, adsFovDeg: 60 },
  { name: "Submachine Gun", rpm: 850, bodyDamage: 24, headMultiplier: 1.8, adsFovDeg: 70 },
  { name: "Heavy Railgun", rpm: 75, bodyDamage: 115, headMultiplier: 2.0, adsFovDeg: 35 },
];

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const args = process.argv.slice(2);
  const weapons = args.includes("--self-test") || !args[0]
    ? SAMPLE_WEAPONS
    : JSON.parse(fs.readFileSync(path.resolve(args[0]), "utf8"));

  const report = auditWeapons(weapons, 150);
  console.log(JSON.stringify(report, null, 2));
  if (!report.ok) process.exit(1);
}
