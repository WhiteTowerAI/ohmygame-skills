/**
 * Unified Desktop (Keyboard + Gamepad) & Auto-Mounted Mobile Virtual Joystick Input Controller,
 * paired with a Frame-Rate Independent 2D Deadzone + Velocity Look-Ahead Camera.
 */

export class UnifiedInputController {
  /**
   * @param {Object} [opts]
   * @param {Record<string, string[]>} [opts.bindings] - Action -> KeyboardEvent.code list
   * @param {Array<{ action: string, label: string }>} [opts.touchButtons]
   * @param {HTMLElement} [opts.mount]
   */
  constructor(opts = {}) {
    this.bindings = opts.bindings ?? {
      up: ["KeyW", "ArrowUp"],
      down: ["KeyS", "ArrowDown"],
      left: ["KeyA", "ArrowLeft"],
      right: ["KeyD", "ArrowRight"],
      primary: ["Space", "KeyJ", "Enter"],
      secondary: ["KeyK", "ShiftLeft", "KeyX"],
    };
    this.touchButtons = opts.touchButtons ?? [
      { action: "primary", label: "A" },
      { action: "secondary", label: "B" },
    ];

    this.#keysDown = new Set();
    this.#touchActionsDown = new Set();
    this.#prevDown = new Set();
    this.#justPressed = new Set();
    this.#touchVec = { x: 0, y: 0 };
    this.axis = { x: 0, y: 0 };

    if (typeof window !== "undefined") {
      this.#bindKeyboard();
      if (opts.autoTouch !== false) this.#setupResponsiveTouchOverlay(opts.mount ?? document.body);
    }
  }

  #keysDown;
  #touchActionsDown;
  #prevDown;
  #justPressed;
  #touchVec;
  #overlayEl;

  #bindKeyboard() {
    window.addEventListener("keydown", (e) => {
      this.#keysDown.add(e.code);
    });
    window.addEventListener("keyup", (e) => {
      this.#keysDown.delete(e.code);
    });
    window.addEventListener("blur", () => {
      this.#keysDown.clear();
      this.#touchActionsDown.clear();
      this.#touchVec.x = 0;
      this.#touchVec.y = 0;
    });
  }

  #setupResponsiveTouchOverlay(mount) {
    const isTouch = "ontouchstart" in window || navigator.maxTouchPoints > 0;
    if (!isTouch || typeof document === "undefined") return;

    const root = document.createElement("div");
    root.dataset.testid = "touch-controls";
    root.style.cssText = [
      "position:fixed;inset:0;pointer-events:none;z-index:900;user-select:none;-webkit-user-select:none;touch-action:none",
    ].join(";");

    // Left virtual thumbstick zone
    const pad = document.createElement("div");
    pad.style.cssText = [
      "position:absolute;left:calc(env(safe-area-inset-left,12px) + 18px);bottom:calc(env(safe-area-inset-bottom,12px) + 18px)",
      "width:124px;height:124px;border-radius:50%;background:rgba(15,23,42,0.38);border:2px solid rgba(255,255,255,0.28);pointer-events:auto;touch-action:none",
    ].join(";");
    const knob = document.createElement("div");
    knob.style.cssText = [
      "position:absolute;left:38px;top:38px;width:48px;height:48px;border-radius:50%;background:rgba(248,250,252,0.72);transition:transform 20ms linear",
    ].join(";");
    pad.appendChild(knob);

    let activeId = null;
    const radius = 42;
    const updateStick = (clientX, clientY) => {
      const rect = pad.getBoundingClientRect();
      const cx = rect.left + rect.width * 0.5;
      const cy = rect.top + rect.height * 0.5;
      let dx = clientX - cx;
      let dy = clientY - cy;
      const len = Math.hypot(dx, dy);
      if (len > radius) {
        dx = (dx / len) * radius;
        dy = (dy / len) * radius;
      }
      knob.style.transform = `translate(${dx.toFixed(1)}px, ${dy.toFixed(1)}px)`;
      this.#touchVec.x = Math.abs(dx) < 6 ? 0 : dx / radius;
      this.#touchVec.y = Math.abs(dy) < 6 ? 0 : dy / radius;
    };

    pad.addEventListener("pointerdown", (e) => {
      activeId = e.pointerId;
      pad.setPointerCapture(e.pointerId);
      updateStick(e.clientX, e.clientY);
    });
    pad.addEventListener("pointermove", (e) => {
      if (e.pointerId === activeId) updateStick(e.clientX, e.clientY);
    });
    const releaseStick = (e) => {
      if (e.pointerId !== activeId) return;
      activeId = null;
      knob.style.transform = "translate(0px, 0px)";
      this.#touchVec.x = 0;
      this.#touchVec.y = 0;
    };
    pad.addEventListener("pointerup", releaseStick);
    pad.addEventListener("pointercancel", releaseStick);
    root.appendChild(pad);

    // Right action cluster
    const btnWrap = document.createElement("div");
    btnWrap.style.cssText = [
      "position:absolute;right:calc(env(safe-area-inset-right,12px) + 20px);bottom:calc(env(safe-area-inset-bottom,12px) + 24px)",
      "display:flex;gap:14px;pointer-events:auto",
    ].join(";");

    for (const btnSpec of this.touchButtons) {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.textContent = btnSpec.label;
      btn.dataset.testid = `touch-btn-${btnSpec.action}`;
      btn.style.cssText = [
        "width:62px;height:62px;border-radius:50%;border:2px solid rgba(255,255,255,0.45)",
        "background:rgba(30,41,59,0.55);color:#fff;font:600 18px system-ui;touch-action:none",
      ].join(";");
      btn.addEventListener("pointerdown", (e) => {
        e.preventDefault();
        this.#touchActionsDown.add(btnSpec.action);
        btn.style.transform = "scale(0.92)";
      });
      const up = () => {
        this.#touchActionsDown.delete(btnSpec.action);
        btn.style.transform = "scale(1)";
      };
      btn.addEventListener("pointerup", up);
      btn.addEventListener("pointercancel", up);
      btn.addEventListener("pointerleave", up);
      btnWrap.appendChild(btn);
    }
    root.appendChild(btnWrap);
    mount.appendChild(root);
    this.#overlayEl = root;
  }

  /** Call once at the start of every frame to update axis & edge-triggered justPressed states */
  poll() {
    const gp = navigator.getGamepads ? navigator.getGamepads()[0] : null;
    const nowDown = new Set(this.#touchActionsDown);

    for (const [action, codes] of Object.entries(this.bindings)) {
      if (codes.some((c) => this.#keysDown.has(c))) nowDown.add(action);
    }
    if (gp) {
      if (gp.buttons[0]?.pressed) nowDown.add("primary");
      if (gp.buttons[1]?.pressed || gp.buttons[2]?.pressed) nowDown.add("secondary");
    }

    this.#justPressed.clear();
    for (const act of nowDown) {
      if (!this.#prevDown.has(act)) this.#justPressed.add(act);
    }
    this.#prevDown = nowDown;

    let ax = (nowDown.has("right") ? 1 : 0) - (nowDown.has("left") ? 1 : 0) + this.#touchVec.x;
    let ay = (nowDown.has("down") ? 1 : 0) - (nowDown.has("up") ? 1 : 0) + this.#touchVec.y;
    if (gp) {
      if (Math.abs(gp.axes[0] ?? 0) > 0.18) ax += gp.axes[0];
      if (Math.abs(gp.axes[1] ?? 0) > 0.18) ay += gp.axes[1];
    }
    const mag = Math.hypot(ax, ay);
    this.axis.x = mag > 1 ? ax / mag : ax;
    this.axis.y = mag > 1 ? ay / mag : ay;
  }

  isDown(action) {
    return this.#prevDown.has(action);
  }

  justPressed(action) {
    return this.#justPressed.has(action);
  }

  destroy() {
    this.#overlayEl?.remove();
  }
}

/**
 * Frame-Rate Independent 2D Deadzone + Velocity Look-Ahead Follow Camera.
 */
export class Camera2DFollow {
  constructor({
    viewportWidth = 800,
    viewportHeight = 600,
    deadzoneX = 48,
    deadzoneY = 32,
    lookAheadPx = 75,
    sharpness = 8.5,
    bounds = null, // { left, top, right, bottom }
  } = {}) {
    this.viewportWidth = viewportWidth;
    this.viewportHeight = viewportHeight;
    this.deadzoneX = deadzoneX;
    this.deadzoneY = deadzoneY;
    this.lookAheadPx = lookAheadPx;
    this.sharpness = sharpness;
    this.bounds = bounds;
    this.x = 0;
    this.y = 0;
    this.#lookX = 0;
    this.#lookY = 0;
  }

  #lookX;
  #lookY;

  snapTo(worldX, worldY) {
    this.x = worldX;
    this.y = worldY;
    this.#clamp();
  }

  update(dt, targetX, targetY, velX = 0, velY = 0) {
    const speed = Math.hypot(velX, velY);
    const desiredLookX = speed > 8 ? (velX / speed) * this.lookAheadPx : this.#lookX * 0.96;
    const desiredLookY = speed > 8 ? (velY / speed) * this.lookAheadPx * 0.6 : this.#lookY * 0.96;
    const lookAlpha = 1 - Math.exp(-4.5 * dt);
    this.#lookX += (desiredLookX - this.#lookX) * lookAlpha;
    this.#lookY += (desiredLookY - this.#lookY) * lookAlpha;

    let goalX = this.x;
    let goalY = this.y;
    const focusX = targetX + this.#lookX;
    const focusY = targetY + this.#lookY;

    if (focusX > this.x + this.deadzoneX) goalX = focusX - this.deadzoneX;
    else if (focusX < this.x - this.deadzoneX) goalX = focusX + this.deadzoneX;

    if (focusY > this.y + this.deadzoneY) goalY = focusY - this.deadzoneY;
    else if (focusY < this.y - this.deadzoneY) goalY = focusY + this.deadzoneY;

    const followAlpha = 1 - Math.exp(-this.sharpness * dt);
    this.x += (goalX - this.x) * followAlpha;
    this.y += (goalY - this.y) * followAlpha;
    this.#clamp();
  }

  #clamp() {
    if (!this.bounds) return;
    const hw = this.viewportWidth * 0.5;
    const hh = this.viewportHeight * 0.5;
    const minX = this.bounds.left + hw;
    const maxX = Math.max(minX, this.bounds.right - hw);
    const minY = this.bounds.top + hh;
    const maxY = Math.max(minY, this.bounds.bottom - hh);
    this.x = Math.max(minX, Math.min(maxX, this.x));
    this.y = Math.max(minY, Math.min(maxY, this.y));
  }
}
