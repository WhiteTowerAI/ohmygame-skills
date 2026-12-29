-- Generates the 3 seamless, museum-grade Rivervale+Reedlight painterly expanding
-- floating valley slabs across ALL 4 camera rotations (rot_index = 0, 1, 2, 3)
-- for the Afterbloom Full Isometric Shift.
-- Reads godot/assets/data/valley_layout.json directly (pure Lua 5.3 parser) and
-- carves a silky-smooth Catmull-Rom river channel aligned with CityGrid's river tiles.
--
-- Tiers:
--   Tier 0 (18x18, window x0=5, z0=5): 640 x 384, diamond 576 x 288 at (32, 32), anchor (320, 176)
--   Tier 1 (24x24, window x0=4, z0=2): 832 x 448, diamond 768 x 384 at (32, 20), anchor (416, 212)
--   Tier 2 (28x28, window x0=0, z0=0): 960 x 544, diamond 896 x 448 at (32, 32), anchor (480, 256)
--
-- Optional CLI filter: --script-param rots=1,2,3 (default: 0,1,2,3)
-- Naming (rot 0 backward-compatible untouched):
--   rot 0:    valley_slab_{N}.aseprite & valley_slab_{N}_{ground,river_bed,river_mask,island_clip,ground_n}.png
--   rot 1..3: valley_slab_{N}_r{rot}.aseprite & valley_slab_{N}_r{rot}_{ground,river_bed,river_mask,island_clip,ground_n}.png

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local MASK_WHITE = app.pixelColor.rgba(255, 255, 255, 255)
local CLIFF_H    = 22
local RIVER_DROP = 4

local layoutPath = app.fs.joinPath(root, "godot", "assets", "data", "valley_layout.json")
local aseDir     = app.fs.joinPath(root, "aseprite", "iso")
local tileDir    = app.fs.joinPath(root, "godot", "assets", "iso", "tiles")

-- ============================================================================
-- 1. Minimal Pure-Lua Parser for valley_layout.json "tiles" 28x28 Grid Array
-- ============================================================================

local function parseValleyTiles(jsonPath)
  local fh = io.open(jsonPath, "r")
  if not fh then
    error("Cannot open valley_layout.json: " .. tostring(jsonPath))
  end
  local text = fh:read("*a")
  fh:close()

  local _, startPos = text:find('"tiles"%s*:%s*%[')
  if not startPos then
    error('Missing "tiles" array in ' .. tostring(jsonPath))
  end

  local grid = {}
  local curRow = nil
  local depth = 1
  local i = startPos + 1
  local n = #text

  while i <= n and depth > 0 do
    local ch = text:sub(i, i)
    if ch == "[" then
      depth = depth + 1
      if depth == 2 then
        curRow = {}
      end
      i = i + 1
    elseif ch == "]" then
      if depth == 2 and curRow ~= nil then
        table.insert(grid, curRow)
        curRow = nil
      end
      depth = depth - 1
      i = i + 1
    elseif ch == '"' then
      local j = i + 1
      while j <= n do
        local cj = text:sub(j, j)
        if cj == "\\" then
          j = j + 2
        elseif cj == '"' then
          break
        else
          j = j + 1
        end
      end
      local tok = text:sub(i + 1, j - 1)
      if depth == 2 and curRow ~= nil then
        table.insert(curRow, tok)
      end
      i = j + 1
    else
      i = i + 1
    end
  end

  if #grid ~= 28 then
    error("Expected 28 tile rows in valley_layout.json, got " .. tostring(#grid))
  end
  for r = 1, 28 do
    if #grid[r] ~= 28 then
      error("Expected 28 columns at row " .. tostring(r) .. ", got " .. tostring(#grid[r]))
    end
  end
  return grid
end

local VALLEY_TILES = parseValleyTiles(layoutPath)

-- ============================================================================
-- 2. Smooth Catmull-Rom River Centerline Spline from valley_layout.json
-- ============================================================================

local function catmullRom(p0, p1, p2, p3, t)
  local t2 = t * t
  local t3 = t2 * t
  return 0.5 * (
    (2.0 * p1) +
    (-p0 + p2) * t +
    (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
    (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
  )
end

local RIVER_SEGS = {}
local RIVER_Z_MIN = -2.5
local RIVER_Z_STEP = 0.5

do
  -- Compute per-row river mean gx and raw half-width from tiles[gz+1][gx+1]
  local rowMean = {}
  local rowHalfW = {}
  for gz = 0, 27 do
    local sumX = 0.0
    local cnt = 0
    for gx = 0, 27 do
      if VALLEY_TILES[gz + 1][gx + 1] == "river" then
        sumX = sumX + gx
        cnt = cnt + 1
      end
    end
    if cnt > 0 then
      rowMean[gz] = sumX / cnt
      -- Target organic half-width ~1.45 tiles (faithfully spans 3-tile river without carving meadow)
      rowHalfW[gz] = (cnt >= 3) and 1.46 or 1.36
    else
      rowMean[gz] = (gz > 0) and rowMean[gz - 1] or 22.0
      rowHalfW[gz] = 1.44
    end
  end

  -- 4-pass gentle binomial smoothing removes integer tile staircases while staying centered on river tiles
  local smoothX = {}
  local smoothW = {}
  for gz = 0, 27 do
    smoothX[gz] = rowMean[gz]
    smoothW[gz] = rowHalfW[gz]
  end
  for _ = 1, 4 do
    local nextX = {}
    local nextW = {}
    for gz = 0, 27 do
      local xm = smoothX[math.max(0, gz - 1)]
      local x0 = smoothX[gz]
      local xp = smoothX[math.min(27, gz + 1)]
      nextX[gz] = 0.25 * xm + 0.50 * x0 + 0.25 * xp

      local wm = smoothW[math.max(0, gz - 1)]
      local w0 = smoothW[gz]
      local wp = smoothW[math.min(27, gz + 1)]
      nextW[gz] = 0.25 * wm + 0.50 * w0 + 0.25 * wp
    end
    smoothX = nextX
    smoothW = nextW
  end

  -- Build smooth Catmull-Rom control points with extrapolated ends beyond [-0.5 .. 27.5]
  local slopeStart = smoothX[1] - smoothX[0]
  local slopeEnd   = smoothX[27] - smoothX[26]
  local ctrlZ = { -2.5, 0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 29.5 }
  local ctrlPts = {}
  for _, z in ipairs(ctrlZ) do
    local cx, hw
    if z < 0 then
      cx = smoothX[0] + slopeStart * z
      hw = smoothW[0]
    elseif z > 27 then
      cx = smoothX[27] + slopeEnd * (z - 27.0)
      hw = smoothW[27]
    else
      cx = smoothX[z]
      hw = smoothW[z]
    end
    table.insert(ctrlPts, { cx, z, hw })
  end

  -- Dense uniform Z-ordered polyline segments (dz ~ 0.5) for ultra-fast local-window exact SDF
  local samples = {}
  local nCtrl = #ctrlPts
  for i = 1, nCtrl - 1 do
    local p0 = ctrlPts[math.max(1, i - 1)]
    local p1 = ctrlPts[i]
    local p2 = ctrlPts[i + 1]
    local p3 = ctrlPts[math.min(nCtrl, i + 2)]
    local spanZ = math.max(1, math.floor((p2[2] - p1[2]) / RIVER_Z_STEP + 0.5))
    local maxS = (i == nCtrl - 1) and spanZ or (spanZ - 1)
    for s = 0, maxS do
      local t = s / spanZ
      local sx = catmullRom(p0[1], p1[1], p2[1], p3[1], t)
      local sz = catmullRom(p0[2], p1[2], p2[2], p3[2], t)
      local sw = catmullRom(p0[3], p1[3], p2[3], p3[3], t)
      table.insert(samples, { sx, sz, sw })
    end
  end

  for i = 1, #samples - 1 do
    local a = samples[i]
    local b = samples[i + 1]
    local vx = b[1] - a[1]
    local vz = b[2] - a[2]
    local len2 = vx * vx + vz * vz
    if len2 > 1e-6 then
      table.insert(RIVER_SEGS, {
        ax = a[1], az = a[2], aw = a[3],
        vx = vx, vz = vz, dw = b[3] - a[3],
        invLen2 = 1.0 / len2,
        sBase = (i - 1) / (#samples - 1),
        sStep = 1.0 / (#samples - 1),
      })
    end
  end
end

local NUM_RIVER_SEGS = #RIVER_SEGS

-- Exact local-window Euclidean Catmull-Rom SDF (negative inside river, positive on land)
local function riverQuery(fullGx, fullGz)
  local centerIdx = math.floor((fullGz - RIVER_Z_MIN) / RIVER_Z_STEP) + 1
  local iStart = math.max(1, centerIdx - 6)
  local iEnd   = math.min(NUM_RIVER_SEGS, centerIdx + 6)

  local bestD2 = 1e9
  local bestHw = 1.45
  local bestS  = 0.0
  local bestDx = 0.0
  local bestDz = 1.0

  for i = iStart, iEnd do
    local seg = RIVER_SEGS[i]
    local px = fullGx - seg.ax
    local pz = fullGz - seg.az
    local t = (px * seg.vx + pz * seg.vz) * seg.invLen2
    if t < 0.0 then t = 0.0 elseif t > 1.0 then t = 1.0 end
    local cx = seg.ax + seg.vx * t
    local cz = seg.az + seg.vz * t
    local dx = fullGx - cx
    local dz = fullGz - cz
    local d2 = dx * dx + dz * dz
    if d2 < bestD2 then
      bestD2 = d2
      bestHw = seg.aw + seg.dw * t
      bestS  = seg.sBase + seg.sStep * t
      bestDx = dx
      bestDz = dz
    end
  end

  local dist = math.sqrt(bestD2)
  local wobble = (L.fbm2D(fullGx * 0.65 + 3.1, fullGz * 0.65 + 9.4, 701) - 0.5) * 0.14
  local sdf = dist - (bestHw + wobble)
  local invD = (dist > 1e-4) and (1.0 / dist) or 0.0
  return sdf, bestHw, bestS, bestDx * invD, bestDz * invD
end

-- ============================================================================
-- 3. Shared Painterly Surface & Cutaway Shaders (Consistent Across All Tiers)
-- ============================================================================

-- Soft organic terrain tinting (sunlit founding glade + mossy bank verge + valley grove warmth)
local function meadowMaterial(fullGx, fullGz, riverDist)
  -- Quantize to 2px-equivalent steps in full valley space so expansion tiers match 1:1!
  local qx = math.floor((fullGx - fullGz) * 8.0) * 0.125
  local qz = math.floor((fullGx + fullGz) * 4.0) * 0.25
  local nMacro = L.fbm2D(qx * 0.24 + 1.3, qz * 0.24 + 4.7, 311)
  local nMid   = L.fbm2D(fullGx * 0.82 + 8.1, fullGz * 0.82 + 2.9, 419)
  local micro  = (L.hash(math.floor(fullGx * 8.0), math.floor(fullGz * 8.0), 523) % 100) / 100.0

  -- Warm sunlit meadow clearing around the Founding Waystation & village center (10..16, 10..16)
  local dGlade = math.abs(fullGx - 12.5) * 0.14 + math.abs(fullGz - 13.0) * 0.14
  local sunBias = 0.09 * math.max(0.0, 1.0 - dGlade)
  -- Secondary sunny meadow on the eastern bank across the river (gx 25..27)
  if fullGx > 24.5 then
    sunBias = math.max(sunBias, 0.06)
  end
  -- Richer damp mossy bank moisture near the river edge
  local dampBias = (riverDist < 0.85) and (0.16 * (1.0 - riverDist / 0.85)) or 0.0
  -- Gentle woodland edge canopy depth along outer West/North/South margins
  local edgeShade = 0.0
  if fullGx < 3.5 then
    edgeShade = math.max(edgeShade, (3.5 - fullGx) * 0.032)
  end
  if fullGz < 3.0 then
    edgeShade = math.max(edgeShade, (3.0 - fullGz) * 0.028)
  end
  if fullGz > 24.0 then
    edgeShade = math.max(edgeShade, (fullGz - 24.0) * 0.028)
  end

  local tone = nMacro * 0.56 + nMid * 0.34 + micro * 0.10 + sunBias - dampBias - edgeShade
  local bx = math.floor(fullGx * 16.0) % 2
  local by = math.floor(fullGz * 16.0) % 2
  local bayer = ((bx * 2 + by) - 1.5) * 0.018
  local v = tone + bayer

  local col
  if v > 0.65 then
    col = C.grass_tip
  elseif v > 0.45 then
    col = C.grass_sun
  elseif v > 0.27 then
    col = C.grass_mid
  elseif v > 0.12 then
    col = C.grass_shade
  else
    col = C.grass_ao
  end

  local nx = (nMid - 0.5) * 0.16
  local ny = 0.78 + (nMacro - 0.5) * 0.08
  return col, L.packNormal(nx, ny, 0.62)
end

-- Rich layered cocoa soil cutaway strata (matching build_iso_diorama_canvas.lua)
local function cutawaySoilPixel(px, dy, sunlit)
  local wave = math.floor(
    math.sin(px * 0.085) * 1.4 +
    (L.valueNoise2D(px * 0.14, 2.7, sunlit and 1409 or 1423) - 0.5) * 2.2
  )
  local d = dy + wave
  local h = L.hash(math.floor(px / 2), dy, sunlit and 1433 or 1447) % 100
  local pebbleH = L.hash(px, dy, sunlit and 1451 or 1459) % 100

  if dy >= 6 and dy <= 16 and pebbleH < 3 then
    return sunlit and C.stone_mid or C.stone_shade,
           L.packNormal(sunlit and -0.52 or 0.52, 0.24, 0.82)
  end

  if dy >= 4 and dy <= 8 and (px % 19 == 3 or px % 27 == 11) and h < 62 then
    return C.soil_deep, sunlit and L.NORM_WALL_SW or L.NORM_WALL_SE
  end

  local bumpY = (L.valueNoise2D(px * 0.22, dy * 0.35, 1471) - 0.5) * 0.22
  local nxBase = sunlit and -0.62 or 0.62
  local nCol = L.packNormal(nxBase, bumpY, 0.78)

  if sunlit then
    if dy <= 4 then
      return (h < 25) and C.soil_hi or C.soil_warm, nCol
    elseif d <= 9 then
      return (h < 18) and C.soil_hi or C.soil_warm, nCol
    elseif d <= 14 then
      return (h < 20) and C.soil_warm or C.soil_mid, nCol
    elseif d <= 18 then
      return (h < 16) and C.soil_mid or C.soil_dark, nCol
    else
      return C.soil_deep, nCol
    end
  else
    if dy <= 4 then
      return (h < 20) and C.soil_warm or C.soil_mid, nCol
    elseif d <= 9 then
      return (h < 16) and C.soil_warm or C.soil_mid, nCol
    elseif d <= 15 then
      return (h < 15) and C.soil_mid or C.soil_dark, nCol
    else
      return C.soil_deep, nCol
    end
  end
end

-- Weathered pale limestone ashlar retaining wall along the western SW cutaway rim
local function cutawayAshlarPixel(px, dx0, dy)
  if dy == 4 or dy == 8 or dy == 12 then
    local mh = L.hash(math.floor(px / 3), dy, 1511) % 100
    if mh < 11 then
      return (mh < 5) and C.grass_shade or C.pine_mid, L.packNormal(-0.58, 0.14, 0.80)
    end
    return C.stone_mortar, L.packNormal(-0.56, -0.18, 0.81)
  end

  local course = (dy <= 3) and 0 or ((dy <= 7) and 1 or ((dy <= 11) and 2 or 3))
  local blockW = (course % 2 == 0) and 12 or 10
  local shift  = (course % 2) * 5 + (course == 2 and 3 or 0)
  local localX = (px - dx0 + shift)
  local bx     = localX % blockW
  local bIdx   = math.floor(localX / blockW)

  if bx == 0 then
    local mh = L.hash(bIdx * 13, course * 19, 1523) % 100
    if mh < 12 and (dy == 1 or dy == 5) then
      return C.grass_shade, L.packNormal(-0.58, 0.08, 0.81)
    end
    return C.stone_mortar, L.packNormal(-0.46, 0.0, 0.89)
  end

  local h = L.hash(bIdx * 17 + course * 29, course * 11, 1531) % 100
  local isTop = (dy == 1 or dy == 5 or dy == 9 or dy == 13)
  local isBot = (dy == 3 or dy == 7 or dy == 11 or dy == 14)

  if isTop then
    return (h < 52) and C.stone_crown or C.stone_sun, L.packNormal(-0.56, 0.28, 0.78)
  elseif isBot then
    return (h < 38) and C.stone_mid or C.stone_light, L.packNormal(-0.58, -0.22, 0.78)
  elseif bx == 1 then
    return C.stone_sun, L.packNormal(-0.70, 0.06, 0.71)
  elseif bx == blockW - 1 then
    return C.stone_mid, L.packNormal(-0.50, -0.04, 0.86)
  else
    local col
    if h < 34 then
      col = C.stone_sun
    elseif h < 78 then
      col = C.stone_light
    else
      col = C.stone_mid
    end
    return col, L.NORM_WALL_SW
  end
end

-- ============================================================================
-- 4. Slab Builder Function (Generates All 5 PNGs + .aseprite for Any Tier & Rotation)
-- ============================================================================

local function buildValleySlab(cfg, rot)
  rot = ((rot or 0) % 4 + 4) % 4
  local S   = cfg.size
  local S1  = S - 1
  local W   = cfg.canvasW
  local H   = cfg.canvasH
  local DX0 = cfg.dx0
  local DY0 = cfg.dy0
  local DW  = S * 32
  local DH  = S * 16
  local halfDH = math.floor(DH / 2)
  local xMax = DX0 + DW - 1
  local midX = DX0 + math.floor(DW / 2) - 1
  local X0  = cfg.x0
  local Z0  = cfg.z0

  -- Exact pixel center mapping strictly to IsoGridMath.rotated_to_world((S-1)/2, (S-1)/2) = (0, 0)
  local CX = DX0 + DW * 0.5 - 0.5
  local CY = DY0 + DH * 0.5 - 0.5
  local halfS = (S - 1) * 0.5

  -- Exact IsoGridMath.rotated_to_logical_f / logical_to_rotated_f on SxS local cell-center coords [0..S-1]
  local function rotToLogicalLocal(rGx, rGz)
    if rot == 0 then
      return rGx, rGz
    elseif rot == 1 then
      return rGz, S1 - rGx
    elseif rot == 2 then
      return S1 - rGx, S1 - rGz
    else
      return S1 - rGz, rGx
    end
  end

  local function logicalToRotLocal(lgx, lgz)
    if rot == 0 then
      return lgx, lgz
    elseif rot == 1 then
      return S1 - lgz, lgx
    elseif rot == 2 then
      return S1 - lgx, S1 - lgz
    else
      return lgz, S1 - lgx
    end
  end

  -- Transform logical gradient vector (vxL, vzL) into active rotated grid gradient (vxR, vzR)
  local function rotVecToScreenGrid(vxL, vzL)
    if rot == 0 then
      return vxL, vzL
    elseif rot == 1 then
      return -vzL, vxL
    elseif rot == 2 then
      return -vxL, -vzL
    else
      return vzL, -vxL
    end
  end

  local function pixelToGrid(px, py)
    local wx = px - CX
    local wy = py - CY
    local u = wx / 16.0
    local v = wy / 8.0
    local dx = 0.5 * (v + u)
    local dz = 0.5 * (v - u)
    local rGx = dx + halfS
    local rGz = dz + halfS
    local lgx, lgz = rotToLogicalLocal(rGx, rGz)
    return X0 + lgx, Z0 + lgz, lgx, lgz
  end

  local function gridToPixel(fullGx, fullGz)
    local lgx = fullGx - X0
    local lgz = fullGz - Z0
    local rGx, rGz = logicalToRotLocal(lgx, lgz)
    local dx = rGx - halfS
    local dz = rGz - halfS
    return CX + (dx - dz) * 16.0, CY + (dx + dz) * 8.0
  end

  local function diamondRowBounds(py)
    local r = py - DY0
    if r < 0 or r >= DH then return nil, nil end
    local xl, xr = L.diamondSpan(r, DW)
    if not xl then return nil, nil end
    return DX0 + xl, DX0 + xr
  end

  local function inIslandTop(px, py)
    local xl, xr = diamondRowBounds(py)
    if not xl then return false end
    return px >= xl and px <= xr
  end

  -- Exact front cutaway top rim Y across BOTH SW (left-front) & SE (right-front) faces
  local function frontRimY(px)
    if px < DX0 or px > xMax then return nil end
    if px <= midX then
      return (DY0 + halfDH) + math.floor((px - DX0) / 2)
    else
      return (DY0 + halfDH) + math.floor((xMax - px) / 2)
    end
  end

  local spr = L.newSprite(W, H, {
    "river_bed",
    "ground_day",
    "river_mask",
    "island_clip",
    "ground_normal",
  })

  local bedImg  = L.getLayerImage(spr, "river_bed", 1)
  local gndImg  = L.getLayerImage(spr, "ground_day", 1)
  local rMask   = L.getLayerImage(spr, "river_mask", 1)
  local iClip   = L.getLayerImage(spr, "island_clip", 1)
  local normImg = L.getLayerImage(spr, "ground_normal", 1)

  -- Track ANY front cutaway rim pixel (SW or SE) where the river meets the slab edge!
  local frontRiverCut = {}

  -- PASS 1: Island Clip Mask, River Mask, River Bed, & Top Meadow/Bank Art
  for py = DY0, DY0 + DH - 1 do
    local xl, xr = diamondRowBounds(py)
    if xl then
      for px = xl, xr do
        L.px(iClip, px, py, MASK_WHITE)

        local fullGx, fullGz = pixelToGrid(px, py)
        local rSdf, rHw, _, bNxG, bNzG = riverQuery(fullGx, fullGz)

        local upGx, upGz = pixelToGrid(px, py - RIVER_DROP)
        local rSdfUp = riverQuery(upGx, upGz)

        local isOpenWater = (rSdf < 0.0) and (rSdfUp < 0.0)
        local isBackBank  = (rSdf < 0.0) and (not isOpenWater)

        local rimY = frontRimY(px)
        if rimY and py >= rimY - 1 and rSdf < 0.0 then
          frontRiverCut[px] = true
        end

        -- Paint seamless river bed across open water + 3px margin under banks (zero UV-offset gaps)
        if rSdf < 0.28 or rSdfUp < 0.28 then
          local depthDist = -math.min(rSdf, rSdfUp)
          local depthNorm = math.max(0.0, math.min(1.0, depthDist / math.max(0.40, rHw)))
          local bedNoise = L.fbm2D(fullGx * 1.65 + 2.4, fullGz * 1.65 + 6.1, 607)
          local pebH = L.hash(math.floor(fullGx * 8.0), math.floor(fullGz * 8.0), 619) % 100
          local flowBand = math.sin((fullGx * 2.1 - fullGz * 1.6) + bedNoise * 2.4) * 0.08
          local dVal = depthNorm + (bedNoise - 0.5) * 0.22 + flowBand

          local bedCol
          if dVal < 0.16 then
            bedCol = (bedNoise > 0.52) and C.plaster_mid or C.stone_light
          elseif dVal < 0.30 then
            if pebH < 10 then
              bedCol = C.stone_shade
            elseif pebH < 18 then
              bedCol = C.pine_shade
            else
              bedCol = ((px + py) % 2 == 0 and dVal < 0.22) and C.stone_light or C.water_bright
            end
          elseif dVal < 0.55 then
            if pebH < 7 then
              bedCol = C.stone_shade
            elseif pebH < 12 then
              bedCol = C.water_mid
            else
              bedCol = C.water_sun
            end
          elseif dVal < 0.78 then
            bedCol = (pebH < 16) and C.water_deep or C.water_mid
          else
            bedCol = C.water_deep
          end
          L.px(bedImg, px, py, bedCol)
        end

        if isOpenWater then
          L.px(rMask, px, py, MASK_WHITE)
          L.px(gndImg, px, py, L.TRANSPARENT)
          L.px(normImg, px, py, L.TRANSPARENT)

        elseif isBackBank then
          -- Smooth curved 4px vertical earthen clay & stone recessed riverbank wall
          local bankDy = 0
          for k = 1, RIVER_DROP do
            local kGx, kGz = pixelToGrid(px, py - k)
            if riverQuery(kGx, kGz) < 0.0 then
              bankDy = k
            else
              break
            end
          end
          local bNxR, bNzR = rotVecToScreenGrid(bNxG, bNzG)
          local bankScreenNx = (bNxR - bNzR) * 0.707
          local bankSun = (bankScreenNx < 0.15)
          local bHash = L.hash(math.floor(fullGx * 8.0), math.floor(fullGz * 16.0), 641) % 100
          local grassHang = (L.hash(math.floor(fullGx * 16.0), math.floor(fullGz * 16.0), 647) % 100 < 34) and 1 or 0

          local col, nCol
          if bankDy == 0 or (bankDy == 1 and grassHang == 1) then
            col = bankSun and ((bHash < 45) and C.grass_mid or C.grass_shade) or C.grass_ao
            nCol = L.packNormal(-bankScreenNx * 0.25, 0.62, 0.74)
          elseif bankDy <= 2 then
            if bHash < 14 then
              col = bankSun and C.stone_light or C.stone_mid
            elseif bHash < 24 then
              col = C.stone_shade
            else
              col = bankSun and ((bHash < 55) and C.soil_hi or C.soil_warm) or C.soil_mid
            end
            nCol = L.packNormal(-bankScreenNx * 0.58, 0.14, 0.80)
          elseif bankDy == 3 then
            col = bankSun and C.soil_mid or C.soil_dark
            nCol = L.packNormal(-bankScreenNx * 0.60, 0.05, 0.80)
          else
            col = (bHash < 30) and C.soil_deep or C.soil_dark
            nCol = L.packNormal(-bankScreenNx * 0.56, -0.06, 0.82)
          end
          L.px(gndImg, px, py, col)
          L.px(normImg, px, py, nCol)

        else
          -- Seamless painterly meadow with organic mossy overhanging bank lip
          local col, nCol = meadowMaterial(fullGx, fullGz, rSdf)
          if rSdf < 0.16 then
            local lipH = L.hash(math.floor(fullGx * 8.0), math.floor(fullGz * 16.0), 877) % 100
            if rSdf < 0.06 then
              col = (lipH < 45) and C.grass_ao or C.grass_shade
              nCol = L.packNormal(0.0, 0.62, 0.78)
            elseif lipH < 52 then
              col = C.grass_shade
            end
          end
          L.px(gndImg, px, py, col)
          L.px(normImg, px, py, nCol)
        end
      end
    end
  end

  -- PASS 2: World-Seeded Botanical Micro-Details (Grass Tufts, Clover, Wildflowers, Creek Boulders)
  local function isCleanMeadowPixel(px, py)
    if not inIslandTop(px, py) then return false end
    if not L.isOpaque(L.getPx(gndImg, px, py)) then return false end
    local fgx, fgz = pixelToGrid(px, py)
    return riverQuery(fgx, fgz) >= 0.24
  end

  for fgz = Z0, Z0 + S - 1 do
    for fgx = X0, X0 + S - 1 do
      for sub = 1, 3 do
        local jx = ((L.hash(fgx * 7 + sub, fgz * 13, 1201) % 100) / 100.0 - 0.5) * 0.84
        local jz = ((L.hash(fgx * 11, fgz * 5 + sub, 1213) % 100) / 100.0 - 0.5) * 0.84
        local gxS = fgx + jx
        local gzS = fgz + jz
        local pxF, pyF = gridToPixel(gxS, gzS)
        local px, py = math.floor(pxF + 0.5), math.floor(pyF + 0.5)
        if isCleanMeadowPixel(px, py) and isCleanMeadowPixel(px + 1, py)
          and (rot == 0 or (isCleanMeadowPixel(px, py - 1) and isCleanMeadowPixel(px + 1, py - 1) and isCleanMeadowPixel(px, py + 1)))
        then
          local kind = L.hash(fgx * 31 + sub, fgz * 17 + sub * 5, 1229) % 100
          if kind < 46 then
            -- Lush 3px meadow grass blade tuft
            local tipC = (kind < 20) and C.grass_tip or C.grass_sun
            L.px(gndImg, px,     py,     C.grass_shade)
            L.px(gndImg, px + 1, py,     C.grass_shade)
            L.px(gndImg, px,     py - 1, tipC)
            L.px(normImg, px,     py - 1, L.packNormal(-0.18, 0.84, 0.51))
            L.px(normImg, px + 1, py,     L.packNormal(0.12, 0.76, 0.64))
          elseif kind < 62 then
            -- Tiny mossy clover cluster
            L.px(gndImg, px,     py,     C.crop_deep)
            L.px(gndImg, px + 1, py,     C.crop_bright)
            L.px(gndImg, px + 1, py - 1, C.crop_deep)
            L.px(normImg, px + 1, py - 1, L.packNormal(-0.10, 0.85, 0.52))
          elseif kind < 70 and isCleanMeadowPixel(px + 2, py) then
            -- Sunlit cream-and-gold meadow daisy cluster (connected 4px cluster)
            L.px(gndImg, px,     py,     C.paper_ivory)
            L.px(gndImg, px + 1, py,     C.ochre_light)
            L.px(gndImg, px + 2, py,     C.paper_ivory)
            L.px(gndImg, px + 1, py - 1, C.paper_ivory)
            L.px(normImg, px + 1, py - 1, L.packNormal(-0.08, 0.88, 0.47))
          elseif kind < 74 then
            -- Delicate pink meadow wildflower pair (connected 3px cluster)
            L.px(gndImg, px,     py,     C.sakura_hi)
            L.px(gndImg, px + 1, py,     C.sakura_light)
            L.px(gndImg, px,     py + 1, C.crop_deep)
            L.px(normImg, px,     py,     L.packNormal(-0.12, 0.86, 0.49))
          end
        end
      end
    end
  end

  -- 2b. Smooth mossy creek boulders tucked naturally along both riverbanks
  for i = 1, NUM_RIVER_SEGS, 3 do
    local seg = RIVER_SEGS[i]
    for side = -1, 1, 2 do
      local len = math.sqrt(seg.vx * seg.vx + seg.vz * seg.vz)
      if len > 1e-4 then
        local nx = (-seg.vz / len) * side
        local nz = (seg.vx / len) * side
        local bgx = seg.ax + nx * (seg.aw + 0.14)
        local bgz = seg.az + nz * (seg.aw + 0.14)
        local pxF, pyF = gridToPixel(bgx, bgz)
        local px, py = math.floor(pxF + 0.5), math.floor(pyF + 0.5)
        local h = L.hash(i * 13, side + 5, 1361) % 100
        if h < 42
          and inIslandTop(px - 1, py)
          and inIslandTop(px + 2, py)
          and L.isOpaque(L.getPx(gndImg, px, py))
          and L.isOpaque(L.getPx(gndImg, px + 2, py))
          and (rot == 0 or (
            inIslandTop(px, py - 1) and inIslandTop(px + 1, py - 1)
            and inIslandTop(px, py + 1) and inIslandTop(px + 1, py + 1)
            and L.isOpaque(L.getPx(gndImg, px, py - 1))
            and L.isOpaque(L.getPx(gndImg, px + 1, py - 1))
            and L.isOpaque(L.getPx(gndImg, px, py + 1))
            and L.isOpaque(L.getPx(gndImg, px + 1, py + 1))
          ))
        then
          L.px(gndImg, px,     py - 1, C.stone_sun)
          L.px(gndImg, px + 1, py - 1, C.stone_light)
          L.px(gndImg, px - 1, py,     C.stone_light)
          L.px(gndImg, px,     py,     C.stone_mid)
          L.px(gndImg, px + 1, py,     C.stone_shade)
          L.px(gndImg, px + 2, py,     C.stone_mortar)
          L.px(gndImg, px,     py + 1, C.grass_ao)
          L.px(gndImg, px + 1, py + 1, C.stone_mortar)
          L.px(normImg, px,     py - 1, L.packNormal(-0.26, 0.78, 0.56))
          L.px(normImg, px + 1, py - 1, L.packNormal(0.18, 0.78, 0.59))
          L.px(normImg, px,     py,     L.packNormal(-0.14, 0.52, 0.84))
          L.px(normImg, px + 1, py,     L.packNormal(0.28, 0.45, 0.85))
        end
      end
    end
  end

  -- PASS 3: Sculptural 22px Floating Cutaway Slab Cliff Edges + Turquoise River Cutaway Outlets
  -- Western 50% of SW rim receives dressed pale limestone ashlar retaining wall
  local limestoneMaxX = DX0 + math.floor(DW * 0.25) - 1

  for px = DX0, xMax do
    local yTop = frontRimY(px)
    local isSW = (px <= midX)
    local isRiverMouth = (frontRiverCut[px] == true)
    local isBankCheek = isRiverMouth and (
      (px > DX0 and not frontRiverCut[px - 1]) or
      (px < xMax and not frontRiverCut[px + 1])
    )
    local isLimestone = isSW and (not isRiverMouth) and (px <= limestoneMaxX)
    local bothRiverAtCorner = (frontRiverCut[midX] == true) and (frontRiverCut[midX + 1] == true)

    local turfDip = 2 + (L.hash(math.floor(px / 2), 37, 1601) % 3)
    if (px % 7 == 2) then turfDip = math.min(4, turfDip + 1) end

    for dy = 0, CLIFF_H do
      local py = yTop + dy
      local col, nCol

      if dy == CLIFF_H then
        col = C.ink
        nCol = isSW and L.NORM_WALL_SW or L.NORM_WALL_SE

      elseif (px == DX0 or px == xMax) and ((not isRiverMouth) or dy >= RIVER_DROP) then
        col = C.ink
        nCol = isSW and L.NORM_WALL_SW or L.NORM_WALL_SE

      elseif px == midX and dy >= 1 and (not bothRiverAtCorner) then
        col = C.ink
        nCol = L.packNormal(0.0, 0.0, 1.0)

      elseif isRiverMouth then
        -- Turquoise River Cutaway Outlet Cross-Section (works seamlessly on BOTH SW & SE rims!)
        local wallNorm = isSW and L.NORM_WALL_SW or L.NORM_WALL_SE
        local nxFace = isSW and -0.56 or 0.56

        if isBankCheek then
          if dy == 0 then
            col = isSW and C.grass_shade or C.grass_ao
            nCol = L.packNormal(isSW and -0.42 or 0.42, 0.55, 0.72)
          elseif dy <= 2 then
            col = isSW and C.soil_warm or C.soil_mid
            nCol = wallNorm
          elseif dy <= 4 then
            col = isSW and C.soil_mid or C.soil_dark
            nCol = wallNorm
          elseif dy <= 17 then
            col = isSW and C.soil_dark or C.soil_deep
            nCol = wallNorm
          else
            col = C.soil_deep
            nCol = wallNorm
          end

        elseif dy < RIVER_DROP then
          -- Recessed open water surface extending cleanly to the front meniscus lip
          col = L.TRANSPARENT
          nCol = L.TRANSPARENT
          L.px(rMask, px, py, MASK_WHITE)
          L.px(iClip, px, py, MASK_WHITE)
          local fgx, fgz = pixelToGrid(px, py)
          local rSdf, rHw = riverQuery(fgx, fgz)
          local depthFrac = math.max(0.0, math.min(1.0, (-rSdf) / math.max(0.40, rHw)))
          local bCol
          if depthFrac < 0.24 then
            bCol = C.water_bright
          elseif depthFrac < 0.54 then
            bCol = C.water_sun
          elseif depthFrac < 0.80 then
            bCol = C.water_mid
          else
            bCol = C.water_deep
          end
          L.px(bedImg, px, py, bCol)

        else
          local wdy = dy - RIVER_DROP
          local shimmer = (px % 7 == 2 or px % 7 == 3 or px % 11 == 5)
          local peb = L.hash(px, dy, 1657) % 100
          if px == midX and bothRiverAtCorner then
            -- Delicate glass-water edge bevel where river wraps around the South slab corner
            col = (wdy == 0) and C.water_bright or ((wdy <= 12) and C.water_deep or C.soil_deep)
            nCol = L.packNormal(0.0, 0.0, 1.0)
          elseif wdy == 0 then
            col = isSW and C.water_foam or C.water_bright
            nCol = L.packNormal(nxFace * 0.6, 0.65, 0.69)
          elseif wdy <= 3 then
            if isSW then
              col = (shimmer and wdy <= 2) and C.water_foam or C.water_bright
            else
              col = (shimmer and wdy <= 2) and C.water_bright or C.water_sun
            end
            nCol = L.packNormal(nxFace, 0.16, 0.81)
          elseif wdy <= 8 then
            if isSW then
              col = (shimmer and wdy % 2 == 0) and C.water_bright or C.water_sun
            else
              col = (shimmer and wdy % 2 == 0) and C.water_sun or C.water_mid
            end
            nCol = wallNorm
          elseif wdy <= 11 then
            if isSW then
              col = (shimmer and wdy == 10) and C.water_sun or C.water_mid
            else
              col = (shimmer and wdy == 10) and C.water_mid or C.water_deep
            end
            nCol = wallNorm
          elseif wdy <= 13 then
            if peb < 18 then
              col = (peb < 9) and C.stone_mid or C.stone_shade
            else
              col = C.water_deep
            end
            nCol = wallNorm
          elseif wdy <= 15 then
            col = isSW and C.soil_dark or C.soil_deep
            nCol = wallNorm
          else
            col = C.soil_deep
            nCol = wallNorm
          end
        end

      elseif isLimestone then
        -- Dressed weathered pale limestone ashlar retaining wall + cocoa soil footing
        if dy == 0 then
          col = (px % 5 == 0) and C.grass_shade or C.ink_sepia
          nCol = L.packNormal(-0.42, 0.56, 0.71)
        elseif dy <= 14 then
          col, nCol = cutawayAshlarPixel(px, DX0, dy)
        elseif dy == 15 then
          col = C.ink_sepia
          nCol = L.packNormal(-0.56, -0.18, 0.81)
        elseif dy <= 18 then
          col = (L.hash(px, dy, 1693) % 100 < 34) and C.soil_warm or C.soil_mid
          nCol = L.NORM_WALL_SW
        elseif dy <= 20 then
          col = (dy == 19) and C.soil_dark or C.soil_deep
          nCol = L.NORM_WALL_SW
        else
          col = C.soil_deep
          nCol = L.NORM_WALL_SW
        end

      else
        -- Lush overhanging mossy turf fringe + organic layered cocoa soil strata
        if dy == 0 then
          col = isSW and C.grass_sun or C.grass_mid
          nCol = L.packNormal(isSW and -0.25 or 0.25, 0.72, 0.65)
        elseif dy == 1 then
          col = isSW and C.grass_mid or C.grass_shade
          nCol = L.packNormal(isSW and -0.45 or 0.45, 0.36, 0.82)
        elseif dy <= turfDip then
          col = (dy == turfDip) and C.grass_ao or (isSW and C.grass_shade or C.grass_ao)
          nCol = L.packNormal(isSW and -0.58 or 0.58, 0.08, 0.81)
        elseif dy == turfDip + 1 then
          col = isSW and C.soil_dark or C.soil_deep
          nCol = isSW and L.NORM_WALL_SW or L.NORM_WALL_SE
        else
          col, nCol = cutawaySoilPixel(px, dy, isSW)
        end
      end

      if col ~= nil then
        L.px(gndImg, px, py, col)
        L.px(normImg, px, py, nCol)
      end
    end
  end

  -- Crisp 1px warm espresso ink outer edge along NW & NE upper diamond rims
  -- (skip any pixel where the river channel crosses into the slab cleanly!)
  for py = DY0, DY0 + halfDH - 1 do
    local xl, xr = diamondRowBounds(py)
    if xl then
      local gxL, gzL = pixelToGrid(xl, py)
      if riverQuery(gxL, gzL) >= -0.02 then
        L.px(gndImg, xl - 1, py, C.ink)
        L.px(normImg, xl - 1, py, L.NORM_GROUND)
      end
      local gxR, gzR = pixelToGrid(xr, py)
      if riverQuery(gxR, gzR) >= -0.02 then
        L.px(gndImg, xr + 1, py, C.ink)
        L.px(normImg, xr + 1, py, L.NORM_GROUND)
      end
    end
  end
  -- Top North apex 4px ink crown
  local northL, northR = diamondRowBounds(DY0)
  if northL then
    for px = northL, northR do
      local gxN, gzN = pixelToGrid(px, DY0)
      if riverQuery(gxN, gzN) >= -0.02 then
        L.px(gndImg, px, DY0 - 1, C.ink)
        L.px(normImg, px, DY0 - 1, L.NORM_GROUND)
      end
    end
  end

  -- Final normal-map alpha synchronization (100% 1:1 binary alpha match with ground_day!)
  L.syncNormalMap(gndImg, nil, normImg, 0, 0, W - 1, H - 1, L.NORM_GROUND, L.NORM_GROUND)

  -- Save native .aseprite & export all 5 crisp PNGs
  local tag = (rot == 0) and tostring(S) or string.format("%d_r%d", S, rot)
  local aseOut = app.fs.joinPath(aseDir, "valley_slab_" .. tag .. ".aseprite")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(tileDir)
  spr:saveCopyAs(aseOut)

  L.exportLayerPNG(spr, "ground_day",    app.fs.joinPath(tileDir, "valley_slab_" .. tag .. "_ground.png"))
  L.exportLayerPNG(spr, "river_bed",     app.fs.joinPath(tileDir, "valley_slab_" .. tag .. "_river_bed.png"))
  L.exportLayerPNG(spr, "river_mask",    app.fs.joinPath(tileDir, "valley_slab_" .. tag .. "_river_mask.png"))
  L.exportLayerPNG(spr, "island_clip",   app.fs.joinPath(tileDir, "valley_slab_" .. tag .. "_island_clip.png"))
  L.exportLayerPNG(spr, "ground_normal", app.fs.joinPath(tileDir, "valley_slab_" .. tag .. "_ground_n.png"))

  spr:close()
  print(string.format(
    "Built valley_slab_%s (rot=%d, %dx%d, window %d,%d..%d,%d, anchor %d,%d)",
    tag, rot, W, H, X0, Z0, X0 + S - 1, Z0 + S - 1, DX0 + math.floor(DW / 2), DY0 + halfDH
  ))
end

-- ============================================================================
-- 5. Execute All 3 Expanding Valley Tiers Across Requested Rotations (Default 0..3)
-- ============================================================================

local function parseRotList(spec)
  if not spec or spec == "" then
    return { 0, 1, 2, 3 }
  end
  local out = {}
  local seen = {}
  for tok in tostring(spec):gmatch("%d+") do
    local r = tonumber(tok)
    if r and r >= 0 and r <= 3 and not seen[r] then
      seen[r] = true
      table.insert(out, r)
    end
  end
  if #out == 0 then
    error("Invalid rots parameter: " .. tostring(spec))
  end
  return out
end

local TARGET_ROTS = parseRotList(app.params and app.params["rots"] or "")

local TIERS = {
  { size = 18, x0 = 5, z0 = 5, canvasW = 640, canvasH = 384, dx0 = 32, dy0 = 32 },
  { size = 24, x0 = 4, z0 = 2, canvasW = 832, canvasH = 448, dx0 = 32, dy0 = 20 },
  { size = 28, x0 = 0, z0 = 0, canvasW = 960, canvasH = 544, dx0 = 32, dy0 = 32 },
}

for _, rot in ipairs(TARGET_ROTS) do
  for _, tier in ipairs(TIERS) do
    buildValleySlab(tier, rot)
  end
end
