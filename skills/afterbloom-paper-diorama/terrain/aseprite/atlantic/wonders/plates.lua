-- Stitch the full-scale landscapes into copies of the original Atlantic plates.
-- Each site is drawn once. Compose shared plates before cutting at tile borders.
local here=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(here.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local cluster=dofile(here.."/../canadian_shield/clusters.lua")
local meadow=dofile(here.."/../canadian_shield/understory.lua")(L,C)
local out=assert(app.params.out)
local iso=root.."/godot/assets/iso/tiles/"
local floodplain=app.params.district=="mississippi"
local andes=app.params.district=="andes"
local amazon=app.params.district=="amazon"
local district=amazon and "amazon/" or andes and "andes/" or (floodplain and "mississippi/" or "wonders/")
local dest=app.params.dest or iso..district
local masters=app.params.masters or root.."/aseprite/iso/"..district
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
local prior={}
local previous={"fjord","iberia"}
if floodplain or andes or amazon then previous[#previous+1]="wonders" end
if amazon then previous[#previous+1]="andes" end
local wonders,coast={},{}
for _,name in ipairs(previous) do
 local doc=assert(io.open(iso..name.."/profile.json"))
 local original=json.decode(doc:read("*a"))
 doc:close()
 for angle,keys in pairs(original.plates) do
  for _,key in ipairs(keys) do
   local stem="r"..angle.."_"..key
   prior[stem]=name
   if name=="wonders" then wonders[stem]=true end
   if name=="iberia" or name=="fjord" then coast[stem]=name end
  end
 end
end
local sites={{"shield",55,193,432},{"canyon",56,318,460},{"iguazu",322,264,460}}
if floodplain then sites={{"mississippi",174,302,432}} end
if andes then sites={{"mississippi",157,286,432},{"andes",230,333,432}} end
if amazon then sites={{"amazon",332,222,432},{"iguazu",331,331,460}} end
-- Revision nine moves the falls. Restore their earlier shores from the
-- base survey, keeping any later Andean edits on the same plates.
local function restore(img,stem,p,layer,kind)
 local base=Image(768,524,ColorMode.RGB)
 if coast[stem] then
  base:drawImage(load(iso..coast[stem].."/plates/"..stem.."_"..kind..".png"),Point(0,0))
 elseif p[kind] and p[kind]~="" then
  base:drawImage(load(iso.."atlantic/"..p[kind]),Point(0,0))
 end
 if prior[stem]=="andes" then
  local old=load(iso.."wonders/plates/"..stem.."_"..kind..".png")
  for y=0,523 do for x=0,767 do
   local pixel=img[layer]:getPixel(x,y)
   if pixel~=old:getPixel(x,y) then base:drawPixel(x,y,pixel) end
  end end
 end
 img[layer]:clear()
 img[layer]:drawImage(base,Point(0,0))
end
for r=0,3 do
 if (app.params.rots or "0123"):find(tostring(r)) then
 local patches={}
 local oldx,oldy=16*(322-264),16*(322+264-383)
 for i=1,r do oldx,oldy=-oldy,oldx end
 for _,site in ipairs(sites) do
  local a,b=16*(site[2]-site[3]),16*(site[2]+site[3]-383)
  for i=1,r do a,b=-b,a end
  local patch={x=a-1088,y=b/2-700,site=site[1],left=1088-664,top=700-site[4],raw={}}
  local review=site[1]=="shield" and here.."/../canadian_shield/art/" or here.."/"..site[1].."/"
  if floodplain or andes or site[1]=="amazon" then review=here.."/../"..site[1].."/art/" end
  for n,suffix in ipairs(layers) do
   patch.raw[n]=load(review.."view"..r.."_"..suffix..".png")
   patch[n]=load(out.."/"..patch.site.."/view"..r.."_"..suffix..".png")
  end
  -- The reflected canopy and rock share the exact approved waterline.
  local path=out.."/"..patch.site.."/view"..r
  if patch.site=="shield" then patch.rim=load(path.."_pick.png") end
  local reflection=L.newSprite(2176,1344,{"Reflection"})
  local mirror=reflection.cels[1].image
  mirror:drawImage(load(path.."_mirror.png"),Point(0,0))
  local orig=load(review.."view"..r.."_mirror.png")
  -- Fill isolated pinholes before slicing. Neighbours on different plates
  -- must still count as connected water. Keep the original masters intact.
  cluster(patch.raw[3],function(x,y)
   patch.raw[1]:drawPixel(x,y,patch.raw[1]:getPixel(x-1,y))
   patch.raw[2]:drawPixel(x,y,patch.raw[2]:getPixel(x-1,y))
   patch.raw[4]:drawPixel(x,y,0)
   orig:drawPixel(x,y,0)
  end,true)
  for y=0,795 do for x=0,1327 do
   mirror:drawPixel(patch.left+x,patch.top+y,orig:getPixel(x,y))
  end end
  local direct=floodplain or patch.site=="andes" or patch.site=="amazon"
  local label=direct and "mirror" or patch.site.."_mirror"
  L.saveAndExport(reflection,masters..label..r..".aseprite",dest..(direct and "" or patch.site.."/").."mirror"..r..".png")
  reflection:close()
  patches[#patches+1]=patch
 end
 for _,p in ipairs(manifest.rotations[tostring(r)]) do
  local stem=string.format("r%d_c%d_%d",r,p.tx,p.ty)
  local revert=amazon and wonders[stem] and math.abs(p.world_x+384-oldx)<1472 and math.abs(p.world_y+262-oldy/2)<962
  -- At 180 degrees the old treetops extended onto two plates above
  -- the ridge. Repaint their base as well when the canopy recedes.
  local back=not (floodplain or andes or amazon) and r==2 and p.ty==6 and (p.tx==9 or p.tx==10)
  local changed=(revert or back) and 1 or 0
  local spr
  local img={}
  for _,patch in ipairs(patches) do
   local dx,dy=p.world_x-patch.x,p.world_y-patch.y
   local x0,x1=math.max(0,-dx),math.min(767,2175-dx)
   local y0,y1=math.max(0,-dy),math.min(523,1343-dy)
   if revert or (x1>=x0 and y1>=y0) then
    if not spr then
     spr=L.newSprite(768,524,names)
     for n,name in ipairs(names) do
      img[n]=L.getLayerImage(spr,name)
      local file=p[mapping[name]]
      if prior[stem] then
       img[n]:drawImage(load(iso..prior[stem].."/plates/"..stem.."_"..mapping[name]..".png"),Point(0,0))
      elseif file and file~="" then
       img[n]:drawImage(load(iso.."atlantic/"..file),Point(0,0))
      end
      if revert then restore(img,stem,p,n,mapping[name]) end
     end
    end
    local hits=0
    for y=y0,y1 do for x=x0,x1 do
     local i,j=x+dx,y+dy
     local u,v=i-patch.left,j-patch.top
     if u>=0 and v>=0 and u<1328 and v<796 then
      for n=1,4 do img[n]:drawPixel(x,y,patch.raw[n]:getPixel(u,v)) end
      hits=hits+1
     elseif patch[1]:getPixel(i,j)~=0 or patch[4]:getPixel(i,j)~=0 then
      if patch.site~="shield" or not meadow(patch,r,i,j,img[4]:getPixel(x,y)~=0) then
       for n=1,4 do img[n]:drawPixel(x,y,patch[n]:getPixel(i,j)) end
       hits=hits+1
      else
       -- No opaque ridge in front of a visible meadow or river pixel.
       patch.rim:drawPixel(i,j,0)
      end
     end
    end end
    if hits>0 then print("Footprint",stem,patch.site,hits) end
    changed=changed+hits
   end
  end
   if changed>0 then
    -- A connected water thread can become one pixel when sliced at the
    -- edge of a plate. Reconcile the bed, mask and normal together.
    local fixed=0
    if floodplain or andes or amazon then
     -- Preserve inherited shore details and the approved canvas. Where the
     -- two surveys meet, fill isolated puddles just outside its perimeter.
     local function bank(x,y)
      if x<1 or y<1 or x>=767 or y>=523 or img[3]:getPixel(x,y)==0 then return end
      for j=y-1,y+1 do for i=x-1,x+1 do
       if (i~=x or j~=y) and img[3]:getPixel(i,j)~=0 then return end
      end end
      img[3]:drawPixel(x,y,0)
      img[4]:drawPixel(x,y,0)
      for k=1,2 do img[k]:drawPixel(x,y,img[k]:getPixel(x-1,y)) end
     end
     if andes or amazon then
      -- A steep foreground ridge may expose single ocean pixels between
      -- crowns outside the original view. Only close isolated interior
      -- holes, preserving water threads across the neighbouring plates.
      local marks=Image(img[3])
      cluster(marks,bank,true)
     end
     for _,patch in ipairs(patches) do
      local dx,dy=p.world_x-patch.x-patch.left,p.world_y-patch.y-patch.top
      for y=0,795 do bank(-1-dx,y-dy);bank(1328-dx,y-dy) end
      for x=0,1327 do bank(x-dx,-1-dy);bank(x-dx,796-dy) end
     end
    else
     fixed=cluster(img[3],function(x,y)
      img[4]:drawPixel(x,y,0)
      img[1]:drawPixel(x,y,C.slate_dark)
      img[2]:drawPixel(x,y,L.packNormal(-.1,.82,.5))
     end,true)
     fixed=fixed+cluster(img[1],function(x,y)
      img[2]:drawPixel(x,y,0)
      img[3]:drawPixel(x,y,C.water_mid)
      img[4]:drawPixel(x,y,app.pixelColor.rgba(255,255,255,255))
     end,true)
     -- A pixel with its neighbour across a plate seam belongs to the
     -- original artwork. Preserve the entire centre after border cleanup.
     if fixed>0 then
      for _,patch in ipairs(patches) do
       local dx,dy=p.world_x-patch.x-patch.left,p.world_y-patch.y-patch.top
       for y=math.max(0,-dy),math.min(523,795-dy) do
        for x=math.max(0,-dx),math.min(767,1327-dx) do
         for n=1,4 do img[n]:drawPixel(x,y,patch.raw[n]:getPixel(x+dx,y+dy)) end
        end
       end
      end
     end
    end
    spr.layers[2].isVisible=false
    spr.layers[4].isVisible=false
    spr:saveAs(masters..stem..".aseprite")
    export(spr,stem)
    print("Stitched",stem,changed,fixed)
   end
  if spr then spr:close() end
 end
 for _,patch in ipairs(patches) do
  if patch.rim then patch.rim:saveAs(out.."/shield/view"..r.."_rim.png") end
 end
 end
end
