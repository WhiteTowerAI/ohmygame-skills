-- Generates Afterbloom Step 9A Hybrid Ghibli Corner-Height Sloped Isometric Terrain Tileset:
--   Source: aseprite/iso/biome_sloped_tiles.aseprite
--   Export: godot/assets/iso/tiles/biome_sloped_tiles.png   (480 x 96, 15 cols x 4 rows of 32 x 24)
--           godot/assets/iso/tiles/biome_sloped_tiles_n.png (480 x 96, +Y UP tilted 3D facet normals)
--
-- Exact Pixel-Locked Age-of-Empires-II Corner-Height Geometry (SLOPE_STEP_PX = 8, anchor (16, 16)):
--   Columns m = 0..14 represent the 4-bit relative corner height mask (bN, bE, bS, bW) in {0, 1}:
--     bN = (m & 1), bE = ((m >> 1) & 1), bS = ((m >> 2) & 1), bW = ((m >> 3) & 1)
--   Shared-edge discrete function edgeStep(t, d) for t in 0..15, d in {-1, 0, +1}:
--     d ==  0 -> floor(t / 2)   (exact 2:1 flat edge)
--     d ==  1 -> 0              (exact horizontal raised edge)
--     d == -1 -> t              (exact 1:1 steep descending edge)
--   Edges of cell (32 x 24):
--     x in 0..15:  yNW(x) = (8  - 8*bN) + edgeStep(15 - x, bW - bN)
--                  ySW(x) = (16 - 8*bW) + edgeStep(x,      bS - bW)
--     x in 16..31: yNE(x) = (8  - 8*bN) + edgeStep(x - 16, bE - bN)
--                  ySE(x) = (16 - 8*bE) + edgeStep(31 - x, bS - bE)
--   Mathematical guarantee:
--     1. m = 0 matches biome_ground_tiles.png 288-px diamond shifted down +8px PIXEL-FOR-PIXEL.
--     2. Adjacent tiles share bit-identical world edge scanlines across ALL 225 mask pairs -> 0 pinholes!
--     3. 4 Biome Rows: 0=Plains, 1=Jungle, 2=Stone Canyon, 3=River Delta Sandbank.
--
-- Strictly locked to aseprite/palettes/afterbloom_iso_paper.gpl (96 colors).
-- Binary alpha (0 or 255), zero #000000, zero #FFFFFF, zero Mayor Crimson #C63F35, zero 1x1 strays.

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local aseDir  = app.fs.joinPath(root, "aseprite", "iso")
local tileDir = app.fs.joinPath(root, "godot", "assets", "iso", "tiles")

local CELL_W = 32
local CELL_H = 24
local COLS   = 15
local ROWS   = 4

-- Canonical discrete edge step (t in 0..15, d in {-1, 0, +1})
local function edgeStep(t, d)
  if d == 0 then
    return math.floor(t / 2)
  elseif d == 1 then
    return 0
  else
    return t
  end
end

-- Decode 4-bit corner height mask m in 0..14 -> bN, bE, bS, bW in {0, 1}
local function decodeMask(m)
  local bN = m % 2
  local bE = math.floor(m / 2) % 2
  local bS = math.floor(m / 4) % 2
  local bW = math.floor(m / 8) % 2
  return bN, bE, bS, bW
end

-- Exact column interval [yTop, yBot] (inclusive, strictly inside 0..23) for mask m at lx in 0..31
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

-- Determine fold diagonal split for mask m (guaranteed convex on hills & clean flat triangles on 3-corner masks!):
--   "we" -> split along W-E diagonal (singleton N or S corner: m in {1, 4, 11, 14}, plus W-E saddle m=10)
--   "ns" -> split along N-S diagonal (singleton E or W corner: m in {2, 7, 8, 13}, plus N-S saddle m=5)
local function splitModeForMask(m)
  if m == 1 or m == 4 or m == 10 or m == 11 or m == 14 then
    return "we"
  elseif m == 2 or m == 5 or m == 7 or m == 8 or m == 13 then
    return "ns"
  else
    -- Coplanar masks (0, 3, 6, 9, 12): either split yields identical plane normal
    return "ns"
  end
end

-- 3D cross product & normalization helper for exact triangle surface normals
-- World local coords for a tile:
--   +x = screen-right (W -> E, span [-1, +1])
--   +y = receding-North (S -> N, span [-1, +1])
--   +z = height UP (0 or SLOPE_RELIEF)
local SLOPE_RELIEF = 0.72

local function triWorldNormal(ax, ay, az, bx, by, bz, cx, cy, cz)
  local ux, uy, uz = bx - ax, by - ay, bz - az
  local vx, vy, vz = cx - ax, cy - ay, cz - az
  local nx = uy * vz - uz * vy
  local ny = uz * vx - ux * vz
  local nz = ux * vy - uy * vx
  if nz < 0 then
    nx, ny, nz = -nx, -ny, -nz
  end
  local len = math.sqrt(nx * nx + ny * ny + nz * nz)
  if len < 1e-6 then
    return 0.0, 0.0, 1.0
  end
  return nx / len, ny / len, nz / len
end

-- Map 3D world normal (nx_r, ny_n, nz_u) into locked Afterbloom +Y UP tangent-space normal
-- Matching iso_diorama_grade.gdshader: flat (0, 0, 1) -> L.NORM_GROUND = (0.0, 0.78, 0.62)!
local function worldToTangentNormal(nx_r, ny_n, nz_u)
  local tx = nx_r
  local ty = nz_u * 0.78 + ny_n * 0.62
  local tz = nz_u * 0.62 - ny_n * 0.78
  if tz < 0.14 then tz = 0.14 end
  return L.packNormal(tx, ty, tz)
end

-- Studio Ghibli upper-left directional key light in world (right, north, up) coords:
-- Upper-left front-warm key so SW/W slopes catch bright sunlight & SE/E slopes fall into rich cool shade!
local LIGHT_X, LIGHT_Y, LIGHT_Z = -0.66, -0.26, 0.70
do
  local l = math.sqrt(LIGHT_X * LIGHT_X + LIGHT_Y * LIGHT_Y + LIGHT_Z * LIGHT_Z)
  LIGHT_X, LIGHT_Y, LIGHT_Z = LIGHT_X / l, LIGHT_Y / l, LIGHT_Z / l
end

-- Compute the two triangle normals + directional light values for mask m
local function computeMaskFacets(m)
  local bN, bE, bS, bW = decodeMask(m)
  local zN, zE, zS, zW = bN * SLOPE_RELIEF, bE * SLOPE_RELIEF, bS * SLOPE_RELIEF, bW * SLOPE_RELIEF
  local mode = splitModeForMask(m)

  local fA, fB
  if mode == "ns" then
    -- fA = West triangle (W, N, S), fB = East triangle (N, E, S)
    local ax, ay, az = triWorldNormal(-1, 0, zW, 0, 1, zN, 0, -1, zS)
    local bx, by, bz = triWorldNormal(0, 1, zN, 1, 0, zE, 0, -1, zS)
    fA = {
      nx = ax, ny = ay, nz = az,
      lit = ax * LIGHT_X + ay * LIGHT_Y + az * LIGHT_Z,
      norm = worldToTangentNormal(ax, ay, az),
      steep = (1.0 - az),
    }
    fB = {
      nx = bx, ny = by, nz = bz,
      lit = bx * LIGHT_X + by * LIGHT_Y + bz * LIGHT_Z,
      norm = worldToTangentNormal(bx, by, bz),
      steep = (1.0 - bz),
    }
  else
    -- fA = North triangle (W, N, E), fB = South triangle (W, E, S)
    local ax, ay, az = triWorldNormal(-1, 0, zW, 0, 1, zN, 1, 0, zE)
    local bx, by, bz = triWorldNormal(-1, 0, zW, 1, 0, zE, 0, -1, zS)
    fA = {
      nx = ax, ny = ay, nz = az,
      lit = ax * LIGHT_X + ay * LIGHT_Y + az * LIGHT_Z,
      norm = worldToTangentNormal(ax, ay, az),
      steep = (1.0 - az),
    }
    fB = {
      nx = bx, ny = by, nz = bz,
      lit = bx * LIGHT_X + by * LIGHT_Y + bz * LIGHT_Z,
      norm = worldToTangentNormal(bx, by, bz),
      steep = (1.0 - bz),
    }
  end
  return mode, fA, fB
end

-- Determine which facet (fA or fB) owns pixel (lx, ly) for mask m, plus whether pixel sits on a convex ridge fold
local function pickFacet(m, mode, fA, fB, lx, ly)
  local _, bE, _, bW = decodeMask(m)
  if mode == "ns" then
    local onRidge = (lx == 15 or lx == 16) and (m == 5 or m == 7 or m == 13)
    if lx <= 15 then
      return fA, onRidge
    else
      return fB, onRidge
    end
  else
    -- Diagonal line from W = (0, 15.5 - 8*bW) to E = (31, 15.5 - 8*bE)
    local yW = 15.5 - 8.0 * bW
    local yE = 15.5 - 8.0 * bE
    local yDiag = yW + (yE - yW) * (lx / 31.0)
    local onRidge = (math.abs(ly - yDiag) <= 0.65) and (m == 10 or m == 11 or m == 14)
    if ly < yDiag then
      return fA, onRidge
    else
      return fB, onRidge
    end
  end
end

-- ============================================================================
-- Hand-Painted Ghibli Biome Surface Shaders (4 Biomes x All 15 Slope Masks)
-- ============================================================================

-- Row 0: Sunlit Plains Meadow (calm pastoral grass knolls & foothills)
local function plainsSlopePx(m, lx, ly, facet, onRidge, yTop, yBot)
  local gx = math.floor(lx / 3)
  local gy = math.floor(ly / 2)
  local h  = L.hash(gx + m * 7, gy + m * 3, 8101) % 100
  local n  = L.fbm2D(lx * 0.22 + m * 1.7, ly * 0.30 + m * 0.9, 8111)
  local lit = facet.lit
  local nCol = facet.norm

  -- Subtle sunlit crest glint along convex hill ridge
  if onRidge and lit > 0.72 and h < 65 then
    return C.grass_tip, nCol
  end

  if m == 0 then
    -- Flat canonical meadow matching biome_ground_tiles (0,0)
    if h < 45 then return C.grass_sun, nCol
    elseif h < 88 then return C.grass_mid, nCol
    else return C.grass_tip, nCol end
  elseif lit >= 0.80 then
    -- Bright sunlit SW/W grassy hillside
    if n > 0.64 or h < 34 then return C.grass_tip, nCol
    elseif n > 0.24 then return C.grass_sun, nCol
    else return C.grass_mid, nCol end
  elseif lit >= 0.66 then
    -- Warm mid-lit gentle meadow slope
    if n > 0.66 then return C.grass_tip, nCol
    elseif n > 0.30 then return C.grass_sun, nCol
    else return C.grass_mid, nCol end
  elseif lit >= 0.50 then
    -- Softly shaded back/side meadow slope
    if n > 0.62 then return C.grass_mid, nCol
    elseif n > 0.24 then return C.grass_shade, nCol
    else return C.crop_deep, nCol end
  else
    -- Deep cool-shaded SE meadow hillside
    if (ly - yTop) <= 1 and h < 35 then return C.grass_mid, nCol end
    if n > 0.66 then return C.grass_shade, nCol
    elseif n > 0.28 then return C.crop_deep, nCol
    else return C.grass_ao, nCol end
  end
end

-- Row 1: Deep Jungle Mossy Canopy Floor (lush velvety emerald knolls & terraces)
local function jungleSlopePx(m, lx, ly, facet, onRidge, yTop, yBot)
  local gx = math.floor(lx / 3)
  local gy = math.floor(ly / 2)
  local h  = L.hash(gx + m * 5, gy + m * 11, 8201) % 100
  local n  = L.fbm2D(lx * 0.24 + m * 2.1, ly * 0.30 + m * 1.3, 8219)
  local lit = facet.lit
  local nCol = facet.norm

  if onRidge and lit > 0.72 and h < 58 then
    return C.jungle_sun, nCol
  end

  if m == 0 then
    if h < 42 then return C.jungle_mid, nCol
    elseif h < 78 then return C.jungle_shade, nCol
    else return C.jungle_moss, nCol end
  elseif lit >= 0.80 then
    -- Sun-dappled SW jungle mossy hillside
    if n > 0.76 and h < 40 then return C.jungle_hi, nCol
    elseif n > 0.42 then return C.jungle_sun, nCol
    elseif n > 0.18 then return C.jungle_mid, nCol
    else return C.jungle_moss, nCol end
  elseif lit >= 0.66 then
    -- Lush mid-lit emerald canopy slope
    if n > 0.66 then return C.jungle_sun, nCol
    elseif n > 0.30 then return C.jungle_mid, nCol
    else return C.jungle_shade, nCol end
  elseif lit >= 0.50 then
    -- Shaded mossy forest terrace
    if n > 0.62 then return C.jungle_moss, nCol
    elseif n > 0.26 then return C.jungle_shade, nCol
    else return C.jungle_deep, nCol end
  else
    -- Deep cool emerald SE jungle ridge shadow
    if n > 0.68 then return C.jungle_shade, nCol
    else return C.jungle_deep, nCol end
  end
end

-- Row 2: Stone Canyon Sandstone (calm painterly Ghibli ochre->terracotta rock slopes + broad geological strata!)
local function canyonSlopePx(m, lx, ly, facet, onRidge, yTop, yBot)
  local gx = math.floor(lx / 4)
  local gy = math.floor(ly / 2)
  local h  = L.hash(gx + m * 13, gy + m * 7, 8301) % 100
  local n  = L.fbm2D(lx * 0.16 + m * 1.9, ly * 0.26 + m * 1.1, 8329)
  local lit = facet.lit
  local nCol = facet.norm
  local isSloped = (m ~= 0) and (facet.steep > 0.08)

  -- Calm broad geological sandstone contour bands (zero noisy speckles!)
  local strataCoord = math.floor(ly + math.floor((lx - 16) * (facet.nx * 0.28)))
  local strataWave = strataCoord % 6
  local isStrataSeam = isSloped and (strataWave == 0) and (h < 56) and (ly > yTop) and (ly < yBot)
  local isStrataLip  = isSloped and (strataWave == 1) and (h < 42) and (ly > yTop) and (ly < yBot)

  -- Soft sunlit sandstone ridge highlight along convex mountain crest fold
  if onRidge and lit > 0.68 and h < 64 then
    return C.canyon_hi, L.packNormal(facet.nx * 0.6 - 0.18, 0.78, 0.56)
  end

  if m == 0 then
    if n > 0.72 then return C.canyon_dust, nCol
    elseif n > 0.36 then return C.canyon_sun, nCol
    else return C.canyon_mid, nCol end
  elseif lit >= 0.80 then
    -- Bright sunlit SW/W sandstone mountain flank!
    if isStrataSeam then return C.canyon_mid, nCol end
    if isStrataLip or n > 0.68 then return C.canyon_hi, nCol end
    if n > 0.36 then return C.canyon_dust, nCol end
    return C.canyon_sun, nCol
  elseif lit >= 0.64 then
    -- Warm sunlit-mid south/flat canyon slope (bridges smoothly between bright SW & shaded SE!)
    if isStrataSeam then return C.canyon_shade, nCol end
    if isStrataLip then return C.canyon_dust, nCol end
    if n > 0.68 then return C.canyon_dust, nCol
    elseif n > 0.28 then return C.canyon_sun, nCol
    else return C.canyon_mid, nCol end
  elseif lit >= 0.45 then
    -- Shaded ochre-terracotta slope
    if isStrataSeam then return C.canyon_deep, nCol end
    if isStrataLip then return C.canyon_mid, nCol end
    if n > 0.62 then return C.canyon_mid, nCol
    else return C.canyon_shade, nCol end
  else
    -- Rich cool-shaded SE canyon rock flank with calm deep strata bands (zero salt-and-pepper noise!)
    if isStrataSeam then return C.canyon_deep, L.packNormal(facet.nx, -0.18, 0.76) end
    if isStrataLip then return C.canyon_shade, nCol end
    if n > 0.56 then return C.canyon_shade, nCol
    else return C.canyon_deep, nCol end
  end
end

-- Row 3: River Delta Estuarine Sandbank Slopes (warm golden coastal dune slopes + solid parchment silhouette mask)
local function deltaSlopePx(m, lx, ly, facet, onRidge, yTop, yBot)
  local gx = math.floor(lx / 3)
  local gy = math.floor(ly / 2)
  local h  = L.hash(gx + m * 11, gy + m * 5, 8401) % 100
  local n  = L.fbm2D(lx * 0.22 + m * 1.4, ly * 0.30 + m * 0.8, 8419)
  local lit = facet.lit
  local nCol = facet.norm

  if onRidge and lit > 0.74 and h < 62 then
    return C.paper_edge, nCol
  end

  if m == 0 then
    if n > 0.76 and h < 35 then return C.paper_edge, nCol
    elseif n < 0.24 then return C.delta_shade, nCol
    else return C.delta_sand, nCol end
  elseif lit >= 0.78 then
    -- Sunlit golden sandbank slope
    if n > 0.56 then return C.paper_edge, nCol
    else return C.delta_sand, nCol end
  elseif lit >= 0.62 then
    -- Warm mid-lit beach slope
    if n > 0.72 then return C.paper_edge, nCol
    elseif n > 0.28 then return C.delta_sand, nCol
    else return C.delta_shade, nCol end
  elseif lit >= 0.48 then
    -- Soft shaded estuarine silt slope
    if n > 0.62 then return C.delta_sand, nCol
    else return C.delta_shade, nCol end
  else
    -- Cool shaded wet sandbank slope
    if n > 0.60 then return C.delta_shade, nCol
    else return C.soil_hi, nCol end
  end
end

local BIOME_SHADERS = {
  [0] = plainsSlopePx,
  [1] = jungleSlopePx,
  [2] = canyonSlopePx,
  [3] = deltaSlopePx,
}

-- ============================================================================
-- Build 480 x 96 Sprite (15 masks x 4 biome rows of 32 x 24)
-- ============================================================================
do
  local spr = L.newSprite(COLS * CELL_W, ROWS * CELL_H, { "albedo", "normal" })
  local img  = L.getLayerImage(spr, "albedo", 1)
  local nImg = L.getLayerImage(spr, "normal", 1)

  for m = 0, COLS - 1 do
    local mode, fA, fB = computeMaskFacets(m)
    local ox = m * CELL_W
    for row = 0, ROWS - 1 do
      local oy = row * CELL_H
      local shaderFn = BIOME_SHADERS[row]
      for lx = 0, CELL_W - 1 do
        local yTop, yBot = maskColumnBounds(m, lx)
        for ly = yTop, yBot do
          local facet, onRidge = pickFacet(m, mode, fA, fB, lx, ly)
          local col, nCol = shaderFn(m, lx, ly, facet, onRidge, yTop, yBot)
          L.px(img,  ox + lx, oy + ly, col)
          L.px(nImg, ox + lx, oy + ly, nCol)
        end
      end
    end
  end

  local asePath  = app.fs.joinPath(aseDir, "biome_sloped_tiles.aseprite")
  local pngPath  = app.fs.joinPath(tileDir, "biome_sloped_tiles.png")
  local normPath = app.fs.joinPath(tileDir, "biome_sloped_tiles_n.png")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(tileDir)
  spr:saveCopyAs(asePath)
  L.exportLayerPNG(spr, "albedo", pngPath)
  L.exportLayerPNG(spr, "normal", normPath)
  spr:close()
  print("Built biome_sloped_tiles: " .. pngPath)
end
