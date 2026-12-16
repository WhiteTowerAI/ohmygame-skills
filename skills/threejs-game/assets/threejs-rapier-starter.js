/**
 * Production Three.js Game Runtime Harness:
 * - ACESFilmic tone mapping + tight shadow frustum + depth fog
 * - HalfFloat EffectComposer + UnrealBloomPass for selective emissive VFX
 * - Fixed-timestep 60Hz simulation accumulator decoupled from monitor refresh rate
 * - Deterministic geometry/material/texture disposal & __OHMYGAME_PLAYTEST__ hook
 */
import * as THREE from "three";
import { EffectComposer } from "three/addons/postprocessing/EffectComposer.js";
import { RenderPass } from "three/addons/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/addons/postprocessing/UnrealBloomPass.js";
import { OutputPass } from "three/addons/postprocessing/OutputPass.js";

export function createThreeGameStage({
  mount = document.body,
  skyColor = 0x162032,
  groundBounceColor = 0x2b211b,
  fogDensity = 0.014,
  bloom = { strength: 0.35, radius: 0.4, threshold: 0.85 },
  shadowSpan = 28,
} = {}) {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(skyColor);
  if (fogDensity > 0) {
    scene.fog = new THREE.FogExp2(skyColor, fogDensity);
  }

  const camera = new THREE.PerspectiveCamera(55, window.innerWidth / window.innerHeight, 0.1, 300);
  camera.position.set(0, 12, 18);
  camera.lookAt(0, 0, 0);

  const renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: "high-performance" });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.08;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  mount.appendChild(renderer.domElement);

  // Authored 3-point game lighting: sky/ground hemisphere fill + crisp shadow key + cool rim
  const hemi = new THREE.HemisphereLight(0xdbeafe, groundBounceColor, 0.75);
  scene.add(hemi);

  const keyLight = new THREE.DirectionalLight(0xfff3d6, 2.2);
  keyLight.position.set(18, 32, 16);
  keyLight.castShadow = true;
  keyLight.shadow.mapSize.set(2048, 2048);
  keyLight.shadow.camera.near = 1;
  keyLight.shadow.camera.far = 110;
  keyLight.shadow.camera.left = -shadowSpan;
  keyLight.shadow.camera.right = shadowSpan;
  keyLight.shadow.camera.top = shadowSpan;
  keyLight.shadow.camera.bottom = -shadowSpan;
  keyLight.shadow.bias = -0.0005;
  scene.add(keyLight);

  const rimLight = new THREE.DirectionalLight(0x60a5fa, 0.65);
  rimLight.position.set(-16, 12, -20);
  scene.add(rimLight);

  // HalfFloat selective HDR Bloom pipeline
  const rt = new THREE.WebGLRenderTarget(window.innerWidth, window.innerHeight, {
    type: THREE.HalfFloatType,
    samples: 4,
  });
  const composer = new EffectComposer(renderer, rt);
  composer.addPass(new RenderPass(scene, camera));
  const bloomPass = new UnrealBloomPass(
    new THREE.Vector2(window.innerWidth, window.innerHeight),
    bloom.strength,
    bloom.radius,
    bloom.threshold
  );
  composer.addPass(bloomPass);
  composer.addPass(new OutputPass());

  const onResize = () => {
    const w = window.innerWidth;
    const h = window.innerHeight;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h);
    composer.setSize(w, h);
  };
  window.addEventListener("resize", onResize);

  const FIXED_DT = 1 / 60;
  let accumulator = 0;
  let lastMs = performance.now();
  let snapshotFn = () => ({});

  function startLoop({ fixedUpdate, frameUpdate, snapshot } = {}) {
    if (snapshot) snapshotFn = snapshot;
    lastMs = performance.now();
    renderer.setAnimationLoop((nowMs) => {
      const frameDt = Math.min(0.1, Math.max(0, (nowMs - lastMs) / 1000));
      lastMs = nowMs;
      accumulator += frameDt;
      while (accumulator >= FIXED_DT) {
        fixedUpdate?.(FIXED_DT);
        accumulator -= FIXED_DT;
      }
      const alpha = accumulator / FIXED_DT;
      frameUpdate?.(frameDt, alpha);
      composer.render();
    });
  }

  function disposeHierarchy(root) {
    root.traverse((obj) => {
      obj.geometry?.dispose?.();
      const mats = Array.isArray(obj.material) ? obj.material : obj.material ? [obj.material] : [];
      for (const m of mats) {
        for (const val of Object.values(m)) {
          if (val && typeof val.dispose === "function" && val.isTexture) val.dispose();
        }
        m.dispose?.();
      }
    });
  }

  window.__OHMYGAME_PLAYTEST__ = () => ({
    engine: "threejs",
    drawCalls: renderer.info.render.calls,
    triangles: renderer.info.render.triangles,
    geometries: renderer.info.memory.geometries,
    ...snapshotFn(),
  });

  return { scene, camera, renderer, composer, keyLight, bloomPass, startLoop, disposeHierarchy };
}
