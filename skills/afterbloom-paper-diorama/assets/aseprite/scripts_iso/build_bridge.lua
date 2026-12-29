-- The two original arch orientations, extracted from the building builder.
local scriptDir = app.fs.filePath(debug.getinfo(1, "S").source:sub(2))
local L = dofile(app.fs.joinPath(scriptDir, "iso_bldg_lib.lua"))
local root, C = L.init()

local isoDir = app.fs.joinPath(root, "aseprite", "iso")
local outDir = app.fs.joinPath(root, "godot", "assets", "iso", "buildings")
app.fs.makeAllDirectories(isoDir)
app.fs.makeAllDirectories(outDir)
local function buildBridge(name, orientation)
  local spr, day, emit, norm = L.newBuildingSprite(96, 64)
  L.drawArchedBridge(day, emit, 48, 31, orientation)
  L.addOuterOutline(day, C.ink)
  L.saveBuildingTriple(spr, day, emit, norm, name, isoDir, outDir)
end

buildBridge("bldg_bridge", "SW_NE")
buildBridge("bldg_bridge_rot", "NW_SE")
