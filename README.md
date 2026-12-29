# OhMyGame Skills

Skills for making games with [OhMyGame](https://github.com/WhiteTowerAI/ohmygame):
how to build a browser game with Phaser or Three.js, tune its feel, playtest it,
and more. Each one is a standard [Agent Skills](https://agentskills.io) folder,
so it works in OhMyGame, Claude Code, Codex and other agents alike.

The app's **Skills** page lists the Skills here on its **Discover** tab and
installs one, or a whole collection, for every project or for one project.
A Skill merged here shows there within half an hour. Any Skill on GitHub can
also be added from its folder with **Add** on the Skills page.

## What's here

| | |
| --- | --- |
| [Web Game Studio](collections/web-game-studio) | Ten Skills for browser games, from idea to playtest |
| [Game Studio](collections/game-studio) | Three Skills for games in any engine |
| [Realtime World & VFX Studio](collections/realtime-world-vfx) | Ten Skills for dynamic 2D/3D game weather, water optics, landscapes, WebGL2 shaders, procedural PBR materials and elemental combat VFX |
| [Agent Sprite & Map Forge](collections/agent-sprite-forge) | Five Skills ([`0x0funky/agent-sprite-forge`](https://github.com/0x0funky/agent-sprite-forge) `v1.1.2` by [@0x0funky](https://x.com/0x0funky), MIT) for 2D characters, image-painted moves, 8-dir walkers, 32-angle breakable props, image-to-video sprite loops, and walkable layered pixel maps or HD-2D stages wired natively to `omg gen` |
| [Aseprite AI Artist](skills/aseprite-ai-artist) | Refine, shade, re-palette, rig, animate and critique existing or new pixel-art assets in live or headless Aseprite with 62 craft rulebooks |
| [Pixel Art Style](skills/pixel-art-style) | Lock authentic sprite-sheet pixel-art palettes, snap grids with quantize_pixel_art.py, and enforce Nearest filtering and 9-slice HUDs |
| [Pixelcore](skills/pixelcore) | Procedurally lit, layered pixel-art games, scenes and seamless loops on a zero-dependency WebGL2 2D deferred lighting engine (`v0.3.0`) |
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
| [Pixelbolt](skills/pixelbolt) | Simulate and bake deterministic 2D pixel-art VFX (fire, explosions, water splashes, smoke, lightning, crystals, 6-phase ultimates) and sprites from JSON recipes via zero-dependency Node CLI (`v0.26.0`) |
| [Proper Pixel Art](skills/proper-pixel-art) | Restore noisy or blurry AI pseudo-pixel outputs to crisp 1x pixel grids with majority-vote cell snapping, or lock exact `N×N` target dimensions via checkerboard reference canvases |
| [Image & Video to Pixel Art](skills/image-to-pixel) | Convert photos, 3D renders, animated GIFs and video frame folders into retro pixel art with 16 dithering algorithms (Bayer, Floyd-Steinberg, Atkinson, Blue Noise) and 24 classic/Lospec palettes |
| [Pixel Art Code Studio](skills/pixel-art-studio) | Author deterministic pixel-art sprites, 4-direction LPC character sheets, tilesets and frame animations directly via Python/Pillow scripts without Aseprite or diffusion models |
| [Codixel](skills/codixel) | Reference-driven pixelate-to-rig-to-animate toolkit (`core/pixel.js`) for turning concept images into articulated pixel parts, layered VFX and looping frame strips |
| [Afterbloom Paper Diorama](skills/afterbloom-paper-diorama) | 2:1 isometric 96-colour paper-diorama pixel worlds built with Aseprite Lua and a Godot 4 renderer featuring swaying foliage, water reflections, cast shadows, vehicles, residents and 2D terrain (`v1.1.0`) |

The Aseprite, Blender, Tiled, WeChat Mini Game and Douyin Mini Game Skills come
with their plugins in [ohmygame-plugins](https://github.com/WhiteTowerAI/ohmygame-plugins),
where they go with the plugins' tools, so they aren't listed here as well.

## Add a Skill

Open a pull request. Merging it is the review, and Skills merged here are
OhMyGame's own on Discover. To publish from your own repository instead, see
[Publish from your repository](#publish-from-your-repository).

1. Put the Skill in `skills/<name>/`, or in `collections/<collection>/<name>/`
   when it belongs to a set whose Skills link to each other.
2. Give it, besides `SKILL.md`:
   - `README.md`: its page, for people. What it does, what it needs, and a
     line to try it with.
   - `cover.webp` (or `.png`, `.jpg`, `.gif`, `.avif`, `.svg`): its picture
     on the Skills page, about 3:2. Without one, the first picture the README
     shows from the Skill's folder is its cover.
   - `preview/`, optionally: more pictures, a short video or sound, or a
     `.glb` model, which the README can show. The first GIF or video here of
     at most 4 MB plays on the Discover page when its card is hovered.
3. Add its categories to [`categories.json`](categories.json).
4. Run `npm ci`, then `npm run check` and `npm test`.

The checks ask for:

- `SKILL.md` frontmatter with `name`, the folder's name in lower-case words
  joined by hyphens, and a `description` of at most 1024 characters;
- at most 20 MB and 5,000 files per Skill;
- only pictures, video, sound and `.glb` models the Skill page can show in
  `preview/` and in the README's pictures;
- local links that exist and stay in the Skill's folder, or, in a collection,
  go to a file in another of its Skills; pictures the README shows come from
  the Skill's own folder, never the web;
- covers that are the format their name says;
- file names every system opens (no `: * ? " < > |`), no hidden files, no
  symbolic links, no `node_modules` or `__MACOSX`, and no `SKILL.md` deeper in
  the folder, which would install as a Skill of its own;
- categories for every Skill.

A Skill for only some kinds of project names them in its frontmatter, separated
by spaces:

```yaml
metadata:
  ohmygame-project-types: web-game
```

It takes `general`, `web-game`, `asset-canvas` and `godot-game`. Most Skills
leave it out: they suit any project they're installed in.

A collection is `collections/<id>/` with a `README.md` that starts with a
`# Title` and a `cover.*`, beside its Skills' folders. Add optional localized
collection pages as `README.<locale>.md` (for example `README.zh-CN.md`), and
optional localized Skill titles and short UI summaries in `SKILL.md` frontmatter
(keeping `name` and `description` canonical for agents):

```yaml
metadata:
  ohmygame-title: Pixel Art Style
  ohmygame-title-zh-CN: 像素美术风格
  ohmygame-description-zh-CN: 锁定纯正精灵图像素美学与最近邻采样。
  ohmygame-repository: owner/repo
```

`ohmygame-repository` is optional: set it on a curated upstream Skill (or on
every Skill in a curated upstream collection) so the Discover page's **Source**
link points to the upstream GitHub repository (`owner/repo`).

## Publish from your repository

Any public GitHub repository can publish Skills, without a pull request here:

1. Give the repository the topic `ohmygame-skill`.
2. Publish a release. Any tag works; drafts and pre-releases don't count.

Within half an hour, the index reads the newest release and lists its Skills
under your GitHub name: `<you>/<name>`. Another publisher's Skill of the same
name is listed too; when both would go in one place, the app asks whether to
replace the one there or install yours as `<name>-<you>`. To update, publish a
new release. Skills whose files didn't change keep their version.

OhMyGame shows these Skills on Discover from the release that reads index v2
([WhiteTowerAI/ohmygame#1397](https://github.com/WhiteTowerAI/ohmygame/issues/1397)).
That release also publishes from inside the app: **Publish to Discover** on a
Skill's page signs in with GitHub and does both steps for you. One Skill goes
to `<you>/<name>` with its files at the top. Several go to a repository you
name as a collection, each in `skills/<name>/`, under a README the app writes.
The release tag is a hash of the files, so publishing unchanged does nothing.

**One Skill or several.** A repository with `SKILL.md` at its top is one
Skill, named by its frontmatter. Otherwise, each folder below the top that
holds a `SKILL.md` is a Skill named as its folder (searched six levels down,
not inside another Skill), and two or more are a collection: the top
`README.md`'s `# Title` and first paragraph, and a `cover.*` beside it if you
like. A Skill can link to files in the Skills next to it (`../other/…`),
which install beside it; nothing else in the repository is installed.

The checks are the ones above, except that hidden files and `node_modules`
are left out rather than refused. A Skill that fails them is left out, with
the Skills that link to it; the rest are listed. The index's `rejected` list
says why, by repository and tag. Name your categories in the frontmatter, from
[`categories.json`](categories.json), separated by spaces:

```yaml
metadata:
  ohmygame-categories: assets art-style
```

When two of your repositories publish a Skill of the same name, the one
released first lists it. `ohmygame` is OhMyGame's own publisher.
[`blocked.json`](blocked.json) takes a repository, or a Skill in it
(`publisher/name`), or one version of that, off the market, each with its
reason.

## The index

On every push to `main`, and every half hour, the
[Index workflow](.github/workflows/index.yml) packs each Skill into a ZIP,
signs it, and writes the indexes the app reads:

| Path on the mirror | |
| --- | --- |
| `skills/v2/index.json` | Names the current index v2; cached for a minute |
| `skills/v2/index.<sha256>.json` | Index v2: categories, publishers, collections and Skills, from here and from other repositories, by `publisher/name`, and the releases or Skills that aren't listed, with why |
| `skills/v2/assets/<sha256>.<ext>` | Covers and moving previews |
| `skills/packages/<publisher>/<name>/<version>-<sha256>.zip` | Each Skill's archive, for v2 |
| `skills/v1/…`, `skills/packages/<name>/…` | Index v1: this repository's Skills by name, as before, for apps that read it (until beta.7 and 2027-03-01) |

A Skill's version is a hash of its files, so it changes exactly when a file
does. Each Skill's entry is signed with the Skills market's own Ed25519 key over
`ohmygame-skill-release:2\n<id>\n<version>\n<sha256>` (v1:
`ohmygame-skill-release:1\n<name>\n<version>\n<sha256>`); the app checks the
signature, then the archive's digest, before it installs anything. A release
is read once: the workflow's cache keeps what was found in it, with its
archives and pictures.

`npm run build -- --unsigned` builds index v1 locally, to look at, in `out/`
and `archives/`. Add `--v2-out out-v2 --official-only` for v2 of this
repository alone, or `--v2-out out-v2 --cache cache.json --keep keep` (with
`GITHUB_TOKEN`, and `--only owner/repo` to read one) for the published ones too.

### Setting up publishing

Without the two signing settings, the workflow builds the index unsigned;
without all the R2 settings, it doesn't upload it. Either way it keeps the
index as a workflow artifact. A signing key whose public half the app doesn't
hold under that id fails the build, so nothing the app would reject is
published. Set them in the repository's Actions settings:

| Name | Kind | Value |
| --- | --- | --- |
| `MARKET_RELEASE_KEY` | secret | The Skills market's Ed25519 private key (PKCS#8 PEM) |
| `MARKET_RELEASE_KEY_ID` | variable | `ohmygame-skills-1` |
| `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` | secrets | An R2 token that can write the bucket |
| `R2_ACCOUNT_ID`, `R2_BUCKET` | variables | The account, and the bucket served at `skills.ohmygame.ai` (`ohmygame-skills`) |
| `R2_SKILL_INDEX_PREFIX` | variable | `skills` |
| `SKILL_MIRROR_URL` | variable, optional | Where that prefix is served; `https://skills.ohmygame.ai/skills` by default |

## License

[Apache-2.0](LICENSE).
