-- Stitch the forest basin into copies of the original Atlantic plates.
-- Run basin.lua first and pass the same temporary directory as 'out'.
local here=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(here.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local cluster=dofile(here.."/clusters.lua")
local out=assert(app.params.out)
local iso=root.."/godot/assets/iso/tiles/"
local dest=iso.."iguazu/"
local masters=root.."/aseprite/iso/iguazu/"
local f=assert(io.open(iso.."atlantic/continent_slab_manifest.json"))
local manifest=json.decode(f:read("*a"))
f:close()
local function load(p)
 local doc=assert(app.open(p))
 local img=Image(doc.width,doc.height,ColorMode.RGB)
 img:drawSprite(doc,1)
 doc:close()
 return img
end
local mapping={ground_day="ground",ground_normal="ground_n",river_bed="river_bed",river_mask="river_mask"}
local names={"ground_day","ground_normal","river_bed","river_mask"}
local layers={"ground","normal","bed","mask"}
local function export(spr,stem)
 for _,name in ipairs(names) do L.exportLayerPNG(spr,name,dest.."plates/"..stem.."_"..mapping[name]..".png") end
end
local a,b=96,3120
for r=0,3 do
 local source=out.."/view"..r
 local patch={}
 for n,suffix in ipairs(layers) do patch[n]=load(source.."_"..suffix..".png") end
 local ox,oy=a-664,b/2-460
 for _,p in ipairs(manifest.rotations[tostring(r)]) do
  local dx,dy=p.world_x-ox,p.world_y-oy
  local x0,x1=math.max(0,-dx),math.min(767,1327-dx)
  local y0,y1=math.max(0,-dy),math.min(523,795-dy)
  if (app.params.rots or "0123"):find(tostring(r)) and x1>=x0 and y1>=y0 then
   local stem=string.format("r%d_c%d_%d",r,p.tx,p.ty)
   local spr=L.newSprite(768,524,names)
   local img={}
   for n,name in ipairs(names) do
    img[n]=L.getLayerImage(spr,name)
    local file=p[mapping[name]]
    if file and file~="" then img[n]:drawImage(load(iso.."atlantic/"..file),Point(0,0)) end
   end
   local changed=0
   for y=y0,y1 do for x=x0,x1 do
    local i,j=x+dx,y+dy
    if app.pixelColor.rgbaA(patch[1]:getPixel(i,j))>0 or app.pixelColor.rgbaA(patch[4]:getPixel(i,j))>0 then
     for n=1,4 do img[n]:drawPixel(x,y,patch[n]:getPixel(i,j)) end
     changed=changed+1
    end
   end end
   if changed>0 then
    -- A connected water thread can become one pixel when sliced at the
    -- edge of a plate. Reconcile the bed, mask and normal together.
    local fixed=cluster(img[3],function(x,y)
     img[4]:drawPixel(x,y,0)
     img[1]:drawPixel(x,y,C.slate_dark)
     img[2]:drawPixel(x,y,L.packNormal(-.1,.82,.5))
    end,true)
    fixed=fixed+cluster(img[1],function(x,y)
     img[2]:drawPixel(x,y,0)
     img[3]:drawPixel(x,y,C.water_mid)
     img[4]:drawPixel(x,y,app.pixelColor.rgba(255,255,255,255))
    end,true)
    spr.layers[2].isVisible=false
    spr.layers[4].isVisible=false
    spr:saveAs(masters..stem..".aseprite")
    export(spr,stem)
    print("Stitched",stem,changed,fixed)
   end
   spr:close()
  end
 end
 a,b=-b,a
end
