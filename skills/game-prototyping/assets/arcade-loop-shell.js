/**
 * Reusable Zero-Dependency Arcade Loop & Risk-Reward Score Shell (ES Module)
 * Guarantees clean state resets, combo decay economy, Escalation Director, and __OHMYGAME_PLAYTEST__ bridge.
 */
export class ArcadeLoopShell {
  /**
   * @param {Object} hooks
   * @param {(run: Object) => void} hooks.onResetRun - Reset entities/timers cleanly on every start/restart
   * @param {(dt: number, run: Object) => void} hooks.onUpdatePlay - Core gameplay fixed-step update (dt in seconds)
   * @param {(state: string, run: Object) => void} [hooks.onStateChange]
   */
  constructor(hooks) {
    this.hooks = hooks;
    this.state = "TITLE"; // TITLE | ROUND_INTRO | PLAYING | PAUSED | GAME_OVER
    this.bestScore = 0;
    this.introDuration = 0.65;
    this.stateTimer = 0;
    this.run = this.#freshRun(1);
    this.#installPlaytestBridge();
  }

  #freshRun(seed = 1) {
    return {
      seed: seed >>> 0,
      elapsed: 0,
      round: 1,
      difficulty: 1.0,
      score: 0,
      combo: 1,
      comboTimer: 0,
      comboWindow: 2.4,
      maxCombo: 1,
      lives: 3,
      causeOfDeath: "",
      inputsThisRun: 0,
    };
  }

  /** Deterministic Mulberry32 PRNG for reproducible runs and omg play testing */
  nextRandom() {
    let t = (this.run.seed += 0x6d2b79f5);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }

  startRun(seed = Date.now() & 0xffffffff) {
    this.run = this.#freshRun(seed);
    this.hooks.onResetRun?.(this.run);
    this.#transition("ROUND_INTRO");
  }

  recordPlayerAction() {
    this.run.inputsThisRun += 1;
  }

  /** Award points scaled by active risk/skill combo */
  addScore(basePoints, { advanceCombo = true, comboBonusWindow = 2.4 } = {}) {
    if (this.state !== "PLAYING") return 0;
    const gained = Math.round(basePoints * this.run.combo);
    this.run.score += gained;
    if (this.run.score > this.bestScore) this.bestScore = this.run.score;
    if (advanceCombo) {
      this.run.combo = Math.min(99, this.run.combo + 1);
      this.run.maxCombo = Math.max(this.run.maxCombo, this.run.combo);
      this.run.comboWindow = comboBonusWindow;
      this.run.comboTimer = comboBonusWindow;
    }
    return gained;
  }

  damagePlayer(amount = 1, reason = "hazard") {
    if (this.state !== "PLAYING") return;
    this.run.lives = Math.max(0, this.run.lives - amount);
    this.run.combo = 1;
    this.run.comboTimer = 0;
    if (this.run.lives <= 0) {
      this.run.causeOfDeath = reason;
      this.#transition("GAME_OVER");
    }
  }

  togglePause() {
    if (this.state === "PLAYING") this.#transition("PAUSED");
    else if (this.state === "PAUSED") this.#transition("PLAYING");
  }

  update(dtSeconds) {
    const dt = Math.min(0.05, Math.max(0, dtSeconds));
    this.stateTimer += dt;

    if (this.state === "ROUND_INTRO") {
      if (this.stateTimer >= this.introDuration) this.#transition("PLAYING");
      return;
    }

    if (this.state !== "PLAYING") return;

    this.run.elapsed += dt;
    // Escalate pressure smoothly every 20 seconds
    this.run.difficulty = 1 + this.run.elapsed / 25;
    const targetRound = 1 + Math.floor(this.run.elapsed / 30);
    if (targetRound > this.run.round) {
      this.run.round = targetRound;
    }

    if (this.run.combo > 1) {
      this.run.comboTimer -= dt;
      if (this.run.comboTimer <= 0) {
        this.run.combo = 1;
        this.run.comboTimer = 0;
      }
    }

    this.hooks.onUpdatePlay?.(dt, this.run);
  }

  #transition(nextState) {
    this.state = nextState;
    this.stateTimer = 0;
    this.hooks.onStateChange?.(nextState, this.run);
  }

  #installPlaytestBridge() {
    if (typeof window !== "undefined") {
      window.__OHMYGAME_PLAYTEST__ = () => ({
        state: this.state,
        round: this.run.round,
        score: this.run.score,
        bestScore: this.bestScore,
        combo: this.run.combo,
        lives: this.run.lives,
        difficulty: Number(this.run.difficulty.toFixed(2)),
        causeOfDeath: this.run.causeOfDeath,
      });
    }
  }
}
