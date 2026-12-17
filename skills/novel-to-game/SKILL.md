---
name: novel-to-game
description: "Adapt long novels, web fiction, or scripts into playable Web, FMV interactive drama, visual novel, RPG, or mini-games: multi-batch reading into SOURCE_BIBLE.md, branching choice design, and static dead-end graph validation. Use when turning a story text or IP into a game."
metadata:
  ohmygame-title: "Novel to Game"
  ohmygame-title-zh-CN: "小说与剧本改游戏"
  ohmygame-description: "Adapt long novels or scripts into playable interactive drama, visual novels, or RPGs with branching validation."
  ohmygame-description-zh-CN: "将长篇小说或剧本拆解为世界观圣经，改编为互动影游、视觉小说或 RPG 并校验分支死胡同。"
---

# Novel to Game Adaptation

Turn a novel, story outline, or screenplay into a grounded, playable game without losing foreshadowing, breaking character voices, or shipping unreachable endings. Inspired by `zenstory-ai/novel-to-game` (MIT).

## Workflow

1. **Multi-Batch Book Breakdown (`analysis/SOURCE_BIBLE.md`)**
   - Never stuff a long novel into a single summary pass. Read in sequential chapter batches (e.g., 3–5 chapters per pass), carrying an explicit cross-batch ledger of unresolved mysteries, faction rules, and character shifts.
   - Produce `analysis/SOURCE_BIBLE.md` following [`references/source-bible-template.md`](references/source-bible-template.md) with chapter citations for every core conflict, relationship edge, world rule, and **adaptation red line** (canon facts that choices must respect unless an explicit "What-If" branch is unlocked).

2. **Match the Story Engine & Platform**
   - **Interactive Narrative / Galgame**: Continuous scenes, dialogue, testimony, and consequential choices; track hidden relationship/karma variables in state rather than slapping generic affection bars on screen unless requested.
   - **Interactive FMV / Motion Drama**: Trigger short generated video clips (`omg gen video`) on pivotal choices, freeze on the final frame to seamlessly resume dialogue, and keep a still-frame fallback so the game stays completable offline/low-bandwidth.
   - **Systemic RPG / Mini-Game Slice**: Map world rules into turn-based combat, investigation, or 2–3 minute vertical-screen runs with a shareable verdict card at settlement.

3. **Author Consequential Story Graph & Validate (`scripts/validate_story_graph.mjs`)**
   - Store branching flow in a structured JSON story graph (or compile `.gal` / dialogue data to JSON) where **costs/mutations sit on choice transitions** rather than revisitable nodes (preventing infinite resource farming).
   - Every key choice must specify: *basis in character motive*, *immediate scene shift*, *state mutation*, and *which downstream scene echoes it*.
   - **Mandatory Gate**: Before handing off or building UI, validate the graph with:
     ```bash
     node <SKILL_DIR>/scripts/validate_story_graph.mjs <path/to/story-graph.json>
     ```
     Fix all unreachable nodes, dead-end non-ending scenes, undeclared state variables, and unguarded infinite loops until exit code is `0`.

4. **Build & Playtest**
   - Generate character turnaround/portraits (`omg gen image` + `omg image cutout`), voices (`omg gen audio`), and FMV clips (`omg gen video`) only after the story graph passes validation.
   - Walk at least 2 distinct ending routes end-to-end via `omg play`.
