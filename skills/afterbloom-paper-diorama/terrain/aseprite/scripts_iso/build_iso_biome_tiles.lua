-- Generates Afterbloom Step 9A 4-Biome Continent Native Aseprite Tile & Cliff Sheets:
--   1. aseprite/iso/biome_ground_tiles.aseprite ->
--        godot/assets/iso/tiles/biome_ground_tiles.png   (256 x 64, 8x4 cells of 32x16)
--        godot/assets/iso/tiles/biome_ground_tiles_n.png (256 x 64, +Y UP faceted normals)
--   2. aseprite/iso/canyon_cliff_walls.aseprite ->
--        godot/assets/iso/tiles/canyon_cliff_walls.png      (256 x 68, 8x2 cells of 32x34; cols 0..4 18px cliffs, cols 5..7 12px cutaway skirts)
--        godot/assets/iso/tiles/canyon_cliff_walls_n.png    (256 x 68, +Y UP faceted normals)
--        godot/assets/iso/tiles/canyon_cliff_walls_emit.png (256 x 68, clean transparent; crystal glow in props_canyon_minerals_emit.png)
--
-- Strictly locked to aseprite/palettes/afterbloom_iso_paper.gpl (96 colors).
-- Binary alpha only (0 or 255), zero #000000, zero #FFFFFF, zero Mayor Crimson #C63F35.
-- Light direction: upper-left Studio Ghibli sun (top brightest, SW warm-lit, SE cool-shaded).

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local aseDir  = app.fs.joinPath(root, "aseprite", "iso")
local tileDir = app.fs.joinPath(root, "godot", "assets", "iso", "tiles")

-- ============================================================================
-- Quantized Faceted +Y UP Tangent-Space Normals
-- Matches iso_diorama_grade.gdshader sun_dir = vec3(-0.60, 0.72, 0.35)
-- ============================================================================
local N_GROUND       = L.NORM_GROUND                           -- (0.00,  0.78, 0.62) calm ground plane
local N_GND_LIT      = L.packNormal(-0.22,  0.78, 0.58)        -- upper-left catching grass/stone ridge
local N_GND_SHADE    = L.packNormal( 0.22,  0.70, 0.68)        -- lower-right facing facet
local N_GND_CREV     = L.packNormal( 0.14,  0.54, 0.83)        -- shallow rock fissure / mortar groove
local N_GND_MOUND    = L.packNormal(-0.14,  0.86, 0.49)        -- sunlit cushion moss / pebble crown
local N_WATER_FLAT   = L.packNormal( 0.00,  0.86, 0.51)        -- calm estuary / river surface
local N_WATER_RIPPLE = L.packNormal(-0.18,  0.84, 0.51)        -- subtle sparkling ripple catchlight

-- Carved stepped sandstone ramp normals (SW slope faces lower-left, SE slope faces lower-right)
local N_RAMP_SW_TREAD = L.packNormal(-0.14,  0.84, 0.52)       -- sunlit stair tread
local N_RAMP_SW_RISER = L.packNormal(-0.56,  0.16, 0.81)       -- sunlit-warm SW vertical riser
local N_RAMP_SW_LIP   = L.packNormal(-0.34,  0.62, 0.71)       -- beveled sunlit stair nosing
local N_RAMP_SE_TREAD = L.packNormal( 0.10,  0.82, 0.56)       -- stair tread on SE ramp
local N_RAMP_SE_RISER = L.packNormal( 0.58,  0.14, 0.80)       -- cool-shaded SE vertical riser
local N_RAMP_SE_LIP   = L.packNormal( 0.30,  0.58, 0.76)       -- beveled SE stair nosing

-- Vertical cliff wall & cutaway skirt normals
local N_SW_FACE  = L.NORM_WALL_SW                              -- (-0.62,  0.00, 0.78)
local N_SW_LIP   = L.packNormal(-0.46,  0.40, 0.79)            -- sunlit upper lip / rock bevel
local N_SW_UNDER = L.packNormal(-0.56, -0.30, 0.77)            -- recessed horizontal strata underside
local N_SW_CRACK = L.packNormal(-0.42, -0.10, 0.90)            -- vertical rock fissure
local N_SW_FACET_L = L.packNormal(-0.74,  0.22, 0.63)          -- sharp protruding ore/crystal left facet
local N_SW_FACET_R = L.packNormal(-0.36, -0.18, 0.92)          -- angled ore/crystal shadow facet

local N_SE_FACE  = L.NORM_WALL_SE                              -- ( 0.62,  0.00, 0.78)
local N_SE_LIP   = L.packNormal( 0.46,  0.38, 0.80)            -- shaded upper rim bevel
local N_SE_UNDER = L.packNormal( 0.56, -0.30, 0.77)            -- recessed horizontal strata underside
local N_SE_CRACK = L.packNormal( 0.42, -0.10, 0.90)            -- vertical rock fissure
local N_SE_FACET_L = L.packNormal( 0.34,  0.24, 0.91)          -- catching-light ore/crystal bevel on SE
local N_SE_FACET_R = L.packNormal( 0.74, -0.18, 0.65)          -- deep-shaded ore/crystal right facet

-- Helper: plot albedo + normal atomically inside a 32x16 diamond cell
local function plotDiamondPx(img, nImg, ox, oy, lx, ly, col, nCol)
  if L.inDiamond32x16(lx, ly) then
    L.px(img, ox + lx, oy + ly, col)
    L.px(nImg, ox + lx, oy + ly, nCol or N_GROUND)
  end
end

-- Helper: fill exact 288-pixel 32x16 diamond using callback fn(lx, ly) -> col, norm
local function fillDiamondN(img, nImg, ox, oy, fn)
  for ly = 0, 15 do
    local xl, xr = L.diamond32x16Span(ly)
    for lx = xl, xr do
      local col, nCol = fn(lx, ly)
      L.px(img, ox + lx, oy + ly, col)
      L.px(nImg, ox + lx, oy + ly, nCol or N_GROUND)
    end
  end
end

-- Helper: measure distance inside 32x16 diamond from outer perimeter (0 = edge pixel)
local function diamondEdgeDist(lx, ly)
  local xl, xr = L.diamond32x16Span(ly)
  if not xl then return -1 end
  return math.min(lx - xl, xr - lx, ly, 15 - ly)
end

-- ============================================================================
-- SHEET 1: BIOME GROUND TILES (256 x 64 = 8 x 4 cells of 32 x 16)
-- ============================================================================
do
  local spr = L.newSprite(256, 64, { "albedo", "normal" })
  local img  = L.getLayerImage(spr, "albedo", 1)
  local nImg = L.getLayerImage(spr, "normal", 1)

  local function cellXY(col, row)
    return col * 32, row * 16
  end

  -- Calm painted meadow base (matches build_iso_terrain.lua pastel pastoral harmony)
  local function plainsMeadowPx(lx, ly, seed)
    local gx = math.floor(lx / 3)
    local gy = math.floor(ly / 2)
    local h  = L.hash(gx, gy, seed) % 100
    local h2 = L.hash(lx, ly, seed + 31) % 100
    local ed = diamondEdgeDist(lx, ly)
    -- Keep outer 1px rim calm mid/sun so large fields have zero diamond grid seams
    if ed <= 1 then
      if h < 52 then return C.grass_sun, N_GROUND end
      return C.grass_mid, N_GROUND
    end
    if h < 42 then
      return C.grass_sun, N_GROUND
    elseif h < 85 then
      return C.grass_mid, N_GROUND
    else
      if h2 < 38 then
        return C.grass_tip, N_GND_LIT
      end
      return C.grass_sun, N_GROUND
    end
  end

  local function drawMeadowTuft(ox, oy, lx, ly, cBase, cTip)
    plotDiamondPx(img, nImg, ox, oy, lx,     ly,     cBase, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, lx + 1, ly,     cBase, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, lx,     ly - 1, cTip,  N_GND_LIT)
  end

  -- --------------------------------------------------------------------------
  -- ROW 0: BIOME_PLAINS (y = 0..15)
  -- --------------------------------------------------------------------------

  -- (0,0) Sunlit Meadow A
  do
    local ox, oy = cellXY(0, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return plainsMeadowPx(lx, ly, 1101)
    end)
    drawMeadowTuft(ox, oy, 9,  6, C.grass_shade, C.grass_mid)
    drawMeadowTuft(ox, oy, 20, 9, C.grass_shade, C.grass_mid)
    drawMeadowTuft(ox, oy, 14, 12, C.grass_shade, C.grass_tip)
  end

  -- (1,0) Sunlit Meadow B (gentle sunlit sweep variant)
  do
    local ox, oy = cellXY(1, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local gx = math.floor((lx + 2) / 3)
      local gy = math.floor((ly + 1) / 2)
      local h  = L.hash(gx, gy, 1123) % 100
      local ed = diamondEdgeDist(lx, ly)
      if ed <= 1 then
        return (h < 50) and C.grass_sun or C.grass_mid, N_GROUND
      end
      if h < 20 then
        return C.grass_tip, N_GND_LIT
      elseif h < 62 then
        return C.grass_sun, N_GROUND
      elseif h < 92 then
        return C.grass_mid, N_GROUND
      else
        return C.grass_shade, N_GND_SHADE
      end
    end)
    drawMeadowTuft(ox, oy, 12, 5, C.grass_shade, C.grass_tip)
    drawMeadowTuft(ox, oy, 22, 8, C.grass_shade, C.grass_mid)
    drawMeadowTuft(ox, oy, 10, 10, C.grass_shade, C.grass_mid)
  end

  -- (2,0) Wildflower Clover (restrained miniature daisies + blush sakura petals)
  do
    local ox, oy = cellXY(2, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return plainsMeadowPx(lx, ly, 1151)
    end)
    drawMeadowTuft(ox, oy, 7,  8, C.grass_shade, C.grass_mid)
    drawMeadowTuft(ox, oy, 21, 6, C.grass_shade, C.grass_mid)
    -- Daisy A
    plotDiamondPx(img, nImg, ox, oy, 11, 6, C.paper_ivory, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 12, 6, C.ochre_light, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 13, 6, C.paper_ivory, N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 12, 5, C.paper_ivory, N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 12, 7, C.grass_shade, N_GND_SHADE)
    -- Daisy B
    plotDiamondPx(img, nImg, ox, oy, 18, 10, C.paper_ivory, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 19, 10, C.ochre_light, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 19, 9,  C.paper_ivory, N_GND_LIT)
    -- Delicate fallen sakura petals
    plotDiamondPx(img, nImg, ox, oy, 15, 3,  C.sakura_hi,    N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 16, 3,  C.sakura_light, N_GROUND)
    plotDiamondPx(img, nImg, ox, oy, 10, 11, C.sakura_light, N_GROUND)
    plotDiamondPx(img, nImg, ox, oy, 11, 11, C.sakura_hi,    N_GND_LIT)
  end

  -- (3,0) Rich Meadow Loam (soft cloud-dappled clover & rich verdant earth)
  do
    local ox, oy = cellXY(3, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      if ed <= 1 then
        return (L.hash(math.floor(lx / 2), ly, 1171) % 100 < 48) and C.grass_mid or C.grass_shade, N_GROUND
      end
      local n = L.fbm2D(lx * 0.22 + 3.1, ly * 0.30 + 1.7, 1181)
      if n < 0.34 then
        return C.grass_shade, N_GND_SHADE
      elseif n < 0.56 then
        return C.crop_deep, N_GND_SHADE
      elseif n < 0.80 then
        return C.grass_mid, N_GROUND
      else
        return C.grass_sun, N_GND_LIT
      end
    end)
    -- Subtle warm loam earth flecks peeking under clover
    plotDiamondPx(img, nImg, ox, oy, 14, 7, C.soil_warm, N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 15, 7, C.soil_mid,  N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.soil_warm, N_GND_CREV)
    drawMeadowTuft(ox, oy, 11, 8, C.grass_ao, C.crop_bright)
    drawMeadowTuft(ox, oy, 18, 6, C.grass_ao, C.grass_sun)
  end

  -- (4,0) Meadow Grass Tuft (3 sculpted sunlit meadow tuft clusters)
  do
    local ox, oy = cellXY(4, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return plainsMeadowPx(lx, ly, 1201)
    end)
    local tufts = { { 10, 7 }, { 16, 5 }, { 19, 10 } }
    for _, t in ipairs(tufts) do
      local tx, ty = t[1], t[2]
      plotDiamondPx(img, nImg, ox, oy, tx - 1, ty + 1, C.grass_ao,    N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, tx,     ty + 1, C.grass_ao,    N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, tx + 1, ty + 1, C.grass_shade, N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, tx - 1, ty,     C.grass_mid,   N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, tx,     ty,     C.grass_sun,   N_GND_MOUND)
      plotDiamondPx(img, nImg, ox, oy, tx + 1, ty,     C.grass_mid,   N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, tx - 1, ty - 1, C.grass_tip,   N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, tx + 1, ty - 1, C.grass_sun,   N_GND_LIT)
    end
  end

  -- (5,0) Plains Bank Edge (calm non-directional damp mossy meadow shoreline + smooth pebbles)
  do
    local ox, oy = cellXY(5, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local h  = L.hash(gx, gy, 1231) % 100
      local ed = diamondEdgeDist(lx, ly)
      if ed <= 1 then
        return (h < 54) and C.grass_mid or C.grass_shade, N_GROUND
      end
      local n = L.fbm2D(lx * 0.24 + 1.3, ly * 0.30 + 3.9, 1237)
      if n < 0.34 then
        return C.grass_shade, N_GND_SHADE
      elseif n < 0.72 then
        return C.grass_mid, N_GROUND
      else
        return C.grass_sun, N_GND_LIT
      end
    end)
    -- Smooth pale river pebbles nestled quietly in damp grass
    plotDiamondPx(img, nImg, ox, oy, 11, 8, C.stone_light, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 12, 8, C.stone_mid,   N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.stone_sun,   N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 20, 9, C.stone_shade, N_GND_SHADE)
    drawMeadowTuft(ox, oy, 15, 5, C.grass_ao, C.grass_mid)
  end

  -- (6,0) Plains Path Verge (warm worn footpath earth & pale cobble flecks in meadow)
  do
    local ox, oy = cellXY(6, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local dx = (lx - 15.5) / 10.5
      local dy = (ly - 7.5) / 5.2
      local n  = (L.fbm2D(lx * 0.28 + 4.2, ly * 0.34 + 2.1, 1277) - 0.5) * 0.55
      local d2 = dx * dx + dy * dy + n
      local h  = L.hash(math.floor(lx / 2), ly, 1283) % 100
      if d2 < 0.38 then
        if h < 28 then return C.stone_light, N_GND_LIT end
        if h < 72 then return C.canyon_dust, N_GROUND end
        return C.soil_hi, N_GND_SHADE
      elseif d2 < 0.68 then
        return (h < 50) and C.grass_shade or C.grass_mid, N_GND_SHADE
      else
        return plainsMeadowPx(lx, ly, 1289)
      end
    end)
    -- Stepping stones tucked into verge
    plotDiamondPx(img, nImg, ox, oy, 12, 7, C.stone_sun,   N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 13, 7, C.stone_light, N_GROUND)
    plotDiamondPx(img, nImg, ox, oy, 18, 8, C.stone_light, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 19, 8, C.stone_mid,   N_GND_SHADE)
  end

  -- (7,0) Sunlit Clearing (bright warm golden-lit pastoral meadow pool)
  do
    local ox, oy = cellXY(7, 0)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local dx = (lx - 15.5) / 12.0
      local dy = (ly - 7.5) / 6.0
      local d2 = dx * dx + dy * dy
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local h  = L.hash(gx, gy, 1301) % 100
      if ed <= 1 then
        return (h < 58) and C.grass_sun or C.grass_mid, N_GROUND
      end
      if d2 < 0.45 then
        return (h < 68) and C.grass_tip or C.grass_sun, N_GND_LIT
      elseif d2 < 0.85 then
        return (h < 35) and C.grass_tip or C.grass_sun, N_GROUND
      else
        return (h < 52) and C.grass_sun or C.grass_mid, N_GROUND
      end
    end)
    plotDiamondPx(img, nImg, ox, oy, 15, 6, C.paper_ivory, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 16, 6, C.ochre_light, N_GND_MOUND)
  end

  -- --------------------------------------------------------------------------
  -- ROW 1: BIOME_JUNGLE (y = 16..31)
  -- Deep velvety emerald-jade mossy floor, ferns, exposed roots & tropical orchids
  -- --------------------------------------------------------------------------
  local function jungleFloorPx(lx, ly, seed)
    local gx = math.floor(lx / 3)
    local gy = math.floor(ly / 2)
    local h  = L.hash(gx, gy, seed) % 100
    local ed = diamondEdgeDist(lx, ly)
    -- Keep outer perimeter soft deep-moss shade (never bright border frames!)
    if ed <= 1 then
      if h < 62 then return C.jungle_shade, N_GROUND end
      return C.jungle_mid, N_GROUND
    end
    if h < 42 then
      return C.jungle_mid, N_GROUND
    elseif h < 78 then
      return C.jungle_shade, N_GND_SHADE
    elseif h < 92 then
      return C.jungle_moss, N_GROUND
    else
      return C.jungle_sun, N_GND_LIT
    end
  end

  -- (0,1) Deep Mossy Floor A
  do
    local ox, oy = cellXY(0, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return jungleFloorPx(lx, ly, 2101)
    end)
    -- Quiet mossy leaf clusters
    plotDiamondPx(img, nImg, ox, oy, 10, 6, C.jungle_deep, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 11, 6, C.jungle_mid,  N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.jungle_deep, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 20, 9, C.jungle_mid,  N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 15, 11, C.jungle_moss, N_GROUND)
  end

  -- (1,1) Deep Mossy Floor B (sunbeam dappled variant, seamless perimeter)
  do
    local ox, oy = cellXY(1, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local gx = math.floor((lx + 1) / 3)
      local gy = math.floor((ly + 1) / 2)
      local h  = L.hash(gx, gy, 2129) % 100
      if ed <= 1 then
        return (h < 62) and C.jungle_shade or C.jungle_mid, N_GROUND
      end
      local n = L.fbm2D(lx * 0.24 + 1.5, ly * 0.30 + 5.2, 2137)
      if n > 0.66 then
        return (h < 25) and C.jungle_hi or C.jungle_sun, N_GND_LIT
      elseif n > 0.36 then
        return C.jungle_mid, N_GROUND
      else
        return (h < 38) and C.jungle_moss or C.jungle_shade, N_GND_SHADE
      end
    end)
    plotDiamondPx(img, nImg, ox, oy, 13, 5, C.jungle_deep, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 14, 5, C.jungle_sun,  N_GND_LIT)
  end

  -- (2,1) Fern Undergrowth (two crisp radiating tropical fern rosettes)
  do
    local ox, oy = cellXY(2, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return jungleFloorPx(lx, ly, 2153)
    end)
    local ferns = { { 11, 7 }, { 20, 9 } }
    for _, f in ipairs(ferns) do
      local fx, fy = f[1], f[2]
      -- Deep contact rosette shadow
      plotDiamondPx(img, nImg, ox, oy, fx,     fy + 1, C.jungle_deep, N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, fx + 1, fy + 1, C.jungle_deep, N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, fx - 1, fy + 1, C.jungle_deep, N_GND_SHADE)
      -- Radiating curved fronds
      plotDiamondPx(img, nImg, ox, oy, fx - 2, fy,     C.jungle_sun,  N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, fx - 1, fy,     C.jungle_hi,   N_GND_MOUND)
      plotDiamondPx(img, nImg, ox, oy, fx,     fy,     C.jungle_mid,  N_GROUND)
      plotDiamondPx(img, nImg, ox, oy, fx + 1, fy,     C.jungle_sun,  N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, fx + 2, fy,     C.jungle_mid,  N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, fx - 1, fy - 1, C.jungle_hi,   N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, fx,     fy - 1, C.jungle_sun,  N_GND_MOUND)
      plotDiamondPx(img, nImg, ox, oy, fx + 1, fy - 1, C.jungle_sun,  N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, fx,     fy - 2, C.jungle_hi,   N_GND_LIT)
    end
  end

  -- (3,1) Root-Dappled Humus (gnarled tropical surface roots winding through moss)
  do
    local ox, oy = cellXY(3, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      if ed <= 1 then
        return C.jungle_shade, N_GROUND
      end
      local h = L.hash(math.floor(lx / 2), math.floor(ly / 2), 2179) % 100
      if h < 45 then return C.jungle_moss, N_GROUND
      elseif h < 80 then return C.jungle_shade, N_GND_SHADE
      else return C.soil_dark, N_GND_CREV end
    end)
    -- Sinuous exposed bark root curving across center
    local rootPts = {
      { 8, 7 }, { 9, 7 }, { 10, 6 }, { 11, 6 }, { 12, 7 }, { 13, 7 },
      { 14, 8 }, { 15, 8 }, { 16, 8 }, { 17, 7 }, { 18, 7 }, { 19, 8 }, { 20, 8 },
      { 14, 9 }, { 13, 10 }, { 12, 10 }, { 16, 9 }, { 17, 10 }, { 18, 11 },
    }
    for i, pt in ipairs(rootPts) do
      local rx, ry = pt[1], pt[2]
      plotDiamondPx(img, nImg, ox, oy, rx, ry + 1, C.soil_deep, N_GND_SHADE)
      local rCol = (i % 3 == 0) and C.soil_warm or C.soil_mid
      plotDiamondPx(img, nImg, ox, oy, rx, ry, rCol, N_GND_MOUND)
    end
    -- Moss tucked into root crook
    plotDiamondPx(img, nImg, ox, oy, 13, 6, C.jungle_sun, N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 14, 7, C.jungle_hi,  N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 17, 9, C.jungle_sun, N_GND_LIT)
  end

  -- (4,1) Jungle Moss Patch (velvety cushion-moss mounds with domed highlights)
  do
    local ox, oy = cellXY(4, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return jungleFloorPx(lx, ly, 2207)
    end)
    local mounds = {
      { cx = 12, cy = 7, rx = 4.2, ry = 2.2 },
      { cx = 19, cy = 9, rx = 3.6, ry = 1.9 },
      { cx = 16, cy = 4, rx = 3.0, ry = 1.5 },
    }
    for _, m in ipairs(mounds) do
      for ly = 0, 15 do
        for lx = 0, 31 do
          if L.inDiamond32x16(lx, ly) then
            local dx = (lx - m.cx) / m.rx
            local dy = (ly - m.cy) / m.ry
            local d2 = dx * dx + dy * dy
            if d2 <= 1.0 then
              local lit = -(dx * 0.55 + dy * 0.80)
              if lit > 0.35 then
                plotDiamondPx(img, nImg, ox, oy, lx, ly, C.jungle_hi, N_GND_LIT)
              elseif lit > -0.05 then
                plotDiamondPx(img, nImg, ox, oy, lx, ly, C.jungle_sun, N_GND_MOUND)
              elseif lit > -0.45 then
                plotDiamondPx(img, nImg, ox, oy, lx, ly, C.jungle_moss, N_GROUND)
              else
                plotDiamondPx(img, nImg, ox, oy, lx, ly, C.jungle_deep, N_GND_SHADE)
              end
            end
          end
        end
      end
    end
  end

  -- (5,1) Tropical Blossom Moss (#D984A0 exotic orchid petals on lush moss)
  do
    local ox, oy = cellXY(5, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return jungleFloorPx(lx, ly, 2239)
    end)
    local blooms = { { 11, 6 }, { 19, 8 }, { 14, 11 } }
    for _, b in ipairs(blooms) do
      local bx, by = b[1], b[2]
      -- Leaf cup beneath blossom
      plotDiamondPx(img, nImg, ox, oy, bx - 1, by + 1, C.jungle_deep, N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, bx,     by + 1, C.jungle_deep, N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, bx + 1, by + 1, C.jungle_shade, N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, bx - 1, by,     C.jungle_sun,  N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, bx + 2, by,     C.jungle_mid,  N_GROUND)
      -- Crisp tropical orchid petals (#D984A0 jungle_blossom + soft blush highlight)
      plotDiamondPx(img, nImg, ox, oy, bx,     by,     C.jungle_blossom, N_GND_MOUND)
      plotDiamondPx(img, nImg, ox, oy, bx + 1, by,     C.jungle_blossom, N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, bx,     by - 1, C.sakura_light,   N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, bx + 1, by - 1, C.jungle_blossom, N_GND_LIT)
    end
  end

  -- (6,1) Jungle Bank Edge (calm non-directional damp mossy shoreline + river silt pebbles)
  do
    local ox, oy = cellXY(6, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local h  = L.hash(gx, gy, 2267) % 100
      if ed <= 1 then
        return (h < 58) and C.jungle_shade or C.jungle_moss, N_GROUND
      end
      local n = L.fbm2D(lx * 0.24 + 2.2, ly * 0.30 + 4.1, 2273)
      if n < 0.34 then
        return C.jungle_deep, N_GND_SHADE
      elseif n < 0.72 then
        return (h < 45) and C.jungle_moss or C.jungle_shade, N_GROUND
      else
        return C.jungle_mid, N_GND_LIT
      end
    end)
    plotDiamondPx(img, nImg, ox, oy, 11, 8, C.soil_mid,    N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 12, 8, C.soil_dark,   N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 18, 9, C.delta_shade, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.soil_warm,   N_GND_SHADE)
  end

  -- (7,1) Shaded Canopy Floor (seamless deep cool-emerald canopy pool, ZERO bright border!)
  do
    local ox, oy = cellXY(7, 1)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local h  = L.hash(gx, gy, 2309) % 100
      -- Soft deep perimeter matching interior so shaded canopy clusters merge with ZERO grid!
      if ed <= 1 then
        return (h < 68) and C.jungle_shade or C.jungle_deep, N_GROUND
      end
      local n = L.fbm2D(lx * 0.22 + 7.2, ly * 0.28 + 3.4, 2311)
      if n < 0.44 then
        return C.jungle_deep, N_GND_SHADE
      elseif n < 0.88 then
        return C.jungle_shade, N_GROUND
      else
        return C.jungle_moss, N_GROUND
      end
    end)
  end

  -- --------------------------------------------------------------------------
  -- ROW 2: BIOME_CANYON (y = 32..47)
  -- Warm sun-baked ochre sandstone, mesa flagstones, scree, & carved 3-step ramps
  -- --------------------------------------------------------------------------
  local function canyonSandstonePx(lx, ly, seed)
    local ed = diamondEdgeDist(lx, ly)
    local gx = math.floor(lx / 3)
    local gy = math.floor(ly / 2)
    local h  = L.hash(gx, gy, seed) % 100
    if ed <= 1 then
      return (h < 56) and C.canyon_sun or C.canyon_mid, N_GROUND
    end
    local n = L.fbm2D(lx * 0.18 + 2.3, ly * 0.34 + 6.1, seed + 17)
    if n > 0.72 then
      return C.canyon_dust, N_GND_LIT
    elseif n > 0.42 then
      return C.canyon_sun, N_GROUND
    elseif n > 0.18 then
      return C.canyon_mid, N_GROUND
    else
      return C.canyon_shade, N_GND_SHADE
    end
  end

  -- (0,2) Warm Ochre Sandstone A (calm velvety painted sandstone, zero repeating dots)
  do
    local ox, oy = cellXY(0, 2)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return canyonSandstonePx(lx, ly, 3101)
    end)
    -- Whisper-subtle weathered horizontal grain (low-contrast, never dots across wide mesas)
    plotDiamondPx(img, nImg, ox, oy, 12, 6, C.canyon_mid,  N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 13, 6, C.canyon_mid,  N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 14, 7, C.canyon_shade, N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 12, 5, C.canyon_dust, N_GND_LIT)
  end

  -- (1,2) Warm Ochre Sandstone B (soft wind-scoured ochre sandstone clusters, zero striping)
  do
    local ox, oy = cellXY(1, 2)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local gx = math.floor((lx + 1) / 3)
      local gy = math.floor((ly + 1) / 2)
      local h  = L.hash(gx, gy, 3121) % 100
      if ed <= 1 then
        return (h < 58) and C.canyon_sun or C.canyon_mid, N_GROUND
      end
      local n = L.fbm2D(lx * 0.22 + 5.7, ly * 0.28 + 1.9, 3137)
      if n > 0.72 then
        return C.canyon_dust, N_GND_LIT
      elseif n > 0.34 then
        return C.canyon_sun, N_GROUND
      else
        return C.canyon_mid, N_GND_SHADE
      end
    end)
    plotDiamondPx(img, nImg, ox, oy, 18, 9, C.canyon_mid,   N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.canyon_shade, N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 18, 8, C.canyon_dust,  N_GND_LIT)
  end

  -- (2,2) Mesa Flagstone Dust (calm low-contrast wind-swept broad sandstone slabs, ZERO dark waffle!)
  do
    local ox, oy = cellXY(2, 2)
    local step = 8.0 -- broad 2x2 natural weathered sandstone plates instead of tight waffle grid!
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      local uW = u + 16.0
      local vW = v + 16.0
      local row  = math.floor(uW / step) % 2
      local rowF = (uW / step) - math.floor(uW / step)
      local sh   = (row % 2) * 4.0
      local col  = math.floor((vW + sh) / step) % 2
      local colF = ((vW + sh) / step) - math.floor((vW + sh) / step)
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local h  = L.hash(row * 7 + col + gx, col * 13 + gy, 3163) % 100
      -- Soft blended rim matching canyon sandstone A/B
      if ed == 0 then
        return (h < 56) and C.canyon_sun or C.canyon_mid, N_GROUND
      end
      -- Gentle low-contrast sandstone plate seam (warm canyon_mid, occasional soft canyon_shade corner)
      if rowF < 0.11 or colF < 0.11 then
        if rowF < 0.11 and colF < 0.14 then
          return C.canyon_shade, N_GND_CREV
        end
        return C.canyon_mid, N_GND_CREV
      end
      -- Broad wind-dusted ochre stone slabs
      if rowF < 0.24 or colF < 0.22 then
        return (h < 42) and C.canyon_hi or C.canyon_dust, N_GND_LIT
      elseif h < 52 then
        return C.canyon_dust, N_GROUND
      else
        return C.canyon_sun, N_GROUND
      end
    end)
  end

  -- (3,2) Fractured Scree Rock (asymmetric beveled sandstone slabs & clustered rubble chips)
  do
    local ox, oy = cellXY(3, 2)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return canyonSandstonePx(lx, ly, 3191)
    end)
    -- Flat weathered sandstone rock slab A (upper-left center)
    plotDiamondPx(img, nImg, ox, oy, 10, 6, C.canyon_hi,    N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 11, 6, C.canyon_hi,    N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 12, 6, C.canyon_dust,  N_GROUND)
    plotDiamondPx(img, nImg, ox, oy, 9,  7, C.canyon_dust,  N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 10, 7, C.canyon_sun,   N_GROUND)
    plotDiamondPx(img, nImg, ox, oy, 11, 7, C.canyon_mid,   N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 12, 7, C.canyon_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 10, 8, C.canyon_deep,  N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 11, 8, C.canyon_deep,  N_GND_CREV)
    -- Angular fractured rock slab B (right-lower)
    plotDiamondPx(img, nImg, ox, oy, 18, 8, C.canyon_hi,    N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 19, 8, C.canyon_dust,  N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 20, 8, C.canyon_mid,   N_GROUND)
    plotDiamondPx(img, nImg, ox, oy, 17, 9, C.canyon_sun,   N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 18, 9, C.canyon_mid,   N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.canyon_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 20, 9, C.canyon_deep,  N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 18, 10, C.canyon_deep, N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 19, 10, C.canyon_deep, N_GND_CREV)
    -- Small companion scree chip (upper-right & lower-left)
    plotDiamondPx(img, nImg, ox, oy, 16, 4, C.canyon_hi,    N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 17, 4, C.canyon_mid,   N_GROUND)
    plotDiamondPx(img, nImg, ox, oy, 16, 5, C.canyon_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 13, 11, C.canyon_dust, N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 14, 11, C.canyon_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 14, 12, C.canyon_deep, N_GND_CREV)
  end

  -- (4,2) Sunlit Rim Sandstone (bright high-elevation mesa top catching full sun)
  do
    local ox, oy = cellXY(4, 2)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local h  = L.hash(gx, gy, 3217) % 100
      if ed <= 1 then
        return (h < 58) and C.canyon_sun or C.canyon_dust, N_GROUND
      end
      if h < 42 then
        return C.canyon_hi, N_GND_LIT
      elseif h < 76 then
        return C.canyon_dust, N_GROUND
      else
        return C.canyon_sun, N_GROUND
      end
    end)
    plotDiamondPx(img, nImg, ox, oy, 13, 6, C.canyon_mid, N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 14, 6, C.canyon_mid, N_GND_CREV)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.canyon_mid, N_GND_CREV)
  end

  -- (5,2) Canyon Bank Edge (calm non-directional damp pebbled sandstone shoreline for all 4 shores/rotations!)
  do
    local ox, oy = cellXY(5, 2)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local h  = L.hash(gx, gy, 3251) % 100
      if ed <= 1 then
        return (h < 52) and C.canyon_mid or C.canyon_sun, N_GROUND
      end
      local n = L.fbm2D(lx * 0.24 + 4.1, ly * 0.30 + 2.3, 3257)
      if n < 0.36 then
        return C.canyon_shade, N_GND_SHADE
      elseif n < 0.76 then
        return C.canyon_mid, N_GROUND
      else
        return C.canyon_sun, N_GND_LIT
      end
    end)
    -- Smooth river-worn pebbles nestled quietly in damp canyon shore
    plotDiamondPx(img, nImg, ox, oy, 11, 8, C.stone_light, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 12, 8, C.stone_mid,   N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.canyon_dust, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 20, 9, C.stone_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 15, 5, C.canyon_dust, N_GND_LIT)
  end

  -- (6,2) Stepped Stone Ramp SW
  -- Crisp 3-step carved sandstone stair descending toward SW (v increasing),
  -- with step edges running parallel NW->SE (along u) and sunlit-warm SW risers!
  do
    local ox, oy = cellXY(6, 2)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      -- Carved sandstone side cheek / curb walls along NW (u < 1.8) and SE (u > 13.2) edges
      if u < 1.8 then
        if u < 0.8 then return C.canyon_hi, N_RAMP_SW_LIP end
        return C.canyon_mid, N_RAMP_SW_TREAD
      elseif u > 13.2 then
        if u > 14.2 then return C.canyon_deep, N_GND_SHADE end
        return C.canyon_shade, N_GND_SHADE
      end

      -- 3 even carved steps across v in [0, 15.5] (each step ~5.17 iso units)
      local stepSpan = 5.15
      local sIdx = math.floor(math.max(0.0, v) / stepSpan)
      local sf   = (math.max(0.0, v) - sIdx * stepSpan) / stepSpan
      -- Subtle carved stone block seam along step width
      local blk  = (math.floor(u + sIdx * 2) % 4 == 0)

      if sf < 0.14 then
        -- Crisp sunlit top nosing lip of each carved sandstone step!
        return blk and C.canyon_dust or C.canyon_hi, N_RAMP_SW_LIP
      elseif sf < 0.56 then
        -- Flat carved sandstone tread (gradually brighter at upper steps for depth read)
        if blk and sf > 0.22 then
          return C.canyon_mid, N_GND_CREV
        end
        if sIdx == 0 then
          return C.canyon_hi, N_RAMP_SW_TREAD
        elseif sIdx == 1 then
          return C.canyon_dust, N_RAMP_SW_TREAD
        else
          return C.canyon_sun, N_RAMP_SW_TREAD
        end
      elseif sf < 0.86 then
        -- Sunlit-warm vertical SW step riser face
        return blk and C.canyon_shade or C.canyon_mid, N_RAMP_SW_RISER
      else
        -- Crisp recessed shadow crease at foot of riser (makes 3 steps pop immediately!)
        return C.canyon_deep, N_GND_CREV
      end
    end)
  end

  -- (7,2) Stepped Stone Ramp SE
  -- Crisp 3-step carved sandstone stair descending toward SE (u increasing),
  -- with step edges running parallel NE->SW (along v) and cool-shaded SE risers!
  do
    local ox, oy = cellXY(7, 2)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      -- Carved sandstone side cheek / curb walls along NE (v < 1.8) and SW (v > 13.2) edges
      if v < 1.8 then
        if v < 0.8 then return C.canyon_hi, N_RAMP_SE_LIP end
        return C.canyon_sun, N_RAMP_SE_TREAD
      elseif v > 13.2 then
        if v > 14.2 then return C.canyon_deep, N_GND_SHADE end
        return C.canyon_shade, N_GND_SHADE
      end

      -- 3 even carved steps across u in [0, 15.5]
      local stepSpan = 5.15
      local sIdx = math.floor(math.max(0.0, u) / stepSpan)
      local sf   = (math.max(0.0, u) - sIdx * stepSpan) / stepSpan
      local blk  = (math.floor(v + sIdx * 2) % 4 == 0)

      if sf < 0.14 then
        -- Crisp carved step nosing lip
        return blk and C.canyon_sun or C.canyon_hi, N_RAMP_SE_LIP
      elseif sf < 0.56 then
        -- Carved stone tread
        if blk and sf > 0.22 then
          return C.canyon_shade, N_GND_CREV
        end
        if sIdx == 0 then
          return C.canyon_dust, N_RAMP_SE_TREAD
        elseif sIdx == 1 then
          return C.canyon_sun, N_RAMP_SE_TREAD
        else
          return C.canyon_mid, N_RAMP_SE_TREAD
        end
      elseif sf < 0.86 then
        -- Cool-shaded SE vertical step riser face (darker than SW riser!)
        return blk and C.canyon_deep or C.canyon_shade, N_RAMP_SE_RISER
      else
        -- Deep recessed shadow crease at foot of riser
        return C.ink_sepia, N_GND_CREV
      end
    end)
  end

  -- --------------------------------------------------------------------------
  -- ROW 3: BIOME_DELTA / WATER / ARCHIVAL FRONTIER (y = 48..63)
  -- --------------------------------------------------------------------------
  local function deltaSandPx(lx, ly, seed)
    local ed = diamondEdgeDist(lx, ly)
    local gx = math.floor(lx / 3)
    local gy = math.floor(ly / 2)
    local h  = L.hash(gx, gy, seed) % 100
    if ed <= 1 then
      return (h < 82) and C.delta_sand or C.delta_shade, N_GROUND
    end
    local n = L.fbm2D(lx * 0.22 + 3.4, ly * 0.30 + 2.8, seed + 13)
    if n > 0.78 and h < 35 then
      return C.paper_edge, N_GND_LIT
    elseif n < 0.24 then
      return C.delta_shade, N_GND_SHADE
    else
      return C.delta_sand, N_GROUND
    end
  end

  -- (0,3) Estuarine Sandbank A (#DFCCA4 / #B8A47E calm sunlit golden beach sand)
  do
    local ox, oy = cellXY(0, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return deltaSandPx(lx, ly, 4101)
    end)
    -- Whisper-soft warm sand curve (zero high-contrast wallpaper spots)
    plotDiamondPx(img, nImg, ox, oy, 11, 7, C.delta_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 12, 7, C.delta_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.delta_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 20, 9, C.delta_shade, N_GND_SHADE)
  end

  -- (1,3) Estuarine Sandbank B (subtle tide-worn pebbles & sun-bleached driftwood)
  do
    local ox, oy = cellXY(1, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      return deltaSandPx(lx, ly, 4129)
    end)
    -- Subtle sun-bleached pale driftwood twig (low-contrast warm tones, never harsh brown bars)
    plotDiamondPx(img, nImg, ox, oy, 11, 8, C.delta_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 12, 7, C.soil_hi,     N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 13, 7, C.canyon_dust, N_GND_LIT)
    plotDiamondPx(img, nImg, ox, oy, 14, 7, C.delta_shade, N_GND_SHADE)
    -- Smooth pale coastal pebbles
    plotDiamondPx(img, nImg, ox, oy, 20, 6, C.stone_sun,   N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 21, 6, C.delta_shade, N_GND_SHADE)
    plotDiamondPx(img, nImg, ox, oy, 17, 10, C.stone_light, N_GND_MOUND)
    plotDiamondPx(img, nImg, ox, oy, 18, 10, C.delta_shade, N_GND_SHADE)
  end

  -- (2,3) Tidal Mudbank & Reeds Edge (moist silt + miniature sedge reeds)
  do
    local ox, oy = cellXY(2, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local ed = diamondEdgeDist(lx, ly)
      local h  = L.hash(math.floor(lx / 2), math.floor(ly / 2), 4157) % 100
      if ed <= 1 then
        return (h < 55) and C.delta_shade or C.delta_sand, N_GROUND
      end
      local n = L.fbm2D(lx * 0.25 + 2.0, ly * 0.30 + 4.4, 4159)
      if n < 0.38 then
        return C.soil_hi, N_GND_SHADE
      elseif n < 0.72 then
        return C.delta_shade, N_GROUND
      else
        return C.delta_sand, N_GND_LIT
      end
    end)
    -- Two tiny coastal reed clusters
    local reeds = { { 11, 8 }, { 19, 9 } }
    for _, rd in ipairs(reeds) do
      local rx, ry = rd[1], rd[2]
      plotDiamondPx(img, nImg, ox, oy, rx,     ry + 1, C.soil_dark,   N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, rx + 1, ry + 1, C.soil_dark,   N_GND_SHADE)
      plotDiamondPx(img, nImg, ox, oy, rx,     ry,     C.crop_deep,   N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, rx + 1, ry,     C.grass_shade, N_GROUND)
      plotDiamondPx(img, nImg, ox, oy, rx - 1, ry - 1, C.grass_mid,   N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, rx + 1, ry - 1, C.crop_bright, N_GND_LIT)
      plotDiamondPx(img, nImg, ox, oy, rx,     ry - 2, C.timber_warm, N_GND_MOUND)
    end
  end

  -- (3,3) Shallow Turquoise Estuary (bright sunlit crystal shallows)
  do
    local ox, oy = cellXY(3, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      local wave = math.sin((u + v * 0.4) * 0.65)
      if wave > 0.35 then
        return C.water_bright, N_WATER_FLAT
      else
        return C.water_sun, N_WATER_FLAT
      end
    end)
    -- Crisp sunlit 2:1 shallow sparkle dashes
    local dashes = { { 9, 6 }, { 10, 6 }, { 11, 7 }, { 18, 9 }, { 19, 9 }, { 20, 10 } }
    for i, d in ipairs(dashes) do
      local col = (i == 2 or i == 5) and C.water_foam or C.water_bright
      plotDiamondPx(img, nImg, ox, oy, d[1], d[2], col, N_WATER_RIPPLE)
    end
  end

  -- (4,3) Mid River Channel (signature Afterbloom turquoise river)
  do
    local ox, oy = cellXY(4, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      local band = math.floor((v + math.sin(u * 0.45) * 0.7) / 3.5)
      local streak = math.floor(u) % 8
      if band % 3 == 0 and streak >= 2 and streak <= 5 then
        return C.water_bright, N_WATER_RIPPLE
      elseif band % 3 == 2 and streak <= 2 then
        return C.water_mid, N_WATER_FLAT
      else
        return C.water_sun, N_WATER_FLAT
      end
    end)
    -- Tidy 2:1 flowing river ripple
    plotDiamondPx(img, nImg, ox, oy, 11, 6, C.water_bright, N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 12, 6, C.water_foam,   N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 13, 7, C.water_foam,   N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 14, 7, C.water_bright, N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 18, 10, C.water_bright, N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 19, 10, C.water_foam,   N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 20, 11, C.water_bright, N_WATER_RIPPLE)
  end

  -- (5,3) Deep Delta Waterway (calm deep turquoise-cerulean estuary channel)
  do
    local ox, oy = cellXY(5, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      local swell = math.sin(v * 0.55 + math.sin(u * 0.35))
      if swell > 0.52 then
        return C.water_mid, N_WATER_RIPPLE
      elseif swell > -0.30 then
        return C.water_deep, N_WATER_FLAT
      else
        return C.water_deep, N_WATER_FLAT
      end
    end)
    -- Subtle slow deep-water sheen
    plotDiamondPx(img, nImg, ox, oy, 10, 7, C.water_sun, N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 11, 7, C.water_mid, N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 18, 9, C.water_sun, N_WATER_RIPPLE)
    plotDiamondPx(img, nImg, ox, oy, 19, 9, C.water_mid, N_WATER_RIPPLE)
  end

  -- (6,3) Archival Frontier Parchment Tile
  -- Heirloom cream paper diamond with delicate low-contrast sepia cartography cross-hatch
  do
    local ox, oy = cellXY(6, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      local du = math.abs(u - 7.5)
      local dv = math.abs(v - 7.5)
      local gx = math.floor(lx / 3)
      local gy = math.floor(ly / 2)
      local paperGrain = L.hash(gx, gy, 4301) % 100
      -- Delicate vintage cartography crosshair & hairline compass ticks (zero noisy dots)
      if (du < 0.55 and dv < 0.55) then
        return C.stone_mid, N_GROUND
      elseif (du < 0.55 and ((ly % 2) == 0)) or (dv < 0.55 and ((lx % 3) == 0)) then
        return C.stone_light, N_GROUND
      elseif paperGrain < 32 then
        return C.paper_edge, N_GROUND
      elseif paperGrain < 48 then
        return C.paper_ivory, N_GROUND
      else
        return C.paper_cream, N_GROUND
      end
    end)
  end

  -- (7,3) Canyon Gorge Water Rapids (turquoise current + energetic crisp whitewater foam)
  do
    local ox, oy = cellXY(7, 3)
    fillDiamondN(img, nImg, ox, oy, function(lx, ly)
      local u, v = L.diamondToIsoUV(lx, ly)
      local rush = math.sin(v * 0.95 + u * 0.35)
      if rush > 0.35 then
        return C.water_sun, N_WATER_FLAT
      else
        return C.water_mid, N_WATER_FLAT
      end
    end)
    -- Crisp 2:1 rushing whitewater foam dashes
    local rapids = {
      { 9, 5 }, { 10, 5 }, { 11, 6 }, { 12, 6 },
      { 15, 7 }, { 16, 7 }, { 17, 8 },
      { 11, 9 }, { 12, 9 }, { 13, 10 }, { 14, 10 },
      { 19, 8 }, { 20, 8 }, { 21, 9 },
      { 16, 11 }, { 17, 11 },
    }
    for i, rp in ipairs(rapids) do
      local col = (i % 3 == 0) and C.water_bright or C.water_foam
      plotDiamondPx(img, nImg, ox, oy, rp[1], rp[2], col, N_WATER_RIPPLE)
    end
  end

  -- Save native .aseprite and export crisp albedo + normal PNGs
  local asePath  = app.fs.joinPath(aseDir, "biome_ground_tiles.aseprite")
  local pngPath  = app.fs.joinPath(tileDir, "biome_ground_tiles.png")
  local normPath = app.fs.joinPath(tileDir, "biome_ground_tiles_n.png")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(tileDir)
  spr:saveCopyAs(asePath)
  L.exportLayerPNG(spr, "albedo", pngPath)
  L.exportLayerPNG(spr, "normal", normPath)
  spr:close()
  print("Built biome_ground_tiles: " .. pngPath)
end

-- ============================================================================
-- SHEET 2: TALL ORGANIC CANYON CLIFF WALLS (18px) & FLOATING CUTAWAY SKIRTS (12px)
-- (256 x 68 = 8 cols x 2 rows of 32 x 34 cells)
-- Exact pixel registration:
--   Row 0 (SW sunlit left-front, x=0..15):  yTop(x) = 8 + floor(x/2)
--   Row 1 (SE cool-shaded right, x=16..31): yTop(x) = 8 + floor((31-x)/2)
--   Cols 0..4 (5 organic varied sandstone cliffs): dy = 0..18 (304 opaque px/cell; fits y=8..33)
--   Cols 5..7 (sleek floating cutaway skirts):     dy = 0..12 (208 opaque px/cell; fits y=8..27)
-- ============================================================================
do
  local spr = L.newSprite(256, 68, { "albedo", "normal", "emissive" })
  local img  = L.getLayerImage(spr, "albedo", 1)
  local nImg = L.getLayerImage(spr, "normal", 1)
  local eImg = L.getLayerImage(spr, "emissive", 1)

  local function cellXY(col, row)
    return col * 32, row * 34
  end

  -- Unified iterator over SW (row=0, x=0..15) or SE (row=1, x=16..31) vertical wall slice.
  -- maxDy = 18 for tall 18px sandstone cliffs (cols 0..4), 12 for sleek cutaway skirts (cols 5..7).
  local function fillWallFace(col, row, maxDy, fn)
    local ox, oy = cellXY(col, row)
    local isSW = (row == 0)
    local xStart = isSW and 0 or 16
    local xEnd   = isSW and 15 or 31
    for lx = xStart, xEnd do
      local yTop = isSW and (8 + math.floor(lx / 2)) or (8 + math.floor((31 - lx) / 2))
      local uWall = isSW and lx or (31 - lx) -- 0 = outer wing, 15 = center V-corner
      for dy = 0, maxDy do
        local c, n, e = fn(uWall, dy, isSW, lx)
        L.px(img,  ox + lx, oy + yTop + dy, c)
        L.px(nImg, ox + lx, oy + yTop + dy, n or (isSW and N_SW_FACE or N_SE_FACE))
        if e ~= nil then
          L.px(eImg, ox + lx, oy + yTop + dy, e)
        end
      end
    end
  end

  -- Helper palette mapper for SW sunlit vs SE cool-shaded sandstone rock values
  -- tier in 1..5 (1 = brightest sunlit highlight, 5 = deepest dark rock crevice)
  local function rockTone(isSW, tier)
    if isSW then
      if tier <= 1 then return C.canyon_hi,    N_SW_LIP
      elseif tier == 2 then return C.canyon_dust,  N_SW_FACE
      elseif tier == 3 then return C.canyon_sun,   N_SW_FACE
      elseif tier == 4 then return C.canyon_mid,   N_SW_FACE
      elseif tier == 5 then return C.canyon_shade, N_SW_UNDER
      else return C.canyon_deep, N_SW_CRACK end
    else
      if tier <= 1 then return C.canyon_sun,   N_SE_LIP
      elseif tier == 2 then return C.canyon_mid,   N_SE_FACE
      elseif tier == 3 then return C.canyon_shade, N_SE_FACE
      elseif tier == 4 then return C.canyon_shade, N_SE_FACE
      elseif tier == 5 then return C.canyon_deep,  N_SE_UNDER
      else return C.soil_deep, N_SE_CRACK end
    end
  end

  -- Col 0: Weathered Horizontal Sandstone Strata (18px organic undulating geological beds)
  for row = 0, 1 do
    fillWallFace(0, row, 18, function(u, dy, isSW)
      local h = L.hash(math.floor(u / 3), math.floor(dy / 2), 5001 + row * 37) % 100
      local wave1 = (u >= 9 and 1 or 0) + (u >= 13 and 1 or 0)
      local wave2 = (u <= 4 and -1 or 0) + (u >= 11 and 1 or 0)
      local s1 = 5 + wave1
      local s2 = 11 + wave2
      local s3 = 16 + ((u >= 7) and 1 or 0)
      local crack1 = (u == 11 and dy >= 1 and dy < s1)
      local crack2 = (u == 5 and dy > s1 and dy < s2)
      local crack3 = (u == 12 and dy > s2 and dy < s3)

      if dy == 0 then
        return rockTone(isSW, (h < 55) and 1 or 3)
      elseif dy == 18 then
        return rockTone(isSW, (h < 45) and 6 or 5)
      elseif dy == s1 or dy == s2 or dy == s3 then
        local c, _ = rockTone(isSW, (h < 45) and 6 or 5)
        return c, isSW and N_SW_UNDER or N_SE_UNDER
      elseif crack1 or crack2 or crack3 then
        local c, _ = rockTone(isSW, 6)
        return c, isSW and N_SW_CRACK or N_SE_CRACK
      elseif dy == s1 + 1 or dy == s2 + 1 then
        local c, _ = rockTone(isSW, (h < 50) and 2 or 3)
        return c, isSW and N_SW_LIP or N_SE_LIP
      elseif dy < s1 then
        return rockTone(isSW, (h < 40) and 2 or 3)
      elseif dy < s2 then
        return rockTone(isSW, (h < 38) and 3 or 4)
      else
        return rockTone(isSW, (h < 45) and 4 or 5)
      end
    end)
  end

  -- Col 1: Diagonal Fractured Rock Bedding (breaks ALL horizontal Minecraft lines with tilted ~30° strata!)
  for row = 0, 1 do
    fillWallFace(1, row, 18, function(u, dy, isSW)
      local h = L.hash(math.floor(u / 2), math.floor(dy / 2), 5101 + row * 41) % 100
      -- Tilted sedimentary planes dipping diagonally across the cliff face!
      local diag = dy - math.floor(u * 0.55)
      local seamA = (diag == 3 or diag == 9 or diag == 15)
      local litRim = (diag == 4 or diag == 10 or diag == 16)
      local crossCrack = ((u + dy) == 14 and dy >= 3 and dy <= 13) or ((u + dy) == 22 and dy >= 8 and dy <= 16)

      if dy == 0 then
        return rockTone(isSW, (u % 4 == 0) and 3 or 1)
      elseif dy == 18 then
        return rockTone(isSW, (h < 50) and 6 or 5)
      elseif crossCrack then
        local c, _ = rockTone(isSW, 6)
        return c, isSW and N_SW_CRACK or N_SE_CRACK
      elseif seamA then
        local c, _ = rockTone(isSW, (h < 55) and 6 or 5)
        return c, isSW and N_SW_UNDER or N_SE_UNDER
      elseif litRim then
        local c, _ = rockTone(isSW, (h < 48) and 1 or 2)
        return c, isSW and N_SW_LIP or N_SE_LIP
      elseif diag < 3 then
        return rockTone(isSW, (h < 45) and 2 or 3)
      elseif diag < 9 then
        return rockTone(isSW, (h < 42) and 3 or 4)
      else
        return rockTone(isSW, (h < 38) and 4 or 5)
      end
    end)
  end

  -- Col 2: Jutting Vertical Rock Rib & Shadowed Erosion Cleft (sculpted 3D sandstone buttress!)
  for row = 0, 1 do
    fillWallFace(2, row, 18, function(u, dy, isSW)
      local h = L.hash(math.floor(u / 2), math.floor(dy / 3), 5201 + row * 53) % 100
      -- Sculpted protruding vertical rock rib at u=4..8, deep shadowed vertical chute right beside it at u=9..11!
      local wobble = (dy >= 7 and dy <= 13) and 1 or 0
      local ribStart = 4 + ((dy >= 12) and -1 or 0)
      local ribEnd   = 8 + wobble
      local cleftL   = ribEnd + 1
      local cleftR   = ribEnd + 2

      if dy == 0 then
        return rockTone(isSW, (u >= ribStart and u <= ribEnd) and 1 or 3)
      elseif dy == 18 then
        return rockTone(isSW, 6)
      elseif u >= cleftL and u <= cleftR and dy >= 1 and dy <= 16 then
        -- Deep shadowed vertical rock erosion cleft!
        local c = (u == cleftL and dy >= 2 and dy <= 14) and (isSW and C.soil_deep or C.ink_deep) or (isSW and C.canyon_deep or C.soil_deep)
        return c, isSW and N_SW_CRACK or N_SE_CRACK
      elseif u == ribStart and dy >= 1 and dy <= 16 then
        -- Crisp sunlit catching edge of the protruding sandstone rib!
        local c, _ = rockTone(isSW, (dy % 5 == 0) and 3 or 1)
        return c, isSW and N_SW_FACET_L or N_SE_FACET_L
      elseif u > ribStart and u <= ribEnd then
        -- Rib front plane with crisp horizontal joint ticks
        if dy == 6 or dy == 13 then
          return rockTone(isSW, 5)
        end
        return rockTone(isSW, (u == ribEnd) and 4 or ((h < 45) and 2 or 3))
      else
        -- Flanking recessed canyon wall
        if dy == 8 or dy == 14 then
          return rockTone(isSW, 6)
        end
        return rockTone(isSW, (h < 40) and 4 or 5)
      end
    end)
  end

  -- Col 3: Stepped Eroded Overhang Ledge + Base Talus Pebbles (dramatic mid-cliff shadow shelf!)
  for row = 0, 1 do
    fillWallFace(3, row, 18, function(u, dy, isSW)
      local h = L.hash(math.floor(u / 2), dy, 5301 + row * 59) % 100
      -- Cantilevered sandstone overhang brow at dy=5..6 casting a dramatic 2px dark undercut at dy=7..8!
      local ledgeDip = (u >= 6 and u <= 12) and 1 or 0
      local browY = 5 + ledgeDip
      if dy == 0 then
        return rockTone(isSW, (h < 60) and 1 or 2)
      elseif dy == 18 then
        return rockTone(isSW, 6)
      elseif dy == browY then
        -- Sunlit jutting brow of overhanging sandstone shelf
        local c, _ = rockTone(isSW, (h < 50) and 1 or 2)
        return c, isSW and N_SW_LIP or N_SE_LIP
      elseif dy == browY + 1 then
        -- Deep overhanging undercut shadow!
        return (isSW and C.soil_deep or C.ink_deep), isSW and N_SW_UNDER or N_SE_UNDER
      elseif dy == browY + 2 and (u >= 2 and u <= 13) then
        return (isSW and C.canyon_deep or C.soil_deep), isSW and N_SW_UNDER or N_SE_UNDER
      elseif dy >= 15 and dy <= 17 and ((u >= 3 and u <= 5) or (u >= 10 and u <= 12)) then
        -- Sculpted tumbled sandstone talus stones resting at the cliff base!
        if dy == 15 then
          return rockTone(isSW, 2)
        elseif dy == 16 then
          return rockTone(isSW, (u == 5 or u == 12) and 5 or 3)
        else
          return rockTone(isSW, 6)
        end
      elseif dy < browY then
        return rockTone(isSW, (h < 42) and 2 or 3)
      else
        if dy == 12 and (u <= 7 or u >= 12) then return rockTone(isSW, 6) end
        return rockTone(isSW, (h < 42) and 4 or 5)
      end
    end)
  end

  -- Col 4: Deeply Fissured Dark-Crevice Sheer Cliff (branching lightning rock fracture on sheer face!)
  for row = 0, 1 do
    fillWallFace(4, row, 18, function(u, dy, isSW)
      local h = L.hash(math.floor(u / 3), math.floor(dy / 2), 5401 + row * 61) % 100
      -- Irregular jagged lightning-bolt vertical rock fissure splitting down the cliff face
      local crackX = 7
      if dy >= 4 and dy <= 8 then crackX = 8
      elseif dy >= 9 and dy <= 12 then crackX = 6
      elseif dy >= 13 then crackX = 7 end
      local isMainCrack = (dy >= 1 and dy <= 16) and (u == crackX or (dy >= 6 and dy <= 11 and u == crackX + 1))
      local isBranchCrack = (dy == 7 and u >= 9 and u <= 12) or (dy == 8 and u == 12) or (dy == 12 and u >= 3 and u <= 5)

      if dy == 0 then
        return rockTone(isSW, (u == crackX) and 5 or ((h < 50) and 1 or 3))
      elseif dy == 18 then
        return rockTone(isSW, 6)
      elseif isMainCrack then
        return (isSW and C.soil_deep or C.ink_deep), isSW and N_SW_CRACK or N_SE_CRACK
      elseif isBranchCrack then
        return (isSW and C.canyon_deep or C.soil_deep), isSW and N_SW_CRACK or N_SE_CRACK
      elseif u == crackX - 1 and dy >= 2 and dy <= 15 then
        -- Crisp catching-light fractured edge beside the fissure!
        return rockTone(isSW, (h < 45) and 1 or 2)
      elseif dy == 5 or dy == 13 then
        return rockTone(isSW, (h < 50) and 5 or 4)
      else
        return rockTone(isSW, (dy < 9) and ((h < 42) and 3 or 4) or ((h < 45) and 4 or 5))
      end
    end)
  end

  -- Col 5: Floating Island Meadow/Earth Cutaway Skirt (sleek 12px slab rim, dy=0..12)
  for row = 0, 1 do
    fillWallFace(5, row, 12, function(u, dy, isSW)
      local grassDip = ((u % 5 == 1 or u % 5 == 2) and 2 or 1)
      local wave = ((L.hash(math.floor(u / 3), 5, 5501 + row * 19) % 3) - 1)
      local d = dy + (wave > 0 and 1 or 0)
      local peb = L.hash(u, dy, 5527 + row * 17) % 100
      if isSW then
        if dy == 0 then
          return C.grass_sun, N_SW_LIP
        elseif dy <= grassDip then
          return (dy == grassDip) and C.grass_ao or C.grass_mid, N_SW_FACE
        elseif dy == grassDip + 1 then
          return C.soil_dark, N_SW_UNDER
        elseif dy == 12 then
          return C.ink, N_SW_UNDER
        elseif d <= 5 then
          return (peb < 14) and C.soil_hi or C.soil_warm, N_SW_FACE
        elseif d <= 8 then
          return (peb < 10) and C.stone_mid or C.soil_mid, N_SW_FACE
        elseif d <= 10 then
          return C.soil_dark, N_SW_FACE
        else
          return C.soil_deep, N_SW_UNDER
        end
      else
        if dy == 0 then
          return C.grass_mid, N_SE_LIP
        elseif dy <= grassDip then
          return (dy == grassDip) and C.grass_ao or C.grass_shade, N_SE_FACE
        elseif dy == grassDip + 1 then
          return C.soil_deep, N_SE_UNDER
        elseif dy == 12 then
          return C.ink, N_SE_UNDER
        elseif d <= 5 then
          return (peb < 12) and C.soil_warm or C.soil_mid, N_SE_FACE
        elseif d <= 8 then
          return (peb < 8) and C.stone_mortar or C.soil_dark, N_SE_FACE
        else
          return C.soil_deep, N_SE_FACE
        end
      end
    end)
  end

  -- Col 6: Floating Island Water Cutaway Skirt (sleek 12px slab rim, dy=0..12)
  for row = 0, 1 do
    fillWallFace(6, row, 12, function(u, dy, isSW)
      local shimmer = (u == 3 or u == 4 or u == 10 or u == 11)
      if isSW then
        if dy == 0 then
          return (u % 5 == 0) and C.water_bright or C.water_foam, N_SW_LIP
        elseif dy <= 3 then
          return (shimmer and dy <= 2) and C.water_foam or C.water_bright, N_SW_FACE
        elseif dy <= 6 then
          return (shimmer and dy % 2 == 0) and C.water_bright or C.water_sun, N_SW_FACE
        elseif dy <= 8 then
          return (shimmer and dy == 7) and C.water_sun or C.water_mid, N_SW_FACE
        elseif dy == 9 then
          return C.water_deep, N_SW_FACE
        elseif dy == 10 then
          return C.soil_dark, N_SW_UNDER
        elseif dy == 11 then
          return C.soil_deep, N_SW_UNDER
        else
          return C.ink, N_SW_UNDER
        end
      else
        if dy == 0 then
          return (u % 4 == 0) and C.water_bright or C.water_foam, N_SE_LIP
        elseif dy <= 3 then
          return (shimmer and dy == 1) and C.water_bright or C.water_sun, N_SE_FACE
        elseif dy <= 6 then
          return (shimmer and dy % 2 == 0) and C.water_sun or C.water_mid, N_SE_FACE
        elseif dy <= 9 then
          return C.water_deep, N_SE_FACE
        elseif dy == 10 then
          return C.soil_dark, N_SE_UNDER
        elseif dy == 11 then
          return C.soil_deep, N_SE_UNDER
        else
          return C.ink, N_SE_UNDER
        end
      end
    end)
  end

  -- Col 7: Floating Island Delta Sand-Clay Cutaway Skirt (sleek 12px slab rim, dy=0..12)
  for row = 0, 1 do
    fillWallFace(7, row, 12, function(u, dy, isSW)
      local sandDip = ((u % 5 == 1 or u % 5 == 2 or u % 5 == 3) and 2 or 1)
      local wave = ((L.hash(math.floor(u / 3), 7, 5701 + row * 23) % 3) - 1)
      local d = dy + (wave > 0 and 1 or 0)
      local peb = L.hash(u, dy, 5737 + row * 19) % 100
      if isSW then
        if dy == 0 then
          return C.delta_sand, N_SW_LIP
        elseif dy <= sandDip then
          return (dy == sandDip) and C.delta_shade or C.delta_sand, N_SW_FACE
        elseif dy == sandDip + 1 then
          return C.soil_hi, N_SW_UNDER
        elseif dy == 12 then
          return C.ink, N_SW_UNDER
        elseif d <= 5 then
          return (peb < 26) and C.canyon_dust or C.delta_shade, N_SW_FACE
        elseif d <= 8 then
          return (peb < 14) and C.stone_light or ((peb < 45) and C.soil_hi or C.soil_warm), N_SW_FACE
        elseif d <= 10 then
          return (peb < 22) and C.soil_warm or C.soil_mid, N_SW_FACE
        else
          return C.soil_dark, N_SW_UNDER
        end
      else
        if dy == 0 then
          return C.delta_shade, N_SE_LIP
        elseif dy <= sandDip then
          return (dy == sandDip) and C.soil_hi or C.delta_shade, N_SE_FACE
        elseif dy == sandDip + 1 then
          return C.soil_warm, N_SE_UNDER
        elseif dy == 12 then
          return C.ink, N_SE_UNDER
        elseif d <= 5 then
          return (peb < 24) and C.delta_shade or C.soil_hi, N_SE_FACE
        elseif d <= 8 then
          return (peb < 12) and C.stone_mid or ((peb < 45) and C.soil_warm or C.soil_mid), N_SE_FACE
        elseif d <= 10 then
          return C.soil_dark, N_SE_FACE
        else
          return C.soil_deep, N_SE_UNDER
        end
      end
    end)
  end

  -- Save native .aseprite and export crisp albedo, normal, and clean transparent emissive PNGs
  local asePath  = app.fs.joinPath(aseDir, "canyon_cliff_walls.aseprite")
  local pngPath  = app.fs.joinPath(tileDir, "canyon_cliff_walls.png")
  local normPath = app.fs.joinPath(tileDir, "canyon_cliff_walls_n.png")
  local emitPath = app.fs.joinPath(tileDir, "canyon_cliff_walls_emit.png")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(tileDir)
  spr:saveCopyAs(asePath)
  L.exportLayerPNG(spr, "albedo", pngPath)
  L.exportLayerPNG(spr, "normal", normPath)
  L.exportLayerPNG(spr, "emissive", emitPath)
  spr:close()
  print("Built canyon_cliff_walls: " .. pngPath)
end
