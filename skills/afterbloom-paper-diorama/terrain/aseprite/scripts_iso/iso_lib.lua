-- Reusable native Aseprite Lua 2:1 isometric pixel-art toolkit for Afterbloom Stage 0.
-- Strictly locked to aseprite/palettes/afterbloom_iso_paper.gpl (96 colors).
-- Every pixel plotted has alpha 0 or 255 (zero partial alpha, zero #000000, zero #FFFFFF).
-- Light direction across every sprite: upper-left sunlit (top brightest, SW mid-warm, SE cool-shade).

local L = {}

L.TRANSPARENT = app.pixelColor.rgba(0, 0, 0, 0)

-- Canonical short keys matching exact 1-based line order in afterbloom_iso_paper.gpl
local PALETTE_KEYS = {
  -- Inks & Archival Paper (1..6)
  "ink_deep", "ink", "ink_sepia", "paper_edge", "paper_cream", "paper_ivory",
  -- Meadow Grass & Crops (7..13)
  "grass_ao", "grass_shade", "grass_mid", "grass_sun", "grass_tip", "crop_deep", "crop_bright",
  -- Soil Strata & Farm Earth (14..18)
  "soil_deep", "soil_dark", "soil_mid", "soil_warm", "soil_hi",
  -- Limestone, Bridge & Cobblestone (19..24)
  "stone_mortar", "stone_shade", "stone_mid", "stone_light", "stone_sun", "stone_crown",
  -- River Water, Foam & Koi (25..31)
  "water_deep", "water_mid", "water_sun", "water_bright", "water_foam", "koi_coral", "koi_peach",
  -- Timber, Windmill & Plaster (32..39)
  "timber_dark", "timber_mid", "timber_warm", "ochre_mid", "ochre_light",
  "plaster_shade", "plaster_mid", "plaster_sun",
  -- Terracotta Roofs & Bakery Brick (40..45)
  "terra_deep", "terra_shade", "terra_mid", "terra_sun", "awning_red", "brick_warm",
  -- Chapel Slate, Conifers & Sakura (46..57)
  "slate_dark", "slate_mid", "slate_light",
  "pine_deep", "pine_shade", "pine_mid", "pine_sun",
  "sakura_deep", "sakura_mid", "sakura_light", "sakura_hi",
  "window_glass",
  -- Villagers, Mayor Accent & Emissive Gold (58..68)
  "skin_warm", "skin_shade", "tunic_cobalt", "tunic_navy", "mayor_crimson",
  "amber", "emit_orange", "emit_gold", "emit_core", "night_indigo", "night_deep",
  -- Deep Jungle (69..75)
  "jungle_deep", "jungle_shade", "jungle_mid", "jungle_sun", "jungle_hi",
  "jungle_moss", "jungle_blossom",
  -- Stone Canyon (76..81)
  "canyon_deep", "canyon_shade", "canyon_mid", "canyon_sun", "canyon_hi", "canyon_dust",
  -- Wall Minerals: Coal, Copper, Crystal (82..89)
  "coal_deep", "coal_mid", "copper_patina", "copper_mid", "copper_hi",
  "crystal_deep", "crystal_mid", "crystal_hi",
  -- River Delta & Modern Steel/Glass/Wi-Fi (90..96)
  "delta_sand", "delta_shade", "steel_dark", "steel_mid", "steel_light",
  "glass_tint", "wifi_violet",
}

function L.projectRoot()
  local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
  -- scriptDir is <root>/aseprite/scripts_iso
  return app.fs.normalizePath(app.fs.joinPath(scriptDir, "..", ".."))
end

function L.loadPalette(gplPath)
  local colors = {}
  local order = {}
  local f = io.open(gplPath, "r")
  if not f then
    error("Cannot open palette file: " .. tostring(gplPath))
  end
  local idx = 0
  for line in f:lines() do
    local trimmed = line:match("^%s*(.-)%s*$")
    if trimmed ~= ""
      and not trimmed:match("^#")
      and not trimmed:match("^GIMP")
      and not trimmed:match("^Name:")
      and not trimmed:match("^Columns:") then
      local r, g, b, label = trimmed:match("^(%d+)%s+(%d+)%s+(%d+)%s+(.*)$")
      if r and g and b then
        idx = idx + 1
        r, g, b = tonumber(r), tonumber(g), tonumber(b)
        local pxVal = app.pixelColor.rgba(r, g, b, 255)
        local key = PALETTE_KEYS[idx]
        if key then
          colors[key] = pxVal
        end
        local hex = string.format("#%02X%02X%02X", r, g, b)
        colors[hex] = pxVal
        colors[hex:lower()] = pxVal
        table.insert(order, { idx = idx, key = key, r = r, g = g, b = b, hex = hex, label = label, px = pxVal })
      end
    end
  end
  f:close()
  if idx ~= #PALETTE_KEYS then
    error("Palette count mismatch: got " .. tostring(idx) .. ", expected " .. tostring(#PALETTE_KEYS))
  end
  L.C = colors
  L.ORDER = order
  L.GPL_PATH = gplPath
  return colors
end

function L.init()
  local root = L.projectRoot()
  local gpl = app.fs.joinPath(root, "aseprite", "palettes", "afterbloom_iso_paper.gpl")
  L.loadPalette(gpl)
  return root, L.C
end

-- Create a new RGB Aseprite sprite with master palette attached
function L.newSprite(w, h, layerNames)
  local spr = Sprite(w, h, ColorMode.RGB)
  if L.GPL_PATH then
    spr:loadPalette(L.GPL_PATH)
  end
  layerNames = layerNames or { "art" }
  spr.layers[1].name = layerNames[1]
  for i = 2, #layerNames do
    local lyr = spr:newLayer()
    lyr.name = layerNames[i]
  end
  return spr
end

function L.getLayerImage(spr, layerName, frameIdx)
  frameIdx = frameIdx or 1
  for _, lyr in ipairs(spr.layers) do
    if lyr.name == layerName then
      local cel = lyr:cel(frameIdx)
      if not cel then
        cel = spr:newCel(lyr, frameIdx)
      end
      return cel.image
    end
  end
  error("Layer not found: " .. tostring(layerName))
end

-- Save native .aseprite and export crisp PNG safely
function L.saveAndExport(spr, asePath, pngPath)
  if asePath then
    app.fs.makeAllDirectories(app.fs.filePath(asePath))
    spr:saveCopyAs(asePath)
  end
  if pngPath then
    app.fs.makeAllDirectories(app.fs.filePath(pngPath))
    spr:saveCopyAs(pngPath)
  end
end

-- Export named layers individually to separate PNGs (e.g. albedo + emissive)
function L.exportLayerPNG(spr, layerName, pngPath)
  local savedVis = {}
  local found = false
  for i, lyr in ipairs(spr.layers) do
    savedVis[i] = lyr.isVisible
    if lyr.name == layerName then
      lyr.isVisible = true
      found = true
    else
      lyr.isVisible = false
    end
  end
  if not found then
    error("Cannot export missing layer: " .. tostring(layerName))
  end
  app.fs.makeAllDirectories(app.fs.filePath(pngPath))
  spr:saveCopyAs(pngPath)
  for i, lyr in ipairs(spr.layers) do
    lyr.isVisible = savedVis[i]
  end
end

-- Deterministic integer hash in [0, 9999]
function L.hash(x, y, seed)
  seed = seed or 17
  local n = (x * 374761393 + y * 668265263 + seed * 1442695041) % 2147483647
  n = ((n * 1103515245) + 12345) % 2147483647
  return n % 10000
end

function L.px(img, x, y, col, clip)
  if col == nil then return end
  x = math.floor(x)
  y = math.floor(y)
  if clip then
    if x < clip[1] or x > clip[3] or y < clip[2] or y > clip[4] then return end
  end
  if x < 0 or x >= img.width or y < 0 or y >= img.height then return end
  img:drawPixel(x, y, col)
end

function L.getPx(img, x, y)
  x = math.floor(x)
  y = math.floor(y)
  if x < 0 or x >= img.width or y < 0 or y >= img.height then return L.TRANSPARENT end
  return img:getPixel(x, y)
end

function L.isOpaque(p)
  return app.pixelColor.rgbaA(p) > 128
end

function L.rect(img, x, y, w, h, col, clip)
  for py = y, y + h - 1 do
    for px = x, x + w - 1 do
      L.px(img, px, py, col, clip)
    end
  end
end

function L.hline(img, x, y, len, col, clip)
  for i = 0, len - 1 do
    L.px(img, x + i, y, col, clip)
  end
end

function L.vline(img, x, y, len, col, clip)
  for i = 0, len - 1 do
    L.px(img, x, y + i, col, clip)
  end
end

-- Exact 2:1 stepped isometric line (dx = +/-2 per dy = +/-1)
-- dirX in {-1, 1}, dirY in {-1, 1}, steps = number of 2px vertical steps
function L.isoLine2to1(img, x0, y0, dirX, dirY, steps, col, clip)
  for i = 0, steps - 1 do
    local xA = x0 + dirX * (i * 2)
    local xB = xA + dirX
    local y = y0 + dirY * i
    L.px(img, xA, y, col, clip)
    L.px(img, xB, y, col, clip)
  end
end

-- Standard Bresenham line for non-2:1 strokes (branches, fence rails, tools)
function L.line(img, x0, y0, x1, y1, col, clip)
  x0, y0, x1, y1 = math.floor(x0), math.floor(y0), math.floor(x1), math.floor(y1)
  local dx = math.abs(x1 - x0)
  local sx = x0 < x1 and 1 or -1
  local dy = -math.abs(y1 - y0)
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    L.px(img, x0, y0, col, clip)
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

-- Exact 32x16 isometric diamond span (4px apex, matching rules/71-isometric.md iso-tile-32)
-- Row r in 0..15 -> returns xLeft, xRight (inclusive, in 0..31)
function L.diamond32x16Span(r)
  if r < 0 or r > 15 then return nil, nil end
  if r <= 7 then
    return 14 - 2 * r, 17 + 2 * r
  else
    local k = r - 8
    return 2 * k, 31 - 2 * k
  end
end

function L.inDiamond32x16(lx, ly)
  local xl, xr = L.diamond32x16Span(ly)
  if not xl then return false end
  return lx >= xl and lx <= xr
end

-- General even-width 2:1 diamond span of width W (height H = W/2), 4px apex
function L.diamondSpan(r, W)
  local H = math.floor(W / 2)
  if r < 0 or r >= H then return nil, nil end
  local halfH = math.floor(H / 2)
  if r < halfH then
    local xl = (halfH - 1 - r) * 2
    return xl, W - 1 - xl
  else
    local xl = (r - halfH) * 2
    return xl, W - 1 - xl
  end
end

-- Fill exact 32x16 diamond at (ox, oy) using callback fn(lx, ly) -> color
function L.fillDiamond32x16(img, ox, oy, colorOrFn)
  local isFn = type(colorOrFn) == "function"
  for ly = 0, 15 do
    local xl, xr = L.diamond32x16Span(ly)
    for lx = xl, xr do
      local col
      if isFn then
        col = colorOrFn(lx, ly)
      else
        col = colorOrFn
      end
      if col ~= nil then
        L.px(img, ox + lx, oy + ly, col)
      end
    end
  end
end

-- Convert local pixel (lx, ly) inside a 32x16 diamond into integer iso UV coordinates
-- u runs NW->SE (along +x axis), v runs NE->SW (along +y axis), both roughly 0..15
function L.diamondToIsoUV(lx, ly)
  -- Center of 32x16 diamond is (15.5, 7.5)
  local dx = lx - 15.5
  local dy = ly - 7.5
  local u = dy + dx * 0.5 + 7.5
  local v = dy - dx * 0.5 + 7.5
  return u, v
end

-- Draw a solid 2:1 ellipse (useful for shadows, lily pads, canopies, domes)
function L.ellipse(img, cx, cy, rx, ry, col, clip)
  local x0 = math.floor(cx - rx - 1)
  local x1 = math.ceil(cx + rx + 1)
  local y0 = math.floor(cy - ry - 1)
  local y1 = math.ceil(cy + ry + 1)
  for y = y0, y1 do
    for x = x0, x1 do
      local nx = (x - cx) / rx
      local ny = (y - cy) / ry
      if nx * nx + ny * ny <= 1.0 then
        L.px(img, x, y, col, clip)
      end
    end
  end
end

-- Selective 1px outer outline around opaque pixels inside [x0..x1, y0..y1]
-- Defaults to warm espresso ink (#3B2820), 4-connected so corners stay crisp and non-blobby.
function L.addOutline(img, x0, y0, x1, y1, outlineCol, diagToo)
  outlineCol = outlineCol or L.C.ink
  local pts = {}
  for y = y0, y1 do
    for x = x0, x1 do
      if not L.isOpaque(L.getPx(img, x, y)) then
        local hit = false
        if x > x0 and L.isOpaque(L.getPx(img, x - 1, y)) then hit = true end
        if x < x1 and L.isOpaque(L.getPx(img, x + 1, y)) then hit = true end
        if y > y0 and L.isOpaque(L.getPx(img, x, y - 1)) then hit = true end
        if y < y1 and L.isOpaque(L.getPx(img, x, y + 1)) then hit = true end
        if diagToo and not hit then
          if x > x0 and y > y0 and L.isOpaque(L.getPx(img, x - 1, y - 1)) then hit = true end
          if x < x1 and y > y0 and L.isOpaque(L.getPx(img, x + 1, y - 1)) then hit = true end
          if x > x0 and y < y1 and L.isOpaque(L.getPx(img, x - 1, y + 1)) then hit = true end
          if x < x1 and y < y1 and L.isOpaque(L.getPx(img, x + 1, y + 1)) then hit = true end
        end
        if hit then
          table.insert(pts, { x, y })
        end
      end
    end
  end
  for _, p in ipairs(pts) do
    L.px(img, p[1], p[2], outlineCol)
  end
end

-- Stamp hand-authored ASCII pixel art grid.
-- '.' skips pixel, '!' erases to transparent, other chars look up legend.
-- Optional flipMap swaps tokens when flipX=true to preserve upper-left light direction!
function L.stampGrid(img, ox, oy, rows, legend, clip, flipX, flipMap)
  for rIdx, row in ipairs(rows) do
    local len = #row
    for cIdx = 1, len do
      local ch = row:sub(cIdx, cIdx)
      if ch ~= "." then
        local tx = flipX and (ox + len - cIdx) or (ox + cIdx - 1)
        local ty = oy + rIdx - 1
        if ch == "!" then
          L.px(img, tx, ty, L.TRANSPARENT, clip)
        else
          if flipX and flipMap and flipMap[ch] then
            ch = flipMap[ch]
          end
          local col = legend[ch]
          if col == nil then
            error("Unknown grid token '" .. ch .. "' at row " .. tostring(rIdx))
          end
          L.px(img, tx, ty, col, clip)
        end
      end
    end
  end
end

-- Draw an organic foliage puff / blossom cluster (upper-left lit, zero pillow shading)
-- ramp = { deep, mid, light, hi } (3 or 4 colors from dark to bright)
function L.drawFoliagePuff(img, cx, cy, rx, ry, ramp, clip, seed, notchAmt)
  notchAmt = notchAmt or 0.16
  local x0 = math.floor(cx - rx - 1)
  local x1 = math.ceil(cx + rx + 1)
  local y0 = math.floor(cy - ry - 1)
  local y1 = math.ceil(cy + ry + 1)
  for y = y0, y1 do
    for x = x0, x1 do
      local dx = (x - cx) / rx
      local dy = (y - cy) / ry
      -- 2x2 clustered edge modulation (never 1px static noise)
      local gx = math.floor(x / 2)
      local gy = math.floor(y / 2)
      local n = ((L.hash(gx, gy, seed or 23) % 100) / 100.0 - 0.5) * notchAmt
      local d2 = dx * dx + dy * dy + n
      if d2 <= 1.0 then
        -- Upper-left directional light vector
        local lit = -(dx * 0.58 + dy * 0.80) + n * 0.45
        local col
        if #ramp >= 4 then
          if lit > 0.44 then
            col = ramp[4]
          elseif lit > 0.02 then
            col = ramp[3]
          elseif lit > -0.38 then
            col = ramp[2]
          else
            col = ramp[1]
          end
        else
          if lit > 0.25 then
            col = ramp[3]
          elseif lit > -0.25 then
            col = ramp[2]
          else
            col = ramp[1]
          end
        end
        L.px(img, x, y, col, clip)
      end
    end
  end
end

-- Cobblestone color helper in iso UV space (interlocking staggered warm limestone blocks)
function L.cobblePixel(u, v, seed)
  local C = L.C
  local rowH = 3.2
  local row = math.floor(u / rowH)
  local rowF = (u / rowH) - row
  local colW = 4.0
  local shift = (row % 2) * 2.0
  local colIdx = math.floor((v + shift) / colW)
  local colF = ((v + shift) / colW) - colIdx

  -- Mortar seams between rounded cobblestones
  if rowF < 0.20 or colF < 0.18 then
    return C.stone_mortar
  end
  -- Rounded corner mortar pocket
  if (rowF < 0.30 and (colF < 0.28 or colF > 0.90)) or (rowF > 0.88 and (colF < 0.28 or colF > 0.90)) then
    return C.stone_shade
  end

  local h = L.hash(row * 7 + colIdx, colIdx * 13 + row, seed or 41) % 100
  -- Subtle upper-left sunlit stone bevel
  if rowF < 0.42 and colF < 0.68 then
    if h < 45 then return C.stone_crown end
    return C.stone_sun
  end
  if rowF > 0.78 or colF > 0.82 then
    return C.stone_mid
  end
  if h < 22 then
    return C.stone_sun
  elseif h < 70 then
    return C.stone_light
  else
    return C.stone_mid
  end
end

-- Ashlar limestone retaining-wall block helper along a cutaway skirt face.
-- side = "sw" (sunlit left-front) or "se" (cool-shaded right-front)
-- xLocal in 0..15, dy in 0..10 (distance below top lip)
function L.ashlarSkirtPixel(xLocal, dy, side, seed)
  local C = L.C
  local sunlit = (side == "sw")

  -- 3 staggered courses of dressed ashlar blocks inside dy = 1..10:
  -- Course 0: dy = 1..3 (3 px tall), mortar at dy = 4
  -- Course 1: dy = 5..7 (3 px tall), mortar at dy = 8
  -- Course 2: dy = 9..10 (2 px tall)
  if dy == 4 or dy == 8 then
    return sunlit and C.stone_mortar or C.ink_sepia
  end
  local course = (dy <= 3) and 0 or ((dy <= 7) and 1 or 2)
  local blockW = 8
  local offset = (course % 2) * 4
  local bx = (xLocal + offset) % blockW
  local blockIdx = math.floor((xLocal + offset) / blockW)

  -- Vertical mortar joint
  if bx == 0 then
    return sunlit and C.stone_mortar or C.ink_sepia
  end

  local h = L.hash(blockIdx + course * 11, course * 17, seed or 73) % 100
  local isTopRow = (dy == 1 or dy == 5 or dy == 9)
  local isBotRow = (dy == 3 or dy == 7 or dy == 10)

  if sunlit then
    if isTopRow then
      return (h < 50) and C.stone_crown or C.stone_sun
    elseif isBotRow then
      return (h < 35) and C.stone_mid or C.stone_light
    else
      if h < 35 then return C.stone_sun
      elseif h < 80 then return C.stone_light
      else return C.stone_mid end
    end
  else
    -- Shaded SE face: stepped 1 value darker
    if isTopRow then
      return (h < 45) and C.stone_light or C.stone_mid
    elseif isBotRow then
      return (h < 45) and C.stone_mortar or C.stone_shade
    else
      if h < 35 then return C.stone_mid
      elseif h < 80 then return C.stone_shade
      else return C.stone_mortar end
    end
  end
end

-- Timber plank shading helper (returns timber color for a plank face)
function L.timberPlank(idx, sunlit)
  local C = L.C
  if sunlit then
    return (idx % 2 == 0) and C.timber_warm or C.ochre_mid
  else
    return (idx % 2 == 0) and C.timber_mid or C.timber_dark
  end
end

-- Export a composite of multiple named layers to one crisp PNG (preserving layer visibility)
function L.exportLayersPNG(spr, layerNames, pngPath)
  local wanted = {}
  for _, name in ipairs(layerNames) do
    wanted[name] = true
  end
  local savedVis = {}
  local foundCount = 0
  for i, lyr in ipairs(spr.layers) do
    savedVis[i] = lyr.isVisible
    if wanted[lyr.name] then
      lyr.isVisible = true
      foundCount = foundCount + 1
    else
      lyr.isVisible = false
    end
  end
  if foundCount == 0 then
    error("Cannot export missing layers")
  end
  app.fs.makeAllDirectories(app.fs.filePath(pngPath))
  spr:saveCopyAs(pngPath)
  for i, lyr in ipairs(spr.layers) do
    lyr.isVisible = savedVis[i]
  end
end

-- Locked tangent-space normal map encoder (+X right, +Y UP, +Z toward viewer)
-- Returns opaque RGBA pixel with valid normalized RGB vector (B >= 128, nz >= 0).
function L.packNormal(nx, ny, nz)
  if nz < 0.05 then nz = 0.05 end
  local len = math.sqrt(nx * nx + ny * ny + nz * nz)
  if len < 1e-6 then
    nx, ny, nz = 0.0, 0.0, 1.0
  else
    nx, ny, nz = nx / len, ny / len, nz / len
  end
  local r = math.max(0, math.min(255, math.floor((nx * 0.5 + 0.5) * 255.0 + 0.5)))
  local g = math.max(0, math.min(255, math.floor((ny * 0.5 + 0.5) * 255.0 + 0.5)))
  local b = math.max(128, math.min(255, math.floor((nz * 0.5 + 0.5) * 255.0 + 0.5)))
  return app.pixelColor.rgba(r, g, b, 255)
end

-- Pre-baked canonical isometric face normals matching the locked convention
L.NORM_GROUND  = L.packNormal(0.0, 0.78, 0.62)
L.NORM_WALL_SW = L.packNormal(-0.62, 0.0, 0.78)
L.NORM_WALL_SE = L.packNormal(0.62, 0.0, 0.78)
L.NORM_CAMERA  = L.packNormal(0.0, 0.14, 0.99)

-- Smooth 2D value noise in [0.0, 1.0] for continuous organic meadow & soil strata
local function fade(t)
  return t * t * (3.0 - 2.0 * t)
end

function L.valueNoise2D(x, y, seed)
  seed = seed or 31
  local xi = math.floor(x)
  local yi = math.floor(y)
  local xf = fade(x - xi)
  local yf = fade(y - yi)
  local h00 = (L.hash(xi,     yi,     seed) % 1000) / 1000.0
  local h10 = (L.hash(xi + 1, yi,     seed) % 1000) / 1000.0
  local h01 = (L.hash(xi,     yi + 1, seed) % 1000) / 1000.0
  local h11 = (L.hash(xi + 1, yi + 1, seed) % 1000) / 1000.0
  local nx0 = h00 + (h10 - h00) * xf
  local nx1 = h01 + (h11 - h01) * xf
  return nx0 + (nx1 - nx0) * yf
end

-- 3-octave fractional Brownian motion in [0.0, 1.0]
function L.fbm2D(x, y, seed)
  seed = seed or 31
  local v1 = L.valueNoise2D(x, y, seed)
  local v2 = L.valueNoise2D(x * 2.03 + 13.7, y * 2.03 + 7.1, seed + 101)
  local v3 = L.valueNoise2D(x * 4.07 + 29.3, y * 4.07 + 19.9, seed + 211)
  return v1 * 0.55 + v2 * 0.30 + v3 * 0.15
end

-- Draw an organic foliage puff with optional paired spherical tangent-space normal map!
-- normImg (optional): receives smooth lobe normals biased slightly upward (+Y UP)
function L.drawFoliagePuffN(img, normImg, cx, cy, rx, ry, ramp, clip, seed, notchAmt, upBias)
  notchAmt = notchAmt or 0.16
  upBias = upBias or 0.24
  local x0 = math.floor(cx - rx - 1)
  local x1 = math.ceil(cx + rx + 1)
  local y0 = math.floor(cy - ry - 1)
  local y1 = math.ceil(cy + ry + 1)
  for y = y0, y1 do
    for x = x0, x1 do
      local dx = (x - cx) / rx
      local dy = (y - cy) / ry
      local gx = math.floor(x / 2)
      local gy = math.floor(y / 2)
      local n = ((L.hash(gx, gy, seed or 23) % 100) / 100.0 - 0.5) * notchAmt
      local d2 = dx * dx + dy * dy + n
      if d2 <= 1.0 then
        local lit = -(dx * 0.56 + dy * 0.80) + n * 0.45
        local col
        if #ramp >= 4 then
          if lit > 0.44 then
            col = ramp[4]
          elseif lit > 0.02 then
            col = ramp[3]
          elseif lit > -0.38 then
            col = ramp[2]
          else
            col = ramp[1]
          end
        else
          if lit > 0.25 then
            col = ramp[3]
          elseif lit > -0.25 then
            col = ramp[2]
          else
            col = ramp[1]
          end
        end
        L.px(img, x, y, col, clip)
        if normImg then
          -- +Y UP: top of lobe has dy < 0 -> ny = -dy > 0!
          local r2 = math.min(0.92, dx * dx + dy * dy)
          local nz = math.sqrt(math.max(0.08, 1.0 - r2))
          local ny = (-dy * 0.88) + upBias
          local nx = dx * 0.88 + n * 0.35
          L.px(normImg, x, y, L.packNormal(nx, ny, nz), clip)
        end
      end
    end
  end
end

-- Synchronize normal map alpha strictly to opaque pixels of albedoImg (+ optional shadowImg),
-- inheriting smooth neighbor normals for 1px outline pixels and flat ground normals for shadows.
function L.syncNormalMap(albedoImg, shadowImg, normImg, x0, y0, x1, y1, fallbackNorm, shadowNorm)
  fallbackNorm = fallbackNorm or L.NORM_CAMERA
  shadowNorm = shadowNorm or L.NORM_GROUND
  local fillQueue = {}
  for y = y0, y1 do
    for x = x0, x1 do
      local aOp = L.isOpaque(L.getPx(albedoImg, x, y))
      local sOp = shadowImg and L.isOpaque(L.getPx(shadowImg, x, y)) or false
      if not aOp and not sOp then
        L.px(normImg, x, y, L.TRANSPARENT)
      elseif sOp and not aOp then
        if not L.isOpaque(L.getPx(normImg, x, y)) then
          L.px(normImg, x, y, shadowNorm)
        end
      elseif aOp and not L.isOpaque(L.getPx(normImg, x, y)) then
        -- Collect outline/detail pixels lacking a normal so they inherit from already-authored interior pixels
        local sx, sy, sz, cnt = 0.0, 0.0, 0.0, 0
        for oy = -1, 1 do
          for ox = -1, 1 do
            if not (ox == 0 and oy == 0) then
              local np = L.getPx(normImg, x + ox, y + oy)
              if L.isOpaque(np) then
                sx = sx + (app.pixelColor.rgbaR(np) / 255.0) * 2.0 - 1.0
                sy = sy + (app.pixelColor.rgbaG(np) / 255.0) * 2.0 - 1.0
                sz = sz + (app.pixelColor.rgbaB(np) / 255.0) * 2.0 - 1.0
                cnt = cnt + 1
              end
            end
          end
        end
        if cnt > 0 then
          table.insert(fillQueue, { x, y, L.packNormal(sx / cnt, sy / cnt, math.max(0.15, sz / cnt)) })
        else
          table.insert(fillQueue, { x, y, fallbackNorm })
        end
      end
    end
  end
  for _, item in ipairs(fillQueue) do
    L.px(normImg, item[1], item[2], item[3])
  end
end

return L
