-- Use the two deciduous palettes from aseprite/atlantic/canadian_shield/pines.lua.
-- Run with Aseprite -b --script aseprite/scripts_iso/build_iso_maples.lua.
local here=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(here.."/iso_lib.lua")
local root,C=L.init()
local paint=dofile(here.."/woodland/paint.lua")(L,C,root)
local lime={C.pine_deep,C.pine_shade,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip,C.emit_core}
local copper={C.ink,C.soil_dark,C.soil_warm,C.canyon_shade,C.terra_mid,C.terra_sun,C.emit_orange,C.emit_gold}
local boughs=dofile(here.."/maples/boughs.lua")
local function draw(t)
  boughs(t)
  dofile(here.."/maples/sprays.lua")(t)
  dofile(here.."/maples/accents.lua")(t)
end
paint("lake_maple",64,5,lime,draw,true)
paint("copper_maple",64,5,copper,draw,true)
