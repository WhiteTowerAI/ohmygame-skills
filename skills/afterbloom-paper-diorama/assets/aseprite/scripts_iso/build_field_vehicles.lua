-- Field vehicles, foot at (16,24).
--      Cols 0..7 = 4 iso 2:1 directions x 2 frames (0=base, 1=1px chassis bob + rotated spokes):
--        0-1: SE (+gx, down-right) | 2-3: SW (+gz, down-left)
--        4-5: NE (-gz, up-right)   | 6-7: NW (-gx, up-left)
--      & aseprite/iso/vehicles_field_era14.aseprite
--      256 x 140 (8 cols x 5 rows of 32x28 px cells; same 8-col direction/frame layout)
--      Rows 0..4:
--        Row 0: Sweeper Era II-III - Wooden Leaf Handcart (oak/wicker leaf bin + upright birch broom + sweeper)
--        Row 1: Sweeper Era IV     - Compact Electric Street Sweeper (cream & sage rotary brushes + lamp _emit)
--        Row 2: Field Era I-II     - Timber Wheelbarrow (oak barrow heaped with lumber/stone/crates + worker)
--        Row 3: Field Era III      - Covered Guild Delivery / Ore Cart (canvas-arched timber cart + brass lanterns _emit)
--        Row 4: Field Era IV       - Electric Utility & Freight Cart (solarpunk flatbed + crates/tool rack + lamp _emit)
local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local aseDir = app.fs.joinPath(root, "aseprite", "iso")
local sprDir = app.fs.joinPath(root, "godot", "assets", "iso", "sprites")
local fxDir  = app.fs.joinPath(root, "godot", "assets", "iso", "fx")

app.fs.makeAllDirectories(aseDir)
app.fs.makeAllDirectories(sprDir)
app.fs.makeAllDirectories(fxDir)

-- ============================================================================
-- Helper: Export single layer cleanly as PNG (palette-locked or raw normal)
-- ============================================================================
local function exportRawImagePng(img, outPath, attachPalette)
  local tmp = Sprite(img.width, img.height, ColorMode.RGB)
  if attachPalette and L.GPL_PATH then
    tmp:loadPalette(L.GPL_PATH)
  end
  local cel = tmp.layers[1]:cel(1)
  if not cel then cel = tmp:newCel(tmp.layers[1], 1) end
  cel.image:clear(L.TRANSPARENT)
  cel.image:drawImage(img, Point(0, 0))
  app.fs.makeAllDirectories(app.fs.filePath(outPath))
  tmp:saveCopyAs(outPath)
  tmp:close()
end

-- ============================================================================
-- 3D-to-2:1 Isometric Micro-Voxel Vehicle Studio (32x28 cell buffer)
--
-- Coordinate convention (matching iso_grid_math.gd):
--   World iso (u, v, z):
--     +u = SE (down-right:  sx +1, sy +0.5)
--     +v = SW (down-left:   sx -1, sy +0.5)
--     +z = UP (vertical:    sy -1)
--   Screen projection inside 32x28 cell:
--     sx = cx + (u - v)
--     sy = cy + math.floor((u + v) / 2) - z
--   Local vehicle frame (f = forward, l = right-lateral, z = height):
--     dir 0 (SE): u = +f, v = +l  (front = SE shaded,  right = SW sunlit)
--     dir 1 (SW): u = -l, v = +f  (front = SW sunlit,  left  = SE shaded)
--     dir 2 (NE): u = +l, v = -f  (back  = SW sunlit,  right = SE shaded)
--     dir 3 (NW): u = -f, v = -l  (back  = SE shaded,  left  = SW sunlit)
-- ============================================================================

local CELL_W, CELL_H = 32, 28
local BASE_CX, BASE_CY = 16, 21

local VEC_TOP = {  0.00,  0.80, 0.60 }
local VEC_SW  = { -0.64,  0.08, 0.76 }
local VEC_SE  = {  0.64,  0.08, 0.76 }

local function localToWorld(dir, f, l)
  if dir == 0 then      -- SE (+gx)
    return f, l
  elseif dir == 1 then  -- SW (+gz)
    return -l, f
  elseif dir == 2 then  -- NE (-gz)
    return l, -f
  else                  -- NW (-gx)
    return -f, -l
  end
end

-- Returns which local face sits on the sunlit SW side (+v) and shaded SE side (+u)
local function dirFaceNames(dir)
  if dir == 0 then      -- SE
    return "right", "front"
  elseif dir == 1 then  -- SW
    return "front", "left"
  elseif dir == 2 then  -- NE
    return "back", "right"
  else                  -- NW
    return "left", "back"
  end
end

local function newCellBuf(dir, frameIdx, cx, cy)
  return {
    dir = dir,
    frame = frameIdx, -- 0 or 1
    cx = cx or BASE_CX,
    cy = cy or BASE_CY,
    col = {},
    norm = {},
    emit = {},
    depth = {},
  }
end

local function cellIdx(x, y)
  return y * CELL_W + x
end

local function plotWorld(buf, u, v, z, col, nx, ny, nz, emitCol, depthBias)
  if not col then return end
  local ui = math.floor(u + 0.5)
  local vi = math.floor(v + 0.5)
  local zi = math.floor(z + 0.5)
  local sx = buf.cx + (ui - vi)
  local sy = buf.cy + math.floor((ui + vi) / 2) - zi
  -- Keep 1px margin around cell border so 1px ink outline stays inside [0..31, 0..27]
  -- Wait: keep pixels strictly inside [1..30, 1..26] so outline sits inside [0..31, 0..27],
  -- actually keeping art inside [2..29, 2..25] guarantees outline stays inside [1..30, 1..26] (zero cell edge touch!).
  if sx < 2 or sx > CELL_W - 3 or sy < 2 or sy > CELL_H - 3 then return end
  local d = (u + v) + z * 1.02 + (depthBias or 0.0)
  local k = cellIdx(sx, sy)
  if buf.depth[k] == nil or d >= buf.depth[k] then
    buf.depth[k] = d
    buf.col[k] = col
    buf.norm[k] = L.packNormal(nx or 0.0, ny or 0.25, nz or 0.94)
    if emitCol then
      buf.emit[k] = emitCol
    end
  end
end

local function plotLocal(buf, f, l, z, col, nx, ny, nz, emitCol, depthBias)
  local u, v = localToWorld(buf.dir, f, l)
  plotWorld(buf, u, v, z, col, nx, ny, nz, emitCol, depthBias)
end

-- Add purely emissive soft halo pixel inside cell (never overwrites albedo)
local function plotEmitOnly(buf, f, l, z, emitCol, dxPx, dyPx)
  if not emitCol then return end
  local u, v = localToWorld(buf.dir, f, l)
  local ui = math.floor(u + 0.5)
  local vi = math.floor(v + 0.5)
  local zi = math.floor(z + 0.5)
  local sx = buf.cx + (ui - vi) + (dxPx or 0)
  local sy = buf.cy + math.floor((ui + vi) / 2) - zi + (dyPx or 0)
  if sx < 1 or sx > CELL_W - 2 or sy < 1 or sy > CELL_H - 2 then return end
  local k = cellIdx(sx, sy)
  if not buf.emit[k] then
    buf.emit[k] = emitCol
  end
end

-- Transform a local normal (nf along +fwd, nl along +lat, nz along +up) into screen tangent space!
local function localNormToScreen(dir, nf, nl, nz)
  local nu, nv = localToWorld(dir, nf, nl)
  -- +u projects to (+0.70, -0.30y, +0.64z), +v projects to (-0.70, -0.30y, +0.64z)
  local sx = (nu - nv) * 0.65
  local sy = nz * 0.80 - (nu + nv) * 0.10
  local sz = 0.62 + (nu + nv) * 0.35
  if sz < 0.18 then sz = 0.18 end
  return sx, sy, sz
end

-- Plot a crisp 2:1 isometric 3D box in local vehicle coordinates!
-- shader(face, isLit, s, t, sLen, tLen, f, l, z) -> col [, emitCol, dnx, dny, dnz]
--   face in {"top", "front", "back", "left", "right"}
--   For "top": s = f - f0 (0..fLen), t = l - l0 (0..lLen)
--   For "front"/"back": s = l - l0 (0..lLen), t = z - z0 (0..zLen)
--   For "left"/"right": s = f - f0 (0..fLen), t = z - z0 (0..zLen)
local function drawIsoBox(buf, f0, f1, l0, l1, z0, z1, shader)
  local u0, v0 = localToWorld(buf.dir, f0, l0)
  local u1, v1 = localToWorld(buf.dir, f1, l1)
  if u0 > u1 then u0, u1 = u1, u0 end
  if v0 > v1 then v0, v1 = v1, v0 end

  local fLen = math.max(1, f1 - f0)
  local lLen = math.max(1, l1 - l0)
  local zLen = math.max(1, z1 - z0)
  local swFace, seFace = dirFaceNames(buf.dir)

  -- Helper: recover local (f, l) from world (u, v)
  local function worldToLocal(u, v)
    if buf.dir == 0 then return u, v
    elseif buf.dir == 1 then return v, -u
    elseif buf.dir == 2 then return -v, u
    else return -u, -v end
  end

  -- 1) Sunlit SW visible face (v = v1)
  if z1 >= z0 then
    for u = u0, u1 do
      local f, l = worldToLocal(u, v1)
      local s = (swFace == "front" or swFace == "back") and (l - l0) or (f - f0)
      local sLen = (swFace == "front" or swFace == "back") and lLen or fLen
      for z = z0, z1 do
        local col, emitCol, dnx, dny, dnz = shader(swFace, true, s, z - z0, sLen, zLen, f, l, z)
        if col then
          plotWorld(buf, u, v1, z, col, VEC_SW[1] + (dnx or 0), VEC_SW[2] + (dny or 0), VEC_SW[3] + (dnz or 0), emitCol, 0.0)
        end
      end
    end

    -- 2) Cool-shaded SE visible face (u = u1)
    for v = v0, v1 do
      local f, l = worldToLocal(u1, v)
      local s = (seFace == "front" or seFace == "back") and (l - l0) or (f - f0)
      local sLen = (seFace == "front" or seFace == "back") and lLen or fLen
      for z = z0, z1 do
        local col, emitCol, dnx, dny, dnz = shader(seFace, false, s, z - z0, sLen, zLen, f, l, z)
        if col then
          -- Front corner seam (u=u1, v=v1): SW sunlit edge cleanly keeps tiny +0.02 priority for crisp highlight line
          local bias = (v == v1) and -0.02 or 0.0
          plotWorld(buf, u1, v, z, col, VEC_SE[1] + (dnx or 0), VEC_SE[2] + (dny or 0), VEC_SE[3] + (dnz or 0), emitCol, bias)
        end
      end
    end
  end

  -- 3) Top face (z = z1)
  for u = u0, u1 do
    for v = v0, v1 do
      local f, l = worldToLocal(u, v)
      local col, emitCol, dnx, dny, dnz = shader("top", true, f - f0, l - l0, fLen, lLen, f, l, z1)
      if col then
        plotWorld(buf, u, v, z1, col, VEC_TOP[1] + (dnx or 0), VEC_TOP[2] + (dny or 0), VEC_TOP[3] + (dnz or 0), emitCol, 0.14)
      end
    end
  end
end

-- Simple uniform 3-tone box helper (topCol, swCol, seCol, optional rimCol)
local function drawSolidBox(buf, f0, f1, l0, l1, z0, z1, topCol, swCol, seCol, topRimCol)
  drawIsoBox(buf, f0, f1, l0, l1, z0, z1, function(face, isLit, s, t, sLen, tLen, f, l, z)
    if face == "top" then
      if topRimCol and (f == f0 or f == f1 or l == l0 or l == l1) then
        return topRimCol
      end
      return topCol
    end
    return isLit and swCol or seCol
  end)
end

-- Draw a 2:1 isometric skewed wheel in the (f, z) plane at lateral lC!
-- thicknessDir = -1 for right wheels (thick inward toward 0), +1 for left wheels (thick inward toward 0)
local function drawWheel(buf, fC, lC, zC, radius, tireCol, rimCol, spokeCol, hubCol, thickDir)
  thickDir = thickDir or (lC > 0 and -1 or (lC < 0 and 1 or 0))
  local rInt = math.ceil(radius)
  local rotPhase = buf.frame % 2 -- 0: + spokes, 1: x spokes
  local lSign = (lC >= 0) and 1 or -1
  local nOuterX, nOuterY, nOuterZ = localNormToScreen(buf.dir, 0, lSign, 0.12)

  for step = 0, (thickDir == 0 and 0 or 1) do
    local l = lC + step * thickDir
    local isOuter = (step == 0)
    for df = -rInt, rInt do
      for dz = -rInt, rInt do
        local dist = math.sqrt(df * df + dz * dz)
        if dist <= radius + 0.18 then
          local col
          if not isOuter then
            col = C.ink_deep
          elseif dist >= radius - 0.85 then
            -- Tire rim (slight top highlight for 3D roundness)
            col = (dz > 0 and df < 1) and (rimCol or tireCol) or tireCol
          elseif dist <= 0.95 then
            col = hubCol or C.ochre_light
          else
            -- Spoke / hubcap pattern rotates visibly between Frame 0 and Frame 1!
            local isSpoke
            if rotPhase == 0 then
              isSpoke = (df == 0 or dz == 0)
            else
              isSpoke = (math.abs(df) == math.abs(dz))
            end
            if isSpoke then
              col = spokeCol or C.ochre_mid
            else
              col = nil -- open spoked gap so wheels read airy & vintage! (or solid hub if solid)
            end
          end
          if col then
            local nx = nOuterX + (df / math.max(1, radius)) * 0.25
            local ny = nOuterY + (dz / math.max(1, radius)) * 0.30
            plotLocal(buf, fC + df, l, zC + dz, col, nx, ny, nOuterZ, nil, isOuter and 0.18 or 0.05)
          end
        end
      end
    end
  end
end

-- Draw a solid modern alloy/rubber tire (for Era IV electric vehicles)
local function drawModernTire(buf, fC, lC, zC, radius, hubCol, accentCol)
  local thickDir = (lC > 0 and -1 or (lC < 0 and 1 or 0))
  local rInt = math.ceil(radius)
  local rotPhase = buf.frame % 2
  local lSign = (lC >= 0) and 1 or -1
  local nOuterX, nOuterY, nOuterZ = localNormToScreen(buf.dir, 0, lSign, 0.12)

  for step = 0, (thickDir == 0 and 0 or 1) do
    local l = lC + step * thickDir
    local isOuter = (step == 0)
    for df = -rInt, rInt do
      for dz = -rInt, rInt do
        local dist = math.sqrt(df * df + dz * dz)
        if dist <= radius + 0.12 then
          local col
          if not isOuter then
            col = C.coal_deep
          elseif dist >= radius - 0.80 then
            col = (dz >= 1) and C.coal_mid or C.coal_deep
          else
            -- Spinning alloy hub sparkle
            local glint = (rotPhase == 0) and (df == 0 and dz >= 0) or (df == -1 and dz == 1)
            col = glint and (accentCol or C.steel_light) or (hubCol or C.steel_mid)
          end
          plotLocal(buf, fC + df, l, zC + dz, col, nOuterX, nOuterY + dz * 0.15, nOuterZ, nil, isOuter and 0.18 or 0.05)
        end
      end
    end
  end
end

-- Draw vertical cylinder (boiler, smokestack, bell, beacon dome) with upper-left column lighting!
local function drawCylinderZ(buf, fC, lC, radius, z0, z1, shader)
  local rInt = math.ceil(radius)
  for z = z0, z1 do
    local isTop = (z == z1)
    for df = -rInt, rInt do
      for dl = -rInt, rInt do
        local dist = math.sqrt(df * df + dl * dl)
        if dist <= radius + 0.18 then
          local u, v = localToWorld(buf.dir, fC + df, lC + dl)
          local nu, nv = localToWorld(buf.dir, df / math.max(0.5, radius), dl / math.max(0.5, radius))
          -- Screen-space upper-left light dot product: left (-sx = nv - nu) & top (+z)
          local sxDir = (nu - nv) * 0.72
          local litVal = -sxDir * 0.85 + (isTop and 0.55 or 0.0)
          local col, emitCol = shader(isTop, litVal, z - z0, z1 - z0, df, dl, dist)
          if col then
            local nx = isTop and 0.0 or sxDir
            local ny = isTop and 0.82 or 0.12
            local nz = isTop and 0.58 or math.max(0.25, 0.72 + (nu + nv) * 0.25)
            plotWorld(buf, u, v, z, col, nx, ny, nz, emitCol, isTop and 0.16 or 0.08)
          end
        end
      end
    end
  end
end

-- Draw horizontal cylinder / barrel / arched canopy lying along forward axis f0..f1!
local function drawCylinderFwd(buf, f0, f1, lC, zC, rL, rZ, halfOnly, shader)
  local dlMax = math.ceil(rL)
  local dzMin = halfOnly and 0 or -math.ceil(rZ)
  local dzMax = math.ceil(rZ)
  for f = f0, f1 do
    for dl = -dlMax, dlMax do
      for dz = dzMin, dzMax do
        local nl = dl / math.max(0.5, rL)
        local nz = dz / math.max(0.5, rZ)
        local d2 = nl * nl + nz * nz
        if d2 <= 1.08 then
          local isCap = (f == f0 or f == f1)
          local isShell = isCap or (d2 >= 0.42)
          if isShell then
            local nf = (f == f1) and 0.8 or ((f == f0) and -0.8 or 0.0)
            local nx, ny, nzz = localNormToScreen(buf.dir, nf * 0.5, nl * 0.85, nz * 0.90)
            local litVal = -nx * 0.65 + ny * 0.75
            local col, emitCol = shader(f - f0, f1 - f0, dl, dz, isCap, litVal)
            if col then
              plotLocal(buf, f, lC + dl, zC + dz, col, nx, ny, nzz, emitCol, 0.10)
            end
          end
        end
      end
    end
  end
end

-- Draw 3D Bresenham line in local vehicle space (handles, bicycle frame, hoses, nozzles)
local function drawLocalLine(buf, f0, l0, z0, f1, l1, z1, col, emitCol, bias)
  local steps = math.max(1, math.ceil(math.max(math.abs(f1 - f0), math.abs(l1 - l0), math.abs(z1 - z0)) * 2))
  for i = 0, steps do
    local t = i / steps
    local f = f0 + (f1 - f0) * t
    local l = l0 + (l1 - l0) * t
    local z = z0 + (z1 - z0) * t
    plotLocal(buf, f, l, z, col, -0.20, 0.45, 0.86, emitCol, bias or 0.16)
  end
end

-- Draw a glowing headlamp / carriage lamp / roof beacon with soft palette-locked _emit halo!
local function drawLamp(buf, f, l, z, dayCol, emitCore, emitHalo, is360)
  plotLocal(buf, f, l, z, dayCol, 0.0, 0.35, 0.94, emitCore, 0.30)
  -- In SE/SW (dir 0,1) front lamps face camera directly; in NE/NW (dir 2,3) 360 beacons glow brightly
  -- and front headlamps project a warm soft light spill peeking ahead of the nose!
  if is360 or buf.dir == 0 or buf.dir == 1 then
    plotEmitOnly(buf, f, l, z, emitCore, 0, 0)
    plotEmitOnly(buf, f, l, z, emitHalo, -1, 0)
    plotEmitOnly(buf, f, l, z, emitHalo,  1, 0)
    plotEmitOnly(buf, f, l, z, emitHalo,  0, -1)
    plotEmitOnly(buf, f, l, z, emitHalo,  0,  1)
  else
    -- Clean 4-5px forward headlight spill peeking ahead of nose in NE/NW
    plotEmitOnly(buf, f + 1, l, z, emitCore,  0,  0)
    plotEmitOnly(buf, f + 1, l, z, emitHalo, -1,  0)
    plotEmitOnly(buf, f + 1, l, z, emitHalo,  1,  0)
    plotEmitOnly(buf, f + 2, l, z, emitHalo,  0,  0)
    plotEmitOnly(buf, f + 2, l, z, emitHalo,  0, -1)
  end
end

-- Draw a charming compact chibi Ghibli worker matching existing 16x24 character uniforms!
-- Compact 12px standing / 8px seated height so heads/hats NEVER clip cell tops and stay cute & round!
-- pose: "push" (standing behind handcart), "ride" (straddling bike/scooter), "seat" (seated in open bench)
local function drawMicroWorker(buf, fC, lC, zFeet, pose, pal)
  local step = (buf.frame == 1) and 1 or 0
  local isFront = (buf.dir == 0 or buf.dir == 1)

  -- 1) Legs / Boots (compact 3px standing stride)
  if pose == "push" then
    local fL = fC + (step == 0 and 1 or -1)
    local fR = fC + (step == 0 and -1 or 1)
    for z = zFeet, zFeet + 2 do
      local cLeg = (z == zFeet) and (pal.boot or C.soil_deep) or (pal.pants or C.slate_dark)
      plotLocal(buf, fL, lC - 1, z, cLeg, -0.35, 0.10, 0.92, nil, 0.14)
      plotLocal(buf, fR, lC + 1, z, cLeg,  0.35, 0.10, 0.92, nil, 0.14)
    end
  elseif pose == "ride" then
    local zL = zFeet + (step == 0 and 0 or 1)
    local zR = zFeet + (step == 0 and 1 or 0)
    for dz = 0, 2 do
      local cLeg = (dz == 0) and (pal.boot or C.ink_deep) or (pal.pants or C.tunic_navy)
      plotLocal(buf, fC + 1, lC - 2, zL + dz, cLeg, -0.45, 0.10, 0.88, nil, 0.24)
      plotLocal(buf, fC + 1, lC + 2, zR + dz, cLeg,  0.45, 0.10, 0.88, nil, 0.24)
    end
  end

  local zTorso = (pose == "seat") and zFeet or (zFeet + 3)
  local torsoH = (pose == "seat") and 2 or 3

  -- 2) Cozy rounded chibi torso / uniform coat
  drawIsoBox(buf, fC - 1, fC + 1, lC - 2, lC + 2, zTorso, zTorso + torsoH, function(face, isLit, s, t, sLen, tLen)
    -- Slightly taper outer shoulder corners for soft rounded Ghibli silhouette
    if (face == "left" or face == "right") and t == 0 and s == 0 then return nil end
    if face == "top" then return pal.coatLit end
    if t == 1 and pal.belt and pose ~= "seat" then return pal.belt end
    if t == torsoH - 1 and pal.badge and face == "front" and s == 2 then return pal.badge end
    if t == torsoH and pal.collar then return pal.collar end
    return isLit and pal.coatLit or pal.coatShd
  end)

  -- 3) Reaching arms holding cart handles / handlebars
  if pose == "push" or pose == "ride" then
    local reach = (pose == "ride") and 3 or 2
    drawLocalLine(buf, fC + 1, lC - 2, zTorso + 2, fC + reach, lC - 2, zTorso + 1, pal.coatLit, nil, 0.22)
    drawLocalLine(buf, fC + 1, lC + 2, zTorso + 2, fC + reach, lC + 2, zTorso + 1, pal.coatShd, nil, 0.22)
    plotLocal(buf, fC + reach, lC - 2, zTorso + 1, C.skin_warm, -0.3, 0.2, 0.9, nil, 0.26)
    plotLocal(buf, fC + reach, lC + 2, zTorso + 1, C.skin_shade, 0.3, 0.2, 0.9, nil, 0.26)
  end

  -- 4) Cute round chibi head (wider 3x5 / 3x3 silhouette with tiny dark eyes!)
  local zHead = zTorso + torsoH + 1
  drawIsoBox(buf, fC - 1, fC + 1, lC - 1, lC + 1, zHead, zHead + 2, function(face, isLit, s, t)
    if face == "top" then return pal.hatLit or pal.hair end
    if face == "front" then
      if t == 1 and (s == 0 or s == 2) and isFront then
        return C.ink
      end
      return isLit and C.skin_warm or C.skin_shade
    end
    if face == "back" then return pal.hair end
    if t == 2 then return pal.hair end
    return isLit and C.skin_warm or C.skin_shade
  end)

  -- 5) Iconic Compact Profession Hat / Helmet (total top at zHead + 4 -> z <= 11 standing!)
  local zHat = zHead + 2
  if pal.hatKind == "fire_helmet" then
    drawSolidBox(buf, fC - 2, fC + 2, lC - 2, lC + 2, zHat, zHat, C.ochre_light, C.ochre_mid, C.amber)
    drawSolidBox(buf, fC - 1, fC + 1, lC - 1, lC + 1, zHat + 1, zHat + 2, C.emit_gold, C.ochre_light, C.ochre_mid)
    plotLocal(buf, fC, lC, zHat + 2, C.paper_ivory, 0, 0.9, 0.4, nil, 0.32)
  elseif pal.hatKind == "police_cap" then
    drawSolidBox(buf, fC - 1, fC + 2, lC - 1, lC + 1, zHat, zHat, C.night_indigo, C.night_indigo, C.night_indigo)
    drawIsoBox(buf, fC - 1, fC + 1, lC - 1, lC + 1, zHat + 1, zHat + 2, function(face, isLit, s, t)
      if face == "top" then return C.tunic_cobalt end
      if face == "front" and s == 1 and t == 0 then return C.emit_gold end
      return isLit and C.tunic_cobalt or C.tunic_navy
    end)
  elseif pal.hatKind == "healer_cap" then
    drawSolidBox(buf, fC - 1, fC + 1, lC - 1, lC + 1, zHat, zHat + 1, C.paper_ivory, C.paper_cream, C.plaster_mid)
    plotLocal(buf, fC + 1, lC, zHat + 1, C.copper_patina, 0, 0.3, 0.95, nil, 0.32)
  elseif pal.hatKind == "sweeper_cap" then
    drawSolidBox(buf, fC - 1, fC + 2, lC - 1, lC + 1, zHat, zHat, C.timber_warm, C.timber_warm, C.timber_dark)
    drawSolidBox(buf, fC - 1, fC + 1, lC - 1, lC + 1, zHat + 1, zHat + 1, C.ochre_light, C.ochre_light, C.ochre_mid)
  else
    drawSolidBox(buf, fC - 1, fC + 2, lC - 1, lC + 1, zHat, zHat, C.timber_warm, C.timber_mid, C.timber_dark)
    drawSolidBox(buf, fC - 1, fC + 1, lC - 1, lC + 1, zHat + 1, zHat + 1, pal.hatLit or C.ochre_light, pal.hatLit or C.ochre_mid, pal.hatShd or C.timber_warm)
  end
end

-- Flush cell buffer onto target (albedo, norm, emit) atlas images + 1px archival ink outline + zero strays!
local function flushCellToAtlas(buf, albedoImg, normImg, emitImg, cellOx, cellOy)
  -- 1) Copy interior art pixels into albedo/norm/emit
  for y = 0, CELL_H - 1 do
    for x = 0, CELL_W - 1 do
      local k = cellIdx(x, y)
      local col = buf.col[k]
      if col then
        L.px(albedoImg, cellOx + x, cellOy + y, col)
        L.px(normImg,   cellOx + x, cellOy + y, buf.norm[k] or L.NORM_CAMERA)
      end
      local em = buf.emit[k]
      if em then
        L.px(emitImg, cellOx + x, cellOy + y, em)
      end
    end
  end

  -- 2) Remove any hypothetical isolated 1x1 pixel before outlining
  local toClear = {}
  for y = 1, CELL_H - 2 do
    for x = 1, CELL_W - 2 do
      local gx, gy = cellOx + x, cellOy + y
      if L.isOpaque(L.getPx(albedoImg, gx, gy)) then
        local hasN = false
        for dy = -1, 1 do
          for dx = -1, 1 do
            if not (dx == 0 and dy == 0) and L.isOpaque(L.getPx(albedoImg, gx + dx, gy + dy)) then
              hasN = true
              break
            end
          end
          if hasN then break end
        end
        if not hasN then
          table.insert(toClear, { gx, gy })
        end
      end
    end
  end
  for _, p in ipairs(toClear) do
    L.px(albedoImg, p[1], p[2], L.TRANSPARENT)
    L.px(normImg,   p[1], p[2], L.TRANSPARENT)
  end

  -- 3) Add crisp 1px 4-connected archival espresso ink outline strictly inside [cellOx+1..cellOx+30, cellOy+1..cellOy+26]
  L.addOutline(albedoImg, cellOx + 1, cellOy + 1, cellOx + CELL_W - 2, cellOy + CELL_H - 2, C.ink, false)

  -- 4) Sync normal map alpha 1:1 with albedo (inheriting smooth neighbor normals onto 1px outline)
  L.syncNormalMap(albedoImg, nil, normImg, cellOx, cellOy, cellOx + CELL_W - 1, cellOy + CELL_H - 1, L.NORM_CAMERA, L.NORM_GROUND)
end

-- Worker uniform palettes matching iso_firefighter, iso_healer, iso_officer, iso_sweeper, iso_builder
local PAL_FIRE = {
  coatLit = C.terra_sun, coatShd = C.terra_mid, belt = C.soil_deep, collar = C.ochre_light,
  badge = C.ochre_light, hair = C.timber_dark, pants = C.slate_dark, boot = C.soil_deep,
  hatKind = "fire_helmet",
}
local PAL_HEALER = {
  coatLit = C.paper_cream, coatShd = C.plaster_mid, belt = C.timber_warm, collar = C.grass_sun,
  badge = C.copper_patina, hair = C.timber_mid, pants = C.plaster_shade, boot = C.timber_dark,
  hatKind = "healer_cap",
}
local PAL_OFFICER = {
  coatLit = C.tunic_cobalt, coatShd = C.tunic_navy, belt = C.night_indigo, collar = C.tunic_cobalt,
  badge = C.emit_gold, hair = C.timber_mid, pants = C.tunic_navy, boot = C.ink_deep,
  hatKind = "police_cap",
}
local PAL_SWEEPER = {
  coatLit = C.copper_patina, coatShd = C.jungle_mid, belt = C.timber_dark, collar = C.plaster_sun,
  badge = C.ochre_light, hair = C.timber_dark, pants = C.slate_mid, boot = C.timber_dark,
  hatKind = "sweeper_cap",
}
local PAL_FIELD = {
  coatLit = C.ochre_mid, coatShd = C.timber_warm, belt = C.timber_dark, collar = C.paper_cream,
  badge = C.timber_dark, hair = C.soil_dark, pants = C.slate_dark, boot = C.soil_deep,
  hatKind = "craft_cap", hatLit = C.ochre_light, hatShd = C.ochre_mid,
}

-- ============================================================================
-- Row 0: Sweeper Era II-III — Wooden Leaf Handcart (wheeled oak/wicker leaf bin + upright birch broom + sweeper)
local function drawSweeperEra23LeafCart(buf)
  local b = buf.frame
  drawWheel(buf, 2, -4, 3, 2.6, C.timber_dark, C.timber_warm, C.ochre_mid, C.ochre_light,  1)
  drawWheel(buf, 2,  4, 3, 2.6, C.timber_dark, C.timber_warm, C.ochre_mid, C.ochre_light, -1)
  drawLocalLine(buf, -2, -3, 5 + b, -5, -2, 5 + b, C.timber_warm)
  drawLocalLine(buf, -2,  3, 5 + b, -5,  2, 5 + b, C.timber_dark)
  drawIsoBox(buf, -2, 6, -3, 3, 3 + b, 8 + b, function(face, isLit, s, t, sLen, tLen)
    if face == "top" then
      local h = L.hash(s + 3, t + 7, 701) % 5
      if h == 0 then return C.emit_gold
      elseif h == 1 then return C.terra_sun
      elseif h == 2 then return C.amber
      elseif h == 3 then return C.ochre_light
      else return C.grass_sun end
    end
    if t == 0 or t == tLen or s == 0 or s == sLen then
      return isLit and C.timber_warm or C.timber_dark
    end
    local weave = ((s + t) % 2 == 0)
    return isLit and (weave and C.ochre_light or C.ochre_mid) or (weave and C.timber_warm or C.timber_mid)
  end)
  drawCylinderFwd(buf, -1, 5, 0, 8 + b, 2.4, 1.8, true, function(fi, fLen, dl, dz)
    local h = L.hash(fi * 3 + dl, dz * 5, 709) % 4
    if h == 0 then return C.emit_gold
    elseif h == 1 then return C.amber
    elseif h == 2 then return C.terra_sun
    else return C.ochre_light end
  end)
  -- Unmistakable upright birch broom rising high above front-right corner w/ flared golden straw head!
  drawLocalLine(buf, 3, 3, 4 + b, 5, 3, 12 + b, C.timber_warm, nil, 0.30)
  plotLocal(buf, 5, 3, 12 + b, C.terra_mid, 0, 0.3, 0.95, nil, 0.34)
  drawSolidBox(buf, 4, 6, 2, 4, 13 + b, 14 + b, C.emit_gold, C.ochre_light, C.ochre_mid)
  drawMicroWorker(buf, -5, 0, 0, "push", PAL_SWEEPER)
end

-- Row 1: Sweeper Era IV — Compact Electric Street Sweeper (cream & sage rotary-brush mini-sweeper, warm lamp _emit)
local function drawSweeperEra4Electric(buf)
  local b = buf.frame
  drawModernTire(buf,  3, -4, 2, 2.0, C.steel_mid, C.steel_light)
  drawModernTire(buf,  3,  4, 2, 2.0, C.steel_mid, C.steel_light)
  drawModernTire(buf, -4, -4, 2, 2.2, C.steel_mid, C.steel_light)
  drawModernTire(buf, -4,  4, 2, 2.2, C.steel_mid, C.steel_light)
  -- Spinning twin golden-ochre rotary brushes protruding under front bumper (alternating bristle pattern per frame!)
  for _, lBrush in ipairs({ -2, 2 }) do
    drawCylinderZ(buf, 5, lBrush, 1.8, 1, 3, function(isTop, litVal, dz, h, df, dl)
      local spin = ((df + dl + buf.frame) % 2 == 0)
      if isTop then return C.steel_dark end
      return spin and C.emit_gold or C.ochre_mid
    end)
  end
  -- Compact Ghibli cream-limestone & sage-teal rear leaf hopper + panoramic curved front glass cab!
  drawIsoBox(buf, -6, 0, -3, 3, 3 + b, 10 + b, function(face, isLit, s, t, sLen, tLen)
    if face == "top" then return C.copper_patina end
    if t == 0 then return C.steel_dark end
    if t >= 4 then return isLit and C.copper_patina or C.jungle_mid end -- sage-teal hopper crown
    return isLit and C.paper_cream or C.stone_light
  end)
  -- Rounded botanical glass operator cab (f = 0..5)
  drawIsoBox(buf, 0, 5, -3, 3, 3 + b, 11 + b, function(face, isLit, s, t, sLen, tLen)
    if face == "top" then return C.paper_ivory end
    if t <= 3 then
      if t == 0 then return C.steel_dark end
      if face == "front" and t == 2 and (s == 1 or s == sLen - 1) then return C.emit_core end
      return isLit and C.paper_cream or C.stone_sun
    end
    if t == tLen then return C.copper_patina end
    -- Large sunny wrap-around cab glass
    return (t == tLen - 1) and C.water_foam or (isLit and C.water_bright or C.glass_tint)
  end)
  -- Warm headlamp + amber roof caution lamp in _emit.png!
  drawLamp(buf, 5, -2, 5 + b, C.emit_core, C.emit_core, C.emit_gold, false)
  drawLamp(buf, 5,  2, 5 + b, C.emit_core, C.emit_core, C.emit_gold, false)
  drawLamp(buf, 1,  0, 12 + b, C.emit_gold, C.emit_gold, C.emit_orange, true)
end

-- Row 2: Field Era I-II — Empty / Tool-Ready Timber Wheelbarrow (used when cargo == CARGO_NONE)
local function drawFieldEra12WheelbarrowBase(buf, hasCargo)
  local b = buf.frame
  -- Prominent single front spoked wooden wheel extending cleanly ahead of tray (f=+6, l=0)!
  drawWheel(buf, 6, 0, 2, 2.6, C.timber_dark, C.timber_warm, C.ochre_mid, C.ochre_light, 0)
  drawLocalLine(buf, -1, -2, 1 + b, -1, -2, 4 + b, C.timber_dark)
  drawLocalLine(buf, -1,  2, 1 + b, -1,  2, 4 + b, C.timber_dark)
  drawLocalLine(buf, 6, -1, 2, -5, -2, 5 + b, C.timber_warm)
  drawLocalLine(buf, 6,  1, 2, -5,  2, 5 + b, C.timber_dark)
  -- Slatted oak barrow tray (recessed darker interior when empty so empty vs loaded reads unmistakably!)
  drawIsoBox(buf, -2, 4, -3, 3, 4 + b, 7 + b, function(face, isLit, s, t, sLen, tLen)
    if face == "top" then
      if s == 0 or s == sLen or t == 0 or t == tLen then return C.ochre_mid end
      return hasCargo and C.timber_mid or C.soil_dark
    end
    if t == tLen then return isLit and C.ochre_mid or C.timber_warm end
    if s == 0 or s == sLen or t == 0 then return isLit and C.timber_dark or C.ink_sepia end
    return isLit and C.timber_warm or C.timber_mid
  end)
  if not hasCargo then
    -- Tiny neat coiled rope tucked in front corner of empty tray
    plotLocal(buf, 2, -1, 7 + b, C.ochre_light, 0, 0.8, 0.6, nil, 0.22)
    plotLocal(buf, 3, -1, 7 + b, C.ochre_mid,   0, 0.8, 0.6, nil, 0.22)
    plotLocal(buf, 2,  0, 7 + b, C.ochre_mid,   0, 0.8, 0.6, nil, 0.22)
  end
  drawMicroWorker(buf, -5, 0, 0, "push", PAL_FIELD)
end

local function drawFieldEra12Wheelbarrow(buf)
  drawFieldEra12WheelbarrowBase(buf, false)
end

-- Row 3: Field Era III — Covered Guild Delivery / Ore Cart (canvas-arched timber cart, brass lanterns _emit)
local function drawFieldEra3CoveredCart(buf)
  local b = buf.frame
  drawWheel(buf,  4, -4, 2, 2.3, C.timber_dark, C.timber_warm, C.ochre_mid, C.ochre_light,  1)
  drawWheel(buf,  4,  4, 2, 2.3, C.timber_dark, C.timber_warm, C.ochre_mid, C.ochre_light, -1)
  drawWheel(buf, -4, -4, 3, 2.7, C.timber_dark, C.timber_warm, C.ochre_mid, C.ochre_light,  1)
  drawWheel(buf, -4,  4, 3, 2.7, C.timber_dark, C.timber_warm, C.ochre_mid, C.ochre_light, -1)
  drawIsoBox(buf, -6, 5, -3, 3, 3 + b, 7 + b, function(face, isLit, s, t, sLen, tLen)
    if face == "top" then return C.timber_mid end
    if t == 0 or t == tLen or s % 3 == 0 then return isLit and C.timber_dark or C.ink_sepia end
    return isLit and C.timber_warm or C.timber_mid
  end)
  -- Iconic Ghibli Ribbed Cream-Canvas Arched Canopy over rear cargo bed (f = -6..3)!
  drawCylinderFwd(buf, -6, 3, 0, 7 + b, 3.3, 4.9, true, function(fi, fLen, dl, dz, isCap, litVal)
    if isCap then
      if math.abs(dl) <= 1 and dz <= 2 then
        return (dl == 0) and C.copper_hi or C.ochre_mid
      end
      return C.timber_dark
    end
    local isRib = (fi == 1 or fi == 4 or fi == 7)
    if isRib then
      return (litVal > 0.1) and C.plaster_mid or C.plaster_shade
    end
    if litVal > 0.35 then return C.paper_ivory
    elseif litVal > 0.0 then return C.paper_cream
    elseif litVal > -0.30 then return C.plaster_sun
    else return C.plaster_mid end
  end)
  -- Compact guild driver seated neatly lower in front box (below the tall arched canvas crown!)
  drawMicroWorker(buf, 4, 0, 4 + b, "seat", PAL_FIELD)
  -- Twin warm glowing brass carriage lanterns hanging on front canopy corners in _emit.png!
  drawLamp(buf, 3, -3, 8 + b, C.emit_core, C.emit_core, C.emit_gold, true)
  drawLamp(buf, 3,  3, 8 + b, C.emit_core, C.emit_core, C.emit_gold, true)
end

-- Row 4: Field Era IV — Empty / Tool-Ready Electric Utility Flatbed (used when cargo == CARGO_NONE)
local function drawFieldEra4FlatbedBase(buf, hasCargo)
  local b = buf.frame
  drawModernTire(buf,  4, -4, 2, 2.2, C.steel_mid, C.steel_light)
  drawModernTire(buf,  4,  4, 2, 2.2, C.steel_mid, C.steel_light)
  drawModernTire(buf, -4, -4, 2, 2.2, C.steel_mid, C.steel_light)
  drawModernTire(buf, -4,  4, 2, 2.2, C.steel_mid, C.steel_light)
  -- Solarpunk electric flatbed chassis (cream-limestone + steel trim + timber deck)
  drawIsoBox(buf, -6, 6, -3, 3, 3 + b, 6 + b, function(face, isLit, s, t, sLen, tLen)
    if face == "top" then
      if s == 0 or t == 0 or t == tLen then return C.stone_crown end
      return ((s % 2 == 0) and C.timber_warm or C.timber_mid)
    end
    if t == 0 then return C.steel_dark end
    if t == tLen then return isLit and C.stone_crown or C.stone_light end
    if face == "front" and t == 2 and (s == 1 or s == sLen - 1) then return C.emit_core end
    return isLit and C.stone_sun or C.stone_mid
  end)
  -- Compact forward solarpunk cab (f = 2..5, z = 6..11) leaving wide open rear flatbed (f = -6..+1)!
  drawIsoBox(buf, 2, 5, -3, 3, 6 + b, 11 + b, function(face, isLit, s, t, sLen, tLen)
    if face == "top" then return C.copper_patina end
    if t == 0 then return isLit and C.copper_patina or C.jungle_mid end
    if face == "front" and t >= 1 and t <= 3 and s >= 1 and s <= sLen - 1 then
      return (t == 3) and C.water_foam or (isLit and C.water_bright or C.glass_tint)
    end
    if (face == "left" or face == "right") and s >= 1 and s <= 2 and t >= 1 and t <= 3 then
      return isLit and C.water_bright or C.window_glass
    end
    return isLit and C.paper_cream or C.stone_light
  end)
  -- Low side tie-down rails along flatbed rear deck
  drawLocalLine(buf, -6, -3, 7 + b, 1, -3, 7 + b, C.steel_light)
  drawLocalLine(buf, -6,  3, 7 + b, 1,  3, 7 + b, C.steel_mid)
  if not hasCargo then
    -- Clean brass/steel tool rack tucked right behind cab on empty utility flatbed
    drawLocalLine(buf, 1, -2, 6 + b, 1, -2, 10 + b, C.steel_light)
    drawLocalLine(buf, 1,  2, 6 + b, 1,  2, 10 + b, C.steel_mid)
    drawLocalLine(buf, 1, -2, 10 + b, 1, 2, 10 + b, C.ochre_light)
    drawSolidBox(buf, -1, 0, -2, 2, 6 + b, 8 + b, C.steel_light, C.copper_mid, C.steel_dark)
  end
  -- Warm LED headlamps in _emit.png!
  drawLamp(buf, 6, -2, 5 + b, C.emit_core, C.emit_core, C.emit_gold, false)
  drawLamp(buf, 6,  2, 5 + b, C.emit_core, C.emit_core, C.emit_gold, false)
end

local function drawFieldEra4UtilityCart(buf)
  drawFieldEra4FlatbedBase(buf, false)
end

local function buildVehicleAtlas(name, builders)
  local numRows = #builders
  local W = 8 * CELL_W -- 256
  local H = numRows * CELL_H

  local spr = Sprite(W, H, ColorMode.RGB)
  if L.GPL_PATH then spr:loadPalette(L.GPL_PATH) end
  spr.layers[1].name = "albedo"
  local emitLyr = spr:newLayer(); emitLyr.name = "emit";   emitLyr.isVisible = false
  local normLyr = spr:newLayer(); normLyr.name = "normal"; normLyr.isVisible = false

  local albedoImg = L.getLayerImage(spr, "albedo", 1)
  local emitImg   = L.getLayerImage(spr, "emit",   1)
  local normImg   = L.getLayerImage(spr, "normal", 1)
  albedoImg:clear(L.TRANSPARENT)
  emitImg:clear(L.TRANSPARENT)
  normImg:clear(L.TRANSPARENT)

  for rIdx, builderFn in ipairs(builders) do
    local rowY = (rIdx - 1) * CELL_H
    for dir = 0, 3 do
      for frame = 0, 1 do
        local colX = (dir * 2 + frame) * CELL_W
        local buf = newCellBuf(dir, frame, BASE_CX, BASE_CY)
        builderFn(buf)
        flushCellToAtlas(buf, albedoImg, normImg, emitImg, colX, rowY)
      end
    end
  end

  local asePath  = app.fs.joinPath(aseDir, name .. ".aseprite")
  local pngPath  = app.fs.joinPath(sprDir, name .. ".png")
  local emitPath = app.fs.joinPath(sprDir, name .. "_emit.png")
  local normPath = app.fs.joinPath(sprDir, name .. "_n.png")

  spr:saveCopyAs(asePath)
  exportRawImagePng(albedoImg, pngPath,  true)
  exportRawImagePng(emitImg,   emitPath, true)
  exportRawImagePng(normImg,   normPath, false)
  spr:close()
  print(string.format("Built %s (%dx%d, 8x%d of 32x28, albedo + _n + _emit)", name, W, H, numRows))
end

buildVehicleAtlas("vehicles_field_era14", {
  drawSweeperEra23LeafCart,
  drawSweeperEra4Electric,
  drawFieldEra12Wheelbarrow,
  drawFieldEra3CoveredCart,
  drawFieldEra4UtilityCart,
})
