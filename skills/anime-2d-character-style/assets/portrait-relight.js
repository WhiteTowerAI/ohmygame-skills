/**
 * Lightweight 2D Character Portrait Dynamic Rim-Relighting & Breathing/Sway Animator.
 * Renders a cutout character PNG onto Canvas2D with subtle breathing, hair/cape sway,
 * and directional rim lighting driven by scene mood or cursor/torch position.
 */
export class PortraitRelightRenderer {
  /**
   * @param {HTMLImageElement | ImageBitmap} image - Transparent cutout character image
   * @param {Object} [opts]
   * @param {string} [opts.rimColor="#ffd9a0"]
   * @param {number} [opts.rimOffsetPx=3]
   * @param {number} [opts.breathAmpPx=2.2]
   * @param {number} [opts.swayAmpPx=3.0]
   */
  constructor(image, opts = {}) {
    this.image = image;
    this.rimColor = opts.rimColor ?? "#ffd9a0";
    this.rimOffsetPx = opts.rimOffsetPx ?? 3;
    this.breathAmpPx = opts.breathAmpPx ?? 2.2;
    this.swayAmpPx = opts.swayAmpPx ?? 3.0;
    this.#tintCanvas = typeof document !== "undefined" ? document.createElement("canvas") : null;
    this.#rebuildRimMask();
  }

  #tintCanvas;

  setRimColor(hexColor) {
    if (this.rimColor === hexColor) return;
    this.rimColor = hexColor;
    this.#rebuildRimMask();
  }

  #rebuildRimMask() {
    if (!this.#tintCanvas || !this.image?.width) return;
    this.#tintCanvas.width = this.image.width;
    this.#tintCanvas.height = this.image.height;
    const tctx = this.#tintCanvas.getContext("2d");
    tctx.clearRect(0, 0, this.#tintCanvas.width, this.#tintCanvas.height);
    tctx.drawImage(this.image, 0, 0);
    tctx.globalCompositeOperation = "source-in";
    tctx.fillStyle = this.rimColor;
    tctx.fillRect(0, 0, this.#tintCanvas.width, this.#tintCanvas.height);
    tctx.globalCompositeOperation = "source-over";
  }

  /**
   * Draw animated, rim-lit character sliced into horizontal strips for subtle organic breathing & hair sway.
   * @param {CanvasRenderingContext2D} ctx
   * @param {number} x - Bottom-center X on canvas
   * @param {number} y - Bottom-center Y on canvas
   * @param {number} timeSec - Elapsed time in seconds
   * @param {{ lightDirX?: number, lightDirY?: number, scale?: number, RimAlpha?: number }} [state]
   */
  draw(ctx, x, y, timeSec, state = {}) {
    const img = this.image;
    if (!img?.width) return;
    const scale = state.scale ?? 1;
    const lightX = Math.max(-1, Math.min(1, state.lightDirX ?? 0.6));
    const lightY = Math.max(-1, Math.min(1, state.lightDirY ?? -0.4));
    const rimAlpha = state.RimAlpha ?? 0.45;

    const w = img.width * scale;
    const h = img.height * scale;
    const breath = Math.sin(timeSec * 2.1) * this.breathAmpPx * scale;
    const strips = 16;
    const stripSrcH = img.height / strips;
    const stripDstH = (h + breath) / strips;

    ctx.save();
    for (let i = 0; i < strips; i++) {
      // Upper strips (head/hair/shoulders) sway gently; bottom feet stay planted at 0
      const weight = 1 - i / (strips - 1);
      const sway = Math.sin(timeSec * 1.7 + i * 0.35) * this.swayAmpPx * scale * (weight * weight);
      const sx = 0;
      const sy = i * stripSrcH;
      const dx = x - w * 0.5 + sway;
      const dy = y - (h + breath) + i * stripDstH;

      if (this.#tintCanvas && rimAlpha > 0.01) {
        ctx.globalAlpha = rimAlpha;
        ctx.drawImage(
          this.#tintCanvas,
          sx, sy, img.width, stripSrcH,
          dx + lightX * this.rimOffsetPx * scale,
          dy + lightY * this.rimOffsetPx * scale,
          w, stripDstH + 0.6
        );
      }

      ctx.globalAlpha = 1;
      ctx.drawImage(img, sx, sy, img.width, stripSrcH, dx, dy, w, stripDstH + 0.6);
    }
    ctx.restore();
  }
}
