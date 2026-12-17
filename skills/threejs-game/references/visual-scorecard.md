# 3D Browser Game 10-Category Visual Scorecard & World-Taste Anti-Slop Gate

Inspect active-play screenshots (`omg play --step shot` at `1280x720` and mobile `390x844`, plus `?cam=hero`, `wide`, `ground`, `away`, `motion` via `assets/world-taste-hook.js`) and score 1–5 on each axis. Fix any category `< 3` or any anti-slop failure below before shipping:

1. **Figure-Ground Separation**: Player, collectible rewards, and lethal hazards read within 0.5s against the floor/background by value and saturation contrast.
2. **Sun Direction & Sky-Tinted Shadows**: Clear key sun direction; shadows carry sky color (blue-violet/cool slate outdoors, never dead pure `#000000` or flat grey), and ambient light is never cranked up to wash out form.
3. **Scale & Pivot Accuracy**: All meshes sit flush on `Y = 0` without half-buried feet, hovering wheels, or uniform grid-stamped tree/rock spacing.
4. **Material & Foliage Cohesion**: Shared roughness/metalness vocabulary (varied wet/dry/matte surfaces, never uniform plastic sheen) and at least 2–3 distinct greens across grass, shrubs, and trees rather than one neon green fill.
5. **Camera Framing & Foreground Depth**: Camera frames upcoming threats 1.5–2.5s ahead without clipping, includes near-camera foreground grounding on `ground`/`hero` views, and avoids overly distant top-down blur.
6. **Three-Effect Post Discipline**: Only tone mapping (`ACESFilmic`), selective light-source bloom (never blowing out white midtones), and aerial-perspective distance fog (far hills fade toward sky color, never sharp/oversaturated).
7. **Environmental Depth**: Sky/backdrop + distance fog + foreground/midground landmarks prevent an endless empty void feel.
8. **HUD Clarity & `?hud=0` Mode**: HUD respects safe margins, never occludes the player or reticle, and hides cleanly when `?hud=0` is passed for clean hero captures.
9. **Motion Smoothness & `0.25x` Slow-Motion Test**: Zero jitter or frame-rate speed drift (`renderer.info.render.calls < 150`), and all walk/run/vehicle cycles hold contact without foot-sliding when tested at `0.25x` speed (`references/motion.md`).
10. **First-Screen Legibility**: A new player sees what to do and what threatens them immediately upon starting.
