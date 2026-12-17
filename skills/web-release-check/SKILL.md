---
name: web-release-check
description: "Pre-launch verification gate for OhMyGame Cloud and H5/mini-game shipping (scripts/precheck_release.mjs): checks 100MB / 65,535-file pack.ts limits, dist/index.html build output, Linux case-sensitive asset 404s, WebKit performance traps, and iOS audio unlock."
metadata:
  ohmygame-title: "Web Release Check"
  ohmygame-title-zh-CN: "网页发布前自检"
  ohmygame-description: "Pre-launch gate checking OhMyGame Cloud share limits, build output, case-sensitive 404s, WebKit traps, and audio."
  ohmygame-description-zh-CN: "上线前一键核验 OhMyGame 分享体积与文件数上限、构建产物、Linux 大小写路径与 iOS 音频解锁。"
---

# Web Game Performance & Pre-Launch Release Gate

Games that work in `omg preview` on macOS frequently fail after `omg share` or store upload due to **Linux case-sensitive asset 404s**, **missing `dist/index.html` build output**, **Safari/iOS WebKit Canvas throttling**, or **silent muted WebAudio on mobile**. Run this gate before every public share or store submission.

## 1. Run Deterministic Pre-Launch Scanner (`scripts/precheck_release.mjs`)

If the project has a `package.json`, run `npm run build` (or `bun run build` / `pnpm build`) first, then execute:

```bash
node <SKILL_DIR>/scripts/precheck_release.mjs <project-root>
```

### What `precheck_release.mjs` Enforces
1. **OhMyGame Cloud Packaging Rules**:
   - Total deployable payload `<= 100 MB` (`MAX_SHARE_BYTES`) and `<= 65,535` files.
   - Projects with `package.json` MUST define `scripts.build` and emit a root `index.html` inside `dist/`, `build/`, or `out/`; static no-build projects must have a root `index.html`.
2. **Exact Case-Sensitive Relative Asset Resolution (Anti-CDN-404)**:
   - Scans HTML, JS, TS, CSS, and JSON files for relative asset paths (`.png`, `.webp`, `.jpg`, `.svg`, `.glb`, `.mp3`, `.ogg`, `.wav`, `.woff2`, `.tmj`, `.json`) and verifies every path segment matches **exact character casing** on disk (catching `Assets/Hero.png` vs `assets/hero.png`).
   - Flags hardcoded `http://localhost` or `127.0.0.1` URLs in built bundles.
3. **Mobile & Safari/WebKit Readiness**:
   - Verifies `<meta name="viewport">` in `index.html`.
   - Flags `ctx.filter` usage on Canvas 2D (falls back to slow CPU software rendering in WebKit) and warns when `AudioContext` appears without a `.resume()` gesture unlock handler.

## 2. Final WebKit Headless Smoke Check

Run `omg play --engine webkit --step shot` once on the built game to confirm zero console errors, zero failed network requests, and smooth rendering under WebKit before asking the user for `--yes` to publish.
