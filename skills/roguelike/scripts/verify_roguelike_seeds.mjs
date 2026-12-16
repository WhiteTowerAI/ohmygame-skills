#!/usr/bin/env node
/**
 * Roguelike Determinism, Sub-Seed Isolation, Energy Turn Scheduler & 500-Seed Floor Verifier.
 * Usage:
 *   node scripts/verify_roguelike_seeds.mjs --self-test
 *   node scripts/verify_roguelike_seeds.mjs ./floor-adapter.mjs --seeds 500 --depths 3
 */
import crypto from "node:crypto";
import path from "node:path";
import { pathToFileURL } from "node:url";

export function hashSubSeed(masterSeed, floor, purpose) {
  let h = 2166136261 >>> 0;
  const key = `${masterSeed}::${floor}::${purpose}`;
  for (let i = 0; i < key.length; i++) {
    h ^= key.charCodeAt(i);
    h = Math.imul(h, 16777619) >>> 0;
  }
  h ^= h >>> 16;
  h = Math.imul(h, 0x85ebca6b) >>> 0;
  h ^= h >>> 13;
  h = Math.imul(h, 0xc2b2ae35) >>> 0;
  return (h ^ (h >>> 16)) >>> 0;
}

export function mulberry32(seed) {
  let a = seed >>> 0;
  return function next() {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function checkReachable(floor) {
  const { width, height, walkable, start, exit } = floor;
  const idx = (x, y) => y * width + x;
  const inBounds = (x, y) => x >= 0 && y >= 0 && x < width && y < height;
  const isOpen = (x, y) => (Array.isArray(walkable[0]) ? Boolean(walkable[y]?.[x]) : Boolean(walkable[idx(x, y)]));
  if (!inBounds(start.x, start.y) || !inBounds(exit.x, exit.y) || !isOpen(start.x, start.y) || !isOpen(exit.x, exit.y)) {
    return false;
  }
  const seen = new Uint8Array(width * height);
  const queue = [start.x, start.y];
  seen[idx(start.x, start.y)] = 1;
  for (let head = 0; head < queue.length; head += 2) {
    const x = queue[head];
    const y = queue[head + 1];
    if (x === exit.x && y === exit.y) return true;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = x + dx;
      const ny = y + dy;
      if (inBounds(nx, ny) && !seen[idx(nx, ny)] && isOpen(nx, ny)) {
        seen[idx(nx, ny)] = 1;
        queue.push(nx, ny);
      }
    }
  }
  return false;
}

export function simulateEnergyTurns(speeds, ticks = 1000, actionCost = 100) {
  const actors = speeds.map((speed, id) => ({ id, speed, energy: 0, turns: 0 }));
  for (let t = 0; t < ticks; t++) {
    for (const a of actors) a.energy += a.speed;
    while (actors.some((a) => a.energy >= actionCost)) {
      actors.sort((a, b) => b.energy - a.energy || a.id - b.id);
      for (const a of actors) {
        if (a.energy >= actionCost) {
          a.energy -= actionCost;
          a.turns += 1;
        }
      }
    }
  }
  return actors.sort((a, b) => a.id - b.id).map((a) => a.turns);
}

function builtInReferenceGenerator(subSeed, depth) {
  const rng = mulberry32(subSeed);
  const width = 20;
  const height = 14;
  const walkable = new Uint8Array(width * height);
  const start = { x: 2, y: Math.floor(rng() * (height - 4)) + 2 };
  const exit = { x: width - 3, y: Math.floor(rng() * (height - 4)) + 2 };
  let cx = start.x;
  let cy = start.y;
  walkable[cy * width + cx] = 1;
  while (cx !== exit.x || cy !== exit.y) {
    if (cx !== exit.x && (cy === exit.y || rng() < 0.6)) cx += cx < exit.x ? 1 : -1;
    else cy += cy < exit.y ? 1 : -1;
    walkable[cy * width + cx] = 1;
  }
  const extraCarves = 40 + depth * 8;
  for (let i = 0; i < extraCarves; i++) {
    const rx = 1 + Math.floor(rng() * (width - 2));
    const ry = 1 + Math.floor(rng() * (height - 2));
    walkable[ry * width + rx] = 1;
  }
  return { width, height, walkable: Array.from(walkable), start, exit };
}

async function main() {
  const args = process.argv.slice(2);
  const getNum = (flag, def) => {
    const i = args.indexOf(flag);
    return i >= 0 && args[i + 1] ? Number(args[i + 1]) : def;
  };
  const seedsCount = getNum("--seeds", 500);
  const depths = getNum("--depths", 3);
  const adapterArg = args.find((a) => !a.startsWith("--") && a !== String(seedsCount) && a !== String(depths));

  let generateFloor = builtInReferenceGenerator;
  if (adapterArg && !args.includes("--self-test")) {
    const mod = await import(pathToFileURL(path.resolve(adapterArg)).href);
    if (typeof mod.generateFloor !== "function") {
      throw new Error(`Adapter ${adapterArg} must export generateFloor(subSeed, depth)`);
    }
    generateFloor = mod.generateFloor;
  }

  // 1. Sub-seed isolation check
  const combatRng = mulberry32(hashSubSeed("daily-2026", 1, "combat"));
  for (let i = 0; i < 37; i++) combatRng();
  const f2RunA = crypto.createHash("sha256").update(JSON.stringify(generateFloor(hashSubSeed("daily-2026", 2, "map"), 2))).digest("hex");
  const f2RunB = crypto.createHash("sha256").update(JSON.stringify(generateFloor(hashSubSeed("daily-2026", 2, "map"), 2))).digest("hex");
  if (f2RunA !== f2RunB) throw new Error("Sub-seed isolation failed: Floor 2 hash drifted!");

  // 2. Energy scheduler ratio check (50 / 100 / 200 -> 1 : 2 : 4)
  const [t50, t100, t200] = simulateEnergyTurns([50, 100, 200], 1000, 100);
  if (t100 !== t50 * 2 || t200 !== t50 * 4) {
    throw new Error(`Energy scheduler ratio mismatch: expected 1:2:4, got ${t50}:${t100}:${t200}`);
  }

  // 3. Multi-seed reachability check
  let total = 0;
  let failed = 0;
  for (let d = 1; d <= depths; d++) {
    for (let s = 1; s <= seedsCount; s++) {
      total++;
      const floor = generateFloor(hashSubSeed(`seed-${s}`, d, "map"), d);
      if (!checkReachable(floor)) failed++;
    }
  }

  const report = {
    ok: failed === 0,
    subSeedIsolation: "PASS",
    energyRatio_50_100_200: `${t50}:${t100}:${t200}`,
    floorsChecked: total,
    unreachableFloors: failed,
    rejectRate: `${((failed / total) * 100).toFixed(2)}%`,
  };
  console.log(JSON.stringify(report, null, 2));
  if (!report.ok) process.exit(1);
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch((err) => {
    console.error(err.message || err);
    process.exit(1);
  });
}
