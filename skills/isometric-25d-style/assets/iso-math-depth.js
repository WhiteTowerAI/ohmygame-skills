/**
 * Tested 2:1 Isometric Grid Math, Picking, Viewport Culling & Topological Multi-Tile Depth Sorter.
 * Convention:
 *   +col goes screen down-right; +row goes screen down-left.
 *   (0, 0) top diamond center sits at (originX, originY).
 */

/**
 * Convert world grid coordinates (floats supported) to screen pixel coordinates.
 * Returns the center of the tile's diamond footprint.
 */
export function gridToScreen(col, row, tileW = 64, tileH = 32, originX = 0, originY = 0, zHeight = 0) {
  const halfW = tileW * 0.5;
  const halfH = tileH * 0.5;
  return {
    x: originX + (col - row) * halfW,
    y: originY + (col + row) * halfH - zHeight,
  };
}

/**
 * Inverse transform: screen pixel (after removing camera pan/zoom) to fractional grid (col, row).
 * Use Math.floor(col + 0.5) or Math.floor(col) depending on center vs top-vertex tile origin.
 */
export function screenToGrid(screenX, screenY, tileW = 64, tileH = 32, originX = 0, originY = 0) {
  const dx = screenX - originX;
  const dy = screenY - originY;
  const halfW = tileW * 0.5;
  const halfH = tileH * 0.5;
  const col = (dy / halfH + dx / halfW) * 0.5;
  const row = (dy / halfH - dx / halfW) * 0.5;
  return { col, row, tileCol: Math.round(col), tileRow: Math.round(row) };
}

/**
 * Compute clamped [minCol, maxCol, minRow, maxRow] visible inside a camera viewport rectangle.
 */
export function visibleIsoBounds(viewLeft, viewTop, viewRight, viewBottom, mapCols, mapRows, tileW = 64, tileH = 32, originX = 0, originY = 0, margin = 2) {
  const corners = [
    screenToGrid(viewLeft, viewTop, tileW, tileH, originX, originY),
    screenToGrid(viewRight, viewTop, tileW, tileH, originX, originY),
    screenToGrid(viewLeft, viewBottom, tileW, tileH, originX, originY),
    screenToGrid(viewRight, viewBottom, tileW, tileH, originX, originY),
  ];
  let minCol = Infinity, maxCol = -Infinity, minRow = Infinity, maxRow = -Infinity;
  for (const c of corners) {
    if (c.col < minCol) minCol = c.col;
    if (c.col > maxCol) maxCol = c.col;
    if (c.row < minRow) minRow = c.row;
    if (c.row > maxRow) maxRow = c.row;
  }
  return {
    minCol: Math.max(0, Math.floor(minCol) - margin),
    maxCol: Math.min(mapCols - 1, Math.ceil(maxCol) + margin),
    minRow: Math.max(0, Math.floor(minRow) - margin),
    maxRow: Math.min(mapRows - 1, Math.ceil(maxRow) + margin),
  };
}

/**
 * Returns true if entity A is strictly behind entity B in 2.5D isometric space
 * (handles multi-tile footprints like 2x3 buildings vs 0.6x0.6 moving characters).
 * Each entity provides: { col, row, widthCols = 0.8, depthRows = 0.8, z = 0, heightZ = 1 }
 */
export function isIsoBehind(a, b) {
  const aMinCol = a.col, aMaxCol = a.col + (a.widthCols ?? 0.5);
  const aMinRow = a.row, aMaxRow = a.row + (a.depthRows ?? 0.5);
  const bMinCol = b.col, bMaxCol = b.col + (b.widthCols ?? 0.5);
  const bMinRow = b.row, bMaxRow = b.row + (b.depthRows ?? 0.5);

  const eps = 1e-4;
  // Check vertical stacking first
  const aTopZ = (a.z ?? 0) + (a.heightZ ?? 1);
  const bTopZ = (b.z ?? 0) + (b.heightZ ?? 1);
  const overlapXY = aMinCol < bMaxCol - eps && bMinCol < aMaxCol - eps && aMinRow < bMaxRow - eps && bMinRow < aMaxRow - eps;
  if (overlapXY && aTopZ <= (b.z ?? 0) + eps) return true;
  if (overlapXY && bTopZ <= (a.z ?? 0) + eps) return false;

  // In +col/+row toward camera space, A is behind B if A does not extend in front of B on overlapping axes
  const sepCol = aMaxCol <= bMinCol + eps;
  const sepRow = aMaxRow <= bMinRow + eps;
  const overlapCol = aMinCol < bMaxCol - eps && bMinCol < aMaxCol - eps;
  const overlapRow = aMinRow < bMaxRow - eps && bMinRow < aMaxRow - eps;

  if (sepCol && (sepRow || overlapRow)) return true;
  if (sepRow && (sepCol || overlapCol)) return true;
  return false;
}

/**
 * Topological painter's depth sort for multi-tile isometric sprites & actors.
 * Ties fall back deterministically to front-most footprint sum (maxCol + maxRow).
 */
export function sortIsoRenderables(entities) {
  const n = entities.length;
  if (n <= 1) return entities.slice();

  const behindGraph = Array.from({ length: n }, () => []);
  const inDegree = new Int32Array(n);

  for (let i = 0; i < n; i++) {
    for (let j = i + 1; j < n; j++) {
      if (isIsoBehind(entities[i], entities[j])) {
        behindGraph[i].push(j);
        inDegree[j]++;
      } else if (isIsoBehind(entities[j], entities[i])) {
        behindGraph[j].push(i);
        inDegree[i]++;
      }
    }
  }

  const depthScore = (e) => e.col + (e.widthCols ?? 0.5) + e.row + (e.depthRows ?? 0.5) + (e.z ?? 0) * 0.01;
  const ready = [];
  for (let i = 0; i < n; i++) {
    if (inDegree[i] === 0) ready.push(i);
  }
  ready.sort((a, b) => depthScore(entities[a]) - depthScore(entities[b]));

  const ordered = [];
  const visited = new Uint8Array(n);
  while (ordered.length < n) {
    let pick = ready.shift();
    if (pick === undefined) {
      // Break rare cyclic overlap deterministically by lowest depthScore
      let bestScore = Infinity;
      for (let i = 0; i < n; i++) {
        if (!visited[i]) {
          const s = depthScore(entities[i]);
          if (s < bestScore) {
            bestScore = s;
            pick = i;
          }
        }
      }
    }
    if (visited[pick]) continue;
    visited[pick] = 1;
    ordered.push(entities[pick]);
    for (const next of behindGraph[pick]) {
      inDegree[next]--;
      if (inDegree[next] === 0 && !visited[next]) {
        ready.push(next);
        ready.sort((a, b) => depthScore(entities[a]) - depthScore(entities[b]));
      }
    }
  }
  return ordered;
}
