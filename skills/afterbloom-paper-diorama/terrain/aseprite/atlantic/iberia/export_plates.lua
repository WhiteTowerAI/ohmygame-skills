-- Export only the twenty Iberian hillside plates. Never replace the
-- original Atlantic coast, which older saves continue to load.
local here = app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L = dofile(app.fs.joinPath(here, "..", "..", "scripts_iso", "iso_lib.lua"))
local root = L.init()
local out = assert(app.params.out, "Specify an output directory")
local src = root .. "/aseprite/iso/iberia/"
local file = assert(io.open(root .. "/godot/assets/iso/tiles/iberia/profile.json"))
local profile = json.decode(file:read("*a"))
file:close()
app.fs.makeAllDirectories(out)
for r = 0, 3 do
  local plates = profile.plates[tostring(r)]
  assert(#plates == (r % 2 == 0 and 4 or 6))
  for _, key in ipairs(plates) do
    local stem = "r" .. r .. "_" .. key
    local sprite = assert(app.open(src .. stem .. ".aseprite"))
    assert(sprite.width == 768 and sprite.height == 524 and #sprite.frames == 1, stem)
    for name, suffix in pairs({ground_day="ground", ground_normal="ground_n",
                               river_bed="river_bed", river_mask="river_mask"}) do
      L.exportLayerPNG(sprite, name, app.fs.joinPath(out, stem .. "_" .. suffix .. ".png"))
    end
    sprite:close()
    print(stem)
  end
end
