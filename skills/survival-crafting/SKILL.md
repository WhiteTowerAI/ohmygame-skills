---
name: survival-crafting
description: "Design survival-crafting and base-building sandbox loops (Minecraft / Valheim / Don't Starve style) in any engine: DAG tech-tree reachability without circular recipes, atomic full-inventory crafting, buff-vs-attrition needs clocks, weighted stack spoilage merging, nearby-chest crafting, and scripts/verify_recipe_graph.mjs checks."
metadata:
  ohmygame-title: "Survival Crafting"
  ohmygame-title-zh-CN: "生存建造与合成"
  ohmygame-description: "Design survival-crafting sandboxes with deadlock-free recipe graphs, atomic crafting, needs clocks, and spoilage."
  ohmygame-description-zh-CN: "设计无死锁科技树合成图、原子化满格制作、状态时钟、堆叠腐败加权与邻近箱子取料机制。"
---

# Survival, Crafting, Tech Trees & Base Logistics

Adapted from `gamedev-skills/awesome-gamedev-agent-skills` (`skills/genres/survival-crafting`, Apache-2.0) for OhMyGame projects. Owns the **gather -> craft -> build -> survive loop** so every tool tier opens a new expedition outward instead of collapsing into inventory chores or softlocked recipes.

## When to Use

- Top-down, 2.5D isometric, or 3D survival-crafting sandboxes, colony/base builders, or resource-gathering loops.
- Designing recipe/workstation tech trees, hunger/stamina/temperature clocks, inventory stack/weight relief, spoilage timers, or raid threat pacing.

## Core Workflow

1. **Pick the Needs Model First (`Buff` vs. `Attrition`)**
   - **Buff Model (Valheim-like, ideal for building/exploration focus)**: Eating up to 2–3 distinct foods boosts max HP and stamina for `8-20 minutes`; an empty stomach never kills the player outright.
   - **Attrition Model (Don't Starve / Minecraft-like, ideal for tense survival)**: Size drains against your **Day Clock** (e.g., `10-16 min` day/night cycle): a full hunger bar lasts `1.2-2.0 in-game days` (`thirst` drains `1.5-2x` faster), warning cues fire at `25-30%`, and `0%` applies gradual health attrition with time to recover — **never instant binary death**.

2. **Model Progression as a Verified DAG (`Resource -> Tool -> Node -> Station -> Next Tier`)**
   - Every crafting tier must unlock a previously unreachable biome hazard or harvest node (`Wood Pickaxe -> Stone -> Furnace + Copper -> Bronze Axe -> Hardwood`), and **auto-reveal recipes as soon as the player picks up any key ingredient** so players never need an external wiki.
   - Run `scripts/verify_recipe_graph.mjs` to guarantee **every item and workstation is reachable from starting hand-gathered resources** with zero circular dependencies (`Iron Pickaxe` requiring `Iron Ingot` mined only by `Iron Pickaxe`!).

3. **Atomic Crafting, Nearby-Chest Relief & Weighted Spoilage**
   - **Atomic Full-Bag Check**: Before consuming recipe inputs, calculate whether the output fits **after accounting for slots freed by completely consumed input stacks**! Never delete inputs first and fail to insert the crafted item into a full bag.
   - **Base Logistics Relief**: Let workbenches draw materials directly from nearby storage chests within radius `R`, and provide a 1-click `Quick-Stack to Nearby Chests` button so players spend time exploring rather than dragging icons.
   - **Weighted-Average Stack Spoilage**: When merging stack `(countA, freshnessA)` with `(countB, freshnessB)`, set `freshness = (countA * freshnessA + countB * freshnessB) / (countA + countB)` — taking `max()` lets players launder rotten food infinitely with 1 fresh berry!
   - **Progress-Gated Raids**: Scale base raids primarily by **tech tier / bosses defeated** (not raw wall-clock time alone, which punishes slow builders) and telegraph raids at least half a day ahead.
   - Persist modified world chunks, placed stations, and chest inventories via `omg sdk setup` (`game.storage`) and expose `window.__OHMYGAME_PLAYTEST__`.

## Automated Recipe DAG & Atomic Inventory Verifier (`scripts/verify_recipe_graph.mjs`)

Validate tech-tree reachability from starting resources, detect circular tier deadlocks, and verify atomic full-bag crafting conservation:

```bash
node <SKILL_DIR>/scripts/verify_recipe_graph.mjs --self-test
node <SKILL_DIR>/scripts/verify_recipe_graph.mjs ./data/recipes.json
```
