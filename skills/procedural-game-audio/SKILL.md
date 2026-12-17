---
name: procedural-game-audio
description: "Ship crisp game sound with zero external audio files or full mixing: drop-in WebAudio procedural arcade SFX synthesizer, 4-bus mixer (Master/BGM/SFX/Voice) with voice ducking, pitch variation, and iOS/Safari first-touch audio unlock (assets/procedural-audio.js)."
metadata:
  ohmygame-title: "Procedural Game Audio"
  ohmygame-title-zh-CN: "程序化游戏音效"
  ohmygame-description: "Zero-asset WebAudio procedural arcade SFX synth, 4-bus voice-ducking mixer, and iOS Safari audio unlock."
  ohmygame-description-zh-CN: "无需音频素材的 WebAudio 程序化街机音效合成器，内置四总线闪避混音与 iOS Safari 首次触控解锁。"
---

# Procedural Game Audio & Ducking Mixer System

Never ship a silent web game — and never blast unmixed BGM over voice dialogue or lock up silently on iOS Safari. Drop [`assets/procedural-audio.js`](assets/procedural-audio.js) into any Web, PixiJS, Phaser, or Three.js game.

## Core Capabilities

1. **Automatic Mobile/iOS AudioContext Unlock + Tab Visibility Resume**
   - Mobile Safari, WeChat, and Douyin browsers suspend `AudioContext` until the first `pointerdown` / `touchend` / `keydown`, and re-suspend when backgrounding the app. `GameAudioSystem.installUnlockListeners()` unlocks and resumes audio seamlessly.

2. **4-Bus Mixing & Automatic Voice Ducking (`master`, `bgm`, `sfx`, `voice`)**
   - Separate gain nodes with persisted mute/volume support.
   - Playing a voice clip or ultimate ability callout via `audio.playVoiceBuffer(...)` automatically **ducks `bgm` gain down to `30%`** and smoothly restores it `250ms` after the voice finishes so dialogue is always crystal clear.

3. **Zero-Asset Procedural SFX Synthesizer (`audio.playSynth(preset)`)**
   - Gives greybox prototypes, arcade games, and fallback builds crisp instant sound (`jump`, `shoot`, `hit`, `explosion`, `coin`, `powerup`, `uiClick`, `victory`, `gameover`) with **automatic `±7%` random pitch variation** and per-sound polyphony throttling (`minIntervalMs: 35`) so rapid machine-gun fire or coin pickups never clip or cause ear fatigue.
   - Pair seamlessly with generated BGM/voice files from `omg gen audio` once production assets are ready.
