-- Generates the seamless museum-grade 512 x 320 px painterly 2:1 isometric floating
-- paper-canvas diorama base for Afterbloom Stage 0 Pass 2 (14 x 14 island, rot_index = 0).
-- Anchor (256, 144) maps strictly to IsoGridMath.rotated_to_world(Vector2(6.5, 6.5)) = (0, 0).
--
-- Exports:
--   aseprite/iso/diorama_canvas.aseprite
--   godot/assets/iso/tiles/diorama_ground_day.png   (512 x 320, 68-color palette, binary alpha)
--   godot/assets/iso/tiles/diorama_river_bed.png    (512 x 320, 68-color palette, binary alpha)
--   godot/assets/iso/tiles/diorama_river_mask.png   (512 x 320, binary white/transparent mask)
--   godot/assets/iso/tiles/diorama_island_clip.png  (512 x 320, binary white/transparent mask)
--   godot/assets/iso/tiles/diorama_ground_n.png     (512 x 320, tangent-space normal map, +Y UP)

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local W, H = 512, 320
local DIAMOND_X0 = 32
local DIAMOND_Y0 = 32
local DIAMOND_W  = 448
local DIAMOND_H  = 224
local CLIFF_H    = 22
local RIVER_DROP = 4

local MASK_WHITE = app.pixelColor.rgba(255, 255, 255, 255)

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

-- ============================================================================
-- Exact Coordinate Transforms (matching IsoGridMath 14x14, anchor (256, 144))
-- ============================================================================

local function pixelToGrid(px, py)
  local wx = px - 255.5
  local wy = py - 143.5
  local u = wx / 16.0
  local v = wy / 8.0
  local dx = 0.5 * (v + u)
  local dz = 0.5 * (v - u)
  return dx + 6.5, dz + 6.5
end

local function gridToPixel(gx, gz)
  local px = 255.5 + (gx - gz) * 16.0
  local py = 143.5 + (gx + gz - 13.0) * 8.0
  return px, py
end

local function diamondRowBounds(py)
  local r = py - DIAMOND_Y0
  if r < 0 or r >= DIAMOND_H then
    return nil, nil
  end
  local xl, xr = L.diamondSpan(r, DIAMOND_W)
  if not xl then
    return nil, nil
  end
  return DIAMOND_X0 + xl, DIAMOND_X0 + xr
end

local function inIslandTop(px, py)
  local xl, xr = diamondRowBounds(py)
  if not xl then return false end
  return px >= xl and px <= xr
end

-- Exact top rim Y of the front cutaway faces:
--   SW edge: x in [32..255], y = 144 + floor((x - 32) / 2)
--   SE edge: x in [256..479], y = 144 + floor((479 - x) / 2)
local function frontRimY(px)
  if px < 32 or px > 479 then return nil end
  if px <= 255 then
    return 144 + math.floor((px - 32) / 2)
  else
    return 144 + math.floor((479 - px) / 2)
  end
end

-- ============================================================================
-- Smooth Catmull-Rom S-Curve River Spline (continuous grid space, zero steps)
-- ============================================================================
-- Carefully verified against every building, bridge abutment, firewood prop,
-- duck track, koi track, lily pad, and open meadow cell (11, 9) in iso_diorama_world.gd.

local RIVER_CTRL = {
  { -1.40,  5.50, 0.84 },
  { -0.40,  5.50, 0.85 },
  {  1.60,  5.48, 0.86 },
  {  3.80,  5.52, 0.86 },
  {  5.65,  5.55, 0.86 }, -- Center under Archstone Bridge (5..6, 5..6)
  {  7.15,  6.02, 0.88 },
  {  8.30,  7.08, 0.89 }, -- Calm NE eddy around lily pad (8, 6)
  {  9.15,  8.52, 0.86 },
  {  9.60,  9.88, 0.83 }, -- Cleanly threads between cottage (8,10) and open meadow (11,9)
  { 10.22, 11.45, 0.88 }, -- Cleanly east of firewood (9,11)
  { 10.60, 13.05, 0.94 }, -- Gentle widening into front cutaway estuary
  { 10.72, 14.40, 0.96 },
}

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

-- Pre-sample dense spline segments for fast inner-loop SDF evaluation
local RIVER_SEGS = {}
do
  local samples = {}
  local subSteps = 6
  local nCtrl = #RIVER_CTRL
  for i = 1, nCtrl - 1 do
    local p0 = RIVER_CTRL[math.max(1, i - 1)]
    local p1 = RIVER_CTRL[i]
    local p2 = RIVER_CTRL[i + 1]
    local p3 = RIVER_CTRL[math.min(nCtrl, i + 2)]
    local maxS = (i == nCtrl - 1) and subSteps or (subSteps - 1)
    for s = 0, maxS do
      local t = s / subSteps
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

-- Returns signed distance (negative inside river), closest centerline width,
-- progress s in [0, 1], and bank normal (nxGrid, nzGrid) pointing OUT of water toward land.
local function riverQuery(gx, gz)
  local bestD2 = 1e9
  local bestHw = 0.88
  local bestS  = 0.0
  local bestDx = 0.0
  local bestDz = 1.0
  for i = 1, #RIVER_SEGS do
    local seg = RIVER_SEGS[i]
    local px = gx - seg.ax
    local pz = gz - seg.az
    local t = (px * seg.vx + pz * seg.vz) * seg.invLen2
    if t < 0.0 then t = 0.0 elseif t > 1.0 then t = 1.0 end
    local cx = seg.ax + seg.vx * t
    local cz = seg.az + seg.vz * t
    local dx = gx - cx
    local dz = gz - cz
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
  -- Subtle organic riverbank meander wobble (suppressed under bridge abutments)
  local wobbleAmp = 0.09
  if gx > 4.4 and gx < 6.6 and gz > 4.2 and gz < 6.9 then
    wobbleAmp = 0.025
  end
  local wobble = (L.fbm2D(gx * 0.85 + 3.1, gz * 0.85 + 9.4, 701) - 0.5) * 2.0 * wobbleAmp
  local sdf = dist - (bestHw + wobble)
  local invD = (dist > 1e-4) and (1.0 / dist) or 0.0
  return sdf, bestHw, bestS, bestDx * invD, bestDz * invD
end

local function riverSDFAtPixel(px, py)
  local gx, gz = pixelToGrid(px, py)
  local sdf = riverQuery(gx, gz)
  return sdf
end

-- ============================================================================
-- Curated Path, Flagstone Square, Farm Beds, & Shade-Zone SDFs (ZERO Grid Seams)
-- ============================================================================

local function segDist(gx, gz, ax, az, bx, bz)
  local vx = bx - ax
  local vz = bz - az
  local len2 = vx * vx + vz * vz
  if len2 < 1e-6 then
    local dx, dz = gx - ax, gz - az
    return math.sqrt(dx * dx + dz * dz)
  end
  local t = ((gx - ax) * vx + (gz - az) * vz) / len2
  if t < 0.0 then t = 0.0 elseif t > 1.0 then t = 1.0 end
  local dx = gx - (ax + vx * t)
  local dz = gz - (az + vz * t)
  return math.sqrt(dx * dx + dz * dz)
end

local function roundedBoxSDF(gx, gz, x0, z0, x1, z1, rad)
  local cx = 0.5 * (x0 + x1)
  local cz = 0.5 * (z0 + z1)
  local hx = 0.5 * (x1 - x0) - rad
  local hz = 0.5 * (z1 - z0) - rad
  local qx = math.abs(gx - cx) - hx
  local qz = math.abs(gz - cz) - hz
  local ox = math.max(qx, 0.0)
  local oz = math.max(qz, 0.0)
  return math.sqrt(ox * ox + oz * oz) + math.min(math.max(qx, qz), 0.0) - rad
end

-- Flagstone Village Square covering (5..8, 3..4) with soft organic rounded edges
local function flagstoneSDF(gx, gz)
  local d = roundedBoxSDF(gx, gz, 4.55, 2.55, 8.45, 4.45, 0.35)
  local wob = (L.valueNoise2D(gx * 1.4, gz * 1.4, 811) - 0.5) * 0.14
  return d + wob
end

-- Winding Cobblestone Path Network matching iso_diorama_world.gd
local PATH_SEGS = {
  -- North-West cottage spurs
  { 2.80, 3.00, 5.10, 3.15, 0.42 },
  { 4.10, 3.00, 4.10, 2.05, 0.42 },
  { 4.10, 2.05, 6.20, 2.05, 0.40 },
  { 5.80, 2.05, 5.80, 3.00, 0.40 },
  -- East Chapel & SE cottage lane
  { 8.10, 3.90, 10.15, 4.05, 0.45 },
  { 9.15, 4.05,  9.35, 5.15, 0.44 },
  { 9.35, 5.15, 10.15, 5.30, 0.43 },
  { 10.15, 5.10, 10.15, 6.25, 0.42 },
  -- Bridge NE apron into Square
  { 5.50, 4.05, 5.50, 4.65, 0.62 },
  -- Bridge SW landing into West Cottages & Farm lane
  { 5.50, 6.45, 5.65, 7.35, 0.62 },
  { 5.50, 7.20, 5.65, 9.20, 0.56 },
  { 5.95, 7.20, 6.05, 11.20, 0.46 },
}

local function cobblePathSDF(gx, gz)
  local best = 99.0
  for i = 1, #PATH_SEGS do
    local s = PATH_SEGS[i]
    local d = segDist(gx, gz, s[1], s[2], s[3], s[4]) - s[5]
    if d < best then best = d end
  end
  local wob = (L.fbm2D(gx * 1.6 + 5.2, gz * 1.6 + 1.7, 823) - 0.5) * 0.16
  return best + wob
end

-- Two cohesive tilled farm beds beside Windmill:
--   Upper plot: (3..4, 7..8)
--   Lower plot: (1..3, 10) + (2..3, 11)
local function farmPlotSDF(gx, gz)
  local d1 = roundedBoxSDF(gx, gz, 2.58, 6.58, 4.42, 8.42, 0.18)
  local d2 = roundedBoxSDF(gx, gz, 0.60, 9.58, 3.42, 10.44, 0.16)
  local d3 = roundedBoxSDF(gx, gz, 1.58, 9.60, 3.42, 11.42, 0.16)
  local d = math.min(d1, math.min(d2, d3))
  local wob = (L.valueNoise2D(gx * 2.2, gz * 2.2, 839) - 0.5) * 0.08
  return d + wob
end

-- Mossy forest shade pools & soft building-perimeter ground occlusion
local FOREST_POOLS = {
  -- West conifer grove beside Windmill
  { 0.35, 11.20, 1.75 },
  { 1.15, 12.10, 1.35 },
  -- North-West conifer grove
  { 0.30,  3.10, 1.75 },
  { 1.10,  4.05, 1.25 },
  -- Soft orchard shade beneath Sakura trees
  { 2.00, 12.00, 1.05 },
  { 3.00,  0.15, 1.05 },
  { 9.00,  1.05, 1.05 },
  { 12.10, 2.05, 1.15 },
  { 13.00, 4.05, 1.05 },
}

local BUILDING_BOXES = {
  { 0.0,  8.0,  1.8,  9.8 },  -- Windmill
  { 4.0, 10.0,  5.8, 11.8 },  -- Cottage B SW
  { 7.0, 10.0,  8.8, 11.8 },  -- Cottage A S
  { 1.0,  2.0,  2.8,  3.8 },  -- Cottage B NW
  { 4.0,  0.0,  5.8,  1.8 },  -- Cottage A N
  { 7.0,  1.0,  8.8,  2.8 },  -- Bakery
  { 10.0, 2.0, 11.8,  3.8 },  -- Chapel
  { 11.0, 6.0, 12.8,  7.8 },  -- Cottage A SE
}

local function shadeInfluence(gx, gz)
  local sh = 0.0
  for i = 1, #FOREST_POOLS do
    local p = FOREST_POOLS[i]
    local dx = gx - p[1]
    local dz = gz - p[2]
    local d = math.sqrt(dx * dx + dz * dz) / p[3]
    if d < 1.0 then
      local w = (1.0 - d) * (1.0 - d)
      if w > sh then sh = w end
    end
  end
  for i = 1, #BUILDING_BOXES do
    local b = BUILDING_BOXES[i]
    -- Slight down-right ground contact AO skirt around each building footprint
    local d = roundedBoxSDF(gx - 0.12, gz - 0.06, b[1] - 0.45, b[2] - 0.45, b[3] + 0.55, b[4] + 0.55, 0.25)
    if d < 0.42 then
      local w = math.max(0.0, 1.0 - (d + 0.15) / 0.58) * 0.62
      if w > sh then sh = w end
    end
  end
  return math.min(1.0, sh)
end

-- ============================================================================
-- Surface Material Shaders (Color + Tangent-Space Micro-Normals)
-- ============================================================================

local function cobbleMaterial(gx, gz, isFlagstone)
  local u = gx * 16.0
  local v = gz * 16.0
  local rowH = isFlagstone and 5.2 or 3.4
  local colW = isFlagstone and 6.2 or 4.2
  local row = math.floor(u / rowH)
  local rowF = (u / rowH) - row
  local shift = (row % 2) * (colW * 0.5)
  local colIdx = math.floor((v + shift) / colW)
  local colF = ((v + shift) / colW) - colIdx

  -- Organic subtle per-stone jitter so masonry feels hand-laid, never mechanical
  local h = L.hash(row * 17 + colIdx * 31, colIdx * 13 + row * 7, isFlagstone and 911 or 929) % 100
  local mortarW = isFlagstone and 0.13 or 0.18
  local inMortar = (rowF < mortarW or colF < mortarW)
  local inCorner = (
    (rowF < mortarW + 0.09 and (colF < mortarW + 0.09 or colF > 0.91)) or
    (rowF > 0.90 and (colF < mortarW + 0.09 or colF > 0.91))
  )

  if inMortar then
    -- Subtle moss wisps tucked into occasional flagstone & path joints
    if h < 14 and rowF < mortarW and colF < 0.35 then
      return C.grass_shade, L.packNormal(0.0, 0.80, 0.60)
    end
    return C.stone_mortar, L.packNormal(0.0, 0.66, 0.75)
  end

  if inCorner then
    return C.stone_shade, L.packNormal(0.08, 0.72, 0.69)
  end

  -- Individual stone surface bevel micro-normals (upper-left lit!)
  local nx = (colF - 0.55) * 0.34
  local ny = 0.78 - (rowF - 0.5) * 0.22
  local nz = 0.62
  local col
  if rowF < mortarW + 0.20 and colF < 0.72 then
    col = (h < 48) and C.stone_crown or C.stone_sun
    nx = nx - 0.14
    ny = ny + 0.10
  elseif rowF > 0.80 or colF > 0.84 then
    col = (h < 30) and C.stone_shade or C.stone_mid
    nx = nx + 0.12
    ny = ny - 0.10
  else
    if h < 28 then
      col = C.stone_sun
    elseif h < 74 then
      col = C.stone_light
    else
      col = C.stone_mid
    end
  end
  return col, L.packNormal(nx, ny, nz)
end

local function tilledFarmMaterial(gx, gz)
  -- Continuous 2:1 parallel soil furrows running along +gz (spaced every ~0.285 tiles in gx)
  local furrowFreq = 3.5
  local fVal = (gx * furrowFreq) % 1.0
  local clump = L.hash(math.floor(gx * 12), math.floor(gz * 12), 947) % 100
  local col, nyOff, nxOff
  if fVal < 0.20 then
    col = C.soil_deep
    nxOff, nyOff = 0.12, -0.14
  elseif fVal < 0.38 then
    col = C.soil_dark
    nxOff, nyOff = 0.08, -0.06
  elseif fVal < 0.66 then
    col = (clump < 32) and C.soil_warm or C.soil_mid
    nxOff, nyOff = -0.06, 0.08
  elseif fVal < 0.84 then
    col = (clump < 38) and C.soil_hi or C.soil_warm
    nxOff, nyOff = -0.16, 0.14
  else
    col = C.soil_dark
    nxOff, nyOff = 0.10, -0.06
  end
  return col, L.packNormal(nxOff, 0.76 + nyOff, 0.62)
end

local function meadowMaterial(px, py, gx, gz, shadeVal, riverDist)
  -- Smooth multi-frequency botanical meadow patches (clustered at 2x2 scale for painterly craft)
  local cx = math.floor(px / 2) * 2
  local cy = math.floor(py / 2) * 2
  local cgx, cgz = pixelToGrid(cx, cy)
  local nMacro = L.fbm2D(cgx * 0.42 + 1.3, cgz * 0.42 + 4.7, 311)
  local nMid   = L.fbm2D(cgx * 1.15 + 8.1, cgz * 1.15 + 2.9, 419)
  local micro  = (L.hash(math.floor(px / 2), math.floor(py / 2), 523) % 100) / 100.0

  -- Open sunlit meadow bias around SE/center glades; richer mossy moisture near river & forest
  local sunBias = 0.08 * (1.0 - math.min(1.0, math.abs(gx - 11.2) * 0.22 + math.abs(gz - 8.8) * 0.22))
  local dampBias = (riverDist < 0.65) and (0.14 * (1.0 - riverDist / 0.65)) or 0.0
  local tone = nMacro * 0.56 + nMid * 0.34 + micro * 0.10 + sunBias - shadeVal * 0.46 - dampBias

  -- Subtle ordered 2x2 cluster transition (no grainy static)
  local bayer = (((px % 2) * 2 + (py % 2)) - 1.5) * 0.018
  local v = tone + bayer

  local col
  if v > 0.66 then
    col = C.grass_tip
  elseif v > 0.46 then
    col = C.grass_sun
  elseif v > 0.27 then
    col = C.grass_mid
  elseif v > 0.11 then
    col = C.grass_shade
  else
    col = C.grass_ao
  end

  -- Soft rolling botanical micro-normals over flat ground (128, 227, 207)
  local nx = (nMid - 0.5) * 0.16
  local ny = 0.78 + (nMacro - 0.5) * 0.08
  return col, L.packNormal(nx, ny, 0.62)
end

-- ============================================================================
-- PASS 1: Island Clip Mask, River Mask, River Bed, & Top Meadow/Path/Bank Art
-- ============================================================================

-- Track exact river cutout X span along SW front rim for seamless water cutaway cross-section
local swRiverCut = {}

for py = DIAMOND_Y0, DIAMOND_Y0 + DIAMOND_H - 1 do
  local xl, xr = diamondRowBounds(py)
  if xl then
    for px = xl, xr do
      -- Every pixel on the top floating island diamond belongs to diorama_island_clip.png
      L.px(iClip, px, py, MASK_WHITE)

      local gx, gz = pixelToGrid(px, py)
      local rSdf, rHw, rS, bNxG, bNzG = riverQuery(gx, gz)

      -- Check recessed water level (4px down) to separate open water from visible vertical back-bank!
      local gxUp, gzUp = pixelToGrid(px, py - RIVER_DROP)
      local rSdfUp = riverQuery(gxUp, gzUp)

      local isOpenWater = (rSdf < 0.0) and (rSdfUp < 0.0)
      local isBackBank  = (rSdf < 0.0) and (not isOpenWater)

      -- Record SW front rim river opening (within 2px of SW cliff rim)
      local rimY = frontRimY(px)
      if px <= 255 and rimY and py >= rimY - 1 and rSdf < 0.0 then
        swRiverCut[px] = true
      end

      -- Paint diorama_river_bed.png across open water + 3px margin under banks (zero UV-offset gaps!)
      if rSdf < 0.24 or rSdfUp < 0.24 then
        local depthDist = -math.min(rSdf, rSdfUp) -- 0 at bank edge, ~0.88 at river centerline
        local depthNorm = math.max(0.0, math.min(1.0, depthDist / math.max(0.35, rHw)))
        local bedNoise = L.fbm2D(gx * 1.85 + 2.4, gz * 1.85 + 6.1, 607)
        local pebH = L.hash(math.floor(px / 2), math.floor(py / 2), 619) % 100
        local flowBand = math.sin((gx * 2.2 - gz * 1.8) + bedNoise * 2.5) * 0.08
        local dVal = depthNorm + (bedNoise - 0.5) * 0.22 + flowBand

        local bedCol
        if dVal < 0.16 then
          -- Warm golden-sand shallow shoal along curved inner banks
          bedCol = (bedNoise > 0.52) and C.plaster_mid or C.stone_light
        elseif dVal < 0.30 then
          -- Sunlit sandy-turquoise shallows with occasional submerged mossy creek pebble
          if pebH < 10 then
            bedCol = C.stone_shade
          elseif pebH < 18 then
            bedCol = C.pine_shade
          else
            bedCol = ((px + py) % 2 == 0 and dVal < 0.22) and C.stone_light or C.water_bright
          end
        elseif dVal < 0.54 then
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
        -- Smooth curved river cutout: transparent in ground_day, white in river_mask!
        L.px(rMask, px, py, MASK_WHITE)
        L.px(gndImg, px, py, L.TRANSPARENT)
        L.px(normImg, px, py, L.TRANSPARENT)

      elseif isBackBank then
        -- Curved exposed 4-5px vertical earthen clay & stone riverbank wall!
        local bankDy = 0
        for k = 1, RIVER_DROP do
          local sK = riverSDFAtPixel(px, py - k)
          if sK < 0.0 then
            bankDy = k
          else
            break
          end
        end
        -- Sunward bias: bank facing SW/South receives warm sun; bank facing SE/East is cooler
        local bankScreenNx = (bNxG - bNzG) * 0.707
        local bankSun = (bankScreenNx < 0.15)
        local bHash = L.hash(math.floor(px / 2), py, 641) % 100
        local grassHang = (L.hash(px, 13, 647) % 100 < 34) and 1 or 0

        local col, nCol
        if bankDy == 0 or (bankDy == 1 and grassHang == 1) then
          -- Overhanging mossy meadow lip drooping gently over the earthen drop
          col = bankSun and ((bHash < 45) and C.grass_mid or C.grass_shade) or C.grass_ao
          nCol = L.packNormal(-bankScreenNx * 0.25, 0.62, 0.74)
        elseif bankDy <= 2 then
          -- Exposed warm clay-earth upper bank with scattered embedded bank stones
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
          -- Damp dark waterline earth base meeting recessed river surface
          col = (bHash < 30) and C.soil_deep or C.soil_dark
          nCol = L.packNormal(-bankScreenNx * 0.56, -0.06, 0.82)
        end
        L.px(gndImg, px, py, col)
        L.px(normImg, px, py, nCol)

      else
        -- Solid land surface: Flagstone Square -> Cobble Paths -> Farm Beds -> Organic Meadow
        local dFlag = flagstoneSDF(gx, gz)
        local dPath = cobblePathSDF(gx, gz)
        local dFarm = farmPlotSDF(gx, gz)
        local shVal = shadeInfluence(gx, gz)

        local col, nCol
        if dFlag < 0.0 then
          col, nCol = cobbleMaterial(gx, gz, true)
        elseif dPath < 0.0 then
          col, nCol = cobbleMaterial(gx, gz, false)
        elseif dPath < 0.09 or dFlag < 0.09 then
          -- Organic stone curb / mossy verge along paths (with occasional grass blades peeking over!)
          local edgeH = L.hash(px, py, 853) % 100
          if edgeH < 44 then
            col = C.stone_mortar
            nCol = L.packNormal(0.0, 0.70, 0.71)
          elseif edgeH < 72 then
            col = C.grass_shade
            nCol = L.NORM_GROUND
          else
            col, nCol = meadowMaterial(px, py, gx, gz, shVal, rSdf)
          end
        elseif dFarm < 0.0 then
          col, nCol = tilledFarmMaterial(gx, gz)
        elseif dFarm < 0.08 then
          col = C.grass_shade
          nCol = L.packNormal(0.0, 0.74, 0.67)
        else
          col, nCol = meadowMaterial(px, py, gx, gz, shVal, rSdf)
          -- Foreground mossy overhanging grass bank bevel right along the river lip
          if rSdf < 0.14 then
            local lipH = L.hash(math.floor(px / 2), py, 877) % 100
            if rSdf < 0.05 then
              col = (lipH < 45) and C.grass_ao or C.grass_shade
              nCol = L.packNormal(0.0, 0.62, 0.78)
            elseif lipH < 52 then
              col = C.grass_shade
            end
          end
        end

        L.px(gndImg, px, py, col)
        L.px(normImg, px, py, nCol)
      end
    end
  end
end

-- ============================================================================
-- PASS 2: Hand-Scattered Botanical Micro-Details, Farm Crops, & River Stones
-- ============================================================================

local function isCleanMeadowPixel(px, py)
  if not inIslandTop(px, py) then return false end
  if not L.isOpaque(L.getPx(gndImg, px, py)) then return false end
  local gx, gz = pixelToGrid(px, py)
  if riverQuery(gx, gz) < 0.22 then return false end
  if flagstoneSDF(gx, gz) < 0.14 then return false end
  if cobblePathSDF(gx, gz) < 0.14 then return false end
  if farmPlotSDF(gx, gz) < 0.14 then return false end
  return true
end

-- 2a. Clustered 2-3px grass blade tufts, clover patches, & sunlit cream daisies on meadow
for gz = 0, 13 do
  for gx = 0, 13 do
    for sub = 1, 3 do
      local jx = ((L.hash(gx * 7 + sub, gz * 13, 1201) % 100) / 100.0 - 0.5) * 0.85
      local jz = ((L.hash(gx * 11, gz * 5 + sub, 1213) % 100) / 100.0 - 0.5) * 0.85
      local pxF, pyF = gridToPixel(gx + jx, gz + jz)
      local px, py = math.floor(pxF + 0.5), math.floor(pyF + 0.5)
      if isCleanMeadowPixel(px, py) and isCleanMeadowPixel(px + 1, py) then
        local kind = L.hash(px, py, 1229) % 100
        if kind < 48 then
          -- Lush 3px meadow grass blade tuft
          local shade = shadeInfluence(gx + jx, gz + jz)
          local baseC = (shade > 0.35) and C.grass_ao or C.grass_shade
          local tipC  = (shade > 0.35) and C.grass_mid or ((kind < 22) and C.grass_tip or C.grass_sun)
          L.px(gndImg, px,     py,     baseC)
          L.px(gndImg, px + 1, py,     baseC)
          L.px(gndImg, px,     py - 1, tipC)
          L.px(normImg, px,     py - 1, L.packNormal(-0.18, 0.84, 0.51))
          L.px(normImg, px + 1, py,     L.packNormal(0.12, 0.76, 0.64))
        elseif kind < 64 then
          -- Tiny mossy clover cluster
          L.px(gndImg, px,     py,     C.crop_deep)
          L.px(gndImg, px + 1, py,     C.crop_bright)
          L.px(gndImg, px + 1, py - 1, C.crop_deep)
          L.px(normImg, px + 1, py - 1, L.packNormal(-0.10, 0.85, 0.52))
        elseif kind < 73 and shadeInfluence(gx + jx, gz + jz) < 0.25 then
          -- Sunlit cream-and-gold daisy cluster (connected 4px cluster, zero strays)
          L.px(gndImg, px,     py,     C.paper_ivory)
          L.px(gndImg, px + 1, py,     C.ochre_light)
          L.px(gndImg, px + 2, py,     C.paper_ivory)
          L.px(gndImg, px + 1, py - 1, C.paper_ivory)
          L.px(normImg, px + 1, py - 1, L.packNormal(-0.08, 0.88, 0.47))
        end
      end
    end
  end
end

-- 2b. Fallen pink sakura petal pairs drifted organically around our 5 sakura trees
local SAKURA_SPOTS = {
  { 2.0, 12.0 },
  { 3.0,  0.2 },
  { 9.0,  1.1 },
  { 12.0, 2.1 },
  { 13.0, 4.1 },
}
for idx, sp in ipairs(SAKURA_SPOTS) do
  for k = 1, 7 do
    local ang = ((L.hash(idx * 19, k * 31, 1301) % 360) * math.pi) / 180.0
    local rad = 0.45 + ((L.hash(k * 23, idx * 17, 1307) % 100) / 100.0) * 0.95
    local gx = sp[1] + math.cos(ang) * rad
    local gz = sp[2] + math.sin(ang) * rad
    local pxF, pyF = gridToPixel(gx, gz)
    local px, py = math.floor(pxF + 0.5), math.floor(pyF + 0.5)
    if inIslandTop(px, py) and inIslandTop(px + 1, py) and L.isOpaque(L.getPx(gndImg, px, py)) then
      local rSdf = riverQuery(gx, gz)
      if rSdf > 0.15 then
        L.px(gndImg, px,     py, C.sakura_hi)
        L.px(gndImg, px + 1, py, C.sakura_light)
        if k % 3 == 0 and L.isOpaque(L.getPx(gndImg, px, py + 1)) then
          L.px(gndImg, px, py + 1, C.sakura_mid)
        end
      end
    end
  end
end

-- 2c. Mossy creek boulders & grass tufts tucked naturally along riverbank margins
for i = 1, #RIVER_SEGS, 3 do
  local seg = RIVER_SEGS[i]
  for side = -1, 1, 2 do
    local len = math.sqrt(seg.vx * seg.vx + seg.vz * seg.vz)
    if len > 1e-4 then
      local nx = (-seg.vz / len) * side
      local nz = (seg.vx / len) * side
      local gx = seg.ax + nx * (seg.aw + 0.12)
      local gz = seg.az + nz * (seg.aw + 0.12)
      -- Keep bridge abutments clean
      if not (gx > 4.4 and gx < 6.6 and gz > 4.2 and gz < 6.8) then
        local pxF, pyF = gridToPixel(gx, gz)
        local px, py = math.floor(pxF + 0.5), math.floor(pyF + 0.5)
        local h = L.hash(i * 13, side + 5, 1361) % 100
        if h < 42 and inIslandTop(px, py) and L.isOpaque(L.getPx(gndImg, px, py)) and L.isOpaque(L.getPx(gndImg, px + 2, py)) then
          -- Smooth rounded riverbank boulder (4x3 pebble cluster)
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
end

-- 2d. Plump miniature farm crops planted cleanly into our seamless tilled beds
local FARM_CROPS = {
  { 3,  7, 0 }, { 4,  7, 1 }, { 3,  8, 2 }, { 4,  8, 0 },
  { 1, 10, 0 }, { 2, 10, 1 }, { 3, 10, 0 }, { 2, 11, 2 }, { 3, 11, 1 },
}

local function stampCabbage(cx, cy)
  L.px(gndImg, cx - 1, cy + 1, C.soil_deep)
  L.px(gndImg, cx,     cy + 1, C.pine_deep)
  L.px(gndImg, cx + 1, cy + 1, C.soil_deep)
  L.px(gndImg, cx - 1, cy,     C.crop_bright)
  L.px(gndImg, cx,     cy,     C.crop_deep)
  L.px(gndImg, cx + 1, cy,     C.pine_shade)
  L.px(gndImg, cx - 1, cy - 1, C.grass_tip)
  L.px(gndImg, cx,     cy - 1, C.crop_bright)
  L.px(gndImg, cx + 1, cy - 1, C.crop_deep)
  L.px(gndImg, cx,     cy - 2, C.grass_tip)
  L.px(normImg, cx - 1, cy - 1, L.packNormal(-0.42, 0.72, 0.55))
  L.px(normImg, cx,     cy - 2, L.packNormal(0.0,  0.90, 0.44))
  L.px(normImg, cx + 1, cy - 1, L.packNormal(0.42, 0.64, 0.64))
  L.px(normImg, cx,     cy,     L.packNormal(0.0,  0.50, 0.86))
end

local function stampHerb(cx, cy, fHi, fMid)
  L.px(gndImg, cx - 1, cy + 1, C.pine_deep)
  L.px(gndImg, cx,     cy + 1, C.crop_deep)
  L.px(gndImg, cx + 1, cy + 1, C.pine_deep)
  L.px(gndImg, cx - 1, cy,     C.crop_bright)
  L.px(gndImg, cx,     cy,     C.crop_deep)
  L.px(gndImg, cx + 1, cy,     C.crop_deep)
  L.px(gndImg, cx,     cy - 1, fHi)
  L.px(gndImg, cx + 1, cy - 1, fMid)
  L.px(normImg, cx,     cy - 1, L.packNormal(-0.18, 0.84, 0.51))
  L.px(normImg, cx + 1, cy - 1, L.packNormal(0.24,  0.80, 0.55))
end

local function stampSprout(cx, cy)
  L.px(gndImg, cx,     cy,     C.crop_deep)
  L.px(gndImg, cx - 1, cy - 1, C.grass_tip)
  L.px(gndImg, cx + 1, cy - 1, C.crop_bright)
  L.px(normImg, cx - 1, cy - 1, L.packNormal(-0.30, 0.80, 0.52))
  L.px(normImg, cx + 1, cy - 1, L.packNormal(0.30,  0.80, 0.52))
end

for _, fc in ipairs(FARM_CROPS) do
  local cellX, cellZ, cropType = fc[1], fc[2], fc[3]
  local oxF, oyF = gridToPixel(cellX, cellZ)
  local ox, oy = math.floor(oxF + 0.5), math.floor(oyF + 0.5)
  local offsets = {
    {  0, -4 }, { -4, -2 }, {  4, -2 },
    { -8,  0 }, {  0,  0 }, {  8,  0 },
    { -4,  2 }, {  4,  2 }, {  0,  4 },
  }
  for k, off in ipairs(offsets) do
    local cx, cy = ox + off[1], oy + off[2]
    if inIslandTop(cx, cy) and L.isOpaque(L.getPx(gndImg, cx, cy)) then
      if cropType == 0 then
        stampCabbage(cx, cy)
      elseif cropType == 1 then
        local fHi  = (k % 3 == 0) and C.paper_ivory or ((k % 2 == 0) and C.ochre_light or C.sakura_hi)
        local fMid = (k % 3 == 0) and C.ochre_light or ((k % 2 == 0) and C.emit_gold or C.sakura_mid)
        stampHerb(cx, cy, fHi, fMid)
      else
        stampSprout(cx, cy)
      end
    end
  end
end

-- ============================================================================
-- PASS 3: Sculptural 22px Floating Cutaway Slab Cliff Edges + River Slice
-- ============================================================================

-- Determine continuous SW river outlet X range cleanly
local riverMinX, riverMaxX = 999, -1
for x = 32, 255 do
  if swRiverCut[x] then
    if x < riverMinX then riverMinX = x end
    if x > riverMaxX then riverMaxX = x end
  end
end

-- Helper: rich layered cocoa soil cutaway strata (with tiny pebbles & dark root tendrils)
local function cutawaySoilPixel(px, dy, sunlit)
  local wave = math.floor(math.sin(px * 0.085) * 1.4 + (L.valueNoise2D(px * 0.14, 2.7, sunlit and 1409 or 1423) - 0.5) * 2.2)
  local d = dy + wave
  local h = L.hash(math.floor(px / 2), dy, sunlit and 1433 or 1447) % 100
  local pebbleH = L.hash(px, dy, sunlit and 1451 or 1459) % 100

  -- Occasional tiny pale embedded stone pebble in mid soil strata
  if dy >= 6 and dy <= 16 and pebbleH < 3 then
    return sunlit and C.stone_mid or C.stone_shade,
           L.packNormal(sunlit and -0.52 or 0.52, 0.24, 0.82)
  end

  -- Delicate dark soil root tendrils dangling just beneath turf overhang
  if dy >= 4 and dy <= 8 and (px % 19 == 3 or px % 27 == 11) and h < 62 then
    return C.soil_deep, sunlit and L.NORM_WALL_SW or L.NORM_WALL_SE
  end

  local bumpY = ((L.valueNoise2D(px * 0.22, dy * 0.35, 1471) - 0.5) * 0.22)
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

-- Helper: dressed weathered pale limestone ashlar retaining wall (SW West/Farm half)
local function cutawayAshlarPixel(px, dy)
  -- 4 staggered architectural courses inside dy = 1..14
  -- Course 0: dy 1..3, mortar dy 4
  -- Course 1: dy 5..7, mortar dy 8
  -- Course 2: dy 9..11, mortar dy 12
  -- Course 3: dy 13..14
  if dy == 4 or dy == 8 or dy == 12 then
    -- Delicate green moss wisps tucked into 4-5 mortar joints!
    local mh = L.hash(math.floor(px / 3), dy, 1511) % 100
    if mh < 11 then
      return (mh < 5) and C.grass_shade or C.pine_mid, L.packNormal(-0.58, 0.14, 0.80)
    end
    return C.stone_mortar, L.packNormal(-0.56, -0.18, 0.81)
  end

  local course = (dy <= 3) and 0 or ((dy <= 7) and 1 or ((dy <= 11) and 2 or 3))
  local blockW = (course % 2 == 0) and 12 or 10
  local shift  = (course % 2) * 5 + (course == 2 and 3 or 0)
  local localX = (px - 32 + shift)
  local bx     = localX % blockW
  local bIdx   = math.floor(localX / blockW)

  if bx == 0 then
    -- Vertical mortar seam (with occasional tiny moss speck at top joint)
    local mh = L.hash(bIdx * 13, course * 19, 1523) % 100
    if mh < 12 and (dy == 1 or dy == 5) then
      return C.grass_shade, L.packNormal(-0.58, 0.08, 0.81)
    end
    return C.stone_mortar, L.packNormal(-0.46, 0.0, 0.89)
  end

  local h = L.hash(bIdx * 17 + course * 29, course * 11, 1531) % 100
  local isTop = (dy == 1 or dy == 5 or dy == 9 or dy == 13)
  local isBot = (dy == 3 or dy == 7 or dy == 11 or dy == 14)

  local col, nCol
  if isTop then
    col = (h < 52) and C.stone_crown or C.stone_sun
    nCol = L.packNormal(-0.56, 0.28, 0.78)
  elseif isBot then
    col = (h < 38) and C.stone_mid or C.stone_light
    nCol = L.packNormal(-0.58, -0.22, 0.78)
  else
    if bx == 1 then
      col = C.stone_sun
      nCol = L.packNormal(-0.70, 0.06, 0.71)
    elseif bx == blockW - 1 then
      col = C.stone_mid
      nCol = L.packNormal(-0.50, -0.04, 0.86)
    else
      if h < 34 then
        col = C.stone_sun
      elseif h < 78 then
        col = C.stone_light
      else
        col = C.stone_mid
      end
      nCol = L.NORM_WALL_SW
    end
  end
  return col, nCol
end

-- Draw full SW front cutaway rim (x = 32..255) & SE front cutaway rim (x = 256..479)
for px = 32, 479 do
  local yTop = frontRimY(px)
  local isSW = (px <= 255)
  local isLimestone = isSW and (px <= 143) -- West/Farm half gx = 0..6
  local isRiverMouth = isSW and (px >= riverMinX and px <= riverMaxX)

  -- Irregular lush overhanging turf depth (2..4px jagged organic grass fringe)
  local turfDip = 2 + (L.hash(math.floor(px / 2), 37, 1601) % 3)
  if (px % 7 == 2) then turfDip = math.min(4, turfDip + 1) end

  for dy = 0, CLIFF_H do
    local py = yTop + dy
    local col, nCol

    if dy == CLIFF_H then
      -- Crisp 1px #3B2820 warm espresso bottom slab outline
      col = C.ink
      nCol = isSW and L.NORM_WALL_SW or L.NORM_WALL_SE

    elseif px == 32 or px == 479 then
      -- Crisp 1px outer left/right vertical slab ink edge
      col = C.ink
      nCol = isSW and L.NORM_WALL_SW or L.NORM_WALL_SE

    elseif px == 255 and dy >= 1 then
      -- Crisp vertical center front V-corner espresso seam
      col = C.ink
      nCol = L.packNormal(0.0, 0.0, 1.0)

    elseif isRiverMouth then
      -- Front River Outlet Cutaway Cross-Section (recessed 4px matching water level!)
      if px == riverMinX or px == riverMaxX then
        -- Crisp exposed earthen bank cheek dropping from meadow grass to waterline & riverbed
        if dy == 0 then
          col = C.grass_shade
          nCol = L.packNormal(-0.42, 0.55, 0.72)
        elseif dy <= 2 then
          col = C.soil_warm
          nCol = L.NORM_WALL_SW
        elseif dy <= 4 then
          col = C.soil_mid
          nCol = L.NORM_WALL_SW
        elseif dy <= 17 then
          col = C.soil_dark
          nCol = L.NORM_WALL_SW
        else
          col = C.soil_deep
          nCol = L.NORM_WALL_SW
        end
      elseif dy < RIVER_DROP then
        -- Recessed open water surface extending seamlessly to the front meniscus lip!
        col = L.TRANSPARENT
        nCol = L.TRANSPARENT
        L.px(rMask, px, py, MASK_WHITE)
        L.px(iClip, px, py, MASK_WHITE)
        local fracC = math.abs((px - 0.5 * (riverMinX + riverMaxX)) / math.max(1.0, 0.5 * (riverMaxX - riverMinX)))
        local bCol
        if fracC > 0.76 then
          bCol = C.water_bright
        elseif fracC > 0.44 then
          bCol = C.water_sun
        elseif fracC > 0.20 then
          bCol = C.water_mid
        else
          bCol = C.water_deep
        end
        L.px(bedImg, px, py, bCol)
      else
        local wdy = dy - RIVER_DROP
        local localW = px - riverMinX
        local shimmer = (localW % 7 == 2 or localW % 7 == 3 or localW % 11 == 5)
        local peb = L.hash(px, dy, 1657) % 100
        if wdy == 0 then
          col = C.water_foam
          nCol = L.packNormal(-0.32, 0.65, 0.69)
        elseif wdy <= 3 then
          col = (shimmer and wdy <= 2) and C.water_foam or C.water_bright
          nCol = L.packNormal(-0.56, 0.16, 0.81)
        elseif wdy <= 8 then
          col = (shimmer and wdy % 2 == 0) and C.water_bright or C.water_sun
          nCol = L.NORM_WALL_SW
        elseif wdy <= 11 then
          col = (shimmer and wdy == 10) and C.water_sun or C.water_mid
          nCol = L.NORM_WALL_SW
        elseif wdy <= 13 then
          -- Submerged creek pebbles resting on the cutaway riverbed!
          if peb < 18 then
            col = (peb < 9) and C.stone_mid or C.stone_shade
          else
            col = C.water_deep
          end
          nCol = L.NORM_WALL_SW
        elseif wdy <= 15 then
          col = C.soil_dark
          nCol = L.NORM_WALL_SW
        else
          col = C.soil_deep
          nCol = L.NORM_WALL_SW
        end
      end

    elseif isLimestone then
      -- Dressed Weathered Pale Limestone Ashlar Retaining Wall + Cocoa Earth Footing
      if dy == 0 then
        -- Tiny overhanging turf & top stone coping seam
        col = (px % 5 == 0) and C.grass_shade or C.ink_sepia
        nCol = L.packNormal(-0.42, 0.56, 0.71)
      elseif dy <= 14 then
        col, nCol = cutawayAshlarPixel(px, dy)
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
      -- Lush Overhanging Mossy Turf Fringe + Organic Layered Cocoa Soil Strata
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
        col = isSW and C.soil_dark or C.soil_deep -- crisp turf overhang contact shadow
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

-- Crisp 1px warm espresso ink outer edge along the NW & NE upper diamond rims
-- (strictly OUTSIDE the top meadow pixels so island_clip stays pure top surface!)
for py = DIAMOND_Y0, DIAMOND_Y0 + 111 do
  local xl, xr = diamondRowBounds(py)
  if xl then
    -- Left NW edge (skip where river enters cleanly)
    local gxL, gzL = pixelToGrid(xl, py)
    if riverQuery(gxL, gzL) >= -0.02 then
      L.px(gndImg, xl - 1, py, C.ink)
      L.px(normImg, xl - 1, py, L.NORM_GROUND)
    end
    -- Right NE edge
    L.px(gndImg, xr + 1, py, C.ink)
    L.px(normImg, xr + 1, py, L.NORM_GROUND)
  end
end
-- Top North apex 4px ink crown
for px = 254, 257 do
  L.px(gndImg, px, DIAMOND_Y0 - 1, C.ink)
  L.px(normImg, px, DIAMOND_Y0 - 1, L.NORM_GROUND)
end

-- Final normal-map alpha synchronization pass (guarantees 100% alpha match to ground_day!)
L.syncNormalMap(gndImg, nil, normImg, 0, 0, W - 1, H - 1, L.NORM_GROUND, L.NORM_GROUND)

-- ============================================================================
-- Save Native .aseprite & Export All 5 Crisp PNGs
-- ============================================================================

local aseOut = app.fs.joinPath(root, "aseprite", "iso", "diorama_canvas.aseprite")
local tileDir = app.fs.joinPath(root, "godot", "assets", "iso", "tiles")

app.fs.makeAllDirectories(app.fs.filePath(aseOut))
app.fs.makeAllDirectories(tileDir)
spr:saveCopyAs(aseOut)

L.exportLayerPNG(spr, "ground_day",    app.fs.joinPath(tileDir, "diorama_ground_day.png"))
L.exportLayerPNG(spr, "river_bed",     app.fs.joinPath(tileDir, "diorama_river_bed.png"))
L.exportLayerPNG(spr, "river_mask",    app.fs.joinPath(tileDir, "diorama_river_mask.png"))
L.exportLayerPNG(spr, "island_clip",   app.fs.joinPath(tileDir, "diorama_island_clip.png"))
L.exportLayerPNG(spr, "ground_normal", app.fs.joinPath(tileDir, "diorama_ground_n.png"))

spr:close()
print("Built diorama_canvas: ground_day + river_bed + river_mask + island_clip + ground_n (512x320)")
