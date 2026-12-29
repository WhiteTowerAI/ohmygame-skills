-- Generates Afterbloom Step 9A / 14G Museum-Grade Continuous Painterly 96x96 4-Biome
-- Sloped Continent Slab Plates across ALL 4 camera rotations (rot_index = 0, 1, 2, 3),
-- sliced cleanly into frustum-culled 4x3 (768 x 560) Native Aseprite chunk plates
-- (3072 x 1680 total continuous canvas per rotation).
--
-- Brings the exact hand-painted Rivervale + Reedlight Studio Ghibli craft of
-- valley_slab_28 to the full 96x96 4-biome sloped continent at EVERY camera angle:
--   - Exact vertex projection matching IsoGridMath (WORLD_ORIGIN = -1536, -840;
--     SLOPE_STEP_PX = 8; h=0 -> +8px dry canyon ravines, h=1 -> 0px, h=2..8 -> -8..-56px)
--   - Smooth domain-warped multi-biome blending sampled in logical (lu, lv) space
--     (ZERO diamond zig-zag borders, identical curved coastlines/rivers across all 4 angles!)
--   - Silky-smooth continuous 2D Euclidean SDF curved river & braided Delta carving
--     recessed RIVER_DROP = 4px below overhanging biome lips, with exposed sunlit/shaded
--     curved bank walls facing the active camera, sparkling #EDF9FA foam meniscus,
--     textured turquoise river_bed, and exact binary white river_mask
--   - Soaring Stone Canyon h=1..8 sloped hills with true Studio Ghibli upper-left
--     directional lighting in active camera space, continuous horizontal sedimentary
--     contour strata, and deep shadowed V-ravine chasms
--   - Rich sculptural CLIFF_H = 22 floating-island cutaway rim along outer SW & SE edges
--     with biome-matched overhang lips, layered strata, and translucent turquoise water
--     cross-sections at every Delta river outlet
--   - Strictly locked to aseprite/palettes/afterbloom_iso_paper.gpl (96 colors),
--     binary alpha 0/255, zero #000000/#FFFFFF, zero Mayor Crimson #C63F35,
--     valid +Y UP tangent-space normal maps (alpha 1:1 matching ground), 0 stray pixels!
--
-- Optional CLI filter: --script-param rots=1,2,3 (default: 0,1,2,3)
-- Input:
--   godot/assets/data/continent_layout.json
-- Outputs:
--   rot 0 (untouched backward-compatible):
--     aseprite/iso/continent_slab_c{tx}_{ty}.aseprite
--     godot/assets/iso/tiles/continent_chunks/continent_slab_c{tx}_{ty}_{ground,ground_n,river_bed,river_mask}.png
--   rot 1..3:
--     aseprite/iso/continent_slab_r{rot}_c{tx}_{ty}.aseprite
--     godot/assets/iso/tiles/continent_chunks/continent_slab_r{rot}_c{tx}_{ty}_{ground,ground_n,river_bed,river_mask}.png
--   Manifest:
--     godot/assets/iso/tiles/continent_chunks/continent_slab_manifest.json ("plates" = rot 0 + "rotations": {"0".."3"})

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local MASK_WHITE     = app.pixelColor.rgba(255, 255, 255, 255)
local TRANSPARENT    = L.TRANSPARENT
local WORLD_ORIGIN_X = -1536
local WORLD_ORIGIN_Y = -840
local CANVAS_W       = 3072
local CANVAS_H       = 1680
local PLATE_W        = 768
local PLATE_H        = 560
local PLATE_COLS     = 4
local PLATE_ROWS     = 3
local CLIFF_H        = 22
local RIVER_DROP     = 4
local SLOPE_RELIEF   = 0.54

local atlantic = app.params and app.params.atlantic == "1"
local layoutPath = app.fs.joinPath(root, "godot", "assets", "data", atlantic and "atlantic_layout.json" or "continent_layout.json")
local aseDir     = app.fs.joinPath(root, "aseprite", "iso", atlantic and "atlantic" or "")
local chunkDir   = app.fs.joinPath(root, "godot", "assets", "iso", "tiles", atlantic and "atlantic" or "continent_chunks")

local floor = math.floor
local ceil  = math.ceil
local min   = math.min
local max   = math.max
local abs   = math.abs
local sqrt  = math.sqrt
local sin   = math.sin

local tStart = os.clock()

-- ============================================================================
-- 1. Fast Deterministic Permutation Hash & Smooth Value Noise (Lua 5.3 Speed)
-- ============================================================================

local PERM = {}
do
  local p = {}
  for i = 0, 255 do p[i] = i end
  local s = 42096
  for i = 255, 1, -1 do
    s = (s * 1103515245 + 12345) % 2147483648
    local j = s % (i + 1)
    p[i], p[j] = p[j], p[i]
  end
  for i = 0, 511 do
    PERM[i] = p[i % 256]
  end
end

local function fastHash256(ix, iy, seed)
  local x = ix % 256
  if x < 0 then x = x + 256 end
  local y = iy % 256
  if y < 0 then y = y + 256 end
  local s = seed % 256
  return PERM[PERM[x] + y] ~ s
end

local function fastHash100(ix, iy, seed)
  return (fastHash256(ix, iy, seed) * 39 + (ix * 13 + iy * 29 + seed) % 100) % 100
end

local function fastNoise2D(x, y, seed)
  local xi = floor(x)
  local yi = floor(y)
  local xf = x - xi
  local yf = y - yi
  local sx = xf * xf * (3.0 - 2.0 * xf)
  local sy = yf * yf * (3.0 - 2.0 * yf)
  local x0 = xi % 256; if x0 < 0 then x0 = x0 + 256 end
  local y0 = yi % 256; if y0 < 0 then y0 = y0 + 256 end
  local x1 = (x0 + 1) % 256
  local y1 = (y0 + 1) % 256
  local sd = seed % 256
  local h00 = (PERM[PERM[x0] + y0] ~ sd) * 0.003921568627
  local h10 = (PERM[PERM[x1] + y0] ~ sd) * 0.003921568627
  local h01 = (PERM[PERM[x0] + y1] ~ sd) * 0.003921568627
  local h11 = (PERM[PERM[x1] + y1] ~ sd) * 0.003921568627
  local nx0 = h00 + (h10 - h00) * sx
  local nx1 = h01 + (h11 - h01) * sx
  return nx0 + (nx1 - nx0) * sy
end

local function fastFbm2D(x, y, seed)
  local v1 = fastNoise2D(x, y, seed)
  local v2 = fastNoise2D(x * 2.03 + 13.7, y * 2.03 + 7.1, seed + 53)
  local v3 = fastNoise2D(x * 4.07 + 29.3, y * 4.07 + 19.9, seed + 109)
  return v1 * 0.56 + v2 * 0.30 + v3 * 0.14
end

local function fastFbm2Oct(x, y, seed)
  local v1 = fastNoise2D(x, y, seed)
  local v2 = fastNoise2D(x * 2.05 + 11.3, y * 2.05 + 5.9, seed + 67)
  return v1 * 0.65 + v2 * 0.35
end

-- ============================================================================
-- 2. Pure-Lua Parser for godot/assets/data/continent_layout.json
-- ============================================================================

local function parseIntField(text, key, defaultVal)
  local v = text:match('"' .. key .. '"%s*:%s*(-?%d+)')
  return v and tonumber(v) or defaultVal
end

local function parseIntArray(text, key)
  local _, sPos = text:find('"' .. key .. '"%s*:%s*%[')
  if not sPos then
    error('Missing integer array "' .. key .. '" in continent_layout.json')
  end
  local ePos = text:find("%]", sPos + 1)
  if not ePos then
    error('Unterminated array "' .. key .. '" in continent_layout.json')
  end
  local slice = text:sub(sPos + 1, ePos - 1)
  local out = {}
  local k = 0
  for num in slice:gmatch("-?%d+") do
    k = k + 1
    out[k] = tonumber(num)
  end
  return out
end

local function parseStringArray(text, key)
  local _, sPos = text:find('"' .. key .. '"%s*:%s*%[')
  if not sPos then
    error('Missing string array "' .. key .. '" in continent_layout.json')
  end
  local ePos = text:find("%]", sPos + 1)
  if not ePos then
    error('Unterminated string array "' .. key .. '" in continent_layout.json')
  end
  local slice = text:sub(sPos + 1, ePos - 1)
  local out = {}
  local k = 0
  for tok in slice:gmatch('"([^"]*)"') do
    k = k + 1
    out[k] = tok
  end
  return out
end

local function loadContinentLayout(path)
  local fh = io.open(path, "r")
  if not fh then
    error("Cannot open continent_layout.json: " .. tostring(path))
  end
  local text = fh:read("*a")
  fh:close()

  local gw = parseIntField(text, "grid_w", 96)
  local gh = parseIntField(text, "grid_h", 96)
  local sd = parseIntField(text, "seed", 42096)
  local biomes = parseIntArray(text, "biomes")
  local terrain = parseStringArray(text, "terrain")
  local cornerHeights = parseIntArray(text, "corner_heights")

  if (not atlantic and gw ~= 96) or gw ~= gh or gw % 24 ~= 0 then
    error(string.format("Expected square continent layout, got %dx%d", gw, gh))
  end
  if #biomes ~= gw * gh then
    error("biomes length mismatch: " .. tostring(#biomes))
  end
  if #terrain ~= gw * gh then
    error("terrain length mismatch: " .. tostring(#terrain))
  end
  if #cornerHeights ~= (gw + 1) * (gh + 1) then
    error("corner_heights length mismatch: " .. tostring(#cornerHeights))
  end
  return {
    grid_w = gw,
    grid_h = gh,
    seed = sd,
    biomes = biomes,
    terrain = terrain,
    corner_heights = cornerHeights,
  }
end

local LAYOUT = loadContinentLayout(layoutPath)
local GW = LAYOUT.grid_w  -- 96
local GH = LAYOUT.grid_h  -- 96
if atlantic then
  WORLD_ORIGIN_X, WORLD_ORIGIN_Y = -GW*16, -GH*8-72
  CANVAS_W, CANVAS_H = GW*32, GH*16+144
  PLATE_H = 524
  PLATE_COLS, PLATE_ROWS = CANVAS_W // PLATE_W, CANVAS_H // PLATE_H
  assert(CANVAS_W % PLATE_W == 0 and CANVAS_H % PLATE_H == 0)
end
local VW = GW + 1         -- 97
local VH = GH + 1         -- 97
local BIOMES = LAYOUT.biomes
local TERRAIN = LAYOUT.terrain
local RAW_CH = LAYOUT.corner_heights

-- Decode boolean river / ravine masks (supports both short codes and full strings)
local IS_RIVER  = {}
local IS_RAVINE = {}
for i = 1, GW * GH do
  local t = TERRAIN[i]
  IS_RIVER[i]  = (t == "W" or t == "river")
  IS_RAVINE[i] = (t == "V" or t == "ravine")
end

-- ============================================================================
-- 3. Surface Height Mesh (Smooth h=1 River Terraces, True h=0 Dry Ravines, h=1..8 Hills)
-- ============================================================================
-- Lifting ONLY river-locked h=0 vertices to h=1 removes integer tile staircases
-- around rivers so our smooth continuous 2D Euclidean SDF can carve silky
-- valley_slab_28-grade RIVER_DROP=4 curved channels while dry Stone Canyon
-- V-ravines stay at true h=0 (+8px drop) and every hill stays 100% locked!

local SURF_H = {}
do
  local touchesRavine = {}
  local touchesRiver  = {}
  for i = 1, VW * VH do
    SURF_H[i] = RAW_CH[i]
    touchesRavine[i] = false
    touchesRiver[i]  = false
  end
  for gz = 0, GH - 1 do
    local rowOff = gz * GW
    for gx = 0, GW - 1 do
      local cIdx = rowOff + gx + 1
      if IS_RAVINE[cIdx] then
        touchesRavine[gz * VW + gx + 1] = true
        touchesRavine[gz * VW + gx + 2] = true
        touchesRavine[(gz + 1) * VW + gx + 1] = true
        touchesRavine[(gz + 1) * VW + gx + 2] = true
      elseif IS_RIVER[cIdx] then
        touchesRiver[gz * VW + gx + 1] = true
        touchesRiver[gz * VW + gx + 2] = true
        touchesRiver[(gz + 1) * VW + gx + 1] = true
        touchesRiver[(gz + 1) * VW + gx + 2] = true
      end
    end
  end
  for i = 1, VW * VH do
    if SURF_H[i] == 0 and touchesRiver[i] and not touchesRavine[i] then
      SURF_H[i] = 1
    end
  end
  -- Verify Golden Invariant max-min <= 1 on SURF_H
  for gz = 0, GH - 1 do
    for gx = 0, GW - 1 do
      local hN = SURF_H[gz * VW + gx + 1]
      local hE = SURF_H[gz * VW + gx + 2]
      local hS = SURF_H[(gz + 1) * VW + gx + 2]
      local hW = SURF_H[(gz + 1) * VW + gx + 1]
      local mn = min(min(hN, hE), min(hS, hW))
      local mx = max(max(hN, hE), max(hS, hW))
      if mx - mn > 1 then
        error(string.format("SURF_H Golden Invariant violation at (%d,%d): %d,%d,%d,%d", gx, gz, hN, hE, hS, hW))
      end
    end
  end
end

-- ============================================================================
-- 4. Exact 2D Euclidean Signed Distance Field for Smooth Curved Braided Rivers
-- ============================================================================
-- Supersampled at 2x tile resolution (step = 0.5 tiles) with 3-tile extrapolated
-- rim padding so all 4 Delta river mouths slice straight through the cutaway rim!

local SDF_PAD  = 3.0       -- tiles of padding outside [0..96]
local SDF_STEP = 0.5       -- tile units per SDF sample
local SDF_W    = floor((GW + SDF_PAD * 2) / SDF_STEP) + 1 -- 205
local SDF_H    = floor((GH + SDF_PAD * 2) / SDF_STEP) + 1 -- 205
local RIVER_SDF = {}

-- Exact 1D squared distance transform (Felzenszwalb & Huttenlocher O(n))
local function dt1D(f, n, out)
  local v = {}
  local z = {}
  local k = 0
  v[0] = 0
  z[0] = -1e18
  z[1] = 1e18
  for q = 1, n - 1 do
    local fq = f[q + 1]
    local s
    while true do
      local vk = v[k]
      s = ((fq + q * q) - (f[vk + 1] + vk * vk)) / (2.0 * (q - vk))
      if s <= z[k] then
        k = k - 1
      else
        break
      end
    end
    k = k + 1
    v[k] = q
    z[k] = s
    z[k + 1] = 1e18
  end
  k = 0
  for q = 0, n - 1 do
    while z[k + 1] < q do
      k = k + 1
    end
    local d = q - v[k]
    out[q + 1] = d * d + f[v[k] + 1]
  end
end

local function edt2D(maskBool, w, h, invert)
  local INF = 1e12
  local grid = {}
  for i = 1, w * h do
    local inside = maskBool[i]
    if invert then inside = not inside end
    grid[i] = inside and 0.0 or INF
  end
  local colIn, colOut = {}, {}
  for x = 0, w - 1 do
    for y = 0, h - 1 do
      colIn[y + 1] = grid[y * w + x + 1]
    end
    dt1D(colIn, h, colOut)
    for y = 0, h - 1 do
      grid[y * w + x + 1] = colOut[y + 1]
    end
  end
  local rowIn, rowOut = {}, {}
  for y = 0, h - 1 do
    local off = y * w
    for x = 0, w - 1 do
      rowIn[x + 1] = grid[off + x + 1]
    end
    dt1D(rowIn, w, rowOut)
    for x = 0, w - 1 do
      grid[off + x + 1] = sqrt(rowOut[x + 1])
    end
  end
  return grid
end

do
  local occ = {}
  for sy = 0, SDF_H - 1 do
    local v = sy * SDF_STEP - SDF_PAD
    local gz = max(0, min(GH - 1, floor(v)))
    local off = sy * SDF_W
    for sx = 0, SDF_W - 1 do
      local u = sx * SDF_STEP - SDF_PAD
      local gx = max(0, min(GW - 1, floor(u)))
      occ[off + sx + 1] = IS_RIVER[gz * GW + gx + 1]
    end
  end

  local dOut = edt2D(occ, SDF_W, SDF_H, false)
  local dIn  = edt2D(occ, SDF_W, SDF_H, true)
  local cur = {}
  for i = 1, SDF_W * SDF_H do
    -- Shift by -0.5 grid steps so zero-crossing sits cleanly on the true boundary
    -- and multiply by SDF_STEP to convert to tile units
    cur[i] = (dOut[i] - dIn[i]) * SDF_STEP
  end

  -- 3-pass separable 5-tap Gaussian [1,4,6,4,1]/16 removes ALL 90-degree tile corners
  -- into silky-smooth Ghibli curves while preserving every Delta island & 3-tile bridge crossing!
  local tmp = {}
  for _ = 1, 3 do
    -- Horizontal
    for y = 0, SDF_H - 1 do
      local off = y * SDF_W
      for x = 0, SDF_W - 1 do
        local xm2 = max(0, x - 2)
        local xm1 = max(0, x - 1)
        local xp1 = min(SDF_W - 1, x + 1)
        local xp2 = min(SDF_W - 1, x + 2)
        tmp[off + x + 1] = (
          cur[off + xm2 + 1] +
          cur[off + xm1 + 1] * 4.0 +
          cur[off + x   + 1] * 6.0 +
          cur[off + xp1 + 1] * 4.0 +
          cur[off + xp2 + 1]
        ) * 0.0625
      end
    end
    -- Vertical
    for y = 0, SDF_H - 1 do
      local ym2 = max(0, y - 2) * SDF_W
      local ym1 = max(0, y - 1) * SDF_W
      local y0  = y * SDF_W
      local yp1 = min(SDF_H - 1, y + 1) * SDF_W
      local yp2 = min(SDF_H - 1, y + 2) * SDF_W
      for x = 0, SDF_W - 1 do
        local x1 = x + 1
        cur[y0 + x1] = (
          tmp[ym2 + x1] +
          tmp[ym1 + x1] * 4.0 +
          tmp[y0  + x1] * 6.0 +
          tmp[yp1 + x1] * 4.0 +
          tmp[yp2 + x1]
        ) * 0.0625
      end
    end
  end
  RIVER_SDF = cur
end

-- Active camera rotation state (kept in single table to stay well below Lua 5.3's 200-local cap)
local ROT = {
  index = 0,
  upDlu = -0.0625,
  upDlv = -0.0625,
  surfH = {},
  hShade = {},
  hCanyon = {},
  vNx = {}, vNy = {}, vNz = {},
  cNx = {}, cNy = {}, cNz = {},
}

function ROT.toLogicalVert(vx, vz)
  local r = ROT.index
  if r == 0 then
    return vx, vz
  elseif r == 1 then
    return vz, GW - vx
  elseif r == 2 then
    return GW - vx, GH - vz
  else
    return GH - vz, vx
  end
end

function ROT.toLogicalCont(ru, rv)
  local r = ROT.index
  if r == 0 then
    return ru, rv
  elseif r == 1 then
    return rv, GW - ru
  elseif r == 2 then
    return GW - ru, GH - rv
  else
    return GH - rv, ru
  end
end

function ROT.logicalToCont(lu, lv)
  local r = ROT.index
  if r == 0 then
    return lu, lv
  elseif r == 1 then
    return GH - lv, lu
  elseif r == 2 then
    return GW - lu, GH - lv
  else
    return lv, GW - lu
  end
end

function ROT.vecToScreen(vxL, vzL)
  local r = ROT.index
  if r == 0 then
    return vxL, vzL
  elseif r == 1 then
    return -vzL, vxL
  elseif r == 2 then
    return -vxL, -vzL
  else
    return vzL, -vxL
  end
end

-- Exact 2D Euclidean SDF for Dry Canyon Ravine Chasms (TERRAIN_RAVINE)
-- Only 1 gentle pass + angular craggy fracture wobble so chasms have crisp eroded rock walls
-- (NEVER smooth round mud blotches!). Stored in table RAV to keep top-level locals lean.
local RAV = { DROP = 8, SDF = {} }
do
  local occ = {}
  for sy = 0, SDF_H - 1 do
    local v = sy * SDF_STEP - SDF_PAD
    local gz = max(0, min(GH - 1, floor(v)))
    local off = sy * SDF_W
    for sx = 0, SDF_W - 1 do
      local u = sx * SDF_STEP - SDF_PAD
      local gx = max(0, min(GW - 1, floor(u)))
      occ[off + sx + 1] = IS_RAVINE[gz * GW + gx + 1]
    end
  end
  local dOut = edt2D(occ, SDF_W, SDF_H, false)
  local dIn  = edt2D(occ, SDF_W, SDF_H, true)
  local cur = {}
  for i = 1, SDF_W * SDF_H do
    cur[i] = (dOut[i] - dIn[i]) * SDF_STEP
  end
  -- Single gentle 3-tap pass rounds only harsh 90-deg pixel teeth while preserving angular gorge corners!
  local tmp = {}
  for y = 0, SDF_H - 1 do
    local off = y * SDF_W
    for x = 0, SDF_W - 1 do
      local xm = max(0, x - 1)
      local xp = min(SDF_W - 1, x + 1)
      tmp[off + x + 1] = cur[off + xm + 1] * 0.25 + cur[off + x + 1] * 0.50 + cur[off + xp + 1] * 0.25
    end
  end
  for y = 0, SDF_H - 1 do
    local ym = max(0, y - 1) * SDF_W
    local y0 = y * SDF_W
    local yp = min(SDF_H - 1, y + 1) * SDF_W
    for x = 0, SDF_W - 1 do
      local x1 = x + 1
      cur[y0 + x1] = tmp[ym + x1] * 0.25 + tmp[y0 + x1] * 0.50 + tmp[yp + x1] * 0.25
    end
  end
  RAV.SDF = cur
end

function RAV.sampleRaw(u, v)
  local fx = (u + SDF_PAD) * 2.0
  local fy = (v + SDF_PAD) * 2.0
  if fx < 0.0 then fx = 0.0 elseif fx > SDF_W - 1.0001 then fx = SDF_W - 1.0001 end
  if fy < 0.0 then fy = 0.0 elseif fy > SDF_H - 1.0001 then fy = SDF_H - 1.0001 end
  local x0 = floor(fx)
  local y0 = floor(fy)
  local tx = fx - x0
  local ty = fy - y0
  local r0 = y0 * SDF_W + x0 + 1
  local r1 = r0 + SDF_W
  local a = RAV.SDF[r0] + (RAV.SDF[r0 + 1] - RAV.SDF[r0]) * tx
  local b = RAV.SDF[r1] + (RAV.SDF[r1 + 1] - RAV.SDF[r1]) * tx
  return a + (b - a) * ty
end

-- Craggy fractured chasm brink SDF (0 at broken sandstone lip, negative inside recessed chasm)
function RAV.rimSdf(u, v)
  local s = RAV.sampleRaw(u, v)
  if s > 1.35 then return s end
  -- Angular stepped multi-frequency rock fractures break any oval/round blotch silhouette!
  local jag1 = (fastNoise2D(u * 0.92 + 5.3,  v * 0.92 + 11.7, 239) - 0.5) * 0.44
  local jag2 = (fastNoise2D(u * 2.25 + 17.1, v * 2.25 + 3.9,  251) - 0.5) * 0.22
  return (s - 0.16) - jag1 - jag2
end

function RAV.normal(u, v)
  local gx = RAV.sampleRaw(u + 0.25, v) - RAV.sampleRaw(u - 0.25, v)
  local gz = RAV.sampleRaw(u, v + 0.25) - RAV.sampleRaw(u, v - 0.25)
  local len = sqrt(gx * gx + gz * gz)
  if len < 1e-4 then return 0.707, 0.707 end
  return gx / len, gz / len
end

-- Sculptural 3D dry Canyon Ravine Chasm shader:
--   1. Crisp sunlit broken sandstone upper rim lip (#E6B894 / #C9A482 + radiating hairline rock cracks)
--   2. 7-8px shadowed striated vertical/steep rocky inner drop-wall (#BA7250 -> #94543B -> #6E3E2E -> #382317)
--   3. Cracked stony rubble floor (bedrock fractures + weathered scree + wall-foot shadow)
-- Returns (col, nCol) if pixel belongs to ravine rim/wall/floor, else nil.
function RAV.shadePixel(u, v, px, py, bayer)
  local rimSdf = RAV.rimSdf(u, v)
  if rimSdf > 0.36 then return nil, nil end

  local rNxL, rNzL = RAV.normal(u, v)
  local rNxR, rNzR = ROT.vecToScreen(rNxL, rNzL)
  local screenNx = (rNxR - rNzR) * 0.707
  local isSunSide = (screenNx < 0.18)

  if rimSdf >= 0.0 then
    -- ZONE 1: Crisp broken sunlit sandstone upper rim lip (#E6B894) + fractured rock overhang brow
    local rimNoise = fastFbm2Oct(u * 1.9 + 4.3, v * 1.9 + 7.1, 211)
    local crackLine = abs(fastNoise2D(u * 3.1 + 8.7, v * 3.1 + 2.3, 223) - 0.5)
    local h = fastHash100(floor(u * 8.0), floor(v * 8.0), 227)
    -- Hairline tectonic rock cracks radiating slightly outward from the broken chasm brink
    if crackLine < 0.048 and rimSdf < 0.28 and h < 68 then
      return (rimSdf < 0.12) and C.canyon_deep or C.canyon_shade,
             L.packNormal(screenNx * 0.25, 0.55, 0.80)
    end
    if rimSdf < 0.14 then
      -- Crisp broken sunlit upper rim bevel (#E6B894 primary highlight, broken organically!)
      local col
      if isSunSide then
        col = (rimNoise > 0.32 or h < 62) and C.canyon_hi or C.canyon_dust
      else
        col = (rimNoise > 0.44 or h < 45) and C.canyon_hi or ((h < 78) and C.canyon_dust or C.canyon_sun)
      end
      return col, L.packNormal(-0.22 + screenNx * 0.20, 0.84, 0.50)
    elseif rimSdf < 0.26 then
      -- Secondary weathered sandstone collar tapering into canyon plateau
      if rimNoise > 0.48 + (rimSdf - 0.14) * 2.2 then
        return (h < 52) and C.canyon_hi or C.canyon_dust,
               L.packNormal(-0.16, 0.80, 0.58)
      elseif rimNoise < 0.26 then
        return C.canyon_mid, L.packNormal(0.10, 0.72, 0.68)
      end
      return nil, nil
    end
    return nil, nil
  end

  -- Inside chasm cavity (rimSdf < 0.0): raycast upward RAV.DROP (8px) in active camera screen space!
  local upDlu, upDlv = ROT.upDlu, ROT.upDlv
  local rimSdfUp = RAV.rimSdf(u + RAV.DROP * upDlu, v + RAV.DROP * upDlv)
  if rimSdfUp >= 0.0 then
    -- ZONE 2: 6-8px Shadowed Striated Vertical/Steep Rocky Inner Drop-Wall!
    local wallDy = 0
    for step = 1, RAV.DROP do
      if RAV.rimSdf(u + step * upDlu, v + step * upDlv) < 0.0 then
        wallDy = step
      else
        break
      end
    end
    -- Natural undulating horizontal sandstone strata + vertical tectonic cliff fractures
    local strataWave = floor(sin((u - v) * 3.1) * 0.9 + (fastNoise2D(u * 1.7 + 2.1, v * 1.7 + 6.3, 233) - 0.5) * 1.8)
    local d = wallDy + strataWave
    local wHash = fastHash100(floor(u * 8.0), floor(v * 16.0), 241)
    local vCrack = abs(fastNoise2D((u - v) * 1.35 + 3.7, (u + v) * 0.35 + 1.9, 251) - 0.5)
    local isVertCrack = (vCrack < 0.055) and (wallDy >= 1) and (wallDy <= RAV.DROP - 1)
    local isSeam = (d == 3 or d == 6) and (wHash < 74)
    local isLedge = (d == 4) and (wHash < 65)

    local col, nyNorm
    if wallDy == 0 then
      -- Sharp overhanging fractured rim brow catching upper-left sunlight!
      col = isSunSide and ((wHash < 68) and C.canyon_hi or C.canyon_sun) or ((wHash < 52) and C.canyon_dust or C.canyon_mid)
      nyNorm = 0.64
    elseif isVertCrack then
      col = (wallDy <= 3 and isSunSide) and C.canyon_deep or C.soil_deep
      nyNorm = -0.08
    elseif isSeam then
      col = (wallDy <= 3 and isSunSide) and C.canyon_deep or C.soil_deep
      nyNorm = -0.28
    elseif isLedge then
      -- Catching horizontal rock shelf halfway down the drop-wall!
      col = isSunSide and C.canyon_mid or C.canyon_shade
      nyNorm = 0.34
    elseif wallDy <= 2 then
      col = isSunSide and ((wHash < 52) and C.canyon_mid or C.canyon_shade) or ((wHash < 42) and C.canyon_shade or C.canyon_deep)
      nyNorm = 0.16
    elseif wallDy <= 5 then
      col = isSunSide and ((wHash < 56) and C.canyon_shade or C.canyon_deep) or ((wHash < 36) and C.canyon_deep or C.soil_deep)
      nyNorm = 0.02
    else
      -- Deep undercut shadow at cliff base
      col = (isSunSide and wHash < 42) and C.canyon_deep or C.soil_deep
      nyNorm = -0.18
    end
    local nCol = L.packNormal(-screenNx * 0.66, nyNorm, 0.72)
    return col, nCol
  else
    -- ZONE 3: Cracked Stony Rubble Chasm Floor (fractured bedrock + scree pebbles + overhang shadow)
    local floorNoise = fastFbm2Oct(u * 1.85 + 3.1, v * 1.85 + 7.9, 179)
    local crackA = abs(fastNoise2D(u * 2.15 + 4.1, v * 2.15 + 9.3, 193) - 0.5)
    local crackB = abs(fastNoise2D(u * 3.65 + 13.7, v * 3.65 + 2.4, 197) - 0.5)
    local isFloorCrack = (crackA < 0.062) or (crackB < 0.042 and floorNoise < 0.55)
    local rubH = fastHash100(floor(u * 6.0), floor(v * 6.0), 199)
    local nearNorthWall = (rimSdfUp > -0.26)
    local nearFrontLip  = (rimSdf > -0.14)

    local col, nCol
    if isFloorCrack then
      col  = (nearNorthWall or crackA < 0.032) and C.ink or C.soil_deep
      nCol = L.packNormal(0.08, 0.42, 0.90)
    elseif nearNorthWall then
      -- Cast cliff overhang shadow along the foot of the north drop-wall
      if rubH < 14 then
        col = C.canyon_shade
      elseif floorNoise > 0.56 then
        col = C.canyon_deep
      else
        col = C.soil_deep
      end
      nCol = L.packNormal(0.0, 0.68, 0.73)
    elseif nearFrontLip then
      -- Subtle rubble ledge rising into south brink
      col  = (floorNoise > 0.48) and C.canyon_shade or C.canyon_deep
      nCol = L.packNormal(0.0, 0.74, 0.67)
    else
      -- Textured sunlit-dappled cracked stony rubble floor!
      local fv = floorNoise + bayer * 0.045
      if rubH < 11 and fv > 0.52 then
        col  = C.stone_shade
        nCol = L.packNormal(-0.20, 0.82, 0.54)
      elseif rubH < 22 and fv > 0.44 then
        col  = C.stone_mortar
        nCol = L.packNormal(-0.14, 0.80, 0.58)
      elseif fv > 0.56 then
        col  = C.canyon_shade
        nCol = L.packNormal(-0.10, 0.78, 0.62)
      elseif fv > 0.28 then
        col  = C.canyon_deep
        nCol = L.packNormal(0.06, 0.74, 0.67)
      else
        col  = C.soil_deep
        nCol = L.packNormal(0.10, 0.66, 0.74)
      end
    end
    return col, nCol
  end
end

local function sampleRawRiverSdf(u, v)
  local fx = (u + SDF_PAD) * 2.0
  local fy = (v + SDF_PAD) * 2.0
  if fx < 0.0 then fx = 0.0 elseif fx > SDF_W - 1.0001 then fx = SDF_W - 1.0001 end
  if fy < 0.0 then fy = 0.0 elseif fy > SDF_H - 1.0001 then fy = SDF_H - 1.0001 end
  local x0 = floor(fx)
  local y0 = floor(fy)
  local tx = fx - x0
  local ty = fy - y0
  local r0 = y0 * SDF_W + x0 + 1
  local r1 = r0 + SDF_W
  local a = RIVER_SDF[r0] + (RIVER_SDF[r0 + 1] - RIVER_SDF[r0]) * tx
  local b = RIVER_SDF[r1] + (RIVER_SDF[r1 + 1] - RIVER_SDF[r1]) * tx
  return a + (b - a) * ty
end

-- Continuous river SDF with gentle organic bank curl (negative inside water, positive on land)
local function riverSdf(u, v)
  local s = sampleRawRiverSdf(u, v)
  -- Only pay noise cost near the river channel!
  if s > 1.8 then return s end
  local wobble = (fastNoise2D(u * 0.62 + 3.1, v * 0.62 + 9.4, 71) - 0.5) * 0.16
  return s - wobble
end

-- Outward bank normal in grid (u, v) space (points from water toward land)
local function riverNormal(u, v)
  local gx = sampleRawRiverSdf(u + 0.25, v) - sampleRawRiverSdf(u - 0.25, v)
  local gz = sampleRawRiverSdf(u, v + 0.25) - sampleRawRiverSdf(u, v - 0.25)
  local len = sqrt(gx * gx + gz * gz)
  if len < 1e-4 then return 0.707, 0.707 end
  return gx / len, gz / len
end

-- ============================================================================
-- 5. Smooth Continuous Biome Weights, Ravine Mask & Vertex 3D Normals (97x97)
-- ============================================================================

local W_PLAINS = {}
local W_JUNGLE = {}
local W_CANYON = {}
local W_DELTA  = {}
local W_RAVINE = {}
local H_SHADE  = {}
local H_CANYON = {}

local function blur97(arr, passes)
  local tmp = {}
  for _ = 1, passes do
    for z = 0, VH - 1 do
      local off = z * VW
      for x = 0, VW - 1 do
        local xm = (x > 0) and (x - 1) or 0
        local xp = (x < VW - 1) and (x + 1) or (VW - 1)
        tmp[off + x + 1] = arr[off + xm + 1] * 0.25 + arr[off + x + 1] * 0.50 + arr[off + xp + 1] * 0.25
      end
    end
    for z = 0, VH - 1 do
      local zm = ((z > 0) and (z - 1) or 0) * VW
      local z0 = z * VW
      local zp = ((z < VH - 1) and (z + 1) or (VH - 1)) * VW
      for x = 0, VW - 1 do
        local x1 = x + 1
        arr[z0 + x1] = tmp[zm + x1] * 0.25 + tmp[z0 + x1] * 0.50 + tmp[zp + x1] * 0.25
      end
    end
  end
end

do
  for vz = 0, VH - 1 do
    local rowOff = vz * VW
    for vx = 0, VW - 1 do
      local idx = rowOff + vx + 1
      local wp, wj, wc, wd, wr, cnt = 0.0, 0.0, 0.0, 0.0, 0.0, 0.0
      for dz = -1, 0 do
        local gz = vz + dz
        if gz >= 0 and gz < GH then
          for dx = -1, 0 do
            local gx = vx + dx
            if gx >= 0 and gx < GW then
              local cIdx = gz * GW + gx + 1
              local b = BIOMES[cIdx]
              if b == 0 then wp = wp + 1.0
              elseif b == 1 then wj = wj + 1.0
              elseif b == 2 then wc = wc + 1.0
              else wd = wd + 1.0 end
              if IS_RAVINE[cIdx] then wr = wr + 1.0 end
              cnt = cnt + 1.0
            end
          end
        end
      end
      local inv = 1.0 / max(1.0, cnt)
      W_PLAINS[idx] = wp * inv
      W_JUNGLE[idx] = wj * inv
      W_CANYON[idx] = wc * inv
      W_DELTA[idx]  = wd * inv
      W_RAVINE[idx] = wr * inv
    end
  end

  -- 4-pass Gaussian smoothing creates lush ~3.5-tile organic biome transition belts!
  blur97(W_PLAINS, 4)
  blur97(W_JUNGLE, 4)
  blur97(W_CANYON, 4)
  blur97(W_DELTA,  4)
  blur97(W_RAVINE, 2)

  for i = 1, VW * VH do
    local s = W_PLAINS[i] + W_JUNGLE[i] + W_CANYON[i] + W_DELTA[i]
    if s > 1e-6 then
      local inv = 1.0 / s
      W_PLAINS[i] = W_PLAINS[i] * inv
      W_JUNGLE[i] = W_JUNGLE[i] * inv
      W_CANYON[i] = W_CANYON[i] * inv
      W_DELTA[i]  = W_DELTA[i]  * inv
    end
  end

  -- Smooth geological heightfields for silky-smooth C1 mountain normals
  -- H_SHADE (2-pass smooth) for serene rolling Plains/Jungle knolls
  -- H_CANYON (1-pass smooth + higher sculptural relief) for dramatic Stone Canyon massifs!
  for i = 1, VW * VH do
    H_SHADE[i]  = SURF_H[i] * 1.0
    H_CANYON[i] = SURF_H[i] * 1.0
  end
  blur97(H_SHADE, 2)
  blur97(H_CANYON, 1)
end

-- Populate rotated 97x97 surface height & camera-space C1 smooth vertex normals for active rotation
function ROT.set(rot)
  rot = ((rot or 0) % 4 + 4) % 4
  ROT.index = rot
  if rot == 0 then
    ROT.upDlu, ROT.upDlv = -0.0625, -0.0625
  elseif rot == 1 then
    ROT.upDlu, ROT.upDlv = -0.0625,  0.0625
  elseif rot == 2 then
    ROT.upDlu, ROT.upDlv =  0.0625,  0.0625
  else
    ROT.upDlu, ROT.upDlv =  0.0625, -0.0625
  end

  local rSurf, rShade, rCanyon = ROT.surfH, ROT.hShade, ROT.hCanyon
  for vz = 0, VH - 1 do
    local rowOff = vz * VW
    for vx = 0, VW - 1 do
      local lvx, lvz = ROT.toLogicalVert(vx, vz)
      local lIdx = lvz * VW + lvx + 1
      local rIdx = rowOff + vx + 1
      rSurf[rIdx]   = SURF_H[lIdx]
      rShade[rIdx]  = H_SHADE[lIdx]
      rCanyon[rIdx] = H_CANYON[lIdx]
    end
  end

  local vNx, vNy, vNz = ROT.vNx, ROT.vNy, ROT.vNz
  local cNx, cNy, cNz = ROT.cNx, ROT.cNy, ROT.cNz
  local CANYON_RELIEF = 0.88
  for vz = 0, VH - 1 do
    local rowOff = vz * VW
    local zm = max(0, vz - 1) * VW
    local zp = min(VH - 1, vz + 1) * VW
    for vx = 0, VW - 1 do
      local xm = max(0, vx - 1) + 1
      local xp = min(VW - 1, vx + 1) + 1
      local x1 = vx + 1
      local idx = rowOff + x1

      local dhx = 0.5 * (rShade[rowOff + xp] - rShade[rowOff + xm])
      local dhz = 0.5 * (rShade[zp + x1]     - rShade[zm + x1])
      local nx = -0.5 * SLOPE_RELIEF * (dhx - dhz)
      local ny =  0.5 * SLOPE_RELIEF * (dhx + dhz)
      local nz =  1.0
      local inv = 1.0 / sqrt(nx * nx + ny * ny + nz * nz)
      vNx[idx] = nx * inv
      vNy[idx] = ny * inv
      vNz[idx] = nz * inv

      local cdhx = 0.5 * (rCanyon[rowOff + xp] - rCanyon[rowOff + xm])
      local cdhz = 0.5 * (rCanyon[zp + x1]     - rCanyon[zm + x1])
      local cnx = -0.5 * CANYON_RELIEF * (cdhx - cdhz)
      local cny =  0.5 * CANYON_RELIEF * (cdhx + cdhz)
      local cnz =  1.0
      local cinv = 1.0 / sqrt(cnx * cnx + cny * cny + cnz * cnz)
      cNx[idx] = cnx * cinv
      cNy[idx] = cny * cinv
      cNz[idx] = cnz * cinv
    end
  end
end

local function sampleField97(arr, u, v)
  if u < 0.0 then u = 0.0 elseif u > GW - 0.0001 then u = GW - 0.0001 end
  if v < 0.0 then v = 0.0 elseif v > GH - 0.0001 then v = GH - 0.0001 end
  local x0 = floor(u)
  local z0 = floor(v)
  local tx = u - x0
  local tz = v - z0
  local r0 = z0 * VW + x0 + 1
  local r1 = r0 + VW
  local a = arr[r0] + (arr[r0 + 1] - arr[r0]) * tx
  local b = arr[r1] + (arr[r1 + 1] - arr[r1]) * tx
  return a + (b - a) * tz
end

local function sampleBiomeWeights(u, v)
  -- Domain warp +/- 1.15 tiles for hand-painted organic curved biome edges (ZERO diamond steps!)
  local wu = u + (fastNoise2D(u * 0.25 + 4.1,  v * 0.25 + 8.3, 131) - 0.5) * 2.3
  local wv = v + (fastNoise2D(u * 0.25 + 17.7, v * 0.25 + 2.9, 173) - 0.5) * 2.3
  if wu < 0.0 then wu = 0.0 elseif wu > GW - 0.0001 then wu = GW - 0.0001 end
  if wv < 0.0 then wv = 0.0 elseif wv > GH - 0.0001 then wv = GH - 0.0001 end
  local x0 = floor(wu)
  local z0 = floor(wv)
  local tx = wu - x0
  local tz = wv - z0
  local r0 = z0 * VW + x0 + 1
  local r1 = r0 + VW
  local w00 = (1.0 - tx) * (1.0 - tz)
  local w10 = tx * (1.0 - tz)
  local w01 = (1.0 - tx) * tz
  local w11 = tx * tz
  local wp = W_PLAINS[r0] * w00 + W_PLAINS[r0 + 1] * w10 + W_PLAINS[r1] * w01 + W_PLAINS[r1 + 1] * w11
  local wj = W_JUNGLE[r0] * w00 + W_JUNGLE[r0 + 1] * w10 + W_JUNGLE[r1] * w01 + W_JUNGLE[r1 + 1] * w11
  local wc = W_CANYON[r0] * w00 + W_CANYON[r0 + 1] * w10 + W_CANYON[r1] * w01 + W_CANYON[r1 + 1] * w11
  local wd = W_DELTA[r0]  * w00 + W_DELTA[r0 + 1]  * w10 + W_DELTA[r1]  * w01 + W_DELTA[r1 + 1]  * w11
  return wp, wj, wc, wd
end

-- ============================================================================
-- 6. Precomputed Pixel-Locked Slope Geometry & Barycentric Tables (Masks 0..14)
--    100% Bit-Exact Registration with build_iso_sloped_tiles.lua & IsoGridMath!
-- ============================================================================

local function edgeStep(t, d)
  if d == 0 then
    return floor(t / 2)
  elseif d == 1 then
    return 0
  else
    return t
  end
end

local function decodeMask(m)
  local bN = m % 2
  local bE = floor(m / 2) % 2
  local bS = floor(m / 4) % 2
  local bW = floor(m / 8) % 2
  return bN, bE, bS, bW
end

local function maskColumnBounds(m, lx)
  local bN, bE, bS, bW = decodeMask(m)
  if lx <= 15 then
    local yTop = (8  - 8 * bN) + edgeStep(15 - lx, bW - bN)
    local yBot = (16 - 8 * bW) + edgeStep(lx,      bS - bW)
    return yTop, yBot
  else
    local yTop = (8  - 8 * bN) + edgeStep(lx - 16, bE - bN)
    local yBot = (16 - 8 * bE) + edgeStep(31 - lx, bS - bE)
    return yTop, yBot
  end
end

local function splitModeForMask(m)
  if m == 1 or m == 4 or m == 10 or m == 11 or m == 14 then
    return "we"
  elseif m == 2 or m == 5 or m == 7 or m == 8 or m == 13 then
    return "ns"
  else
    return "ns"
  end
end

local function triWorldNormal(ax, ay, az, bx, by, bz, cx, cy, cz)
  local ux, uy, uz = bx - ax, by - ay, bz - az
  local vx, vy, vz = cx - ax, cy - ay, cz - az
  local nx = uy * vz - uz * vy
  local ny = uz * vx - ux * vz
  local nz = ux * vy - uy * vx
  if nz < 0 then nx, ny, nz = -nx, -ny, -nz end
  local len = sqrt(nx * nx + ny * ny + nz * nz)
  if len < 1e-6 then return 0.0, 0.0, 1.0 end
  return nx / len, ny / len, nz / len
end

local function barycentric2D(px, py, ax, ay, bx, by, cx, cy)
  local v0x, v0y = bx - ax, by - ay
  local v1x, v1y = cx - ax, cy - ay
  local v2x, v2y = px - ax, py - ay
  local denom = v0x * v1y - v1x * v0y
  if abs(denom) < 1e-6 then
    return 0.3333, 0.3333, 0.3334
  end
  local inv = 1.0 / denom
  local wB = (v2x * v1y - v1x * v2y) * inv
  local wC = (v0x * v2y - v2x * v0y) * inv
  local wA = 1.0 - wB - wC
  -- Clamp gently inside triangle so edge pixel centers never stray out of [0, 1]
  if wA < 0.0 then wA = 0.0 end
  if wB < 0.0 then wB = 0.0 end
  if wC < 0.0 then wC = 0.0 end
  local s = wA + wB + wC
  if s > 1e-6 then
    local si = 1.0 / s
    return wA * si, wB * si, wC * si
  end
  return 0.3333, 0.3333, 0.3334
end

-- Precompute flat per-mask scanline pixel tables
local MASK_PIX = {}
for m = 0, 14 do
  local bN, bE, bS, bW = decodeMask(m)
  local mode = splitModeForMask(m)
  local zN, zE, zS, zW = bN * SLOPE_RELIEF, bE * SLOPE_RELIEF, bS * SLOPE_RELIEF, bW * SLOPE_RELIEF

  -- Exact local pixel coordinates of the 4 tile corners
  local nxP, nyP = 15.5,  7.5 - 8.0 * bN
  local exP, eyP = 31.5, 15.5 - 8.0 * bE
  local sxP, syP = 15.5, 23.5 - 8.0 * bS
  local wxP, wyP = -0.5, 15.5 - 8.0 * bW

  local fAnx, fAny, fAnz, fBnx, fBny, fBnz
  if mode == "ns" then
    fAnx, fAny, fAnz = triWorldNormal(-1, 0, zW, 0, 1, zN, 0, -1, zS)
    fBnx, fBny, fBnz = triWorldNormal( 0, 1, zN, 1, 0, zE, 0, -1, zS)
  else
    fAnx, fAny, fAnz = triWorldNormal(-1, 0, zW, 0, 1, zN, 1, 0, zE)
    fBnx, fBny, fBnz = triWorldNormal(-1, 0, zW, 1, 0, zE, 0, -1, zS)
  end

  local t = {
    n = 0,
    lx = {}, ly = {},
    du = {}, dv = {}, dh = {},
    fnx = {}, fny = {}, fnz = {},
    ridge = {},
  }
  local k = 0
  for lx = 0, 31 do
    local yTop, yBot = maskColumnBounds(m, lx)
    for ly = yTop, yBot do
      k = k + 1
      local isA, onRidge
      local du, dv, dh
      if mode == "ns" then
        isA = (lx <= 15)
        onRidge = (lx == 15 or lx == 16) and (m == 5 or m == 7 or m == 13)
        if isA then
          -- Triangle W (0,1), N (0,0), S (1,1)
          local wW, wN, wS = barycentric2D(lx, ly, wxP, wyP, nxP, nyP, sxP, syP)
          du = wS
          dv = wW + wS
          dh = wW * bW + wN * bN + wS * bS
        else
          -- Triangle N (0,0), E (1,0), S (1,1)
          local wN, wE, wS = barycentric2D(lx, ly, nxP, nyP, exP, eyP, sxP, syP)
          du = wE + wS
          dv = wS
          dh = wN * bN + wE * bE + wS * bS
        end
      else
        local yDiag = wyP + (eyP - wyP) * (lx / 31.0)
        isA = (ly < yDiag)
        onRidge = (abs(ly - yDiag) <= 0.65) and (m == 10 or m == 11 or m == 14)
        if isA then
          -- Triangle W (0,1), N (0,0), E (1,0)
          local wW, wN, wE = barycentric2D(lx, ly, wxP, wyP, nxP, nyP, exP, eyP)
          du = wE
          dv = wW
          dh = wW * bW + wN * bN + wE * bE
        else
          -- Triangle W (0,1), E (1,0), S (1,1)
          local wW, wE, wS = barycentric2D(lx, ly, wxP, wyP, exP, eyP, sxP, syP)
          du = wE + wS
          dv = wW + wS
          dh = wW * bW + wE * bE + wS * bS
        end
      end
      t.lx[k] = lx
      t.ly[k] = ly
      t.du[k] = du
      t.dv[k] = dv
      t.dh[k] = dh
      if isA then
        t.fnx[k], t.fny[k], t.fnz[k] = fAnx, fAny, fAnz
      else
        t.fnx[k], t.fny[k], t.fnz[k] = fBnx, fBny, fBnz
      end
      t.ridge[k] = onRidge
    end
  end
  t.n = k
  MASK_PIX[m] = t
end

-- ============================================================================
-- 7. Studio Ghibli Directional Lighting & Normal Map Packing (+Y UP)
-- ============================================================================
-- Upper-left Studio Ghibli key light calibrated so sunlit SW ridges gleam warmly
-- while shaded SE/NE slopes retain rich warm terracotta/emerald volume (never black bars!)
local LIGHT_X, LIGHT_Y, LIGHT_Z = -0.56, -0.20, 0.80
do
  local inv = 1.0 / sqrt(LIGHT_X * LIGHT_X + LIGHT_Y * LIGHT_Y + LIGHT_Z * LIGHT_Z)
  LIGHT_X, LIGHT_Y, LIGHT_Z = LIGHT_X * inv, LIGHT_Y * inv, LIGHT_Z * inv
end

local rgba = app.pixelColor.rgba
local function packWorldNormal(nx, ny, nz, bumpX, bumpY)
  local tx = nx + bumpX
  local ty = nz * 0.78 + ny * 0.62 + bumpY
  local tz = nz * 0.62 - ny * 0.78
  if tz < 0.14 then tz = 0.14 end
  local inv = 1.0 / sqrt(tx * tx + ty * ty + tz * tz)
  tx, ty, tz = tx * inv, ty * inv, tz * inv
  local r = floor((tx * 0.5 + 0.5) * 255.0 + 0.5)
  local g = floor((ty * 0.5 + 0.5) * 255.0 + 0.5)
  local b = floor((tz * 0.5 + 0.5) * 255.0 + 0.5)
  if r < 0 then r = 0 elseif r > 255 then r = 255 end
  if g < 0 then g = 0 elseif g > 255 then g = 255 end
  if b < 128 then b = 128 elseif b > 255 then b = 255 end
  return rgba(r, g, b, 255)
end

-- ============================================================================
-- 8. Continuous World-Space Painterly 4-Biome Material Shaders
-- ============================================================================

-- Local palette table alias (keeps top-level Lua 5.3 local count well below 200)
local P = {
  ink          = C.ink,
  ink_sepia    = C.ink_sepia,
  paper_edge   = C.paper_edge,
  paper_ivory  = C.paper_ivory,
  grass_ao     = C.grass_ao,
  grass_shade  = C.grass_shade,
  grass_mid    = C.grass_mid,
  grass_sun    = C.grass_sun,
  grass_tip    = C.grass_tip,
  crop_deep    = C.crop_deep,
  crop_bright  = C.crop_bright,
  soil_deep    = C.soil_deep,
  soil_dark    = C.soil_dark,
  soil_mid     = C.soil_mid,
  soil_warm    = C.soil_warm,
  soil_hi      = C.soil_hi,
  stone_mortar = C.stone_mortar,
  stone_shade  = C.stone_shade,
  stone_mid    = C.stone_mid,
  stone_light  = C.stone_light,
  stone_sun    = C.stone_sun,
  stone_crown  = C.stone_crown,
  water_deep   = C.water_deep,
  water_mid    = C.water_mid,
  water_sun    = C.water_sun,
  water_bright = C.water_bright,
  water_foam   = C.water_foam,
  timber_warm  = C.timber_warm,
  ochre_light  = C.ochre_light,
  plaster_mid  = C.plaster_mid,
  pine_shade   = C.pine_shade,
  pine_mid     = C.pine_mid,
  sakura_light = C.sakura_light,
  sakura_hi    = C.sakura_hi,
  jungle_deep  = C.jungle_deep,
  jungle_shade = C.jungle_shade,
  jungle_mid   = C.jungle_mid,
  jungle_sun   = C.jungle_sun,
  jungle_hi    = C.jungle_hi,
  jungle_moss  = C.jungle_moss,
  jungle_blos  = C.jungle_blossom,
  canyon_deep  = C.canyon_deep,
  canyon_shade = C.canyon_shade,
  canyon_mid   = C.canyon_mid,
  canyon_sun   = C.canyon_sun,
  canyon_hi    = C.canyon_hi,
  canyon_dust  = C.canyon_dust,
  delta_sand   = C.delta_sand,
  delta_shade  = C.delta_shade,
}

-- Ordered 2x2 Bayer micro-feather in [-0.5, +0.5]
local function bayer2x2(px, py)
  local bx = px % 2
  local by = py % 2
  if bx == 0 then
    return (by == 0) and -0.375 or 0.125
  else
    return (by == 0) and 0.375 or -0.125
  end
end

-- Pick continuous painterly biome index (0=Plains, 1=Jungle, 2=Canyon, 3=Delta)
-- using coherent gouache brushstroke boundaries (ZERO static speckle noise!)
local function pickPainterlyBiome(wP, wJ, wC, wD, brush, bayer)
  -- Fast path: 100% pure interior pixel (majority of continent)
  if wP > 0.96 then return 0, false end
  if wJ > 0.96 then return 1, false end
  if wC > 0.96 then return 2, false end
  if wD > 0.96 then return 3, false end

  -- Smooth painterly brushstroke threshold in [0.06, 0.94]
  local t = 0.5 + (brush - 0.5) * 0.86 + bayer * 0.10
  if t < 0.04 then t = 0.04 elseif t > 0.96 then t = 0.96 end

  -- Order biomes smoothly by weight using coherent threshold
  local acc = wP
  if t < acc then return 0, true end
  acc = acc + wJ
  if t < acc then return 1, true end
  acc = acc + wC
  if t < acc then return 2, true end
  return 3, true
end

-- Biome 0: Sunlit Plains (EXACT valley_slab_28 serene painterly meadow sweeps!)
local function shadePlains(u, v, px, py, hf, lit, steep, rDist, nMacro, nMid, bayer, wJ, wD, wC)
  local micro = fastHash100(floor(u * 8.0), floor(v * 8.0), 53) * 0.01

  -- Warm sunlit Founding Hamlet glade centered on (28, 63)
  local dGlade = abs(u - 28.0) * 0.055 + abs(v - 63.0) * 0.055
  local sunBias = 0.095 * max(0.0, 1.0 - dGlade)
  -- Gentle secondary sunlit downland near western meadow
  if u < 24.0 and v > 52.0 then
    sunBias = max(sunBias, 0.055)
  end
  -- Richer damp mossy bank moisture near rivers
  local dampBias = (rDist < 1.15) and (0.16 * (1.0 - rDist / 1.15)) or 0.0
  -- Subtle shade transitioning toward Deep Jungle canopy
  local jungleEdge = wJ * 0.14
  -- Warm golden brightness transitioning toward River Delta / Canyon sun
  local warmEdge = (wD + wC) * 0.08
  -- Smooth hill directional lighting on rolling outer knolls (h=1..2)
  local slopeBias = (steep > 0.015) and ((lit - 0.79) * 0.42) or 0.0

  local tone = nMacro * 0.56 + nMid * 0.34 + micro * 0.10 + sunBias + warmEdge - dampBias - jungleEdge + slopeBias
  local tv = tone + bayer * 0.036

  -- Ecological intermediate bridge right along Jungle border
  if wJ > 0.30 and tv < 0.32 then
    return (tv < 0.18) and P.crop_deep or P.grass_shade
  end
  -- Ecological overhanging riverbank contact lip
  if rDist < 0.16 then
    local lipH = fastHash100(floor(u * 8.0), floor(v * 16.0), 87)
    if rDist < 0.06 then
      return (lipH < 48) and P.grass_ao or P.grass_shade
    elseif lipH < 52 then
      return P.grass_shade
    end
  end

  if tv > 0.65 then
    return P.grass_tip
  elseif tv > 0.45 then
    return P.grass_sun
  elseif tv > 0.27 then
    return P.grass_mid
  elseif tv > 0.13 then
    return P.grass_shade
  else
    return P.grass_ao
  end
end

-- Biome 1: Deep Jungle (Velvety Ghibli mossy canopy floor + sunlit glade dapples)
local function shadeJungle(u, v, px, py, hf, lit, steep, rDist, nMacro, nMid, bayer, wP, wC)
  local micro = fastHash100(floor(u * 8.0), floor(v * 8.0), 97) * 0.01
  local dampBias = (rDist < 1.1) and (0.12 * (1.0 - rDist / 1.1)) or 0.0
  local slopeBias = (steep > 0.015) and ((lit - 0.79) * 0.48) or 0.0
  local altLift = max(0.0, hf - 1.0) * 0.028

  -- Broad velvet forest glade dapples
  local glade = fastNoise2D(u * 0.12 + 5.2, v * 0.12 + 11.4, 211)
  local tone = nMacro * 0.46 + glade * 0.24 + nMid * 0.22 + micro * 0.08 + slopeBias + altLift - dampBias
  local tv = tone + bayer * 0.036

  -- Ecological moss-to-meadow bridge along Plains transition
  if wP > 0.28 and tv > 0.56 then
    return (tv > 0.68) and P.grass_shade or P.crop_deep
  end
  -- Overhanging dark mossy river verge
  if rDist < 0.15 then
    local lipH = fastHash100(floor(u * 8.0), floor(v * 16.0), 103)
    if rDist < 0.06 then
      return (lipH < 55) and P.jungle_deep or P.jungle_shade
    elseif lipH < 48 then
      return P.jungle_shade
    end
  end

  if tv > 0.80 then
    return P.jungle_hi
  elseif tv > 0.57 then
    return P.jungle_sun
  elseif tv > 0.38 then
    return (nMid > 0.55) and P.jungle_moss or P.jungle_mid
  elseif tv > 0.20 then
    return P.jungle_shade
  else
    return P.jungle_deep
  end
end

-- Biome 2: Stone Canyon (Soaring h=1..8 sculpted Ghibli sandstone ridges, strata & V-ravines!)
local function shadeCanyon(u, v, px, py, hf, hSmooth, lit, steep, rDist, nMacro, nMid, bayer, wJ)
  local micro = fastHash100(floor(u * 8.0), floor(v * 8.0), 149) * 0.01

  -- Continuous organic horizontal geological sedimentary contour strata wrapping EVERY hill!
  -- Uses smooth geological elevation + painterly noise so strata bands curve organically like
  -- Studio Ghibli / Monument Valley eroded sandstone with ZERO integer staircase creases!
  local strataMod = 0.0
  local strataBumpY = 0.0
  if steep > 0.055 then
    local stNoise = fastFbm2Oct(u * 0.30 + 6.7, v * 0.30 + 12.1, 181)
    local strataPhase = (hSmooth * 1.65 + stNoise * 0.72) % 1.0
    local seamFade = min(1.0, (steep - 0.055) / 0.11)
    if strataPhase < 0.17 then
      strataMod = -0.17 * seamFade    -- crisp carved sandstone bedding crease
      strataBumpY = -0.18 * seamFade
    elseif strataPhase < 0.34 then
      strataMod = 0.12 * seamFade     -- sunlit catching rock ledge directly below seam
      strataBumpY = 0.14 * seamFade
    end
  end

  -- Organic painterly light-terminator perturbation breaks any residual iso grid linearity!
  local lightWarp = (fastNoise2D(u * 0.28 + 2.1, v * 0.28 + 7.8, 191) - 0.5) * 0.11
  -- Sculptural Studio Ghibli directional hill lighting: gleaming sunlit SW sandstone crests
  -- vs warm carved shadow terracotta SE/NE mountain flanks (rich volume, ZERO black bars!)
  local lightBias = (lit - 0.77 + lightWarp) * 1.32
  if lightBias < -0.44 then lightBias = -0.44 end
  if lightBias >  0.38 then lightBias =  0.38 end

  -- Graceful altitude warmth lift: soaring h=5..7 summits catch golden highland sunlight
  local altLift = max(0.0, hSmooth - 1.0) * 0.045
  -- Damp darkened sandstone right beside the gorge river
  local dampBias = (rDist < 0.90) and (0.14 * (1.0 - rDist / 0.90)) or 0.0

  -- Sheltered moss clinging to shaded Canyon/Jungle foothill seams
  if wJ > 0.26 and lit < 0.74 and nMid > 0.58 then
    return P.jungle_moss, 0.0
  end

  -- Overhanging gorge bank lip
  if rDist < 0.15 then
    local lipH = fastHash100(floor(u * 8.0), floor(v * 16.0), 199)
    if rDist < 0.06 then
      return ((lipH < 52) and P.canyon_deep or P.canyon_shade), 0.0
    elseif lipH < 48 then
      return P.canyon_shade, 0.0
    end
  end

  local tone = 0.45 + (nMacro - 0.5) * 0.20 + (nMid - 0.5) * 0.12 + (micro - 0.5) * 0.03
               + lightBias + altLift + strataMod - dampBias
  local tv = tone + bayer * 0.036

  if tv > 0.77 then
    return P.canyon_hi, strataBumpY
  elseif tv > 0.61 then
    return P.canyon_dust, strataBumpY
  elseif tv > 0.45 then
    return P.canyon_sun, strataBumpY
  elseif tv > 0.28 then
    return P.canyon_mid, strataBumpY
  elseif tv > 0.12 then
    return P.canyon_shade, strataBumpY
  else
    return P.canyon_deep, strataBumpY
  end
end

-- Biome 3: River Delta (Warm sunlit estuarine sandbanks + damp shoreline silt gradients)
local function shadeDelta(u, v, px, py, hf, lit, steep, rDist, nMacro, nMid, bayer, wP, wC)
  local micro = fastHash100(floor(u * 8.0), floor(v * 8.0), 227) * 0.01
  -- Natural damp coastal silt gradient within 1.1 tiles of braided waterways
  local dampBias = (rDist < 1.15) and (0.28 * (1.0 - rDist / 1.15)) or 0.0
  -- Gentle wind-rippled sand sweeps
  local ripple = sin((u * 1.1 + v * 0.6) + nMacro * 3.0) * 0.045
  local tone = nMacro * 0.50 + nMid * 0.36 + micro * 0.10 + ripple + 0.04 - dampBias
  local tv = tone + bayer * 0.034

  -- Soft wet shoreline lip
  if rDist < 0.14 then
    local lipH = fastHash100(floor(u * 8.0), floor(v * 16.0), 233)
    if rDist < 0.06 then
      return (lipH < 45) and P.soil_hi or P.delta_shade
    end
  end

  -- Soft ochre sandstone dust bridge along Canyon foothills
  if wC > 0.30 and tv < 0.42 then
    return P.canyon_dust
  end

  if tv > 0.76 then
    return P.paper_edge
  elseif tv > 0.34 then
    return P.delta_sand
  elseif tv > 0.15 then
    return P.delta_shade
  else
    return P.soil_hi
  end
end

-- ============================================================================
-- 9. River Bed & 4px Recessed Bank Wall Shaders (valley_slab_28 Exact Craft!)
-- ============================================================================

local function riverBedPixel(u, v, px, py, rSdf, rSdfUp, wP, wJ, wC, wD)
  local depthDist = -min(rSdf, rSdfUp)
  -- Local depth normalization: narrow Plains creek gleams turquoise; wide Delta estuary deepens cerulean!
  local depthNorm = max(0.0, min(1.0, depthDist / 1.75))
  local bedNoise = fastFbm2Oct(u * 1.55 + 2.4, v * 1.55 + 6.1, 61)
  local pebH = fastHash100(floor(u * 8.0), floor(v * 8.0), 67)
  local flowBand = sin((u * 1.7 - v * 1.5) + bedNoise * 2.4) * 0.08
  local dVal = depthNorm + (bedNoise - 0.5) * 0.22 + flowBand

  -- Crisp sparkling #EDF9FA white foam meniscus right along the back-bank waterline
  -- (just below the 4px exposed bank wall, broken organically so it sparkles like Ghibli water!)
  if rSdf < 0.0 and rSdfUp < 0.0 and rSdfUp > -0.10 then
    local foamH = fastHash100(floor(px / 2), py, 79)
    if foamH < 34 then
      return P.water_foam
    elseif foamH < 64 then
      return P.water_bright
    end
  end

  -- Brisk sparkling whitewater rapid flecks inside the Stone Canyon river gorge!
  if wC > 0.55 and depthNorm > 0.22 and depthNorm < 0.72 then
    local rap = sin((u * 2.6 + v * 1.4) + bedNoise * 3.8)
    if rap > 0.86 and ((px + py) % 3 == 0) then
      return (pebH < 45) and P.water_foam or P.water_bright
    end
  end

  if dVal < 0.16 then
    -- Biome-matched shallow shoal margin under overhanging banks
    if wD > 0.45 then
      return (bedNoise > 0.50) and P.delta_sand or P.delta_shade
    elseif wC > 0.45 then
      return (bedNoise > 0.50) and P.canyon_dust or P.stone_light
    else
      return (bedNoise > 0.52) and P.plaster_mid or P.stone_light
    end
  elseif dVal < 0.31 then
    if pebH < 10 then
      return P.stone_shade
    elseif pebH < 18 then
      return P.pine_shade
    else
      return ((px + py) % 2 == 0 and dVal < 0.22) and P.stone_light or P.water_bright
    end
  elseif dVal < 0.56 then
    if pebH < 7 then
      return P.stone_shade
    elseif pebH < 12 then
      return P.water_mid
    else
      return P.water_sun
    end
  elseif dVal < 0.79 then
    return (pebH < 16) and P.water_deep or P.water_mid
  else
    return P.water_deep
  end
end

-- Curved 4px recessed riverbank wall (overhanging biome lip + exposed sunlit/shaded earth/rock/sand)
local function backBankPixel(u, v, bankDy, bNxG, bNzG, wP, wJ, wC, wD)
  local bankScreenNx = (bNxG - bNzG) * 0.707
  local bankSun = (bankScreenNx < 0.15)
  local bHash = fastHash100(floor(u * 8.0), floor(v * 16.0), 83)
  local hang = (fastHash100(floor(u * 16.0), floor(v * 16.0), 89) < 34) and 1 or 0

  -- Determine dominant bank material cleanly
  local isCanyon = (wC >= wP and wC >= wJ and wC >= wD)
  local isDelta  = (wD >= wP and wD >= wJ and wD > wC)
  local isJungle = (wJ > wP and wJ > wC and wJ > wD)

  if bankDy == 0 or (bankDy == 1 and hang == 1) then
    local nCol = L.packNormal(-bankScreenNx * 0.25, 0.62, 0.74)
    if isCanyon then
      return (bankSun and ((bHash < 48) and P.canyon_sun or P.canyon_mid) or P.canyon_shade), nCol
    elseif isDelta then
      return (bankSun and ((bHash < 52) and P.delta_sand or P.delta_shade) or P.delta_shade), nCol
    elseif isJungle then
      return (bankSun and ((bHash < 45) and P.jungle_mid or P.jungle_shade) or P.jungle_deep), nCol
    else
      return (bankSun and ((bHash < 45) and P.grass_mid or P.grass_shade) or P.grass_ao), nCol
    end
  elseif bankDy <= 2 then
    local nCol = L.packNormal(-bankScreenNx * 0.58, 0.14, 0.80)
    if isCanyon then
      return (bankSun and ((bHash < 40) and P.canyon_mid or P.canyon_shade) or P.canyon_deep), nCol
    elseif isDelta then
      return (bankSun and ((bHash < 45) and P.delta_shade or P.soil_hi) or P.soil_warm), nCol
    else
      if bHash < 14 then
        return (bankSun and P.stone_light or P.stone_mid), nCol
      elseif bHash < 24 then
        return P.stone_shade, nCol
      else
        return (bankSun and ((bHash < 55) and P.soil_hi or P.soil_warm) or P.soil_mid), nCol
      end
    end
  elseif bankDy == 3 then
    local nCol = L.packNormal(-bankScreenNx * 0.60, 0.05, 0.80)
    if isCanyon then
      return (bankSun and P.canyon_shade or P.canyon_deep), nCol
    elseif isDelta then
      return (bankSun and P.soil_warm or P.soil_mid), nCol
    else
      return (bankSun and P.soil_mid or P.soil_dark), nCol
    end
  else
    local nCol = L.packNormal(-bankScreenNx * 0.56, -0.06, 0.82)
    if isCanyon then
      return (bHash < 32) and P.soil_deep or P.canyon_deep, nCol
    elseif isDelta then
      return (bHash < 30) and P.soil_dark or P.soil_mid, nCol
    else
      return (bHash < 30) and P.soil_deep or P.soil_dark, nCol
    end
  end
end

-- ============================================================================
-- 10. Sculptural 22px Floating-Island Cutaway Strata Shaders (valley_slab_28!)
-- ============================================================================

local function cutawaySoilPixel(px, dy, sunlit)
  local wave = floor(
    sin(px * 0.085) * 1.4 +
    (fastNoise2D(px * 0.14, 2.7, sunlit and 141 or 157) - 0.5) * 2.2
  )
  local d = dy + wave
  local h = fastHash100(floor(px / 2), dy, sunlit and 163 or 167)
  local pebbleH = fastHash100(px, dy, sunlit and 179 or 191)

  if dy >= 6 and dy <= 16 and pebbleH < 3 then
    return sunlit and P.stone_mid or P.stone_shade,
           L.packNormal(sunlit and -0.52 or 0.52, 0.24, 0.82)
  end
  if dy >= 4 and dy <= 8 and (px % 19 == 3 or px % 27 == 11) and h < 62 then
    return P.soil_deep, sunlit and L.NORM_WALL_SW or L.NORM_WALL_SE
  end

  local bumpY = (fastNoise2D(px * 0.22, dy * 0.35, 197) - 0.5) * 0.22
  local nCol = L.packNormal(sunlit and -0.62 or 0.62, bumpY, 0.78)
  if sunlit then
    if dy <= 4 then return (h < 25) and P.soil_hi or P.soil_warm, nCol
    elseif d <= 9 then return (h < 18) and P.soil_hi or P.soil_warm, nCol
    elseif d <= 14 then return (h < 20) and P.soil_warm or P.soil_mid, nCol
    elseif d <= 18 then return (h < 16) and P.soil_mid or P.soil_dark, nCol
    else return P.soil_deep, nCol end
  else
    if dy <= 4 then return (h < 20) and P.soil_warm or P.soil_mid, nCol
    elseif d <= 9 then return (h < 16) and P.soil_warm or P.soil_mid, nCol
    elseif d <= 15 then return (h < 15) and P.soil_mid or P.soil_dark, nCol
    else return P.soil_deep, nCol end
  end
end

local function cutawaySandClayPixel(px, dy, sunlit)
  local wave = floor(sin(px * 0.075) * 1.2 + (fastNoise2D(px * 0.13, 4.1, sunlit and 203 or 211) - 0.5) * 2.0)
  local d = dy + wave
  local h = fastHash100(floor(px / 2), dy, sunlit and 223 or 229)
  local peb = fastHash100(px, dy, sunlit and 233 or 239)
  local nCol = L.packNormal(sunlit and -0.60 or 0.60, (fastNoise2D(px * 0.20, dy * 0.32, 241) - 0.5) * 0.18, 0.79)
  if dy >= 5 and dy <= 15 and peb < 3 then
    return sunlit and P.stone_light or P.stone_mid, nCol
  end
  if sunlit then
    if d <= 6 then return (h < 35) and P.delta_sand or P.delta_shade, nCol
    elseif d <= 11 then return (h < 32) and P.delta_shade or P.soil_hi, nCol
    elseif d <= 16 then return (h < 25) and P.soil_warm or P.soil_mid, nCol
    else return (h < 25) and P.soil_dark or P.soil_deep, nCol end
  else
    if d <= 6 then return (h < 30) and P.delta_shade or P.soil_hi, nCol
    elseif d <= 12 then return (h < 28) and P.soil_hi or P.soil_warm, nCol
    elseif d <= 17 then return (h < 25) and P.soil_mid or P.soil_dark, nCol
    else return P.soil_deep, nCol end
  end
end

local function cutawayCanyonPixel(px, dy, sunlit)
  local wave = floor(sin(px * 0.065) * 1.5 + (fastNoise2D(px * 0.12, 7.3, sunlit and 31 or 37) - 0.5) * 2.0)
  local d = dy + wave
  local h = fastHash100(floor(px / 3), dy, sunlit and 41 or 43)
  local nCol = L.packNormal(sunlit and -0.62 or 0.62, (fastNoise2D(px * 0.20, dy * 0.32, 47) - 0.5) * 0.22, 0.78)
  -- Carved horizontal geological rock strata seams
  if d == 6 or d == 13 or d == 18 then
    return (sunlit and P.canyon_deep or P.soil_deep), L.packNormal(sunlit and -0.56 or 0.56, -0.24, 0.79)
  end
  if sunlit then
    if d <= 5 then return (h < 40) and P.canyon_sun or P.canyon_mid, nCol
    elseif d <= 12 then return (h < 35) and P.canyon_mid or P.canyon_shade, nCol
    elseif d <= 17 then return (h < 35) and P.canyon_shade or P.canyon_deep, nCol
    else return P.soil_deep, nCol end
  else
    if d <= 5 then return (h < 35) and P.canyon_mid or P.canyon_shade, nCol
    elseif d <= 12 then return (h < 35) and P.canyon_shade or P.canyon_deep, nCol
    elseif d <= 17 then return (h < 45) and P.canyon_deep or P.soil_deep, nCol
    else return P.soil_deep, nCol end
  end
end

-- Heritage weathered pale limestone ashlar retaining wall along far-west Plains corner
-- sunlit=true (SW face at rot 0) is 100% bit-exact; sunlit=false (SE face at rot 3) steps 1 shade darker + flips X normal!
local function cutawayAshlarPixel(px, dy, sunlit)
  if sunlit == nil then sunlit = true end
  local sx = sunlit and -1.0 or 1.0
  local wallNorm = sunlit and L.NORM_WALL_SW or L.NORM_WALL_SE
  if dy == 4 or dy == 8 or dy == 12 then
    local mh = fastHash100(floor(px / 3), dy, 151)
    if mh < 11 then
      return (mh < 5) and P.grass_shade or P.pine_mid, L.packNormal(sx * 0.58, 0.14, 0.80)
    end
    return sunlit and P.stone_mortar or P.ink_sepia, L.packNormal(sx * 0.56, -0.18, 0.81)
  end
  local course = (dy <= 3) and 0 or ((dy <= 7) and 1 or ((dy <= 11) and 2 or 3))
  local blockW = (course % 2 == 0) and 12 or 10
  local shift  = (course % 2) * 5 + (course == 2 and 3 or 0)
  local localX = px + shift
  local bx     = localX % blockW
  local bIdx   = floor(localX / blockW)
  if bx == 0 then
    local mh = fastHash100(bIdx * 13, course * 19, 157)
    if mh < 12 and (dy == 1 or dy == 5) then
      return P.grass_shade, L.packNormal(sx * 0.58, 0.08, 0.81)
    end
    return sunlit and P.stone_mortar or P.ink_sepia, L.packNormal(sx * 0.46, 0.0, 0.89)
  end
  local h = fastHash100(bIdx * 17 + course * 29, course * 11, 163)
  local isTop = (dy == 1 or dy == 5 or dy == 9 or dy == 13)
  local isBot = (dy == 3 or dy == 7 or dy == 11 or dy == 14)
  if sunlit then
    if isTop then
      return (h < 52) and P.stone_crown or P.stone_sun, L.packNormal(-0.56, 0.28, 0.78)
    elseif isBot then
      return (h < 38) and P.stone_mid or P.stone_light, L.packNormal(-0.58, -0.22, 0.78)
    elseif bx == 1 then
      return P.stone_sun, L.packNormal(-0.70, 0.06, 0.71)
    elseif bx == blockW - 1 then
      return P.stone_mid, L.packNormal(-0.50, -0.04, 0.86)
    else
      if h < 34 then return P.stone_sun, wallNorm
      elseif h < 78 then return P.stone_light, wallNorm
      else return P.stone_mid, wallNorm end
    end
  else
    if isTop then
      return (h < 48) and P.stone_light or P.stone_mid, L.packNormal(0.56, 0.28, 0.78)
    elseif isBot then
      return (h < 42) and P.stone_mortar or P.stone_shade, L.packNormal(0.58, -0.22, 0.78)
    elseif bx == 1 then
      return P.stone_mid, L.packNormal(0.50, 0.06, 0.86)
    elseif bx == blockW - 1 then
      return P.stone_shade, L.packNormal(0.70, -0.04, 0.71)
    else
      if h < 34 then return P.stone_mid, wallNorm
      elseif h < 78 then return P.stone_shade, wallNorm
      else return P.stone_mortar, wallNorm end
    end
  end
end

-- ============================================================================
-- 11. Build Continuous 3072 x 1680 Master Canvas & Slice Plates for Any Rotation
-- ============================================================================

local function cleanIsolatedStrays(img, syncImg)
  local w, h = img.width, img.height
  local removed = 0
  local getPx = img.getPixel
  local isOp = L.isOpaque
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if isOp(getPx(img, x, y)) then
        local hasNb = false
        for oy = -1, 1 do
          local ny = y + oy
          if ny >= 0 and ny < h then
            for ox = -1, 1 do
              if not (ox == 0 and oy == 0) then
                local nx = x + ox
                if nx >= 0 and nx < w and isOp(getPx(img, nx, ny)) then
                  hasNb = true
                  break
                end
              end
            end
            if hasNb then break end
          end
        end
        if not hasNb then
          img:drawPixel(x, y, TRANSPARENT)
          if syncImg then
            syncImg:drawPixel(x, y, TRANSPARENT)
          end
          removed = removed + 1
        end
      end
    end
  end
  return removed
end

local function countOpaque(img)
  local w, h = img.width, img.height
  local cnt = 0
  local getPx = img.getPixel
  local isOp = L.isOpaque
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if isOp(getPx(img, x, y)) then
        cnt = cnt + 1
      end
    end
  end
  return cnt
end

local function fileExists(path)
  local fh = io.open(path, "rb")
  if fh then
    fh:close()
    return true
  end
  return false
end

local function stemForPlate(rot, tx, ty)
  if rot == 0 then
    return string.format("continent_slab_c%d_%d", tx, ty)
  else
    return string.format("continent_slab_r%d_c%d_%d", rot, tx, ty)
  end
end

local function scanExistingRotationPlates(rot)
  local plates = {}
  for ty = 0, PLATE_ROWS - 1 do
    for tx = 0, PLATE_COLS - 1 do
      local stem = stemForPlate(rot, tx, ty)
      local gndFile = stem .. "_ground.png"
      local nrmFile = stem .. "_ground_n.png"
      if fileExists(app.fs.joinPath(chunkDir, gndFile)) then
        local bedFile = stem .. "_river_bed.png"
        local mskFile = stem .. "_river_mask.png"
        local hasWater = fileExists(app.fs.joinPath(chunkDir, bedFile)) and fileExists(app.fs.joinPath(chunkDir, mskFile))
        table.insert(plates, {
          tx = tx,
          ty = ty,
          world_x = WORLD_ORIGIN_X + tx * PLATE_W,
          world_y = WORLD_ORIGIN_Y + ty * PLATE_H,
          w = PLATE_W,
          h = PLATE_H,
          has_water = hasWater,
          ground = gndFile,
          ground_n = nrmFile,
          river_bed = hasWater and bedFile or "",
          river_mask = hasWater and mskFile or "",
        })
      end
    end
  end
  return plates
end

local function buildContinentRotation(rot)
  local tRot = os.clock()
  ROT.set(rot)
  local R_SURF_H   = ROT.surfH
  local R_H_CANYON = ROT.hCanyon
  local R_V_NX, R_V_NY, R_V_NZ = ROT.vNx, ROT.vNy, ROT.vNz
  local R_C_NX, R_C_NY, R_C_NZ = ROT.cNx, ROT.cNy, ROT.cNz
  local upDlu, upDlv = ROT.upDlu, ROT.upDlv

  print(string.format(
    "[continent_slabs] rot=%d: Painting continuous sloped canvas...",
    rot
  ))

  local masterSpr = L.newSprite(CANVAS_W, CANVAS_H, {
    "river_bed",
    "ground_day",
    "river_mask",
    "ground_normal",
  })

  local bedImg  = L.getLayerImage(masterSpr, "river_bed", 1)
  local gndImg  = L.getLayerImage(masterSpr, "ground_day", 1)
  local rMask   = L.getLayerImage(masterSpr, "river_mask", 1)
  local normImg = L.getLayerImage(masterSpr, "ground_normal", 1)

  local plains = Image(CANVAS_W, CANVAS_H, ColorMode.RGB)
  local drawBed  = bedImg.drawPixel
  local drawGnd  = gndImg.drawPixel
  local drawMask = rMask.drawPixel
  local drawNorm = normImg.drawPixel

  -- Track exact topmost opaque Y per column for crisp NW/NE outer espresso ink outline
  local colMinY = {}
  for x = 0, CANVAS_W - 1 do colMinY[x] = 99999 end

  -- PASS 1: Strict Back-to-Front Painter's Order in rotated camera space (diag = rx + rz from 0 to 190)
  local function runPass1()
  for diag = 0, (GW - 1) + (GH - 1) do
    local rxStart = max(0, diag - (GH - 1))
    local rxEnd   = min(GW - 1, diag)
    for rx = rxStart, rxEnd do
      local rz = diag - rx
      local r0 = rz * VW + rx + 1
      local r1 = r0 + VW

      local hN = R_SURF_H[r0]
      local hE = R_SURF_H[r0 + 1]
      local hS = R_SURF_H[r1 + 1]
      local hW = R_SURF_H[r1]
      local baseH = min(min(hN, hE), min(hS, hW))
      local mask = (hN - baseH) + (hE - baseH) * 2 + (hS - baseH) * 4 + (hW - baseH) * 8

      -- Exact IsoGridMath + biome_sloped_tiles top-left pixel origin on 3072x1680 canvas!
      local ox = (rx - rz + GW - 1) * 16
      local oy = (rx + rz + 8) * 8 - (baseH - 1) * 8

      -- Smooth camera-space vertex normals + smoothed elevation for this rotated cell's 4 corners
      local vnx00, vny00, vnz00 = R_V_NX[r0],     R_V_NY[r0],     R_V_NZ[r0]
      local vnx10, vny10, vnz10 = R_V_NX[r0 + 1], R_V_NY[r0 + 1], R_V_NZ[r0 + 1]
      local vnx01, vny01, vnz01 = R_V_NX[r1],     R_V_NY[r1],     R_V_NZ[r1]
      local vnx11, vny11, vnz11 = R_V_NX[r1 + 1], R_V_NY[r1 + 1], R_V_NZ[r1 + 1]
      local cnx00, cny00, cnz00 = R_C_NX[r0],     R_C_NY[r0],     R_C_NZ[r0]
      local cnx10, cny10, cnz10 = R_C_NX[r0 + 1], R_C_NY[r0 + 1], R_C_NZ[r0 + 1]
      local cnx01, cny01, cnz01 = R_C_NX[r1],     R_C_NY[r1],     R_C_NZ[r1]
      local cnx11, cny11, cnz11 = R_C_NX[r1 + 1], R_C_NY[r1 + 1], R_C_NZ[r1 + 1]
      local hs00, hs10, hs01, hs11 = R_H_CANYON[r0], R_H_CANYON[r0 + 1], R_H_CANYON[r1], R_H_CANYON[r1 + 1]

      local mp = MASK_PIX[mask]
      local nPix = mp.n
      local mLx, mLy = mp.lx, mp.ly
      local mDu, mDv, mDh = mp.du, mp.dv, mp.dh
      local mFnx, mFny, mFnz, mRidge = mp.fnx, mp.fny, mp.fnz, mp.ridge

      for k = 1, nPix do
        local px = ox + mLx[k]
        local py = oy + mLy[k]
        if px >= 0 and px < CANVAS_W and py >= 0 and py < CANVAS_H then
          if py < colMinY[px] then colMinY[px] = py end

          local du = mDu[k]
          local dv = mDv[k]
          local u, v = ROT.toLogicalCont(rx + du, rz + dv)
          local hf = baseH + mDh[k]

          -- Continuous smooth biome weights sampled in logical (lu, lv) space (ZERO diamond steps!)
          local wP, wJ, wC, wD = sampleBiomeWeights(u, v)

          -- Fade the meadow treatment through the same logical biome blend.
          local inPlains = wP > 0.45 + 0.40 * (L.hash(px, py, 71) / 10000)
          if inPlains and (not atlantic or sampleRawRiverSdf(u,v)>-2.0) then plains:drawPixel(px, py, MASK_WHITE) end

          -- River SDF query in logical (lu, lv) space (fast exit > 1.8 tiles away from water!)
          local rSdf = riverSdf(u, v)
          local rSdfUp = 9.0
          local isOpenWater = false
          local isBackBank  = false

          if rSdf < 0.34 then
            rSdfUp = riverSdf(u + RIVER_DROP * upDlu, v + RIVER_DROP * upDlv)
            if rSdf < 0.0 then
              if rSdfUp < 0.0 then
                isOpenWater = true
              else
                isBackBank = true
              end
            end
            -- Paint seamless textured turquoise river bed under open water + 3px bank margin
            if rSdf < 0.30 or rSdfUp < 0.30 then
              local bCol = riverBedPixel(u, v, px, py, rSdf, rSdfUp, wP, wJ, wC, wD)
              drawBed(bedImg, px, py, bCol)
            end
          end

          if isOpenWater then
            drawMask(rMask,  px, py, MASK_WHITE)
            drawGnd(gndImg,  px, py, TRANSPARENT)
            drawNorm(normImg, px, py, TRANSPARENT)

          elseif isBackBank then
            -- Clear river_mask in case back-bank overlaps a previous water pixel
            drawMask(rMask, px, py, TRANSPARENT)
            local bankDy = 0
            for step = 1, RIVER_DROP do
              if riverSdf(u + step * upDlu, v + step * upDlv) < 0.0 then
                bankDy = step
              else
                break
              end
            end
            local bNxL, bNzL = riverNormal(u, v)
            local bNxR, bNzR = ROT.vecToScreen(bNxL, bNzL)
            local col, nCol = backBankPixel(u, v, bankDy, bNxR, bNzR, wP, wJ, wC, wD)
            drawGnd(gndImg,  px, py, col)
            drawNorm(normImg, px, py, nCol)

          else
            -- Opaque sloped/flat continuous 4-biome land!
            -- Always clear river_mask so foreground mountain peaks cleanly occlude any river behind!
            drawMask(rMask, px, py, TRANSPARENT)

            -- Silky-smooth C1 vertex normals (blend sharper sculptural C_N in Stone Canyon!)
            local idu = 1.0 - du
            local idv = 1.0 - dv
            local c00, c10, c01, c11 = idu * idv, du * idv, idu * dv, du * dv
            local snx = vnx00 * c00 + vnx10 * c10 + vnx01 * c01 + vnx11 * c11
            local sny = vny00 * c00 + vny10 * c10 + vny01 * c01 + vny11 * c11
            local snz = vnz00 * c00 + vnz10 * c10 + vnz01 * c01 + vnz11 * c11
            if wC > 0.05 then
              local scx = cnx00 * c00 + cnx10 * c10 + cnx01 * c01 + cnx11 * c11
              local scy = cny00 * c00 + cny10 * c10 + cny01 * c01 + cny11 * c11
              local scz = cnz00 * c00 + cnz10 * c10 + cnz01 * c01 + cnz11 * c11
              snx = snx + (scx - snx) * wC
              sny = sny + (scy - sny) * wC
              snz = snz + (scz - snz) * wC
            end
            local hSmooth = hs00 * c00 + hs10 * c10 + hs01 * c01 + hs11 * c11

            local nx = snx * 0.96 + mFnx[k] * 0.04
            local ny = sny * 0.96 + mFny[k] * 0.04
            local nz = snz * 0.96 + mFnz[k] * 0.04
            local nInv = 1.0 / sqrt(nx * nx + ny * ny + nz * nz)
            nx, ny, nz = nx * nInv, ny * nInv, nz * nInv

            local lit   = nx * LIGHT_X + ny * LIGHT_Y + nz * LIGHT_Z
            local steep = 1.0 - nz

            -- World-space continuous multi-scale painterly brushwork in logical (lu, lv) space!
            local qx = floor((u - v) * 8.0) * 0.125
            local qz = floor((u + v) * 4.0) * 0.25
            local nMacro = fastFbm2D(qx * 0.18 + 1.3, qz * 0.18 + 4.7, 31)
            local nMid   = fastFbm2Oct(u * 0.78 + 8.1, v * 0.78 + 2.9, 43)
            local bayer  = bayer2x2(px, py)

            local biomeId = pickPainterlyBiome(wP, wJ, wC, wD, nMid, bayer)
            local col, nCol
            local ravCol, ravNorm = nil, nil
            if rSdf > 0.5 then
              ravCol, ravNorm = RAV.shadePixel(u, v, px, py, bayer)
            end
            if ravCol ~= nil then
              col  = ravCol
              nCol = ravNorm
            else
              local extraBumpY = 0.0
              if biomeId == 0 then
                col = shadePlains(u, v, px, py, hf, lit, steep, rSdf, nMacro, nMid, bayer, wJ, wD, wC)
              elseif biomeId == 1 then
                col = shadeJungle(u, v, px, py, hf, lit, steep, rSdf, nMacro, nMid, bayer, wP, wC)
              elseif biomeId == 2 then
                col, extraBumpY = shadeCanyon(u, v, px, py, hf, hSmooth, lit, steep, rSdf, nMacro, nMid, bayer, wJ)
                extraBumpY = extraBumpY or 0.0
              else
                col = shadeDelta(u, v, px, py, hf, lit, steep, rSdf, nMacro, nMid, bayer, wP, wC)
              end
              local bumpX = (nMid - 0.5) * 0.14
              local bumpY = (nMacro - 0.5) * 0.08 + extraBumpY
              nCol = packWorldNormal(nx, ny, nz, bumpX, bumpY)
            end
            drawGnd(gndImg,  px, py, col)
            drawNorm(normImg, px, py, nCol)
          end
        end
      end
    end
  end
  end
  runPass1()

  print(string.format("[continent_slabs] rot=%d Pass 1 continuous 4-biome terrain complete (%.2fs)", rot, os.clock() - tRot))

  -- ============================================================================
  -- PASS 2: World-Seeded Botanical & Geological Micro-Details (All 4 Biomes!)
  -- ============================================================================

  local function gridToCanvas(lu, lv)
    local gx = max(0, min(GW - 1, floor(lu)))
    local gz = max(0, min(GH - 1, floor(lv)))
    local du = lu - gx
    local dv = lv - gz
    local r0 = gz * VW + gx + 1
    local r1 = r0 + VW
    local hf = SURF_H[r0] * (1.0 - du) * (1.0 - dv)
             + SURF_H[r0 + 1] * du * (1.0 - dv)
             + SURF_H[r1] * (1.0 - du) * dv
             + SURF_H[r1 + 1] * du * dv
    local ru, rv = ROT.logicalToCont(lu, lv)
    local wx = (ru - rv) * 16.0
    local wy = (ru + rv - GW) * 8.0 - (hf - 1.0) * 8.0
    return floor(wx - WORLD_ORIGIN_X + 0.5), floor(wy - WORLD_ORIGIN_Y + 0.5), hf, ru, rv
  end

  -- Prevent details on low tiles behind tall Canyon ridges from stamping onto foreground mountains (rot 1..3)
  local function isOccludedByFrontHill(ru, rv, hf)
    if rot == 0 then return false end
    for step = 1, 8 do
      local d = step * 0.5
      local fu = ru + d
      local fv = rv + d
      if fu >= GW or fv >= GH then break end
      local fx = max(0, min(GW - 1, floor(fu)))
      local fz = max(0, min(GH - 1, floor(fv)))
      local fdu = fu - fx
      local fdv = fv - fz
      local r0 = fz * VW + fx + 1
      local r1 = r0 + VW
      local hfFront = R_SURF_H[r0] * (1.0 - fdu) * (1.0 - fdv)
                    + R_SURF_H[r0 + 1] * fdu * (1.0 - fdv)
                    + R_SURF_H[r1] * (1.0 - fdu) * fdv
                    + R_SURF_H[r1 + 1] * fdu * fdv
      if hfFront >= hf + 2.0 * d - 0.15 then
        return true
      end
    end
    return false
  end

  local function isSafeDetailPx(px, py)
    if px < 4 or px >= CANVAS_W - 4 or py < 4 or py >= CANVAS_H - CLIFF_H - 4 then
      return false
    end
    return L.isOpaque(gndImg:getPixel(px, py))
  end

  for gz = 1, GH - 2 do
    for gx = 1, GW - 2 do
      local cIdx = gz * GW + gx + 1
      if not IS_RIVER[cIdx] and not IS_RAVINE[cIdx] then
        local r0 = gz * VW + gx + 1
        local r1 = r0 + VW
        local hN, hE, hS, hW = SURF_H[r0], SURF_H[r0 + 1], SURF_H[r1 + 1], SURF_H[r1]
        local isFlat = (hN == hE and hE == hS and hS == hW)
        local b = BIOMES[cIdx]
        local subs = (b == 0) and 3 or ((b == 1) and 2 or 2)

        for sub = 1, subs do
          local jx = (fastHash100(gx * 7 + sub, gz * 13, 121) * 0.01 - 0.5) * 0.80 + 0.5
          local jz = (fastHash100(gx * 11, gz * 5 + sub, 127) * 0.01 - 0.5) * 0.80 + 0.5
          local uS = gx + jx
          local vS = gz + jz
          local rDist = riverSdf(uS, vS)
          if rDist >= 0.28 then
            local px, py, hf, ruS, rvS = gridToCanvas(uS, vS)
            if (not isOccludedByFrontHill(ruS, rvS, hf))
              and isSafeDetailPx(px, py) and isSafeDetailPx(px + 1, py) and isSafeDetailPx(px, py - 1)
            then
              local kind = fastHash100(gx * 31 + sub, gz * 17 + sub * 5, 139)

              if b == 0 then
                -- Sunlit Plains: exact valley_slab_28 lush meadow tufts, clover & subtle daisies!
                if kind < 42 then
                  local tipC = (kind < 18) and P.grass_tip or P.grass_sun
                  drawGnd(gndImg, px,     py,     P.grass_shade)
                  drawGnd(gndImg, px + 1, py,     P.grass_shade)
                  drawGnd(gndImg, px,     py - 1, tipC)
                  drawNorm(normImg, px,     py - 1, L.packNormal(-0.18, 0.84, 0.51))
                  drawNorm(normImg, px + 1, py,     L.packNormal(0.12, 0.76, 0.64))
                elseif kind < 56 then
                  drawGnd(gndImg, px,     py,     P.crop_deep)
                  drawGnd(gndImg, px + 1, py,     P.crop_bright)
                  drawGnd(gndImg, px + 1, py - 1, P.crop_deep)
                  drawNorm(normImg, px + 1, py - 1, L.packNormal(-0.10, 0.85, 0.52))
                elseif kind < 63 and isSafeDetailPx(px + 2, py) then
                  -- Cream-and-gold meadow daisy cluster
                  drawGnd(gndImg, px,     py,     P.paper_ivory)
                  drawGnd(gndImg, px + 1, py,     P.ochre_light)
                  drawGnd(gndImg, px + 2, py,     P.paper_ivory)
                  drawGnd(gndImg, px + 1, py - 1, P.paper_ivory)
                  drawNorm(normImg, px + 1, py - 1, L.packNormal(-0.08, 0.88, 0.47))
                elseif kind < 67 and isSafeDetailPx(px, py + 1) then
                  -- Delicate blush meadow wildflower pair
                  drawGnd(gndImg, px,     py,     P.sakura_hi)
                  drawGnd(gndImg, px + 1, py,     P.sakura_light)
                  drawGnd(gndImg, px,     py + 1, P.crop_deep)
                  drawNorm(normImg, px,     py,     L.packNormal(-0.12, 0.86, 0.49))
                end

              elseif b == 1 then
                -- Deep Jungle: calm velvety mossy fern tufts & rare tropical pink orchids (zero dot noise!)
                if kind < 18 and isSafeDetailPx(px - 1, py) and isSafeDetailPx(px + 2, py) then
                  drawGnd(gndImg, px,     py + 1, P.jungle_deep)
                  drawGnd(gndImg, px + 1, py + 1, P.jungle_deep)
                  drawGnd(gndImg, px - 1, py,     P.jungle_mid)
                  drawGnd(gndImg, px,     py,     P.jungle_moss)
                  drawGnd(gndImg, px + 1, py,     P.jungle_mid)
                  drawGnd(gndImg, px,     py - 1, P.jungle_sun)
                  drawNorm(normImg, px,     py - 1, L.packNormal(-0.16, 0.86, 0.48))
                elseif kind < 30 then
                  drawGnd(gndImg, px,     py,     P.jungle_shade)
                  drawGnd(gndImg, px + 1, py,     P.jungle_moss)
                  drawGnd(gndImg, px,     py - 1, P.jungle_mid)
                  drawNorm(normImg, px,     py - 1, L.packNormal(-0.12, 0.85, 0.51))
                elseif kind < 33 and isSafeDetailPx(px, py + 1) then
                  -- Rare delicate tropical pink orchid cluster (#D984A0, rich warm harmony)
                  drawGnd(gndImg, px,     py + 1, P.jungle_deep)
                  drawGnd(gndImg, px + 1, py + 1, P.jungle_shade)
                  drawGnd(gndImg, px,     py,     P.jungle_blos)
                  drawGnd(gndImg, px + 1, py,     C.sakura_mid)
                  drawNorm(normImg, px,     py,     L.packNormal(-0.10, 0.88, 0.46))
                end

              elseif b == 2 and isFlat then
                -- Stone Canyon flat highland benches: subtle weathered sandstone scree pebbles
                if kind < 14 and isSafeDetailPx(px + 2, py) then
                  drawGnd(gndImg, px,     py - 1, P.canyon_dust)
                  drawGnd(gndImg, px + 1, py - 1, P.canyon_sun)
                  drawGnd(gndImg, px,     py,     P.canyon_mid)
                  drawGnd(gndImg, px + 1, py,     P.canyon_shade)
                  drawGnd(gndImg, px + 2, py,     P.canyon_shade)
                  drawNorm(normImg, px,     py - 1, L.packNormal(-0.24, 0.82, 0.52))
                  drawNorm(normImg, px + 1, py,     L.packNormal(0.24, 0.56, 0.79))
                elseif kind < 17 then
                  -- Sparse hardy foothill sage tuft
                  drawGnd(gndImg, px,     py,     P.canyon_shade)
                  drawGnd(gndImg, px + 1, py,     P.grass_ao)
                  drawGnd(gndImg, px,     py - 1, P.grass_shade)
                end

              elseif b == 3 then
                -- River Delta: soft clustered coastal sedge reeds right near damp banks + pale pebbles!
                if rDist < 0.85 and kind < 16 and isSafeDetailPx(px + 2, py) and isSafeDetailPx(px, py - 1) and isSafeDetailPx(px, py + 1) then
                  drawGnd(gndImg, px,     py + 1, P.delta_shade)
                  drawGnd(gndImg, px + 1, py + 1, P.soil_hi)
                  drawGnd(gndImg, px,     py,     P.crop_deep)
                  drawGnd(gndImg, px + 1, py,     P.grass_shade)
                  drawGnd(gndImg, px + 2, py,     P.crop_deep)
                  drawGnd(gndImg, px,     py - 1, P.grass_mid)
                  drawGnd(gndImg, px + 1, py - 1, P.crop_bright)
                  drawNorm(normImg, px,     py - 1, L.packNormal(-0.14, 0.84, 0.52))
                elseif rDist >= 1.1 and kind < 12 and isSafeDetailPx(px + 2, py) then
                  drawGnd(gndImg, px,     py,     P.stone_sun)
                  drawGnd(gndImg, px + 1, py,     P.stone_light)
                  drawGnd(gndImg, px + 2, py,     P.delta_shade)
                  drawNorm(normImg, px,     py,     L.packNormal(-0.18, 0.84, 0.51))
                end
              end
            end
          end
        end
      end
    end
  end

  -- PASS 2b: Smooth Mossy / Sandstone Creek Boulders Tucked Along Curved Riverbanks
  for gz = 2, GH - 3 do
    for gx = 2, GW - 3 do
      -- Keep narrow founding hamlet bridge crossing clean!
      local inBridgeZone = (gx >= 37 and gx <= 43 and gz >= 58 and gz <= 66)
      if not inBridgeZone and not IS_RIVER[gz * GW + gx + 1] then
        local u = gx + 0.5
        local v = gz + 0.5
        local rDist = riverSdf(u, v)
        if rDist >= 0.16 and rDist <= 0.42 then
          local h = fastHash100(gx * 13, gz * 17, 193)
          if h < 24 then
            local px, py, hf, ruS, rvS = gridToCanvas(u, v)
            if (not isOccludedByFrontHill(ruS, rvS, hf))
              and isSafeDetailPx(px - 1, py) and isSafeDetailPx(px + 2, py)
              and isSafeDetailPx(px, py - 1) and isSafeDetailPx(px, py + 1)
            then
              local b = BIOMES[gz * GW + gx + 1]
              local cTop, cMid, cSh, cBase
              if b == 2 then
                cTop, cMid, cSh, cBase = P.canyon_hi, P.canyon_sun, P.canyon_shade, P.canyon_deep
              elseif b == 3 then
                cTop, cMid, cSh, cBase = P.stone_sun, P.stone_light, P.delta_shade, P.soil_mid
              else
                cTop, cMid, cSh, cBase = P.stone_sun, P.stone_mid, P.stone_shade, P.grass_ao
              end
              drawGnd(gndImg, px,     py - 1, cTop)
              drawGnd(gndImg, px + 1, py - 1, P.stone_light)
              drawGnd(gndImg, px - 1, py,     P.stone_light)
              drawGnd(gndImg, px,     py,     cMid)
              drawGnd(gndImg, px + 1, py,     cSh)
              drawGnd(gndImg, px + 2, py,     P.stone_mortar)
              drawGnd(gndImg, px,     py + 1, cBase)
              drawGnd(gndImg, px + 1, py + 1, P.stone_mortar)
              drawNorm(normImg, px,     py - 1, L.packNormal(-0.26, 0.78, 0.56))
              drawNorm(normImg, px + 1, py - 1, L.packNormal(0.18, 0.78, 0.59))
              drawNorm(normImg, px,     py,     L.packNormal(-0.14, 0.52, 0.84))
              drawNorm(normImg, px + 1, py,     L.packNormal(0.28, 0.45, 0.85))
            end
          end
        end
      end
    end
  end

  -- PASS 2c: Tumbled Sandstone & Limestone Talus Rubble Boulders on Dry Canyon Ravine Floors!
  for gz = 2, GH - 3 do
    for gx = 2, GW - 3 do
      if IS_RAVINE[gz * GW + gx + 1] then
        for sub = 1, 3 do
          local jx = (fastHash100(gx * 19 + sub, gz * 7,  211) * 0.01 - 0.5) * 0.72 + 0.5
          local jz = (fastHash100(gx * 11, gz * 23 + sub, 223) * 0.01 - 0.5) * 0.72 + 0.5
          local uS = gx + jx
          local vS = gz + jz
          -- Seat tumbled stones strictly on the recessed ravine floor (below the active camera's 8px cliff wall!)
          if RAV.rimSdf(uS, vS) < -0.10 and RAV.rimSdf(uS + RAV.DROP * upDlu, vS + RAV.DROP * upDlv) < -0.06 then
            local px, py, hf, ruS, rvS = gridToCanvas(uS, vS)
            if (not isOccludedByFrontHill(ruS, rvS, hf))
              and isSafeDetailPx(px - 1, py) and isSafeDetailPx(px + 2, py)
              and isSafeDetailPx(px, py - 1) and isSafeDetailPx(px, py + 1)
            then
              local rk = fastHash100(gx * 37 + sub, gz * 13 + sub, 229)
              if rk < 38 then
                -- Sculpted 4x3 tumbled canyon sandstone boulder
                drawGnd(gndImg, px,     py - 1, P.canyon_dust)
                drawGnd(gndImg, px + 1, py - 1, P.canyon_mid)
                drawGnd(gndImg, px - 1, py,     P.canyon_mid)
                drawGnd(gndImg, px,     py,     P.canyon_shade)
                drawGnd(gndImg, px + 1, py,     P.canyon_deep)
                drawGnd(gndImg, px + 2, py,     P.soil_deep)
                drawGnd(gndImg, px,     py + 1, P.soil_deep)
                drawGnd(gndImg, px + 1, py + 1, P.soil_deep)
                drawNorm(normImg, px,     py - 1, L.packNormal(-0.28, 0.80, 0.53))
                drawNorm(normImg, px + 1, py - 1, L.packNormal(0.16, 0.78, 0.60))
                drawNorm(normImg, px,     py,     L.packNormal(-0.14, 0.52, 0.84))
                drawNorm(normImg, px + 1, py,     L.packNormal(0.30, 0.44, 0.85))
              elseif rk < 68 then
                -- Compact 3x2 pale fractured limestone scree chip
                drawGnd(gndImg, px,     py - 1, P.stone_mid)
                drawGnd(gndImg, px + 1, py - 1, P.stone_shade)
                drawGnd(gndImg, px,     py,     P.stone_mortar)
                drawGnd(gndImg, px + 1, py,     P.canyon_deep)
                drawGnd(gndImg, px + 2, py,     P.soil_deep)
                drawNorm(normImg, px,     py - 1, L.packNormal(-0.24, 0.82, 0.52))
                drawNorm(normImg, px + 1, py,     L.packNormal(0.24, 0.56, 0.79))
              end
            end
          end
        end
      end
    end
  end

  -- ============================================================================
  -- PASS 3: Sculptural 22px Floating-Island Cutaway Rim + Turquoise Water Outlets
  --         + Crisp 1px Warm Espresso Ink NW/NE Outer Frame
  -- ============================================================================

  local MID_X = GW*16-1 -- SW = 0..1535, SE = 1536..3071
  local X_MAX = CANVAS_W - 1

  local function frontRimY(px)
    if px <= MID_X then
      return -WORLD_ORIGIN_Y + floor(px / 2)
    else
      return -WORLD_ORIGIN_Y + floor((X_MAX - px) / 2)
    end
  end

  -- Convert outer front rim screen column px to continuous logical grid (lu, lv)
  local function rimPixelToGrid(px)
    if px <= MID_X then
      -- Active camera SW edge: rv = 95.85, ru = px / 16.0
      return ROT.toLogicalCont(px / 16.0, GH-.15)
    else
      -- Active camera SE edge: ru = 95.85, rv = 192.0 - px / 16.0
      return ROT.toLogicalCont(GW-.15, GW*2.0 - (px / 16.0))
    end
  end

  local frontRiverCut = {}
  for px = 0, X_MAX do
    local uR, vR = rimPixelToGrid(px)
    if riverSdf(uR, vR) < 0.0 then
      frontRiverCut[px] = true
    end
  end

  local bothRiverAtCorner = (frontRiverCut[MID_X] == true) and (frontRiverCut[MID_X + 1] == true)
  -- Heritage pale limestone ashlar retaining wall along far-west SW Plains corner
  local LIMESTONE_MAX_X = 368

  for px = 0, X_MAX do
    local yTop = frontRimY(px)
    local isSW = (px <= MID_X)
    local isRiverMouth = (frontRiverCut[px] == true)
    local isBankCheek = isRiverMouth and (
      (px > 0 and not frontRiverCut[px - 1]) or
      (px < X_MAX and not frontRiverCut[px + 1])
    )

    local uR, vR = rimPixelToGrid(px)
    local isLimestone
    if rot == 0 then
      isLimestone = isSW and (not isRiverMouth) and (px <= LIMESTONE_MAX_X)
    elseif rot == 3 then
      -- Exact same logical heritage Plains corner (lu <= 23, lv = 96) sits on SE front rim at rot=3!
      isLimestone = (not isSW) and (not isRiverMouth) and (vR >= 95.0 and uR <= 23.0)
    else
      isLimestone = false
    end

    local wP, wJ, wC, wD = sampleBiomeWeights(uR, vR)
    local isJungleRim = (wJ > wP and wJ > wC and wJ > wD)
    local isCanyonRim = (not isJungleRim) and (wC > wP and wC > wD)
    local isDeltaRim  = (not isJungleRim) and (not isCanyonRim) and (wD >= wP and wD >= wC)

    local turfDip = 2 + (fastHash100(floor(px / 2), 37, 161) % 3)
    if (px % 7 == 2) then turfDip = min(4, turfDip + 1) end

    for dy = 0, CLIFF_H do
      local py = yTop + dy
      if py >= 0 and py < CANVAS_H then
        local col, nCol
        local wallNorm = isSW and L.NORM_WALL_SW or L.NORM_WALL_SE

        if dy == CLIFF_H then
          col  = P.ink
          nCol = wallNorm
          drawMask(rMask, px, py, TRANSPARENT)

        elseif (px == 0 or px == X_MAX) and ((not isRiverMouth) or dy >= RIVER_DROP) then
          col  = P.ink
          nCol = wallNorm
          drawMask(rMask, px, py, TRANSPARENT)

        elseif px == MID_X and dy >= 1 and (not bothRiverAtCorner) then
          col  = P.ink
          nCol = L.packNormal(0.0, 0.0, 1.0)
          drawMask(rMask, px, py, TRANSPARENT)

        elseif isRiverMouth then
          local nxFace = isSW and -0.56 or 0.56
          if isBankCheek then
            drawMask(rMask, px, py, TRANSPARENT)
            if dy == 0 then
              if isDeltaRim then
                col = isSW and P.delta_sand or P.delta_shade
              elseif isCanyonRim then
                col = isSW and P.canyon_sun or P.canyon_mid
              elseif isJungleRim then
                col = isSW and P.jungle_shade or P.jungle_deep
              else
                col = isSW and P.grass_shade or P.grass_ao
              end
              nCol = L.packNormal(isSW and -0.42 or 0.42, 0.55, 0.72)
            elseif dy <= 2 then
              col  = isDeltaRim and (isSW and P.delta_shade or P.soil_hi) or (isSW and P.soil_warm or P.soil_mid)
              nCol = wallNorm
            elseif dy <= 4 then
              col  = isSW and P.soil_mid or P.soil_dark
              nCol = wallNorm
            elseif dy <= 17 then
              col  = isSW and P.soil_dark or P.soil_deep
              nCol = wallNorm
            else
              col  = P.soil_deep
              nCol = wallNorm
            end

          elseif dy < RIVER_DROP then
            -- Recessed 4px open water surface extending cleanly to the cutaway meniscus lip!
            col  = TRANSPARENT
            nCol = TRANSPARENT
            drawMask(rMask, px, py, MASK_WHITE)
            local rSdf = riverSdf(uR, vR)
            local depthFrac = max(0.0, min(1.0, (-rSdf) / 1.65))
            local bCol
            if depthFrac < 0.24 then bCol = P.water_bright
            elseif depthFrac < 0.54 then bCol = P.water_sun
            elseif depthFrac < 0.80 then bCol = P.water_mid
            else bCol = P.water_deep end
            drawBed(bedImg, px, py, bCol)

          else
            -- Translucent deep turquoise water cutaway cross-section with crisp #EDF9FA foam lip!
            drawMask(rMask, px, py, TRANSPARENT)
            local wdy = dy - RIVER_DROP
            local shimmer = (px % 7 == 2 or px % 7 == 3 or px % 11 == 5)
            local peb = fastHash100(px, dy, 169)
            if px == MID_X and bothRiverAtCorner then
              col  = (wdy == 0) and P.water_bright or ((wdy <= 12) and P.water_deep or P.soil_deep)
              nCol = L.packNormal(0.0, 0.0, 1.0)
            elseif wdy == 0 then
              col  = isSW and P.water_foam or P.water_bright
              nCol = L.packNormal(nxFace * 0.6, 0.65, 0.69)
            elseif wdy <= 3 then
              if isSW then
                col = (shimmer and wdy <= 2) and P.water_foam or P.water_bright
              else
                col = (shimmer and wdy <= 2) and P.water_bright or P.water_sun
              end
              nCol = L.packNormal(nxFace, 0.16, 0.81)
            elseif wdy <= 8 then
              if isSW then
                col = (shimmer and wdy % 2 == 0) and P.water_bright or P.water_sun
              else
                col = (shimmer and wdy % 2 == 0) and P.water_sun or P.water_mid
              end
              nCol = wallNorm
            elseif wdy <= 11 then
              if isSW then
                col = (shimmer and wdy == 10) and P.water_sun or P.water_mid
              else
                col = (shimmer and wdy == 10) and P.water_mid or P.water_deep
              end
              nCol = wallNorm
            elseif wdy <= 13 then
              if peb < 18 then
                col = (peb < 9) and P.stone_mid or P.stone_shade
              else
                col = P.water_deep
              end
              nCol = wallNorm
            elseif wdy <= 15 then
              col  = isSW and P.soil_dark or P.soil_deep
              nCol = wallNorm
            else
              col  = P.soil_deep
              nCol = wallNorm
            end
          end

        elseif isLimestone then
          drawMask(rMask, px, py, TRANSPARENT)
          if dy == 0 then
            col  = (px % 5 == 0) and P.grass_shade or P.ink_sepia
            nCol = L.packNormal(isSW and -0.42 or 0.42, 0.56, 0.71)
          elseif dy <= 14 then
            col, nCol = cutawayAshlarPixel(px, dy, isSW)
          elseif dy == 15 then
            col  = P.ink_sepia
            nCol = L.packNormal(isSW and -0.56 or 0.56, -0.18, 0.81)
          elseif dy <= 18 then
            col  = (fastHash100(px, dy, 173) < 34) and (isSW and P.soil_warm or P.soil_mid) or (isSW and P.soil_mid or P.soil_dark)
            nCol = wallNorm
          elseif dy <= 20 then
            col  = (dy == 19) and (isSW and P.soil_dark or P.soil_deep) or P.soil_deep
            nCol = wallNorm
          else
            col  = P.soil_deep
            nCol = wallNorm
          end

        elseif isJungleRim then
          -- Deep Jungle lush emerald mossy canopy fringe + rich cocoa soil strata
          drawMask(rMask, px, py, TRANSPARENT)
          if dy == 0 then
            col  = isSW and P.jungle_sun or P.jungle_mid
            nCol = L.packNormal(isSW and -0.25 or 0.25, 0.72, 0.65)
          elseif dy == 1 then
            col  = isSW and P.jungle_mid or P.jungle_shade
            nCol = L.packNormal(isSW and -0.45 or 0.45, 0.36, 0.82)
          elseif dy <= turfDip then
            col  = (dy == turfDip) and P.jungle_deep or (isSW and P.jungle_shade or P.jungle_deep)
            nCol = L.packNormal(isSW and -0.58 or 0.58, 0.08, 0.81)
          elseif dy == turfDip + 1 then
            col  = isSW and P.soil_dark or P.soil_deep
            nCol = wallNorm
          else
            col, nCol = cutawaySoilPixel(px, dy, isSW)
          end

        elseif isCanyonRim then
          drawMask(rMask, px, py, TRANSPARENT)
          if dy == 0 then
            col  = isSW and P.canyon_hi or P.canyon_sun
            nCol = L.packNormal(isSW and -0.25 or 0.25, 0.72, 0.65)
          elseif dy == 1 then
            col  = isSW and P.canyon_sun or P.canyon_mid
            nCol = L.packNormal(isSW and -0.45 or 0.45, 0.36, 0.82)
          else
            col, nCol = cutawayCanyonPixel(px, dy, isSW)
          end

        elseif isDeltaRim then
          drawMask(rMask, px, py, TRANSPARENT)
          local sandDip = min(3, turfDip)
          if dy == 0 then
            col  = isSW and P.delta_sand or P.delta_shade
            nCol = L.packNormal(isSW and -0.25 or 0.25, 0.72, 0.65)
          elseif dy <= sandDip then
            col  = (dy == sandDip) and P.soil_hi or P.delta_shade
            nCol = L.packNormal(isSW and -0.48 or 0.48, 0.28, 0.82)
          else
            col, nCol = cutawaySandClayPixel(px, dy, isSW)
          end

        else
          -- Sunlit Plains lush overhanging mossy turf fringe + organic cocoa soil strata
          drawMask(rMask, px, py, TRANSPARENT)
          if dy == 0 then
            col  = isSW and P.grass_sun or P.grass_mid
            nCol = L.packNormal(isSW and -0.25 or 0.25, 0.72, 0.65)
          elseif dy == 1 then
            col  = isSW and P.grass_mid or P.grass_shade
            nCol = L.packNormal(isSW and -0.45 or 0.45, 0.36, 0.82)
          elseif dy <= turfDip then
            col  = (dy == turfDip) and P.grass_ao or (isSW and P.grass_shade or P.grass_ao)
            nCol = L.packNormal(isSW and -0.58 or 0.58, 0.08, 0.81)
          elseif dy == turfDip + 1 then
            col  = isSW and P.soil_dark or P.soil_deep
            nCol = wallNorm
          else
            col, nCol = cutawaySoilPixel(px, dy, isSW)
          end
        end

        if col ~= nil then
          drawGnd(gndImg, px, py, col)
          drawNorm(normImg, px, py, nCol)
        end
      end
    end
  end

  -- Crisp 1px warm espresso ink outer edge along the NW & NE upper diamond perimeter
  for px = 0, X_MAX do
    local topY = colMinY[px]
    if topY > 0 and topY < CANVAS_H then
      -- Only outline opaque land top edge (never over open water)
      if L.isOpaque(gndImg:getPixel(px, topY)) then
        drawGnd(gndImg,  px, topY - 1, P.ink)
        drawNorm(normImg, px, topY - 1, L.NORM_GROUND)
      end
    end
  end

  local detail = dofile(app.fs.joinPath(scriptDir, "iso_plains_detail.lua"))
  detail(L, C, gndImg, bedImg, rMask, plains, ROT.toLogicalCont)

  print(string.format("[continent_slabs] rot=%d Pass 2+3 details & 22px cutaway complete (%.2fs). Slicing plates...", rot, os.clock() - tRot))

  -- ============================================================================
  -- PASS 4: Slice Into 4x3 (768x560) Native Aseprite Plates + Stray Cleanup
  -- ============================================================================

  local manifestPlates = {}

  for ty = 0, PLATE_ROWS - 1 do
    for tx = 0, PLATE_COLS - 1 do
      local px0 = tx * PLATE_W
      local py0 = ty * PLATE_H
      local worldX = WORLD_ORIGIN_X + px0
      local worldY = WORLD_ORIGIN_Y + py0

      local plateSpr = L.newSprite(PLATE_W, PLATE_H, {
        "river_bed",
        "ground_day",
        "river_mask",
        "ground_normal",
      })

      local pBed  = L.getLayerImage(plateSpr, "river_bed", 1)
      local pGnd  = L.getLayerImage(plateSpr, "ground_day", 1)
      local pMask = L.getLayerImage(plateSpr, "river_mask", 1)
      local pNorm = L.getLayerImage(plateSpr, "ground_normal", 1)

      local offset = Point(-px0, -py0)
      pBed:drawImage(bedImg,   offset)
      pGnd:drawImage(gndImg,   offset)
      pMask:drawImage(rMask,   offset)
      pNorm:drawImage(normImg, offset)

      -- Guarantee 0 isolated 1x1 strays on each sliced plate and 1:1 ground/normal alpha match!
      cleanIsolatedStrays(pGnd, pNorm)
      cleanIsolatedStrays(pBed, nil)
      L.syncNormalMap(pGnd, nil, pNorm, 0, 0, PLATE_W - 1, PLATE_H - 1, L.NORM_GROUND, L.NORM_GROUND)

      local gndCnt  = countOpaque(pGnd)
      local maskCnt = countOpaque(pMask)
      local bedCnt  = countOpaque(pBed)

      if gndCnt > 0 or maskCnt > 0 then
        local stem = stemForPlate(rot, tx, ty)
        local asePath = app.fs.joinPath(aseDir, stem .. ".aseprite")
        local gndFile = stem .. "_ground.png"
        local nrmFile = stem .. "_ground_n.png"
        local bedFile = ""
        local mskFile = ""
        local hasWater = (maskCnt > 0 and bedCnt > 0)

        plateSpr:saveCopyAs(asePath)
        L.exportLayerPNG(plateSpr, "ground_day",    app.fs.joinPath(chunkDir, gndFile))
        L.exportLayerPNG(plateSpr, "ground_normal", app.fs.joinPath(chunkDir, nrmFile))

        if hasWater then
          bedFile = stem .. "_river_bed.png"
          mskFile = stem .. "_river_mask.png"
          L.exportLayerPNG(plateSpr, "river_bed",  app.fs.joinPath(chunkDir, bedFile))
          L.exportLayerPNG(plateSpr, "river_mask", app.fs.joinPath(chunkDir, mskFile))
        else
          os.remove(app.fs.joinPath(chunkDir, stem .. "_river_bed.png"))
          os.remove(app.fs.joinPath(chunkDir, stem .. "_river_mask.png"))
        end

        table.insert(manifestPlates, {
          tx = tx,
          ty = ty,
          world_x = worldX,
          world_y = worldY,
          w = PLATE_W,
          h = PLATE_H,
          has_water = hasWater,
          ground = gndFile,
          ground_n = nrmFile,
          river_bed = bedFile,
          river_mask = mskFile,
          ground_px = gndCnt,
          water_px = maskCnt,
        })

        print(string.format(
          "  [rot=%d] Exported %s (%dx%d at world %d,%d | ground=%d px, water=%d px, has_water=%s)",
          rot, stem, PLATE_W, PLATE_H, worldX, worldY, gndCnt, maskCnt, tostring(hasWater)
        ))
      else
        print(string.format("  [rot=%d] Skipped empty plate c%d_%d", rot, tx, ty))
      end

      plateSpr:close()
    end
  end

  masterSpr:close()
  collectgarbage("collect")
  print(string.format("[continent_slabs] rot=%d DONE (%d plates in %.2fs).", rot, #manifestPlates, os.clock() - tRot))
  return manifestPlates
end

-- ============================================================================
-- 12. Execute Requested Rotations (Default 0..3) & Write Backward-Compatible Manifest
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

-- Opt-in study. Keep the authored continent and the regular export byte-for-byte intact.
if app.params and app.params.wetland == "1" then
  dofile(app.fs.joinPath(scriptDir,"canopy_banks.lua"))({
    L=L, P=P, ROT=ROT, dir=chunkDir, root=root, ase=aseDir, stem=stemForPlate,
    bed=riverBedPixel, bank=backBankPixel, river=riverSdf, noise=fastNoise2D,
    mask=MASK_WHITE, clean=cleanIsolatedStrays, drop=RIVER_DROP,
  })
  return
end

local TARGET_ROTS = parseRotList(app.params and app.params["rots"] or "")

app.fs.makeAllDirectories(aseDir)
app.fs.makeAllDirectories(chunkDir)

print(string.format(
  "[continent_slabs] Prep complete (%.2fs). Building rotations: %s",
  os.clock() - tStart, table.concat(TARGET_ROTS, ",")
))

local rotationsPlates = {}
for _, rot in ipairs(TARGET_ROTS) do
  rotationsPlates[rot] = buildContinentRotation(rot)
end

-- Populate any non-rebuilt rotation entries from existing disk exports so manifest stays complete!
for rot = 0, 3 do
  if not rotationsPlates[rot] then
    local scanned = scanExistingRotationPlates(rot)
    if #scanned > 0 then
      rotationsPlates[rot] = scanned
    end
  end
end

local rot0Plates = rotationsPlates[0] or {}

local function appendPlateArrayJson(lines, plates, indent)
  for i, p in ipairs(plates) do
    local comma = (i < #plates) and "," or ""
    table.insert(lines, indent .. "{")
    table.insert(lines, string.format('%s  "tx": %d,', indent, p.tx))
    table.insert(lines, string.format('%s  "ty": %d,', indent, p.ty))
    table.insert(lines, string.format('%s  "world_x": %d,', indent, p.world_x))
    table.insert(lines, string.format('%s  "world_y": %d,', indent, p.world_y))
    table.insert(lines, string.format('%s  "w": %d,', indent, p.w))
    table.insert(lines, string.format('%s  "h": %d,', indent, p.h))
    table.insert(lines, string.format('%s  "has_water": %s,', indent, p.has_water and "true" or "false"))
    table.insert(lines, string.format('%s  "ground": "%s",', indent, p.ground))
    table.insert(lines, string.format('%s  "ground_n": "%s",', indent, p.ground_n))
    table.insert(lines, string.format('%s  "river_bed": "%s",', indent, p.river_bed))
    table.insert(lines, string.format('%s  "river_mask": "%s"', indent, p.river_mask))
    table.insert(lines, indent .. "}" .. comma)
  end
end

local manifestPath = app.fs.joinPath(chunkDir, "continent_slab_manifest.json")
local lines = {
  "{",
  '  "version": 1,',
  string.format('  "seed": %d,', LAYOUT.seed),
  string.format('  "grid_w": %d,', GW),
  string.format('  "grid_h": %d,', GH),
  string.format('  "world_origin": [%d, %d],', WORLD_ORIGIN_X, WORLD_ORIGIN_Y),
  string.format('  "canvas_size": [%d, %d],', CANVAS_W, CANVAS_H),
  string.format('  "plate_size": [%d, %d],', PLATE_W, PLATE_H),
  string.format('  "plate_cols": %d,', PLATE_COLS),
  string.format('  "plate_rows": %d,', PLATE_ROWS),
  string.format('  "cliff_h": %d,', CLIFF_H),
  string.format('  "river_drop": %d,', RIVER_DROP),
  '  "plates": [',
}
appendPlateArrayJson(lines, rot0Plates, "    ")
table.insert(lines, "  ],")
table.insert(lines, '  "rotations": {')

local rotOrder = {}
for rot = 0, 3 do
  if rotationsPlates[rot] and #rotationsPlates[rot] > 0 then
    table.insert(rotOrder, rot)
  end
end
for ri, rot in ipairs(rotOrder) do
  local rComma = (ri < #rotOrder) and "," or ""
  table.insert(lines, string.format('    "%d": [', rot))
  appendPlateArrayJson(lines, rotationsPlates[rot], "      ")
  table.insert(lines, "    ]" .. rComma)
end
table.insert(lines, "  }")
table.insert(lines, "}")

local mfh = io.open(manifestPath, "w")
if not mfh then
  error("Failed to write manifest: " .. tostring(manifestPath))
end
mfh:write(table.concat(lines, "\n") .. "\n")
mfh:close()

print(string.format(
  "[continent_slabs] ALL DONE! Wrote manifest (%s) covering %d rotation(s) in %.2fs.",
  manifestPath, #rotOrder, os.clock() - tStart
))
