-- Portable subset. Apply the original street details to the two cottages and finish both bridge orientations.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(app.fs.joinPath(dir,"iso_bldg_lib.lua"))
local root,C=L.init()

local finish=dofile(app.fs.joinPath(dir,"iso_material_detail.lua"))
local arch=app.fs.joinPath(dir,"architecture")
local lots={
  bldg_cottage_new_england={ax=40,coast="new_england"},
  bldg_cottage_algarve={ax=40,coast="algarve"}
}
local streets=dofile(app.fs.joinPath(arch,"streets.lua"))
local masters=app.fs.joinPath(root,"aseprite","iso")
local exports=app.fs.joinPath(root,"godot","assets","iso","buildings")
local output=app.params.out or root
local dayDir=app.fs.joinPath(output,"godot","assets","iso","buildings")
local docDir=app.fs.joinPath(output,"aseprite","iso")
app.fs.makeAllDirectories(dayDir)
app.fs.makeAllDirectories(docDir)
local entries=app.fs.listFiles(masters)
table.sort(entries)
local function layer(sp,name)
  for _,l in ipairs(sp.layers) do if l.name==name then return l end end
end
local function image(sp,l,i)
  local frame=Image(sp.width,sp.height,ColorMode.RGB)
  if l then
    local cel=l:cel(i)
    if cel then frame:drawImage(cel.image,cel.position) end
  end
  return frame
end
local function original(sp,l)
  local name="Source "..l.name
  local copy=layer(sp,name)
  if copy then return copy end
  copy=sp:newLayer()
  copy.name=name
  for i=1,#sp.frames do sp:newCel(copy,i,image(sp,l,i)) end
  copy.isVisible=false
  return copy
end
local function paint(sp,l,i,img)
  local cel=l:cel(i)
  if cel then sp:deleteCel(cel) end
  sp:newCel(l,i,img)
end
local function process(item,stem)
  local path=app.fs.joinPath(masters,item)
  local slug=app.fs.joinPath(exports,stem)
  local sp=app.open(path)
  assert(sp and sp.colorMode==ColorMode.RGB,stem)
  local albedo=layer(sp,"day") or layer(sp,"sails") or layer(sp,"wheel") or layer(sp,"Linen and spars")
  local normal,emit=layer(sp,"normal"),layer(sp,"emit")
  assert(albedo and normal,stem)
  local profile=lots[stem]
  local src,base=original(sp,albedo),original(sp,normal)
  local lamps=profile and original(sp,assert(emit)) or emit
  local glow=profile and Image(sp.width*#sp.frames,sp.height)
  local oldLight=profile and Image{fromFile=slug.."_emit.png"}
  local atlas,natlas=Image(sp.width*#sp.frames,sp.height),Image(sp.width*#sp.frames,sp.height)
  local old=Image{fromFile=slug..".png"}
  local oldNormal=Image{fromFile=slug.."_n.png"}
  local changed=0
  for i=1,#sp.frames do
    local day,norm=image(sp,src,i),image(sp,base,i)
    local lamp=image(sp,lamps,i)
    local offset=(i-1)*sp.width
    if not profile then finish(L,C,day,norm,lamp,stem) end
    if profile then
      assert(sp.width==2*profile.ax,stem.." pivot")
      streets(L,C,day,lamp,norm,profile,stem)
    end
    for p in day:pixels() do
      local was=old:getPixel(p.x+offset,p.y)
      if not profile then assert(L.isOpaque(p())==L.isOpaque(was),stem.." outline drift") end
      local nn=norm:getPixel(p.x,p.y)
      assert(L.isOpaque(nn)==L.isOpaque(p()),stem.." normal alpha")
      local lit=lamp:getPixel(p.x,p.y)
      if profile then assert(not L.isOpaque(lit) or L.isOpaque(p()),stem.." light outside wall") end
      if p()~=was or nn~=oldNormal:getPixel(p.x+offset,p.y) or
          oldLight and lit~=oldLight:getPixel(p.x+offset,p.y) then changed=changed+1 end
    end
    paint(sp,albedo,i,day)
    paint(sp,normal,i,norm)
    if glow then
      paint(sp,emit,i,lamp)
      glow:drawImage(lamp,Point(offset,0))
    end
    atlas:drawImage(day,Point(offset,0))
    natlas:drawImage(norm,Point(offset,0))
  end
  if changed>0 or app.params.write_all then
    sp:saveAs(app.fs.joinPath(docDir,item))
    local out=app.fs.joinPath(dayDir,stem)
    L.exportImagePng(atlas,out..".png")
    L.exportNormalPng(natlas,out.."_n.png")
    if glow then L.exportImagePng(glow,out.."_emit.png") end
  end
  print(stem,changed)
  sp:close()
  return changed
end
for _,stem in ipairs({"bldg_cottage_new_england","bldg_cottage_algarve","bldg_bridge","bldg_bridge_rot"}) do
  process(stem..".aseprite",stem)
end
