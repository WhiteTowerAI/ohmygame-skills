-- Generates Afterbloom Step 9A Native Aseprite Sculptural Canyon Geology, Large Irregular Fissures & Protruding Mineral Props:
--   1. aseprite/iso/props_canyon_geology.aseprite ->
--        godot/assets/iso/sprites/props_canyon_geology.png   (256 x 48, 8x1 of 32x48, foot (16,40))
--        godot/assets/iso/sprites/props_canyon_geology_n.png (256 x 48, +Y UP faceted normals)
--   2. aseprite/iso/props_canyon_minerals.aseprite ->
--        godot/assets/iso/sprites/props_canyon_minerals.png      (256 x 48, 8x1 of 32x48, foot (16,40))
--        godot/assets/iso/sprites/props_canyon_minerals_n.png    (256 x 48, +Y UP faceted normals)
--        godot/assets/iso/sprites/props_canyon_minerals_emit.png (256 x 48, Rare Crystal Dusk/Night glow)
--   3. aseprite/iso/props_canyon_fissures.aseprite ->
--        godot/assets/iso/sprites/props_canyon_fissures.png   (256 x 64, 4x1 of 64x64, center (32,36))
--        godot/assets/iso/sprites/props_canyon_fissures_n.png (256 x 64, +Y UP faceted normals)
--   4. aseprite/iso/props_canyon_hills.aseprite ->
--        godot/assets/iso/sprites/props_canyon_hills.png      (256 x 64, 4x1 of 64x64, foot (32,52))
--        godot/assets/iso/sprites/props_canyon_hills_n.png    (256 x 64, +Y UP faceted normals)
--
-- Strictly locked to aseprite/palettes/afterbloom_iso_paper.gpl (96 colors).
-- Binary alpha (0 or 255), zero #000000, zero #FFFFFF, zero Mayor Crimson #C63F35, zero 1x1 strays.
-- Light direction: upper-left Studio Ghibli sun (sun_dir = vec3(-0.60, 0.72, 0.35)).

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local aseDir = app.fs.joinPath(root, "aseprite", "iso")
local sprDir = app.fs.joinPath(root, "godot", "assets", "iso", "sprites")

-- ============================================================================
-- Quantized Faceted +Y UP Tangent-Space Normals
-- Matches iso_diorama_grade.gdshader sun_dir = vec3(-0.60, 0.72, 0.35)
-- ============================================================================
local N_TOP_LIT    = L.packNormal(-0.22,  0.80, 0.56) -- sunlit flat sandstone tabletop / cap
local N_SW_BEVEL   = L.packNormal(-0.50,  0.46, 0.73) -- upper-left convex rock corner
local N_SW_FACE    = L.packNormal(-0.62,  0.14, 0.77) -- sunlit left-front vertical cliff facet
local N_FRONT      = L.packNormal(-0.08,  0.22, 0.97) -- front rock ridge facet
local N_SE_FACE    = L.packNormal( 0.62,  0.08, 0.78) -- cool-shaded right-front vertical facet
local N_SE_DEEP    = L.packNormal( 0.70, -0.16, 0.70) -- deep shaded right rock face / cleft
local N_UNDER      = L.packNormal( 0.16, -0.44, 0.88) -- overhanging ledge underside shadow
local N_CHASM      = L.packNormal( 0.00,  0.66, 0.75) -- recessed dark canyon chasm floor
local N_ORE_LIT    = L.packNormal(-0.58,  0.34, 0.74) -- protruding coal/copper sunlit facet
local N_ORE_SHADE  = L.packNormal( 0.54, -0.16, 0.83) -- shaded coal/copper cleavage facet
local N_CRYS_TIP   = L.packNormal(-0.28,  0.76, 0.58) -- razor-sharp crystal spire crown
local N_CRYS_L     = L.packNormal(-0.74,  0.32, 0.59) -- sunlit refractive left prism facet
local N_CRYS_R     = L.packNormal( 0.68,  0.08, 0.73) -- cool refractive right prism facet

-- Stamp a hand-authored pixel grid (each row is a string; '.' or ' ' skips pixel)
local function stampPropGrid(img, nImg, eImg, ox, oy, rows, colMap, normMap, emitMap, clip)
  for rIdx, row in ipairs(rows) do
    local len = #row
    for cIdx = 1, len do
      local ch = row:sub(cIdx, cIdx)
      if ch ~= "." and ch ~= " " then
        local px = ox + cIdx - 1
        local py = oy + rIdx - 1
        local col = colMap[ch]
        if col == nil then
          error("Unknown token '" .. ch .. "' at row " .. tostring(rIdx) .. ", col " .. tostring(cIdx))
        end
        L.px(img, px, py, col, clip)
        if nImg then
          L.px(nImg, px, py, (normMap and normMap[ch]) or N_FRONT, clip)
        end
        if eImg and emitMap and emitMap[ch] then
          L.px(eImg, px, py, emitMap[ch], clip)
        end
      end
    end
  end
end

-- Selective crisp 1px warm-espresso outline (4-connected so angular crags stay razor-sharp!)
local function addSelectiveRockOutline(img, nImg, x0, y0, x1, y1)
  local pts = {}
  for y = y0, y1 do
    for x = x0, x1 do
      if not L.isOpaque(L.getPx(img, x, y)) then
        local hasL = (x > x0) and L.isOpaque(L.getPx(img, x - 1, y))
        local hasR = (x < x1) and L.isOpaque(L.getPx(img, x + 1, y))
        local hasU = (y > y0) and L.isOpaque(L.getPx(img, x, y - 1))
        local hasD = (y < y1) and L.isOpaque(L.getPx(img, x, y + 1))
        if hasL or hasR or hasU or hasD then
          local col
          if (hasD or hasR) and not (hasU or hasL) then
            col = C.ink_sepia
          else
            col = C.ink
          end
          table.insert(pts, { x, y, col })
        end
      end
    end
  end
  for _, p in ipairs(pts) do
    L.px(img, p[1], p[2], p[3])
  end
  L.syncNormalMap(img, nil, nImg, x0, y0, x1, y1, N_FRONT)
end

-- Shared canyon sandstone rock legend (strictly 96-color locked palette)
local ROCK_COL = {
  H = C.canyon_hi,    -- #E6B894 sunlit tabletop / sharp crest highlight
  D = C.canyon_dust,  -- #C9A482 warm dusty flat sandstone shelf
  S = C.canyon_sun,   -- #D6956E sunlit SW rock plane
  M = C.canyon_mid,   -- #BA7250 mid ochre rock facet
  A = C.canyon_shade, -- #94543B cool-shaded SE rock plane
  C = C.canyon_deep,  -- #6E3E2E deep strata shadow / rock cleft
  E = C.soil_deep,    -- #382317 deep undercut overhang shadow / chasm wall
  K = C.ink_deep,     -- #2C1D17 abyssal chasm core
  I = C.ink,          -- #3B2820 crisp warm espresso rock ink
  P = C.ink_sepia,    -- #5E483C soft warm rim line
}

local ROCK_NORM = {
  H = N_TOP_LIT,
  D = N_TOP_LIT,
  S = N_SW_FACE,
  M = N_FRONT,
  A = N_SE_FACE,
  C = N_SE_DEEP,
  E = N_UNDER,
  K = N_CHASM,
  I = N_SE_DEEP,
  P = N_SW_BEVEL,
}

-- ============================================================================
-- SHEET 1: CANYON GEOLOGY PROPS (256 x 48 = 8 x 1 cells of 32 x 48, foot (16,40))
-- Sculpted angular stepped Monument-Valley / Ghibli sandstone formations!
-- ============================================================================
do
  local spr = L.newSprite(256, 48, { "albedo", "normal" })
  local img  = L.getLayerImage(spr, "albedo", 1)
  local nImg = L.getLayerImage(spr, "normal", 1)

  -- Col 0: Tall Sandstone Spire / Hoodoo (~35px tall, asymmetric stepped slabs + flat caprock!)
  do
    local col = 0
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local HOODOO = {
      "............HHHH................", -- y=7  flat weathered crown stone
      "...........HDDDDAA..............", -- y=8
      "...........SSMMAA...............", -- y=9
      ".......HHHHHHHHDD...............", -- y=10 wide jagged cantilevered caprock slab!
      "......HDDDDDDDDDDMAA............", -- y=11
      ".....HSSSSSMMMMMMAAAC...........", -- y=12
      "......SSSMMCCCCMMAAAC...........", -- y=13 stratified slab shelf
      ".......CEEEEEEECCCCCC...........", -- y=14 deep dark shadow beneath cantilevered slab!
      "..........CEEEECC...............", -- y=15
      "..........HSSMMAC...............", -- y=16 narrow wind-scoured neck
      "..........SSSMMAC...............", -- y=17
      ".........HHSSMMAC...............", -- y=18 asymmetric left rock jut
      "........HSSSMMMACC..............", -- y=19
      ".........CCCMMMCCC..............", -- y=20 horizontal bedding fissure
      ".........HSSSMMACC..............", -- y=21
      ".........SSSMMMACC..............", -- y=22
      ".........SSSMMAAAC..............", -- y=23
      ".......HHHSSMMAAACC.............", -- y=24 stepped mid-tier sandstone bench
      "......HDDDSSMAAAACC.............", -- y=25
      "......SSSSMMCAAAACC.............", -- y=26
      "......SSSMMCCAAAACCH............", -- y=27 asymmetric right rock buttress
      ".......CCSMMMAAAACCDM...........", -- y=28
      "......HSSSMMMAAAACCSMA..........", -- y=29
      ".....HSSSMMMMAAAACCSMAC.........", -- y=30
      ".....SSSMMMMMCCCCACSMAC.........", -- y=31 lower strata seam
      "....HSSSMMMMMAAAAACSMAC.........", -- y=32
      "...HSSSMMMMMMAAAAACAMAC.........", -- y=33 broad angular 2:1 pedestal base
      "...SSSMMMMMMMAAAAACAMACC........", -- y=34
      "....SSSMMMMMMAAAAACAMACC........", -- y=35
      ".....SSSMMMMMAAAAACAAACC........", -- y=36
      ".......SSMMMMAAAAACAAACC........", -- y=37
      ".........SSMMAAAAACAAAC.........", -- y=38
      "...........CCAAAAACAAC..........", -- y=39
      ".............CCCCCACC...........", -- y=40
      "...............CCCCC............", -- y=41
    }
    stampPropGrid(img, nImg, nil, ox, 7, HOODOO, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 1: Twin Canyon Crag / Stepped Outcrop (~29px tall, sharp angular chiselled rock peaks!)
  do
    local col = 1
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local CRAG = {
      "..........HH....................", -- y=13 razor-crisp left spire tip!
      ".........HDDM...................", -- y=14
      "........HSSMA...................", -- y=15
      "........SSSMAC..................", -- y=16
      ".......HSSMMAC..................", -- y=17
      "......HSSSMMACC.................", -- y=18 stepped shoulder on left peak
      "......SSSMMMACC......HH.........", -- y=19 sharp angular secondary right spire!
      ".....HSSSMMMACCE....HDDM........", -- y=20 deep dark V-cleft separating crags
      ".....SSSMMMMACCE...HSSMA........", -- y=21
      "....HSSSMMMMACCE..HSSMMAC.......", -- y=22
      "....SSSMMMCCCCEE..SSSMMAC.......", -- y=23 diagonal bedding fracture
      "...HSSSMMMAAAACCEHSSSMMACC......", -- y=24
      "...SSSMMMMAAAACCESSSMMMACC......", -- y=25
      "..HHSSMMMMAAAACCECSSMMMAAACC....", -- y=26 jagged right flank step
      ".HSSSMMMMMAAAACCACSSMMMAAACC....", -- y=27
      ".SSSMMMMMMCCCCACACSSMMCCCCAC....", -- y=28
      "..SSSMMMMMAAAAACACSSMMMAAAAC....", -- y=29
      "...SSSMMMMAAAAACACSSMMMAAAAC....", -- y=30
      "....SSSMMMAAAAACACSSMMAAAAAC....", -- y=31
      ".....SSSMMMAAAACACSMMMAAAAAC....", -- y=32
      "......SSMMMAAAACASMMMAAAAAC.....", -- y=33
      "........SSMMAAACAMMMAAAAACC.....", -- y=34
      "..........SSMMACAMMAAAAACC......", -- y=35
      "............CCCCAMAAAAACC.......", -- y=36
      "..............CCCAAAAACC........", -- y=37
      "................CCAAACC.........", -- y=38
      "..................CCCC..........", -- y=39
    }
    stampPropGrid(img, nImg, nil, ox, 13, CRAG, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 2: Broad Mesa Rock Ridge (~22px tall, crisp 2:1 angular layered tabletop mini-butte!)
  do
    local col = 2
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local RIDGE = {
      ".............HHHH...............", -- y=20 crisp 2:1 isometric flat tabletop cap!
      "...........HHDDDDHH.............", -- y=21
      ".........HHDDDDDDDDHH...........", -- y=22
      ".......HHDDDDDDDDDDDDHH.........", -- y=23
      ".....HHDDDDDDDDDDDDDDDDMM.......", -- y=24 sharp sunlit mesa rim corners
      "...HHDDDDDDDDDDDDDDDDDDMMAA.....", -- y=25
      "...SSSSSSDDDDDDDDDDSSSSMMAAAC...", -- y=26 crisp flat top edge
      "...SSSMMMSSSSSSSSSSMMMMAAAAC....", -- y=27 vertical sandstone cliff drop!
      "....SSMMMCCEEEEEEECCMMMAAAAC....", -- y=28 cantilevered overhang shadow ledge
      "....HSSMMAAAACEEECCAAAAACAAC....", -- y=29
      "...HSSSMMAAAAACCAAAAAAAACAAC....", -- y=30 stepped lower bench jutting left
      "...SSSMMMAAAAACCAAAAAAAACAAC....", -- y=31
      "...SSSMMMCCCCACCAAAAACCCAAAC....", -- y=32 lower horizontal bedding stratum
      "....SSSMMMAAAACCAAAAAAAAAAC.....", -- y=33
      ".....SSSMMAAAAACAAAAAAAAAC......", -- y=34
      ".......SSMMAAAACAAAAAAAAC.......", -- y=35
      ".........SSMMAAACAAAAAAC........", -- y=36
      "...........SSMMACAAAAAC.........", -- y=37
      ".............CCCCAAAAC..........", -- y=38
      "...............CCCACC...........", -- y=39
      ".................CCC............", -- y=40
    }
    stampPropGrid(img, nImg, nil, ox, 20, RIDGE, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 3: Canyon Boulder & Talus Cluster (~16px tall, 3 faceted angular polygonal canyon rocks!)
  do
    local col = 3
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local BOULDERS = {
      "...........HHHH.................", -- y=27 sharp flat-planed primary boulder
      ".........HHDDDDM................", -- y=28
      ".......HHDDDDDDMMA..............", -- y=29
      "......HDDDDSSSSMMAA.............", -- y=30 crisp planar top/left/right facets!
      "......SSSSSMMMMAAAAC............", -- y=31
      ".....HSSSSSMMMMAAAAC...HHH......", -- y=32 + angular blocky right boulder
      ".....SSSMMMCCCCAAAAC..HDDDM.....", -- y=33
      "..HHHSSSMMMAAAAAAAAC.HSSMMAA....", -- y=34 + angular front-left wedge rock
      ".HDDDMSSMMMAAAAAAAAC.SSSMMAAC...", -- y=35
      ".HSSMAMMMMMAAAAAAAAC.SSSMMAAC...", -- y=36
      "..SSMAAMMMMAAAAAACCCCSSMMAAC....", -- y=37
      "...SSMAAMMMAAAAAACCCCSMMAAC.....", -- y=38
      ".....CCCAAMMAAAAACCCCMMAAC......", -- y=39
      ".......CCCAMMAAAACCCCAAAC.......", -- y=40
      ".........CCAAAAAAACCAAAC........", -- y=41
      "...........CCCCCCCCCCCC.........", -- y=42
    }
    stampPropGrid(img, nImg, nil, ox, 27, BOULDERS, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 4: Eroded Rock Fin / Natural Stone Arch (~27px tall, jagged swept canyon arch-fin!)
  do
    local col = 4
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local FIN_ARCH = {
      "................HHH.............", -- y=15 sharp wind-carved sandstone fin peak!
      "..............HHDDDM............", -- y=16
      "............HHDDDDMA............", -- y=17
      "..........HHDDSSSSMAC...........", -- y=18
      "........HHDDSSSSMMAAAC..........", -- y=19 sweeping sculpted natural canyon arch span!
      ".......HDDDSSSSMMMAAAC..........", -- y=20
      "......HSSSSSMMMCCCCAAAC.........", -- y=21
      ".....HSSSSMMCEEEEECCAAAC........", -- y=22 dramatic carved shadow arch brow!
      "....HSSSSMMCE....EECAAAAC.......", -- y=23 TRUE OPEN CARVED ROCK ARCH WINDOW!
      "....SSSMMMC.......ECAAAAC.......", -- y=24
      "...HSSSMMC.........CAAAACC......", -- y=25 left & right sandstone arch legs!
      "...SSSMMMC.........CAAAACC......", -- y=26
      "...SSSMMAC.........CAAAACC......", -- y=27
      "..HSSSMMAC.........CAAAACC......", -- y=28
      "..SSSMMMAC........HCAAAACC......", -- y=29
      "..SSSMMMAC.......HSCMAAACC......", -- y=30
      "...SSSMMAC......HSSMMAAACC......", -- y=31
      "....SSMMAC.....HSSMMMAAACC......", -- y=32
      ".....SSMMAC...HSSMMMMAAACC......", -- y=33 grounded flared arch piers
      "......SSMMAC..SSSMMMMAAACC......", -- y=34
      "........CCAC...SSMMMMAAACC......", -- y=35
      "................SSMMAAAAC.......", -- y=36
      "..................CCAAAC........", -- y=37
      "....................CCC.........", -- y=38
    }
    -- Wait: let's bridge the bottom base subtly with low canyon scree rocks so the arch piers are 1 solid connected silhouette (0 risk of strays) while keeping a dramatic dark shadowed arch pass-through!
    FIN_ARCH[17] = "...SSSMMAC..CCC..HSSMMAAACC....."
    FIN_ARCH[18] = "....SSMMAC.HSSMMHSSMMMAAACC....."
    FIN_ARCH[19] = ".....SSMMACHSSMMSSMMMMAAACC....."
    FIN_ARCH[20] = "......SSMMACSSMMSSMMMMAAACC....."
    FIN_ARCH[21] = "........CCACCCCCSSMMMMAAACC....."
    stampPropGrid(img, nImg, nil, ox, 15, FIN_ARCH, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 5: Shattered Shale Slab Outcrop (~21px tall, asymmetric tilted layered sandstone slabs!)
  do
    local col = 5
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local SHALE_SLAB = {
      "..................HHH...........", -- y=21 sharp tilted upper shale slab peak
      "................HHDDM...........", -- y=22
      "..............HHDDSSMA..........", -- y=23
      "............HHDDSSSMMAC.........", -- y=24 steep ~35-deg canted sandstone slab!
      "..........HHDDSSSMMMAAAC........", -- y=25
      ".........HDDDSSSSMMMAAAC........", -- y=26
      "....HHH..SSSSSMMMCCCAAAC........", -- y=27 + secondary tilted lower shale plate left
      "...HDDDM.SSSMMMCEEEAAAACC.......", -- y=28 deep shadow wedge between tilted slabs!
      "..HSSMMAMSSMMMCEEEAAAAACC.......", -- y=29
      "..SSSMMACSSMMCCEEAAAAAAACC......", -- y=30
      ".HSSSMMACSSMMAAAAAAAAAACCH......", -- y=31 + angular splinter rock on right
      ".SSSMMMACSSMMAAAAAAAAAACDM......", -- y=32
      "..SSMMMACSSMMAAAACCAAAASMA......", -- y=33
      "...SSMMACSSMMAAAACCAAASMAC......", -- y=34
      "....SSMMACMMMAAAACCAAAMMAC......", -- y=35
      "......SSMMCMMAAAACCAAAMAC.......", -- y=36
      "........CCCMMAAAAACAAMAC........", -- y=37
      "..........CCMMAAAAACMAC.........", -- y=38
      "............CCAAAAACAC..........", -- y=39
      "..............CCCCCCC...........", -- y=40
    }
    stampPropGrid(img, nImg, nil, ox, 21, SHALE_SLAB, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 6: Weathered Stepped Buttress Rock (~24px tall, irregular 3-tier stepped sandstone crag!)
  do
    local col = 6
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local BUTTRESS = {
      ".............HHHH...............", -- y=18 asymmetric upper buttress crown
      "...........HHDDDDM..............", -- y=19
      "..........HDDDDSSMA.............", -- y=20
      "..........SSSSMMAAAC............", -- y=21
      "..........SSSMMMAAAC............", -- y=22
      "......HHHHSSSMMCAAAC............", -- y=23 mid-left stepped flat rock shoulder!
      ".....HDDDDSSSMMCAAAC............", -- y=24
      "....HSSSSSSMMMCCAAAACHH.........", -- y=25 + lower-right stepped buttress bench!
      "....SSSMMMMMMMCCAAAACDDM........", -- y=26
      "....SSSMMMCCCCACAAAACSSMA.......", -- y=27 horizontal bedding groove
      "...HSSSMMMAAAAACAAAACSSMAC......", -- y=28
      "...SSSMMMMAAAAACAAAACSSMAC......", -- y=29
      "..HSSSMMMMAAAAACAAAAACAMAC......", -- y=30 flared lower buttress toe
      "..SSSMMMMMAAAAACCAAAACAMAC......", -- y=31
      "..SSSMMMMMAAAAACCAAAACAMAC......", -- y=32
      "...SSSMMMMAAAAACCAAAACAAAC......", -- y=33
      "....SSSMMMAAAAACCAAAACAAC.......", -- y=34
      "......SSMMAAAAACCAAAACAC........", -- y=35
      "........SSMMAAACAAAACAC.........", -- y=36
      "..........SSMMACAAAACC..........", -- y=37
      "............CCCCAAACC...........", -- y=38
      "..............CCCCCC............", -- y=39
    }
    stampPropGrid(img, nImg, nil, ox, 18, BUTTRESS, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 7: Canyon Rim Overhang & Eroded Gully (~24px tall, sharp cantilevered cliff shelf + angular rubble!)
  do
    local col = 7
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local GULLY_RIM = {
      "........HHHHHHH.................", -- y=20 crisp flat jagged cliff rim overhang!
      "......HHDDDDDDDHH...............", -- y=21
      "....HHDDDDDDDDDDDMA.............", -- y=22
      "...HSSSSSSDDDDDSSMAA............", -- y=23 sharp cantilevered sandstone lip
      "...SSSSSMMCCCCMMMAAAC...........", -- y=24
      "....CCCEEEEEEECCCEAAAC..........", -- y=25 deep shadowed eroded gully throat!
      ".....CCEEKKKKEEECEAAAAC.........", -- y=26
      ".......CEKKKKEEECCAAAAC....HH...", -- y=27 + angular fallen cliff boulder on right
      ".......HSSCEEEECCCAAAACC..HDDM..", -- y=28
      "......HSSSMCCCCAAAACAAACC.HSSMA.", -- y=29
      ".....HSSSMMMAAAAAAAACAACCHSSMAC.", -- y=30
      ".....SSSMMMMAAAAAAAACAACCSSMMAC.", -- y=31 stepped sandstone gully wall
      "....HSSSMMMMAAAAACCAAAAAMSMMMAC.", -- y=32
      "....SSSMMMMMAAAAACCAAAAAMSMMAC..", -- y=33
      ".....SSSMMMMAAAAACCAAAAMMMMAC...", -- y=34
      ".......SSMMMAAAAACCAAAMMMMAC....", -- y=35
      ".........SSMMAAAACCAAAMMMAC.....", -- y=36
      "...........CCAAAACCAAMMMAC......", -- y=37
      ".............CCAAAAACCCAC.......", -- y=38
      "...............CCCCCCCC.........", -- y=39
    }
    stampPropGrid(img, nImg, nil, ox, 20, GULLY_RIM, ROCK_COL, ROCK_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Save native .aseprite & export crisp albedo + normal PNGs
  local asePath  = app.fs.joinPath(aseDir, "props_canyon_geology.aseprite")
  local pngPath  = app.fs.joinPath(sprDir, "props_canyon_geology.png")
  local normPath = app.fs.joinPath(sprDir, "props_canyon_geology_n.png")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(sprDir)
  spr:saveCopyAs(asePath)
  L.exportLayerPNG(spr, "albedo", pngPath)
  L.exportLayerPNG(spr, "normal", normPath)
  spr:close()
  print("Built props_canyon_geology: " .. pngPath)
end

-- ============================================================================
-- SHEET 2: PROTRUDING 3D CANYON MINERAL OUTCROPS (256 x 48 = 8 x 1 of 32 x 48)
--   cols 0..5 (SW/SE hillside slope mineral outcrops): sculpted with solid, broad,
--             grounded 3D sandstone boulder-mound cradles centered over the slope
--             contact anchor (16, 38) + shadow (16, 40) so they embed seamlessly into
--             smooth continuous corner-height hills (WALL_MINERAL_SLOPE_OFFSET = (16,38))!
--             SW cols (0,2,4) anchor back-right & thrust minerals sunlit SW;
--             SE cols (1,3,5) anchor back-left & thrust minerals cool-shaded SE.
--   cols 6..7 (surface outcrops): standard foot anchor (16,40), grounded cleanly on flat terrain!
-- ============================================================================
do
  local spr = L.newSprite(256, 48, { "albedo", "normal", "emissive" })
  local img  = L.getLayerImage(spr, "albedo", 1)
  local nImg = L.getLayerImage(spr, "normal", 1)
  local eImg = L.getLayerImage(spr, "emissive", 1)

  local MIN_COL = {
    -- Sandstone matrix
    H = C.canyon_hi,     -- #E6B894
    D = C.canyon_dust,   -- #C9A482
    S = C.canyon_sun,    -- #D6956E
    M = C.canyon_mid,    -- #BA7250
    A = C.canyon_shade,  -- #94543B
    C = C.canyon_deep,   -- #6E3E2E
    E = C.soil_deep,     -- #382317
    N = C.night_indigo,  -- #1E2538 deep geode cavity shadow
    I = C.ink,           -- #3B2820
    -- Coal anthracite
    q = C.coal_deep,     -- #25262E
    w = C.coal_mid,      -- #464A57
    z = C.steel_mid,     -- #82909E
    x = C.steel_light,   -- #B8C4CF sharp glossy coal cleavage glint
    -- Copper & verdigris patina
    v = C.copper_patina, -- #4E9B87 vivid turquoise verdigris patina!
    o = C.copper_mid,    -- #C4733B burnished copper ore
    p = C.copper_hi,     -- #E6A364 gleaming sunlit copper
    g = C.ochre_light,   -- #E0B46C metallic copper specular glint
    -- Rare Crystal cerulean-ice spires
    b = C.crystal_deep,  -- #4A8EB8 deep sapphire base facet
    c = C.crystal_mid,   -- #7BC8E6 luminous cerulean crystal face
    y = C.crystal_hi,    -- #D4F3FC dazzling ice-cyan spire core & ridge!
  }

  local MIN_NORM = {
    H = N_TOP_LIT, D = N_TOP_LIT, S = N_SW_FACE, M = N_FRONT,
    A = N_SE_FACE, C = N_SE_DEEP, E = N_UNDER, N = N_UNDER, I = N_SE_DEEP,
    q = N_ORE_SHADE, w = N_ORE_LIT, z = N_ORE_LIT, x = N_SW_BEVEL,
    v = N_FRONT, o = N_ORE_SHADE, p = N_ORE_LIT, g = N_TOP_LIT,
    b = N_CRYS_R, c = N_CRYS_L, y = N_CRYS_TIP,
  }

  local CRYSTAL_EMIT = {
    c = C.crystal_mid,
    y = C.crystal_hi,
  }

  -- Col 0: Coal Seam Hillside Crag Outcrop (SW sunlit slope — jagged anthracite monoliths erupting from angular stepped sandstone crag!)
  do
    local col = 0
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local COAL_SW = {
      "..........xw....................", -- y=16 razor-crisp upper anthracite spire!
      ".........xwwq...................", -- y=17
      "........xwwwqq..................", -- y=18
      ".......xwwqqqqq.................", -- y=19
      "....x.xwwqqzwwqq.....HH.........", -- y=20 + sharp jagged SW coal tooth & back-right sandstone crag tip!
      "...xwxwwqqqqwwqqq...HDDM........", -- y=21
      "...zwwwqqqqqqqqqqq.HSSMA........", -- y=22
      "...wwwqqqxwwqqqqqqHSSMMAC.......", -- y=23 bold glossy anthracite mass dominating upper silhouette!
      "....qqqqqwwqqqzwwqCCMMMAC.......", -- y=24 dark rock fissure seam separating ore from crag
      "...xwwqqqqqqqqwwqqCCMMAAAC......", -- y=25 + stepped lower SW coal shelf
      "..xwwwqqzwwqqqqqqqSMMMAAAC......", -- y=26
      "..zwwqqqwwqqqqqwwHSSMMAAAC......", -- y=27
      "..HqqqqqqqqqqqqqHSSMMMAAACC.....", -- y=28 sharp angular sunlit sandstone crag shoulder left!
      "..HSCCqqqqqqqqCCSSMMMMAAACC.....", -- y=29
      "..HSSMMCCqqqqCCSSSMMMMAAACC.....", -- y=30 crisp planar sunlit left facet vs shaded right facet!
      ".HSSSMMMCCCCCCSSSSMMMAAAACC.....", -- y=31 angular left talus ledge jutting onto slope
      ".SSSMMMMMCCCCSSSSMMMMAAAACC.....", -- y=32
      "..SSSMMMMMMMMSSSMMMMMAAAAC......", -- y=33 stepped horizontal bedding notch
      "...SSSMMMMMMMSSSMMMMAAAAAC......", -- y=34
      "....SSSMMMMMMSSMMMMAAAAAC.......", -- y=35
      ".....SSSMMMMMSSMMMMAAAACC.......", -- y=36 angular chiselled 2:1 rock-slab foot (NO potato curve!)
      ".......SSMMMMMMCCCAAAACC........", -- y=37
      ".........CCMMMMMAAAAACC.........", -- y=38 contact anchor (16,38) centered dead-flush on slope!
      "...........CCAAAAAAACC..........", -- y=39
      ".............CCCCCCCC...........", -- y=40
    }
    stampPropGrid(img, nImg, nil, ox, 16, COAL_SW, MIN_COL, MIN_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 1: Coal Seam Hillside Crag Outcrop (SE cool-shaded slope — asymmetric jagged anthracite peaks on faceted sandstone crag!)
  do
    local col = 1
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local COAL_SE = {
      "....................xw..........", -- y=16 razor-crisp upper anthracite peak!
      "...................xwwq.........", -- y=17
      "..................xwwwqq........", -- y=18
      ".................zwwqqqqq.......", -- y=19
      "........HH......xwwqqzwwqq.x....", -- y=20 + sharp sunlit back-left sandstone crag tooth & SE coal spur!
      ".......HDDM....zwwwqqqwwqqxwq...", -- y=21
      "......HSSMA...xwwqqqqqqqqqwwq...", -- y=22
      ".....HSSMMAC..wwwqqqzwwqqqqqq...", -- y=23 bold glossy anthracite mass dominating upper-right!
      ".....SSMMMAC.Cqqqqqqwwqqqqqqq...", -- y=24 dark fissure seam separating ore & rock
      "....HSSMMAAAACqqzwwqqqqqqqwwq...", -- y=25
      "....SSSMMAAAACqqqwwqqqzwwqqqq...", -- y=26 stepped lower SE coal shelf
      "...HSSSMMAAAAACCqqqqqqwwqqqMA...", -- y=27
      "...SSSMMMAAAAACCqqqqqqqqCCMAC...", -- y=28 sharp cool-shaded right sandstone buttress!
      "...SSSMMMAAAAAACCqqqqqCCMMMAC...", -- y=29
      "..HSSSMMMAAAAAAACCCCCCMMMMAAC...", -- y=30 crisp planar sunlit left edge vs shaded right cliff facets!
      "..SSSMMMMAAAAAAAACCCCMMMMMAAAC..", -- y=31 angular right talus ledge gripping SE slope
      "...SSSMMMAAAAAAAAACCMMMMMAAAC...", -- y=32
      "....SSSMMMAAAAAAAAACMMMMAAAAC...", -- y=33
      ".....SSSMMAAAAAAAAACMMMAAAAC....", -- y=34
      "......SSSMMAAAAAAAACMMAAAAC.....", -- y=35
      ".......SSMMAAAAAAAACMAAAACC.....", -- y=36 angular chiselled 2:1 rock-slab foot!
      ".........CCAAAAACCCAAAAACC......", -- y=37
      "...........CCAAAAAAAAAAACC......", -- y=38 contact anchor (16,38) centered dead-flush on slope!
      ".............CCAAAAAAAACC.......", -- y=39
      "...............CCCCCCCC.........", -- y=40
    }
    stampPropGrid(img, nImg, nil, ox, 16, COAL_SE, MIN_COL, MIN_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 2: Copper Lode Hillside Crag Outcrop (SW sunlit slope — gleaming copper monoliths + vivid turquoise verdigris in chiselled crag!)
  do
    local col = 2
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local COPPER_SW = {
      ".........gg.....................", -- y=16 sharp gleaming gold-copper ore crest!
      "........gpp.....................", -- y=17
      ".......gpppo....................", -- y=18
      "......gpppoov...................", -- y=19
      "....ggpppoovvv.......HH.........", -- y=20 + vivid turquoise verdigris seams & back-right sandstone crag peak!
      "...gppppooovvvv.....HDDM........", -- y=21
      "...pppoooovvvgpv...HSSMA........", -- y=22
      "...pooooovvvgppov.HSSMMAC.......", -- y=23 chunky burnished copper & verdigris blocks bursting SW!
      "....vooovvvpppoovvCCMMMAC.......", -- y=24 dark crevice framing copper against warm sandstone!
      "...vvgppvvpooooovvCCMMAAAC......", -- y=25 + lower gleaming copper knuckle + patina streak
      "..vvgpppovvoooovvvSMMMAAAC......", -- y=26
      "..vvpppoovvvvovvvHSSMMAAAC......", -- y=27
      "..HvvpoovvvvgpvvHSSMMMAAACC.....", -- y=28 sharp angular sunlit sandstone crag shoulder left!
      "..HSCCvvvvvvppvCCSSMMMMAAACC....", -- y=29
      "..HSSMMCCvvvvvCCSSSMMMMAAACC....", -- y=30 crisp planar sunlit left facet vs shaded right facet!
      ".HSSSMMMCCCCCCSSSSMMMMAAAACC....", -- y=31 angular left talus boulder jutting onto SW slope
      ".SSSMMMMMCCCCSSSSMMMMMAAAACC....", -- y=32
      "..SSSMMMMMMMMSSSMMMMMAAAAAC.....", -- y=33 stepped horizontal bedding seam
      "...SSSMMMMMMMSSSMMMMMAAAAC......", -- y=34
      "....SSSMMMMMMSSMMMMMAAAAC.......", -- y=35
      ".....SSSMMMMMSSMMMMAAAACC.......", -- y=36 angular chiselled 2:1 rock-slab foot!
      ".......SSMMMMMMCCCAAAACC........", -- y=37
      ".........CCMMMMMAAAAACC.........", -- y=38 contact anchor (16,38) centered dead-flush on slope!
      "...........CCAAAAAAACC..........", -- y=39
      ".............CCCCCCCC...........", -- y=40
    }
    stampPropGrid(img, nImg, nil, ox, 16, COPPER_SW, MIN_COL, MIN_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 3: Copper Lode Hillside Crag Outcrop (SE cool-shaded slope — asymmetric gleaming copper + vivid turquoise verdigris on faceted crag!)
  do
    local col = 3
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local COPPER_SE = {
      "....................gg..........", -- y=16 sharp gleaming gold-copper ore crest!
      "...................gpp..........", -- y=17
      "..................gpppo.........", -- y=18
      ".................vvpppoo........", -- y=19
      "........HH......vvvgpppoog......", -- y=20 + sharp sunlit back-left sandstone crag peak & SE copper block!
      ".......HDDM....vvvvgpppppo......", -- y=21
      "......HSSMA...vvgpvvpppoooo.....", -- y=22
      ".....HSSMMAC..vvgppvvooooov.....", -- y=23 chunky burnished copper & turquoise patina bursting SE!
      ".....SSMMMAC.Cvvpppoovvvoovv....", -- y=24 dark crevice separating metallic copper from sandstone!
      "....HSSMMAAAACvvpoooovvggpv.....", -- y=25
      "....SSSMMAAAACvvvoooovvgppov....", -- y=26 lower gleaming copper chunk + patina weep
      "...HSSSMMAAAAACCvvvovvvvppovA...", -- y=27
      "...SSSMMMAAAAACCvvgpvvvvvvMAC...", -- y=28 sharp cool-shaded right sandstone buttress!
      "...SSSMMMAAAAAACCvppvvvvCCMMAC..", -- y=29
      "..HSSSMMMAAAAAAACCCCCCCCMMMAAC..", -- y=30 crisp planar sunlit left edge vs shaded right rock facets!
      "..SSSMMMMAAAAAAAACCCCMMMMMAAAC..", -- y=31 angular right talus ledge gripping SE slope
      "...SSSMMMAAAAAAAAACCMMMMMAAAC...", -- y=32
      "....SSSMMMAAAAAAAAACMMMMAAAAC...", -- y=33
      ".....SSSMMAAAAAAAAACMMMAAAAC....", -- y=34
      "......SSSMMAAAAAAAACMMAAAAC.....", -- y=35
      ".......SSMMAAAAAAAACMAAAACC.....", -- y=36 angular chiselled 2:1 rock-slab foot!
      ".........CCAAAAACCCAAAAACC......", -- y=37
      "...........CCAAAAAAAAAAACC......", -- y=38 contact anchor (16,38) centered dead-flush on slope!
      ".............CCAAAAAAAACC.......", -- y=39
      "...............CCCCCCCC.........", -- y=40
    }
    stampPropGrid(img, nImg, nil, ox, 16, COPPER_SE, MIN_COL, MIN_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 4: Rare Crystal Spire Hillside Crag (SW sunlit slope — towering cerulean-ice spires erupting from angular fractured crag + emit!)
  do
    local col = 4
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local CRYSTAL_SW = {
      "............yy..................", -- y=13 towering central cerulean-ice crystal spire!
      "...........yyc..................", -- y=14
      "...........yycb.................", -- y=15
      "..........yyccb.................", -- y=16
      "..........yyccb....y............", -- y=17 + right flanking crystal spire
      "......y...yyccbb..yyc...........", -- y=18 + outward SW crystal lance jutting sunlit left!
      ".....yyc..yyccbb..yycb..........", -- y=19
      ".....yycb.yyccbb.yyccb..........", -- y=20
      "....yyccb.yyccbb.yyccb...HH.....", -- y=21 + sharp angular back-right sandstone crag tooth!
      "....yyccbb.yyccbb.yycbb.HDDM....", -- y=22
      "....yyccbb.yyccbb.yccbbHSSMA....", -- y=23
      "...HyccbbbyyccbbbyyccbbSSMMAC...", -- y=24 chiselled fractured sandstone geode walls!
      "..HSMNccbbbyccbbbycbbNHSSMMAC...", -- y=25
      "..HSMMNbbbbNbbbbbbbNNHSSMMAAAC..", -- y=26 deep indigo geode pocket cradling crystal roots!
      "..SSMMNNyycNNyycbNNNNSSMMMAAAC..", -- y=27 + glinting front crystal shards jutting outward!
      ".HSSMMMNNyycbNyycbbNNSSMMMAAACC.", -- y=28 angular left talus shoulder + right rock buttress
      ".SSSMMMMNNccbNNcbbNNSSMMMMAAACC.", -- y=29
      "..SSSMMMMNNNNNNNNNNSSMMMMAAAAC..", -- y=30 crisp planar sunlit left rock vs cool-shaded right facets!
      "...SSSMMMMMMNNNNMMSSMMMMMAAAAC..", -- y=31
      "...HSSSMMMMMCCCCCSSMMMMMMAAAAC..", -- y=32 stepped horizontal bedding seam
      "....SSSMMMMMMMMMSSMMMMMMAAAACC..", -- y=33 angular chiselled 2:1 rock-slab foot (NO rounded bowl!)
      ".....SSSMMMMMMMSSMMMMMMAAAACC...", -- y=34
      "......SSSMMMMMMSMMMMMMAAAACC....", -- y=35
      "........SSSMMMMMCCMMMAAAACC.....", -- y=36
      "..........CCMMMMMMAAAAAACC......", -- y=37
      "............CCAAAAAAAAACC.......", -- y=38 contact anchor (16,38) centered dead-flush on slope!
      "..............CCCCCCCC..........", -- y=39
    }
    stampPropGrid(img, nImg, eImg, ox, 13, CRYSTAL_SW, MIN_COL, MIN_NORM, CRYSTAL_EMIT, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 5: Rare Crystal Spire Hillside Crag (SE cool-shaded slope — asymmetric towering cerulean-ice spires on faceted crag + emit!)
  do
    local col = 5
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local CRYSTAL_SE = {
      "..................yy............", -- y=13 towering central cerulean-ice crystal spire!
      ".................yyc............", -- y=14
      ".................yycb...........", -- y=15
      "................yyccb...........", -- y=16
      "............y...yyccb...........", -- y=17 + left flanking crystal spire
      "...........yyc..yyccbb...y......", -- y=18 + outward SE crystal lance jutting right!
      "..........yycb..yyccbb..yyc.....", -- y=19
      "..........yyccb.yyccbb.yycb.....", -- y=20
      ".....HH...yyccb.yyccbb.yyccb....", -- y=21 + sharp sunlit angular back-left sandstone crag tooth!
      "....HDDM..yyccbb.yyccbb.yycbb...", -- y=22
      "...HSSMA..yyccbb.yyccbb.yccbb...", -- y=23
      "..HSSMMAC.yccbbbyyccbbbyyccbbA..", -- y=24 chiselled fractured cool-shaded sandstone geode walls!
      "..HSSMMAC.NccbbbyccbbbycbbNMAC..", -- y=25
      "..SSSMMAACNNbbbbNbbbbbbbNNMMAC..", -- y=26 deep indigo geode pocket cradling crystal roots!
      "..SSSMMMAAANNyycNNyycbNNNMMMAC..", -- y=27 + glinting front crystal shards jutting outward!
      ".HSSSMMMAAANNyycbNyycbbNMMMMACC.", -- y=28 angular left buttress + right talus shoulder!
      ".SSSMMMMAAAANNccbNNcbbNMMMMAAAC.", -- y=29
      "..SSSMMMAAAANNNNNNNNNNMMMMAAAAC.", -- y=30 crisp planar sunlit left edge vs cool-shaded right facets!
      "...SSSMMAAAAAMMNNNNMMMMMMMAAAAC.", -- y=31
      "...SSSMMAAAACCCCCMMMMMMMMAAAAC..", -- y=32 stepped horizontal bedding seam
      "....SSSMMAAAAMMMMMMMMMMMAAAACC..", -- y=33 angular chiselled 2:1 rock-slab foot!
      ".....SSSMMAAAAMMMMMMMMMAAAACC...", -- y=34
      "......SSSMMAAAAMMMMMMMAAAACC....", -- y=35
      "........SSMMAAAACCMMMAAAACC.....", -- y=36
      "..........CCAAAAAAMMAAAAACC.....", -- y=37
      "............CCAAAAAAAAACC.......", -- y=38 contact anchor (16,38) centered dead-flush on slope!
      "..............CCCCCCCCC.........", -- y=39
    }
    stampPropGrid(img, nImg, eImg, ox, 13, CRYSTAL_SE, MIN_COL, MIN_NORM, CRYSTAL_EMIT, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 6: Surface Coal & Copper Boulder Outcrop (~22px tall, jagged fractured crags around dual ores!)
  do
    local col = 6
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local SURFACE_ORE = {
      "..........xww...................", -- y=20 angular dark anthracite coal crag!
      ".........xwwwq..................", -- y=21
      "........zwwqqqq.................", -- y=22
      ".......xwwqqzwwq.....ggp........", -- y=23 + jagged copper + verdigris crag right!
      "......xwwqqqwwqqq...gpppo.......", -- y=24
      "...HH.wwqqqqqqqwwq.vvpppoov.....", -- y=25 jagged sandstone crag teeth framing ores
      "..HSMwwqqqzwwqqqqqvvgppooovv....", -- y=26
      "..HSMMqqqxwwqqqqqvvpppoooovvA...", -- y=27
      "..SSMMqqqqqqqqqvvvppoooovvvAAC..", -- y=28
      "...SMMMqqqzwwqvvvpoooovvvMMAAC..", -- y=29
      "..HSSMMqqqwwqqvvvvooovvvMMAAAC..", -- y=30 angular stepped sandstone base ledges
      "..SSSMMMqqqqqvvvvgpovvvMMMAAAC..", -- y=31
      "..SSSMMMMqqqvvvvppovvvMMMMAAAC..", -- y=32
      "...SSSMMMMMvvvvvvovvvMMMMAAAAC..", -- y=33
      "....SSSMMMMMMMvvvvvMMMMMMAAAAC..", -- y=34
      ".....SSSMMMMMMMMMMMMMMMMAAAACC..", -- y=35
      ".......SSSMMMMMMMMMMMMMAAAACC...", -- y=36
      ".........SSSMMMMMMMMMMAAAACC....", -- y=37
      "...........CCMMMMMMMMAAAACC.....", -- y=38
      ".............CCAAAAAAACCCC......", -- y=39
      "...............CCCCCCCCCC.......", -- y=40
    }
    stampPropGrid(img, nImg, nil, ox, 20, SURFACE_ORE, MIN_COL, MIN_NORM, nil, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Col 7: Surface Rare Crystal Geode Spire (~28px tall, angular jagged rock crag cradle + emit!)
  do
    local col = 7
    local ox = col * 32
    local clip = { ox, 0, ox + 31, 47 }
    local CRYSTAL_GEODE = {
      "...............yy...............", -- y=15 towering central cerulean crystal spire!
      "..............yyc...............", -- y=16
      "..............yycb..............", -- y=17
      ".............yyccb..............", -- y=18
      ".............yyccb....y.........", -- y=19 + right flanking spire
      ".........y...yyccbb..yyc........", -- y=20 + left flanking spire
      "........yyc..yyccbb..yycb.......", -- y=21
      "........yycb.yyccbb.yyccb.......", -- y=22
      ".......yyccb.yyccbb.yyccb.......", -- y=23
      ".......yyccbb.yyccbb.yycbb......", -- y=24
      "....HH.yyccbb.yyccbb.yccbb..HH..", -- y=25 jagged angular split canyon crag teeth!
      "...HSMHyyccbbbyyccbbbyccbbAHMA..", -- y=26
      "...HSMNyccbbbyyccbbbycbbNAMAAC..", -- y=27
      "...SSMMNcccbbbyccbbbccbNNMMAAC..", -- y=28
      "....SMMNNbbbbNNbbbbbbbNNMMAAAC..", -- y=29
      "...HSSMMNNyycNNyycbNNNNMMMAAAC..", -- y=30 + front crystal shard glinting out!
      "...SSSMMNNyycbNyycbbNNMMMMAAAC..", -- y=31
      "....SSMMMNNccbNNcbbNNMMMMAAAAC..", -- y=32 angular 2:1 stepped rock base
      ".....SSMMMNNNNNNNNNNMMMMAAAACC..", -- y=33
      ".......SSMMMMMNNNNMMMMMAAAACC...", -- y=34
      ".........SSMMMMMMMMMMMAAAACC....", -- y=35
      "...........CCMMMMMMMMAAAACC.....", -- y=36
      ".............CCAAAAAAACCCC......", -- y=37
      "...............CCCCCCCCCC.......", -- y=38
    }
    stampPropGrid(img, nImg, eImg, ox, 15, CRYSTAL_GEODE, MIN_COL, MIN_NORM, CRYSTAL_EMIT, clip)
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 31, 47)
  end

  -- Save native .aseprite & export crisp albedo, normal, and emissive PNGs
  local asePath  = app.fs.joinPath(aseDir, "props_canyon_minerals.aseprite")
  local pngPath  = app.fs.joinPath(sprDir, "props_canyon_minerals.png")
  local normPath = app.fs.joinPath(sprDir, "props_canyon_minerals_n.png")
  local emitPath = app.fs.joinPath(sprDir, "props_canyon_minerals_emit.png")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(sprDir)
  spr:saveCopyAs(asePath)
  L.exportLayerPNG(spr, "albedo", pngPath)
  L.exportLayerPNG(spr, "normal", normPath)
  L.exportLayerPNG(spr, "emissive", emitPath)
  spr:close()
  print("Built props_canyon_minerals: " .. pngPath)
end

-- ============================================================================
-- SHEET 3: LARGE IRREGULAR MULTI-TILE TECTONIC CANYON FISSURES
-- (256 x 64 = 4 cols x 1 row of 64 x 64, center/foot anchor (32, 36))
-- Fits cleanly inside the 2x2 isometric diamond (width 64, height 32, center (31.5, 35.5))
-- across ALL 4 camera rotations (0..3), with ZERO harsh outer oval rings and ZERO 1x1 strays!
--   col 0: Jagged S-Curve Fault Chasm (SW-NE) + asymmetric forked side cracks
--   col 1: Forked Y-Branch Canyon Fracture (NW-SE) + splintering offshoots
--   col 2: Wide Gaping Tectonic Crevasse (Irregular Z-Zigzag) + jagged rim overhang tooth
--   col 3: Splintered Tectonic Sink-Rift (Asymmetric 4-way Star-Crack)
-- ============================================================================
do
  local spr = L.newSprite(256, 64, { "albedo", "normal" })
  local img  = L.getLayerImage(spr, "albedo", 1)
  local nImg = L.getLayerImage(spr, "normal", 1)

  -- Signed distance from pixel (x, y) to polyline segment (ax, ay) -> (bx, by),
  -- with isometric Y-foreshortening (2:1 perspective!) and per-vertex variable half-width!
  local function segDistIso(x, y, ax, ay, bx, by, wa, wb)
    local vx = bx - ax
    local vy = (by - ay) * 1.55 -- slightly foreshortened vertical depth for crisp 2:1 rift width
    local wx = x - ax
    local wy = (y - ay) * 1.55
    local len2 = vx * vx + vy * vy
    local t = 0.0
    if len2 > 1e-4 then
      t = math.max(0.0, math.min(1.0, (wx * vx + wy * vy) / len2))
    end
    local dx = wx - vx * t
    local dy = wy - vy * t
    local d = math.sqrt(dx * dx + dy * dy)
    local w = wa + (wb - wa) * t
    return d - w, t, vx, (by - ay)
  end

  -- Check if (lx, ly) lies cleanly inside the 2x2 isometric diamond centered at (31.5, 35.5)
  local function in2x2Diamond(lx, ly, margin)
    margin = margin or 0.0
    local u = math.abs(lx - 31.5) / (31.0 - margin)
    local v = math.abs(ly - 35.5) / (15.5 - margin * 0.5)
    return (u + v) <= 1.0
  end

  -- Build one dramatic irregular tectonic fissure inside 64x64 cell at colIdx (0..3)
  local function buildLargeFissure(colIdx, branches, pockets, rubbleClusters, seed)
    local ox = colIdx * 64
    -- Pass 1: Evaluate jagged irregular chasm opening mask & hairline crack mask in 64x64 local grid
    local isOpen  = {}
    local isCrack = {}
    local segSlope = {} -- stores tangent slope for SW-sunlit vs SE-shaded inner wall lighting

    for ly = 0, 63 do
      isOpen[ly] = {}
      isCrack[ly] = {}
      segSlope[ly] = {}
      for lx = 0, 63 do
        if in2x2Diamond(lx, ly, 1.4) then
          local bestD = 999.0
          local bestSlope = 0.0
          -- Crisp jagged tectonic edge roughness (2px-clustered rock fracture teeth, never smooth curves!)
          local nCoarse = (L.fbm2D(lx * 0.24 + seed * 0.13, ly * 0.34 + seed * 0.07, seed) - 0.5) * 2.5
          local nTooth  = ((L.hash(math.floor(lx / 2), math.floor(ly / 2), seed + 71) % 100) / 100.0 - 0.5) * 1.45
          local jag = nCoarse + nTooth

          for _, br in ipairs(branches) do
            for i = 1, #br - 1 do
              local p0, p1 = br[i], br[i + 1]
              local d, _, dvx, dvy = segDistIso(lx, ly, p0[1], p0[2], p1[1], p1[2], p0[3], p1[3])
              -- Scale edge jitter gently when segment is thick vs razor-narrow tip
              local localW = math.max(p0[3], p1[3])
              local effD = d + jag * math.min(1.0, 0.32 + localW * 0.22)
              if effD < bestD then
                bestD = effD
                bestSlope = (math.abs(dvx) > 0.1) and (dvy / dvx) or 0.0
              end
            end
          end

          -- Optional irregular gaping tectonic sink pockets (jagged asymmetric rock collapse voids)
          if pockets then
            for _, pk in ipairs(pockets) do
              local dx = (lx - pk[1]) / pk[3]
              local dy = (ly - pk[2]) / pk[4]
              local d = (math.sqrt(dx * dx + dy * dy) - 1.0) * math.min(pk[3], pk[4]) + jag * 0.95
              if d < bestD then
                bestD = d
                bestSlope = (lx - pk[1]) < 0 and -0.5 or 0.5
              end
            end
          end

          if bestD <= 0.0 then
            isOpen[ly][lx] = true
            segSlope[ly][lx] = bestSlope
          elseif bestD <= 0.85 and in2x2Diamond(lx, ly, 2.0) then
            -- Narrow jagged fracture stress-crack tips
            isCrack[ly][lx] = true
            segSlope[ly][lx] = bestSlope
          end
        end
      end
    end

    -- Pass 2: Paint chasm interiors (visible stepped vertical back cliff strata + abyssal dark depths)
    --         and organic broken sunlit sandstone lips (ZERO uniform black outer ring!)
    for ly = 1, 62 do
      for lx = 1, 62 do
        local px = ox + lx
        local py = ly
        if isOpen[ly][lx] then
          -- Measure straight-up distance to the north/back rim of this chasm opening
          local dyTop = 0
          while dyTop < 8 and (ly - dyTop - 1) >= 0 and isOpen[ly - dyTop - 1][lx] do
            dyTop = dyTop + 1
          end
          -- Measure straight-down distance to south/front brink
          local dyBot = 0
          while dyBot < 6 and (ly + dyBot + 1) <= 63 and isOpen[ly + dyBot + 1][lx] do
            dyBot = dyBot + 1
          end
          -- Measure horizontal openness (narrow lightning slit vs gaping multi-step chasm!)
          local openL = isOpen[ly][lx - 1] and 1 or 0
          local openR = isOpen[ly][lx + 1] and 1 or 0
          local openL2 = (lx >= 2 and isOpen[ly][lx - 2]) and 1 or 0
          local openR2 = (lx <= 61 and isOpen[ly][lx + 2]) and 1 or 0
          local spanY = dyTop + dyBot + 1
          local spanX = 1 + openL + openR + openL2 + openR2

          -- Determine whether the back wall at this pixel faces sunlit-SW (left-front) or shaded-SE (right-front)
          local rimY = ly - dyTop
          local rimOpenL = (lx >= 2 and rimY >= 1 and isOpen[rimY - 1][lx - 2]) and 1 or 0
          local rimOpenR = (lx <= 61 and rimY >= 1 and isOpen[rimY - 1][lx + 2]) and 1 or 0
          -- If solid rock sits to our upper-right (rimOpenR == 0) and open to upper-left -> wall faces SW (sunlit!)
          local sunlitWall = (rimOpenR == 0 and rimOpenL == 1) or (segSlope[ly][lx] < -0.15)
          local h = L.hash(math.floor(lx / 2), ly, seed + 131) % 100

          local col, nCol
          if spanY <= 2 or spanX <= 2 then
            -- Narrow jagged fracture split: razor-crisp dark tectonic crack!
            if dyTop == 0 and spanY == 2 then
              col  = sunlitWall and C.canyon_deep or C.soil_deep
              nCol = sunlitWall and N_SW_FACE or N_SE_DEEP
            else
              col  = C.ink_deep
              nCol = N_CHASM
            end
          elseif dyTop == 0 then
            -- Upper brink of visible back chasm drop wall
            if sunlitWall then
              col  = (h < 42) and C.canyon_sun or C.canyon_mid
              nCol = N_SW_FACE
            else
              col  = (h < 45) and C.canyon_shade or C.canyon_deep
              nCol = N_SE_FACE
            end
          elseif dyTop == 1 then
            -- Stepped upper inner cliff stratum
            if sunlitWall then
              col  = (h < 38) and C.canyon_mid or C.canyon_shade
              nCol = N_SW_FACE
            else
              col  = (h < 42) and C.canyon_deep or C.soil_deep
              nCol = N_SE_DEEP
            end
          elseif dyTop == 2 and spanY >= 5 then
            -- Lower shadowed rock shelf plunging into abyss
            col  = sunlitWall and C.canyon_deep or C.soil_deep
            nCol = N_UNDER
          elseif dyTop == 3 and spanY >= 6 and (h < 35) then
            -- Subtle jagged deep ledge hint inside widest chasm pocket
            col  = C.soil_deep
            nCol = N_UNDER
          else
            -- Deep abyssal chasm floor (#2C1D17 / #382317)
            col  = (dyBot == 0 and spanY >= 5) and C.soil_deep or C.ink_deep
            nCol = N_CHASM
          end

          L.px(img, px, py, col)
          L.px(nImg, px, py, nCol)
        end
      end
    end

    -- Pass 3: Broken sunlit sandstone fracture lips + subtle stress-cracks framing the rift organically!
    -- NO uniform dark oval ring! Only broken warm ochre rock brinks & jagged fracture teeth.
    for ly = 2, 61 do
      for lx = 2, 61 do
        if not isOpen[ly][lx] and in2x2Diamond(lx, ly, 1.0) then
          local openAbove = isOpen[ly - 1][lx]
          local openAbove2 = (ly >= 2) and isOpen[ly - 2][lx]
          local openBelow = isOpen[ly + 1][lx]
          local openBelow2 = (ly <= 61) and isOpen[ly + 2][lx]
          local openLeft  = isOpen[ly][lx - 1]
          local openRight = isOpen[ly][lx + 1]
          local h = L.hash(math.floor(lx / 2), math.floor(ly / 2), seed + 211) % 100
          local hPx = L.hash(lx, ly, seed + 257) % 100

          local col, nCol = nil, nil
          if openAbove then
            -- Front/south chasm brink: catches crisp upper-left sunlight right before the abyss drop!
            if h < 58 then
              col, nCol = C.canyon_hi, N_TOP_LIT
            elseif h < 86 then
              col, nCol = C.canyon_dust, N_TOP_LIT
            else
              col, nCol = C.canyon_sun, N_SW_BEVEL
            end
          elseif openAbove2 and h < 44 then
            -- Broken outer sandstone lip chip just south of brink (feathered into ground!)
            col, nCol = (hPx < 55) and C.canyon_dust or C.canyon_sun, N_TOP_LIT
          elseif openBelow then
            -- North/back rim brow just before rock plunges down into chasm!
            if h < 45 then
              col, nCol = C.canyon_hi, N_TOP_LIT
            elseif h < 78 then
              col, nCol = C.canyon_sun, N_SW_BEVEL
            else
              col, nCol = C.canyon_shade, N_SE_FACE
            end
          elseif openBelow2 and h < 34 then
            col, nCol = C.canyon_dust, N_TOP_LIT
          elseif openLeft or openRight then
            -- Side jagged edge lip
            if openRight then
              col, nCol = (h < 55) and C.canyon_dust or C.canyon_sun, N_SW_BEVEL
            else
              col, nCol = (h < 50) and C.canyon_mid or C.canyon_shade, N_SE_FACE
            end
          elseif isCrack[ly][lx] then
            -- Hairline jagged crack offshoot (only where adjacent to another crack/open pixel!)
            local adjOpen = isOpen[ly - 1][lx - 1] or isOpen[ly - 1][lx + 1]
              or isOpen[ly + 1][lx - 1] or isOpen[ly + 1][lx + 1]
              or isCrack[ly - 1][lx] or isCrack[ly + 1][lx]
              or isCrack[ly][lx - 1] or isCrack[ly][lx + 1]
            if adjOpen and h < 62 then
              col, nCol = (hPx < 45) and C.canyon_deep or C.canyon_shade, N_UNDER
            end
          end

          if col then
            L.px(img, ox + lx, ly, col)
            L.px(nImg, ox + lx, ly, nCol)
          end
        end
      end
    end

    -- Pass 4: Hand-placed shattered sandstone rubble chips near wide chasm rims (3-5px solid clusters, 0 strays!)
    if rubbleClusters then
      for _, rb in ipairs(rubbleClusters) do
        local rx, ry, big = rb[1], rb[2], rb[3]
        if in2x2Diamond(rx, ry, 2.5) and not isOpen[ry][rx] then
          L.px(img, ox + rx,     ry - 1, C.canyon_hi)
          L.px(nImg, ox + rx,    ry - 1, N_TOP_LIT)
          L.px(img, ox + rx + 1, ry - 1, C.canyon_dust)
          L.px(nImg, ox + rx + 1, ry - 1, N_TOP_LIT)
          L.px(img, ox + rx,     ry,     C.canyon_sun)
          L.px(nImg, ox + rx,    ry,     N_SW_FACE)
          L.px(img, ox + rx + 1, ry,     C.canyon_shade)
          L.px(nImg, ox + rx + 1, ry,    N_SE_FACE)
          L.px(img, ox + rx,     ry + 1, C.canyon_deep)
          L.px(nImg, ox + rx,    ry + 1, N_UNDER)
          L.px(img, ox + rx + 1, ry + 1, C.canyon_deep)
          L.px(nImg, ox + rx + 1, ry + 1, N_UNDER)
          if big then
            L.px(img, ox + rx - 1, ry,     C.canyon_dust)
            L.px(nImg, ox + rx - 1, ry,    N_SW_BEVEL)
            L.px(img, ox + rx + 2, ry,     C.canyon_deep)
            L.px(nImg, ox + rx + 2, ry,    N_SE_DEEP)
          end
        end
      end
    end

    -- Pass 5: Clean up any single isolated 1x1 pixels (guarantees strays == 0!)
    for ly = 1, 62 do
      for lx = 1, 62 do
        if L.isOpaque(L.getPx(img, ox + lx, ly)) then
          local nbrs = 0
          for dy = -1, 1 do
            for dx = -1, 1 do
              if not (dx == 0 and dy == 0) then
                if L.isOpaque(L.getPx(img, ox + lx + dx, ly + dy)) then
                  nbrs = nbrs + 1
                end
              end
            end
          end
          if nbrs == 0 then
            L.px(img, ox + lx, ly, L.TRANSPARENT)
            L.px(nImg, ox + lx, ly, L.TRANSPARENT)
          end
        end
      end
    end
  end

  -- Col 0: Jagged S-Curve Fault Chasm (SW-NE, ~54px wide, asymmetric lightning rift + forked offshoots!)
  buildLargeFissure(0, {
    -- Main sweeping S-curve tectonic fault
    {
      { 8,  39, 0.7 },
      { 15, 41, 1.8 },
      { 23, 38, 3.1 },
      { 31, 33, 4.0 },
      { 38, 36, 3.2 },
      { 47, 34, 2.0 },
      { 56, 31, 0.6 },
    },
    -- Uneven NW branching fracture crack
    {
      { 29, 34, 2.0 },
      { 25, 29, 1.3 },
      { 29, 24, 0.6 },
    },
    -- Jagged SE offshoot stress crack
    {
      { 37, 37, 1.8 },
      { 41, 42, 1.2 },
      { 36, 46, 0.5 },
    },
  }, {
    { 31, 34, 5.5, 3.4 },
  }, {
    { 21, 33, true }, { 40, 31, false }, { 26, 43, true },
  }, 6101)

  -- Col 1: Forked Y-Branch Canyon Fracture (NW-SE, ~54px wide, gaping central fork + 3 splintering arms!)
  buildLargeFissure(1, {
    -- Main NW trunk tearing into central fork
    {
      { 12, 31, 0.7 },
      { 20, 32, 2.1 },
      { 27, 36, 3.6 },
      { 34, 36, 4.1 },
    },
    -- East-SE wide jagged branch
    {
      { 34, 36, 3.6 },
      { 43, 35, 2.8 },
      { 50, 39, 1.9 },
      { 57, 37, 0.6 },
    },
    -- South-SW crooked secondary branch
    {
      { 31, 37, 2.6 },
      { 27, 42, 2.0 },
      { 21, 45, 1.3 },
      { 16, 44, 0.5 },
    },
    -- Sharp NE splinter crack
    {
      { 35, 34, 1.6 },
      { 40, 29, 1.0 },
      { 36, 25, 0.5 },
    },
  }, {
    { 33, 36, 5.2, 3.5 },
  }, {
    { 24, 28, false }, { 43, 41, true }, { 19, 38, false },
  }, 6203)

  -- Col 2: Wide Gaping Tectonic Crevasse (Irregular Z-Zigzag, ~56px wide, deep stepped abyss + rubble!)
  buildLargeFissure(2, {
    -- Dramatic Z-dogleg gaping canyon crevasse
    {
      { 7,  36, 0.8 },
      { 15, 33, 2.5 },
      { 23, 31, 3.6 },
      { 30, 36, 4.6 },
      { 38, 41, 3.9 },
      { 47, 39, 2.5 },
      { 56, 35, 0.7 },
    },
    -- Short jagged SW tear off first bend
    {
      { 22, 33, 1.9 },
      { 17, 40, 1.3 },
      { 22, 44, 0.6 },
    },
    -- Sharp NE fracture splinter off second bend
    {
      { 41, 39, 1.8 },
      { 44, 31, 1.1 },
      { 40, 26, 0.5 },
    },
  }, {
    { 31, 37, 6.2, 4.0 },
    { 38, 40, 4.5, 2.8 },
  }, {
    { 33, 28, true }, { 26, 43, true }, { 49, 32, false },
  }, 6311)

  -- Col 3: Splintered Tectonic Sink-Rift (Asymmetric Star-Crack, ~54px wide, jagged polygonal chasm + 4 arms!)
  buildLargeFissure(3, {
    -- West-NW jagged spider crack
    {
      { 30, 35, 3.5 },
      { 20, 33, 2.2 },
      { 12, 36, 1.3 },
      { 7,  35, 0.5 },
    },
    -- North-NE splintering crack
    {
      { 31, 34, 2.6 },
      { 35, 29, 1.8 },
      { 31, 24, 1.0 },
      { 36, 22, 0.5 },
    },
    -- East-SE gaping jagged arm
    {
      { 33, 36, 3.4 },
      { 43, 38, 2.4 },
      { 51, 36, 1.5 },
      { 57, 37, 0.5 },
    },
    -- South-SW crooked fracture arm
    {
      { 29, 37, 2.5 },
      { 25, 42, 1.8 },
      { 31, 46, 1.1 },
      { 29, 49, 0.5 },
    },
  }, {
    { 31, 35, 6.6, 4.2 },
    { 26, 36, 4.2, 2.8 },
  }, {
    { 22, 28, true }, { 42, 31, true }, { 39, 44, false }, { 16, 40, false },
  }, 6427)

  -- Save native .aseprite & export crisp albedo + normal PNGs
  local asePath  = app.fs.joinPath(aseDir, "props_canyon_fissures.aseprite")
  local pngPath  = app.fs.joinPath(sprDir, "props_canyon_fissures.png")
  local normPath = app.fs.joinPath(sprDir, "props_canyon_fissures_n.png")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(sprDir)
  spr:saveCopyAs(asePath)
  L.exportLayerPNG(spr, "albedo", pngPath)
  L.exportLayerPNG(spr, "normal", normPath)
  spr:close()
  print("Built props_canyon_fissures: " .. pngPath)
end

-- ============================================================================
-- SHEET 4: SOARING IRREGULAR CANYON MOUNTAIN PEAKS & SLOPED CLIFF BUTTRESSES
-- (256 x 64 = 4 cols x 1 row of 64 x 64, foot anchor (32, 52))
-- Breaks blocky isometric diamond silhouettes into dramatic Studio Ghibli rocky mountains!
--   col 0: Soaring Jagged Sandstone Peak Crown (~56px tall, asymmetric summit + spurs)
--   col 1: Sweeping Sloped Rock Escarpment / Cliff Buttress (SW sunlit diagonal flank)
--   col 2: Sweeping Sloped Rock Escarpment / Cliff Buttress (SE cool-shaded diagonal flank)
--   col 3: Monumental Twin-Crag Rock Massif / Overhanging Tor (~54px tall double-spire tor)
-- ============================================================================
do
  local spr = L.newSprite(256, 64, { "albedo", "normal" })
  local img  = L.getLayerImage(spr, "albedo", 1)
  local nImg = L.getLayerImage(spr, "normal", 1)

  -- Evaluate piecewise-linear profile x(y) from a sorted list of {y, x} control vertices
  local function evalProfile(pts, y)
    if y <= pts[1][1] then return pts[1][2] end
    for i = 1, #pts - 1 do
      local y0, x0 = pts[i][1], pts[i][2]
      local y1, x1 = pts[i + 1][1], pts[i + 1][2]
      if y <= y1 then
        if y1 == y0 then return x0 end
        local t = (y - y0) / (y1 - y0)
        return x0 + (x1 - x0) * t
      end
    end
    return pts[#pts][2]
  end

  -- Paint one faceted 3D rock spire / buttress prism into [ox..ox+63, 0..63]
  -- spec = {
  --   yTop, yBot,
  --   leftPts = {{y,x},...}, rightPts = {{y,x},...}, spinePts = {{y,x},...},
  --   baseCenterX, baseY, baseSlopeL, baseSlopeR, -- 2:1 grounded bottom V-skirt!
  --   strataTilt, strataStep, shadeBias ("normal"|"sunlit"|"shaded"),
  --   overhangY (optional shelf undercut), seed
  -- }
  local function drawRockPrism(ox, spec)
    local seed = spec.seed or 7001
    local tilt = spec.strataTilt or 0.35
    local step = spec.strataStep or 7
    local bias = spec.shadeBias or "normal"
    local yTop = spec.yTop
    local yBot = spec.yBot

    for ly = yTop, yBot do
      local xL = math.floor(evalProfile(spec.leftPts, ly) + 0.5)
      local xR = math.floor(evalProfile(spec.rightPts, ly) + 0.5)
      local xSp = evalProfile(spec.spinePts, ly)
      -- Crisp stepped rock edge modulation (2px rock fracture ledges, never smooth blobs)
      local jitL = ((L.hash(math.floor(ly / 2), 3, seed) % 3) - 1)
      local jitR = ((L.hash(math.floor(ly / 2), 7, seed + 13) % 3) - 1)
      if ly > yTop + 2 and ly < yBot - 3 then
        xL = xL + jitL
        xR = xR + jitR
      end
      if xL < 2 then xL = 2 end
      if xR > 61 then xR = 61 end

      for lx = xL, xR do
        -- Grounded 2:1 isometric V-bottom skirt check
        local dxBase = lx - spec.baseCenterX
        local yFootMax
        if dxBase < 0 then
          yFootMax = spec.baseY + dxBase * (spec.baseSlopeL or 0.48)
        else
          yFootMax = spec.baseY - dxBase * (spec.baseSlopeR or 0.48)
        end
        if ly <= math.floor(yFootMax + 0.5) then
          local isLeft = (lx < xSp)
          local distSpine = math.abs(lx - xSp)
          local distTop = ly - yTop
          local h = L.hash(math.floor(lx / 3), math.floor(ly / 2), seed + 31) % 100
          -- Tilted diagonal sedimentary rock bedding!
          local strataCoord = math.floor(ly + (lx - 32) * tilt + ((L.hash(math.floor(lx / 5), math.floor(ly / 5), seed + 71) % 3) - 1))
          local sMod = strataCoord % step
          local isStrataSeam = (sMod == 0 and distTop > 2)
          local isStrataLip  = (sMod == 1 and distTop > 2)
          -- Optional dramatic angled natural overhanging rock shelf shadow (follows geological tilt, NEVER a flat ruler bar!)
          local ovTiltY = spec.overhangY and math.floor(spec.overhangY + (lx - xSp) * (tilt * 0.85) + ((L.hash(math.floor(lx / 4), 11, seed) % 3) - 1)) or nil
          local isOverhang = ovTiltY and (ly >= ovTiltY and ly <= ovTiltY + 1 and lx >= xL + 2 and lx <= xR - 3 and distSpine <= 11)
          -- Vertical erosion flute shadow near right flank or spine
          local isFlute = (not isLeft and distSpine >= 3 and distSpine <= 4 and (ly % 9 >= 2 and ly % 9 <= 6))

          local col, nCol
          if isOverhang then
            col  = (ly == ovTiltY) and (isLeft and C.canyon_deep or C.soil_deep) or (isLeft and C.canyon_shade or C.canyon_deep)
            nCol = N_UNDER
          elseif distTop <= 1 or (isLeft and lx <= xL + 1 and distTop <= 14) then
            -- Sunlit razor-sharp rocky mountain crest / upper-left peak ridge!
            col  = (bias == "shaded") and C.canyon_dust or C.canyon_hi
            nCol = N_TOP_LIT
          elseif isLeft then
            -- SUNLIT LEFT (SW-facing) MOUNTAIN PLANE
            if distSpine < 1.1 then
              -- Bright sharp catching-light arête spine dividing sunlit vs shadow faces!
              col  = (bias == "shaded") and C.canyon_sun or C.canyon_hi
              nCol = N_SW_BEVEL
            elseif isStrataSeam then
              col  = (bias == "shaded") and C.canyon_deep or C.canyon_shade
              nCol = N_UNDER
            elseif isStrataLip then
              col  = (bias == "shaded") and C.canyon_sun or ((h < 58) and C.canyon_hi or C.canyon_dust)
              nCol = N_TOP_LIT
            elseif ly >= math.floor(yFootMax) - 2 then
              col  = (bias == "shaded") and C.canyon_deep or C.canyon_shade
              nCol = N_SW_FACE
            else
              if bias == "shaded" then
                col = (h < 42) and C.canyon_sun or C.canyon_mid
              else
                col = (h < 32) and C.canyon_dust or ((h < 78) and C.canyon_sun or C.canyon_mid)
              end
              nCol = N_SW_FACE
            end
          else
            -- COOL-SHADED RIGHT (SE-facing) SHEER CLIFF PLANE
            if isFlute or isStrataSeam then
              col  = (h < 50 or bias == "shaded") and C.soil_deep or C.canyon_deep
              nCol = N_SE_DEEP
            elseif isStrataLip then
              col  = (bias == "sunlit") and C.canyon_mid or C.canyon_shade
              nCol = N_SE_FACE
            elseif distSpine < 1.3 then
              -- Crisp shadow drop immediately right of arête!
              col  = C.canyon_deep
              nCol = N_SE_DEEP
            elseif ly >= math.floor(yFootMax) - 2 then
              col  = C.soil_deep
              nCol = N_SE_DEEP
            else
              if bias == "sunlit" then
                col = (h < 40) and C.canyon_mid or C.canyon_shade
              else
                col = (h < 45) and C.canyon_shade or C.canyon_deep
              end
              nCol = N_SE_FACE
            end
          end

          L.px(img, ox + lx, ly, col)
          L.px(nImg, ox + lx, ly, nCol)
        end
      end
    end
  end

  -- Col 0: Soaring Jagged Sandstone Peak Crown (~56px tall, ly=5..60, dramatic asymmetric alpine sandstone pinnacle!)
  do
    local ox = 0 * 64
    -- Back-right secondary rocky shoulder spur (drawn behind main spire)
    drawRockPrism(ox, {
      yTop = 20, yBot = 55,
      leftPts  = { {20, 41}, {28, 36}, {40, 32}, {55, 32} },
      rightPts = { {20, 44}, {26, 49}, {36, 54}, {48, 57}, {55, 58} },
      spinePts = { {20, 43}, {30, 45}, {44, 48}, {55, 50} },
      baseCenterX = 33, baseY = 60, baseSlopeL = 0.44, baseSlopeR = 0.48,
      strataTilt = -0.32, strataStep = 7, shadeBias = "shaded", seed = 7101,
    })
    -- Sweeping lower-left jagged western crag spur (catches full upper-left sunlight!)
    drawRockPrism(ox, {
      yTop = 27, yBot = 57,
      leftPts  = { {27, 15}, {34, 10}, {43, 6}, {50, 5}, {57, 7} },
      rightPts = { {27, 19}, {36, 26}, {48, 29}, {57, 30} },
      spinePts = { {27, 17}, {38, 17}, {49, 19}, {57, 21} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.46,
      strataTilt = 0.36, strataStep = 6, shadeBias = "sunlit", seed = 7127,
    })
    -- Primary soaring central sandstone summit spire (ly=5..60, ~56px tall!)
    drawRockPrism(ox, {
      yTop = 5, yBot = 60,
      leftPts  = { {5, 26}, {11, 22}, {19, 19}, {28, 16}, {38, 14}, {49, 12}, {60, 14} },
      rightPts = { {5, 29}, {12, 34}, {20, 38}, {30, 42}, {40, 47}, {51, 51}, {60, 52} },
      spinePts = { {5, 27}, {15, 29}, {27, 27}, {40, 31}, {52, 33}, {60, 34} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.46,
      strataTilt = 0.30, strataStep = 7, shadeBias = "normal", overhangY = 34, seed = 7159,
    })
    -- Foreground stepped crag tooth grounding the front center
    drawRockPrism(ox, {
      yTop = 41, yBot = 60,
      leftPts  = { {41, 22}, {47, 17}, {54, 15}, {60, 18} },
      rightPts = { {41, 26}, {48, 34}, {55, 39}, {60, 40} },
      spinePts = { {41, 24}, {49, 27}, {60, 29} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.45, baseSlopeR = 0.45,
      strataTilt = -0.25, strataStep = 6, shadeBias = "normal", seed = 7187,
    })
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 63, 63)
  end

  -- Col 1: Sweeping Sloped Rock Escarpment / Cliff Buttress (SW sunlit diagonal flank, ~46px tall!)
  -- High craggy shoulder upper-right sweeping organically down-left (SW) to soften blocky SW cliff edges!
  do
    local ox = 1 * 64
    -- High upper-right rocky crest anchoring into the mesa flank
    drawRockPrism(ox, {
      yTop = 14, yBot = 58,
      leftPts  = { {14, 38}, {21, 31}, {29, 25}, {39, 19}, {49, 14}, {58, 16} },
      rightPts = { {14, 44}, {20, 51}, {30, 56}, {44, 58}, {58, 57} },
      spinePts = { {14, 41}, {25, 42}, {38, 44}, {50, 46}, {58, 47} },
      baseCenterX = 33, baseY = 60, baseSlopeL = 0.45, baseSlopeR = 0.46,
      strataTilt = -0.40, strataStep = 7, shadeBias = "sunlit", overhangY = 30, seed = 7211,
    })
    -- Sweeping diagonal mid-SW stepped buttress rib sloping down-left!
    drawRockPrism(ox, {
      yTop = 24, yBot = 59,
      leftPts  = { {24, 24}, {31, 16}, {39, 10}, {47, 6}, {55, 6}, {59, 10} },
      rightPts = { {24, 31}, {33, 39}, {44, 43}, {59, 44} },
      spinePts = { {24, 27}, {35, 29}, {46, 32}, {59, 34} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.46,
      strataTilt = -0.36, strataStep = 6, shadeBias = "sunlit", seed = 7243,
    })
    -- Low splayed SW rocky talus apron rib hugging lower-left ground
    drawRockPrism(ox, {
      yTop = 39, yBot = 60,
      leftPts  = { {39, 14}, {45, 8}, {51, 5}, {58, 7} },
      rightPts = { {39, 21}, {47, 30}, {55, 34}, {60, 35} },
      spinePts = { {39, 17}, {48, 21}, {60, 24} },
      baseCenterX = 31, baseY = 60, baseSlopeL = 0.45, baseSlopeR = 0.45,
      strataTilt = -0.28, strataStep = 5, shadeBias = "normal", seed = 7283,
    })
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 63, 63)
  end

  -- Col 2: Sweeping Sloped Rock Escarpment / Cliff Buttress (SE cool-shaded diagonal flank, ~46px tall!)
  -- High sunlit-crowned crag shoulder upper-left sweeping organically down-right (SE) in cool shadow!
  do
    local ox = 2 * 64
    -- High upper-left shoulder crest anchoring into the mesa flank
    drawRockPrism(ox, {
      yTop = 14, yBot = 58,
      leftPts  = { {14, 19}, {20, 12}, {30, 7}, {44, 5}, {58, 7} },
      rightPts = { {14, 25}, {21, 32}, {29, 39}, {39, 45}, {49, 49}, {58, 48} },
      spinePts = { {14, 21}, {25, 20}, {38, 19}, {50, 18}, {58, 18} },
      baseCenterX = 31, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.45,
      strataTilt = 0.40, strataStep = 7, shadeBias = "shaded", overhangY = 30, seed = 7307,
    })
    -- Sweeping diagonal mid-SE stepped cool-shaded buttress rib sloping down-right!
    drawRockPrism(ox, {
      yTop = 24, yBot = 59,
      leftPts  = { {24, 32}, {33, 24}, {44, 20}, {59, 20} },
      rightPts = { {24, 39}, {31, 47}, {39, 53}, {47, 57}, {55, 57}, {59, 53} },
      spinePts = { {24, 35}, {35, 34}, {46, 32}, {59, 30} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.46,
      strataTilt = 0.36, strataStep = 6, shadeBias = "shaded", seed = 7331,
    })
    -- Low splayed SE shaded talus shoulder hugging lower-right ground
    drawRockPrism(ox, {
      yTop = 39, yBot = 60,
      leftPts  = { {39, 42}, {47, 33}, {55, 29}, {60, 29} },
      rightPts = { {39, 49}, {45, 55}, {51, 58}, {58, 56} },
      spinePts = { {39, 45}, {48, 42}, {60, 40} },
      baseCenterX = 33, baseY = 60, baseSlopeL = 0.45, baseSlopeR = 0.45,
      strataTilt = 0.28, strataStep = 5, shadeBias = "shaded", seed = 7369,
    })
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 63, 63)
  end

  -- Col 3: Monumental Twin-Crag Rock Massif / Overhanging Tor (~54px tall, dramatic double-spire tor!)
  do
    local ox = 3 * 64
    -- Tall canted left monolithic spire-tor with dramatic windswept overhang brow!
    drawRockPrism(ox, {
      yTop = 7, yBot = 58,
      leftPts  = { {7, 20}, {13, 14}, {19, 11}, {24, 15}, {32, 12}, {42, 8}, {52, 6}, {58, 9} },
      rightPts = { {7, 25}, {14, 30}, {22, 33}, {32, 36}, {44, 39}, {58, 41} },
      spinePts = { {7, 22}, {16, 23}, {26, 22}, {38, 25}, {50, 26}, {58, 27} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.46,
      strataTilt = 0.26, strataStep = 7, shadeBias = "sunlit", overhangY = 23, seed = 7411,
    })
    -- Secondary towering jagged right crag tower split by a deep V-saddle!
    drawRockPrism(ox, {
      yTop = 15, yBot = 59,
      leftPts  = { {15, 42}, {22, 37}, {32, 33}, {44, 30}, {59, 30} },
      rightPts = { {15, 46}, {22, 51}, {31, 54}, {41, 57}, {51, 58}, {59, 55} },
      spinePts = { {15, 44}, {26, 44}, {39, 46}, {51, 47}, {59, 47} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.46,
      strataTilt = -0.34, strataStep = 6, shadeBias = "shaded", overhangY = 35, seed = 7457,
    })
    -- Broad stepped central-front rock bench uniting both spires at the saddle foot
    drawRockPrism(ox, {
      yTop = 36, yBot = 60,
      leftPts  = { {36, 26}, {42, 18}, {50, 14}, {60, 17} },
      rightPts = { {36, 37}, {44, 44}, {52, 48}, {60, 47} },
      spinePts = { {36, 32}, {46, 33}, {60, 34} },
      baseCenterX = 32, baseY = 60, baseSlopeL = 0.46, baseSlopeR = 0.46,
      strataTilt = 0.22, strataStep = 6, shadeBias = "normal", seed = 7499,
    })
    addSelectiveRockOutline(img, nImg, ox, 0, ox + 63, 63)
  end

  -- Save native .aseprite & export crisp albedo + normal PNGs
  local asePath  = app.fs.joinPath(aseDir, "props_canyon_hills.aseprite")
  local pngPath  = app.fs.joinPath(sprDir, "props_canyon_hills.png")
  local normPath = app.fs.joinPath(sprDir, "props_canyon_hills_n.png")
  app.fs.makeAllDirectories(aseDir)
  app.fs.makeAllDirectories(sprDir)
  spr:saveCopyAs(asePath)
  L.exportLayerPNG(spr, "albedo", pngPath)
  L.exportLayerPNG(spr, "normal", normPath)
  spr:close()
  print("Built props_canyon_hills: " .. pngPath)
end
