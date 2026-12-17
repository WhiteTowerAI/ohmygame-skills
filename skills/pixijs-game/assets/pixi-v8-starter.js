/**
 * Production PixiJS v8 Bootstrap, Manifest Asset Loader & Leak-Free Scene Switcher.
 * Compatible with pixi.js ^8.6.0.
 */
import { Application, Assets, Container, TextureSource } from "pixi.js";

export async function createPixiV8Game({
  mount = document.body,
  background = 0x14161f,
  pixelArt = false,
  bundles = {},
} = {}) {
  if (pixelArt) {
    TextureSource.defaultOptions.scaleMode = "nearest";
  }

  const app = new Application();
  await app.init({
    background,
    resizeTo: mount === document.body ? window : mount,
    antialias: !pixelArt,
    autoDensity: true,
    resolution: Math.min(window.devicePixelRatio || 1, 2),
    roundPixels: pixelArt,
  });

  if (pixelArt) {
    app.canvas.style.imageRendering = "pixelated";
  }
  mount.appendChild(app.canvas);

  for (const [bundleName, assetsMap] of Object.entries(bundles)) {
    Assets.addBundle(bundleName, assetsMap);
  }
  const bundleNames = Object.keys(bundles);
  if (bundleNames.length > 0) {
    await Assets.loadBundle(bundleNames);
  }

  let activeScene = null;
  let activeName = "boot";
  let currentUpdate = null;
  let getPlaytestSnapshot = () => ({});

  app.ticker.add((ticker) => {
    const dt = Math.min(0.05, ticker.deltaMS / 1000);
    currentUpdate?.(dt, ticker);
  });

  /**
   * Switch to a new scene cleanly, destroying previous DisplayObjects to prevent GPU memory leaks.
   * @param {string} name
   * @param {(ctx: { app: Application, root: Container, switchScene: Function }) => { update?: (dt: number) => void, snapshot?: () => Object, dispose?: () => void }} factory
   */
  function switchScene(name, factory) {
    if (activeScene) {
      activeScene.hooks?.dispose?.();
      app.stage.removeChild(activeScene.root);
      activeScene.root.destroy({ children: true, texture: false, textureSource: false });
      activeScene = null;
    }
    activeName = name;
    const root = new Container();
    app.stage.addChild(root);
    const hooks = factory({ app, root, switchScene }) || {};
    currentUpdate = hooks.update ?? null;
    getPlaytestSnapshot = hooks.snapshot ?? (() => ({}));
    activeScene = { root, hooks };
  }

  window.__OHMYGAME_PLAYTEST__ = () => ({
    engine: "pixi-v8",
    scene: activeName,
    fps: Math.round(app.ticker.FPS),
    ...getPlaytestSnapshot(),
  });

  return { app, switchScene };
}
