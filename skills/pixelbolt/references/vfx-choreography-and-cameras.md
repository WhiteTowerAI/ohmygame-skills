# Six-Phase Pixel VFX Choreography & Three-Camera Readability

Synthesized from `888wing/pixel-vfx-codex` (MIT) and `selimagirel/OpenFX` (MIT) for authoring combat spells, melee slashes, mass AoEs, and anime-scale ultimates in 2D pixel games.

## 1. The Six-Phase Ultimate & Spell Arc

Never draw an effect as a linear fade-in / fade-out circle. Structure every combat effect across six distinct frame beats with asymmetric timing:

1. **Anticipation / Telegraph (`2–5` frames, held spacing)**: Ground rune, hairline charge ring, or weapon glint showing exact hitbox bounds before damage is active.
2. **Gather / Compression (`2–4` frames)**: Energy pulls inward toward the caster's socket or focal point; surrounding value darkens slightly to reserve contrast headroom.
3. **Release / Travel (`1–3` frames)**: Directional smear or projectile launch aligned strictly to travel vector; leading edge is pure white-hot core (`1–2 px`), trailing edge steps down the hue-shifted ramp.
4. **Impact / Hitstop (`1–2` frames)**: Peak silhouette expansion, optional two-tone high-contrast flash (capped at `<= 3` flashes/sec), and radial contact sparks anchored to the floor plane.
5. **Sustain / Boil (`3–8` frames)**: Secondary turbulence — detached flame licks, rising smoke puffs, electric crackle forks, or shattering crystal chips.
6. **Aftermath / Settle (`4–10` frames)**: Cooling embers, drifting charcoal wisps, expanding puddle rings, or scorched/frosted ground decals fading via ordered Bayer dither rather than smooth alpha blur.

## 2. Three-Camera Projection Discipline (`2D Side` vs `2.5D Top-Down` vs `Isometric`)

- **2D Side-Scroller**: Ground impacts flatten horizontally (`height = 0.15..0.25 * width`) with upward-rising plumes and horizontal knockback dust cones.
- **2.5D Top-Down (`3/4` RPG)**: Ground rings, shockwaves, and AoE telegraphs project as **`2:1` or `3:2` foreshortened ellipses**, never perfect `1:1` circles (a perfect circle on a `3/4` floor reads as a vertical wheel standing on edge).
- **Weapon & HUD Socket Anchors (`OpenFX` Convention)**: Export weapon swings and attached buffs with explicit JSON pivot/socket coordinates (`grip`, `muzzle` / `tip`, `ground_contact`) so gameplay hitboxes and particle emitters stay locked pixel-for-pixel across every animation frame.
