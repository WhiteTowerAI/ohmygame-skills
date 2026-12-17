/**
 * Zero-Dependency WebAudio 4-Bus Ducking Mixer + Procedural Arcade SFX Synthesizer
 * + iOS/Mobile First-Gesture Unlocker & Background-Resume Handler.
 */
export class GameAudioSystem {
  constructor() {
    this.ctx = null;
    this.buses = {};
    this.muted = false;
    this.#volumes = { master: 0.85, bgm: 0.55, sfx: 0.8, voice: 1.0 };
    this.#lastTriggerMs = new Map();
    this.#unlocked = false;
    if (typeof window !== "undefined") {
      this.installUnlockListeners();
    }
  }

  #volumes;
  #lastTriggerMs;
  #unlocked;

  #ensureContext() {
    if (this.ctx) return this.ctx;
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return null;
    const ctx = new AudioCtx();
    const master = ctx.createGain();
    const bgm = ctx.createGain();
    const sfx = ctx.createGain();
    const voice = ctx.createGain();

    master.gain.value = this.muted ? 0 : this.#volumes.master;
    bgm.gain.value = this.#volumes.bgm;
    sfx.gain.value = this.#volumes.sfx;
    voice.gain.value = this.#volumes.voice;

    bgm.connect(master);
    sfx.connect(master);
    voice.connect(master);
    master.connect(ctx.destination);

    this.ctx = ctx;
    this.buses = { master, bgm, sfx, voice };
    return ctx;
  }

  installUnlockListeners() {
    const unlock = () => {
      const ctx = this.#ensureContext();
      if (!ctx) return;
      if (ctx.state === "suspended") ctx.resume();
      if (!this.#unlocked && ctx.state === "running") {
        // Play 1-sample silent buffer for strict iOS WebKit unlock
        const buf = ctx.createBuffer(1, 1, 22050);
        const src = ctx.createBufferSource();
        src.buffer = buf;
        src.connect(ctx.destination);
        src.start(0);
        this.#unlocked = true;
      }
    };
    for (const evt of ["pointerdown", "touchend", "keydown"]) {
      window.addEventListener(evt, unlock, { passive: true });
    }
    document.addEventListener("visibilitychange", () => {
      if (!document.hidden && this.ctx?.state === "suspended") {
        this.ctx.resume();
      }
    });
  }

  setVolume(busName, value01) {
    const v = Math.max(0, Math.min(1, value01));
    this.#volumes[busName] = v;
    if (this.buses[busName] && this.ctx) {
      if (busName === "master" && this.muted) return;
      this.buses[busName].gain.setTargetAtTime(v, this.ctx.currentTime, 0.02);
    }
  }

  setMuted(muted) {
    this.muted = Boolean(muted);
    if (this.buses.master && this.ctx) {
      this.buses.master.gain.setTargetAtTime(this.muted ? 0 : this.#volumes.master, this.ctx.currentTime, 0.015);
    }
  }

  /** Duck BGM smoothly while a voice line or critical stinger plays */
  duckBgm(duckRatio = 0.28, durationSec = 1.5) {
    const ctx = this.#ensureContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const base = this.#volumes.bgm;
    this.buses.bgm.gain.cancelScheduledValues(now);
    this.buses.bgm.gain.setTargetAtTime(base * duckRatio, now, 0.04);
    this.buses.bgm.gain.setTargetAtTime(base, now + durationSec, 0.18);
  }

  /**
   * Play zero-asset synthesized SFX with pitch variation & polyphony cooldown.
   * Presets: 'jump' | 'shoot' | 'hit' | 'explosion' | 'coin' | 'powerup' | 'uiClick' | 'victory' | 'gameover'
   */
  playSynth(preset = "uiClick", { pitchJitter = 0.07, minIntervalMs = 35 } = {}) {
    const ctx = this.#ensureContext();
    if (!ctx || this.muted) return;
    if (ctx.state === "suspended") ctx.resume();

    const nowMs = performance.now();
    if (nowMs - (this.#lastTriggerMs.get(preset) ?? 0) < minIntervalMs) return;
    this.#lastTriggerMs.set(preset, nowMs);

    const now = ctx.currentTime;
    const detune = 1 + (Math.random() * 2 - 1) * pitchJitter;

    if (preset === "explosion" || preset === "hit") {
      const dur = preset === "explosion" ? 0.38 : 0.11;
      const bufferSize = Math.floor(ctx.sampleRate * dur);
      const buffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
      const data = buffer.getChannelData(0);
      for (let i = 0; i < bufferSize; i++) {
        data[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / bufferSize, preset === "explosion" ? 1.8 : 2.6);
      }
      const noise = ctx.createBufferSource();
      noise.buffer = buffer;
      const filter = ctx.createBiquadFilter();
      filter.type = "lowpass";
      filter.frequency.setValueAtTime((preset === "explosion" ? 620 : 1400) * detune, now);
      filter.frequency.exponentialRampToValueAtTime(90, now + dur);
      const gain = ctx.createGain();
      gain.gain.setValueAtTime(preset === "explosion" ? 0.55 : 0.38, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + dur);
      noise.connect(filter).connect(gain).connect(this.buses.sfx);
      noise.start(now);
      return;
    }

    const tone = (type, fStart, fEnd, startOffset, dur, peakGain = 0.25) => {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = type;
      osc.frequency.setValueAtTime(fStart * detune, now + startOffset);
      if (fEnd !== fStart) {
        osc.frequency.exponentialRampToValueAtTime(Math.max(20, fEnd * detune), now + startOffset + dur);
      }
      gain.gain.setValueAtTime(peakGain, now + startOffset);
      gain.gain.exponentialRampToValueAtTime(0.001, now + startOffset + dur);
      osc.connect(gain).connect(this.buses.sfx);
      osc.start(now + startOffset);
      osc.stop(now + startOffset + dur + 0.01);
    };

    switch (preset) {
      case "jump":
        tone("square", 190, 520, 0, 0.14, 0.2);
        break;
      case "shoot":
        tone("sawtooth", 760, 140, 0, 0.1, 0.2);
        break;
      case "coin":
        tone("triangle", 987.77, 987.77, 0, 0.07, 0.24);
        tone("triangle", 1318.5, 1318.5, 0.065, 0.16, 0.24);
        break;
      case "powerup":
        [330, 440, 554, 659, 880].forEach((f, idx) => tone("triangle", f, f * 1.05, idx * 0.055, 0.09, 0.2));
        break;
      case "victory":
        [523.25, 659.25, 783.99, 1046.5].forEach((f, idx) => tone("triangle", f, f, idx * 0.1, 0.22, 0.24));
        break;
      case "gameover":
        [392, 349.23, 311.13, 261.63].forEach((f, idx) => tone("sawtooth", f, f * 0.94, idx * 0.13, 0.22, 0.18));
        break;
      case "uiClick":
      default:
        tone("sine", 640, 420, 0, 0.045, 0.16);
        break;
    }
  }
}
