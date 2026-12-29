-- Overlay the reviewed valley without replacing earlier scenery on shared plates.
local here=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(here.."/../../scripts_iso/iso_lib.lua")
local root=L.init()
local iso=root.."/godot/assets/iso/tiles/"
local district=app.params.district or "alder_brook"
assert(district=="alder_brook" or district=="willow_vale")
local dest=iso..district.."/"
local masters=root.."/aseprite/iso/"..district.."/"
local function read(file)
 local f=assert(io.open(file))
 local data=json.decode(f:read("*a"))
 f:close()
 return data
end
local function load(path)
 local s=assert(app.open(path))
 local result=Image(s.width,s.height,ColorMode.RGB)
 result:drawSprite(s,1)
 s:close()
 return result
end
local map=read(iso.."atlantic/continent_slab_manifest.json")
local valley=read(dest.."profile.json")
local prior={}
local previous={"fjord","iberia","wonders","andes","amazon"}
if district=="willow_vale" then previous[#previous+1]="alder_brook" end
for _,name in ipairs(previous) do
 for r,keys in pairs(read(iso..name.."/profile.json").plates) do
  for _,key in ipairs(keys) do prior["r"..r.."_"..key]=name end
 end
end
local names={"ground_day","ground_normal","river_bed","river_mask"}
local suffix={"ground","ground_n","river_bed","river_mask"}
for r in (app.params.rots or "0123"):gmatch("%d") do
 local tiles={}
 for _,t in ipairs(map.rotations[r]) do tiles[string.format("c%d_%d",t.tx,t.ty)]=t end
 for _,key in ipairs(valley.plates[r]) do
  local t=tiles[key]
  local stem="r"..r.."_"..key
  local source=assert(app.open(here.."/../"..district.."/art/"..stem..".aseprite"))
  local plate=L.newSprite(t.w,t.h,names)
  local base,old,ink,view={},{},{},{}
  for n,layer in ipairs(names) do
   base[n]=load(iso.."atlantic/"..t[suffix[n]])
   old[n]=prior[stem] and load(iso..prior[stem].."/plates/"..stem.."_"..suffix[n]..".png") or base[n]
   ink[n]=L.getLayerImage(plate,layer)
   ink[n]:drawImage(old[n],Point(0,0))
   view[n]=Image(t.w,t.h,ColorMode.RGB)
   for _,l in ipairs(source.layers) do
    if l.name==layer and l:cel(1) then
     local cel=l:cel(1)
     view[n]:drawImage(cel.image,cel.position)
    end
   end
  end
  -- A single ownership test controls the material, normals and both water layers.
  local changes=0
  for y=0,t.h-1 do for x=0,t.w-1 do
   local edited=false
   local free=true
   for i=1,4 do
    local pixel=base[i]:getPixel(x,y)
    if pixel~=old[i]:getPixel(x,y) then free=false;break end
    if pixel~=view[i]:getPixel(x,y) then edited=true end
   end
   if free and edited then
    for i=1,4 do ink[i]:drawPixel(x,y,view[i]:getPixel(x,y)) end
    changes=changes+1
   end
  end end
  plate.layers[2].isVisible=false
  plate.layers[4].isVisible=false
  plate:saveAs(masters..stem..".aseprite")
  for i,name in ipairs(names) do
   L.exportLayerPNG(plate,name,dest.."plates/"..stem.."_"..suffix[i]..".png")
  end
  source:close()
  plate:close()
  print(district,stem,changes)
 end
end
