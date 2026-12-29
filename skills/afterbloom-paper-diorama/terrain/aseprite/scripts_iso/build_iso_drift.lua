-- Low sand tongue at the foot of the larger dunes. The inside fades
-- through the same sand and sandstone as the primary surface.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(app.fs.joinPath(dir,"iso_bldg_lib.lua"))
local root=L.init()
local out=root.."/godot/assets/iso/sprites/"
local C={}
for i,a in ipairs(L.ORDER) do C[i-1]=a.px end
local sat=function(v) return math.max(0,math.min(1,v)) end
local fl,abs,sin=math.floor,math.abs,math.sin
local function turn(i,u,v)
  if i==1 then return -v,u end
  if i==2 then return -u,-v end
  if i==3 then return v,-u end
  return u,v
end
local function crest(u,v)
  local d=v+5-9*(u/32)^2+2*sin(u*.11)
  local bend=(1-sat(abs(d)/(d>0 and 12 or 10)))
  local h=(1-math.cos(math.pi*bend))*.5
  return 7.5*sat(1-(u/31)^2)^1.18*h,d
end
for i=0,3 do
  local s,day,emit,norm=L.newBuildingSprite(128,96)
  s:deleteLayer(s.layers[2])
  local depth={}
  for u=-31,31 do for v=-15,15 do
    local h,d=crest(u,v)
    if h>.25 then
      local a,b=turn(i,u,v)
      local x,y=64+a-b,64+fl((a+b)/2)
      local du,dv=turn(i,(crest(u-1,v)-crest(u+1,v))*.5,(crest(u,v-1)-crest(u,v+1))*.5)
      local shade=L.packNormal((du-dv)*.26,.78,.62+(du+dv)*.22)
      local c=d< -2 and 79 or d<.5 and 89 or d<3 and 77 or 78
      if h<2 then c=(L.hash(fl(u/4),fl(v/2),42)%100<28) and 78 or 79 end
      for j=fl(h+.5)-1,fl(h+.5) do
        local z=2*(a+b)+j
        local k=(y-j)*128+x
        if z>(depth[k] or -1e3) then
          depth[k]=z
          day:drawPixel(x,y-j,C[c])
          norm:drawPixel(x,y-j,shade)
        end
      end
    end
  end end
  local stem="drift_r"..i
  L.finalizeNormalMap(day,norm)
  s:saveAs(root.."/aseprite/iso/"..stem..".aseprite")
  L.exportImagePng(day,out..stem..".png")
  L.exportNormalPng(norm,out..stem.."_n.png")
  L.N=nil
  s:close()
  print(stem)
end
