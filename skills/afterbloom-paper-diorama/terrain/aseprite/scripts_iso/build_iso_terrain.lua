-- Generates Afterbloom Stage 0 2:1 Isometric Terrain Tileset:
--   Source: aseprite/iso/terrain_tiles.aseprite
--   Export: godot/assets/iso/tiles/terrain_tiles.png (256 x 128, 8 cols x 4 rows of 32 x 32 cells)
--
-- Cell convention:
--   Top 32x16 diamond occupies y = 0..15 (4px apex, exact 2:1 stepped edges).
--   Recessed river water (Row 1) sits 3px lower (y = 3..18) for crisp riverbank depth.
--   Cutaway diorama skirts (Row 2) extend from y = 8..15 down to y = 24..31 (17px tall).
--   NW/NE fences (6,3) and (7,3) are authored with +8px Y headroom inside the cell so full
--   6px posts never clip; render them with offset (0, -8) to sit flush on NW/NE diamond edges.

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local spr = L.newSprite(256, 128, { "tiles" })
local img = L.getLayerImage(spr, "tiles", 1)

local function cellOrigin(col, row)
  return col * 32, row * 32
end

-- Calm sunlit meadow grass pixel (velvety pastel pastoral lawn, never noisy)
local function meadowPixel(lx, ly, seed)
  -- Group into soft 2x2 / 3x2 organic clusters so it reads calm like painted storybook paper
  local gx = math.floor(lx / 3)
  local gy = math.floor(ly / 2)
  local h = L.hash(gx, gy, seed) % 100
  local h2 = L.hash(lx, ly, seed + 31) % 100
  if h < 42 then
    return C.grass_sun
  elseif h < 86 then
    return C.grass_mid
  else
    if h2 < 35 then
      return C.grass_tip
    end
    return C.grass_sun
  end
end

-- Stamp a tidy 2-3px clustered grass tuft inside a meadow diamond
local function drawGrassTuft(ox, oy, lx, ly, colBase, colTip)
  if L.inDiamond32x16(lx, ly) then L.px(img, ox + lx, oy + ly, colBase) end
  if L.inDiamond32x16(lx + 1, ly) then L.px(img, ox + lx + 1, oy + ly, colBase) end
  if L.inDiamond32x16(lx, ly - 1) then L.px(img, ox + lx, oy + ly - 1, colTip) end
end

-- ============================================================================
-- ROW 0: Ground Terrain Tiles (y = 0..15 diamond)
-- ============================================================================

-- (0,0) Meadow Grass A (primary calm sunlit lawn)
do
  local ox, oy = cellOrigin(0, 0)
  L.fillDiamond32x16(img, ox, oy, function(lx, ly)
    return meadowPixel(lx, ly, 101)
  end)
  drawGrassTuft(ox, oy, 9, 6, C.grass_shade, C.grass_mid)
  drawGrassTuft(ox, oy, 20, 9, C.grass_shade, C.grass_mid)
  drawGrassTuft(ox, oy, 14, 12, C.grass_shade, C.grass_tip)
end

-- (1,0) Meadow Grass B (with tiny daisies & fallen pink sakura petal clusters)
do
  local ox, oy = cellOrigin(1, 0)
  L.fillDiamond32x16(img, ox, oy, function(lx, ly)
    return meadowPixel(lx, ly, 203)
  end)
  drawGrassTuft(ox, oy, 7, 8, C.grass_shade, C.grass_mid)
  drawGrassTuft(ox, oy, 22, 7, C.grass_shade, C.grass_mid)
  -- Tiny cream daisy cluster A
  L.px(img, ox + 11, oy + 6, C.paper_ivory)
  L.px(img, ox + 12, oy + 6, C.ochre_light)
  L.px(img, ox + 13, oy + 6, C.paper_ivory)
  L.px(img, ox + 12, oy + 5, C.paper_ivory)
  -- Tiny cream daisy cluster B
  L.px(img, ox + 19, oy + 10, C.paper_ivory)
  L.px(img, ox + 20, oy + 10, C.ochre_light)
  L.px(img, ox + 20, oy + 9, C.paper_ivory)
  -- Fallen sakura pink petal pairs
  L.px(img, ox + 15, oy + 3, C.sakura_hi)
  L.px(img, ox + 16, oy + 3, C.sakura_light)
  L.px(img, ox + 10, oy + 11, C.sakura_light)
  L.px(img, ox + 11, oy + 11, C.sakura_hi)
end

-- (2,0) Meadow Grass C (dappled sunlit clover variation)
do
  local ox, oy = cellOrigin(2, 0)
  L.fillDiamond32x16(img, ox, oy, function(lx, ly)
    local gx = math.floor((lx + 1) / 3)
    local gy = math.floor(ly / 2)
    local h = L.hash(gx, gy, 307) % 100
    if h < 22 then
      return C.grass_tip
    elseif h < 58 then
      return C.grass_sun
    elseif h < 90 then
      return C.grass_mid
    else
      return C.grass_shade
    end
  end)
  drawGrassTuft(ox, oy, 13, 5, C.grass_shade, C.grass_tip)
  drawGrassTuft(ox, oy, 18, 11, C.grass_shade, C.grass_mid)
  drawGrassTuft(ox, oy, 8, 9, C.grass_shade, C.grass_mid)
end

-- (3,0) Full Cobblestone Plaza (interlocking warm limestone stones + mortar)
do
  local ox, oy = cellOrigin(3, 0)
  L.fillDiamond32x16(img, ox, oy, function(lx, ly)
    local u, v = L.diamondToIsoUV(lx, ly)
    return L.cobblePixel(u, v, 409)
  end)
end

-- Shared helper for widened (+50%) Era I-II cobblestone straight roads with
-- dressed 2:1 limestone curbs, crisp grounded meadow verges, and 100% opaque shoulders.
--   axis = "nesw" -> runs along v, centered at u = 7.5  (tile 4,0)
--   axis = "nwse" -> runs along u, centered at v = 7.5  (tile 5,0)
-- Geometry in 16-unit diamond UV (center 7.5, discrete 0.5-unit 2:1 bands):
--   Carriageway : rawDist <= 5.35  (10.7/16, 22px wide = +50% over legacy 3.6; aligns with bridge inner deck w=-5..+5)
--   Dressed curb: 5.35 < rawDist <= 6.30 (2px continuous 2:1 interlocking limestone blocks; aligns with bridge parapets)
--   Meadow verge: 6.30 < rawDist <= 6.80 (C.grass_shade shadow lip) + 6.80..7.30 soft grounded grass transition
--   Meadow edge : rawDist > 7.30 (100% opaque meadowPixel across full 32x16 diamond for rotated views)
local function drawCobbleStraightRoad(ox, oy, axis, jitterSeed, cobbleSeed, meadowSeed)
  local isNESW = (axis == "nesw")
  local jitterSalt = isNESW and 11 or 17
  L.fillDiamond32x16(img, ox, oy, function(lx, ly)
    local u, v = L.diamondToIsoUV(lx, ly)
    local across = isNESW and u or v
    local along  = isNESW and v or u
    local rawDist = math.abs(across - 7.5)
    local isLitSide = (across < 7.5)

    -- Seamless 4-block-per-tile curb rhythm (4.0 divides 16 evenly -> zero tile-edge seams)
    local alongWrap = along + 16.0
    local blk = math.floor(alongWrap / 4.0) % 4
    local inBlk = (alongWrap / 4.0) - math.floor(alongWrap / 4.0)
    local edgeJitter = ((L.hash(math.floor(alongWrap / 2.0) % 8, jitterSalt, jitterSeed) % 100) / 100.0 - 0.5) * 1.1
    local innerSeamDist = rawDist + edgeJitter * 0.30

    if rawDist <= 5.35 then
      -- Subtle recessed inner gutter crease where cobblestones meet the dressed curb
      if rawDist >= 5.05 and (innerSeamDist > 5.20 or inBlk < 0.24) then
        return (isLitSide and inBlk >= 0.24) and C.stone_shade or C.stone_mortar
      end
      return L.cobblePixel(across, along, cobbleSeed)
    elseif rawDist <= 6.30 then
      -- Crisp 2px continuous 2:1 dressed limestone curb blocks
      if inBlk < 0.16 then
        return C.stone_mortar
      end
      local h = L.hash(blk, 19, cobbleSeed + 101) % 6
      if rawDist < 6.0 then
        -- Inner curb top face (sunlit NW/NE vs mid-lit SE/SW)
        if isLitSide then
          return (h <= 2) and C.stone_sun or C.stone_light
        else
          return (h <= 2) and C.stone_light or C.stone_mid
        end
      else
        -- Outer beveled curb shoulder
        if isLitSide then
          return (h <= 3) and C.stone_light or C.stone_mid
        else
          return (h <= 3) and C.stone_mid or C.stone_shade
        end
      end
    elseif rawDist <= 6.80 then
      -- Crisp grounded grass shadow lip right along the curb
      return C.grass_shade
    elseif rawDist <= 7.30 then
      -- Soft continuous verge transition into sunlit meadow (prevents 1px dotted edge)
      local vh = L.hash(blk, isLitSide and 3 or 7, meadowSeed) % 5
      if (not isLitSide and vh <= 2) or (isLitSide and vh == 0) then
        return C.grass_shade
      end
      return C.grass_mid
    else
      return meadowPixel(lx, ly, meadowSeed)
    end
  end)
end

-- (4,0) Cobble Path NE-SW (runs along v axis, centered in u)
do
  local ox, oy = cellOrigin(4, 0)
  drawCobbleStraightRoad(ox, oy, "nesw", 503, 509, 511)
end

-- (5,0) Cobble Path NW-SE (runs along u axis, centered in v)
do
  local ox, oy = cellOrigin(5, 0)
  drawCobbleStraightRoad(ox, oy, "nwse", 601, 607, 613)
end

-- Helper to draw tilled soil 2:1 furrows inside a 32x16 diamond
local function drawTilledSoil(ox, oy, seed)
  L.fillDiamond32x16(img, ox, oy, function(lx, ly)
    local u, v = L.diamondToIsoUV(lx, ly)
    -- Thin tidy grass rim at the very outer border
    if u < 0.9 or u > 14.1 or v < 0.9 or v > 14.1 then
      return C.grass_shade
    end
    -- 3 crisp 2:1 parallel soil ridges along v (furrows spaced every ~4.3 iso units in u)
    local furrowPhase = ((u - 1.0) % 4.3) / 4.3
    local tex = L.hash(math.floor(lx / 2), ly, seed) % 100
    if furrowPhase < 0.22 then
      return C.soil_deep
    elseif furrowPhase < 0.42 then
      return C.soil_dark
    elseif furrowPhase < 0.72 then
      return (tex < 28) and C.soil_warm or C.soil_mid
    elseif furrowPhase < 0.88 then
      return (tex < 35) and C.soil_hi or C.soil_warm
    else
      return C.soil_dark
    end
  end)
end

-- (6,0) Tilled Soil (dark 2:1 furrows)
do
  local ox, oy = cellOrigin(6, 0)
  drawTilledSoil(ox, oy, 701)
end

-- (7,0) Flagstone Courtyard (larger dressed warm limestone slabs, 3x3 exact tile wrap)
do
  local ox, oy = cellOrigin(7, 0)
  local slabStep = 16.0 / 3.0
  L.fillDiamond32x16(img, ox, oy, function(lx, ly)
    local u, v = L.diamondToIsoUV(lx, ly)
    local uW = u + 16.0
    local vW = v + 16.0
    local row = math.floor(uW / slabStep) % 3
    local rowF = (uW / slabStep) - math.floor(uW / slabStep)
    local shift = (row % 2) * (slabStep * 0.5)
    local col = math.floor((vW + shift) / slabStep) % 3
    local colF = ((vW + shift) / slabStep) - math.floor((vW + shift) / slabStep)

    if rowF < 0.14 or colF < 0.14 then
      -- Occasional tiny moss pixel in mortar corner
      if rowF < 0.14 and colF < 0.22 and ((row + col) % 2 == 0) then
        return C.grass_mid
      end
      return C.stone_mortar
    end
    local h = L.hash(row * 5 + col, col * 11, 809) % 100
    if rowF < 0.28 or colF < 0.24 then
      return (h < 50) and C.stone_crown or C.stone_sun
    elseif rowF > 0.86 or colF > 0.88 then
      return C.stone_mid
    else
      return (h < 45) and C.stone_sun or C.stone_light
    end
  end)
end

-- ============================================================================
-- ROW 1: 4-frame Animated Recessed River Water & Riverbank Lip Overlays
-- ============================================================================

-- (0..3, 1) 4-frame animated River Water (recessed 3px down: diamond at y = 3..18)
for frame = 0, 3 do
  local ox, oy = cellOrigin(frame, 1)
  local woy = oy + 3 -- recessed 3px below meadow grass lip

  L.fillDiamond32x16(img, ox, woy, function(lx, ly)
    local u, v = L.diamondToIsoUV(lx, ly)
    -- Soft flowing turquoise current bands moving smoothly by 1px/frame along NW->SE
    local band = math.floor((v + math.sin((u + frame * 2) * 0.45) * 0.8) / 3.5)
    local streak = (math.floor(u + frame * 1.5) % 8)
    if band % 3 == 0 and streak >= 2 and streak <= 5 then
      return C.water_bright
    elseif band % 3 == 2 and streak <= 2 then
      return C.water_mid
    else
      return C.water_sun
    end
  end)

  -- Gentle animated 2:1 water ripple chunks moving 1px per frame (<=30% overlay, never rug-like)
  local shiftX = frame * 2
  local shiftY = frame
  local ripples = {
    { x = 8,  y = 4, len = 4 },
    { x = 18, y = 7, len = 5 },
    { x = 11, y = 11, len = 4 },
  }
  for _, rp in ipairs(ripples) do
    -- Wrap cleanly inside diamond center along 2:1 SE flow
    local rx = ((rp.x + shiftX - 6) % 16) + 6
    local ry = ((rp.y + shiftY - 3) % 10) + 3
    for i = 0, rp.len - 1 do
      local px = rx + i
      local py = ry + math.floor(i / 2)
      if L.inDiamond32x16(px, py) then
        local col = (i == 1 or i == 2) and C.water_foam or C.water_bright
        L.px(img, ox + px, woy + py, col)
      end
    end
  end
end

-- (4,1) Riverbank NW grass + exposed 3px earth bank + foam meniscus lip
-- Transparent interior so it overlays cleanly atop animated water frames!
do
  local ox, oy = cellOrigin(4, 1)
  for lx = 0, 15 do
    local yTop = 7 - math.floor(lx / 2) -- grass SE edge meeting this water tile's NW rim
    -- Grass overhanging lip (1px)
    local grassCol = (lx % 4 < 2) and C.grass_mid or C.grass_shade
    L.px(img, ox + lx, oy + yTop, grassCol)
    -- Exposed sunlit earth bank wall (2px)
    L.px(img, ox + lx, oy + yTop + 1, (lx % 3 == 0) and C.soil_mid or C.soil_warm)
    L.px(img, ox + lx, oy + yTop + 2, C.soil_dark)
    -- Sparkling foam & shallow turquoise waterline at recessed water rim (yTop + 3)
    local foamCol = ((lx + 1) % 5 ~= 0) and C.water_foam or C.water_bright
    L.px(img, ox + lx, oy + yTop + 3, foamCol)
    L.px(img, ox + lx, oy + yTop + 4, C.water_bright)
  end
end

-- (5,1) Riverbank NE grass + shaded 3px earth bank + foam meniscus lip
do
  local ox, oy = cellOrigin(5, 1)
  for lx = 16, 31 do
    local yTop = math.floor((lx - 16) / 2)
    local grassCol = (lx % 4 < 2) and C.grass_shade or C.grass_ao
    L.px(img, ox + lx, oy + yTop, grassCol)
    -- Shaded earth bank wall (cooler/darker than NW bank for upper-left light)
    L.px(img, ox + lx, oy + yTop + 1, (lx % 3 == 0) and C.soil_dark or C.soil_mid)
    L.px(img, ox + lx, oy + yTop + 2, C.soil_deep)
    -- Waterline foam & shallow meniscus
    local foamCol = (lx % 4 ~= 0) and C.water_foam or C.water_bright
    L.px(img, ox + lx, oy + yTop + 3, foamCol)
    L.px(img, ox + lx, oy + yTop + 4, C.water_bright)
  end
end

-- (6,1) Riverbank SW foreground edge / corner lip (subtle water shadow + shoreline foam & grass)
do
  local ox, oy = cellOrigin(6, 1)
  for lx = 0, 15 do
    local yRim = 11 + math.floor(lx / 2) -- recessed water SW rim
    L.px(img, ox + lx, oy + yRim - 2, C.water_bright)
    local foamCol = (lx % 3 ~= 0) and C.water_foam or C.water_bright
    L.px(img, ox + lx, oy + yRim - 1, foamCol)
    L.px(img, ox + lx, oy + yRim, C.water_deep)
    -- Crisp overhanging foreground meadow turf bevel
    L.px(img, ox + lx, oy + yRim + 1, (lx % 4 < 2) and C.grass_shade or C.grass_ao)
  end
  -- Tiny smooth river pebble nestled at SW corner
  L.px(img, ox + 5, oy + 12, C.stone_light)
  L.px(img, ox + 6, oy + 12, C.stone_mid)
  L.px(img, ox + 5, oy + 13, C.stone_mortar)
end

-- (7,1) Riverbank SE foreground edge / corner lip
do
  local ox, oy = cellOrigin(7, 1)
  for lx = 16, 31 do
    local yRim = 11 + math.floor((31 - lx) / 2)
    L.px(img, ox + lx, oy + yRim - 2, C.water_bright)
    local foamCol = ((lx + 1) % 3 ~= 0) and C.water_foam or C.water_bright
    L.px(img, ox + lx, oy + yRim - 1, foamCol)
    L.px(img, ox + lx, oy + yRim, C.water_deep)
    L.px(img, ox + lx, oy + yRim + 1, (lx % 4 < 2) and C.grass_ao or C.grass_shade)
  end
  -- Tiny pebble at SE bank
  L.px(img, ox + 25, oy + 12, C.stone_mid)
  L.px(img, ox + 26, oy + 12, C.stone_shade)
end

-- ============================================================================
-- ROW 2: Floating Diorama Cutaway Slab Skirts (exact 2:1, y = 8..31)
-- ============================================================================

-- Helper for soil strata band color
local function soilStrataPixel(xLocal, dy, sunlit, seed)
  -- Subtle wavy geological strata following 2:1 edge
  local wave = ((L.hash(math.floor(xLocal / 3), 5, seed) % 3) - 1)
  local d = dy + (wave > 0 and 1 or 0)
  local pebble = L.hash(xLocal, dy, seed + 19) % 100
  if sunlit then
    if dy <= 2 then
      return C.soil_warm
    elseif d <= 6 then
      if pebble < 12 then return C.soil_hi end
      return C.soil_warm
    elseif d <= 10 then
      if pebble < 10 then return C.soil_warm end
      return C.soil_mid
    elseif d <= 13 then
      return C.soil_dark
    else
      return C.soil_deep
    end
  else
    -- Shaded SE face: 1 full value step cooler/darker
    if dy <= 2 then
      return C.soil_mid
    elseif d <= 6 then
      if pebble < 10 then return C.soil_warm end
      return C.soil_mid
    elseif d <= 11 then
      return C.soil_dark
    else
      return C.soil_deep
    end
  end
end

-- (0,2) SW Face: Pale Limestone Retaining Wall (upper 11px) + Dark Cocoa Soil (lower 6px) + ink bottom
do
  local ox, oy = cellOrigin(0, 2)
  for lx = 0, 15 do
    local yTop = 8 + math.floor(lx / 2)
    for dy = 0, 16 do
      local col
      if dy == 0 then
        -- Crisp architectural top coping seam right beneath meadow edge
        col = C.ink
      elseif dy <= 10 then
        col = L.ashlarSkirtPixel(lx, dy, "sw", 901)
      elseif dy == 11 then
        col = C.ink_sepia
      elseif dy <= 13 then
        col = (L.hash(lx, dy, 907) % 100 < 30) and C.soil_warm or C.soil_mid
      elseif dy <= 15 then
        col = (dy == 14) and C.soil_dark or C.soil_deep
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
end

-- (1,2) SW Face: Layered Cocoa Soil Strata + 3px overhanging grass rim + ink bottom
do
  local ox, oy = cellOrigin(1, 2)
  for lx = 0, 15 do
    local yTop = 8 + math.floor(lx / 2)
    local grassDip = (lx % 5 == 1 or lx % 5 == 2) and 3 or 2
    for dy = 0, 16 do
      local col
      if dy == 0 then
        col = C.grass_sun
      elseif dy == 1 then
        col = C.grass_mid
      elseif dy <= grassDip then
        col = (dy == grassDip) and C.grass_ao or C.grass_shade
      elseif dy == grassDip + 1 then
        col = C.soil_dark -- crisp turf overhang contact shadow
      elseif dy <= 15 then
        col = soilStrataPixel(lx, dy - 2, true, 919)
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
end

-- (2,2) SE Face: Shaded Layered Cocoa Soil Strata + overhanging grass rim + ink bottom
do
  local ox, oy = cellOrigin(2, 2)
  for lx = 16, 31 do
    local yTop = 8 + math.floor((31 - lx) / 2)
    local grassDip = ((31 - lx) % 5 == 2 or (31 - lx) % 5 == 3) and 3 or 2
    for dy = 0, 16 do
      local col
      if dy == 0 then
        col = C.grass_mid
      elseif dy == 1 then
        col = C.grass_shade
      elseif dy <= grassDip then
        col = C.grass_ao
      elseif dy == grassDip + 1 then
        col = C.soil_deep
      elseif dy <= 15 then
        col = soilStrataPixel(lx - 16, dy - 2, false, 929)
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
end

-- (3,2) SE Face: Shaded Limestone Retaining Wall + Soil + ink bottom
do
  local ox, oy = cellOrigin(3, 2)
  for lx = 16, 31 do
    local yTop = 8 + math.floor((31 - lx) / 2)
    for dy = 0, 16 do
      local col
      if dy == 0 then
        col = C.ink
      elseif dy <= 10 then
        col = L.ashlarSkirtPixel(lx - 16, dy, "se", 937)
      elseif dy == 11 then
        col = C.ink
      elseif dy <= 13 then
        col = C.soil_dark
      elseif dy <= 15 then
        col = C.soil_deep
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
end

-- (4,2) Front V-Corner Cap (joins SW sunlit & SE shaded faces at x = 15..16 with ink ridge)
do
  local ox, oy = cellOrigin(4, 2)
  -- Left half (SW sunlit)
  for lx = 0, 15 do
    local yTop = 8 + math.floor(lx / 2)
    local grassDip = (lx % 5 == 1 or lx % 5 == 2) and 3 or 2
    for dy = 0, 16 do
      local col
      if lx == 15 and dy >= 1 then
        col = C.ink -- crisp center architectural corner seam
      elseif dy == 0 then
        col = C.grass_sun
      elseif dy == 1 then
        col = C.grass_mid
      elseif dy <= grassDip then
        col = C.grass_shade
      elseif dy == grassDip + 1 then
        col = C.soil_dark
      elseif dy <= 15 then
        col = soilStrataPixel(lx, dy - 2, true, 941)
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
  -- Right half (SE shaded)
  for lx = 16, 31 do
    local yTop = 8 + math.floor((31 - lx) / 2)
    local grassDip = ((31 - lx) % 5 == 2) and 3 or 2
    for dy = 0, 16 do
      local col
      if lx == 16 and dy >= 1 then
        col = (dy == 16) and C.ink or C.soil_deep
      elseif dy == 0 then
        col = C.grass_mid
      elseif dy == 1 then
        col = C.grass_shade
      elseif dy <= grassDip then
        col = C.grass_ao
      elseif dy == grassDip + 1 then
        col = C.soil_deep
      elseif dy <= 15 then
        col = soilStrataPixel(lx - 16, dy - 2, false, 947)
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
end

-- (5,2) SW River Cutaway Cross-Section (crystal turquoise depth slice, recessed 3px top -> aligned bottom!)
do
  local ox, oy = cellOrigin(5, 2)
  for lx = 0, 15 do
    local yTop = 11 + math.floor(lx / 2) -- matches 3px recessed water level
    for dy = 0, 13 do
      local col
      local shimmer = (lx == 4 or lx == 5 or lx == 11)
      if dy == 0 then
        col = C.water_foam
      elseif dy <= 3 then
        col = (shimmer and dy <= 2) and C.water_foam or C.water_bright
      elseif dy <= 7 then
        col = (shimmer and dy % 2 == 0) and C.water_bright or C.water_sun
      elseif dy <= 9 then
        col = (shimmer and dy == 8) and C.water_sun or C.water_mid
      elseif dy == 10 then
        col = C.water_deep
      elseif dy == 11 then
        col = C.soil_dark
      elseif dy == 12 then
        col = C.soil_deep
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
end

-- (6,2) SE River Cutaway Cross-Section (mirrored cool-shaded turquoise depth slice)
do
  local ox, oy = cellOrigin(6, 2)
  for lx = 16, 31 do
    local yTop = 11 + math.floor((31 - lx) / 2)
    local shimmer = (lx == 20 or lx == 26 or lx == 27)
    for dy = 0, 13 do
      local col
      if dy == 0 then
        col = C.water_foam
      elseif dy <= 3 then
        col = (shimmer and dy == 1) and C.water_bright or C.water_sun
      elseif dy <= 7 then
        col = (shimmer and dy % 2 == 0) and C.water_sun or C.water_mid
      elseif dy <= 10 then
        col = C.water_deep
      elseif dy == 11 then
        col = C.soil_dark
      elseif dy == 12 then
        col = C.soil_deep
      else
        col = C.ink
      end
      L.px(img, ox + lx, oy + yTop + dy, col)
    end
  end
end

-- (7,2) Soft solid-pixel paper shadow corner tile (100% binary alpha stippled paper shadow!)
do
  local ox, oy = cellOrigin(7, 2)
  L.fillDiamond32x16(img, ox, oy + 8, function(lx, ly)
    local xl, xr = L.diamond32x16Span(ly)
    local edgeDist = math.min(lx - xl, xr - lx, ly, 15 - ly)
    if edgeDist <= 1 then
      -- Soft outer stipple using paper_edge (every 2nd pixel)
      if (lx + ly) % 2 == 0 then
        return C.paper_edge
      end
      return nil
    else
      -- Core solid-pixel soft archival shadow checkerboard (stone_light / paper_edge)
      if (lx + ly) % 2 == 0 then
        return C.stone_light
      elseif (lx % 2 == 0) then
        return C.paper_edge
      end
      return nil
    end
  end)
end

-- ============================================================================
-- ROW 3: Crop Plots, Lily Pads & Isometric Wooden Rail Fences
-- ============================================================================

-- Helper: stamp one plump miniature cabbage rosette centered at (cx, cy)
local function drawCabbage(ox, oy, cx, cy)
  -- Crisp bottom-right shadow/outline cup
  L.px(img, ox + cx - 1, oy + cy + 1, C.ink)
  L.px(img, ox + cx,     oy + cy + 1, C.ink)
  L.px(img, ox + cx + 1, oy + cy + 1, C.ink)
  L.px(img, ox + cx + 2, oy + cy,     C.pine_deep)
  -- Plump leafy dome (upper-left lit)
  L.px(img, ox + cx - 1, oy + cy,     C.crop_bright)
  L.px(img, ox + cx,     oy + cy,     C.crop_deep)
  L.px(img, ox + cx + 1, oy + cy,     C.crop_deep)
  L.px(img, ox + cx - 1, oy + cy - 1, C.grass_tip)
  L.px(img, ox + cx,     oy + cy - 1, C.crop_bright)
  L.px(img, ox + cx + 1, oy + cy - 1, C.crop_bright)
  L.px(img, ox + cx,     oy + cy - 2, C.grass_tip)
end

-- (0,3) Cabbage / Lettuce Crop Plot (3 crisp 2:1 rows packed with plump leafy rosettes)
do
  local ox, oy = cellOrigin(0, 3)
  drawTilledSoil(ox, oy, 1009)
  -- 3 rows running NE->SW (step (+4, -2) along row; step (+4, +2) across rows)
  local centers = {
    -- Back furrow row
    { 11, 4 }, { 15, 2 }, { 7, 6 },
    -- Middle furrow row
    { 11, 8 }, { 15, 6 }, { 19, 4 },
    -- Front furrow row
    { 15, 10 }, { 19, 8 }, { 23, 6 },
  }
  -- Draw back-to-front by Y
  table.sort(centers, function(a, b) return a[2] < b[2] end)
  for _, pt in ipairs(centers) do
    drawCabbage(ox, oy, pt[1], pt[2])
  end
end

-- (1,3) Herb / Flower Garden Plot (3 neat 2:1 rows of blooming village garden tufts)
do
  local ox, oy = cellOrigin(1, 3)
  drawTilledSoil(ox, oy, 1019)
  local beds = {
    { 14, 3, C.sakura_hi,  C.sakura_mid },
    { 10, 5, C.ochre_light, C.emit_gold },
    { 18, 5, C.paper_ivory, C.ochre_light },
    { 7,  7, C.sakura_light, C.sakura_mid },
    { 15, 7, C.sakura_hi,  C.sakura_light },
    { 22, 7, C.ochre_light, C.emit_gold },
    { 11, 9, C.paper_ivory, C.sakura_light },
    { 19, 9, C.sakura_hi,  C.sakura_mid },
    { 15, 11, C.ochre_light, C.paper_ivory },
  }
  for _, b in ipairs(beds) do
    local cx, cy, fHi, fMid = b[1], b[2], b[3], b[4]
    L.px(img, ox + cx - 1, oy + cy + 1, C.pine_deep)
    L.px(img, ox + cx,     oy + cy + 1, C.crop_deep)
    L.px(img, ox + cx + 1, oy + cy + 1, C.pine_deep)
    L.px(img, ox + cx - 1, oy + cy,     C.crop_bright)
    L.px(img, ox + cx,     oy + cy,     C.crop_deep)
    L.px(img, ox + cx + 1, oy + cy,     C.crop_deep)
    L.px(img, ox + cx,     oy + cy - 1, fHi)
    L.px(img, ox + cx + 1, oy + cy - 1, fMid)
  end
end

-- (2,3) Sprouting Crop Plot (tender twin-leaf seedlings along 2:1 soil ridges)
do
  local ox, oy = cellOrigin(2, 3)
  drawTilledSoil(ox, oy, 1031)
  local sprouts = {
    { 15, 3 }, { 11, 5 }, { 7, 7 },
    { 19, 5 }, { 15, 7 }, { 11, 9 },
    { 23, 7 }, { 19, 9 }, { 15, 11 },
  }
  for _, sp in ipairs(sprouts) do
    local cx, cy = sp[1], sp[2]
    L.px(img, ox + cx,     oy + cy,     C.crop_deep)
    L.px(img, ox + cx - 1, oy + cy - 1, C.grass_tip)
    L.px(img, ox + cx + 1, oy + cy - 1, C.crop_bright)
  end
end

-- (3,3) Lily Pads & Pink Lotus Blossom (transparent bg, aligned to recessed water y = 3..18)
do
  local ox, oy = cellOrigin(3, 3)
  local clip = { ox, oy, ox + 31, oy + 31 }
  -- Subtle white water rings around pads
  L.ellipse(img, ox + 12, oy + 11, 5.2, 2.8, C.water_foam, clip)
  L.ellipse(img, ox + 21, oy + 14, 4.2, 2.3, C.water_foam, clip)
  -- Erase interior of foam back to transparent before drawing pads
  L.ellipse(img, ox + 12, oy + 11, 4.4, 2.2, L.TRANSPARENT, clip)
  L.ellipse(img, ox + 21, oy + 14, 3.4, 1.7, L.TRANSPARENT, clip)

  -- Larger lily pad (left-upper)
  L.ellipse(img, ox + 12, oy + 10, 4.2, 2.2, C.pine_deep, clip)
  L.ellipse(img, ox + 12, oy + 10, 3.6, 1.7, C.crop_deep, clip)
  L.px(img, ox + 10, oy + 9, C.crop_bright)
  L.px(img, ox + 11, oy + 9, C.crop_bright)
  L.px(img, ox + 12, oy + 9, C.grass_tip)
  -- Characteristic V-notch
  L.px(img, ox + 15, oy + 10, L.TRANSPARENT)
  L.px(img, ox + 16, oy + 10, L.TRANSPARENT)

  -- Smaller lily pad (right-lower)
  L.ellipse(img, ox + 21, oy + 13, 3.2, 1.7, C.pine_deep, clip)
  L.ellipse(img, ox + 21, oy + 13, 2.6, 1.2, C.crop_deep, clip)
  L.px(img, ox + 19, oy + 12, C.crop_bright)
  L.px(img, ox + 20, oy + 12, C.crop_bright)
  L.px(img, ox + 18, oy + 13, L.TRANSPARENT)

  -- Cute pink lotus blossom perched on the larger pad!
  L.px(img, ox + 10, oy + 8, C.sakura_mid)
  L.px(img, ox + 11, oy + 8, C.sakura_light)
  L.px(img, ox + 12, oy + 8, C.sakura_light)
  L.px(img, ox + 13, oy + 8, C.sakura_mid)
  L.px(img, ox + 11, oy + 7, C.sakura_hi)
  L.px(img, ox + 12, oy + 7, C.emit_gold)
  L.px(img, ox + 13, oy + 7, C.sakura_hi)
  L.px(img, ox + 12, oy + 6, C.sakura_hi)
end

-- Helper to draw a crisp 2:1 isometric rustic wooden rail fence segment inside a 32x32 cell
-- slopeDir: +1 means y increases as x increases (SW, NE); -1 means y decreases as x increases (SE, NW)
local function drawFenceSegment(colIdx, xStart, yStart, slopeDir, sunlit)
  local ox, oy = cellOrigin(colIdx, 3)
  local clip = { ox, oy, ox + 31, oy + 31 }
  local postFill = sunlit and C.timber_warm or C.timber_mid
  local postShade = sunlit and C.timber_mid or C.timber_dark
  local postTop = sunlit and C.ochre_light or C.ochre_mid
  local railTop = sunlit and C.ochre_mid or C.timber_warm
  local railBot = sunlit and C.timber_warm or C.timber_dark

  local function baseY(dx)
    return yStart + slopeDir * math.floor(dx / 2)
  end

  -- 2 parallel 2:1 horizontal rails across dx = 1..14
  for dx = 1, 14 do
    local yb = baseY(dx)
    -- Upper rail
    L.px(img, ox + xStart + dx, oy + yb - 5, railTop, clip)
    L.px(img, ox + xStart + dx, oy + yb - 4, railBot, clip)
    -- Lower rail
    L.px(img, ox + xStart + dx, oy + yb - 2, railTop, clip)
    L.px(img, ox + xStart + dx, oy + yb - 1, railBot, clip)
  end

  -- 3 sturdy vertical wooden fence posts at dx = 2, 7, 13 (each 2px wide x 7px tall)
  local postOffsets = { 1, 7, 13 }
  for _, dx in ipairs(postOffsets) do
    local yb = baseY(dx)
    local px = ox + xStart + dx
    -- Post cap
    L.px(img, px,     oy + yb - 6, postTop, clip)
    L.px(img, px + 1, oy + yb - 6, postFill, clip)
    -- Post shaft
    for h = 5, 0, -1 do
      L.px(img, px,     oy + yb - h, postFill, clip)
      L.px(img, px + 1, oy + yb - h, postShade, clip)
    end
  end

  -- Crisp 1px warm espresso ink outer outline (4-connected)
  L.addOutline(img, ox, oy, ox + 31, oy + 31, C.ink, false)
end

-- (4,3) Wooden Rail Fence SW edge: base runs (0,8) -> (15,15)
drawFenceSegment(4, 0, 8, 1, true)

-- (5,3) Wooden Rail Fence SE edge: base runs (16,15) -> (31,8)
drawFenceSegment(5, 16, 15, -1, false)

-- (6,3) Wooden Rail Fence NW edge: base runs (0,15) -> (15,8) (+8px Y headroom; draw at offset (0,-8))
drawFenceSegment(6, 0, 15, -1, true)

-- (7,3) Wooden Rail Fence NE edge: base runs (16,8) -> (31,15) (+8px Y headroom; draw at offset (0,-8))
drawFenceSegment(7, 16, 8, 1, false)

-- Save native .aseprite & export PNG
local aseOut = app.fs.joinPath(root, "aseprite", "iso", "terrain_tiles.aseprite")
local pngOut = app.fs.joinPath(root, "godot", "assets", "iso", "tiles", "terrain_tiles.png")
L.saveAndExport(spr, aseOut, pngOut)
spr:close()
print("Built terrain_tiles: " .. pngOut)
