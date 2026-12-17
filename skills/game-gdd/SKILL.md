---
name: game-gdd
description: "Write and sync lightweight game design docs: a one-page GDD with a feature index, concrete starting numbers, and check_docs.py link/status verification. Use to draft a GDD, spec a mechanic, or sync docs after playtests or code changes; not for greybox coding without docs."
metadata:
  ohmygame-title: "One-Page Game GDD"
  ohmygame-title-zh-CN: "单页游戏策划文档"
  ohmygame-description: "Write lean one-page game design docs with concrete starting balance tables and code-to-doc checks."
  ohmygame-description-zh-CN: "编写精炼的单页游戏策划案与数值假设表，并自动校验文档链接与代码实现一致性。"
---

# Game Docs (GDD)

Keep a game's design written down in as few words as will stay true. The GDD is one page that says what the game is and maps its features; each feature's detail lives in its own short note; and every number in the docs matches the code. Docs nobody keeps current are worse than none, so write less, edit in place, and sync after every change.

## When to use

Run only when the user asked for game design docs, or when the project already has a GDD and a feature is being designed, changed, built, or cut. A request to build a game or a feature is not a request for docs: build the playable slice directly (using the matching engine skill or `game-prototyping`) and offer docs in one line at the end. Level blockouts go to scene/map design; READMEs, API docs, and code comments are not this skill's job.

## Workflow

1. **Look before writing.**
   - Find existing docs: `GDD.md`, `*design*`, `*spec*`, `docs/`, `design/`, a wiki folder, `specs/`, or `.kiro/specs/`. Keep their folder, file names, language, and format.
   - Read the conversation and, when code exists, the repo and `git diff` / `git log`. Never ask what the repo or chat already answers.
   - Sort the project into one of three cases:
     - **No GDD.** Only a request for a GDD starts one.
     - **A GDD in this layout** (a feature index plus `features/<slug>/design.md`). Use the modes below as written.
     - **A GDD in any other form** (one long file, a wiki page, spec-tool folders). **Edit it in place, in its own format.** Make the smallest edit in the user's style without restructuring unless asked (Mode E).
2. **Pick the mode** and read its section in [references/workflow-modes.md](references/workflow-modes.md):

   | The user wants | Mode |
   | --- | --- |
   | a GDD, and there is none | **A. Draft the GDD** |
   | a new feature written up | **B. New feature** |
   | a feature changed after a playtest, tuning, rework, or cut | **C. Change a feature** |
   | the docs to match code that was just written or changed | **D. Sync after coding** |
   | an existing GDD split into this layout (asked explicitly) | **E. Migrate** |
   | a design decision recorded | **F. Record a decision** |

3. **Write.** Use the template for the doc you are creating and [references/doc-rules.md](references/doc-rules.md) for where each fact lives, decision rows, and proof annotations. Change existing docs with small targeted edits; preserve the user's wording.
4. **Verify.** Run the bundled checker on the docs folder (paths relative to this skill folder):
   ```bash
   python3 <SKILL_DIR>/scripts/check_docs.py <project>/docs
   python3 <SKILL_DIR>/scripts/check_docs.py <project>/design --gdd game-design.md
   ```
   Exit 0 means clean. Exit 1: fix every `ERROR` and real `WARNING`. A `NOTE gdd-no-index` means the GDD uses a custom single-file layout — leave its structure alone. Reread every number you touched against the real code or diff.
5. **Hand off** concisely: list created/updated docs, 2–4 lines of substance, `[ASSUMPTION]` defaults and blocking questions, and updated feature statuses.

## What to write, and when

| Moment | Write |
| --- | --- |
| The user asks for a GDD | `GDD.md` from [references/gdd-template.md](references/gdd-template.md) (~1 page), plus `features/<slug>/design.md` with concrete rules and starting numbers (`[ASSUMPTION]`-marked) for the 2–3 core-loop features only. Other features stay index rows (`idea`). |
| A feature is designed | `features/<slug>/design.md` from [references/feature-templates.md](references/feature-templates.md). |
| A feature first gets code (`in progress`) | Short `implementation.md` and `testing.md` written against actual code. |
| Shared architecture appears | `ARCHITECTURE.md` from [references/architecture-template.md](references/architecture-template.md). Note OhMyGame SDK usage (`@ohmygame/game-sdk` for saves, leaderboards, and rooms) rather than custom backends. |

**Statuses**: `idea` -> `designed` -> `in progress` -> `implemented`, plus `changed — code pending` and `cut`. Keep the GDD index row and `design.md`'s `**Status:**` header identical.

## Gotchas

- **Never generate 20+ files upfront.** One `GDD.md` plus 2–3 core-loop feature notes maximum before code exists.
- **Never hand back an empty template.** Always propose concrete mechanics and starting numbers marked `[ASSUMPTION]`.
- **One fact, one home.** Never duplicate tuning numbers across two docs; link instead so numbers do not drift.
- **Sync from `git diff` first.** In Modes C and D, read code diffs before asking the user for numbers that already landed in code.

## Resources

- [references/workflow-modes.md](references/workflow-modes.md) — steps for Modes A–F
- [references/doc-rules.md](references/doc-rules.md) — single-source-of-truth rules and proof annotations
- [references/gdd-template.md](references/gdd-template.md) — one-page GDD template
- [references/feature-templates.md](references/feature-templates.md) — `design.md`, `implementation.md`, `testing.md`
- [references/architecture-template.md](references/architecture-template.md) — shared architecture note
- `scripts/check_docs.py` — deterministic link, status, and single-home validator
