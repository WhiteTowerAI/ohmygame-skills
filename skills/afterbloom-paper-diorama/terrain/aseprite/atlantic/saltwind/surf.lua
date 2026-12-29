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
-- Refract short breaking crests around the exposed sand. In the lee
-- use isolated oval rings and tide glints. All phase samples share the
-- real wet mask from the native terrain export.
local tile=root.."/godot/assets/iso/tiles/"
local function jsonfile(path)
 local file=assert(io.open(tile..path))
 local data=json.decode(file:read("*a"));file:close()
 return data
end
local manifest=jsonfile("atlantic/continent_slab_manifest.json")
local keys=jsonfile("saltwind/profile.json").plates
local w,h,ax,ay=672,396,336,212
local function visit(r)
 local stem=out.."/view"..r
 local tables={}
 local allowed={}
 for _,key in ipairs(keys[tostring(r)]) do allowed[key]=true end
 for _,p in ipairs(manifest.rotations[tostring(r)]) do
  local key=string.format("c%d_%d",p.tx,p.ty)
  if allowed[key] then
   p.river_mask="saltwind/plates/r"..r.."_"..key.."_river_mask.png"
   tables[#tables+1]=p
  end
 end
 local X,Z=turn(16*(201-105),16*(201+105-383),r)
 local pad=80
 local m=Image(w+2*pad,h+2*pad,ColorMode.RGB)
 for _,t in ipairs(tables) do
  local doc=assert(app.open(tile..t.river_mask))
  m:drawSprite(doc,1,Point(t.world_x-X+ax+pad,t.world_y-Z/2+ay+pad))
  doc:close()
 end
 local function wet(x,y) return x>=0 and x<w and y>=0 and y<h and m:getPixel(x+pad,y+pad)~=0 end
 local W0,H0=m.width,m.height
 local dist={}
 for y=0,H0-1 do for x=0,W0-1 do dist[y*W0+x+1]=m:getPixel(x,y)==0 and 0 or 999 end end
 -- The half-height isometric projection compresses the vertical axis.
 for k=1,2 do
  local step=k==1 and 1 or -1
  for y=k==1 and 1 or H0-2,k==1 and H0-2 or 1,step do
   for x=k==1 and 1 or W0-2,k==1 and W0-2 or 1,step do
    local i=y*W0+x+1
    local j=i-step*W0
    dist[i]=min(dist[i],dist[i-step]+1,dist[j]+2,dist[j-step]+2.236,dist[j+step]+2.236)
   end
  end
 end
 local surf,quiet={},{}
 for y=2,h-3 do for x=3,w-4 do
  if wet(x,y) then
   local a,b=turn(x-ax,(y-ay)*2,(4-r)%4)
   local u,v=(a+b)/32,(b-a)/32
   local d=dist[(y+pad)*W0+x+pad+1]
   local exterior=(v<min(-3.2,-7.2+.034*(u+2)^2) or u>12 and v<-.7 or (u< -13 and v< -2))
   local jitter=hash(x//2,y)
   if exterior and d<65 then
    local f=clamp((d-2)/51)
    local phase=d*(1-.48*f)+(-v*17-89+.62*u)*(.48*f)
    local crest=phase/31+.14*sin(u*1.47+v*.43)+.06*noise(u*2,v*2)+.023*jitter
    local edge=clamp(min(x,w-x,y,h-y)/18)
    surf[#surf+1]={x,y,crest,noise(u*.91,v*.9)+noise(u*2.4,v*2.36)*.52,jitter,
       edge*curve((66-d)/37),u*.9-v*.5,d}
   elseif d>7 and d<45 and hash(x+37,y+19)>.9957 then quiet[#quiet+1]={x,y} end
  end
 end end
 local function span(ink,x,y,n,c)
  for i=0,n-1 do if wet(x+i,y) then ink:drawPixel(x+i,y,c) end end
 end
 local function foam(ink,frame,n)
  local time=frame/n
  for _,s in ipairs(surf) do
   local k=(s[3]+time*2)%1
   local force=(.67+.31*s[4]+.21*sin(s[7]-time*tau)+.16*s[5])*s[6]
   if force>.29 then
    if k<.058*force then
     ink:drawPixel(s[1],s[2],force>.55 and C.water_foam or C.water_bright)
    elseif k<.16*force and s[5]<.37 then
     ink:drawPixel(s[1],s[2],C.water_bright)
    elseif k>.93 and s[5]>.32 and force>.55 then
     ink:drawPixel(s[1],s[2],C.water_sun)
    elseif s[8]<6 and k<.46 and s[5]>.14+k*.72 then
     ink:drawPixel(s[1],s[2],k<.19 and C.water_foam or C.water_bright)
    end
   end
  end
  for i,q in ipairs(quiet) do
   local t=(time+i*.6180339)%1
   local power=sin(t*math.pi)
   if i%9==2 then
    local radius=2+t*12
    for j=0,39 do
     local a=tau*j/40
     if power>.19 and abs(sin(a))>.46 and sin(3*a+t*3)<power then
      local x,y=round(q[1]+radius*cos(a)),round(q[2]+.46*radius*sin(a))
      span(ink,x,y,2,power>.7 and C.water_bright or C.water_sun)
     end
    end
   elseif t<.32 then
    local dx=round(9*t+sin(i)*1.4)
    local len=round(6*sin(t/.32*math.pi))
    if len>1 then span(ink,q[1]+dx,q[2],len,len>4 and C.water_bright or C.water_sun) end
   end
  end
 end
 cycle(stem,"Surf",w,h,96,12,foam)
 print("Surf",r,#surf,#quiet)
end
for r in (app.params.rots or "0123"):gmatch("%d") do visit(tonumber(r)) end
