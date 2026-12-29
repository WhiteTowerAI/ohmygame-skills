-- Living trees from the Atlantic landmarks. Render each rest, wind and
-- material sheet with Aseprite. "out" can point to a separate export root.
local here=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(here.."/iso_lib.lua")
local root,C=L.init()
local dir=here.."/woodland/"
local paint=dofile(dir.."paint.lua")(L,C,root)
local orchard=dofile(dir.."orchard.lua")
local river=dofile(dir.."backwater.lua")
local tropic=dofile(dir.."jungle.lua")
local trunk=dofile(dir.."branches.lua")
local foliage=dofile(dir.."details.lua")
local oak=dofile(here.."/iso_oak_leaves.lua")
local grove={C.jungle_deep,C.pine_shade,C.jungle_moss,C.pine_mid,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
local bloom={C.ink_sepia,C.sakura_deep,C.jungle_blossom,C.sakura_mid,C.sakura_light,C.sakura_light,C.sakura_hi,C.paper_ivory}
local wetlands={C.pine_deep,C.pine_shade,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip,C.grass_tip}
local cypress={C.night_deep,C.jungle_deep,C.pine_deep,C.pine_shade,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun}
local jungle={C.jungle_deep,C.jungle_shade,C.jungle_moss,C.jungle_mid,C.jungle_sun,C.jungle_hi,C.grass_sun,C.grass_tip}
local canopy={C.jungle_deep,C.pine_shade,C.jungle_moss,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun,C.grass_tip}
local function tree(name,width,slots,palette,leaves)
  paint(name,width,slots,palette,function(t)
    trunk[name](t)
    leaves(t)
    if name=="oak" then oak(t) end
    if foliage[name] then foliage[name](t) end
  end)
end
tree("oak",64,5,grove,orchard.oak)
tree("blush",64,6,bloom,orchard.blush)
tree("sweep",64,6,bloom,orchard.sweep)
tree("willow",64,6,wetlands,river.willow)
tree("cypress",48,5,cypress,river.cypress)
tree("banyan",48,6,canopy,tropic.banyan)
tree("mahogany",48,5,jungle,tropic.mahogany)

paint("palm",48,4,jungle,dofile(dir.."palm.lua"))
paint("scrub",48,4,canopy,dofile(dir.."juniper.lua"))
