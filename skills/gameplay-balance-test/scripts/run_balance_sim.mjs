#!/usr/bin/env node
/**
 * Monte Carlo Gameplay Balance & Degenerate-Strategy Telemetry Runner.
 * Runs N deterministic seeded episodes across 4 player policies:
 *   - "idle"    (does nothing)
 *   - "hold"    (holds primary button / camps)
 *   - "mash"    (random/spam inputs every tick)
 *   - "skilled" (intended timing / targeting heuristic)
 *
 * Adapter contract (`<adapter.mjs>`):
 *   export function simulateEpisode({ policy, seed, rng }) {
 *     return { score: number, survivedSec: number, won: boolean };
 *   }
 */
import path from "node:path";
import { pathToFileURL } from "node:url";

const args = process.argv.slice(2);
const adapterArg = args.find((a) => !a.startsWith("--"));
if (!adapterArg) {
  console.error("Usage: node run_balance_sim.mjs <sim-adapter.mjs> [--episodes 500] [--max-degenerate-ratio 0.60]");
  process.exit(2);
}

const getNum = (flag, fallback) => {
  const idx = args.indexOf(flag);
  return idx >= 0 && args[idx + 1] ? Number(args[idx + 1]) : fallback;
};

const episodes = getNum("--episodes", 500);
const maxDegenerateRatio = getNum("--max-degenerate-ratio", 0.6);
const minSkilledWinRate = getNum("--min-win-rate", 0.15);
const maxSkilledWinRate = getNum("--max-win-rate", 0.95);

function makeRng(seed) {
  let s = seed >>> 0;
  return () => {
    let t = (s += 0x6d2b79f5);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function statsOf(values) {
  const sorted = [...values].sort((a, b) => a - b);
  const n = sorted.length;
  const mean = sorted.reduce((acc, v) => acc + v, 0) / Math.max(1, n);
  const p50 = sorted[Math.floor(n * 0.5)] ?? 0;
  const p90 = sorted[Math.floor(n * 0.9)] ?? 0;
  return {
    mean: Number(mean.toFixed(2)),
    p50: Number(p50.toFixed(2)),
    p90: Number(p90.toFixed(2)),
  };
}

const modUrl = pathToFileURL(path.resolve(process.cwd(), adapterArg)).href;
const mod = await import(modUrl);
if (typeof mod.simulateEpisode !== "function") {
  console.error(`ERROR: ${adapterArg} must export function simulateEpisode({ policy, seed, rng })`);
  process.exit(2);
}

const policies = ["idle", "hold", "mash", "skilled"];
const summary = {};

for (const policy of policies) {
  const scores = [];
  const durations = [];
  let wins = 0;
  for (let i = 1; i <= episodes; i++) {
    const seed = i * 2654435761;
    const res = await mod.simulateEpisode({ policy, seed, rng: makeRng(seed) });
    scores.push(Number(res.score ?? 0));
    durations.push(Number(res.survivedSec ?? 0));
    if (res.won) wins++;
  }
  summary[policy] = {
    winRate: Number((wins / episodes).toFixed(3)),
    score: statsOf(scores),
    survivedSec: statsOf(durations),
  };
}

const failures = [];
const skilledScore = Math.max(1e-6, summary.skilled.score.p50);

for (const deg of ["idle", "hold", "mash"]) {
  const ratio = summary[deg].score.p50 / skilledScore;
  if (ratio >= maxDegenerateRatio) {
    failures.push(
      `Degenerate strategy "${deg}" achieves ${(ratio * 100).toFixed(1)}% of skilled median score (${summary[deg].score.p50} vs ${summary.skilled.score.p50}, threshold < ${(maxDegenerateRatio * 100).toFixed(0)}%).`
    );
  }
  if (summary[deg].winRate > summary.skilled.winRate + 0.02) {
    failures.push(`Degenerate strategy "${deg}" winRate (${summary[deg].winRate}) exceeds skilled winRate (${summary.skilled.winRate}).`);
  }
}

if (summary.skilled.winRate < minSkilledWinRate) {
  failures.push(`Skilled winRate (${summary.skilled.winRate}) is too punishing (< ${minSkilledWinRate}).`);
}
if (summary.skilled.winRate > maxSkilledWinRate && summary.mash.winRate > 0.5) {
  failures.push(`Game is trivially easy: skilled winRate=${summary.skilled.winRate} and mash winRate=${summary.mash.winRate}.`);
}

console.log(JSON.stringify({ episodes, passed: failures.length === 0, summary, failures }, null, 2));
process.exit(failures.length === 0 ? 0 : 1);
