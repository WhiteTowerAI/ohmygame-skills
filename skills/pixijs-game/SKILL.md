---
name: pixijs-game
description: "Build fast PixiJS v8 2D web games without v7/v8 API crashes: async Application.init(), Assets bundle preloading, leak-free scene destruction, fixed-delta ticker, and __OHMYGAME_PLAYTEST__ integration (assets/pixi-v8-starter.js). Use when building or fixing a PixiJS game."
metadata:
  ohmygame-title: "PixiJS v8 Game"
  ohmygame-title-zh-CN: "PixiJS v8 2D 开发"
  ohmygame-description: "Build fast PixiJS v8 games with async Application.init(), Assets bundles, leak-free teardown, and playtest hooks."
  ohmygame-description-zh-CN: "避开 v7/v8 API 坑，使用异步初始化、资源包预加载与无泄漏场景销毁构建高性能 PixiJS v8 游戏。"
---

# PixiJS v8 Game Architecture

LLMs frequently crash PixiJS v8 games by emitting removed PixiJS v7 synchronous constructors and old interaction callbacks. Target **PixiJS v8 (`^8.6+`)** cleanly using [`assets/pixi-v8-starter.js`](assets/pixi-v8-starter.js) (keep existing v7 projects on v7 unless migration is requested).

## Mandatory PixiJS v8 Breaking-Change Rules (Never Emit v7 Patterns)

| Broken v7 Pattern (NEVER WRITE) | Required PixiJS v8 Pattern |
| --- | --- |
| `const app = new Application({ width: 800, height: 600 }); document.body.appendChild(app.view);` | `const app = new Application(); await app.init({ resizeTo: window, antialias: false }); document.body.appendChild(app.canvas);` |
| `PIXI.Loader.shared.add(...)` or `Sprite.from('url.png')` before load | `Assets.addBundle('core', { hero: 'assets/hero.png' }); await Assets.loadBundle('core'); Sprite.from('hero');` |
| `app.ticker.add((delta) => x += speed * delta)` | `app.ticker.add((ticker) => x += speed * (ticker.deltaMS / 1000))` |
| `graphics.beginFill(0xff0000); graphics.drawRect(0,0,40,40); graphics.endFill();` | `graphics.rect(0, 0, 40, 40).fill(0xff0000);` |
| `sprite.interactive = true;` | `sprite.eventMode = 'static'; sprite.cursor = 'pointer';` |
| `PIXI.settings.SCALE_MODE = PIXI.SCALE_MODES.NEAREST` | `TextureSource.defaultOptions.scaleMode = 'nearest';` |

## Scene Lifecycle & Zero-Leak Restarts

1. **Destroy Old Scene Containers Explicitly**: On scene transition or "Play Again", call `oldContainer.destroy({ children: true, texture: false })` and clear entity arrays — never orphan `Graphics` objects inside a long-running WebGL context.
2. **Pre-Allocate Hot-Loop Temps**: Never call `new Graphics()` or `graphics.clear().rect(...)` on 200 bullets every frame; pool `Sprite` instances sharing a single pre-baked `Texture`.
3. **OhMyGame Playtest & SDK**: Keep `window.__OHMYGAME_PLAYTEST__` returning `{ scene, score, fps, entityCount }` and wire online saves/rooms exclusively through `@ohmygame/game-sdk` (`omg sdk setup` / `omg multiplayer setup`).
