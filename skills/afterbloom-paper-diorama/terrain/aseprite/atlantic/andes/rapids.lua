local dir=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(dir.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local cluster=dofile(dir.."/clusters.lua")
local out=assert(app.params.out)
local floor,ceil,abs,min,max,sqrt,sin,cos,exp=math.floor,math.ceil,math.abs,math.min,math.max,math.sqrt,math.sin,math.cos,math.exp
local tau=math.pi*2
local W,H,A,B=1328,796,664,432
local function clamp(t) return min(1,max(0,t)) end
local function curve(t) t=clamp(t);return t*t*(3-2*t) end
local function mix(a,b,f) return a+(b-a)*f end
local lut={}
for i=0,65535 do
 local v=((i+974)*2246822519)&0xffffffff
 v=((v~(v>>13))*3266489917)&0xffffffff
 lut[i]=((v~(v>>16))&65535)/32767.5-1
end
local function hash(x,y) return lut[(x*71+y*587)&65535] end
local function noise(x,y)
 local i,j=floor(x),floor(y)
 local u,v=curve(x-i),curve(y-j)
 local k=71*i+587*j
 return (lut[k&65535]*(1-u)+lut[(k+71)&65535]*u)*(1-v)+(lut[(k+587)&65535]*(1-u)+lut[(k+658)&65535]*u)*v
end
local function turn(x,y,r)
 if r==0 then return x,y elseif r==1 then return -y,x elseif r==2 then return -x,-y end
 return y,-x
end
local function round(x) return floor(x+.5) end
local function lake(stem)
 local doc=assert(app.open(stem.."_mask.png"))
 local mask=Image(W,H,ColorMode.RGB)
 mask:drawSprite(doc,1);doc:close()
 return function(x,y)
  return x>=0 and x<W and y>=0 and y<H and mask:getPixel(x,y)~=0
 end
end
local function cycle(stem,name,w,h,n,cols,paint)
 local doc=L.newSprite(w,h,{name})
 local atlas=Image(w*cols,h*n//cols,ColorMode.RGB)
 for f=0,n-1 do
  if f>0 then doc:newEmptyFrame() end
  doc.frames[f+1].duration=(floor((f+1)*1000/24+.5)-floor(f*1000/24+.5))/1000
  local ink=L.getLayerImage(doc,name,f+1)
  paint(ink,f,n)
  cluster(ink)
  atlas:drawImage(ink,Point((f%cols)*w,f//cols*h))
 end
 doc:newTag(1,n).name=name
 doc:saveAs(stem.."_"..name..".aseprite")
 atlas:saveAs(stem.."_"..name..".png")
 doc:close()
end
local function visit(r)
 local stem=out.."/view"..r
 local wet=lake(stem)
 local R=dofile(dir.."/river.lua")
 local function along(u,p)
  local mid,w=R.channel(u)
  local a,b=R.plane(u,mid+p*w)
  local x,y=turn(a,b,r)
  return A+x,B+y*.5-R.fall(u)
 end
 local ox,oy=A-336,B-212
 local function dab(ink,x,y,size,c)
  x,y=round(x),round(y)
  if y<oy or y>=oy+396 then return end
  for j=x,x+size-1 do
   if j>=ox and j<ox+672 and wet(j,y) then ink:drawPixel(j-ox,y-oy,c) end
  end
 end
 local function current(ink,f,n)
  -- Fast, narrow tongues through the gaps, broken into shorter rhythms at the foot of each step.
  for i=1,251 do
   local t=(f/n*2+hash(85,i))%1
   local amp=sin(math.pi*t)
   local s=hash(i,92)*382
   local p=hash(121,i)
   local reach=(.95-.29*abs(p))*(58+13*hash(i,91))*(1+R.rapid(s)*.54)
   local length=round(amp*(7+4*hash(i,52)))
   if length>=2 then
    local lead=s+reach*(t-.5)
    local l=amp+.24*hash(56,i)+.23*R.rapid(lead)
    for j=0,length do
     local u=lead-j
     local x,y=along(u,p+.027*sin(.17*u+i+t*6))
     local c=l>1.2 and C.water_foam or l>.85 and C.crystal_hi or l>.6 and C.water_bright or C.water_sun
     if j%7~=5 then
      if l>.65 then dab(ink,x-1,y+1,3,C.water_deep) end
      dab(ink,x-1,y,2+round(amp),j>length*.45 and C.water_sun or c)
     end
    end
   end
  end
 end
 local function whitewater(ink,f,n)
  -- Stationary crests form over the rock lips. Broken patches of foam
  -- travel away from each crest, then fall into slower-running pools.
  for k,origin in ipairs({-198,-60,16,112}) do
   for i=1,70 do
    local seed=k*113+i
    local a=hash(118,seed)*.87
    local t=(f/n*2+.5*hash(seed,57))%1
    local front=origin+6*sin(6*a+k)+4*sin(11*a+2*k)+8*hash(seed,29)
    local u=front+(23+9*hash(74,seed))*t*t
    local x,y=along(u,a+.058*sin(.19*u+seed+t*tau))
    local shine=sin(t*math.pi)+.22*hash(seed,116)
    if k==4 then shine=shine*.68 end
    if shine>.16 then
     local c=shine>.84 and C.water_foam or shine>.62 and C.crystal_hi or shine>.36 and C.water_bright or C.water_sun
     dab(ink,x-2,y+1,4,C.water_mid)
     dab(ink,x-1,y,round(2+shine*2),c)
     if shine>.77 then
      dab(ink,x-2,y-1,3,c)
      dab(ink,x+2,y-round(5*shine*(1-t)),2,C.water_foam)
     end
    end
   end
  end
  for i,stone in ipairs({{-99,17},{-41,-15},{49,13}}) do
   for sign=-1,1,2 do
    for j=1,22 do
     local k=stone[1]+j
     local mid,w=R.channel(stone[1])
     local v=stone[2]+sign*(6+j*.47+sin(f*tau/24+i+j*.32)*2)
     local x,y=along(k,v/w)
     if sin(j*.42-f*tau/16+i)>.15 then dab(ink,x-1,y,3,j<12 and C.water_foam or C.water_bright) end
    end
   end
  end
 end
 cycle(stem,"Current",672,396,96,12,current)
 cycle(stem,"Rapids",672,396,48,8,whitewater)
 print("Current and rapids",r)
end
for r in string.gmatch(app.params.rots or "0123","%d") do visit(tonumber(r)) end
