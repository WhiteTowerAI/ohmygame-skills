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
 local function pos(u,s)
  local a,b=R.plane(u,s+R.axis(u))
  local x,y=turn(a,b,r)
  return A+x,B+y*.5
 end
 local ox,oy=A-336,B-212
 local function span(ink,x,y,w,c)
  x,y=round(x),round(y)
  if y<oy or y>=oy+396 then return end
  for i=x,x+w-1 do
   if i>=ox and i<ox+672 and wet(i,y) then ink:drawPixel(i-ox,y-oy,c) end
  end
 end
 -- Long, interrupted reflections follow each lane, accelerating into the main channel.
 local function flow(ink,f,n)
  for i=1,258 do
   local a=hash(i+14,36)*358
   local side=hash(i,28)
   local quiet=abs(side)>.56
   local t=(f/n*(quiet and 1 or 2)+hash(i,101))%1
   local bright=sin(math.pi*t)
   local reach=(quiet and 34 or 56)+hash(29,i)*14
   local length=round(bright*(7+4*hash(i,55)))
   if length>2 then
    local k=bright+.32*hash(57,i)
    local c=k>1.25 and C.water_foam or k>.95 and C.crystal_hi or k>.72 and C.water_bright or C.water_sun
    for j=0,length do
     local u=a+reach*(t-.5)-j
     local s=side*231+3*sin(u*.05+i+tau*t)
     if s>40 and s<130 then s=s-18*sin(.012*(u-12)) end
     local x,y=pos(u,s)
     if j%8~=4 then
      if k>.88 and j%6<3 then span(ink,x,y+1,3,C.water_deep) end
      span(ink,x-1,y,round(2+bright),j>length*.4 and C.water_sun or c)
     end
    end
   end
  end
  for i=1,88 do
   local t=(f*3/n+hash(i,102))%1
   local u=hash(i,18)*301+11*t
   local x,y=pos(u,hash(32,i)*208)
   if t<.79 then
    span(ink,x,y,round(2+5*sin(t*math.pi)),t<.34 and C.water_foam or C.crystal_hi)
    if t>.19 and t<.41 then span(ink,x+1,y+2,3,C.water_bright) end
   end
  end
 end
 -- Side-channel rings start under the overhanging forest and split at the bank.
 local function eddies(ink,f,n)
  for i=1,24 do
   local u=hash(51,i)*306
   local s=hash(i,77)*216
   local t=(f/n+i*.618034)%1
   local x,y=pos(u+t*8,s)
   local power=sin(math.pi*t)
   local radius=2+(1-(1-t)^1.62)*(14+hash(i,21)*7)
   local function ring(rad,strength)
    for j=0,72 do
     local a=tau*j/72
     local w=sin(a*5+2*t+i)+.56*cos(3*a+4*t+i)
     if w>1.42-1.88*strength then
      local xx=x+rad*cos(a)+.7*w
      local yy=y+.5*rad*sin(a)
      span(ink,xx,yy+1,2,C.water_deep)
      span(ink,xx,yy,round(2+power),strength>.64 and w>.8 and C.crystal_hi or C.water_sun)
     end
    end
   end
   ring(radius,power)
   if t>.19 and radius>7 then ring(radius-5,power*.67) end
  end
 end
 cycle(stem,"Current",672,396,96,12,flow)
 cycle(stem,"Eddies",672,396,48,8,eddies)
 print("Channel motion",r)
end
for r in string.gmatch(app.params.rots or "0123","%d") do visit(tonumber(r)) end
