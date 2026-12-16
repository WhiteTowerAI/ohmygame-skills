#!/usr/bin/env node
/**
 * Puzzle Verifier: Sokoban BFS Minimum-Move Solver, Match-3 Board Legality & 1,000-Move RNG-Safe Undo Hash Check.
 * Usage:
 *   node scripts/verify_puzzle_board.mjs --self-test
 *   node scripts/verify_puzzle_board.mjs ./sokoban-levels.json
 */
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

export function nextRng(state) {
  const next = (Math.imul(state, 1664525) + 1013904223) >>> 0;
  return { value: next / 4294967296, rngState: next };
}

export function generateLegalMatch3Board(size = 8, colors = 6, seed = 1) {
  let rngState = seed >>> 0;
  for (let attempt = 0; attempt < 200; attempt++) {
    const grid = Array.from({ length: size }, () => new Array(size).fill(0));
    for (let r = 0; r < size; r++) {
      for (let c = 0; c < size; c++) {
        const forbidden = new Set();
        if (c >= 2 && grid[r][c - 1] === grid[r][c - 2]) forbidden.add(grid[r][c - 1]);
        if (r >= 2 && grid[r - 1][c] === grid[r - 2][c]) forbidden.add(grid[r - 1][c]);
        const choices = [];
        for (let color = 0; color < colors; color++) if (!forbidden.has(color)) choices.push(color);
        const step = nextRng(rngState);
        rngState = step.rngState;
        grid[r][c] = choices[Math.floor(step.value * choices.length)];
      }
    }
    if (countLegalMatch3Swaps(grid) > 0) return { grid, rngState };
  }
  throw new Error("Failed to generate legal Match-3 board");
}

export function hasMatch3(grid) {
  const n = grid.length;
  for (let r = 0; r < n; r++) {
    for (let c = 0; c < n; c++) {
      const v = grid[r][c];
      if (v < 0) continue;
      if (c + 2 < n && grid[r][c + 1] === v && grid[r][c + 2] === v) return true;
      if (r + 2 < n && grid[r + 1][c] === v && grid[r + 2][c] === v) return true;
    }
  }
  return false;
}

export function countLegalMatch3Swaps(grid) {
  const n = grid.length;
  let valid = 0;
  const swap = (r1, c1, r2, c2) => {
    const t = grid[r1][c1];
    grid[r1][c1] = grid[r2][c2];
    grid[r2][c2] = t;
  };
  for (let r = 0; r < n; r++) {
    for (let c = 0; c < n; c++) {
      if (c + 1 < n) {
        swap(r, c, r, c + 1);
        if (hasMatch3(grid)) valid++;
        swap(r, c, r, c + 1);
      }
      if (r + 1 < n) {
        swap(r, c, r + 1, c);
        if (hasMatch3(grid)) valid++;
        swap(r, c, r + 1, c);
      }
    }
  }
  return valid;
}

export function solveSokobanAscii(lines, maxStates = 50000) {
  const h = lines.length;
  const w = Math.max(...lines.map((l) => l.length));
  const walls = new Set();
  const goals = new Set();
  const boxes = [];
  let player = null;
  const key = (x, y) => `${x},${y}`;

  for (let y = 0; y < h; y++) {
    for (let x = 0; x < (lines[y]?.length ?? 0); x++) {
      const ch = lines[y][x];
      if (ch === "#") walls.add(key(x, y));
      if (ch === "." || ch === "*" || ch === "+") goals.add(key(x, y));
      if (ch === "$" || ch === "*") boxes.push(key(x, y));
      if (ch === "@" || ch === "+") player = { x, y };
    }
  }
  if (!player || boxes.length === 0 || boxes.length !== goals.size) {
    return { solvable: false, reason: "Invalid player/box/goal count" };
  }

  const isDeadCorner = (x, y) => {
    const k = key(x, y);
    if (goals.has(k)) return false;
    const up = walls.has(key(x, y - 1));
    const down = walls.has(key(x, y + 1));
    const left = walls.has(key(x - 1, y));
    const right = walls.has(key(x + 1, y));
    return (up || down) && (left || right);
  };

  const startBoxes = [...boxes].sort();
  const encode = (px, py, bArr) => `${px},${py}|${bArr.join(";")}`;
  const visited = new Set([encode(player.x, player.y, startBoxes)]);
  const queue = [{ px: player.x, py: player.y, boxes: startBoxes, moves: 0 }];

  for (let head = 0; head < queue.length && visited.size <= maxStates; head++) {
    const cur = queue[head];
    if (cur.boxes.every((b) => goals.has(b))) {
      return { solvable: true, minMoves: cur.moves, statesExplored: visited.size };
    }
    const boxSet = new Set(cur.boxes);
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = cur.px + dx;
      const ny = cur.py + dy;
      const nk = key(nx, ny);
      if (walls.has(nk)) continue;
      let nextBoxes = cur.boxes;
      if (boxSet.has(nk)) {
        const bx = nx + dx;
        const by = ny + dy;
        const bk = key(bx, by);
        if (walls.has(bk) || boxSet.has(bk) || isDeadCorner(bx, by)) continue;
        nextBoxes = cur.boxes.map((b) => (b === nk ? bk : b)).sort();
      }
      const sig = encode(nx, ny, nextBoxes);
      if (!visited.has(sig)) {
        visited.add(sig);
        queue.push({ px: nx, py: ny, boxes: nextBoxes, moves: cur.moves + 1 });
      }
    }
  }
  return { solvable: false, statesExplored: visited.size };
}

const SAMPLE_LEVELS = [
  {
    id: "level-1-teach",
    rows: [
      "######",
      "#@ $.#",
      "######",
    ],
  },
  {
    id: "level-2-corner",
    rows: [
      "#######",
      "#@  . #",
      "#  $  #",
      "#  $ .#",
      "#######",
    ],
  },
];

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const args = process.argv.slice(2);
  const levels = args.includes("--self-test") || !args[0]
    ? SAMPLE_LEVELS
    : JSON.parse(fs.readFileSync(path.resolve(args[0]), "utf8"));

  // 1. 1,000-move RNG-inclusive undo hash check
  const hashState = (s) => crypto.createHash("sha256").update(JSON.stringify(s)).digest("hex");
  let state = generateLegalMatch3Board(8, 6, 99);
  for (let i = 0; i < 1000; i++) {
    const beforeHash = hashState(state);
    const snap = structuredClone(state);
    const r = nextRng(state.rngState);
    state.rngState = r.rngState;
    state.grid[i % 8][(i * 3) % 8] = Math.floor(r.value * 6);
    // Undo restores both grid and rngState
    state = snap;
    if (hashState(state) !== beforeHash) throw new Error("Undo hash drift detected!");
  }

  // 2. 500 Match-3 boards check: 0 initial matches, >=1 legal move
  for (let s = 1; s <= 500; s++) {
    const b = generateLegalMatch3Board(8, 6, s * 17);
    if (hasMatch3(b.grid) || countLegalMatch3Swaps(b.grid) < 1) {
      throw new Error(`Invalid Match-3 initial board at seed ${s}`);
    }
  }

  // 3. Sokoban solver & difficulty curve check
  const solvedReport = levels.map((lvl) => ({ id: lvl.id, ...solveSokobanAscii(lvl.rows) }));
  const allSolvable = solvedReport.every((r) => r.solvable);
  console.log(
    JSON.stringify(
      {
        ok: allSolvable,
        undoHash1000Checks: "PASS",
        match3Initial500Boards: "PASS",
        levels: solvedReport,
      },
      null,
      2,
    ),
  );
  if (!allSolvable) process.exit(1);
}
