---
name: camera-and-controls
description: "Provide cross-device controls and smooth cameras out of the box (assets/camera-controls.js): unified Keyboard + Gamepad + auto-mounted Mobile Touch Virtual Joystick & action buttons with safe-area padding, plus 2D deadzone/look-ahead follow camera."
metadata:
  ohmygame-title: "Camera and Controls"
  ohmygame-title-zh-CN: "镜头与多端操控"
  ohmygame-description: "Unified keyboard, gamepad, and mobile virtual thumbstick input paired with a smooth look-ahead camera."
  ohmygame-description-zh-CN: "开箱即用的键鼠、手柄与移动端虚拟摇杆统一输入方案，搭配 2D 死区与前瞻跟随镜头。"
---

# Unified Dual-Platform Controls & Smooth Camera Systems

Web games shared on OhMyGame (`*.play.ohmygame.ai`), WeChat/Douyin, or TapTap H5 are opened on **phones and tablets as often as desktop keyboards**. A game with keyboard-only `keydown` listeners is unplayable on mobile.

## Workflow

1. **Always Bind Actions, Never Raw Keycodes in Gameplay Logic**
   - Import `UnifiedInputController` from [`assets/camera-controls.js`](assets/camera-controls.js).
   - Gameplay reads normalized movement vector `input.axis` (`{ x, y }`, length clamped `<= 1`) and semantic actions (`input.justPressed('jump')`, `input.isDown('attack')`).
   - On touch devices (`pointerType === 'touch'` or `'ontouchstart' in window`), `UnifiedInputController` automatically mounts a **responsive floating left-thumb virtual joystick + right-thumb tactile action buttons** inset by `env(safe-area-inset-*)` so mobile players can play immediately with zero extra code.

2. **Use Frame-Rate Independent Deadzone + Look-Ahead Camera**
   - Rigidly locking `camera.x = player.x` causes micro-jitter nausea and hides incoming threats in the movement direction.
   - Use `Camera2DFollow` from [`assets/camera-controls.js`](assets/camera-controls.js):
     - **Deadzone box**: Small turns inside the center `80×50px` deadzone do not jerk the screen.
     - **Velocity Look-Ahead**: Shifts focus `60–110px` ahead of the player's facing/velocity vector so hazards appear earlier.
     - **Exponential Decay Smoothing**: Uses `1 - Math.exp(-sharpness * dt)` (never `lerp(a, b, 0.1)` without `dt`, which halves camera speed at 60Hz vs 120Hz!) and clamps strictly to level boundaries.

3. **Verify Both Desktop & Mobile Viewports**
   - Test keyboard controls via `omg play --step "hold ArrowRight 600"` and inspect a mobile portrait/landscape viewport (`390x844` or `844x390`) to confirm touch controls never block critical HUD counters.
