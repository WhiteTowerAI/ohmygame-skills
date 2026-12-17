---
name: gameplay-balance-test
description: "Prevent degenerate exploits (idle camping, button mashing, infinite economy loops) and broken difficulty curves via static formula checks and scripts/run_balance_sim.mjs 500-run Monte Carlo bot telemetry (idle vs mash vs skilled play)."
metadata:
  ohmygame-title: "Gameplay Balance Test"
  ohmygame-title-zh-CN: "玩法数值与平衡测试"
  ohmygame-description: "Catch exploits and broken difficulty curves with static invariant checks and 500-run bot simulations."
  ohmygame-description-zh-CN: "通过静态公式不变量检查与 500 局蒙特卡洛机器人模拟，排查挂机、乱按等数值漏洞。"
---

# Gameplay Invariants & Automated Balance Simulation

AI-generated games frequently look complete on the surface while harboring fatal balance defects: standing still or mashing one button beats skilled timing, one weapon strictly dominates all others, or wave 3 spikes TTK 10× and softlocks progression.

## Strict Anti-Hallucination Gate

Check actual data/code files first (`data/`, `server/rules.ts`, weapon/enemy tables, simulation module). **If no numeric formulas, data tables, or playable simulation hooks exist yet, output `NOT ASSESSED — NO DATA` and name the missing file** — never fabricate a clean balance report.

## Three-Step Balance Workflow

1. **Enforce Gameplay Invariants in Code**
   Translate design promises into hard rule invariants:
   - *Idle is weak*: Passive waiting drains score multiplier, spawns anti-camp pressure, or yields zero reward.
   - *Mashing / Hold-only is weak*: Attacks have recovery/stamina/ammo cooldowns or overheat penalties so timed bursts outperform spam.
   - *No strictly dominated options*: Across items/cards at equal cost, if `Option A` beats `Option B` on DPS, range, AND safety simultaneously, rebalance before shipping.

2. **Audit Economy Faucets, Sinks & TTK Curves**
   - Compute `TTK = EnemyHP / EffectivePlayerDPS` across early, mid, and boss waves; flag >3× unannounced single-wave spikes or unkillable `Defense >= Attack` states.
   - Map every currency **Faucet** (income/min) against **Sinks** (upgrade/consumable drain); ensure no `buy -> craft/sell` cycle yields net positive currency.

3. **Run 500-Episode Bot Telemetry (`scripts/run_balance_sim.mjs`)**
   Expose a lightweight headless step adapter (`export function simulateEpisode({ policy, seed }) => ({ score, survivedSec, won })`) and run:
   ```bash
   node <SKILL_DIR>/scripts/run_balance_sim.mjs ./sim-adapter.mjs --episodes 500
   ```
   The gate **fails automatically** if `idle` or `mash` achieves `>= 60%` of `skilled` median score, or if `skilled` win rate falls outside `[15%, 92%]`. Tune constants and re-run until green.
