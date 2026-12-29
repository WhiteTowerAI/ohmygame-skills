-- Generates Afterbloom Stage 0 2:1 Isometric Chibi Villager Spritesheets:
--   aseprite/iso/{iso_mayor,iso_villager_a,iso_villager_b,iso_farmer}.aseprite
--   godot/assets/iso/sprites/{iso_mayor,iso_villager_a,iso_villager_b,iso_farmer}.png
--
-- Sheet layout: 64 x 96 (4 cols x 4 direction rows of 16 x 24, foot anchor (8, 22))
--   Row 0 (frames 1..4):   se (3/4 front-right)
--   Row 1 (frames 5..8):   sw (3/4 front-left)
--   Row 2 (frames 9..12):  ne (3/4 back-right)
--   Row 3 (frames 13..16): nw (3/4 back-left)
-- Non-uniform expressive frame timing: Idle 220ms, StepA 130ms, Pass 110ms, StepB 130ms.

local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_lib.lua"))
local root, C = L.init()

local aseDir = app.fs.joinPath(root, "aseprite", "iso")
local outDir = app.fs.joinPath(root, "godot", "assets", "iso", "sprites")
app.fs.makeAllDirectories(aseDir)
app.fs.makeAllDirectories(outDir)

-- Compose a 16x24 frame from topRows (rows 1..17) + legRows (rows 18..24, 7 rows).
-- When bobY == 1, topRows rises 1px while row 17 duplicates into row 18 so torso & waist never gap!
local function compose16x24(topRows, legRows, bobY)
  bobY = bobY or 0
  local empty = "................"
  local out = {}
  for r = 1, 24 do
    out[r] = empty
  end
  for i = 1, #topRows do
    local dst = i - bobY
    if dst >= 1 and dst <= 24 then
      out[dst] = topRows[i]
    end
  end
  if bobY == 1 and #topRows >= 17 then
    out[17] = topRows[17]
  end
  for i = 1, #legRows do
    local dst = 17 + i
    if dst >= 1 and dst <= 24 then
      out[dst] = legRows[i]
    end
  end
  return out
end

-- Build & export one 16-frame character sprite (.aseprite + 64x96 .png)
local function buildCharacter(name, legend, flipMap, seTopIdle, seTopA, seTopB, neTopIdle, neTopA, neTopB, legsFront, legsBack)
  local spr = L.newSprite(16, 24, { "char" })
  local durations = { 0.22, 0.13, 0.11, 0.13 }

  local dirSpecs = {
    -- Row 0: SE (3/4 front-right, unflipped)
    {
      flip = false,
      frames = {
        compose16x24(seTopIdle, legsFront.idle, 0),
        compose16x24(seTopA,    legsFront.walkA, 1),
        compose16x24(seTopIdle, legsFront.pass, 0),
        compose16x24(seTopB,    legsFront.walkB, 1),
      },
    },
    -- Row 1: SW (3/4 front-left, flipped X + lighting preserved)
    {
      flip = true,
      frames = {
        compose16x24(seTopIdle, legsFront.idle, 0),
        compose16x24(seTopA,    legsFront.walkA, 1),
        compose16x24(seTopIdle, legsFront.pass, 0),
        compose16x24(seTopB,    legsFront.walkB, 1),
      },
    },
    -- Row 2: NE (3/4 back-right, unflipped)
    {
      flip = false,
      frames = {
        compose16x24(neTopIdle, legsBack.idle, 0),
        compose16x24(neTopA,    legsBack.walkA, 1),
        compose16x24(neTopIdle, legsBack.pass, 0),
        compose16x24(neTopB,    legsBack.walkB, 1),
      },
    },
    -- Row 3: NW (3/4 back-left, flipped X + lighting preserved)
    {
      flip = true,
      frames = {
        compose16x24(neTopIdle, legsBack.idle, 0),
        compose16x24(neTopA,    legsBack.walkA, 1),
        compose16x24(neTopIdle, legsBack.pass, 0),
        compose16x24(neTopB,    legsBack.walkB, 1),
      },
    },
  }

  local fIdx = 0
  for _, ds in ipairs(dirSpecs) do
    for c = 1, 4 do
      fIdx = fIdx + 1
      if fIdx > 1 then
        spr:newEmptyFrame(fIdx)
      end
      spr.frames[fIdx].duration = durations[c]
      local img = L.getLayerImage(spr, "char", fIdx)
      L.stampGrid(img, 0, 0, ds.frames[c], legend, nil, ds.flip, flipMap)
    end
  end

  local tagDefs = {
    { name = "se", from = 1,  to = 4 },
    { name = "sw", from = 5,  to = 8 },
    { name = "ne", from = 9,  to = 12 },
    { name = "nw", from = 13, to = 16 },
  }
  for _, td in ipairs(tagDefs) do
    local tag = spr:newTag(td.from, td.to)
    tag.name = td.name
  end

  dofile(app.fs.joinPath(scriptDir, "iso_resident_details.lua")).walk(spr, L, name)
  local asePath = app.fs.joinPath(aseDir, name .. ".aseprite")
  local pngPath = app.fs.joinPath(outDir, name .. ".png")

  spr:saveCopyAs(asePath)
  app.command.ExportSpriteSheet{
    ui = false,
    askOverwrite = false,
    type = SpriteSheetType.ROWS,
    columns = 4,
    rows = 4,
    textureFilename = pngPath,
    splitLayers = false,
  }
  spr:close()
end

-- Shared leg templates (7 rows = y 17..23, boots grounded on y=21..22 -> foot anchor (8, 22))
-- Tokens: O=ink, P=pants lit, p=pants shade, B=boot, S=skirt/apron lit, s=skirt/apron shade
local PANTS_FRONT = {
  idle = {
    ".....OPppPO.....", -- 18 (y=17)
    ".....OPppPO.....", -- 19 (y=18)
    ".....OPOpPO.....", -- 20 (y=19)
    ".....OPOpPO.....", -- 21 (y=20)
    ".....OBOBBO.....", -- 22 (y=21)
    "......O..O......", -- 23 (y=22, planted boots!)
    "................", -- 24 (y=23)
  },
  walkA = {
    ".....OPppPO.....",
    "....OPPppPO.....",
    "....OPO..pO.....",
    "....OBO..BO.....",
    "....OO...OO.....",
    ".....O..........",
    "................",
  },
  pass = {
    ".....OPppPO.....",
    ".....OPppPO.....",
    ".....OPppPO.....",
    "......OPpO......",
    "......OBBO......",
    "......OOOO......",
    "................",
  },
  walkB = {
    ".....OPppPO.....",
    ".....OPppPO.....",
    ".....OP..pPO....",
    ".....OB..OBO....",
    ".....OO...OO....",
    "..........O.....",
    "................",
  },
}

local PANTS_BACK = {
  idle = {
    ".....OPppPO.....",
    ".....OPppPO.....",
    ".....OPOpPO.....",
    ".....OPOpPO.....",
    ".....OBOBBO.....",
    "......O..O......",
    "................",
  },
  walkA = {
    ".....OPppPO.....",
    "....OPppPPO.....",
    "....OPO..pO.....",
    "....OBO..BO.....",
    "....OO...OO.....",
    "..........O.....",
    "................",
  },
  pass = {
    ".....OPppPO.....",
    ".....OPppPO.....",
    ".....OPppPO.....",
    "......OPpO......",
    "......OBBO......",
    "......OOOO......",
    "................",
  },
  walkB = {
    ".....OPppPO.....",
    ".....OPppPO.....",
    ".....OP..pPO....",
    ".....OB..OBO....",
    ".....OO...OO....",
    ".....O..........",
    "................",
  },
}

local SKIRT_LEGS = {
  idle = {
    "....OSSSSssO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
    ".....OOOOOO.....",
    ".....OBOBBO.....",
    "......O..O......",
    "................",
  },
  walkA = {
    "....OSSSSssO....",
    "...OSSSSSssO....",
    "...OOSSSSssO....",
    "....OBOO.BO.....",
    "....OO...OO.....",
    ".....O..........",
    "................",
  },
  pass = {
    "....OSSSSssO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
    ".....OOOOOO.....",
    "......OBBO......",
    "......OOOO......",
    "................",
  },
  walkB = {
    "....OSSSSssO....",
    "....OSSSSssO....",
    "....OSSSSssOO...",
    ".....OB.OOBO....",
    ".....OO...OO....",
    "..........O.....",
    "................",
  },
}

-- ============================================================================
-- 1. ISO MAYOR (exclusive Mayor Crimson #C63F35 vest & scarf, cream sleeves)
-- ============================================================================
do
  local legend = {
    O = C.ink,
    H = C.timber_warm,    -- sunlit chestnut hair
    h = C.timber_dark,    -- shaded hair
    F = C.skin_warm,      -- sunlit skin
    f = C.skin_shade,     -- shaded skin
    C = C.mayor_crimson,  -- EXCLUSIVE Mayor Crimson vest & scarf!
    c = C.terra_deep,     -- shaded crimson fold
    L = C.terra_sun,      -- bright crimson highlight
    W = C.plaster_sun,    -- cream shirt sleeves
    w = C.plaster_mid,    -- shaded sleeve
    B = C.timber_mid,     -- belt / boots
    P = C.timber_dark,    -- trousers lit
    p = C.soil_deep,      -- trousers shade
  }
  local flipMap = { H = "h", h = "H", F = "f", f = "F", L = "c", c = "L", W = "w", w = "W", P = "p", p = "P" }

  local seIdle = {
    "................", -- 1
    "................", -- 2
    "................", -- 3
    "................", -- 4
    ".....OOOOOO.....", -- 5
    "....OHHHHhhO....", -- 6
    "...OHHHhhHHhO...", -- 7
    "...OHFFfFFfhO...", -- 8
    "...OhFOFFOFhO...", -- 9  crisp 1px eyes shifted right for SE
    "....OFFFFffO....", -- 10
    "....OOCCCCOO....", -- 11 crimson scarf!
    "...OWOLCCCcOO...", -- 12 crimson vest + cream sleeve
    "...OWOLCCCcwO...", -- 13
    "...OFOCCCCcwO...", -- 14
    "....OOCCCCOO....", -- 15
    ".....OBBBBO.....", -- 16 belt
    ".....OPppPO.....", -- 17 waist
  }
  local seWalkA = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHHhhO....",
    "...OHHHhhHHhO...",
    "...OHFFfFFfhO...",
    "...OhFOFFOFhO...",
    "....OFFFFffO....",
    "....OOCCCCOO....",
    "..OWWOLCCCcwO...", -- arms swinging
    "..OFOOLCCCcFO...",
    "....OOLCCCcOO...",
    "....OOCCCCOO....",
    ".....OBBBBO.....",
    ".....OPppPO.....",
  }
  local seWalkB = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHHhhO....",
    "...OHHHhhHHhO...",
    "...OHFFfFFfhO...",
    "...OhFOFFOFhO...",
    "....OFFFFffO....",
    "....OOCCCCOO....",
    "...OWOLCCCcwWO..",
    "...OWOLCCCcwFO..",
    "....OOLCCCcOO...",
    "....OOCCCCOO....",
    ".....OBBBBO.....",
    ".....OPppPO.....",
  }
  local neIdle = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHHhhO....",
    "...OHHHHHhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "....OHHHhhhO....",
    "....OOCCCCOO....",
    "...OWOLCCCcwO...",
    "...OWOLCCCcwO...",
    "...OFOCCCCcFO...",
    "....OOCCCCOO....",
    ".....OBBBBO.....",
    ".....OPppPO.....",
  }
  local neWalkA = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHHhhO....",
    "...OHHHHHhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "....OHHHhhhO....",
    "....OOCCCCOO....",
    "..OWWOLCCCcwO...",
    "..OFOOLCCCcFO...",
    "....OOLCCCcOO...",
    "....OOCCCCOO....",
    ".....OBBBBO.....",
    ".....OPppPO.....",
  }
  local neWalkB = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHHhhO....",
    "...OHHHHHhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "....OHHHhhhO....",
    "....OOCCCCOO....",
    "...OWOLCCCcwWO..",
    "...OWOLCCCcwFO..",
    "....OOLCCCcOO...",
    "....OOCCCCOO....",
    ".....OBBBBO.....",
    ".....OPppPO.....",
  }

  buildCharacter("iso_mayor", legend, flipMap, seIdle, seWalkA, seWalkB, neIdle, neWalkA, neWalkB, PANTS_FRONT, PANTS_BACK)
end

-- ============================================================================
-- 2. ISO VILLAGER A (Cobalt Tunic, honey-brown hair, slate trousers)
-- ============================================================================
do
  local legend = {
    O=C.ink, P=C.slate_mid, p=C.slate_dark, B=C.timber_warm, -- shared leg templates
    o=C.ink_deep, H=C.ochre_mid, h=C.timber_mid, K=C.timber_dark, k=C.soil_deep,
    L=C.ochre_light, F=C.skin_warm, f=C.skin_shade, b=C.tunic_cobalt, N=C.tunic_navy,
    W=C.plaster_sun, S=C.awning_red, a=C.amber, t=C.timber_warm, y=C.emit_gold,
    U=C.slate_mid, u=C.slate_dark,
  }
  local flipMap = { P="p", p="P" }
  local front = {
    "................",
    "................",
    "......ooo.......",
    "....ooHLHoo.....",
    "...oHLLHHhho....",
    "..oHHLHHHhhho...",
    "..ohHHhHhFKho...",
    "..oKhhFoFFoho...",
    "...oKFfFFFfo....",
    "....oFSWWWo.....",
    "....oSSaSSNo....",
    "...obWbbytNNo...",
    "...obotbNboNo...",
    "...oFotbNNoFo...",
    "....otytbbNo....",
    "....oKKKKKKo....",
    ".....oUuuUo.....",
  }
  local back = {
    "................",
    "................",
    "......ooo.......",
    "....ooHLHoo.....",
    "...oHLLHHhho....",
    "..oHHLHHHhhho...",
    "..ohHHhHhhhho...",
    "..oKhHhhKhKko...",
    "...oKhKhhKKo....",
    "....ooSSSSo.....",
    "....oSaSSbNo....",
    "...obbtbbtNNo...",
    "...oboKKKKoNo...",
    "...oFKtyytKFo...",
    "....oKttttKo....",
    "....obKKKKNo....",
    ".....oUuuUo.....",
  }

  -- The shoulder swings around the satchel. The existing walk cycle
  -- supplies bob, feet and ground contact in all four directions.
  local function swing(idle, arms, hands)
    local pose = {table.unpack(idle)}
    pose[13], pose[14] = arms, hands
    return pose
  end
  buildCharacter("iso_villager_a", legend, flipMap,
    front, swing(front, "..obbotbNboFo...", "..oFootbNNoo...."),
           swing(front, "...oFotbNbobbo..", "....ootbNNooFo.."),
    back,  swing(back,  "..obboKKKKoFo...", "..oFoKtyytKo...."),
           swing(back,  "...oFoKKKKobbo..", "....oKtyytKoFo.."),
    PANTS_FRONT, PANTS_BACK)
end

-- ============================================================================
-- 3. ISO VILLAGER B (Sage Apron over cream blouse, warm bobbed hair + pink bow)
-- ============================================================================
do
  local legend = {
    O = C.ink,
    H = C.ochre_light,    -- warm golden-auburn hair highlight
    h = C.timber_warm,    -- shaded hair
    R = C.sakura_light,   -- cute tiny sakura ribbon accent
    F = C.skin_warm,
    f = C.skin_shade,
    W = C.plaster_sun,    -- cream blouse
    w = C.plaster_mid,    -- shaded blouse
    S = C.crop_bright,    -- sunlit sage apron/skirt
    s = C.crop_deep,      -- shaded sage apron/skirt
    B = C.timber_dark,    -- cozy shoes
  }
  local flipMap = { H = "h", h = "H", F = "f", f = "F", W = "w", w = "W", S = "s", s = "S" }

  local seIdle = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHRHhO....",
    "...OHHHhhHHhO...",
    "...OHFFfFFfhO...",
    "...OHFOFFOFhO...",
    "...OhFFFFffhO...",
    "...OOOWWWwOOO...",
    "...OWOSSsswO....",
    "...OWOSSsswO....",
    "...OFOSSssFO....",
    "....OOSSssOO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
  }
  local seWalkA = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHRHhO....",
    "...OHHHhhHHhO...",
    "...OHFFfFFfhO...",
    "...OHFOFFOFhO...",
    "...OhFFFFffhO...",
    "...OOOWWWwOOO...",
    "..OWWOSSsswO....",
    "..OFOOSSsswFO...",
    "....OOSSssOO....",
    "....OOSSssOO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
  }
  local seWalkB = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHRHhO....",
    "...OHHHhhHHhO...",
    "...OHFFfFFfhO...",
    "...OHFOFFOFhO...",
    "...OhFFFFffhO...",
    "...OOOWWWwOOO...",
    "...OWOSSsswWO...",
    "...OFOSSsswFO...",
    "....OOSSssOO....",
    "....OOSSssOO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
  }
  local neIdle = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHRHhO....",
    "...OHHHRRhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "...OOOWWWwOOO...",
    "...OWOSSsswO....",
    "...OWOSSsswO....",
    "...OFOSSssFO....",
    "....OOSSssOO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
  }
  local neWalkA = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHRHhO....",
    "...OHHHRRhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "...OOOWWWwOOO...",
    "..OWWOSSsswO....",
    "..OFOOSSsswFO...",
    "....OOSSssOO....",
    "....OOSSssOO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
  }
  local neWalkB = {
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOO.....",
    "....OHHHRHhO....",
    "...OHHHRRhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "...OHHHHhhhhO...",
    "...OOOWWWwOOO...",
    "...OWOSSsswWO...",
    "...OFOSSsswFO...",
    "....OOSSssOO....",
    "....OOSSssOO....",
    "....OSSSSssO....",
    "....OSSSSssO....",
  }

  buildCharacter("iso_villager_b", legend, flipMap, seIdle, seWalkA, seWalkB, neIdle, neWalkA, neWalkB, SKIRT_LEGS, SKIRT_LEGS)
end

-- ============================================================================
-- 4. ISO FARMER (Woven golden straw sun-hat + cream shirt + cobalt overalls)
-- ============================================================================
do
  local legend = {
    O = C.ink,
    Y = C.ochre_light,    -- sunlit straw hat crown & brim
    y = C.ochre_mid,      -- mid woven straw
    d = C.timber_warm,    -- shaded straw brim underside
    R = C.timber_dark,    -- dark hatband ribbon
    F = C.skin_warm,
    f = C.skin_shade,
    W = C.plaster_sun,    -- cream farmer shirt
    w = C.plaster_mid,    -- shaded sleeve
    P = C.tunic_cobalt,   -- cobalt denim overalls
    p = C.tunic_navy,     -- shaded denim overalls
    B = C.timber_dark,    -- sturdy farm boots
  }
  local flipMap = { Y = "y", y = "Y", F = "f", f = "F", W = "w", w = "W", P = "p", p = "P" }

  local seIdle = {
    "................", -- 1
    "................", -- 2
    ".....OOOOOO.....", -- 3  straw hat crown!
    "....OYYYYyyO....", -- 4
    "....ORRRRRRO....", -- 5  hat ribbon
    "..OOYYYYyyyyOO..", -- 6  wide woven sun-hat brim!
    ".OYYYYyyyyydddO.", -- 7
    "..OOOFFfFFfOOO..", -- 8  face peeking warmly beneath brim
    "....OFOFFOFfO...", -- 9
    "....OFFFFffO....", -- 10
    "....OOWWWwOO....", -- 11 cream shirt collar
    "...OWOPWWpwO....", -- 12 overall straps
    "...OWOPPPpwO....", -- 13 denim bib
    "...OFOPPPpFO....", -- 14
    "....OOPPPpOO....", -- 15
    ".....OPppPO.....", -- 16
    ".....OPppPO.....", -- 17
  }
  local seWalkA = {
    "................",
    "................",
    ".....OOOOOO.....",
    "....OYYYYyyO....",
    "....ORRRRRRO....",
    "..OOYYYYyyyyOO..",
    ".OYYYYyyyyydddO.",
    "..OOOFFfFFfOOO..",
    "....OFOFFOFfO...",
    "....OFFFFffO....",
    "....OOWWWwOO....",
    "..OWWOPWWpwO....",
    "..OFOOPPPpwFO...",
    "....OOPPPpOO....",
    "....OOPPPpOO....",
    ".....OPppPO.....",
    ".....OPppPO.....",
  }
  local seWalkB = {
    "................",
    "................",
    ".....OOOOOO.....",
    "....OYYYYyyO....",
    "....ORRRRRRO....",
    "..OOYYYYyyyyOO..",
    ".OYYYYyyyyydddO.",
    "..OOOFFfFFfOOO..",
    "....OFOFFOFfO...",
    "....OFFFFffO....",
    "....OOWWWwOO....",
    "...OWOPWWpwWO...",
    "...OFOPPPpwFO...",
    "....OOPPPpOO....",
    "....OOPPPpOO....",
    ".....OPppPO.....",
    ".....OPppPO.....",
  }
  local neIdle = {
    "................",
    "................",
    ".....OOOOOO.....",
    "....OYYYYyyO....",
    "....ORRRRRRO....",
    "..OOYYYYyyyyOO..",
    ".OYYYYyyyyydddO.",
    "..OOYYYYyyddOO..",
    "....OOyyyyOO....",
    "....OORRRRRO....",
    "....OOWWWwOO....",
    "...OWOPWWpwO....",
    "...OWOPPPpwO....",
    "...OFOPPPpFO....",
    "....OOPPPpOO....",
    ".....OPppPO.....",
    ".....OPppPO.....",
  }
  local neWalkA = {
    "................",
    "................",
    ".....OOOOOO.....",
    "....OYYYYyyO....",
    "....ORRRRRRO....",
    "..OOYYYYyyyyOO..",
    ".OYYYYyyyyydddO.",
    "..OOYYYYyyddOO..",
    "....OOyyyyOO....",
    "....OORRRRRO....",
    "....OOWWWwOO....",
    "..OWWOPWWpwO....",
    "..OFOOPPPpwFO...",
    "....OOPPPpOO....",
    "....OOPPPpOO....",
    ".....OPppPO.....",
    ".....OPppPO.....",
  }
  local neWalkB = {
    "................",
    "................",
    ".....OOOOOO.....",
    "....OYYYYyyO....",
    "....ORRRRRRO....",
    "..OOYYYYyyyyOO..",
    ".OYYYYyyyyydddO.",
    "..OOYYYYyyddOO..",
    "....OOyyyyOO....",
    "....OORRRRRO....",
    "....OOWWWwOO....",
    "...OWOPWWpwWO...",
    "...OFOPPPpwFO...",
    "....OOPPPpOO....",
    "....OOPPPpOO....",
    ".....OPppPO.....",
    ".....OPppPO.....",
  }

  buildCharacter("iso_farmer", legend, flipMap, seIdle, seWalkA, seWalkB, neIdle, neWalkA, neWalkB, PANTS_FRONT, PANTS_BACK)
end
