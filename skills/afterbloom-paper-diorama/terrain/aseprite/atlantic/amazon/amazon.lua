local dir=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(dir.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local cluster=dofile(dir.."/clusters.lua")
local out=assert(app.params.out)
local floor,ceil,abs,min,max,sqrt,sin,cos,exp=math.floor,math.ceil,math.abs,math.min,math.max,math.sqrt,math.sin,math.cos,math.exp
local tau=math.pi*2
local site=app.params.site=="1"
local atlas=dofile(dir.."/../wonders/site.lua")
atlas.radius,atlas.extent=50,59
local radius=atlas.radius
local function inside(x,z)
 local gx,gz=math.floor((x+z)/32+.5),math.floor((z-x)/32+.5)
 return atlas.inside(gx,gz)
end
local W,H,A,B=1328,796,664,432
if site then W,H,A,B=atlas.W,atlas.H,atlas.A,atlas.B end

-- The complete preview remains intact. Outside it, descend to the original shore.
local terrain
if site then
 local file=assert(io.open(root.."/godot/assets/data/atlantic_layout.json"))
 terrain=json.decode(file:read("*a")).terrain
 file:close()
end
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
local R=dofile(dir.."/river.lua")
-- The downstream tip thins into strings of flooded shrubs. Several
-- overlapping lobes make the bank of one island, leaving open chutes.
local function bar(u,v,x,y,len,rad,skew,bow)
 local t=(u-x)/len
 if abs(t)>2.35 then return -148 end
 local along=min(1,max(-1,t))
 local a=v-y-along*skew-bow*(1-along*along)
 local wide=rad*(1-.32*along)
 return (1-sqrt(t*t+(a/wide)^2))*rad-max(0,abs(t)-1)*len*.64
end
local function field(x,z)
 local u,v=R.axes(x,z)
 local s=v-R.axis(u)
 local localNoise=noise(x/34,z/25)*7+noise(z/12,x/11)*3.4+noise(x/4,z/5)*1.4
 local tidal=noise(u/89,v/57)*21+noise(u/51,s/39)*9
 local bank=abs(s)-(s>0 and 274 or 282)+tidal+localNoise+sin(.015*u+s*.005)*21
 local island=max(bar(u,s,-146,-125,179,52,18,9),
  bar(u,s,-42,-111,133,31,8,-4),bar(u,s,-192,-91,82,18,-16,8),
  bar(u,s,146,124,180,47,-18,-4),bar(u,s,80,95,92,17,-10,-3),
  bar(u,s,276,110,139,30,8,-9),bar(u,s,283,-131,135,38,-22,9),
  bar(u,s,421,-153,193,45,-9,11),bar(u,s,-397,138,209,61,26,-21),
  bar(u,s,-540,-79,117,31,9,-10),bar(u,s,554,112,77,15,-13,4),
  bar(u,s,-114,127,54,17,5,-10),bar(u,s,61,-158,63,14,7,4))
 island=island+localNoise*.75+.29*tidal
 local d=max(bank,island)
 -- Backwater arc beyond the main channel and a slack tributary mouth.
 local q=(u+91)*.74
 local r=s-403+21*sin(.013*u)
 local ox=max(abs(sqrt(q*q+r*r)-105)-23+localNoise*.77, -r-64+.19*q)
 local mouth=max(abs(u+360-91*sin(v*.012+.4)-.44*v)-32+localNoise,s+146)
 local pool=max(abs(u-190-47*sin(.02*v)+.3*v)-21+localNoise,142-s)
 d=min(d,ox,mouth,pool)
 local flood=.53+.21*noise(u/69,v/38)+.23*noise(x/25,z/19)
 if d<0 then
  local still=abs(s)>216+tidal*1.35+localNoise or (d> -26 and flood>.65)
  return d,0,still and 0 or (s<-20+noise(u/52,v/32)*18 and 1 or 2)
 end
 local sand=clamp(.53+.5*sin(.014*u-.8)+tidal*.024+.29*noise(x/33,z/27))
 local ht=curve(d/26)*(6+flood*9)+curve(d/95)*(9+tidal*.36)+.3*localNoise
 if d<3.6+sand*sand*14+localNoise*.47 and sand>.4 then
  return d,max(.35,ht*.56),1.6
 end
 return d,max(1,ht),flood
end
local moss={C.night_deep,C.jungle_deep,C.pine_deep,C.jungle_shade,C.jungle_moss,C.pine_mid,C.jungle_mid,C.jungle_sun,C.jungle_hi}
local sand={C.soil_dark,C.soil_warm,C.slate_mid,C.delta_shade,C.ochre_mid,C.ochre_light,C.delta_sand,C.plaster_mid,C.stone_crown}
local function paint(x,z,h,d,f,px,j,lum,top)
 local bits=noise(x/4,z/4)*.87+hash(px//2,j)*.27
 local clump=noise(x/19,z/16)*.79+noise(x/8,z/12)*.47
 local pal=moss
 local l=3.75+1.9*lum+clump+bits+.42*f
 if f>1 then
  pal=sand
  l=4.06+2.6*curve(d/11)+.32*bits+clump*.44+.47*sin(d*.59+clump)
 elseif d<5 then l=l-1.44+bits*.48
 elseif d<17 then l=l-.78+bits*.63 end
 if not top then l=l-.63 end
 if (px+j)%2==1 and l%1>.52 and l%1<.66 then l=l+.55 end
 return pal[max(1,min(9,floor(l+.4)))]
end
local function margin(x,z,d,h,forest)
 local dist=max(abs(x),abs(z),sqrt(x*x+z*z)-211)
 if not site or dist<860 then return d,h,forest end
 local i,j=332+floor((x+z)/32+.5),222+floor((z-x)/32+.5)
 local sea=terrain[1+i+384*j]=="W"
 local n=noise(x/39,z/36)*12+noise(x/14,z/12)*4
 local fade=curve((dist-860+n)/78)
 if sea then
  d=min(d,920-dist+n)
  h=min(h,max(0,d*.55))
 elseif d<0 then
  d=mix(d,18,fade)
 end
 return d,mix(h,sea and 0 or 5,fade),forest
end
local stride,N=1081,1080
local function key(x,z) return 1+(x+N)//2+(z+N)//2*stride end
local Z,D,S={},{},{}
local function survey()
 for z=-N,N,2 do
  for x=-N,N,2 do
   local i=key(x,z)
   D[i],Z[i],S[i]=margin(x,z,field(x,z))
  end
 end
 if site and (app.params.rots or "0123"):find("0") then
  local data={rock={},water={},corners={}}
  for j=-radius,radius do for i=-radius,radius do
   if atlas.inside(i,j) then
    local k=key(16*(i-j),16*(i+j))
    local group=D[k]<0 and data.water or data.rock
    group[#group+1]={i,j}
   end
   if atlas.inside(i,j) and atlas.inside(i-1,j-1) and atlas.inside(i-1,j) and atlas.inside(i,j-1) then
    local k=key(16*(i-j),16*(i+j-1))
    data.corners[#data.corners+1]={i,j,max(1,min(5,floor(Z[k]/11+.5)))}
   end
  end end
  local file=assert(io.open(out.."/survey.json","w"))
  file:write(json.encode(data));file:close()
 end
 print("Survey",#D)
end
local function value(t,x,z) return t[key(x,z)] or 0 end
local white=app.pixelColor.rgba(255,255,255,255)
local function build(r)
 local spr=L.newSprite(W,H,{"Soundings","Flooded banks","Igapo and palms","Water mask","Normals"})
 local bed,g,wood,wet,norm
 for i,layer in ipairs(spr.layers) do
  local img=L.getLayerImage(spr,layer.name)
  if i==1 then bed=img elseif i==2 then g=img elseif i==3 then wood=img elseif i==4 then wet=img else norm=img end
 end
 local echo=Image(W,H,ColorMode.RGB)
 local depth={}
 local picks=site and Image(W,H,ColorMode.RGB) or nil
 local function idx(x,y) return 1+x+y*W end
 local inv=(4-r)%4
 local ax,az=turn(1,0,inv)
 local bx,bz=turn(0,1,inv)
 for px=site and A-1040 or 0,site and A+1040 or W-1 do
  local sx=px-A
  local front=H
  local started=false
  for sy=site and 1040 or 1066,site and -1040 or -990,-2 do
   local x,z=ax*sx+bx*sy,az*sx+bz*sy
   local k=key(x,z)
   local h,d=Z[k],D[k]
   local top=floor(B+.5*sy-h+.5)
   if site and (not inside(x,z)) then
    if not started and sy>0 then front=B+sy//2 end
   elseif top<front then
    started=true
    if site then
     local color=app.pixelColor.rgba(floor((x+z)/32+.5)+64,floor((z-x)/32+.5)+64,0,255)
     for j=max(0,top),front-1 do picks:drawPixel(px,j,color) end
    end
    if front<=0 then break end
    if d<0 then
     for j=max(0,top),front-1 do
      local tide=noise(px/19,j/2.4)+.43*noise(x/49,z/42)
      local dep=-d+3.3*tide
      local col
      if S[k]==0 then
       col=dep>32 and C.jungle_shade or dep>14 and C.jungle_mid or dep>8 and C.jungle_moss or C.copper_patina
      elseif S[k]==1 then
       col=dep>44 and C.tunic_navy or dep>14 and C.water_deep or C.water_mid
      else
       col=dep>36 and C.water_deep or dep>16 and C.water_mid or dep>6 and C.water_sun or C.water_bright
      end
      if dep<3.3 and tide>-.38 then col=C.delta_shade end
      if dep<1.4 and tide>.53 then col=C.crystal_hi end
      wet:drawPixel(px,j,white)
      bed:drawPixel(px,j,col)
      depth[idx(px,j)]=sy
     end
    else
     local dx=(value(Z,x+ax*4,z+az*4)-value(Z,x-ax*4,z-az*4))*.125
     local dy=(value(Z,x+bx*4,z+bz*4)-value(Z,x-bx*4,z-bz*4))*.125
     local lum=(.58*dx+.56*dy+.58)/sqrt(1+dx*dx+dy*dy)
     for _,q in ipairs({6,14,26,44,65}) do
      if value(Z,x-ax*q-bx*q*.5,z-az*q-bz*q*.5)>h+q*.77 then lum=lum-.42;break end
     end
     local n=L.packNormal(-dx*.65,1,max(.15,.77-dy*.56))
     for j=max(0,top),front-1 do
      local c=paint(x,z,h-(j-top),d,S[k],px,j,lum,j==top)
      g:drawPixel(px,j,c)
      norm:drawPixel(px,j,n)
      depth[idx(px,j)]=sy
     end
    end
    front=top
   end
  end
  -- The reflected ray travels from the water surface back towards its bank.
  for sy=site and -960 or -866,site and 960 or 770,2 do
   local x,z=ax*sx+bx*sy,az*sx+bz*sy
   local h=value(Z,x,z)
   if h>0 then
    local j0=B+sy//2
    local source=floor(j0-h+.5)
    if source>=0 and source<H then
     local col=g:getPixel(px,source)
     if col~=0 then
      local last=min(H-1,floor(j0+h))
      for j=max(0,j0),last do
       if wet:getPixel(px,j)~=0 then echo:drawPixel(px,j,col) end
      end
     end
    end
   end
  end
 end
 local plant=dofile(dir.."/grove.lua")
 plant({C=C,L=L,px=A,py=B,W=W,H=H,rot=r,wood=wood,g=g,bed=bed,echo=echo,wet=wet,norm=norm,idx=idx,depth=depth,
   R=R,noise=noise,hash=hash,turn=turn,picks=picks,inside=inside,point=function(x,z) local k=key(x,z);return Z[k],D[k],S[k] end})
 cluster(bed,function(x,y)
  g:drawPixel(x,y,C.slate_dark);norm:drawPixel(x,y,L.packNormal(-.1,.75,.56));wet:drawPixel(x,y,0)
 end,true)
 cluster(g,function(x,y)
  bed:drawPixel(x,y,C.water_mid);norm:drawPixel(x,y,0);wet:drawPixel(x,y,white)
 end,true)
 cluster(wood)
 for px=0,W-1 do for j=0,H-1 do
  if wet:getPixel(px,j)==0 then echo:drawPixel(px,j,0) end
 end end
 cluster(echo,nil,true)
 local stem=out.."/view"..r
 if picks then picks:saveAs(stem.."_pick.png") end
 spr.layers[4].isVisible=false;spr.layers[5].isVisible=false
 spr:saveAs(stem..".aseprite")
 for _,pair in ipairs({{"Water mask","mask"},{"Soundings","bed"},{"Normals","normal"}}) do
  L.exportLayerPNG(spr,pair[1],stem.."_"..pair[2]..".png")
 end
 L.exportLayersPNG(spr,{"Flooded banks","Igapo and palms"},stem.."_ground.png")
 local ref=L.newSprite(W,H,{"Reflected canopy"})
 ref.cels[1].image:drawImage(echo,Point(0,0))
 L.saveAndExport(ref,stem.."_mirror.aseprite",stem.."_mirror.png")
 ref:close();spr:close()
 print("Amazon",r)
end
survey()
for r in string.gmatch(app.params.rots or "0123","%d") do build(tonumber(r)) end
