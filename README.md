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

The Aseprite, Blender, Tiled, WeChat Mini Game and Douyin Mini Game Skills come
with their plugins in [ohmygame-plugins](https://github.com/WhiteTowerAI/ohmygame-plugins),
where they go with the plugins' tools, so they aren't listed here as well.

## Add a Skill

Open a pull request. Merging it is the review, and Skills merged here are
OhMyGame's own on Discover. Publishing a Skill from your own repository,
without a pull request, is planned in
[WhiteTowerAI/ohmygame#1397](https://github.com/WhiteTowerAI/ohmygame/issues/1397).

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
`# Title` and a `cover.*`, beside its Skills' folders.

## The index

On every push to `main`, the [Index workflow](.github/workflows/index.yml)
packs each Skill into a ZIP, signs it, and writes the index the app reads:

| Path on the mirror | |
| --- | --- |
| `skills/v1/index.json` | Names the current index; cached for a minute |
| `skills/v1/index.<sha256>.json` | The index: categories, collections and Skills |
| `skills/v1/assets/<sha256>.<ext>` | Covers and moving previews |
| `skills/packages/<name>/<version>-<sha256>.zip` | Each Skill's archive |

A Skill's version is a hash of its files, so it changes exactly when a file
does. Each Skill's entry is signed with the Skills market's own Ed25519 key over
`ohmygame-skill-release:1\n<name>\n<version>\n<sha256>`; the app checks the
signature, then the archive's digest, before it installs anything.

`npm run build -- --unsigned` builds the index locally, to look at, in `out/`
and `archives/`.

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
