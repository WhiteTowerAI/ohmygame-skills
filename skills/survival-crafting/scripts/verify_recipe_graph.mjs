#!/usr/bin/env node
/**
 * Survival-Crafting Tech-Tree DAG Reachability, Spoilage Merge & Atomic Full-Bag Crafting Verifier.
 * Usage:
 *   node scripts/verify_recipe_graph.mjs --self-test
 *   node scripts/verify_recipe_graph.mjs ./recipes.json
 */
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

export function verifyTechTree({ startingResources = [], nodes = [], recipes = [] }) {
  const availableItems = new Set(startingResources);
  const builtStations = new Set(["hand"]);
  let changed = true;
  const unlockOrder = [];

  while (changed) {
    changed = false;
    for (const node of nodes) {
      if (!availableItems.has(node.yields) && (!node.requiresTool || availableItems.has(node.requiresTool))) {
        availableItems.add(node.yields);
        unlockOrder.push(`gather:${node.yields}`);
        changed = true;
      }
    }
    for (const r of recipes) {
      const stationOk = !r.station || builtStations.has(r.station);
      const inputsOk = Object.keys(r.inputs).every((item) => availableItems.has(item));
      if (stationOk && inputsOk) {
        if (!availableItems.has(r.output)) {
          availableItems.add(r.output);
          unlockOrder.push(`craft:${r.output}`);
          changed = true;
        }
        if (r.placesStation && !builtStations.has(r.placesStation)) {
          builtStations.add(r.placesStation);
          changed = true;
        }
      }
    }
  }

  const unreachableRecipes = recipes
    .filter((r) => !availableItems.has(r.output))
    .map((r) => ({ output: r.output, station: r.station ?? "hand", inputs: r.inputs }));

  return {
    ok: unreachableRecipes.length === 0,
    reachableItemsCount: availableItems.size,
    builtStations: [...builtStations],
    unlockOrder,
    unreachableRecipes,
  };
}

export function craftAtomically(slots, maxSlots, maxStack, recipe) {
  const next = slots.map((s) => ({ ...s }));
  for (const [item, needed] of Object.entries(recipe.inputs)) {
    const have = next.filter((s) => s.item === item).reduce((sum, s) => sum + s.count, 0);
    if (have < needed) return { crafted: false, slots };
  }
  for (const [item, needed] of Object.entries(recipe.inputs)) {
    let rem = needed;
    for (const s of next) {
      if (s.item === item && rem > 0) {
        const take = Math.min(s.count, rem);
        s.count -= take;
        rem -= take;
      }
    }
  }
  const compacted = next.filter((s) => s.count > 0);
  let outRem = recipe.outputCount ?? 1;
  for (const s of compacted) {
    if (s.item === recipe.output && s.count < maxStack) {
      const add = Math.min(maxStack - s.count, outRem);
      s.count += add;
      outRem -= add;
    }
  }
  while (outRem > 0) {
    if (compacted.length >= maxSlots) return { crafted: false, slots }; // Atomic rollback!
    const put = Math.min(maxStack, outRem);
    compacted.push({ item: recipe.output, count: put });
    outRem -= put;
  }
  return { crafted: true, slots: compacted };
}

export function mergeSpoilageStacks(a, b) {
  const total = a.count + b.count;
  return {
    count: total,
    freshness: Number(((a.count * a.freshness + b.count * b.freshness) / total).toFixed(4)),
  };
}

const SAMPLE_TREE = {
  startingResources: ["twigs", "flint", "berries"],
  nodes: [
    { yields: "wood", requiresTool: "flint_axe" },
    { yields: "stone", requiresTool: "flint_pickaxe" },
    { yields: "copper_ore", requiresTool: "stone_pickaxe" },
  ],
  recipes: [
    { output: "flint_axe", station: "hand", inputs: { twigs: 2, flint: 2 } },
    { output: "flint_pickaxe", station: "hand", inputs: { twigs: 2, flint: 3 } },
    { output: "workbench", station: "hand", placesStation: "workbench", inputs: { wood: 6 } },
    { output: "stone_pickaxe", station: "workbench", inputs: { wood: 3, stone: 4 } },
    { output: "furnace", station: "workbench", placesStation: "furnace", inputs: { stone: 10 } },
    { output: "copper_ingot", station: "furnace", inputs: { copper_ore: 2, wood: 1 } },
    { output: "copper_sword", station: "workbench", inputs: { copper_ingot: 3, wood: 2 } },
  ],
};

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const args = process.argv.slice(2);
  const spec = args.includes("--self-test") || !args[0]
    ? SAMPLE_TREE
    : JSON.parse(fs.readFileSync(path.resolve(args[0]), "utf8"));

  // Full-bag atomic checks: (1) frees a slot so output fits, (2) truly full bag rolls back without eating inputs
  const freedFit = craftAtomically([{ item: "wood", count: 6 }, { item: "berries", count: 10 }], 2, 10, {
    inputs: { wood: 6 },
    output: "workbench",
    outputCount: 1,
  });
  const rollbackFull = craftAtomically([{ item: "wood", count: 8 }, { item: "berries", count: 10 }], 2, 10, {
    inputs: { wood: 6 },
    output: "workbench",
    outputCount: 1,
  });
  const merged = mergeSpoilageStacks({ count: 9, freshness: 0.2 }, { count: 1, freshness: 1.0 });
  if (!freedFit.crafted || rollbackFull.crafted || rollbackFull.slots[0].count !== 8 || merged.freshness !== 0.28) {
    console.error("Atomic crafting or spoilage merge self-check failed");
    process.exit(1);
  }

  const dag = verifyTechTree(spec);
  console.log(JSON.stringify({ atomicBagCheck: "PASS", spoilageWeightedMerge: "PASS", ...dag }, null, 2));
  if (!dag.ok) process.exit(1);
}
