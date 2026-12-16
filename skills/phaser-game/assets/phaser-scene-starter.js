/**
 * Leak-Free Phaser Gameplay + Parallel HUD Overlay Starter with Arcade Bullet Pooling
 * and automatic window.__OHMYGAME_PLAYTEST__ state bridge.
 */
import Phaser from "phaser";

export class BasePlayScene extends Phaser.Scene {
  constructor(key = "play") {
    super(key);
  }

  /** ALWAYS reset per-run state in init(), never constructor() (Scene instances are reused!) */
  init(data = {}) {
    this.runSeed = data.seed ?? 1;
    this.score = 0;
    this.hp = 3;
    this.isGameOver = false;
  }

  create() {
    this.registry.set("score", this.score);
    this.registry.set("hp", this.hp);

    if (!this.scene.isActive("hud")) {
      this.scene.launch("hud");
    }

    // Reusable Arcade projectile pool (zero mid-fight allocations/GC)
    this.bullets = this.physics.add.group({
      defaultKey: "bullet",
      maxSize: 100,
    });

    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
      this.bullets?.clear(true, true);
    });

    window.__OHMYGAME_PLAYTEST__ = () => ({
      scene: this.scene.key,
      isGameOver: this.isGameOver,
      score: this.score,
      hp: this.hp,
      activeBullets: this.bullets ? this.bullets.countActive(true) : 0,
    });
  }

  firePooledBullet(x, y, vx, vy) {
    const b = this.bullets.get(x, y);
    if (!b) return null;
    b.enableBody(true, x, y, true, true);
    b.setVelocity(vx, vy);
    return b;
  }

  recycleBullet(bullet) {
    bullet.disableBody(true, true);
  }

  addScore(points) {
    if (this.isGameOver) return;
    this.score += points;
    this.registry.set("score", this.score);
  }

  takeDamage(amount = 1) {
    if (this.isGameOver) return;
    this.hp = Math.max(0, this.hp - amount);
    this.registry.set("hp", this.hp);
    if (this.hp <= 0) {
      this.isGameOver = true;
      this.scene.stop("hud");
      this.scene.start("gameover", { score: this.score });
    }
  }
}

export class ParallelHudScene extends Phaser.Scene {
  constructor() {
    super("hud");
  }

  create() {
    this.scoreText = this.add.text(20, 16, `SCORE 0`, {
      fontFamily: "system-ui, sans-serif",
      fontSize: "22px",
      color: "#f8fafc",
      stroke: "#0f172a",
      strokeThickness: 4,
    });
    const onData = (_parent, key, value) => {
      if (key === "score") this.scoreText.setText(`SCORE ${value}`);
    };
    this.registry.events.on("changedata", onData);
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
      this.registry.events.off("changedata", onData);
    });
  }
}
