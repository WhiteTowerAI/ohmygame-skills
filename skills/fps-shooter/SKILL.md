---
name: fps-shooter
description: "Design responsive first-person and 3D third-person shooter combat (Doom / Counter-Strike / arena shooter style) in Three.js or any engine: remainder-preserving fire-rate timers, dt-free mouse look, tan(FOV/2) ADS zoom scaling, decaying recoil offset, disc spread sampling, raycast trigger filtering, and scripts/check_ttk_and_rof.mjs verification."
metadata:
  ohmygame-title: "FPS Shooter"
  ohmygame-title-zh-CN: "第一人称射击"
  ohmygame-description: "Build responsive 3D shooter combat with accurate fire-rate timers, mouse look, ADS zoom, and recoil curves."
  ohmygame-description-zh-CN: "打造高响应 3D 射击手感，涵盖跨帧率精准射速、无帧率漂移视角、开镜缩放与衰减后坐力。"
---

# First-Person & 3D Shooter Combat Mechanics

Adapted from `gamedev-skills/awesome-gamedev-agent-skills` (`skills/genres/fps-shooter`, Apache-2.0) for OhMyGame projects. Owns **gunplay feel and combat math**: frame-rate-invariant fire intervals, exact mouse/ADS aiming, learnable recoil offsets, hitscan/projectile ray rules, and PvE enemy telegraph fairness.

## When to Use

- First-person shooters (arena, tactical, boomer-shooter, wave survival) or 3D third-person shooters built with `threejs-game` or cross-platform engines.
- Fixing automatic weapons firing slower at `30 FPS` than `144 FPS`, mouse sensitivity changing with frame rate, zoomed scopes feeling uncontrollably fast, recoil recovery fighting player mouse pull-down, or shots blocked by invisible pickup trigger volumes.

## Core Workflow

1. **Frame-Rate-Invariant Mouse Look, FOV & ADS Scaling**
   - **Never multiply `mouseDelta` by `dt`!** Browser Pointer Lock `movementX / movementY` is already the exact pixel distance traveled since the last event; only analog gamepad sticks are angular *rates* (`rad/s * dt`).
   - **Aspect-Correct FOV**: Convert vertical and horizontal FOV via $h = 2 \arctan(\tan(v/2) \cdot \text{aspect})$ so ultrawide viewports don't crop vertical vision.
   - **ADS Zoom Sensitivity**: Scale zoomed mouse sensitivity by $\frac{\tan(\text{fov}_{\text{ads}} / 2)}{\tan(\text{fov}_{\text{hip}} / 2)}$ (same FOV axis) so screen-center crosshair tracking speed stays uniform between hip-fire and scope.

2. **Remainder-Preserving Fire Clock (`scripts/check_ttk_and_rof.mjs`)**
   - Setting `nextShotAt = now + interval` drops elapsed frame remainder every shot, causing a `600 RPM` (`0.10 s` interval) rifle to fire only `~450 RPM` at `30 FPS`!
   - Accumulate `cooldown -= dt`, and while `held && cooldown <= 0`, fire a round and add `cooldown += fireInterval` (clamping `cooldown = Math.max(cooldown, -fireInterval)` on initial press so idle waiting doesn't burst 10 rounds at once).

3. **Recoil Offset vs. View Angle, Disc Spread & Raycast Masks**
   - **Separate Recoil Offset**: Keep `recoilPitch / recoilYaw` as a decaying offset (`offset -> 0` over `0.25-0.45 s` after firing stops) added to `baseAimAngle`, and deduct manual downward mouse pull from `recoilPitch` so recovery never yanks the camera into the floor after a spray.
   - **Disc Spread (Never Square Box)**: Sample spread uniformly inside a circle (`r = maxSpread * sqrt(u1)`, `theta = 2 * PI * u2`), keeping shot 1 crisp (`~0` spread on tap) and growing spread per consecutive shot and movement state.
   - **Raycast Discipline**: Exclude the shooter's own capsule collider **and** non-solid trigger/pickup/zone layers so bullets fired 1 meter from a wall or across a health-pack trigger always register cleanly; pair hitscan tracers + muzzle flash + impact sparks + hit-marker ticks (`procedural-game-audio`).

4. **PvE Enemy Fairness & Online Hit Authority**
   - Give PvE shooter enemies a `0.25-0.45 s` acquisition telegraph, visible projectile tracers or muzzle windup, and deliberate inaccuracy on shot 1 when the player is sprinting laterally — instant hitscan aimbots feel broken.
   - For multiplayer shooters on OhMyGame (`omg multiplayer`), keep hit/damage authority on the server with bounded lag-compensated hitbox rewind rather than trusting raw client "I killed X" packets, and expose `window.__OHMYGAME_PLAYTEST__`.

## Automated TTK Table & Multi-FPS Fire-Rate Verifier (`scripts/check_ttk_and_rof.mjs`)

Verify weapon TTK bands (body vs. headshot) and confirm `30 / 60 / 144 FPS` full-auto round counts match within `±1` round over 10 seconds:

```bash
node <SKILL_DIR>/scripts/check_ttk_and_rof.mjs --self-test
node <SKILL_DIR>/scripts/check_ttk_and_rof.mjs ./data/weapons.json
```
