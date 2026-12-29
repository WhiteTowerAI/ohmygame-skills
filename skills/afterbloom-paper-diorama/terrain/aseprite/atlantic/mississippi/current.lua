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
 local function world(x,z)
  local u,v=turn(x,z,r)
  return A+round(u),B+round(v*.5)
 end
 local river=dofile(dir.."/river.lua")
 local ox,oy=A-336,B-212
 local function flow(ink,f,n)
  local function span(x,y,w,c)
   x=round(x);y=round(y)
   if y<oy or y>=oy+396 then return end
   for j=x,x+w-1 do
    if j>=ox and j<ox+672 and wet(j,y) then ink:drawPixel(j-ox,y-oy,c) end
   end
  end
  -- Strands accelerate in the thalweg and curl toward the eroding bank.
  for i=1,186 do
   local t=(f/n+.5+.5*hash(42,i))%1
   local power=sin(t*math.pi)
   local u=hash(i,61)*389
   local offset=hash(i,11)
   local speed=(1.04-abs(offset)*.6)*(52+22*hash(99,i))
   local length=(6+6*hash(101,i))*power
   if length>1 then
    local shine=power+.36*hash(i,16)
    local c=shine>1.26 and C.water_foam or shine>.93 and C.crystal_hi or shine>.68 and C.water_bright or C.water_sun
    for j=0,floor(length) do
     local k=u+speed*t-j
     local center,width=river(k)
     local x,y=world(k,center+offset*width+2.4*sin(j*.2+t*6+i))
     if j%8~=5 then
      if j%5<2 then span(x,y+1,3,C.water_deep) end
      span(x,y,round(2+power),j<2 and c or C.water_sun)
     end
    end
   end
  end
  -- Short glints drift along the backwater instead of following the river.
  for i=1,105 do
   local a=hash(i,92)*2.24
   local radius=96+hash(i,12)*15
   local t=(f*2/n+.5+.5*hash(i,5))%1
   local x,y=world(178+1.14*radius*sin(a),-126-radius*cos(a))
   local strength=sin(t*math.pi)
   if strength>.33 then span(x+t*7,y,round(2+strength*4),strength>.94 and C.crystal_hi or C.water_sun) end
  end
 end
 local function rings(ink,f,n)
  local function point(x,y,c)
   x=round(x);y=round(y)
   if wet(x,y) and x>=ox and y>=oy and x<ox+672 and y<oy+396 then ink:drawPixel(x-ox,y-oy,c) end
  end
  for i=1,15 do
   local t=(f/n+i*.381966)%1
   local k=hash(39,i)*269
   local mid,width=river(k)
   local x,y=world(k+6*t,mid+width*.84*(i%2==0 and 1 or -1))
   if i%3==0 then x,y=world(172+112*sin(i*.55),-131-96*cos(i*.55)) end
   local R=4+17*(1-(1-t)^1.63)
   local b=sin(t*math.pi)
   for j=0,90 do
    local a=tau*j/90
    local w=sin(4*a+i+1.1*t)+cos(7*a+4*t)*.62
    if w>1.22-1.65*b then
     local u=x+R*cos(a)
     local v=y+R*.48*sin(a)
     point(u,v+1,C.water_deep);point(u+1,v+1,C.water_deep)
     point(u,v,w>.87 and C.water_foam or C.water_bright);point(u+1,v,C.water_sun)
    end
   end
  end
 end
 cycle(stem,"Current",672,396,96,12,flow)
 cycle(stem,"Rings",672,396,48,8,rings)
 print("Mississippi",r)
end
for r in string.gmatch(app.params.rots or "0123","%d") do visit(tonumber(r)) end
