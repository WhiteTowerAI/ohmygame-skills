#!/usr/bin/env node
/**
 * Platformer Jump Physics Calculator & Fixed-Tick Integrator Simulator.
 * Derives launch velocity, rise/fall/cut gravity, tap-hop ratio, safe level reach, and tunneling checks.
 * Usage:
 *   node scripts/jump_tuner.mjs --height 3.5 --apex-time 0.32 --tile 16 --tick 60 --run-speed 7.5
 */
import { pathToFileURL } from "node:url";

export function computePlatformerMetrics({
  heightTiles = 3.5,
  apexTimeSec = 0.32,
  tilePx = 16,
  tickHz = 60,
  runSpeedTilesPerSec = 7.5,
  fallMultiplier = 1.85,
  cutMultiplier = 2.9,
  coyoteSec = 0.1,
  bufferSec = 0.1,
} = {}) {
  const dt = 1 / tickHz;
  const heightPx = heightTiles * tilePx;
  const riseGravity = (2 * heightPx) / (apexTimeSec * apexTimeSec);
  const launchSpeed = (2 * heightPx) / apexTimeSec;
  const fallGravity = riseGravity * fallMultiplier;
  const cutGravity = riseGravity * cutMultiplier;
  const runSpeedPx = runSpeedTilesPerSec * tilePx;
  // Cap terminal fall speed below 0.45 * tilePx per tick to prevent thin-platform tunneling
  const safeMaxFallPxPerSec = Math.floor(0.42 * tilePx * tickHz);

  const simulateJump = (holdSec) => {
    let y = 0; // positive = upward height in pixels
    let vy = launchSpeed;
    let t = 0;
    let peakY = 0;
    while (t === 0 || y > 0) {
      const held = t < holdSec;
      const g = vy > 0 ? (held ? riseGravity : cutGravity) : fallGravity;
      const nextVy = Math.max(-safeMaxFallPxPerSec, vy - g * dt);
      y += (vy + nextVy) * 0.5 * dt;
      vy = nextVy;
      t += dt;
      if (y > peakY) peakY = y;
      if (t > 5) break;
    }
    return {
      peakTiles: Number((peakY / tilePx).toFixed(2)),
      airtimeSec: Number(t.toFixed(3)),
      horizontalReachTiles: Number(((runSpeedPx * t) / tilePx).toFixed(2)),
    };
  };

  const fullJump = simulateJump(10);
  const shortHop = simulateJump(2 * dt);
  const warnings = [];
  if (Math.round(coyoteSec * tickHz) < 4) warnings.push("Coyote window is under 4 physics ticks; consider 0.08-0.12s.");
  if (shortHop.peakTiles / fullJump.peakTiles > 0.65) {
    warnings.push("Short-hop is >65% of full jump height; increase cutMultiplier for snappier tap control.");
  }

  return {
    inputs: { heightTiles, apexTimeSec, tilePx, tickHz, runSpeedTilesPerSec },
    constantsPx: {
      launchVelocityYDown: Number((-launchSpeed).toFixed(2)),
      riseGravity: Number(riseGravity.toFixed(2)),
      fallGravity: Number(fallGravity.toFixed(2)),
      releaseCutGravity: Number(cutGravity.toFixed(2)),
      runSpeedPxPerSec: Number(runSpeedPx.toFixed(2)),
      maxFallSpeedPxPerSec: safeMaxFallPxPerSec,
      coyoteTicks: Math.round(coyoteSec * tickHz),
      bufferTicks: Math.round(bufferSec * tickHz),
    },
    simulatedAtTick: {
      fullJump,
      twoTickShortHop: shortHop,
      recommendedCriticalPathLimits: {
        maxLedgeHeightTiles: Number(Math.max(1, fullJump.peakTiles - 0.5).toFixed(2)),
        maxFlatGapTiles: Number(Math.max(1, fullJump.horizontalReachTiles - 1.0).toFixed(2)),
      },
    },
    warnings,
  };
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const args = process.argv.slice(2);
  const num = (flag, fallback) => {
    const i = args.indexOf(flag);
    return i >= 0 && args[i + 1] ? Number(args[i + 1]) : fallback;
  };
  const out = computePlatformerMetrics({
    heightTiles: num("--height", 3.5),
    apexTimeSec: num("--apex-time", 0.32),
    tilePx: num("--tile", 16),
    tickHz: num("--tick", 60),
    runSpeedTilesPerSec: num("--run-speed", 7.5),
  });
  console.log(JSON.stringify(out, null, 2));
}
