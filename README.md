<div align="center">

<h1>OhMyGame Skills</h1>

<p><b>Official game-making <a href="https://agentskills.io">Agent Skills</a> and the v2 Skills marketplace index for <a href="https://github.com/WhiteTowerAI/ohmygame">OhMyGame</a>.</b></p>

<p>
  <a href="https://github.com/WhiteTowerAI/ohmygame"><img alt="OhMyGame" src="https://img.shields.io/badge/OhMyGame-skills%20index%20v2-111827?style=flat-square" /></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-Apache%202.0-blue?style=flat-square" /></a>
  <a href="https://discord.gg/TkrgvGQ2Zc"><img alt="Discord" src="https://img.shields.io/badge/discord-join-5865F2?style=flat-square&logo=discord&logoColor=white" /></a>
</p>

<p>
  <a href="https://github.com/WhiteTowerAI/ohmygame">OhMyGame</a> ·
  <a href="https://ohmygame.ai/docs/skills/">Skills Guide</a> ·
  <a href="https://ohmygame.ai/docs/skills/publish/">Publish a Skill</a> ·
  <a href="https://github.com/WhiteTowerAI/ohmygame/blob/main/docs/skills.md">Skills Contract</a> ·
  <a href="https://agentskills.io">Agent Skills</a>
</p>

</div>

72 game-making Skills across 4 collections and 44 standalone folders—covering
browser engines, pixel art, 3D pipelines, game feel, audio, genres, QA, and
publishing. Each Skill is a standard [Agent Skills](https://agentskills.io)
folder (`SKILL.md`), working in OhMyGame, Claude Code, Codex, Pi, and other
compatible agents.

`index.yml` packages each Skill into a deterministic ZIP, signs valid releases
with Ed25519, and mirrors archives, covers, hover previews, and README pages to
`skills.ohmygame.ai` for **Skills › Discover** (every marketplace install is
verified against its signature and SHA-256 digest).

> [!TIP]
> Publishing your own Skill? No PR here is needed—use **Publish to Discover**
> in OhMyGame (`omg skill publish <name>`) or tag your own public, non-fork
> GitHub repository with `ohmygame-skill`.

```mermaid
flowchart LR
  Official["WhiteTowerAI/ohmygame-skills (skills/ & collections/)"] -->|"push to main"| Indexer["index.yml (static checks + ZIP + Ed25519)"]
  Community["Community repos (topic: ohmygame-skill)"] -->|"GitHub Release"| Indexer
  Indexer -->|"signed ZIPs + assets"| Mirror["skills.ohmygame.ai (v2 index + mirror)"]
  Mirror -->|"SHA-256 + signature verified"| App["OhMyGame (Skills › Discover & omg CLI)"]
```

## Install Skills

Browse and install from **Skills › Discover** in OhMyGame, or from the command
line (commands preview what will be installed first; pass `--yes` to apply):

```sh
omg skill add ohmygame/pixel-art-style --yes             # install globally
omg skill add ohmygame/web-game-studio --project --yes   # install a collection into one project
omg skill add owner/repo --yes                           # install from Discover or GitHub
omg skill update --yes                                   # update marketplace-installed Skills
```

You can also add any GitHub repository, local folder, or `.zip` from **Skills › Add**
in OhMyGame.

## What's here

### Collections (4)

| Collection | What it covers |
| --- | --- |
| [Web Game Studio](collections/web-game-studio) | Ten Skills for browser games, from idea to playtest |
| [Game Studio](collections/game-studio) | Three Skills for games in any engine |
| [Realtime World & VFX Studio](collections/realtime-world-vfx) | Ten Skills for dynamic 2D/3D game weather, water optics, landscapes, WebGL2 shaders, procedural PBR materials and elemental combat VFX |
| [Agent Sprite & Map Forge](collections/agent-sprite-forge) | Five Skills ([`0x0funky/agent-sprite-forge`](https://github.com/0x0funky/agent-sprite-forge) `v1.2.1` by [@0x0funky](https://x.com/0x0funky), MIT) for 2D characters, image-painted moves, living idles, 8-dir walkers, 32-angle breakable props, image-to-video sprite loops, and walkable layered pixel maps or HD-2D stages wired natively to `omg gen` |

### Standalone Skills (44)

| Skill | What it covers |
| --- | --- |
| [Aseprite AI Artist](skills/aseprite-ai-artist) | Refine, shade, re-palette, rig, animate and critique existing or new pixel-art assets in live or headless Aseprite with 62 craft rulebooks |
| [Pixel Art Style](skills/pixel-art-style) | Lock authentic sprite-sheet pixel-art palettes, snap grids with quantize_pixel_art.py, and enforce Nearest filtering and 9-slice HUDs |
| [Pixelcore](skills/pixelcore) | Procedurally lit, layered pixel-art games, scenes and seamless loops on a zero-dependency WebGL2 2D deferred lighting engine (`v0.4.0`) |
| [Papercraft](skills/papercraft) | Handcrafted pop-up book papercraft games and interactive 3D/2D cardstock dioramas with springy hinges, slotted crosses and tilt-shift shadows |
| [Isometric 2.5D Style](skills/isometric-25d-style) | 2.5D isometric worlds with exact 2:1 diamond grid math, screen-to-tile picking, viewport culling and topological multi-tile depth sorting |
| [Anime 2D Character Style](skills/anime-2d-character-style) | Consistent 2D anime character turnarounds, dynamic Canvas rim-relighting and breathing portraits, and locomotion foot-slide gating |
| [Stylized UI and VFX](skills/stylized-ui-and-vfx) | World-grounded tactile game HUDs with 0ms interruptible feedback and procedural GLSL lightning, frost and fire VFX shaders |
| [Create Game Assets](skills/create-game-assets) | Batch-generate cohesive 2D game sprite families, strip backgrounds cleanly, and plant uniform bottom-center feet anchors |
| [NB3 Pixel Character Craft](skills/nb3-pixel-character-craft) | Animated 2D true-pixel character sprite sheets (8-dir Isometric, 4-dir Top-Down, 64x64 Side-Scroller and 14 NPC actions) from CC0 2-Bone IK mannequins |
| [Sprite Stacking](skills/sprite-stacking) | Build 360-degree rotatable fake-3D stacked-slice sprites, articulated rigs and 16-direction sheets from 4 orthographic 2D pixel views, `.glb`/`.obj` 3D models or JSON voxel recipes (Canvas2D & Godot 4) |
| [Sculta Parametric 3D](skills/sculta) | Model watertight hard-surface 3D props, modular architecture and mechanical parts in milliseconds via declarative Sculta-Pipe to meter-scaled GLB |
| [3D Model Cleanup](skills/model-cleanup-3d) | Clean raw AI-generated 3D meshes via headless Blender: polygon decimation, bottom-center feet origin snapping, meter scaling and texture clamping |
| [PixiJS v8 Game](skills/pixijs-game) | PixiJS v8 async Application.init() bootstrap, Assets bundle loading, leak-free scene teardown and OhMyGame playtest state hooks |
| [Phaser Game](skills/phaser-game) | Phaser 4 / 3.90 multi-scene architecture with clean init() run-state resets, parallel HUD overlays and Arcade Physics object pooling |
| [Three.js 3D Game](skills/threejs-game) | Three.js fixed-timestep 60Hz loop, daylight art-direction presets, three-effect post-processing discipline and multi-camera visual inspection hooks |
| [Game Feel System](skills/game-feel-system) | Drop-in GameFeelController for hitstop freeze frames, quadratic trauma camera shake, volume-preserving squash-and-stretch, coyote time and input buffering |
| [Camera and Controls](skills/camera-and-controls) | Unified Keyboard, Gamepad and auto-mounted mobile virtual thumbstick input paired with a 2D deadzone and velocity look-ahead camera |
| [Procedural Game Audio](skills/procedural-game-audio) | Zero-asset WebAudio procedural arcade SFX synthesizer, 4-bus voice-ducking mixer and iOS Safari first-touch AudioContext unlocker |
| [Game Prototyping](skills/game-prototyping) | Zero-credit greybox core-loop validation before spending media quota, paired with a 5-state arcade loop shell and risk-reward combo scoring |
| [One-Page Game GDD](skills/game-gdd) | Lean one-page GDD and feature specs with explicit [ASSUMPTION] starting balance tables and automated code-to-doc consistency checks |
| [Novel to Game](skills/novel-to-game) | Multi-batch long-novel breakdown into a grounded SOURCE_BIBLE.md and static DAG validation for dead ends and variable softlocks in branching stories |
| [Blind Playtest QA](skills/blind-playtest-qa) | Fresh-player black-box playtesting via omg play without reading source spoilers, paired with an automated HUD overlap and mobile safe-area auditor |
| [Gameplay Balance Test](skills/gameplay-balance-test) | Rule-level anti-exploit invariants and a 500-episode Monte Carlo bot simulator comparing idle, button-hold and mash strategies against skilled play |
| [Web Release Check](skills/web-release-check) | Pre-launch verifier for OhMyGame's 100 MB / 65,535-file share limits, dist/index.html presence, Linux case-sensitive 404s, WebKit traps and audio unlock |
| [Roguelike](skills/roguelike) | Run-based roguelikes, roguelites and survivors with run-vs-profile isolation, hierarchical sub-seeded RNG, energy turn scheduling and 500-seed reachability checks |
| [Tower Defense](skills/tower-defense) | Lane and mazing tower defense with anti-block BFS checks, leftover-distance waypoint movement, first-along-path targeting and wave DPS-vs-EHP curve auditing |
| [Card Game](skills/card-game) | Card games and roguelike deckbuilders with single-zone conservation, limbo play resolution, data-driven effect ops, capped triggers and seeded Fisher-Yates shuffles |
| [Platformer](skills/platformer) | 2D/2.5D side-scrolling platformers with tile-derived jump physics (`jump_tuner.mjs`), fixed-tick half-step integration, coyote/buffer consumption and corner correction |
| [Puzzle](skills/puzzle) | Match-3 cascades, Sokoban crate-pushing and deduction grids with pure state-to-event playback, RNG-safe exact undo stacks and BFS solver level verification |
| [RPG](skills/rpg) | RPG stats, combat math, loot affixes and quests with source-tagged modifier stacks (zero unequip float drift), minutes-driven XP tables and hyperbolic armor mitigation |
| [Survival Crafting](skills/survival-crafting) | Survival-crafting loops with deadlock-free recipe/station DAG checks, atomic full-inventory crafting, buff-or-attrition needs clocks and weighted stack spoilage |
| [FPS Shooter](skills/fps-shooter) | First-person and 3D shooter combat with remainder-preserving fire-rate timers across 30–144 FPS, dt-free mouse look, FOV-scaled ADS zoom and decaying recoil offsets |
| [Game Cover Studio](skills/game-cover-studio) | Multi-platform game covers, square icons and store capsules (OhMyGame, Steam, itch.io, TapTap, Xiaohongshu) combining engine-native Key Art with game-matched typography |
| [Game Promo Trailer](skills/game-promo-trailer) | High-retention 15–30s 16:9 storefront and 9:16 vertical gameplay trailers pairing authentic peak-action capture with a deterministic HTML timeline and -14 LUFS muxing |
| [Google Fonts](skills/google-fonts) | Search 1,923 enriched Google Fonts and 73 pairings by game genre/mood, pair Latin and CJK typefaces cleanly, and generate modular type-scale CSS variables and preconnected `css2` embeds |
| [Ark Pixel Font](skills/ark-pixel-font) | Bundle offline 10px and 12px Pan-CJK and Latin pixel fonts (`TakWolf/ark-pixel-font`, OFL-1.1) into web games with crisp integer-multiple sizing, extruded arcade titles and subpixel CSS auditing |
| [Pixel Liquid GIF](skills/pixel-liquid-gif) | Procedurally generate 100+ crisp 64x64 cel-shaded pixel-art liquid animations (potions, boba, coffee, lava, lab reagents) as GIFs or transparent PNG sprite strips |
| [Pixel Style Presets](skills/pixel-style-presets) | Generate and grid-snap 10 curated true-pixel art presets (320x180 landscapes, jewel prop sheets, 16x16 micro icons, chibi vignettes, animal stickers and 2-color prints) |
| [Pixelbolt](skills/pixelbolt) | Simulate and bake deterministic 2D pixel-art VFX (fire, explosions, water splashes, smoke, lightning, crystals, 6-phase ultimates) sprites, and packed PNG frame sheets via zero-dependency Node CLI (`v0.27.0`) |
| [Proper Pixel Art](skills/proper-pixel-art) | Restore noisy or blurry AI pseudo-pixel outputs to crisp 1x pixel grids with majority-vote cell snapping, or lock exact `N×N` target dimensions via checkerboard reference canvases |
| [Image & Video to Pixel Art](skills/image-to-pixel) | Convert photos, 3D renders, animated GIFs and video frame folders into retro pixel art with 16 dithering algorithms (Bayer, Floyd-Steinberg, Atkinson, Blue Noise) and 24 classic/Lospec palettes |
| [Pixel Art Code Studio](skills/pixel-art-studio) | Author deterministic pixel-art sprites, 4-direction LPC character sheets, tilesets and frame animations directly via Python/Pillow scripts without Aseprite or diffusion models |
| [Codixel](skills/codixel) | Reference-driven pixelate-to-rig-to-animate toolkit (`core/pixel.js`) for turning concept images into articulated pixel parts, layered VFX and looping frame strips |
| [Afterbloom Paper Diorama](skills/afterbloom-paper-diorama) | 2:1 isometric 96-colour paper-diorama pixel worlds built with Aseprite Lua and a Godot 4 renderer featuring swaying foliage, water reflections, cast shadows, vehicles, residents and 2D terrain (`v1.3.0`) |

> [!NOTE]
> Plugin-paired Skills for `aseprite`, `blender`, `tiled`, `bilibili-toy`,
> `galgame`, `taptap`, and `taptap-maker` live alongside their plugins in
> [`WhiteTowerAI/ohmygame/plugins/`](https://github.com/WhiteTowerAI/ohmygame/tree/main/plugins)
> (published through [`ohmygame-plugins`](https://github.com/WhiteTowerAI/ohmygame-plugins)),
> so they aren't duplicated here.

## Publish from your repository

### Option 1: From OhMyGame or the CLI (recommended)

1. Author a Skill in **Skills › Mine › Make with AI** (`omg new --kind skill`)
   or save one from a chat (`/Save as Skill`), then validate it with
   `omg skill check <folder>`.
2. Choose **Publish to Discover** on the Skills page, or sign in with
   `omg github login` and run `omg skill publish <name>` (add `--folder skills`
   inside a Skill Studio; previews first, pass `--yes` to publish).

A single Skill publishes to `<you>/<name>` with its files at the root. Multiple
Skills publish to a repository you name as a collection (`skills/<name>/`) under
a generated `README.md`. The release tag is a content hash, so re-publishing
unchanged files is a no-op.

### Option 2: Manually on GitHub

1. Lay out your repository:
   - **Single Skill**: `SKILL.md` at the repository root (named by its
     frontmatter).
   - **Collection (2+ Skills)**: each subfolder holding a `SKILL.md` (searched
     up to 6 levels deep, not inside another Skill) is a Skill named by its
     folder. Add a root `README.md` (`# Title` and first paragraph), optional
     localized `README.<locale>.md`, and an optional `cover.*`.
2. Add the topic `ohmygame-skill` to your public, non-fork repository.
3. Publish a non-draft, non-prerelease GitHub Release (any tag). To update,
   publish a new Release; Skills whose files didn't change keep their version.

### Validation rules

| Check | Requirement |
| --- | --- |
| **Frontmatter** | `SKILL.md` with `name` (lowercase hyphenated, ≤ 64 chars, matching folder name) and `description` (≤ 1,024 chars). Community repos declare categories via `metadata.ohmygame-categories` (space-separated IDs from [`categories.json`](categories.json)). |
| **Size & media** | ≤ 20 MB and ≤ 5,000 files per Skill; `cover.*` (`.webp`/`.png`/`.jpg`/`.jpeg`/`.gif`/`.avif`/`.svg`, matching its file header) ≤ 5 MB. Hover previews (`preview/` GIF/video) pick the first file ≤ 4 MB, and mirrored top-level `README*.md` pages skip files > 256 KB. |
| **Paths & links** | Cross-OS safe filenames (no `\ / : * ? " < > \|`), no symlinks, no nested `SKILL.md`. README images must stay inside the Skill folder (never web URLs). Relative links to sibling Skills (`../other/…`) install those siblings together. Hidden files and `node_modules` are ignored in community repos (refused in this repository). |
| **Identity** | Listed as `<you>/<name>` (`ohmygame` is reserved for this repository). If two repositories owned by one account publish the same Skill name, the repository released first holds it. Failing Skills are omitted with reasons in the index's `rejected` list; [`blocked.json`](blocked.json) can delist a repository, Skill, or version with a reason. |

## Contribute an official Skill

Open a pull request to add an official `ohmygame/*` Skill to Discover:

1. Put the Skill in `skills/<name>/`, or in `collections/<collection>/<name>/`
   when it belongs to a set whose Skills link to each other.
2. Include alongside `SKILL.md`:
   - `README.md` (and optional `README.<locale>.md`, e.g. `README.zh-CN.md`):
     what it does, what it needs, and a prompt to try it.
   - `cover.webp` (or `.png`, `.jpg`, `.gif`, `.avif`, `.svg`, about 3:2).
     Without one, the first local image in `README.md` becomes the cover.
   - `preview/` (optional): extra images, short audio/video, or `.glb` models.
     The first GIF or video ≤ 4 MB plays on hover in Discover.
3. Register its categories in [`categories.json`](categories.json) (and add
   upstream attribution to [`NOTICE`](NOTICE) and [`upstream.json`](upstream.json)
   when adapting an open-source Skill).
4. Run the local checks under [Development](#development) before opening your PR.

A collection lives at `collections/<id>/` with a `README.md` starting with
`# Title` and a `cover.*` beside its Skill folders. To show localized UI titles
and short summaries while keeping `name` and `description` canonical for agents,
add optional keys under `metadata:` in `SKILL.md`:

```yaml
metadata:
  ohmygame-title: Pixel Art Style
  ohmygame-title-zh-CN: 像素美术风格
  ohmygame-description-zh-CN: 锁定纯正精灵图像素美学与最近邻采样。
```

## How the v2 index works

[`index.yml`](.github/workflows/index.yml) runs on every push to `main`, on a
recurring schedule (triggered via `workflow_dispatch`, with a daily cron
fallback), and on demand. It packs each Skill into a deterministic ZIP (its
version is derived from its file contents), signs each valid release with
Ed25519 over `ohmygame-skill-release:2\n<id>\n<version>\n<sha256>`, and uploads
changed snapshots to R2:

| Path on the mirror | Purpose |
| --- | --- |
| `skills/v2/index.json` | Pointer to the current index v2 (`max-age=60`) |
| `skills/v2/index.<sha256>.json` | Content-addressed index v2: categories, publishers, collections, Skills, and `rejected` reasons |
| `skills/v2/assets/<sha256>.<ext>` | Covers, hover previews, and published `README*.md` pages |
| `skills/packages/<publisher>/<name>/<version>-<sha256>.zip` | Signed Skill archives for v2 |
| `skills/v1/…`, `skills/packages/<name>/…` | Legacy index v1 for older apps (kept until beta.7 and 2027-03-01) |

[`gc.yml`](.github/workflows/gc.yml) runs weekly R2 retention cleanup (14-day
grace period and latest 3 versions per active Skill for archives/assets; 30-day
retention with at least the newest 20 index snapshots), and
[`upstream-check.yml`](.github/workflows/upstream-check.yml) checks
[`upstream.json`](upstream.json) daily for upstream Skill releases and branch
commits.

## Development

Requires Node.js 22.12+.

```sh
npm ci
npm run typecheck
npm run check     # validates every Skill, collection, cover, link, and category
npm test
```

<details>
<summary><b>Local index build &amp; maintenance scripts</b></summary>

```sh
# Build index v1 locally into out/ and archives/ (`--unsigned` allows running without signing keys):
npm run build -- --unsigned

# Add v2 for this repository only:
npm run build -- --unsigned --v2-out out-v2 --official-only

# Include community repositories (optional GITHUB_TOKEN raises rate limits; pass --only owner/repo for one):
npm run build -- --unsigned --v2-out out-v2 --cache cache.json --keep keep

# Check upstream tracked Skills without touching GitHub Issues:
npm run check:upstream

# Preview R2 garbage collection (requires AWS CLI + R2 credentials/variables):
npm run gc -- --dry-run
```

</details>

<details>
<summary><b>Actions configuration (maintainers)</b></summary>

Without the signing settings, `index.yml` builds unsigned; without all R2
settings, it keeps the index as a workflow artifact without uploading. A signing
key whose public half the app doesn't trust under that ID fails the build.

| Name | Kind | Value |
| --- | --- | --- |
| `MARKET_RELEASE_KEY` | secret | Ed25519 private key (PKCS#8 PEM) |
| `MARKET_RELEASE_KEY_ID` | variable | `ohmygame-skills-1` |
| `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` | secrets | R2 token with bucket write permissions |
| `R2_ACCOUNT_ID`, `R2_BUCKET` | variables | Account ID and bucket served at `skills.ohmygame.ai` (`ohmygame-skills`) |
| `R2_SKILL_INDEX_PREFIX` | variable | `skills` |
| `SKILL_MIRROR_URL` | variable (optional) | Public mirror base URL (`https://skills.ohmygame.ai/skills` by default) |

</details>

## Community

[Discord](https://discord.gg/TkrgvGQ2Zc) ·
[Issues](https://github.com/WhiteTowerAI/ohmygame-skills/issues) ·
[OhMyGame](https://github.com/WhiteTowerAI/ohmygame)

## License

[Apache-2.0](LICENSE). Third-party Skill attributions and upstream licenses are
documented in [NOTICE](NOTICE).
