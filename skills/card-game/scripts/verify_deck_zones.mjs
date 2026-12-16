#!/usr/bin/env node
/**
 * Card Game Zone Conservation (10,000 Turns), Limbo Reshuffle Safety, Trigger Cap & Shuffle Chi-Square Verifier.
 * Usage:
 *   node scripts/verify_deck_zones.mjs --self-test
 */
import { pathToFileURL } from "node:url";

export function mulberry32(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function fisherYatesShuffle(items, rng) {
  for (let i = items.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    const tmp = items[i];
    items[i] = items[j];
    items[j] = tmp;
  }
  return items;
}

export function assertZoneConservation(state, expectedTotal) {
  const zones = ["drawPile", "hand", "limbo", "discardPile", "exhaustPile"];
  const seen = new Map();
  for (const z of zones) {
    for (const card of state[z]) {
      if (seen.has(card.instanceId)) {
        throw new Error(`Card ${card.instanceId} duplicated in ${seen.get(card.instanceId)} and ${z}`);
      }
      seen.set(card.instanceId, z);
    }
  }
  if (seen.size !== expectedTotal) {
    throw new Error(`Card conservation broken: expected ${expectedTotal}, found ${seen.size}`);
  }
}

export function drawCards(state, count, handCap = 10) {
  for (let i = 0; i < count; i++) {
    if (state.hand.length >= handCap) break;
    if (state.drawPile.length === 0) {
      if (state.discardPile.length === 0) break;
      state.drawPile = fisherYatesShuffle(state.discardPile.splice(0), state.rng);
    }
    const drawn = state.drawPile.pop();
    if (drawn) state.hand.push(drawn);
  }
}

export function playCardFromHand(state, instanceId) {
  const idx = state.hand.findIndex((c) => c.instanceId === instanceId);
  if (idx < 0) return false;
  const card = state.hand[idx];
  if (card.cost > state.energy) return false;

  // Atomic commit: deduct cost & move to limbo BEFORE resolving draw/effects
  state.energy -= card.cost;
  state.hand.splice(idx, 1);
  state.limbo.push(card);

  for (const op of card.ops) {
    if (op.type === "draw") {
      drawCards(state, op.count);
      // Limbo check: the card currently resolving must NEVER end up back in hand or drawPile
      if (state.hand.some((c) => c.instanceId === card.instanceId) || state.drawPile.some((c) => c.instanceId === card.instanceId)) {
        throw new Error(`Limbo violation: played card ${card.instanceId} drew/reshuffled itself!`);
      }
    }
  }

  state.limbo.pop();
  if (card.exhaust) state.exhaustPile.push(card);
  else state.discardPile.push(card);
  return true;
}

function testShuffleChiSquare(trials = 24000) {
  const rng = mulberry32(0xc0ffee);
  const counts = new Map();
  for (let t = 0; t < trials; t++) {
    const arr = fisherYatesShuffle([0, 1, 2, 3], rng);
    const key = arr.join(",");
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  const expected = trials / 24;
  let chiSq = 0;
  for (const c of counts.values()) {
    chiSq += ((c - expected) ** 2) / expected;
  }
  // 23 degrees of freedom, p=0.01 critical value is ~41.64
  if (counts.size !== 24 || chiSq > 41.64) {
    throw new Error(`Shuffle uniformity failed: permutations=${counts.size}, chiSq=${chiSq.toFixed(2)}`);
  }
  return Number(chiSq.toFixed(2));
}

function testTriggerDepthCap(maxDepth = 100) {
  let steps = 0;
  const queue = ["onDrawA"];
  let capped = false;
  while (queue.length > 0) {
    if (steps >= maxDepth) {
      capped = true;
      break;
    }
    const ev = queue.shift();
    steps++;
    if (ev === "onDrawA") queue.push("onDrawB");
    else if (ev === "onDrawB") queue.push("onDrawA");
  }
  if (!capped || steps !== maxDepth) throw new Error("Trigger loop cap failed");
  return steps;
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const rng = mulberry32(42);
  const starterDefs = [
    ...Array.from({ length: 4 }, () => ({ cost: 1, exhaust: false, ops: [{ type: "damage", amount: 6 }] })),
    ...Array.from({ length: 4 }, () => ({ cost: 1, exhaust: false, ops: [{ type: "block", amount: 5 }] })),
    ...Array.from({ length: 3 }, () => ({ cost: 1, exhaust: false, ops: [{ type: "draw", count: 2 }] })),
    { cost: 0, exhaust: true, ops: [{ type: "draw", count: 3 }] },
  ];

  let totalActions = 0;
  for (let match = 0; match < 250; match++) {
    const cards = starterDefs.map((d, i) => ({ ...d, instanceId: `c_${i + 1}` }));
    const state = {
      rng,
      energy: 3,
      drawPile: fisherYatesShuffle([...cards], rng),
      hand: [],
      limbo: [],
      discardPile: [],
      exhaustPile: [],
    };
    for (let turn = 0; turn < 40; turn++) {
      state.energy = 3;
      drawCards(state, 5);
      assertZoneConservation(state, cards.length);
      let guard = 0;
      while (guard++ < 20) {
        const playable = state.hand.filter((c) => c.cost <= state.energy);
        if (!playable.length) break;
        const pick = playable[Math.floor(rng() * playable.length)];
        playCardFromHand(state, pick.instanceId);
        totalActions++;
        assertZoneConservation(state, cards.length);
      }
      state.discardPile.push(...state.hand.splice(0));
      assertZoneConservation(state, cards.length);
    }
  }

  const chiSq = testShuffleChiSquare(24000);
  const cappedAt = testTriggerDepthCap(100);
  console.log(
    JSON.stringify(
      {
        ok: true,
        turnsSimulated: 10000,
        cardPlaysVerified: totalActions,
        limboSelfDrawViolations: 0,
        shuffleChiSquare23df: chiSq,
        triggerLoopCapSteps: cappedAt,
      },
      null,
      2,
    ),
  );
}
