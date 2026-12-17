---
name: rpg
description: "Design RPG progression, stats, combat math, loot affixes, and quests in any engine: source-tagged stat modifier stack (zero float drift after equip/unequip), pacing-derived XP tables, non-immune K/(K+def) mitigation formulas, regional level bands, and scripts/check_rpg_curve.mjs per-level TTK and stat-revert checks."
metadata:
  ohmygame-title: "RPG"
  ohmygame-title-zh-CN: "RPG 数值与成长"
  ohmygame-description: "Design RPG stats, combat math, loot affixes, and quests with drift-free modifier stacks and balanced XP curves."
  ohmygame-description-zh-CN: "构建无浮漂的来源标记属性修饰栈、节奏驱动经验表、双曲护甲减伤与分区域等级数值曲线。"
---

# RPG Stats, Progression Math, Loot & Quests

Adapted from `gamedev-skills/awesome-gamedev-agent-skills` (`skills/genres/rpg`, Apache-2.0) for OhMyGame projects. Owns **character progression and combat numbers**: leak-free buff/equipment modifier stacks, minutes-driven XP curves, non-degenerate defense mitigation, item affixes, and serializable quest state machines.

## When to Use

- Turn-based JRPGs, isometric/top-down ARPGs and Diablo-style looters, tactical RPGs, or action games with leveling, gear slots, and quests.
- Fixing stats drifting after unequipping gear or expiring buffs, armor stacking making enemies immune (`0` or `1` damage), late-game exponential number explosions, flat `"+1%"` boring loot, or quest progress breaking on reload.

## Core Workflow

1. **Build Stats as `Base + Source-Tagged Modifier Stack` (Never Mutate Base Stats)**
   - **Never** apply a buff or sword by doing `player.atk += 12` and `player.atk -= 12` on expire — floating-point rounding (`* 1.15 / 1.15`) and overlapping removals corrupt stats permanently!
   - Keep immutable `baseStats` per level and a list of active modifiers `{ sourceId, stat, layer: "flat" | "pctAdd" | "pctMult", value }`. Recompute derived stats deterministically:
     $$\text{Final} = \text{round}\Big((\text{Base} + \sum \text{flat}) \times (1 + \sum \text{pctAdd}) \times \prod (1 + \text{pctMult})\Big)$$
   - Sum percentage bonuses within the same layer (`+20%` and `+30%` = `+50%`) so stacking 6 items doesn't explode damage 20×. Remove modifiers strictly by `sourceId` (`"slot:weapon"`, `"buff:rage_42"`), and clamp or preserve `currentHp` ratio consistently so unequip/re-equip never free-heals to full!

2. **Derive XP Curves from Pacing Minutes, Not Blind Exponentials**
   - Pick target minutes per level (`~3-5 min` for levels 1–5, rising smoothly to `20-45 min` near cap) and compute `xpToNext(L) = expectedXpPerMin(L) * targetMinutes(L)` alongside quest XP rewards so following main quests keeps the player within `±1` level of regional enemies without mandatory grinding.
   - Avoid 100% 1:1 enemy auto-scaling to player level (which makes leveling feel pointless); use **regional level bands** so returning to early zones feels powerful while new regions demand upgrades.

3. **Pick Non-Immune Mitigation & Meaningful Loot Affixes**
   - Prefer hyperbolic armor mitigation $\text{Damage} = \text{Atk} \times \frac{K}{K + \text{Def}}$ (where $K$, e.g. `100`, is the armor needed to halve damage — every point of Defense adds `+1%` linear Effective HP and never reaches immunity) over raw `Atk - Def`, and round **once** at the final combat output (formatting UI numbers from that exact integer).
   - Target equal-level combat bands: normal enemy dies in `2-4` hits, player survives `5-8` normal hits, boss takes `25-55` hits.
   - Tie loot `itemLevel` to the monster/zone level and roll fewer, higher-impact affixes (`1` magic, `2` rare, `3 + unique proc` legendary) instead of six tiny `+1.2%` noise lines.
   - Persist character sheet, inventory, and **full quest state + objective counters** (not just a boolean `completed` flag) via `omg sdk setup` (`game.storage`) and expose `window.__OHMYGAME_PLAYTEST__`.

## Automated Progression & Modifier Stack Verifier (`scripts/check_rpg_curve.mjs`)

Audit per-level hits-to-kill, hits-survived, minutes-to-level outliers, and 1,000 random equip/buff/unequip cycles for exact zero-drift stat restoration:

```bash
node <SKILL_DIR>/scripts/check_rpg_curve.mjs --self-test
node <SKILL_DIR>/scripts/check_rpg_curve.mjs ./data/rpg-progression.json
```
