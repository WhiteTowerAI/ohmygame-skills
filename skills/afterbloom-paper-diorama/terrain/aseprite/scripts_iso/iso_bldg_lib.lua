-- Self-contained native Aseprite Lua 2:1 isometric architecture toolkit
-- for Afterbloom Stage 0 Pass 2: Rivervale Luxury Material Craft + 3D Normal Maps.
--
-- Albedo & _emit outputs: STRICTLY locked to aseprite/palettes/afterbloom_iso_paper.gpl (96 colors).
-- Zero off-palette RGBs, zero partial alpha (only 0 or 255), zero #000000 or #FFFFFF.
-- Normal maps (*_n.png): Tangent-space RGB (+X right, +Y UP, +Z toward viewer, B >= 128),
-- with strict binary alpha (0 or 255) matching opaque albedo pixels 1:1.

local L = {}

L.TRANSPARENT = app.pixelColor.rgba(0, 0, 0, 0)
L.N = nil -- Active tangent-space normal Image for the current sprite/frame

-- Deterministic integer hash in [0, 9999]
function L.hash(x, y, seed)
  seed = seed or 17
  local n = (math.floor(x) * 374761393 + math.floor(y) * 668265263 + seed * 1442695041) % 2147483647
  n = ((n * 1103515245) + 12345) % 2147483647
  return math.abs(n) % 10000
end

-- Resolve project root relative to this script (<root>/aseprite/scripts_iso/iso_bldg_lib.lua)
function L.projectRoot()
  local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
  return app.fs.normalizePath(app.fs.joinPath(scriptDir, "..", ".."))
end

-- ============================================================================
-- Tangent-Space Normal Map Encoding (+X right, +Y UP, +Z toward viewer)
-- ============================================================================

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

-- Locked canonical 3D architectural face normal vectors
L.VEC_ROOF_SW = { -0.48,  0.62, 0.62 }
L.VEC_ROOF_SE = {  0.48,  0.62, 0.62 }
L.VEC_WALL_SW = { -0.66,  0.05, 0.75 }
L.VEC_WALL_SE = {  0.66,  0.05, 0.75 }
L.VEC_TOP     = {  0.00,  0.78, 0.62 }

L.NORM_ROOF_SW = L.packNormal(-0.48,  0.62, 0.62)
L.NORM_ROOF_SE = L.packNormal( 0.48,  0.62, 0.62)
L.NORM_WALL_SW = L.packNormal(-0.66,  0.05, 0.75)
L.NORM_WALL_SE = L.packNormal( 0.66,  0.05, 0.75)
L.NORM_TOP     = L.packNormal( 0.00,  0.78, 0.62)
L.NORM_OUTLINE_FALLBACK = app.pixelColor.rgba(128, 140, 245, 255)

function L.setNormalImg(img)
  L.N = img
end

function L.npx(x, y, nx, ny, nz)
  if not L.N then return end
  x = math.floor(x)
  y = math.floor(y)
  if x < 0 or x >= L.N.width or y < 0 or y >= L.N.height then return end
  L.N:drawPixel(x, y, L.packNormal(nx, ny, nz))
end

function L.npxCol(x, y, col)
  if not L.N or col == nil then return end
  x = math.floor(x)
  y = math.floor(y)
  if x < 0 or x >= L.N.width or y < 0 or y >= L.N.height then return end
  L.N:drawPixel(x, y, col)
end

function L.npxPerturb(x, y, baseVec, dx, dy, dz)
  if not L.N then return end
  L.npx(x, y,
    baseVec[1] + (dx or 0.0),
    baseVec[2] + (dy or 0.0),
    baseVec[3] + (dz or 0.0))
end

-- ============================================================================
-- Master 96-Color Palette Loader (afterbloom_iso_paper.gpl)
-- Synced 1:1 with iso_lib.lua (all 96 canonical keys + all 68 legacy aliases intact)
-- ============================================================================

function L.loadPalette(gplPath)
  local byHex = {}
  local order = {}
  local f = io.open(gplPath, "r")
  if not f then
    error("Cannot open palette file: " .. tostring(gplPath))
  end
  local idx = 0
  for line in f:lines() do
    local trimmed = line:match("^%s*(.-)%s*$")
    if trimmed ~= "" and not trimmed:match("^#")
      and not trimmed:match("^GIMP")
      and not trimmed:match("^Name:")
      and not trimmed:match("^Columns:") then
      local r, g, b, label = trimmed:match("^(%d+)%s+(%d+)%s+(%d+)%s*(.*)$")
      if r and g and b then
        idx = idx + 1
        r, g, b = tonumber(r), tonumber(g), tonumber(b)
        local hex = string.format("#%02X%02X%02X", r, g, b)
        local pxVal = app.pixelColor.rgba(r, g, b, 255)
        byHex[hex] = pxVal
        table.insert(order, { idx = idx, r = r, g = g, b = b, hex = hex, label = label, px = pxVal })
      end
    end
  end
  f:close()
  if idx ~= 96 then
    error("Palette count mismatch in iso_bldg_lib: got " .. tostring(idx) .. ", expected 96")
  end

  local function req(hex)
    local col = byHex[hex]
    if not col then
      error("Expected palette color missing from GPL: " .. hex)
    end
    return col
  end

  local C = {
    -- Inks & Archival Paper (1..6)
    ink_deep       = req("#2C1D17"),
    ink            = req("#3B2820"),
    ink_soft       = req("#5E483C"),
    ink_sepia      = req("#5E483C"),
    paper_edge     = req("#F4EDD9"),
    paper_cream    = req("#FBF7EA"),
    paper_ivory    = req("#FCF9EF"),
    -- Meadow Grass & Crops (7..13)
    grass_ao       = req("#5A7A36"),
    grass_shade    = req("#789944"),
    grass_mid      = req("#95B356"),
    grass_sun      = req("#B4C86A"),
    grass_tip      = req("#CAD880"),
    crop_deep      = req("#6F9942"),
    crop_bright    = req("#9BC25E"),
    -- Soil Strata & Farm Earth (14..18)
    soil_deep      = req("#382317"),
    soil_dark      = req("#4A2F1F"),
    soil_mid       = req("#62402A"),
    soil_warm      = req("#7D563B"),
    soil_hi        = req("#986E4E"),
    -- Limestone, Bridge & Cobblestone (19..24)
    stone_mortar   = req("#8A7E6B"),
    stone_shade    = req("#9E937B"),
    stone_mid      = req("#C2B79E"),
    stone_light    = req("#D6CCB6"),
    stone_sun      = req("#EAE3D0"),
    stone_crown    = req("#EFE9D8"),
    -- River Water, Foam & Koi (25..31)
    water_deep     = req("#367B98"),
    water_mid      = req("#4799B5"),
    water_sun      = req("#5CB6CF"),
    water_bright   = req("#78CCE0"),
    water_foam     = req("#EDF9FA"),
    koi_coral      = req("#EB8A64"),
    koi_peach      = req("#F2B496"),
    -- Timber, Windmill & Plaster (32..39)
    timber_dark    = req("#603F26"),
    timber_mid     = req("#784F28"),
    timber_warm    = req("#9E6E35"),
    ochre_mid      = req("#C6934B"),
    ochre_light    = req("#E0B46C"),
    plaster_shd    = req("#BFB092"),
    plaster_shade  = req("#BFB092"),
    plaster_mid    = req("#DFD2B6"),
    plaster_sun    = req("#F3EAD6"),
    -- Terracotta Roofs & Bakery Brick (40..45)
    terra_deep     = req("#8C3A28"),
    terra_shd      = req("#A34730"),
    terra_shade    = req("#A34730"),
    terra_mid      = req("#C85F40"),
    terra_sun      = req("#DF7B57"),
    awning_red     = req("#D85F44"),
    brick_warm     = req("#A95439"),
    -- Chapel Slate, Conifers, Sakura & Glass (46..57)
    slate_dark     = req("#6E5A4B"),
    slate_mid      = req("#8B7562"),
    slate_light    = req("#AA9480"),
    pine_deep      = req("#27442B"),
    pine_shade     = req("#385E38"),
    pine_mid       = req("#4F7E48"),
    pine_sun       = req("#6E9C5C"),
    sakura_deep    = req("#C46A89"),
    sakura_mid     = req("#E68DA9"),
    sakura_light   = req("#F7B9CC"),
    sakura_hi      = req("#FCE0E8"),
    glass          = req("#627D8C"),
    window_glass   = req("#627D8C"),
    -- Villagers, Mayor Accent & Emissive Gold (58..68)
    skin_warm      = req("#EEC6A4"),
    skin_shade     = req("#D4A27E"),
    tunic_cobalt   = req("#567AA6"),
    tunic_navy     = req("#3E5A80"),
    mayor_red      = req("#C63F35"),
    mayor_crimson  = req("#C63F35"),
    amber          = req("#E58A3C"),
    emit_orange    = req("#F09A36"),
    emit_gold      = req("#FFD066"),
    emit_core      = req("#FFF2B2"),
    night_indigo   = req("#1E2538"),
    night_deep     = req("#171D2E"),
    -- Deep Jungle (69..75)
    jungle_deep    = req("#1B3B2E"),
    jungle_shade   = req("#28543E"),
    jungle_mid     = req("#3C7A54"),
    jungle_sun     = req("#5EA36C"),
    jungle_hi      = req("#8CC47A"),
    jungle_moss    = req("#4B6E4A"),
    jungle_blossom = req("#D984A0"),
    -- Stone Canyon (76..81)
    canyon_deep    = req("#6E3E2E"),
    canyon_shade   = req("#94543B"),
    canyon_mid     = req("#BA7250"),
    canyon_sun     = req("#D6956E"),
    canyon_hi      = req("#E6B894"),
    canyon_dust    = req("#C9A482"),
    -- Wall Minerals: Coal, Copper, Crystal (82..89)
    coal_deep      = req("#25262E"),
    coal_mid       = req("#464A57"),
    copper_patina  = req("#4E9B87"),
    copper_mid     = req("#C4733B"),
    copper_hi      = req("#E6A364"),
    crystal_deep   = req("#4A8EB8"),
    crystal_mid    = req("#7BC8E6"),
    crystal_hi     = req("#D4F3FC"),
    -- River Delta & Modern Steel/Glass/Wi-Fi (90..96)
    delta_sand     = req("#DFCCA4"),
    delta_shade    = req("#B8A47E"),
    steel_dark     = req("#56616E"),
    steel_mid      = req("#82909E"),
    steel_light    = req("#B8C4CF"),
    glass_tint     = req("#7AA7BF"),
    wifi_violet    = req("#8D7AC4"),
  }

  -- Also expose hex keys (#RRGGBB and #rrggbb) matching iso_lib.lua
  for hex, pxVal in pairs(byHex) do
    C[hex] = pxVal
    C[hex:lower()] = pxVal
  end

  L.C = C
  L.ORDER = order
  L.GPL_PATH = gplPath
  return C
end

function L.init()
  local root = L.projectRoot()
  local gpl = app.fs.joinPath(root, "aseprite", "palettes", "afterbloom_iso_paper.gpl")
  L.loadPalette(gpl)
  return root, L.C
end

-- ============================================================================
-- Low-level Pixel, Sprite & Normal-Map Sync Helpers
-- ============================================================================

function L.px(img, x, y, col)
  if col == nil then return end
  x = math.floor(x)
  y = math.floor(y)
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

function L.clear(img)
  img:clear(L.TRANSPARENT)
end

function L.rect(img, x, y, w, h, col)
  for py = y, y + h - 1 do
    for px = x, x + w - 1 do
      L.px(img, px, py, col)
    end
  end
end

function L.vline(img, x, y0, y1, col)
  if y0 > y1 then y0, y1 = y1, y0 end
  for y = y0, y1 do
    L.px(img, x, y, col)
  end
end

function L.hline(img, x0, x1, y, col)
  if x0 > x1 then x0, x1 = x1, x0 end
  for x = x0, x1 do
    L.px(img, x, y, col)
  end
end

function L.line(img, x0, y0, x1, y1, col, normCol)
  x0, y0, x1, y1 = math.floor(x0), math.floor(y0), math.floor(x1), math.floor(y1)
  local dx = math.abs(x1 - x0)
  local sx = x0 < x1 and 1 or -1
  local dy = -math.abs(y1 - y0)
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    L.px(img, x0, y0, col)
    if normCol then L.npxCol(x0, y0, normCol) end
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

-- Exact 2:1 isometric coordinate projection:
--   ox, oy = North-top origin of the base plane (for a 2x2 footprint anchored at bottom tip (ax, ay),
--            set ox = ax, oy = ay - 32 so (u=32, v=32, z=0) lands on (ax, ay)).
--   +u moves SE (down-right 2:1), +v moves SW (down-left 2:1), +z moves straight up.
function L.proj(ox, oy, u, v, z)
  local sx = ox + (u - v)
  local sy = oy + math.floor((u + v) / 2) - (z or 0)
  return sx, sy
end

-- Create a building sprite with aligned "day" (visible), "emit" (hidden), and "normal" (hidden) layers.
-- Automatically binds L.N = normImg so all painters emit paired 3D tangent-space normals.
function L.newBuildingSprite(w, h)
  local spr = Sprite(w, h, ColorMode.RGB)
  if L.GPL_PATH then
    spr:loadPalette(L.GPL_PATH)
  end
  spr.layers[1].name = "day"
  local emitLayer = spr:newLayer()
  emitLayer.name = "emit"
  emitLayer.isVisible = false
  local normLayer = spr:newLayer()
  normLayer.name = "normal"
  normLayer.isVisible = false

  local dayCel = spr.layers[1]:cel(1)
  if not dayCel then dayCel = spr:newCel(spr.layers[1], 1) end
  local emitCel = emitLayer:cel(1)
  if not emitCel then emitCel = spr:newCel(emitLayer, 1) end
  local normCel = normLayer:cel(1)
  if not normCel then normCel = spr:newCel(normLayer, 1) end

  dayCel.image:clear(L.TRANSPARENT)
  emitCel.image:clear(L.TRANSPARENT)
  normCel.image:clear(L.TRANSPARENT)

  L.N = normCel.image
  return spr, dayCel.image, emitCel.image, normCel.image
end

-- Export a palette-locked Image (albedo or _emit) cleanly as an RGBA PNG
function L.exportImagePng(img, outPath)
  local tmp = Sprite(img.width, img.height, ColorMode.RGB)
  if L.GPL_PATH then
    tmp:loadPalette(L.GPL_PATH)
  end
  local cel = tmp.layers[1]:cel(1)
  if not cel then cel = tmp:newCel(tmp.layers[1], 1) end
  cel.image:clear(L.TRANSPARENT)
  cel.image:drawImage(img, Point(0, 0))
  tmp:saveCopyAs(outPath)
  tmp:close()
end

-- Export a raw RGB tangent-space normal map Image as a crisp RGBA PNG (no palette quantization)
function L.exportNormalPng(normImg, outPath)
  local tmp = Sprite(normImg.width, normImg.height, ColorMode.RGB)
  local cel = tmp.layers[1]:cel(1)
  if not cel then cel = tmp:newCel(tmp.layers[1], 1) end
  cel.image:clear(L.TRANSPARENT)
  cel.image:drawImage(normImg, Point(0, 0))
  tmp:saveCopyAs(outPath)
  tmp:close()
end

-- Guarantee 100% 1:1 binary alpha parity between dayImg and normImg.
-- Any opaque dayImg pixel lacking a normal (such as outer #3B2820 outline pixels)
-- inherits the smooth averaged normal of its nearest interior neighbors (4-conn, then 8-conn),
-- falling back to neutral camera-facing (128, 140, 245) if isolated.
function L.finalizeNormalMap(dayImg, normImg)
  if not normImg then return end
  local w, h = dayImg.width, dayImg.height

  -- Pass 1: clear transparent pixels & queue missing opaque pixels
  local fillQueue = {}
  local dirs4 = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
  local dirs8 = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }

  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if not L.isOpaque(L.getPx(dayImg, x, y)) then
        L.px(normImg, x, y, L.TRANSPARENT)
      elseif not L.isOpaque(L.getPx(normImg, x, y)) then
        local sx, sy, sz, cnt = 0.0, 0.0, 0.0, 0
        for _, d in ipairs(dirs4) do
          local np = L.getPx(normImg, x + d[1], y + d[2])
          if L.isOpaque(np) then
            sx = sx + (app.pixelColor.rgbaR(np) / 255.0) * 2.0 - 1.0
            sy = sy + (app.pixelColor.rgbaG(np) / 255.0) * 2.0 - 1.0
            sz = sz + (app.pixelColor.rgbaB(np) / 255.0) * 2.0 - 1.0
            cnt = cnt + 1
          end
        end
        if cnt == 0 then
          for _, d in ipairs(dirs8) do
            local np = L.getPx(normImg, x + d[1], y + d[2])
            if L.isOpaque(np) then
              sx = sx + (app.pixelColor.rgbaR(np) / 255.0) * 2.0 - 1.0
              sy = sy + (app.pixelColor.rgbaG(np) / 255.0) * 2.0 - 1.0
              sz = sz + (app.pixelColor.rgbaB(np) / 255.0) * 2.0 - 1.0
              cnt = cnt + 1
            end
          end
        end
        if cnt > 0 then
          table.insert(fillQueue, { x, y, L.packNormal(sx / cnt, sy / cnt, math.max(0.15, sz / cnt)) })
        else
          table.insert(fillQueue, { x, y, L.NORM_OUTLINE_FALLBACK })
        end
      end
    end
  end

  -- Pass 2: apply inherited normals cleanly
  for _, item in ipairs(fillQueue) do
    L.px(normImg, item[1], item[2], item[3])
  end
end

-- Save .aseprite master + export <name>.png, <name>_emit.png, AND <name>_n.png
function L.saveBuildingTriple(spr, dayImg, emitImg, normImg, name, isoDir, outDir)
  L.finalizeNormalMap(dayImg, normImg)
  local asePath  = app.fs.joinPath(isoDir, name .. ".aseprite")
  local dayPath  = app.fs.joinPath(outDir, name .. ".png")
  local emitPath = app.fs.joinPath(outDir, name .. "_emit.png")
  local normPath = app.fs.joinPath(outDir, name .. "_n.png")
  spr:saveAs(asePath)
  L.exportImagePng(dayImg, dayPath)
  L.exportImagePng(emitImg, emitPath)
  if normImg then
    L.exportNormalPng(normImg, normPath)
  end
  L.N = nil
  spr:close()
end

-- Backward-compatible alias that automatically exports active L.N as <name>_n.png
function L.saveBuildingPair(spr, dayImg, emitImg, name, isoDir, outDir)
  L.saveBuildingTriple(spr, dayImg, emitImg, L.N, name, isoDir, outDir)
end

-- Add crisp 1px 4-connected exterior outline around opaque silhouette pixels
function L.addOuterOutline(img, outlineCol)
  outlineCol = outlineCol or L.C.ink
  local w, h = img.width, img.height
  local pts = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if not L.isOpaque(L.getPx(img, x, y)) then
        if (x > 0 and L.isOpaque(L.getPx(img, x - 1, y)))
          or (x < w - 1 and L.isOpaque(L.getPx(img, x + 1, y)))
          or (y > 0 and L.isOpaque(L.getPx(img, x, y - 1)))
          or (y < h - 1 and L.isOpaque(L.getPx(img, x, y + 1))) then
          table.insert(pts, { x, y })
        end
      end
    end
  end
  for _, p in ipairs(pts) do
    L.px(img, p[1], p[2], outlineCol)
  end
end

-- Draw subtle ground contact shadow rim right beneath the base footprint (1px opaque contact AO)
function L.drawGroundSkirtSW(img, ox, oy, u0, u1, v, col)
  for u = u0, u1 do
    local sx, sy = L.proj(ox, oy, u, v, 0)
    L.px(img, sx, sy + 1, col)
    L.npxCol(sx, sy + 1, L.NORM_TOP)
  end
end

function L.drawGroundSkirtSE(img, ox, oy, u, v0, v1, col)
  for v = v0, v1 do
    local sx, sy = L.proj(ox, oy, u, v, 0)
    L.px(img, sx, sy + 1, col)
    L.npxCol(sx, sy + 1, L.NORM_TOP)
  end
end

-- ============================================================================
-- Isometric Wall & Gable Painters (Exact 2:1 Stair Lines + Micro-Bevel Normals)
-- ============================================================================

-- Paint a rectangular SW-facing wall (v fixed, u in [u0..u1], z in [z0..z1])
-- shader(uRel, zRel, u, z, sx, sy) -> col [, dnx, dny, dnz]
function L.paintWallSW(img, ox, oy, u0, u1, v, z0, z1, shader)
  for u = u0, u1 do
    local sx, sy0 = L.proj(ox, oy, u, v, 0)
    for z = z0, z1 do
      local sy = sy0 - z
      local col, dnx, dny, dnz = shader(u - u0, z - z0, u, z, sx, sy)
      if col then
        L.px(img, sx, sy, col)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, dnx, dny, dnz)
      end
    end
  end
end

-- Paint a rectangular SE-facing wall (u fixed, v in [v0..v1], z in [z0..z1])
function L.paintWallSE(img, ox, oy, u, v0, v1, z0, z1, shader)
  for v = v0, v1 do
    local sx, sy0 = L.proj(ox, oy, u, v, 0)
    for z = z0, z1 do
      local sy = sy0 - z
      local col, dnx, dny, dnz = shader(v - v0, z - z0, v, z, sx, sy)
      if col then
        L.px(img, sx, sy, col)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, dnx, dny, dnz)
      end
    end
  end
end

-- Paint a triangular gable on the SW wall (v fixed, u in [u0..u1], eave at zEave)
function L.paintGableSW(img, ox, oy, u0, u1, v, zEave, slope, shader)
  slope = slope or 1.5
  local uMid = (u0 + u1) / 2.0
  local halfSpan = (u1 - u0) / 2.0
  for u = u0, u1 do
    local dist = math.abs(u - uMid)
    local zTop = zEave + math.floor((halfSpan - dist) * slope + 0.001)
    local sx, sy0 = L.proj(ox, oy, u, v, 0)
    for z = zEave, zTop do
      local sy = sy0 - z
      local col, dnx, dny, dnz = shader(u - u0, z - zEave, zTop - zEave, u, z, sx, sy)
      if col then
        L.px(img, sx, sy, col)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, dnx, dny, dnz)
      end
    end
  end
end

-- Paint a triangular gable on the SE wall (u fixed, v in [v0..v1], eave at zEave)
function L.paintGableSE(img, ox, oy, u, v0, v1, zEave, slope, shader)
  slope = slope or 1.5
  local vMid = (v0 + v1) / 2.0
  local halfSpan = (v1 - v0) / 2.0
  for v = v0, v1 do
    local dist = math.abs(v - vMid)
    local zTop = zEave + math.floor((halfSpan - dist) * slope + 0.001)
    local sx, sy0 = L.proj(ox, oy, u, v, 0)
    for z = zEave, zTop do
      local sy = sy0 - z
      local col, dnx, dny, dnz = shader(v - v0, z - zEave, zTop - zEave, v, z, sx, sy)
      if col then
        L.px(img, sx, sy, col)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, dnx, dny, dnz)
      end
    end
  end
end

-- ============================================================================
-- Rivervale-Grade Architectural Surface Shaders (Color + Micro-Normal Bevels)
-- ============================================================================

-- Enriched aged cream plaster with deepened 2px cool eave under-shadow
function L.plasterColor(pos, zRel, wallH, isLit, seed)
  local C = L.C
  -- Deepened 2px cast eave shadow directly beneath overhanging roof
  if zRel >= wallH - 1 then
    return (isLit and C.plaster_shd or C.stone_shade), 0.0, -0.10, 0.0
  elseif zRel == wallH - 2 then
    return (isLit and C.plaster_mid or C.plaster_shd), 0.0, -0.04, 0.0
  end

  local base = isLit and C.plaster_sun or C.plaster_mid
  local alt  = isLit and C.plaster_mid or C.plaster_shd
  -- Subtle rising damp/ground contact warmth just above stone plinth
  if zRel <= 1 then
    return alt, 0.0, 0.04, 0.0
  end

  -- Soft clustered aged plaster warmth patches (2x2 / 3x3 organic mottling, zero 1px static)
  local bx = math.floor(pos / 3)
  local bz = math.floor(zRel / 3)
  local h = L.hash(bx, bz, seed or 31) % 12
  if isLit and h == 1 and zRel >= math.floor(wallH * 0.45) then
    return C.paper_edge, -0.03, 0.05, 0.03
  elseif h == 0 or h == 5 then
    return alt, 0.03, -0.04, -0.02
  end
  return base, 0.0, 0.0, 0.0
end

-- Hand-laid foundation stone plinth with top chamfer ledge & organic base moss specks
function L.plinthColor(pos, zRel, plinthH, isLit, seed)
  local C = L.C
  if zRel == plinthH - 1 then
    -- Sunlit chamfered stone water-table ledge
    local hTop = L.hash(math.floor(pos / 4), 1, seed or 43) % 4
    local col
    if isLit then
      col = (hTop == 0) and C.paper_edge or C.stone_crown
    else
      col = (hTop == 0) and C.stone_crown or C.stone_sun
    end
    return col, 0.0, 0.40, -0.06
  end

  local row = math.floor(zRel / 2)
  local offset = (row % 2) * 3
  local blk = math.floor((pos + offset) / 6)
  local inBlock = (pos + offset) % 6
  local hv = L.hash(blk, row, seed or 43) % 8

  -- Organic foundation moss tucked into 2-3 mortar crevices near ground contact
  if zRel <= 1 and (inBlock == 0 or inBlock == 1) and hv == 7 then
    local mCol
    if zRel == 1 then
      mCol = isLit and C.grass_shade or C.grass_ao
    else
      mCol = isLit and C.grass_ao or C.pine_mid
    end
    return mCol, 0.0, 0.14, 0.12
  end

  if inBlock == 0 or zRel == 0 then
    return (isLit and C.stone_mid or C.stone_mortar), 0.0, -0.18, -0.04
  end

  local dny = ((zRel % 2) == 1) and 0.14 or -0.05
  local dnx = (inBlock == 1) and -0.10 or ((inBlock == 5) and 0.10 or 0.0)
  if isLit then
    if hv <= 1 then return C.stone_crown, dnx, dny, 0.04 end
    if hv <= 4 then return C.stone_sun,   dnx, dny, 0.02 end
    if hv <= 6 then return C.stone_light, dnx, dny, 0.00 end
    return C.stone_mid, dnx, dny, -0.02
  else
    if hv <= 1 then return C.stone_light, dnx, dny, 0.02 end
    if hv <= 4 then return C.stone_mid,   dnx, dny, 0.00 end
    return C.stone_shade, dnx, dny, -0.03
  end
end

-- Varied pale dressed limestone ashlar blocks with chamfered corner quoins (Chapel)
function L.ashlarColor(pos, zRel, span, isLit, seed)
  local C = L.C
  local row = math.floor(zRel / 3)
  local zIn = zRel % 3

  -- Dressed staggered corner quoins
  local nearEdge = (pos <= 2) or (pos >= span - 2)
  if nearEdge then
    local qLen = (row % 2 == 0) and 3 or 2
    if (pos < qLen) or (pos > span - qLen) then
      if zIn == 0 then
        return (isLit and C.stone_mid or C.stone_mortar), 0.0, -0.18, -0.02
      elseif zIn == 2 then
        return (isLit and C.stone_crown or C.stone_sun), 0.0, 0.18, 0.04
      end
      return (isLit and C.stone_sun or C.stone_light), 0.0, 0.02, 0.03
    end
  end

  -- Varied hand-laid limestone ashlar courses
  local off = (row % 2) * 3 + ((row % 3 == 0) and 1 or 0)
  local xIn = (pos + off) % 6
  local blk = math.floor((pos + off) / 6)
  local hv = L.hash(blk, row, seed or 59) % 8

  if zIn == 0 and (hv <= 4) then
    return (isLit and C.stone_mid or C.stone_shade), 0.0, -0.16, -0.03
  end
  if xIn == 0 and (hv <= 3) then
    return (isLit and C.stone_mid or C.stone_mortar), (isLit and -0.12 or 0.12), -0.04, -0.02
  end

  local dny = (zIn == 2) and 0.12 or 0.0
  local dnx = (xIn == 1) and -0.08 or ((xIn == 5) and 0.08 or 0.0)
  if isLit then
    if hv <= 1 then return C.stone_crown, dnx, dny, 0.04 end
    if hv <= 4 then return C.stone_sun,   dnx, dny, 0.02 end
    if hv <= 6 then return C.stone_light, dnx, dny, 0.00 end
    return C.stone_mid, dnx, dny, -0.02
  else
    if hv <= 1 then return C.stone_sun,   dnx, dny, 0.02 end
    if hv <= 4 then return C.stone_light, dnx, dny, 0.00 end
    if hv <= 6 then return C.stone_mid,   dnx, dny, -0.02 end
    return C.stone_shade, dnx, dny, -0.03
  end
end

-- Artisanal warm red-brick masonry with varied kiln tones, subtle mortar & eave shadow
function L.brickColor(pos, zRel, wallH, isLit, seed)
  local C = L.C
  -- Deep 2px eave cast shadow at top of brick wall
  if zRel >= wallH - 1 then
    return (isLit and C.terra_deep or C.timber_dark), 0.0, -0.14, 0.0
  elseif zRel == wallH - 2 then
    return (isLit and C.terra_shd or C.terra_deep), 0.0, -0.06, 0.0
  end

  local row = math.floor(zRel / 2)
  local zIn = zRel % 2
  local off = (row % 2) * 2
  local xIn = (pos + off) % 4
  local blk = math.floor((pos + off) / 4)
  local hv = L.hash(blk, row, seed or 73) % 12

  -- Subtle lower-wall damp moss specks right near the foundation plinth
  if zRel <= 1 and hv == 11 and xIn <= 1 then
    return (isLit and C.grass_ao or C.pine_mid), 0.0, 0.12, 0.10
  end

  -- Implied artisanal mortar joints (recessed micro-normal)
  if zIn == 0 and (hv == 0 or hv == 4 or hv == 8) then
    return (isLit and C.terra_shd or C.terra_deep), 0.0, -0.18, -0.03
  end
  if xIn == 0 and (hv == 1 or hv == 2 or hv == 6) then
    return (isLit and C.terra_shd or C.terra_deep), (isLit and -0.10 or 0.10), -0.04, -0.02
  end

  local dny = (zIn == 1) and 0.14 or -0.04
  local dnx = (xIn == 1) and -0.08 or ((xIn == 3) and 0.08 or 0.0)
  if isLit then
    if hv == 10 then return C.ochre_mid,  dnx, dny, 0.04 end -- warm honey-fired accent brick!
    if hv <= 2  then return C.terra_sun,  dnx, dny, 0.03 end
    if hv <= 7  then return C.terra_mid,  dnx, dny, 0.01 end
    return C.brick_warm, dnx, dny, -0.01
  else
    if hv == 10 then return C.timber_warm, dnx, dny, 0.02 end
    if hv <= 2  then return C.terra_mid,   dnx, dny, 0.01 end
    if hv <= 7  then return C.brick_warm,  dnx, dny, 0.00 end
    return C.terra_shd, dnx, dny, -0.02
  end
end

-- ============================================================================
-- Half-Timber Beams, Windows, Flower Boxes, Doors & Clock Face
-- ============================================================================

-- Draw a 1px vertical timber post on a wall plane (u, v fixed, z0..z1)
function L.drawPost(img, ox, oy, u, v, z0, z1, isLit)
  local C = L.C
  local sx, sy0 = L.proj(ox, oy, u, v, 0)
  local baseVec = isLit and L.VEC_WALL_SW or L.VEC_WALL_SE
  for z = z0, z1 do
    local col = isLit and ((z % 5 == 0) and C.timber_warm or C.timber_mid) or C.timber_dark
    L.px(img, sx, sy0 - z, col)
    L.npxPerturb(sx, sy0 - z, baseVec, 0.0, 0.0, 0.12)
  end
end

-- Draw a 2px-wide vertical timber post along SW wall (u, u+1) with beveled normals
function L.drawPostSW(img, ox, oy, u, v, z0, z1, isLit)
  local C = L.C
  local c1Base = isLit and C.timber_warm or C.timber_mid
  local c1Alt  = isLit and C.timber_mid or C.timber_dark
  local c2 = isLit and C.timber_dark or C.ink
  for z = z0, z1 do
    local sx1, sy1 = L.proj(ox, oy, u, v, z)
    local sx2, sy2 = L.proj(ox, oy, u + 1, v, z)
    local grain = (L.hash(u, math.floor(z / 3), 211) % 4 == 0)
    L.px(img, sx1, sy1, grain and c1Alt or c1Base)
    L.px(img, sx2, sy2, c2)
    L.npxPerturb(sx1, sy1, L.VEC_WALL_SW, -0.16, 0.02, 0.10)
    L.npxPerturb(sx2, sy2, L.VEC_WALL_SW,  0.16, -0.02, 0.08)
  end
end

-- Draw a 2px-wide vertical timber post along SE wall (v, v+1) with beveled normals
function L.drawPostSE(img, ox, oy, u, v, z0, z1, isLit)
  local C = L.C
  local c1Base = isLit and C.timber_mid or C.timber_dark
  local c2 = C.ink
  for z = z0, z1 do
    local sx1, sy1 = L.proj(ox, oy, u, v, z)
    local sx2, sy2 = L.proj(ox, oy, u, v + 1, z)
    local grain = (L.hash(v, math.floor(z / 3), 223) % 5 == 0)
    L.px(img, sx1, sy1, (grain and not isLit) and C.timber_mid or c1Base)
    L.px(img, sx2, sy2, c2)
    L.npxPerturb(sx1, sy1, L.VEC_WALL_SE, -0.14, 0.02, 0.08)
    L.npxPerturb(sx2, sy2, L.VEC_WALL_SE,  0.16, -0.02, 0.10)
  end
end

-- Draw a horizontal timber beam along SW wall (u0..u1 at height z, thickness 2px + top/bot bevel)
function L.drawBeamSW(img, ox, oy, u0, u1, v, z, isLit)
  local C = L.C
  local cTop = isLit and C.timber_warm or C.timber_mid
  local cTopHi = isLit and C.ochre_mid or C.timber_warm
  local cBot = isLit and C.timber_dark or C.ink
  for u = u0, u1 do
    local sx, sy = L.proj(ox, oy, u, v, z)
    local hi = (L.hash(math.floor(u / 3), z, 227) % 4 == 0)
    L.px(img, sx, sy - 1, hi and cTopHi or cTop)
    L.px(img, sx, sy, cBot)
    L.npxPerturb(sx, sy - 1, L.VEC_WALL_SW, 0.0,  0.30, 0.08)
    L.npxPerturb(sx, sy,     L.VEC_WALL_SW, 0.0, -0.26, 0.06)
  end
end

-- Draw a horizontal timber beam along SE wall (v0..v1 at height z, thickness 2px + top/bot bevel)
function L.drawBeamSE(img, ox, oy, u, v0, v1, z, isLit)
  local C = L.C
  local cTop = isLit and C.timber_mid or C.timber_dark
  local cTopAlt = isLit and C.timber_warm or C.timber_mid
  local cBot = C.ink
  for v = v0, v1 do
    local sx, sy = L.proj(ox, oy, u, v, z)
    local hi = (L.hash(math.floor(v / 3), z, 229) % 5 == 0)
    L.px(img, sx, sy - 1, hi and cTopAlt or cTop)
    L.px(img, sx, sy, cBot)
    L.npxPerturb(sx, sy - 1, L.VEC_WALL_SE, 0.0,  0.28, 0.06)
    L.npxPerturb(sx, sy,     L.VEC_WALL_SE, 0.0, -0.26, 0.04)
  end
end

-- Draw crisp diagonal timber cross-brace on SW wall from (u0, z0) to (u1, z1)
function L.drawBraceSW(img, ox, oy, u0, z0, u1, z1, v, col)
  col = col or L.C.timber_dark
  local steps = math.max(math.abs(u1 - u0), math.abs(z1 - z0))
  if steps == 0 then return end
  for i = 0, steps do
    local t = i / steps
    local u = math.floor(u0 + (u1 - u0) * t + 0.5)
    local z = math.floor(z0 + (z1 - z0) * t + 0.5)
    local sx, sy = L.proj(ox, oy, u, v, z)
    L.px(img, sx, sy, col)
    L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.14, 0.10)
  end
end

-- Draw crisp diagonal timber cross-brace on SE wall from (v0, z0) to (v1, z1)
function L.drawBraceSE(img, ox, oy, v0, z0, v1, z1, u, col)
  col = col or L.C.timber_dark
  local steps = math.max(math.abs(v1 - v0), math.abs(z1 - z0))
  if steps == 0 then return end
  for i = 0, steps do
    local t = i / steps
    local v = math.floor(v0 + (v1 - v0) * t + 0.5)
    local z = math.floor(z0 + (z1 - z0) * t + 0.5)
    local sx, sy = L.proj(ox, oy, u, v, z)
    L.px(img, sx, sy, col)
    L.npxPerturb(sx, sy, L.VEC_WALL_SE, 0.0, 0.14, 0.10)
  end
end

-- Draw a cozy mullioned paned window on SW wall + rich golden glow on emitImg
-- Window occupies u in [u0 .. u0+w-1], z in [z0 .. z0+h-1]
function L.drawWindowSW(dayImg, emitImg, ox, oy, u0, v, z0, w, h)
  local C = L.C
  local midU = math.floor(w / 2)
  local midZ = math.floor(h / 2)
  -- Stone/wood sill 1px wider on each side + cast shadow row beneath
  for du = -1, w do
    local sx, sy = L.proj(ox, oy, u0 + du, v, z0 - 1)
    L.px(dayImg, sx, sy, C.stone_sun)
    L.px(dayImg, sx, sy + 1, C.plaster_shd)
    L.npxCol(sx, sy, L.NORM_TOP)
    L.npxPerturb(sx, sy + 1, L.VEC_WALL_SW, 0.0, -0.20, 0.04)
    if emitImg and du >= 0 and du < w then
      L.px(emitImg, sx, sy, (du == 1 or du == w - 2) and C.emit_gold or C.emit_orange)
    end
  end
  for du = 0, w - 1 do
    for dz = 0, h - 1 do
      local sx, sy = L.proj(ox, oy, u0 + du, v, z0 + dz)
      local isBorder = (du == 0 or du == w - 1 or dz == 0 or dz == h - 1)
      local isMullion = (w >= 6 and du == midU) or (h >= 6 and dz == midZ)
      if isBorder then
        L.px(dayImg, sx, sy, (dz == h - 1) and C.ink or C.timber_dark)
        local dny = (dz == h - 1) and -0.22 or ((dz == 0) and 0.22 or 0.0)
        local dnx = (du == 0) and -0.14 or ((du == w - 1) and 0.14 or 0.0)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, dnx, dny, 0.10)
      elseif isMullion then
        L.px(dayImg, sx, sy, C.timber_mid)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.08, 0.10)
        -- Subtle warm golden light rim catching inner mullion center at night
        if emitImg and w >= 6 and h >= 6 and (du == midU and dz == midZ) then
          L.px(emitImg, sx, sy, C.amber)
        end
      else
        -- Day leaded glass with crisp sky glint & deep lower pane tone
        local isGlint = (du == 1 and dz == h - 2) or (w >= 6 and du == midU + 1 and dz == h - 2)
        local isDeep = (dz == 1)
        local gCol = isGlint and C.water_foam or (isDeep and C.tunic_navy or C.glass)
        L.px(dayImg, sx, sy, gCol)
        L.npx(sx, sy, -0.60, 0.04, 0.80)
        if emitImg then
          local isCore = (dz == h - 2) or (du == 1) or (w >= 6 and du == midU + 1 and dz > 1)
          local eCol = isCore and C.emit_core or ((dz == 1) and C.emit_orange or C.emit_gold)
          L.px(emitImg, sx, sy, eCol)
        end
      end
    end
  end
end

-- Draw a cozy mullioned paned window on SE wall + rich golden glow on emitImg
function L.drawWindowSE(dayImg, emitImg, ox, oy, u, v0, z0, w, h)
  local C = L.C
  local midV = math.floor(w / 2)
  local midZ = math.floor(h / 2)
  for dv = -1, w do
    local sx, sy = L.proj(ox, oy, u, v0 + dv, z0 - 1)
    L.px(dayImg, sx, sy, C.stone_light)
    L.px(dayImg, sx, sy + 1, C.stone_mortar)
    L.npxCol(sx, sy, L.NORM_TOP)
    L.npxPerturb(sx, sy + 1, L.VEC_WALL_SE, 0.0, -0.20, 0.04)
    if emitImg and dv >= 0 and dv < w then
      L.px(emitImg, sx, sy, (dv == 1 or dv == w - 2) and C.emit_gold or C.emit_orange)
    end
  end
  for dv = 0, w - 1 do
    for dz = 0, h - 1 do
      local sx, sy = L.proj(ox, oy, u, v0 + dv, z0 + dz)
      local isBorder = (dv == 0 or dv == w - 1 or dz == 0 or dz == h - 1)
      local isMullion = (w >= 6 and dv == midV) or (h >= 6 and dz == midZ)
      if isBorder then
        L.px(dayImg, sx, sy, (dz == h - 1) and C.ink or C.timber_dark)
        local dny = (dz == h - 1) and -0.22 or ((dz == 0) and 0.22 or 0.0)
        local dnx = (dv == 0) and 0.14 or ((dv == w - 1) and -0.14 or 0.0)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, dnx, dny, 0.10)
      elseif isMullion then
        L.px(dayImg, sx, sy, C.timber_dark)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, 0.0, 0.08, 0.08)
        if emitImg and w >= 6 and h >= 6 and (dv == midV and dz == midZ) then
          L.px(emitImg, sx, sy, C.amber)
        end
      else
        local isGlint = (dv == w - 2 and dz == h - 2) or (w >= 6 and dv == midV - 1 and dz == h - 2)
        local isDeep = (dz == 1)
        local gCol = isGlint and C.water_bright or (isDeep and C.tunic_navy or C.glass)
        L.px(dayImg, sx, sy, gCol)
        L.npx(sx, sy, 0.60, 0.04, 0.80)
        if emitImg then
          local isCore = (dz == h - 2) or (dv == w - 2)
          local eCol = isCore and C.emit_core or ((dz == 1) and C.emit_orange or C.emit_gold)
          L.px(emitImg, sx, sy, eCol)
        end
      end
    end
  end
end

-- Miniature charming wooden window flower box tucked neatly under a SW window!
-- timber_warm box + lush pine_mid/grass_sun leaves + tiny sakura_hi & paper_ivory blossoms
function L.drawWindowFlowerBoxSW(dayImg, emitImg, ox, oy, u0, v, zSill, w, seed)
  local C = L.C
  seed = seed or 311
  for du = 0, w - 1 do
    local u = u0 + du
    local sx, sy = L.proj(ox, oy, u, v, zSill)
    local isEdge = (du == 0 or du == w - 1)
    -- Wooden trough body tucked cleanly beneath the window sill (2px tall)
    L.px(dayImg, sx, sy + 1, isEdge and C.timber_dark or C.timber_warm)
    L.px(dayImg, sx, sy + 2, isEdge and C.ink or C.timber_dark)
    L.npxPerturb(sx, sy + 1, L.VEC_WALL_SW, isEdge and -0.14 or 0.0,  0.10, 0.16)
    L.npxPerturb(sx, sy + 2, L.VEC_WALL_SW, 0.0, -0.26, 0.10)

    -- Lush leafy tuft overflowing along the window sill rim
    local h = L.hash(du, 1, seed) % 6
    local leafCol
    if isEdge then
      leafCol = C.pine_mid
    elseif h <= 1 then
      leafCol = C.grass_sun
    elseif h <= 3 then
      leafCol = C.grass_mid
    else
      leafCol = C.pine_mid
    end
    L.px(dayImg, sx, sy, leafCol)
    L.npxPerturb(sx, sy, L.VEC_TOP, -0.22, 0.16, 0.18)

    -- Occasional 1px cascading foliage tip overhanging onto box rim
    if not isEdge and (du == 2 or du == w - 2) then
      L.px(dayImg, sx, sy + 1, C.pine_mid)
      L.npxPerturb(sx, sy + 1, L.VEC_WALL_SW, -0.10, 0.14, 0.20)
    end

    -- Tiny charming blossom dots (sakura_hi & paper_ivory)
    if du == 1 then
      L.px(dayImg, sx, sy - 1, C.sakura_hi)
      L.npxPerturb(sx, sy - 1, L.VEC_TOP, -0.18, 0.22, 0.20)
    elseif du == math.floor(w / 2) then
      L.px(dayImg, sx, sy, C.paper_ivory)
      L.npxPerturb(sx, sy, L.VEC_TOP, 0.0, 0.24, 0.22)
    elseif du == w - 2 and w >= 6 then
      L.px(dayImg, sx, sy - 1, C.sakura_light)
      L.npxPerturb(sx, sy - 1, L.VEC_TOP, 0.14, 0.20, 0.20)
    end

    -- Soft warm window glow spilling onto the top foliage/flowerbox rim in _emit
    if emitImg and not isEdge then
      L.px(emitImg, sx, sy, (du == math.floor(w / 2)) and C.emit_gold or C.emit_orange)
    end
  end
end

-- Miniature charming wooden window flower box tucked neatly under a SE window!
function L.drawWindowFlowerBoxSE(dayImg, emitImg, ox, oy, u, v0, zSill, w, seed)
  local C = L.C
  seed = seed or 317
  for dv = 0, w - 1 do
    local v = v0 + dv
    local sx, sy = L.proj(ox, oy, u, v, zSill)
    local isEdge = (dv == 0 or dv == w - 1)
    L.px(dayImg, sx, sy + 1, isEdge and C.ink or C.timber_mid)
    L.px(dayImg, sx, sy + 2, C.ink)
    L.npxPerturb(sx, sy + 1, L.VEC_WALL_SE, isEdge and 0.14 or 0.0,  0.10, 0.16)
    L.npxPerturb(sx, sy + 2, L.VEC_WALL_SE, 0.0, -0.26, 0.10)

    local h = L.hash(dv, 2, seed) % 6
    local leafCol
    if isEdge then
      leafCol = C.pine_shade
    elseif h <= 1 then
      leafCol = C.grass_mid
    elseif h <= 3 then
      leafCol = C.pine_mid
    else
      leafCol = C.grass_shade
    end
    L.px(dayImg, sx, sy, leafCol)
    L.npxPerturb(sx, sy, L.VEC_TOP, 0.22, 0.16, 0.18)

    if not isEdge and (dv == 2 or dv == w - 2) then
      L.px(dayImg, sx, sy + 1, C.pine_shade)
      L.npxPerturb(sx, sy + 1, L.VEC_WALL_SE, 0.10, 0.12, 0.18)
    end

    if dv == 1 then
      L.px(dayImg, sx, sy - 1, C.sakura_light)
      L.npxPerturb(sx, sy - 1, L.VEC_TOP, 0.16, 0.20, 0.20)
    elseif dv == math.floor(w / 2) then
      L.px(dayImg, sx, sy, C.paper_cream)
      L.npxPerturb(sx, sy, L.VEC_TOP, 0.08, 0.22, 0.20)
    elseif dv == w - 2 and w >= 6 then
      L.px(dayImg, sx, sy - 1, C.sakura_hi)
      L.npxPerturb(sx, sy - 1, L.VEC_TOP, 0.20, 0.22, 0.20)
    end

    if emitImg and not isEdge then
      L.px(emitImg, sx, sy, (dv == math.floor(w / 2)) and C.emit_gold or C.emit_orange)
    end
  end
end

-- Draw a tall arched stained/paned window on SE wall (Village Chapel!)
function L.drawArchedWindowSE(dayImg, emitImg, ox, oy, u, v0, z0, w, h)
  local C = L.C
  local halfW = (w - 1) / 2.0
  local archStart = h - math.ceil(w / 2)
  -- Stone sill
  for dv = -1, w do
    local sx, sy = L.proj(ox, oy, u, v0 + dv, z0 - 1)
    L.px(dayImg, sx, sy, C.stone_sun)
    L.px(dayImg, sx, sy + 1, C.stone_mortar)
    L.npxCol(sx, sy, L.NORM_TOP)
    L.npxPerturb(sx, sy + 1, L.VEC_WALL_SE, 0.0, -0.22, 0.04)
    if emitImg and dv >= 0 and dv < w then
      L.px(emitImg, sx, sy, (dv == math.floor(w / 2)) and C.emit_gold or C.emit_orange)
    end
  end
  for dv = 0, w - 1 do
    local dx = math.abs(dv - halfW)
    local topZ = h - 1
    if dx >= halfW - 0.1 then
      topZ = archStart
    elseif dx >= halfW - 1.1 then
      topZ = h - 2
    end
    -- Subtle dressed stone hood arch 1px above window frame
    local hx, hy = L.proj(ox, oy, u, v0 + dv, z0 + topZ + 1)
    L.px(dayImg, hx, hy, (dv % 2 == 0) and C.stone_sun or C.stone_light)
    L.npxPerturb(hx, hy, L.VEC_WALL_SE, 0.0, 0.24, 0.08)

    for dz = 0, topZ do
      local sx, sy = L.proj(ox, oy, u, v0 + dv, z0 + dz)
      local isFrame = (dv == 0 or dv == w - 1 or dz == 0 or dz == topZ)
      local isMullion = (dz == archStart - 1) or (w >= 5 and dv == math.floor(w / 2) and dz < archStart)
      if isFrame then
        L.px(dayImg, sx, sy, (dz == topZ) and C.ink or C.stone_mortar)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, 0.0, (dz == topZ) and -0.20 or 0.06, 0.08)
      elseif isMullion then
        L.px(dayImg, sx, sy, C.ink_soft)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, 0.0, 0.04, 0.10)
        if emitImg and dz == archStart - 1 and dv == math.floor(w / 2) then
          L.px(emitImg, sx, sy, C.amber)
        end
      else
        -- Rich jewel-like stained glass day colors
        local dayCol = C.glass
        if dz >= archStart then
          dayCol = (dv == math.floor(w / 2)) and C.water_sun or C.tunic_cobalt
        elseif dv == w - 2 and dz == archStart - 2 then
          dayCol = C.water_foam
        elseif dz == 2 and dv == 1 then
          dayCol = C.tunic_cobalt
        elseif dz == 1 then
          dayCol = C.tunic_navy
        end
        L.px(dayImg, sx, sy, dayCol)
        L.npx(sx, sy, 0.60, 0.04, 0.80)
        if emitImg then
          local eCol = C.emit_gold
          if dz >= archStart or (dz >= 3 and dz <= archStart - 2 and dv == math.floor(w / 2) + 1) then
            eCol = C.emit_core
          elseif dz == 1 then
            eCol = C.emit_orange
          end
          L.px(emitImg, sx, sy, eCol)
        end
      end
    end
  end
end

-- Draw an arched wooden door on SW wall + iron hinges + pale limestone doorstep
function L.drawDoorSW(dayImg, emitImg, ox, oy, u0, v, z0, w, h, hasTransom, isDouble)
  local C = L.C
  local halfW = (w - 1) / 2.0
  local midU = math.floor(w / 2)
  local hingeZ1 = z0 + math.floor(h * 0.25)
  local hingeZ2 = z0 + math.floor(h * 0.65)
  for du = 0, w - 1 do
    local dx = math.abs(du - halfW)
    local topZ = h - 1
    if dx >= halfW - 0.1 then
      topZ = h - 3
    elseif dx >= halfW - 1.1 then
      topZ = h - 2
    end
    for dz = 0, topZ do
      local sx, sy = L.proj(ox, oy, u0 + du, v, z0 + dz)
      local isFrame = (du == 0 or du == w - 1 or dz == topZ)
      if isFrame then
        L.px(dayImg, sx, sy, C.ink)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, (dz == topZ) and -0.22 or 0.0, 0.10)
      elseif hasTransom and dz >= topZ - 2 and dz < topZ then
        local isGlint = (du == 1 and dz == topZ - 1)
        L.px(dayImg, sx, sy, isGlint and C.water_foam or C.glass)
        L.npx(sx, sy, -0.60, 0.04, 0.80)
        if emitImg then
          L.px(emitImg, sx, sy, (dz == topZ - 1) and C.emit_core or C.emit_gold)
        end
      else
        local isSeam = isDouble and (du == midU)
        local isHinge = (not isDouble) and (du == 1 or du == 2) and (z0 + dz == hingeZ1 or z0 + dz == hingeZ2)
        if isSeam then
          L.px(dayImg, sx, sy, C.ink)
          L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.0, -0.06)
        elseif isHinge then
          L.px(dayImg, sx, sy, (du == 1) and C.ink_deep or C.ink_soft)
          L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.10, 0.14)
        else
          local plank = ((du % 2) == 1) and C.timber_warm or C.timber_mid
          if dz == topZ - 1 then plank = C.timber_dark end
          if dz == 1 and (du % 2 == 1) then plank = C.timber_mid end
          L.px(dayImg, sx, sy, plank)
          L.npxPerturb(sx, sy, L.VEC_WALL_SW, ((du % 2) == 1) and -0.08 or 0.08, 0.0, 0.04)
        end
      end
    end
  end
  -- Brass door handle(s)
  local hz = z0 + math.floor(h * 0.42)
  if isDouble then
    local sx1, sy1 = L.proj(ox, oy, u0 + midU - 1, v, hz)
    local sx2, sy2 = L.proj(ox, oy, u0 + midU + 1, v, hz)
    L.px(dayImg, sx1, sy1, C.ochre_light)
    L.px(dayImg, sx2, sy2, C.ochre_light)
    L.npxPerturb(sx1, sy1, L.VEC_WALL_SW, 0.0, 0.14, 0.20)
    L.npxPerturb(sx2, sy2, L.VEC_WALL_SW, 0.0, 0.14, 0.20)
  else
    local sx, sy = L.proj(ox, oy, u0 + w - 2, v, hz)
    L.px(dayImg, sx, sy, C.ochre_light)
    L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.14, 0.20)
  end
  -- Pale limestone doorstep jutting 2 units forward (+v)
  for dv = 1, 2 do
    for du = -1, w do
      local sx, sy = L.proj(ox, oy, u0 + du, v + dv, z0)
      local col = (dv == 1) and C.stone_crown or C.stone_sun
      L.px(dayImg, sx, sy, col)
      L.px(dayImg, sx, sy + 1, C.stone_mid)
      L.px(dayImg, sx, sy + 2, C.ink)
      L.npxCol(sx, sy, L.NORM_TOP)
      L.npxPerturb(sx, sy + 1, L.VEC_WALL_SW, 0.0, -0.10, 0.06)
      L.npxPerturb(sx, sy + 2, L.VEC_WALL_SW, 0.0, -0.25, 0.02)
    end
  end
end

-- Draw an arched wooden door on SE wall + limestone doorstep
function L.drawDoorSE(dayImg, ox, oy, u, v0, z0, w, h)
  local C = L.C
  local halfW = (w - 1) / 2.0
  for dv = 0, w - 1 do
    local dx = math.abs(dv - halfW)
    local topZ = h - 1
    if dx >= halfW - 0.1 then
      topZ = h - 3
    elseif dx >= halfW - 1.1 then
      topZ = h - 2
    end
    for dz = 0, topZ do
      local sx, sy = L.proj(ox, oy, u, v0 + dv, z0 + dz)
      local isFrame = (dv == 0 or dv == w - 1 or dz == topZ)
      if isFrame then
        L.px(dayImg, sx, sy, C.ink)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, 0.0, (dz == topZ) and -0.20 or 0.0, 0.08)
      else
        local plank = ((dv % 2) == 1) and C.timber_mid or C.timber_dark
        L.px(dayImg, sx, sy, plank)
        L.npxPerturb(sx, sy, L.VEC_WALL_SE, ((dv % 2) == 1) and -0.08 or 0.08, 0.0, 0.04)
      end
    end
  end
  local sx, sy = L.proj(ox, oy, u, v0 + 1, z0 + math.floor(h * 0.42))
  L.px(dayImg, sx, sy, C.ochre_mid)
  L.npxPerturb(sx, sy, L.VEC_WALL_SE, 0.0, 0.14, 0.20)
  for du = 1, 2 do
    for dv = 0, w - 1 do
      local sx2, sy2 = L.proj(ox, oy, u + du, v0 + dv, z0)
      L.px(dayImg, sx2, sy2, C.stone_light)
      L.px(dayImg, sx2, sy2 + 1, C.stone_shade)
      L.px(dayImg, sx2, sy2 + 2, C.ink)
      L.npxCol(sx2, sy2, L.NORM_TOP)
      L.npxPerturb(sx2, sy2 + 1, L.VEC_WALL_SE, 0.0, -0.10, 0.04)
      L.npxPerturb(sx2, sy2 + 2, L.VEC_WALL_SE, 0.0, -0.25, 0.02)
    end
  end
end

-- Draw crisp skewed circular village clock face with stone bezel, cardinal minute ticks & hands
function L.drawClockFaceSW(dayImg, emitImg, ox, oy, uC, v, zC, radius)
  local C = L.C
  radius = radius or 4
  for du = -radius - 2, radius + 2 do
    for dz = -radius - 2, radius + 2 do
      local d2 = du * du + dz * dz
      local sx, sy = L.proj(ox, oy, uC + du, v, zC + dz)
      if d2 <= (radius - 0.35) * (radius - 0.35) then
        local dialCol = (dz >= 1 and du <= 0) and C.paper_ivory or C.paper_cream
        L.px(dayImg, sx, sy, dialCol)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, du * 0.03, dz * 0.03, 0.14)
        if emitImg and d2 <= (radius - 0.85) * (radius - 0.85) then
          local eCol = (d2 <= (radius - 1.9) * (radius - 1.9)) and C.emit_core or C.emit_gold
          L.px(emitImg, sx, sy, eCol)
        end
      elseif d2 <= (radius + 0.55) * (radius + 0.55) then
        L.px(dayImg, sx, sy, C.ink)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, du * 0.06, dz * 0.06, 0.16)
      elseif d2 <= (radius + 1.35) * (radius + 1.35) then
        -- Carved pale stone bezel ring framing the village clock
        local bezelCol = (dz > 0 or du < 0) and C.stone_crown or C.stone_mid
        L.px(dayImg, sx, sy, bezelCol)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, du * 0.08, dz * 0.08, 0.14)
      end
    end
  end

  -- Legible 12 / 3 / 6 / 9 minute tick marks on dial perimeter
  local ticks = {
    {  0,  radius - 1 },
    {  0, -(radius - 1) },
    {  radius - 1, 0 },
    { -(radius - 1), 0 },
  }
  for _, tk in ipairs(ticks) do
    local tx, ty = L.proj(ox, oy, uC + tk[1], v, zC + tk[2])
    L.px(dayImg, tx, ty, C.ink_soft)
    if emitImg then
      L.px(emitImg, tx, ty, C.emit_orange)
    end
  end

  -- Crisp clock hands (12:15 reading clearly both Day AND Night!)
  local cx, cy = L.proj(ox, oy, uC, v, zC)
  local hands = {
    { cx, cy },
    { cx, cy - 1 },
    { cx, cy - 2 },
    { cx + 1, cy },
    { cx + 2, cy + 1 },
  }
  for _, hpt in ipairs(hands) do
    L.px(dayImg, hpt[1], hpt[2], C.ink_deep)
    if emitImg then
      L.px(emitImg, hpt[1], hpt[2], L.TRANSPARENT)
    end
  end
  -- Tiny brass center pin
  L.px(dayImg, cx, cy, C.timber_warm)
end

-- ============================================================================
-- Zero-Gap Weathered Shingled Roof Rasterizers + Organic Moss Clusters
-- ============================================================================

-- Draw sunlit SW-facing pitched roof slope (ZERO rasterization gaps, velvety staggered shingles!)
-- Ridge runs NW-SE along u in [u0..u1]; v goes from vRidge down to vEave (dz = -1.5 per dv).
-- ramp = { deep, shade, mid, light, highlight }
function L.drawRoofSlopeSW(img, ox, oy, u0, u1, vRidge, vEave, zRidge, ramp, seed)
  local C = L.C
  seed = seed or 83
  local span = vEave - vRidge

  local function zTopAt(dv)
    return zRidge - math.floor(dv * 1.5)
  end

  -- Paint ridge -> eave with exact contiguous vertical spans (zero 1px gaps!)
  for dv = 0, span do
    local v = vRidge + dv
    local zCur = zTopAt(dv)
    local zNext = zTopAt(dv + 1)
    local xShift = (dv % 2) * 3 + ((dv % 3 == 0) and 1 or 0)

    for u = u0, u1 do
      local sx, sy0 = L.proj(ox, oy, u, v, 0)
      local syTop = sy0 - zCur
      local syEnd
      if dv == span then
        syEnd = ((span % 2) == 1) and (syTop + 1) or syTop
      else
        syEnd = sy0 - zNext
      end
      local h = syEnd - syTop + 1

      local tileIdx = math.floor((u + xShift) / 5)
      local inTile = (u + xShift) % 5
      local hv = L.hash(tileIdx, dv, seed) % 10
      local isEdgeU = (u == u0 or u == u1)

      for sy = syTop, syEnd do
        local dy = sy - syTop
        local col
        local dnx, dny, dnz = 0.0, 0.0, 0.0
        local isRidge = (dv == 0)

        if isRidge then
          -- Sunlit carved ridge-cap tiles along the spine
          local ridgeTile = (math.floor(u / 3) % 2 == 0)
          if dy == 0 then
            col = ridgeTile and (ramp[5] or ramp[4]) or ramp[4]
          else
            col = ridgeTile and ramp[4] or ramp[3]
          end
        elseif isEdgeU then
          -- Crisp bargeboard gable edge trim
          col = (u == u0) and ((dy == 0) and ramp[4] or ramp[3]) or ((dy == h - 1) and ramp[1] or ramp[2])
          dnx = (u == u0) and -0.18 or 0.18
        elseif dv == span then
          -- Bottom overhanging scalloped shingle eave lip + crisp dark drip edge
          if dy == h - 1 then
            col = C.ink
            dnx, dny, dnz = -0.08, -0.34, 0.10
          else
            col = (inTile == 0 or inTile == 4) and ramp[1] or ramp[2]
            dnx, dny, dnz = -0.06, -0.22, 0.10
          end
        else
          -- Rich varied Rivervale-style individual weathered shingles (zero flat stripes!)
          local baseTile
          if dv <= 3 then
            baseTile = (hv <= 4) and ramp[4] or ((hv == 9) and ramp[2] or ramp[3])
          elseif dv >= span - 2 then
            baseTile = (hv <= 1) and ramp[4] or ((hv >= 6) and ramp[2] or ramp[3])
          else
            baseTile = (hv <= 2) and ramp[4] or ((hv >= 8) and ramp[2] or ramp[3])
          end

          if dy == 0 then
            -- Upper exposed shingle lip catching warm sunlight
            if inTile == 0 then
              col = ramp[2]
              dnx, dny = 0.12, -0.04
            elseif (inTile == 1 or inTile == 2) and hv <= 5 then
              col = (hv <= 1 and dv <= 4 and ramp[5]) and ramp[5] or ramp[4]
              dny, dnz = 0.16, 0.06
            else
              col = baseTile
              dny, dnz = 0.12, 0.04
            end
          elseif dy == h - 1 then
            -- Lower overlapping butt step casting subtle physical micro-shadow
            if inTile == 0 then
              col = ramp[1]
              dnx, dny, dnz = 0.10, -0.26, 0.10
            elseif hv <= 5 or inTile == 3 then
              col = ramp[2]
              dnx, dny, dnz = -0.06, -0.22, 0.08
            else
              col = baseTile
              dnx, dny, dnz = -0.04, -0.16, 0.06
            end
          else
            -- Mid-shingle body (on 3px courses)
            if inTile == 0 then
              col = ramp[2]
              dnx = 0.10
            else
              col = baseTile
            end
          end
        end

        L.px(img, sx, sy, col)
        if isRidge then
          L.npxPerturb(sx, sy, L.VEC_TOP, -0.10, 0.06, 0.04)
        else
          L.npxPerturb(sx, sy, L.VEC_ROOF_SW, dnx, dny, dnz)
        end
      end
    end
  end

  -- Crisp 1px top ridge dark silhouette line behind the sunlit ridge cap
  for u = u0, u1 do
    local sx, sy = L.proj(ox, oy, u, vRidge, zRidge)
    L.px(img, sx, sy - 1, C.ink)
    L.npxCol(sx, sy - 1, L.NORM_TOP)
  end
end

-- Draw shaded SE-facing pitched roof slope (ZERO rasterization gaps, velvety staggered shingles!)
-- Ridge runs SW-NE along v in [v0..v1]; u goes from uRidge down to uEave (dz = -1.5 per du).
function L.drawRoofSlopeSE(img, ox, oy, uRidge, uEave, v0, v1, zRidge, ramp, seed)
  local C = L.C
  seed = seed or 97
  local span = uEave - uRidge

  local function zTopAt(du)
    return zRidge - math.floor(du * 1.5)
  end

  for du = 0, span do
    local u = uRidge + du
    local zCur = zTopAt(du)
    local zNext = zTopAt(du + 1)
    local xShift = (du % 2) * 3 + ((du % 3 == 0) and 1 or 0)

    for v = v0, v1 do
      local sx, sy0 = L.proj(ox, oy, u, v, 0)
      local syTop = sy0 - zCur
      local syEnd
      if du == span then
        syEnd = ((span % 2) == 1) and (syTop + 1) or syTop
      else
        syEnd = sy0 - zNext
      end
      local h = syEnd - syTop + 1

      local tileIdx = math.floor((v + xShift) / 5)
      local inTile = (v + xShift) % 5
      local hv = L.hash(tileIdx, du, seed) % 10
      local isEdgeV = (v == v0 or v == v1)

      for sy = syTop, syEnd do
        local dy = sy - syTop
        local col
        local dnx, dny, dnz = 0.0, 0.0, 0.0
        local isRidge = (du == 0)

        if isRidge then
          local ridgeTile = (math.floor(v / 3) % 2 == 0)
          if dy == 0 then
            col = ridgeTile and ramp[4] or ramp[3]
          else
            col = ridgeTile and ramp[3] or ramp[2]
          end
        elseif isEdgeV then
          col = (v == v1) and ((dy == 0) and ramp[3] or ramp[2]) or ramp[1]
          dnx = (v == v1) and -0.16 or 0.16
        elseif du == span then
          if dy == h - 1 then
            col = C.ink
            dnx, dny, dnz = 0.08, -0.34, 0.10
          else
            col = (inTile == 0) and C.ink or ramp[1]
            dnx, dny, dnz = 0.06, -0.22, 0.10
          end
        else
          -- Velvety shaded SE shingles with subtle warm tile variation (zero flat stripes!)
          local baseTile
          if du <= 3 then
            baseTile = (hv <= 3) and ramp[3] or ((hv == 9) and ramp[1] or ramp[2])
          else
            baseTile = (hv <= 1) and ramp[3] or ((hv >= 7) and ramp[1] or ramp[2])
          end

          if dy == 0 then
            if inTile == 0 then
              col = ramp[1]
              dnx, dny = -0.10, -0.04
            elseif (inTile == 1 or inTile == 2) and hv <= 4 then
              col = ramp[3]
              dny, dnz = 0.14, 0.05
            else
              col = baseTile
              dny, dnz = 0.10, 0.04
            end
          elseif dy == h - 1 then
            if inTile == 0 then
              col = ramp[1]
              dnx, dny, dnz = -0.08, -0.24, 0.10
            elseif hv <= 5 then
              col = ramp[1]
              dnx, dny, dnz = 0.06, -0.22, 0.08
            else
              col = ramp[2]
              dnx, dny, dnz = 0.04, -0.16, 0.06
            end
          else
            if inTile == 0 then
              col = ramp[1]
              dnx = -0.10
            else
              col = baseTile
            end
          end
        end

        L.px(img, sx, sy, col)
        if isRidge then
          L.npxPerturb(sx, sy, L.VEC_TOP, 0.10, 0.06, 0.04)
        else
          L.npxPerturb(sx, sy, L.VEC_ROOF_SE, dnx, dny, dnz)
        end
      end
    end
  end

  for v = v0, v1 do
    local sx, sy = L.proj(ox, oy, uRidge, v, zRidge)
    L.px(img, sx, sy - 1, C.ink)
    L.npxCol(sx, sy - 1, L.NORM_TOP)
  end
end

-- Cast a crisp 2px cool eave under-shadow band across a SW wall directly beneath the overhanging eave
function L.paintEaveShadowSW(img, ox, oy, u0, u1, vWall, zTopVis, deepCol, softCol)
  for u = u0, u1 do
    local sx, sy0 = L.proj(ox, oy, u, vWall, 0)
    L.px(img, sx, sy0 - zTopVis, deepCol)
    L.px(img, sx, sy0 - (zTopVis - 1), softCol)
    L.npxPerturb(sx, sy0 - zTopVis,       L.VEC_WALL_SW, 0.0, -0.14, 0.02)
    L.npxPerturb(sx, sy0 - (zTopVis - 1), L.VEC_WALL_SW, 0.0, -0.06, 0.02)
  end
end

-- Cast a crisp 2px cool eave under-shadow band across a SE wall directly beneath the overhanging eave
function L.paintEaveShadowSE(img, ox, oy, uWall, v0, v1, zTopVis, deepCol, softCol)
  for v = v0, v1 do
    local sx, sy0 = L.proj(ox, oy, uWall, v, 0)
    L.px(img, sx, sy0 - zTopVis, deepCol)
    L.px(img, sx, sy0 - (zTopVis - 1), softCol)
    L.npxPerturb(sx, sy0 - zTopVis,       L.VEC_WALL_SE, 0.0, -0.14, 0.02)
    L.npxPerturb(sx, sy0 - (zTopVis - 1), L.VEC_WALL_SE, 0.0, -0.06, 0.02)
  end
end

-- Paint organic hand-placed moss clusters tucked into weathered SW shingle crevices
-- clusters = { { u=..., dv=..., ru=..., rdv=... }, ... }
function L.paintRoofMossSW(img, ox, oy, vRidge, zRidge, clusters, seed)
  local C = L.C
  seed = seed or 401
  for idx, cl in ipairs(clusters) do
    local uC, dvC = cl.u, cl.dv
    local ru, rdv = cl.ru or 2.2, cl.rdv or 1.4
    for dv = math.floor(dvC - rdv), math.ceil(dvC + rdv) do
      if dv >= 1 then
        local v = vRidge + dv
        local zCur = zRidge - math.floor(dv * 1.5)
        local zNext = zRidge - math.floor((dv + 1) * 1.5)
        for u = math.floor(uC - ru), math.ceil(uC + ru) do
          local duNorm = (u - uC) / ru
          local dvNorm = (dv - dvC) / rdv
          local jit = ((L.hash(u, dv, seed + idx * 19) % 100) / 100.0 - 0.5) * 0.35
          local d2 = duNorm * duNorm + dvNorm * dvNorm + jit
          if d2 <= 0.92 then
            local sx, sy0 = L.proj(ox, oy, u, v, 0)
            local syTop = sy0 - zCur
            local syEnd = sy0 - zNext
            for sy = syTop, syEnd do
              -- Keep moss nestled cleanly inside shingle seams (skip occasional upper corner)
              local dy = sy - syTop
              local lit = -(duNorm * 0.45 + dvNorm * 0.65) - dy * 0.25
              local col
              if lit > 0.30 then
                col = C.grass_shade
              elseif lit > -0.15 then
                col = C.grass_ao
              else
                col = C.pine_mid
              end
              L.px(img, sx, sy, col)
              L.npxPerturb(sx, sy, L.VEC_ROOF_SW, duNorm * 0.16, -dvNorm * 0.16 + 0.10, 0.16)
            end
          end
        end
      end
    end
  end
end

-- Paint organic hand-placed moss clusters tucked into weathered SE shingle crevices (Chapel!)
function L.paintRoofMossSE(img, ox, oy, uRidge, zRidge, clusters, seed)
  local C = L.C
  seed = seed or 419
  for idx, cl in ipairs(clusters) do
    local vC, duC = cl.v, cl.du
    local rv, rdu = cl.rv or 2.2, cl.rdu or 1.4
    for du = math.floor(duC - rdu), math.ceil(duC + rdu) do
      if du >= 1 then
        local u = uRidge + du
        local zCur = zRidge - math.floor(du * 1.5)
        local zNext = zRidge - math.floor((du + 1) * 1.5)
        for v = math.floor(vC - rv), math.ceil(vC + rv) do
          local dvNorm = (v - vC) / rv
          local duNorm = (du - duC) / rdu
          local jit = ((L.hash(v, du, seed + idx * 23) % 100) / 100.0 - 0.5) * 0.35
          local d2 = dvNorm * dvNorm + duNorm * duNorm + jit
          if d2 <= 0.92 then
            local sx, sy0 = L.proj(ox, oy, u, v, 0)
            local syTop = sy0 - zCur
            local syEnd = sy0 - zNext
            for sy = syTop, syEnd do
              local dy = sy - syTop
              local lit = -(duNorm * 0.55 - dvNorm * 0.35) - dy * 0.25
              local col
              if lit > 0.28 then
                col = C.grass_ao
              elseif lit > -0.18 then
                col = C.pine_mid
              else
                col = C.pine_shade
              end
              L.px(img, sx, sy, col)
              L.npxPerturb(sx, sy, L.VEC_ROOF_SE, -dvNorm * 0.14, -duNorm * 0.16 + 0.08, 0.14)
            end
          end
        end
      end
    end
  end
end

-- Draw overhanging roof bargeboard fascia along a SE gable end + crisp gable overhang shadow
function L.drawGableBargeboardSE(img, ox, oy, u, v0, v1, zEave, slope, ramp)
  local C = L.C
  slope = slope or 1.5
  local vMid = (v0 + v1) / 2.0
  local halfSpan = (v1 - v0) / 2.0
  for v = v0, v1 do
    local dist = math.abs(v - vMid)
    local zTop = zEave + math.floor((halfSpan - dist) * slope + 0.001)
    local sx, sy = L.proj(ox, oy, u, v, zTop)
    local isBack = (v < vMid)
    local topCol = isBack and ramp[3] or ramp[4]
    local midCol = isBack and ramp[1] or ramp[2]
    L.px(img, sx, sy - 2, C.ink)
    L.px(img, sx, sy - 1, topCol)
    L.px(img, sx, sy,     midCol)
    L.px(img, sx, sy + 1, C.ink)
    local bVec = isBack and L.VEC_ROOF_SE or L.VEC_ROOF_SW
    L.npxCol(sx, sy - 2, L.NORM_TOP)
    L.npxPerturb(sx, sy - 1, bVec, 0.18, 0.14, 0.08)
    L.npxPerturb(sx, sy,     L.VEC_WALL_SE, 0.04, -0.14, 0.06)
    L.npxPerturb(sx, sy + 1, L.VEC_WALL_SE, 0.04, -0.32, 0.02)
  end
end

-- Draw overhanging roof bargeboard fascia along a SW gable end + crisp gable overhang shadow
function L.drawGableBargeboardSW(img, ox, oy, u0, u1, v, zEave, slope, ramp)
  local C = L.C
  slope = slope or 1.5
  local uMid = (u0 + u1) / 2.0
  local halfSpan = (u1 - u0) / 2.0
  for u = u0, u1 do
    local dist = math.abs(u - uMid)
    local zTop = zEave + math.floor((halfSpan - dist) * slope + 0.001)
    local sx, sy = L.proj(ox, oy, u, v, zTop)
    local isLeft = (u < uMid)
    local topCol = isLeft and ramp[4] or ramp[3]
    local midCol = isLeft and ramp[3] or ramp[2]
    L.px(img, sx, sy - 2, C.ink)
    L.px(img, sx, sy - 1, topCol)
    L.px(img, sx, sy,     midCol)
    L.px(img, sx, sy + 1, C.ink)
    local bVec = isLeft and L.VEC_ROOF_SW or L.VEC_ROOF_SE
    L.npxCol(sx, sy - 2, L.NORM_TOP)
    L.npxPerturb(sx, sy - 1, bVec, -0.18, 0.14, 0.08)
    L.npxPerturb(sx, sy,     L.VEC_WALL_SW, -0.04, -0.14, 0.06)
    L.npxPerturb(sx, sy + 1, L.VEC_WALL_SW, -0.04, -0.32, 0.02)
  end
end

-- ============================================================================
-- Hand-Laid Fieldstone Chimney with Irregular Stone Blocks & Creeping Ivy
-- ============================================================================

-- Draw a Rivervale-style irregular hand-laid dressed fieldstone chimney with creeping ivy
-- styleOrBool: nil / true / "fieldstone" -> irregular pale stone blocks + creeping ivy
--              "bakery_stone" -> irregular pale stone blocks + ivy + warm terracotta chimney pot
function L.drawChimney(img, ox, oy, u0, v0, w, d, zBase, zTop, styleOrBool)
  local C = L.C
  local u1 = u0 + w
  local v1 = v0 + d
  local hasTerraPot = (styleOrBool == "bakery_stone")

  local function fieldstoneColor(pos, zr, isLit, seed)
    local row = math.floor(zr / 2)
    local zIn = zr % 2
    local off = (row % 2) * 2 + (row % 3)
    local blk = math.floor((pos + off) / 3)
    local inBlk = (pos + off) % 3
    local hv = L.hash(blk, row, seed) % 7
    if zIn == 0 and (hv == 0 or hv == 3) then
      return (isLit and C.stone_mid or C.stone_mortar), 0.0, -0.18, -0.02
    end
    if inBlk == 0 and (hv == 1 or hv == 4) then
      return (isLit and C.stone_shade or C.stone_mortar), (isLit and -0.12 or 0.12), -0.04, -0.02
    end
    local dny = (zIn == 1) and 0.15 or -0.04
    if isLit then
      if hv <= 1 then return C.stone_crown, -0.05, dny, 0.05 end
      if hv <= 4 then return C.stone_sun,    0.00, dny, 0.03 end
      return C.stone_light, 0.04, dny, 0.00
    else
      if hv <= 1 then return C.stone_light, 0.00, dny, 0.02 end
      if hv <= 4 then return C.stone_mid,   0.04, dny, 0.00 end
      return C.stone_shade, 0.06, dny, -0.03
    end
  end

  -- SW face (sunlit hand-laid fieldstone)
  L.paintWallSW(img, ox, oy, u0, u1, v1, zBase, zTop, function(ur, zr)
    if ur == 0 or ur == w then return C.ink, 0.0, 0.0, 0.06 end
    return fieldstoneColor(ur, zr, true, 131)
  end)
  -- SE face (shaded hand-laid fieldstone)
  L.paintWallSE(img, ox, oy, u1, v0, v1, zBase, zTop, function(vr, zr)
    if vr == 0 or vr == d then return C.ink, 0.0, 0.0, 0.06 end
    return fieldstoneColor(vr, zr, false, 139)
  end)

  -- Delicate green ivy tendrils creeping up the front corner of the stone chimney!
  local chimH = zTop - zBase
  for zr = 1, math.max(2, chimH - 2) do
    local z = zBase + zr
    local sway = (zr % 3 == 0) and 1 or 0
    -- SW corner vine climbing along ur = w - 1..w
    if zr <= chimH - 2 then
      local sx1, sy1 = L.proj(ox, oy, u1 - 1 - sway, v1, z)
      local leaf1 = (zr % 2 == 0) and C.grass_mid or C.pine_mid
      L.px(img, sx1, sy1, leaf1)
      L.npxPerturb(sx1, sy1, L.VEC_WALL_SW, -0.12, 0.18, 0.22)
    end
    -- Corner wrap onto SE face (vr = d - 1) for lower-mid tendrils
    if zr <= chimH - 3 and (zr % 2 == 1) then
      local sx2, sy2 = L.proj(ox, oy, u1, v1 - 1, z)
      L.px(img, sx2, sy2, (zr <= 3) and C.pine_deep or C.pine_mid)
      L.npxPerturb(sx2, sy2, L.VEC_WALL_SE, 0.12, 0.16, 0.20)
    end
    -- Tiny sunlit side leaf sprig halfway up SW face
    if zr == math.floor(chimH * 0.5) then
      local sx3, sy3 = L.proj(ox, oy, u1 - 2, v1, z)
      L.px(img, sx3, sy3, C.grass_shade)
      L.npxPerturb(sx3, sy3, L.VEC_WALL_SW, -0.14, 0.20, 0.20)
    end
  end

  -- Limestone coping rim & dark recessed flue top
  for u = u0 - 1, u1 + 1 do
    for v = v0 - 1, v1 + 1 do
      local sx, sy = L.proj(ox, oy, u, v, zTop + 1)
      local isInner = (u > u0 and u < u1 and v > v0 and v < v1)
      if isInner then
        L.px(img, sx, sy, C.ink_deep)
        L.npxCol(sx, sy, L.NORM_TOP)
      else
        local isFront = (u == u1 + 1 or v == v1 + 1)
        L.px(img, sx, sy, isFront and C.stone_light or C.stone_crown)
        L.npxCol(sx, sy, L.NORM_TOP)
        if isFront then
          L.px(img, sx, sy + 1, C.stone_mortar)
          local fVec = (v == v1 + 1) and L.VEC_WALL_SW or L.VEC_WALL_SE
          L.npxPerturb(sx, sy + 1, fVec, 0.0, -0.20, 0.06)
        end
      end
    end
  end

  -- Optional warm terracotta bakery oven flue pot peeking from the chimney crown
  if hasTerraPot then
    local px, py = L.proj(ox, oy, u0 + math.floor(w / 2), v0 + math.floor(d / 2), zTop + 2)
    L.px(img, px - 1, py, C.terra_sun)
    L.px(img, px,     py, C.terra_mid)
    L.px(img, px + 1, py, C.terra_shd)
    L.px(img, px, py - 1, C.ink_deep)
    L.npxPerturb(px - 1, py, L.VEC_WALL_SW, -0.15, 0.20, 0.10)
    L.npxPerturb(px,     py, L.VEC_TOP,      0.00, 0.10, 0.20)
    L.npxPerturb(px + 1, py, L.VEC_WALL_SE,  0.15, 0.20, 0.10)
    L.npxCol(px, py - 1, L.NORM_TOP)
  end
end

-- Draw a charming jutting front dormer gable + glowing window on a SW roof slope (Cottage B!)
function L.drawDormerSW(dayImg, emitImg, ox, oy, uCenter, vRidge, zRidge, ramp)
  local C = L.C
  local halfW = 4
  local u0, u1 = uCenter - halfW, uCenter + halfW
  local vFront = vRidge + 8
  local vBack  = vRidge + 1
  local zBase  = zRidge - 12
  local zEave  = zRidge - 6
  local zPeak  = zEave + math.floor(halfW * 1.5)

  -- Cast shadow onto the main SW roof slope on the SE side of the dormer
  for dv = 2, 9 do
    local zCur = zRidge - math.floor(dv * 1.5)
    local zNext = zRidge - math.floor((dv + 1) * 1.5)
    for du = 1, 2 do
      local sx, sy0 = L.proj(ox, oy, u1 + du, vRidge + dv, 0)
      for sy = sy0 - zCur, sy0 - zNext do
        L.px(dayImg, sx, sy, ramp[1])
      end
    end
  end

  -- SE cheek wall of dormer (shaded plaster + crisp eave shadow & corner post)
  L.paintWallSE(dayImg, ox, oy, u1, vBack, vFront, zBase, zEave, function(vr, zr)
    if vr == 0 or vr == (vFront - vBack) or zr == 0 then return C.ink, 0.0, 0.0, 0.06 end
    if zr >= (zEave - zBase - 1) then return C.plaster_shd, 0.0, -0.10, 0.0 end
    return C.plaster_mid, 0.0, 0.0, 0.0
  end)

  -- SW front wall + triangular dormer gable (lit cream plaster + timber corner frame)
  L.paintWallSW(dayImg, ox, oy, u0, u1, vFront, zBase, zEave, function(ur, zr)
    if ur == 0 or ur == (u1 - u0) or zr == 0 then return C.ink, 0.0, 0.0, 0.06 end
    if zr >= (zEave - zBase - 1) then return C.plaster_mid, 0.0, -0.08, 0.0 end
    return C.plaster_sun, 0.0, 0.0, 0.0
  end)
  L.paintGableSW(dayImg, ox, oy, u0, u1, vFront, zEave, 1.5, function(ur, zr, zMax)
    if ur == 0 or ur == (u1 - u0) or zr == zMax then return C.ink, 0.0, 0.0, 0.06 end
    if zr == zMax - 1 then return C.plaster_mid, 0.0, -0.08, 0.0 end
    return C.plaster_sun, 0.0, 0.0, 0.0
  end)

  -- Dormer window (5x5 paned, glowing warmly in emit!)
  L.drawWindowSW(dayImg, emitImg, ox, oy, uCenter - 2, vFront, zBase + 1, 5, 5)

  -- Mini pitched dormer SE roof slope (zero-gap shingled join into main roof!)
  L.drawRoofSlopeSE(dayImg, ox, oy, uCenter, u1 + 1, vBack, vFront + 1, zPeak + 1, ramp, 211)
  -- Mini SW dormer gable bargeboard overhang
  L.drawGableBargeboardSW(dayImg, ox, oy, u0 - 1, u1 + 1, vFront + 1, zEave, 1.5, ramp)
end

-- ============================================================================
-- Specialty Architectural Props (Awning, Signboard, Bread Crates, Flour Sack, Ivy, Bushes)
-- ============================================================================

-- Draw a lush scalloped red-and-cream striped cloth awning + 2px cast under-shadow on SW wall
function L.drawStripedAwningSW(img, ox, oy, u0, u1, vWall, zTop, depth)
  local C = L.C
  depth = depth or 4
  local vecAwning = { -0.55, 0.52, 0.65 }

  -- Crisp 2px dark cast shadow directly beneath the awning overhang onto shopfront brick & window top
  local zDrop = zTop - math.floor(depth * 0.75)
  for u = u0, u1 do
    local sxS, syS = L.proj(ox, oy, u, vWall + depth, zDrop)
    L.px(img, sxS, syS + 3, C.ink)
    L.px(img, sxS, syS + 4, C.terra_deep)
    L.npxPerturb(sxS, syS + 3, L.VEC_WALL_SW, 0.0, -0.18, 0.02)
    L.npxPerturb(sxS, syS + 4, L.VEC_WALL_SW, 0.0, -0.10, 0.02)
  end

  -- Sloped striped canopy (dz = -0.75 per dv)
  for dv = 0, depth do
    local v = vWall + dv
    local z = zTop - math.floor(dv * 0.75)
    for u = u0, u1 do
      local stripe = math.floor((u - u0) / 3) % 2
      local inStripe = (u - u0) % 3
      local isRed = (stripe == 0)
      local col
      if dv == 0 then
        col = isRed and C.awning_red or C.paper_ivory
      elseif dv < depth then
        if isRed then
          col = (inStripe == 2) and C.terra_mid or C.awning_red
        else
          col = (inStripe == 2) and C.paper_edge or C.paper_cream
        end
      else
        -- Fuller scalloped vertical valance flap at front lip
        col = isRed and C.terra_shd or C.plaster_mid
      end
      local sx, sy = L.proj(ox, oy, u, v, z)
      local ribNx = (inStripe == 0) and -0.14 or ((inStripe == 2) and 0.14 or 0.0)
      L.px(img, sx, sy, col)
      L.px(img, sx, sy + 1, col)
      if dv < depth then
        L.npxPerturb(sx, sy,     vecAwning, ribNx, 0.08, 0.06)
        L.npxPerturb(sx, sy + 1, vecAwning, ribNx, 0.04, 0.06)
      else
        -- Vertical valance flap + deeper rounded scalloped hem
        L.npxPerturb(sx, sy,     L.VEC_WALL_SW, ribNx,  0.04, 0.14)
        L.npxPerturb(sx, sy + 1, L.VEC_WALL_SW, ribNx, -0.10, 0.12)
        if inStripe == 1 then
          L.px(img, sx, sy + 2, isRed and C.terra_deep or C.plaster_shd)
          L.px(img, sx, sy + 3, C.ink)
          L.npxPerturb(sx, sy + 2, L.VEC_WALL_SW, 0.0, -0.22, 0.10)
          L.npxPerturb(sx, sy + 3, L.VEC_WALL_SW, 0.0, -0.32, 0.06)
        else
          L.px(img, sx, sy + 2, C.ink)
          L.npxPerturb(sx, sy + 2, L.VEC_WALL_SW, ribNx, -0.28, 0.06)
        end
      end
    end
  end

  -- Crisp dark top attachment seam and side edges
  for u = u0, u1 do
    local sx, sy = L.proj(ox, oy, u, vWall, zTop)
    L.px(img, sx, sy - 1, C.ink)
    L.npxPerturb(sx, sy - 1, L.VEC_WALL_SW, 0.0, 0.25, 0.08)
  end
  for dv = 0, depth do
    local z = zTop - math.floor(dv * 0.75)
    local sxL, syL = L.proj(ox, oy, u0, vWall + dv, z)
    local sxR, syR = L.proj(ox, oy, u1, vWall + dv, z)
    L.px(img, sxL - 1, syL, C.ink)
    L.px(img, sxR + 1, syR, C.ink)
    L.npxPerturb(sxL - 1, syL, vecAwning, -0.25, 0.0, 0.06)
    L.npxPerturb(sxR + 1, syR, vecAwning,  0.25, 0.0, 0.06)
  end
end

-- Crisp 3x5 uppercase pixel font for isometric fascia signage (e.g. "BAKERY")
local MINI_FONT = {
  B = { "110", "101", "110", "101", "110" },
  A = { "010", "101", "111", "101", "101" },
  K = { "101", "101", "110", "101", "101" },
  E = { "111", "100", "110", "100", "111" },
  R = { "110", "101", "111", "110", "101" },
  Y = { "101", "101", "010", "010", "010" },
}

-- Paint a wooden fascia signboard on SW wall with crisp 2:1 sheared pixel lettering
-- Plus twin subtle fascia lantern sconces casting a warm golden wash in _emit!
function L.drawSignboardSW(dayImg, emitImg, ox, oy, u0, v, zBot, text)
  local C = L.C
  local textW = #text * 4 - 1
  local pad = 2
  local boardW = textW + pad * 2
  local boardH = 9
  -- Cast 1px shadow directly below wooden signboard
  for du = 0, boardW - 1 do
    local sx, sy = L.proj(ox, oy, u0 + du, v, zBot - 1)
    L.px(dayImg, sx, sy, C.ink)
    L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, -0.24, 0.06)
  end
  -- Wooden fascia plaque with warm sunlit top lip, wood-grain planks & espresso frame
  for du = 0, boardW - 1 do
    for dz = 0, boardH - 1 do
      local sx, sy = L.proj(ox, oy, u0 + du, v, zBot + dz)
      local isOuter = (du == 0 or du == boardW - 1 or dz == 0 or dz == boardH - 1)
      if isOuter then
        L.px(dayImg, sx, sy, C.ink)
        local dny = (dz == boardH - 1) and 0.30 or ((dz == 0) and -0.28 or 0.0)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, dny, 0.14)
      elseif dz == boardH - 2 then
        L.px(dayImg, sx, sy, C.plaster_sun)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.18, 0.12)
      elseif dz == 1 then
        L.px(dayImg, sx, sy, C.ochre_mid)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, -0.14, 0.10)
      else
        local grain = (dz == 4 and (du % 5 == 0))
        L.px(dayImg, sx, sy, grain and C.ochre_mid or C.ochre_light)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.0, 0.12)
      end

      -- Warm golden lantern wash across signboard face in _emit (brightest near upper corners)
      if emitImg and not isOuter then
        local nearSconce = (dz >= boardH - 3) and (du <= 5 or du >= boardW - 6)
        local eCol
        if nearSconce then
          eCol = C.emit_core
        elseif dz >= boardH - 4 then
          eCol = C.emit_gold
        elseif dz >= 2 then
          eCol = C.emit_orange
        end
        if eCol then L.px(emitImg, sx, sy, eCol) end
      end
    end
  end

  -- Twin tiny warm brass fascia lamps perched above the signboard left & right corners
  for _, ldu in ipairs({ 2, boardW - 3 }) do
    local lx, ly = L.proj(ox, oy, u0 + ldu, v, zBot + boardH)
    L.px(dayImg, lx, ly - 1, C.ink)
    L.px(dayImg, lx, ly, C.amber)
    L.npxPerturb(lx, ly, L.VEC_WALL_SW, 0.0, 0.25, 0.25)
    if emitImg then
      L.px(emitImg, lx, ly, C.emit_core)
      L.px(emitImg, lx - 1, ly, C.emit_gold)
      L.px(emitImg, lx + 1, ly, C.emit_gold)
    end
  end

  -- Stamp razor-sharp sheared 3x5 letters centered vertically inside the 7px interior!
  for i = 1, #text do
    local ch = text:sub(i, i)
    local glyph = MINI_FONT[ch]
    if glyph then
      local gu0 = u0 + pad + (i - 1) * 4
      for row = 1, 5 do
        local line = glyph[row]
        for col = 1, 3 do
          if line:sub(col, col) == "1" then
            local sx, sy = L.proj(ox, oy, gu0 + col - 1, v, zBot + (7 - row))
            L.px(dayImg, sx, sy, C.ink_deep)
            L.npxPerturb(sx, sy, L.VEC_WALL_SW, 0.0, 0.06, 0.16)
            if emitImg then
              -- Keep dark letters crisp & unobstructed over warm night signboard wash
              L.px(emitImg, sx, sy, L.TRANSPARENT)
            end
          end
        end
      end
    end
  end
end

-- Draw an isometric wooden bread-basket crate overflowing with golden crusted loaves!
function L.drawBreadCrate(img, ox, oy, u0, v0, w, d, h)
  local C = L.C
  local u1, v1 = u0 + w, v0 + d
  -- SW crate slats (lit warm timber)
  L.paintWallSW(img, ox, oy, u0, u1, v1, 0, h, function(ur, zr)
    if ur == 0 or ur == w or zr == 0 or zr == h then return C.ink, 0.0, 0.0, 0.06 end
    if zr % 2 == 0 then
      return C.timber_mid, 0.0, -0.18, 0.02
    end
    return C.timber_warm, 0.0, 0.14, 0.06
  end)
  -- SE crate slats (shaded dark timber)
  L.paintWallSE(img, ox, oy, u1, v0, v1, 0, h, function(vr, zr)
    if vr == 0 or vr == d or zr == 0 or zr == h then return C.ink, 0.0, 0.0, 0.06 end
    if zr % 2 == 0 then
      return C.timber_dark, 0.0, -0.18, 0.02
    end
    return C.timber_mid, 0.0, 0.14, 0.06
  end)
  -- Plump golden crusted loaves mounded on top of the crate!
  for u = u0 + 1, u1 - 1 do
    for v = v0 + 1, v1 - 1 do
      local sx, sy = L.proj(ox, oy, u, v, h)
      local loafIdx = math.floor((u - u0) / 2)
      local isScore = ((u - u0) % 2 == 0) and ((v - v0) == 1)
      L.px(img, sx, sy - 2, C.ink)
      L.px(img, sx, sy - 1, isScore and C.plaster_sun or C.ochre_light)
      L.px(img, sx, sy, (loafIdx % 2 == 0) and C.ochre_mid or C.amber)
      L.npxPerturb(sx, sy - 2, L.VEC_TOP,  0.0,  0.18, 0.10)
      L.npxPerturb(sx, sy - 1, L.VEC_TOP, -0.12, 0.16, 0.16)
      L.npxPerturb(sx, sy,     L.VEC_TOP,  0.10, -0.14, 0.22)
    end
  end
  -- Flour-dusted crust highlight glint
  local hx, hy = L.proj(ox, oy, u0 + 2, v0 + 2, h + 1)
  L.px(img, hx, hy, C.paper_ivory)
  L.npxPerturb(hx, hy, L.VEC_TOP, -0.14, 0.20, 0.18)
end

-- Draw a plump miniature tied burlap flour sack tucked beside Bakery bread crates!
function L.drawFlourSack(img, ox, oy, uC, vC, zBase)
  local C = L.C
  local cx, cy = L.proj(ox, oy, uC, vC, zBase)
  -- Plump lower burlap belly (5px wide x 4px tall)
  for dy = -3, 0 do
    local halfW = (dy == -3) and 1 or 2
    for dx = -halfW, halfW do
      local col
      if dy == 0 then
        col = (dx <= 0) and C.stone_mid or C.stone_shade
      elseif dx < 0 then
        col = (dy == -2) and C.paper_edge or C.plaster_sun
      elseif dx == 0 then
        col = C.plaster_mid
      else
        col = C.plaster_shd
      end
      L.px(img, cx + dx, cy + dy, col)
      L.npx(cx + dx, cy + dy, dx * 0.36, (-dy - 1.2) * 0.28 + 0.18, 0.82)
    end
  end
  -- Twine tie neck (dy = -4) & pinched flour-sack top ears (dy = -5)
  L.px(img, cx - 1, cy - 4, C.timber_warm)
  L.px(img, cx,     cy - 4, C.timber_mid)
  L.px(img, cx + 1, cy - 4, C.timber_dark)
  L.px(img, cx - 1, cy - 5, C.plaster_sun)
  L.px(img, cx + 1, cy - 5, C.plaster_mid)
  L.npxCol(cx - 1, cy - 4, L.NORM_WALL_SW)
  L.npxCol(cx,     cy - 4, L.NORM_TOP)
  L.npxCol(cx + 1, cy - 4, L.NORM_WALL_SE)
  L.npxCol(cx - 1, cy - 5, L.NORM_TOP)
  L.npxCol(cx + 1, cy - 5, L.NORM_TOP)
  -- Crisp grounded contact rim beneath sack
  for dx = -2, 2 do
    L.px(img, cx + dx, cy + 1, C.ink)
    L.npxCol(cx + dx, cy + 1, L.NORM_TOP)
  end
end

-- Draw delicate creeping green ivy climbing the SW corner of a stone wall (Chapel!)
function L.drawClimbingIvySW(img, ox, oy, u0, v, z0, z1, seed)
  local C = L.C
  seed = seed or 521
  for z = z0, z1 do
    local t = (z - z0) / math.max(1, z1 - z0)
    local reach = math.max(1, math.floor((1.0 - t * 0.72) * 4.2 + 0.5))
    for du = 0, reach do
      local h = L.hash(du, z, seed) % 10
      -- Keep ivy organic, clustered near left edge and tapering upward into tendrils
      local threshold = (du == 0) and 8 or ((du == 1) and 6 or ((du == 2) and 4 or 2))
      if h < threshold then
        local sx, sy = L.proj(ox, oy, u0 + du, v, z)
        local col
        if h == 0 and du <= 2 then
          col = C.grass_sun
        elseif h <= 2 then
          col = C.grass_shade
        elseif h <= 5 then
          col = C.pine_mid
        else
          col = C.pine_deep
        end
        L.px(img, sx, sy, col)
        L.npxPerturb(sx, sy, L.VEC_WALL_SW, -0.10 + du * 0.06, 0.16, 0.22)
      end
    end
  end
end

-- Draw a plump storybook foliage puff cluster (upper-left lit + spherical normals + optional blossoms)
function L.drawFoliagePuff(img, cx, cy, rx, ry, seed, hasBlossoms)
  local C = L.C
  local x0, x1 = math.floor(cx - rx - 1), math.ceil(cx + rx + 1)
  local y0, y1 = math.floor(cy - ry - 1), math.ceil(cy + ry + 1)
  local painted = {}
  for y = y0, y1 do
    for x = x0, x1 do
      local dx = (x - cx) / rx
      local dy = (y - cy) / ry
      local jit = ((L.hash(math.floor(x / 2), math.floor(y / 2), seed or 61) % 100) / 100.0 - 0.5) * 0.24
      if dx * dx + dy * dy + jit <= 1.0 then
        local lit = -(dx * 0.55 + dy * 0.78) + jit * 0.5
        local col
        if lit > 0.52 then
          col = C.grass_tip
        elseif lit > 0.30 then
          col = C.grass_sun
        elseif lit > 0.04 then
          col = C.grass_mid
        elseif lit > -0.32 then
          col = C.pine_mid
        elseif lit > -0.62 then
          col = C.pine_shade
        else
          col = C.pine_deep
        end
        if hasBlossoms and lit > 0.10 and (L.hash(x, y, (seed or 61) + 99) % 13 == 0) then
          col = (lit > 0.35) and C.sakura_hi or C.sakura_light
        end
        L.px(img, x, y, col)
        local r2 = math.min(0.90, dx * dx + dy * dy)
        local nz = math.sqrt(math.max(0.10, 1.0 - r2))
        L.npx(x, y, dx * 0.82, (-dy * 0.82) + 0.24, nz)
        painted[x .. "," .. y] = true
      end
    end
  end
  -- Selective local ink rim around the foliage puff
  for key, _ in pairs(painted) do
    local x, y = key:match("^(-?%d+),(-?%d+)$")
    x, y = tonumber(x), tonumber(y)
    for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
      local nx, ny = x + d[1], y + d[2]
      if not painted[nx .. "," .. ny] then
        L.px(img, nx, ny, C.ink)
      end
    end
  end
end

-- Draw a lush manicured isometric box hedge along a SE wall with tiny pink blooms!
function L.drawHedgeSE(img, ox, oy, u0, v0, v1, depth, height, hasBlooms)
  local C = L.C
  local u1 = u0 + depth
  for v = v0, v1 do
    for u = u0, u1 do
      local sx, sy0 = L.proj(ox, oy, u, v, 0)
      local hv = L.hash(math.floor(u / 2), math.floor(v / 2), 181) % 4
      local hTop = height + ((hv == 0) and 1 or 0)
      for z = 0, hTop do
        local sy = sy0 - z
        local col
        local isTop = (z == hTop)
        if isTop then
          if u == u0 and hv <= 1 then
            col = C.grass_tip
          elseif u == u0 then
            col = C.grass_sun
          else
            col = C.grass_mid
          end
        elseif z == hTop - 1 then
          col = (u == u1) and C.pine_mid or C.grass_mid
        elseif z == 0 then
          col = C.pine_deep
        else
          col = (hv == 1 or hv == 3) and C.pine_shade or C.pine_mid
        end

        -- Charming tiny sakura pink blooms dotted organically across sunlit top & upper face!
        if hasBlooms and (z >= hTop - 1) then
          local hb = L.hash(u * 3 + z, v, 541) % 11
          if hb == 0 then
            col = isTop and C.sakura_hi or C.sakura_light
          elseif hb == 5 and isTop then
            col = C.sakura_mid
          end
        end

        L.px(img, sx, sy, col)
        if isTop then
          L.npxPerturb(sx, sy, L.VEC_TOP, (u - u0) * 0.16, 0.10, 0.14)
        else
          L.npxPerturb(sx, sy, L.VEC_WALL_SE, 0.08, (z / math.max(1, hTop) - 0.5) * 0.25, 0.14)
        end
      end
    end
  end
  -- Crisp espresso bottom & outer contact edge
  for v = v0, v1 do
    local sx, sy = L.proj(ox, oy, u1, v, 0)
    L.px(img, sx, sy + 1, C.ink)
    L.npxCol(sx, sy + 1, L.NORM_TOP)
  end
end

-- ============================================================================
-- Chapel Rooftop Belfry Cupola with Sunlit Golden Hanging Bell
-- ============================================================================

function L.drawBelfryCupola(dayImg, emitImg, ox, oy, uC, vC, zBase)
  local C = L.C
  local hw = 4
  local u0, u1 = uC - hw, uC + hw
  local v0, v1 = vC - hw, vC + hw
  local zPlinth = zBase + 3
  local zEave   = zBase + 13
  local zPeak   = zEave + 9

  -- Belfry stone plinth collar straddling the roof ridge
  L.paintWallSW(dayImg, ox, oy, u0, u1, v1, zBase, zPlinth, function(ur, zr)
    if ur == 0 or ur == hw * 2 or zr == zPlinth - zBase then return C.ink, 0.0, 0.10, 0.06 end
    if zr == zPlinth - zBase - 1 then return C.stone_crown, 0.0, 0.24, 0.06 end
    return (ur % 3 == 0 and zr == 1) and C.stone_light or C.stone_sun, 0.0, 0.0, 0.04
  end)
  L.paintWallSE(dayImg, ox, oy, u1, v0, v1, zBase, zPlinth, function(vr, zr)
    if vr == 0 or vr == hw * 2 or zr == zPlinth - zBase then return C.ink, 0.0, 0.10, 0.06 end
    if zr == zPlinth - zBase - 1 then return C.stone_sun, 0.0, 0.24, 0.04 end
    return (vr % 3 == 0 and zr == 1) and C.stone_mid or C.stone_light, 0.0, 0.0, 0.04
  end)

  -- Open belfry chamber (SW lit stone pillars + shadowed arch + sunlit golden bell!)
  L.paintWallSW(dayImg, ox, oy, u0, u1, v1, zPlinth + 1, zEave, function(ur, zr)
    local isPillar = (ur <= 1 or ur >= hw * 2 - 1 or zr >= (zEave - zPlinth - 2))
    if ur == 0 or ur == hw * 2 or zr == (zEave - zPlinth - 1) then return C.ink, 0.0, 0.0, 0.08 end
    if isPillar then
      return (zr == zEave - zPlinth - 2) and C.stone_crown or C.stone_sun, 0.0, 0.04, 0.08
    end
    local dx = math.abs(ur - hw)
    if zr == 6 and dx == 0 then
      return C.timber_warm, 0.0, 0.12, 0.06 -- wooden bell yoke
    elseif zr >= 3 and zr <= 5 and dx <= 1 then
      if ur == hw - 1 and zr == 5 then return C.plaster_sun, -0.25, 0.22, 0.28 end -- sunlit bell glint!
      return (ur < hw) and C.ochre_light or C.ochre_mid, (ur - hw) * 0.22, 0.08, 0.22
    elseif zr == 2 and dx <= 2 then
      return (ur <= hw) and C.ochre_light or C.timber_warm, (ur - hw) * 0.20, -0.10, 0.22
    elseif zr == 1 and dx == 0 then
      return C.amber, 0.0, -0.12, 0.20 -- bell clapper
    end
    return C.ink_deep, 0.0, 0.0, -0.05
  end)

  -- Open belfry chamber SE face (shaded pillars + open arch showing golden bell glint)
  L.paintWallSE(dayImg, ox, oy, u1, v0, v1, zPlinth + 1, zEave, function(vr, zr)
    local isPillar = (vr <= 1 or vr >= hw * 2 - 1 or zr >= (zEave - zPlinth - 2))
    if vr == 0 or vr == hw * 2 or zr == (zEave - zPlinth - 1) then return C.ink, 0.0, 0.0, 0.08 end
    if isPillar then return C.stone_light, 0.0, 0.04, 0.06 end
    local dx = math.abs(vr - hw)
    if zr >= 3 and zr <= 5 and dx <= 1 then
      return (vr <= hw) and C.ochre_light or C.ochre_mid, (vr - hw) * 0.18, 0.08, 0.18
    elseif zr == 2 and dx <= 1 then
      return C.timber_warm, 0.0, -0.08, 0.18
    end
    return C.ink_deep, 0.0, 0.0, -0.05
  end)

  -- Warm night lantern glow illuminating the golden bell in _emit
  if emitImg then
    local bx, by = L.proj(ox, oy, uC, v1, zPlinth + 4)
    L.px(emitImg, bx - 1, by - 1, C.emit_core)
    L.px(emitImg, bx,     by,     C.emit_core)
    L.px(emitImg, bx - 1, by,     C.emit_gold)
    L.px(emitImg, bx + 1, by,     C.emit_gold)
    L.px(emitImg, bx,     by + 1, C.emit_orange)
    local bx2, by2 = L.proj(ox, oy, u1, vC, zPlinth + 4)
    L.px(emitImg, bx2, by2,     C.emit_gold)
    L.px(emitImg, bx2, by2 + 1, C.emit_orange)
  end

  -- Zero-gap pyramidal slate-brown shingled cupola roof with crisp sunlit corner hip
  local rBase = hw + 2
  local capH = zPeak - zEave
  for dz = 0, capH do
    local t = dz / capH
    local rad = math.max(0, math.floor(rBase * (1.0 - t) + 0.35))
    local z = zEave + dz
    for u = uC - rad, uC + rad do
      for v = vC - rad, vC + rad do
        if u == uC + rad or v == vC + rad or rad == 0 then
          local sx, sy = L.proj(ox, oy, u, v, z)
          local isSW = (v == vC + rad) and (u < uC + rad)
          local isCornerHip = (u == uC + rad and v == vC + rad)
          local hs = L.hash(u + dz, v + dz, 613) % 5
          local col
          if dz == 0 then
            col = C.ink
          elseif rad == 0 then
            col = C.stone_sun
          elseif isCornerHip then
            col = (dz % 2 == 0) and C.stone_mid or C.slate_light
          elseif isSW then
            if dz == 1 and u == uC - rad + 2 then
              col = C.grass_ao -- tiny touch of cupola eave moss
            else
              col = ((dz % 2) == 0 or hs == 0) and C.slate_light or C.slate_mid
            end
          else
            col = ((dz % 2) == 0 and hs ~= 0) and C.slate_mid or C.slate_dark
          end
          L.px(dayImg, sx, sy, col)
          local nVec = isCornerHip and L.VEC_TOP or (isSW and L.VEC_ROOF_SW or L.VEC_ROOF_SE)
          L.npxPerturb(sx, sy, nVec, 0.0, ((dz % 2) == 0) and 0.10 or -0.10, 0.06)
          if dz > 0 then
            L.px(dayImg, sx, sy + 1, col)
            L.npxPerturb(sx, sy + 1, nVec, 0.0, -0.14, 0.06)
          end
        end
      end
    end
  end

  -- Sunlit golden finial spire nub
  local fx, fy = L.proj(ox, oy, uC, vC, zPeak + 1)
  L.px(dayImg, fx, fy,     C.ochre_light)
  L.px(dayImg, fx, fy - 1, C.plaster_sun)
  L.px(dayImg, fx, fy - 2, C.ochre_mid)
  L.px(dayImg, fx, fy - 3, C.ink)
  L.npxCol(fx, fy,     L.NORM_TOP)
  L.npxCol(fx, fy - 1, L.NORM_TOP)
  L.npxCol(fx, fy - 2, L.NORM_TOP)
  L.npxCol(fx, fy - 3, L.NORM_TOP)
end

-- ============================================================================
-- Tapered Octagonal Wooden Windmill Tower Slice Helper (With Faceted Normals!)
-- ============================================================================

-- Draw a tapered octagonal prism slice-by-slice in exact 2:1 iso.
-- shader(dx, dy, rx, ry, z) -> col [, nx, ny, nz]
-- If nx/ny/nz are returned, writes them directly to L.N; otherwise computes smooth octagonal normal!
function L.drawOctagonSlice(img, cx, cyBase, z, rx, ry, shader)
  local x0, x1 = math.floor(-rx - 0.5), math.ceil(rx + 0.5)
  local y0, y1 = math.floor(-ry - 0.5), math.ceil(ry + 0.5)
  for dy = y0, y1 do
    for dx = x0, x1 do
      local ax = math.abs(dx) / math.max(rx, 0.5)
      local ay = math.abs(dy) / math.max(ry, 0.5)
      if ax <= 1.0 and ay <= 1.0 and (ax + ay) <= 1.42 then
        local col, nx, ny, nz = shader(dx, dy, rx, ry, z)
        if col then
          local sx = cx + dx
          local sy = cyBase + dy - z
          L.px(img, sx, sy, col)
          if nx ~= nil then
            L.npx(sx, sy, nx, ny, nz)
          else
            -- Default smoothly faceted octagonal normal around the 8 faces
            local frac = math.max(-1.0, math.min(1.0, dx / math.max(rx, 1.0)))
            local fnx, fny, fnz
            if frac < -0.44 then
              fnx, fny, fnz = -0.78, 0.12, 0.61
            elseif frac < -0.06 then
              fnx, fny, fnz = -0.36, 0.12, 0.92
            elseif frac <= 0.06 then
              fnx, fny, fnz =  0.00, 0.12, 0.99
            elseif frac <= 0.44 then
              fnx, fny, fnz =  0.36, 0.12, 0.92
            else
              fnx, fny, fnz =  0.78, 0.12, 0.61
            end
            L.npx(sx, sy, fnx, fny, fnz)
          end
        end
      end
    end
  end
end

-- ============================================================================
-- Parametric 3D Curved Pale Limestone Arched Footbridge (Both Orientations!)
-- Smooth Arch Camber (Zero Sawtooth Spikes!), Voussoir Stones, Abutment Moss & Sculptural Normals!
-- ============================================================================

-- orientation = "SW_NE" (spans across NW-SE river) or "NW_SE" (90-deg rotated)
-- cx, cy = center of bridge base on canvas (for 96x64 anchor (48, 46), pass cx=48, cy=31)
function L.drawArchedBridge(dayImg, emitImg, cx, cy, orientation)
  local C = L.C
  local isSWNE = (orientation ~= "NW_SE")

  local Smax = 21
  local Wmax = 9

  -- Continuous screen projection prevents 1px floor-quantization sawtooth spikes along the arch top!
  local function projBridgeContinuous(s, w, zFloat)
    local u, v
    if isSWNE then
      u = w
      v = s
    else
      u = s
      v = w
    end
    local sx = cx + (u - v)
    local sy = cy + math.floor((u + v) * 0.5 - zFloat + 0.5)
    return sx, sy, u, v
  end

  local function deckZF(s)
    local t = s / Smax
    return 1.0 + 10.5 * math.max(0.0, 1.0 - t * t)
  end

  -- Exact analytic derivative dz/ds of the bridge arch camber for true curved tangent normals!
  local function deckSlope(s)
    return -21.0 * s / (Smax * Smax)
  end

  local function archVoidTopF(s)
    local halfOpen = 12.5
    if math.abs(s) >= halfOpen then return -1.0 end
    local t = s / halfOpen
    return 9.4 * math.sqrt(math.max(0.0, 1.0 - t * t))
  end

  -- Front wall normal depends on bridge orientation:
  --   SW_NE: front visible parapet/spandrel faces SE (+X, +Z)
  --   NW_SE: front visible parapet/spandrel faces SW (-X, +Z)
  local frontWallVec = isSWNE and L.VEC_WALL_SE or L.VEC_WALL_SW
  local endWallVec   = isSWNE and L.VEC_WALL_SW or L.VEC_WALL_SE
  -- Sign for tilting horizontal deck normal along arch camber in screen +X
  --   SW_NE: +s goes screen-left (-X), so slope < 0 (s>0) tilts normal left (-X) -> sign = +1
  --   NW_SE: +s goes screen-right (+X), so slope < 0 (s>0) tilts normal right (+X) -> sign = -1
  local archXSign = isSWNE and 1.0 or -1.0

  -- Painter's order strictly back-to-front (ascending u + v = s + w)
  local minSum, maxSum = -Smax - Wmax, Smax + Wmax

  for sumUV = minSum, maxSum do
    for s = -Smax, Smax do
      local w = sumUV - s
      if w >= -Wmax and w <= Wmax then
        local zDeckF = deckZF(s)
        local zVoidF = archVoidTopF(s)
        local slope  = deckSlope(s)

        local isParapet   = (math.abs(w) >= Wmax - 1)
        local isEndPost   = isParapet and (math.abs(s) >= Smax - 2)
        local isFrontFace = (w == Wmax)
        local isBackFace  = (w == -Wmax)
        local isEndFace   = (math.abs(s) == Smax)

        local zTopF = zDeckF
        if isEndPost then
          zTopF = zDeckF + 6.0
        elseif isParapet then
          zTopF = zDeckF + 5.0
        end
        local zBotF = (zVoidF >= 0.0) and (zVoidF + 0.8) or 0.0

        local sx, syTop, u, v = projBridgeContinuous(s, w, zTopF)
        local _,  syBot       = projBridgeContinuous(s, w, zBotF)
        if syBot < syTop then syBot = syTop end

        -- Paint contiguous vertical column from syBot (bottom) up to syTop (top)
        for sy = syBot, syTop, -1 do
          -- Exact floating height z above waterline at this screen pixel
          local z = (cy + (u + v) * 0.5) - sy
          local col
          local nx, ny, nz

          if sy == syTop then
            -- CURVED TOP SURFACES (smooth arch tangent normal tilting with parabolic camber!)
            local camNx = archXSign * slope * 0.45
            local camNy = 0.78
            local camNz = 0.62

            if isEndPost then
              local isPeak = (math.abs(s) == Smax - 1 and math.abs(w) == Wmax - 1)
              col = isPeak and C.paper_ivory or C.stone_crown
              nx, ny, nz = 0.0, 0.84, 0.54
            elseif isParapet then
              -- Weathered limestone parapet coping blocks with subtle tone variation
              local blk = math.floor((s + 30) / 5)
              local joint = ((s + 30) % 5 == 0)
              local hv = L.hash(blk, w + 10, 263) % 4
              if joint then
                col = C.stone_mid
                nx, ny, nz = camNx, camNy - 0.16, camNz + 0.04
              elseif hv == 0 then
                col = C.paper_edge
                nx, ny, nz = camNx, camNy + 0.08, camNz
              elseif hv <= 2 then
                col = C.stone_crown
                nx, ny, nz = camNx, camNy, camNz
              else
                col = C.stone_sun
                nx, ny, nz = camNx, camNy - 0.04, camNz
              end
            else
              -- Worn curved cobblestone walking deck (brighter worn stones along central path!)
              local row = math.floor((s + 30) / 3)
              local off = (row % 2) * 2
              local cw  = (w + 20 + off) % 4
              local cs  = (s + 30) % 3
              local hv  = L.hash(row, math.floor((w + 20 + off) / 4), 251) % 6
              local isCenterPath = (math.abs(w) <= 3)
              if cs == 0 or cw == 0 then
                col = C.stone_mid
                nx, ny, nz = camNx, camNy - 0.18, camNz + 0.04
              elseif isCenterPath and hv <= 2 then
                col = (hv == 0) and C.paper_edge or C.stone_crown
                nx, ny, nz = camNx + (cw - 2) * 0.06, camNy + 0.08, camNz
              elseif hv <= 1 then
                col = C.stone_crown
                nx, ny, nz = camNx + (cw - 2) * 0.06, camNy + 0.04, camNz
              elseif hv <= 4 then
                col = C.stone_sun
                nx, ny, nz = camNx + (cw - 2) * 0.05, camNy, camNz
              else
                col = C.stone_light
                nx, ny, nz = camNx + (cw - 2) * 0.05, camNy - 0.05, camNz
              end
            end
          elseif isFrontFace then
            -- FRONT-VISIBLE ARCH SPANDREL, CURVED VOUSSOIR RING & PARAPET WALL
            local frontLit = not isSWNE
            local bx, by, bz = frontWallVec[1], frontWallVec[2], frontWallVec[3]
            local isKeystone = (zVoidF >= 0.0) and (math.abs(s) <= 1) and (z <= zVoidF + 3.2)
            local isVoussoir = (zVoidF >= 0.0) and (z <= zVoidF + 2.5)

            if isKeystone then
              -- Proud central arch keystone!
              local isEdge = (math.abs(s) == 1) and (z > zVoidF + 2.3)
              col = isEdge and C.stone_mortar or (frontLit and C.paper_edge or C.stone_crown)
              nx, ny, nz = bx, by + 0.14, bz + 0.16
            elseif isVoussoir then
              -- Individual radial curved voussoir arch stones along the arch ring!
              local vIdx = math.floor((s + 30) / 3)
              local isJoint = ((s + 30) % 3 == 0)
              local hv = L.hash(vIdx, 7, 271) % 4
              if isJoint then
                col = C.stone_mortar
                nx, ny, nz = bx, by - 0.16, bz - 0.04
              elseif hv == 0 then
                col = frontLit and C.stone_crown or C.stone_sun
                nx, ny, nz = bx + archXSign * (s / 14.0) * 0.14, by + 0.12, bz + 0.10
              elseif hv <= 2 then
                col = frontLit and C.stone_sun or C.stone_light
                nx, ny, nz = bx + archXSign * (s / 14.0) * 0.12, by + 0.06, bz + 0.08
              else
                col = frontLit and C.stone_light or C.stone_mid
                nx, ny, nz = bx + archXSign * (s / 14.0) * 0.10, by, bz + 0.06
              end
            elseif math.abs(z - zDeckF) < 0.65 then
              -- Crisp horizontal belt course molding separating arch spandrel from parapet
              col = C.stone_mortar
              nx, ny, nz = bx, by - 0.24, bz + 0.06
            elseif math.abs(z - (zDeckF + 1.0)) < 0.65 then
              col = frontLit and C.stone_crown or C.stone_sun
              nx, ny, nz = bx, by + 0.28, bz + 0.08
            elseif z > zDeckF + 1.4 then
              -- Weathered limestone parapet outer wall
              local blk = math.floor((s + 30) / 5)
              local joint = ((s + 30) % 5 == 0)
              local hv = L.hash(blk, math.floor(z / 2), 277) % 5
              if joint then
                col = C.stone_shade
                nx, ny, nz = bx, by - 0.12, bz - 0.04
              else
                if frontLit then
                  col = (hv == 0) and C.stone_crown or ((hv <= 3) and C.stone_sun or C.stone_light)
                else
                  col = (hv == 0) and C.stone_sun or ((hv <= 3) and C.stone_light or C.stone_mid)
                end
                nx, ny, nz = bx, by + 0.04, bz
              end
            else
              -- Lower spandrel & abutment dressed ashlar stones + tiny waterline moss specks!
              local row = math.floor(z / 2)
              local off = (row % 2) * 2
              local blk = math.floor((s + 30 + off) / 5)
              local joint = ((s + 30 + off) % 5 == 0) or (math.floor(z) % 2 == 0 and L.hash(s, row, 257) % 3 == 0)
              local hm = L.hash(s, math.floor(z), 283) % 9
              -- Delicate moss specks tucked near the lower damp river abutments (|s| >= 13, z <= 2.5)
              if math.abs(s) >= 13 and z <= 2.5 and hm <= 1 then
                col = (hm == 0) and C.grass_ao or C.pine_mid
                nx, ny, nz = bx, by + 0.16, bz + 0.14
              elseif joint then
                col = C.stone_mortar
                nx, ny, nz = bx, by - 0.16, bz - 0.04
              else
                local hv = L.hash(blk, row, 281) % 4
                if frontLit then
                  col = (hv == 0) and C.stone_sun or ((hv <= 2) and C.stone_light or C.stone_mid)
                else
                  col = (hv == 0) and C.stone_light or ((hv <= 2) and C.stone_mid or C.stone_shade)
                end
                nx, ny, nz = bx, by + 0.06, bz
              end
            end
          elseif isEndFace then
            -- Abutment side faces (SW end lit, NE end hidden)
            local endLit = isSWNE and (s == Smax) or ((not isSWNE) and (s == -Smax))
            local ex, ey, ez = endWallVec[1], endWallVec[2], endWallVec[3]
            if sy == syTop + 1 then
              col = endLit and C.stone_sun or C.stone_light
              nx, ny, nz = ex, ey + 0.16, ez
            elseif z <= 1.5 and L.hash(w, math.floor(z), 293) % 5 == 0 then
              col = endLit and C.grass_shade or C.grass_ao
              nx, ny, nz = ex, ey + 0.14, ez + 0.10
            else
              col = endLit and C.stone_light or C.stone_mid
              nx, ny, nz = ex, ey, ez
            end
          elseif isBackFace or (w == -Wmax + 1 and z > zDeckF) then
            -- Inner face of the FAR parapet (faces forward toward camera!)
            local innerLit = not isSWNE
            local bx, by, bz = frontWallVec[1], frontWallVec[2], frontWallVec[3]
            if sy == syTop + 1 then
              col = innerLit and C.stone_sun or C.stone_light
            else
              local joint = ((s + 30) % 5 == 0)
              col = joint and C.stone_shade or (innerLit and C.stone_light or C.stone_mid)
            end
            nx, ny, nz = bx, by, bz
          else
            -- Recessed dark-facing underside barrel vault peeking beneath the stone arch!
            if zVoidF >= 0.0 and z <= zVoidF + 2.4 then
              col = (z <= zVoidF + 1.4) and C.stone_mortar or C.stone_shade
            else
              col = C.stone_shade
            end
            -- Concave underside vault normal pointing DOWNWARD (-Y) so top sunlight leaves vault recessed!
            nx = -archXSign * (s / 13.0) * 0.42
            ny = -0.58
            nz =  0.58
          end

          L.px(dayImg, sx, sy, col)
          L.npx(sx, sy, nx, ny, nz)
        end
      end
    end
  end

  -- Crisp dark ink definition along inner underside arch lip + interior deck/parapet shadow seam
  for s = -Smax, Smax do
    local zVoidF = archVoidTopF(s)
    if zVoidF >= 0.0 then
      local sx, sy = projBridgeContinuous(s, Wmax, zVoidF + 0.8)
      L.px(dayImg, sx, sy + 1, C.ink)
      L.npx(sx, sy + 1, -archXSign * (s / 14.0) * 0.35, -0.55, 0.60)
    end
    local zDF = deckZF(s)
    local sxI, syI = projBridgeContinuous(s, -Wmax + 2, zDF)
    L.px(dayImg, sxI, syI, C.stone_shade)
  end

  -- Warm night stone-post lantern glow on the 4 corner bollards + gentle arch keystone bounce!
  if emitImg then
    local posts = {
      { -Smax + 1, -Wmax + 1 },
      { -Smax + 1,  Wmax - 1 },
      {  Smax - 1, -Wmax + 1 },
      {  Smax - 1,  Wmax - 1 },
    }
    for _, pt in ipairs(posts) do
      local ps, pw = pt[1], pt[2]
      local zP = deckZF(ps) + 6.0
      local lx, ly = projBridgeContinuous(ps, pw, zP)
      -- Crisp miniature stone lantern housing perched on each bridge corner bollard
      L.px(dayImg, lx, ly - 1, C.amber)
      L.px(dayImg, lx, ly - 2, C.ink)
      L.npx(lx, ly - 1, 0.0, 0.35, 0.94)
      L.npxCol(lx, ly - 2, L.NORM_TOP)

      L.px(emitImg, lx,     ly - 1, C.emit_core)
      L.px(emitImg, lx - 1, ly - 1, C.emit_gold)
      L.px(emitImg, lx + 1, ly - 1, C.emit_gold)
      L.px(emitImg, lx,     ly,     C.emit_orange)
      L.px(emitImg, lx - 1, ly,     C.emit_orange)
      L.px(emitImg, lx + 1, ly,     C.emit_orange)
    end
    -- Subtle warm water-reflected lantern bounce along the inner arch keystone
    for s = -3, 3 do
      local zVF = archVoidTopF(s)
      if zVF >= 0.0 then
        local bx, by = projBridgeContinuous(s, Wmax, zVF + 0.8)
        L.px(emitImg, bx, by, (math.abs(s) <= 1) and C.emit_gold or C.emit_orange)
      end
    end
  end
end

return L
