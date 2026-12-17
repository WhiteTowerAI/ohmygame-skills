/**
 * Drop-In Game Feel & Responsiveness Controller (Engine-Agnostic ES Module).
 * Includes:
 *  - Hitstop (freeze frames that pause simulation while letting camera shake/flash run)
 *  - Trauma-squared screenshake (translational + rotational)
 *  - Volume-preserving Squash & Stretch spring
 *  - Entity Hit-Flash timer map
 *  - Coyote Time & Pre-Landing Input Buffer
 */
export class GameFeelController {
  constructor({
    maxShakePx = 14,
    maxShakeRad = 0.035,
    traumaDecay = 1.85,
    shakeScale = 1.0,
    coyoteWindow = 0.1,
  } = {}) {
    this.maxShakePx = maxShakePx;
    this.maxShakeRad = maxShakeRad;
    this.traumaDecay = traumaDecay;
    this.shakeScale = shakeScale;
    this.coyoteWindow = coyoteWindow;

    this.hitstopRemaining = 0;
    this.trauma = 0;
    this.time = 0;
    this.shakeOffset = { x: 0, y: 0, angle: 0 };

    // Volume-preserving squash & stretch spring around (1, 1)
    this.scaleX = 1;
    this.scaleY = 1;
    this.#velX = 0;

    this.coyoteRemaining = 0;
    this.#buffers = new Map();
    this.#flashes = new Map();
  }

  #velX;
  #buffers;
  #flashes;

  /** Pause physics for durationSec while keeping camera shake alive */
  triggerHitstop(durationSec = 0.055) {
    this.hitstopRemaining = Math.max(this.hitstopRemaining, durationSec);
  }

  /** Add [0..1] trauma; actual shake is trauma^2 * maxShakePx */
  addTrauma(amount = 0.35) {
    this.trauma = Math.min(1, Math.max(0, this.trauma + amount));
  }

  /** Trigger volume-preserving squash/stretch, e.g. jump (0.78) or land (1.28) */
  triggerSquash(targetScaleX = 1.28) {
    this.scaleX = targetScaleX;
    this.scaleY = 1 / Math.max(0.4, targetScaleX);
  }

  /** Mark an entity ID as flashing white for durationSec */
  triggerHitFlash(entityId, durationSec = 0.08) {
    this.#flashes.set(entityId, durationSec);
  }

  isFlashing(entityId) {
    return (this.#flashes.get(entityId) ?? 0) > 0;
  }

  /** Record a button press into the pre-input buffer (default 120ms) */
  bufferAction(actionName, windowSec = 0.12) {
    this.#buffers.set(actionName, windowSec);
  }

  /** Check & consume a buffered action once its precondition (e.g. grounded) becomes true */
  consumeBuffered(actionName) {
    if ((this.#buffers.get(actionName) ?? 0) > 0) {
      this.#buffers.delete(actionName);
      return true;
    }
    return false;
  }

  /** Update platformer coyote timer and return whether jump is currently permitted */
  updateGrounded(isGrounded, dt) {
    if (isGrounded) {
      this.coyoteRemaining = this.coyoteWindow;
    } else {
      this.coyoteRemaining = Math.max(0, this.coyoteRemaining - dt);
    }
    return this.coyoteRemaining > 0;
  }

  consumeCoyote() {
    this.coyoteRemaining = 0;
  }

  /**
   * Step feel timers once per frame.
   * @param {number} rawDt - Frame delta in seconds
   * @returns {number} effectiveSimDt (0 during hitstop freeze, rawDt otherwise)
   */
  step(rawDt) {
    const dt = Math.min(0.05, Math.max(0, rawDt));
    this.time += dt;

    // Update screenshake even during hitstop!
    if (this.trauma > 0) {
      const shake = this.trauma * this.trauma * this.shakeScale;
      const t = this.time * 47.0;
      this.shakeOffset.x = Math.sin(t * 1.13) * Math.cos(t * 0.71) * this.maxShakePx * shake;
      this.shakeOffset.y = Math.cos(t * 1.37) * Math.sin(t * 0.89) * this.maxShakePx * shake;
      this.shakeOffset.angle = Math.sin(t * 1.73) * this.maxShakeRad * shake;
      this.trauma = Math.max(0, this.trauma - this.traumaDecay * dt);
    } else {
      this.shakeOffset.x = 0;
      this.shakeOffset.y = 0;
      this.shakeOffset.angle = 0;
    }

    // Damped spring back toward scale (1, 1)
    const stiffness = 260;
    const damping = 18;
    const force = (1 - this.scaleX) * stiffness;
    this.#velX = (this.#velX + force * dt) * Math.exp(-damping * dt);
    this.scaleX = Math.max(0.5, Math.min(1.6, this.scaleX + this.#velX * dt));
    this.scaleY = 1 / this.scaleX;

    // Tick down buffered inputs & hit flashes
    for (const [k, rem] of this.#buffers.entries()) {
      if (rem - dt <= 0) this.#buffers.delete(k);
      else this.#buffers.set(k, rem - dt);
    }
    for (const [id, rem] of this.#flashes.entries()) {
      if (rem - dt <= 0) this.#flashes.delete(id);
      else this.#flashes.set(id, rem - dt);
    }

    if (this.hitstopRemaining > 0) {
      this.hitstopRemaining = Math.max(0, this.hitstopRemaining - dt);
      return 0;
    }
    return dt;
  }
}
