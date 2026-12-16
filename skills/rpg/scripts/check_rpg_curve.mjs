#!/usr/bin/env node
/**
 * RPG Stat Modifier Stack Zero-Drift Verifier & Per-Level TTK / XP Pacing Auditor.
 * Usage:
 *   node scripts/check_rpg_curve.mjs --self-test
 *   node scripts/check_rpg_curve.mjs ./rpg-curve.json
 */
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

export class StatSheet {
  constructor(baseStats) {
    this.base = { ...baseStats };
    this.modifiers = [];
  }
  addModifier(sourceId, stat, layer, value) {
    this.modifiers.push({ sourceId, stat, layer, value });
  }
  removeSource(sourceId) {
    this.modifiers = this.modifiers.filter((m) => m.sourceId !== sourceId);
  }
  get(stat) {
    const baseVal = this.base[stat] ?? 0;
    let flat = 0;
    let pctAdd = 0;
    let pctMult = 1;
    for (const m of this.modifiers) {
      if (m.stat !== stat) continue;
      if (m.layer === "flat") flat += m.value;
      else if (m.layer === "pctAdd") pctAdd += m.value;
      else if (m.layer === "pctMult") pctMult *= 1 + m.value;
    }
    return Math.round((baseVal + flat) * (1 + pctAdd) * pctMult);
  }
  snapshot() {
    return Object.fromEntries(Object.keys(this.base).map((k) => [k, this.get(k)]));
  }
}

export function mitigatedDamage(rawAtk, defense, k = 100) {
  return Math.max(1, Math.round((rawAtk * k) / (k + Math.max(0, defense))));
}

export function auditRpgLevels(levels, armorK = 100) {
  const rows = [];
  const outliers = [];
  for (const row of levels) {
    const playerDmg = mitigatedDamage(row.playerAtk, row.enemyDef, armorK);
    const enemyDmg = mitigatedDamage(row.enemyAtk, row.playerDef, armorK);
    const hitsToKillNormal = Number((row.enemyHp / playerDmg).toFixed(1));
    const hitsPlayerSurvives = Number((row.playerHp / enemyDmg).toFixed(1));
    const minutesToLevel = Number((row.xpToNext / Math.max(1, row.xpPerMin)).toFixed(1));

    if (hitsToKillNormal < 1.5 || hitsToKillNormal > 7.5) {
      outliers.push(`Level ${row.level}: normal enemy takes ${hitsToKillNormal} hits (target 2-5).`);
    }
    if (hitsPlayerSurvives < 3.5 || hitsPlayerSurvives > 14) {
      outliers.push(`Level ${row.level}: player survives ${hitsPlayerSurvives} hits (target 5-10).`);
    }
    if (minutesToLevel < 1.5 || minutesToLevel > 75) {
      outliers.push(`Level ${row.level}: ${minutesToLevel} min to next level outside [1.5, 75] min band.`);
    }
    rows.push({ level: row.level, playerDmg, enemyDmg, hitsToKillNormal, hitsPlayerSurvives, minutesToLevel });
  }
  return { ok: outliers.length === 0, rows, outliers };
}

function buildDefaultLevels() {
  return Array.from({ length: 10 }, (_, idx) => {
    const L = idx + 1;
    const gearBonus = L * 4;
    return {
      level: L,
      playerHp: 90 + L * 28,
      playerAtk: 18 + L * 7 + gearBonus,
      playerDef: 12 + L * 6,
      enemyHp: 58 + L * 26,
      enemyAtk: 15 + L * 5,
      enemyDef: 8 + L * 5,
      xpPerMin: 40 + L * 18,
      xpToNext: Math.round((40 + L * 18) * (3 + L * 1.4)),
    };
  });
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const args = process.argv.slice(2);
  const levels = args.includes("--self-test") || !args[0]
    ? buildDefaultLevels()
    : JSON.parse(fs.readFileSync(path.resolve(args[0]), "utf8"));

  // 1. Test 500 random equip/buff/unequip cycles for zero drift
  const sheet = new StatSheet({ hp: 150, atk: 28, def: 20, crit: 5 });
  const baseline = JSON.stringify(sheet.snapshot());
  for (let i = 1; i <= 500; i++) {
    sheet.addModifier(`src_${i}`, "atk", "flat", (i % 17) + 3);
    sheet.addModifier(`src_${i}`, "atk", "pctAdd", 0.12);
    sheet.addModifier(`src_${i}`, "hp", "pctMult", 0.15);
  }
  for (let i = 500; i >= 1; i--) {
    sheet.removeSource(`src_${i}`);
  }
  if (JSON.stringify(sheet.snapshot()) !== baseline) {
    console.error("Modifier stack failed exact baseline revert!");
    process.exit(1);
  }

  // 2. Audit per-level curve
  const audit = auditRpgLevels(levels);
  console.log(JSON.stringify({ modifierRevert500Cycles: "PASS", ...audit }, null, 2));
  if (!audit.ok) process.exit(1);
}
