local dir=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(dir.."/../../scripts_iso/iso_lib.lua")
local _,C=L.init()
local cluster=dofile(dir.."/clusters.lua")
local out=assert(app.params.out)
local floor,ceil,abs,min,max,sqrt,sin,cos,exp=math.floor,math.ceil,math.abs,math.min,math.max,math.sqrt,math.sin,math.cos,math.exp
local tau=math.pi*2
local site=app.params.site=="1"
local atlas=dofile(dir.."/../wonders/site.lua")
local radius=atlas.radius
local function inside(x,z)
 local gx,gz=math.floor((x+z)/32+.5),math.floor((z-x)/32+.5)
 return atlas.inside(gx,gz)
end
local W,H,A,B=1328,796,664,432
if site then W,H,A,B=atlas.W,atlas.H,atlas.A,atlas.B end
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
local edge=site and dofile(dir.."/brook_edge.lua")(C,noise,hash,curve,mix,atlas)
local function turn(x,y,r)
 if r==0 then return x,y elseif r==1 then return -y,x elseif r==2 then return -x,-y end
 return y,-x
end
-- Glacial flow follows the long axis of these skerries. One metric
-- survey supplies the silhouettes, tree roots and highlights in all turns.
local function lens(x,z,cx,cz,rx,rz,slope)
 local u,v=x-cx,z-cz
 return (1-sqrt((u/rx)^2+((v-u*slope)/rz)^2))*min(rx,rz)
end
local function field(x,z)
 local a,b=.954*x+.300*z,-.300*x+.954*z
 local warp=42*noise(a/154,b/127)+12*noise(a/41,b/44)
 local tooth=4.6*noise(a/16,b/14)+1.55*noise(a/6,b/5)
 local bay=lens(a,b,0,-6,352,288,-.23)
 local passage=60-abs(a-92*sin(b/138)+28*sin(b/59)-44)
 local neck=48-abs(b-14-.29*a-48*sin(a/94))-.24*max(0,-a-275)
 local inlet=max(bay,passage,neck,
  lens(a,b,-400,205,144,96,-.54),lens(a,b,467,-119,203,146,-.18),
  lens(a,b,-460,-325,261,85,-.31),lens(a,b,349,380,177,113,-.61),
  lens(a,b,4,-495,204,145,-.29),lens(a,b,-130,489,235,163,-.18))
 local back=-inlet+warp+tooth
 local rim=max(
  lens(x,z,-265,-102,93,80,-.52),
  lens(x,z,247,-169,115,56,-.32),
  lens(x,z,350,105,130,65,.17),
  lens(x,z,-267,214,166,67,-.3),
  lens(x,z,-150,-304,109,66,.19),
  lens(x,z,86,283,129,51,-.15))
 local mainland=max(back,rim+tooth+warp*.29)
 local island=max(lens(x,z,-25,-18,97,41,-.31),lens(x,z,27,-42,69,27,-.38),
   lens(x,z,-72,13,50,26,-.15),lens(x,z,94,-56,23,16,-.45),
   lens(x,z,164,65,54,28,-.42),lens(x,z,194,26,30,13,-.59),
   lens(x,z,-142,110,42,23,-.4),lens(x,z,-173,135,13,10,-.12),
   lens(x,z,135,91,11,7,-.21),lens(x,z,-52,-169,45,15,-.36),
   lens(x,z,14,-177,18,10,-.12))
 local d=max(mainland,island+tooth*.8+noise(a/39,b/21)*4.2)
 -- Low detached shelves around the glacial channels.
 if d<2 and d> -39 then
  local ledge=noise(x/31,z/28)+.44*noise(x/12,z/9)
  local gravel=ledge*21-18-abs(d+12)*.73+tooth*.24
  d=max(d,gravel)
 end
 -- Close the feeder channels among mossy shelves before the original
 -- coastline. Keep the reviewed central islands and swimming lane intact.
 if site then
  local border=atlas.distance(x,z)-953+warp*.12+tooth+4*sin(b*.045)
  d=max(d,border)
 end
 if d<0 then return d,0,0 end
 local slab=noise((x-z*.4)/57,(z+x*.38)/25)
 local beds=noise(x/124,z/122)
 local vein=z+x*.42+sin(x/35)*2+slab*3
 local cut=abs((vein+2.4*noise(x/18,z/24))%22-11)
 local relief=clamp((d+1)/68)
 local ledge=1.7*curve(d/3)+4.5*curve((d-6+2*slab)/5)+4*curve((d-16+5*beds)/7)
 local high=mainland>=island and (34+30*beds+10*slab) or 21+7*beds+7*slab
 local h=ledge+high*(relief*(2-relief))*.9+min(21,max(0,d-39)*.18)+.61*tooth
 h=h-(2.8+1.8*relief)*curve((3-cut)/3)*curve(d/4)
 local soil=clamp((d-21+19*slab+9*beds+2*tooth)/20)
 if site then
  local r=atlas.distance(x,z)
  h=mix(h,4,curve((r-961+tooth)/36))
  soil=max(soil,curve((r-954)/41))
 end
 return d,max(1.2,h),soil
end
local stride,N=1081,1080
local function key(x,z) return 1+(x+N)//2+(z+N)//2*stride end
local Z,D,S={},{},{}
local function survey()
 local bound=site and 1080 or N
 for z=-bound,bound,2 do
  for x=-bound,bound,2 do
   local i=key(x,z)
   D[i],Z[i],S[i]=field(x,z)
  end
 end
 if site then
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
  -- The skirt is visual only. Do not change saved corners or lake cells.
  for z=690,bound,2 do for x=-696,bound,2 do
   local k=key(x,z)
   Z[k]=edge.slope(x,z,Z[k],D[k])
  end end
 end
 print("Survey",bound)
end
local function value(t,x,z) return t[key(x,z)] or 0 end
local rock={C.coal_deep,C.steel_dark,C.slate_dark,C.slate_mid,C.steel_mid,C.slate_light,C.stone_mid,C.stone_light,C.stone_sun}
local rose={C.coal_deep,C.ink_sepia,C.slate_dark,C.canyon_shade,C.slate_light,C.canyon_sun,C.canyon_hi,C.delta_sand,C.stone_sun}
local moss={C.jungle_deep,C.pine_deep,C.jungle_moss,C.pine_mid,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
local function paint(x,z,h,d,soil,px,j,lum,top)
 local q=x*.42+z+2.9*sin(x*.038)+noise(x/44,z/26)*8+h*.4
 local stain=noise(x/52,z/37)+.5*noise(x/17,z/12)
 local fold=noise(x/34,q/3.8)
 local fleck=noise(px*.28,j*.54)*.47+hash(px//2,j)*.18
 local fissure=abs((x*.36-z*.24+h*.23+.86*noise(x/26,z/10))%23-12)
 local fault=abs((q*.45+noise(x/28,z/28)*3)%29-14)
 local crag=(fissure<.56 and 1.78 or fissure<1.06 and -.62 or 0)+(fault<.65 and 1.27 or 0)
 local light=4.96+lum*2.6+fold*.91+fleck-crag+(top and .26 or -.59)
 if h<3.2 then light=light-1.64 elseif h<5.2 then light=light-.77 end
 local k=max(1,min(9,floor(light)))
 local palette=stain+fold*.31+fleck*.18>.17 and rose or rock
 local cover=soil+.26*noise(x*.16,z*.14)+.28*stain+fleck*.27
 if cover>.53 and h>4 and top then
  return moss[max(1,min(9,k-1+floor(noise(x/5,z/5)*1.6)))]
 end
 if h>6 and fleck+fold*.64>.80 and (soil>.14 or stain>.28) then
  return lum>.45 and C.grass_mid or C.jungle_moss
 end
 if fault<1.27 and fault>.64 and top and k>4 and fold>-.45 then return C.stone_light end
 return palette[k]
end
local white=app.pixelColor.rgba(255,255,255,255)
local function build(r)
 local spr=L.newSprite(W,H,{"Soundings","Granite","Pines","Lake mask","Normals"})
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
   if site and (not inside(x,z) or atlas.distance(x,z)>992+noise(x/33,z/27)*9) then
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
      local tide=noise(px/22,j/2.3)+.47*noise(x/61,z/57)
      local dep=-d+3*tide
      local col=dep>45 and (tide<.45 and C.tunic_navy or C.water_deep) or dep>25 and C.water_deep or dep>10 and C.water_mid or dep>4 and C.water_sun or C.water_bright
      if dep<1.8 and tide>.36 then col=C.crystal_hi end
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
      if edge then c=edge.color(x,z,h-(j-top),d,lum,j==top,c) end
      g:drawPixel(px,j,c)
      norm:drawPixel(px,j,n)
      depth[idx(px,j)]=sy
     end
    end
    front=top
   end
  end
  -- The reflected ray travels from the water surface back towards its bank.
  for sy=site and -1010 or -866,site and 1010 or 770,2 do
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
 local plant=dofile(dir.."/pines.lua")
 plant({C=C,L=L,edge=edge,px=A,py=B,W=W,H=H,rot=r,wood=wood,g=g,bed=bed,echo=echo,wet=wet,norm=norm,idx=idx,depth=depth,
   noise=noise,hash=hash,turn=turn,picks=picks,point=function(x,z)
    if site and (not inside(x,z) or atlas.distance(x,z)>990) then return nil end
    local k=key(x,z);return Z[k],D[k],S[k]
   end})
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
 for _,pair in ipairs({{"Lake mask","mask"},{"Soundings","bed"},{"Normals","normal"}}) do
  L.exportLayerPNG(spr,pair[1],stem.."_"..pair[2]..".png")
 end
 L.exportLayersPNG(spr,{"Granite","Pines"},stem.."_ground.png")
 local ref=L.newSprite(W,H,{"Reflected land and pines"})
 ref.cels[1].image:drawImage(echo,Point(0,0))
 L.saveAndExport(ref,stem.."_mirror.aseprite",stem.."_mirror.png")
 ref:close();spr:close()
 print("Lake",r)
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
 local ox,oy=world(52,111)
 ox,oy=ox-96,oy-64
 local function swim(ink,f,n)
  local function dot(x,y,c)
   x,y=round(x),round(y)
   if wet(x,y) and x>=ox and y>=oy and x<ox+192 and y<oy+128 then ink:drawPixel(x-ox,y-oy,c) end
  end
  local function band(x,y,size,c)
   for j=0,size-1 do dot(x+j,y,c) end
  end
  local function arc(x,y,phase,rad,seed,power)
   if phase<0 or phase>=1 then return end
   local R=3+rad*(1-(1-phase)^1.53)
   local pieces=round(18+R*2)
   for k=1,pieces do
    local a=tau*k/pieces
    local b=sin(a*3+seed)+sin(a*7+seed*4)*.54+cos(a*13+phase*4)*.37
    if b>phase*1.83-1.1 then
     local u=x+(R+.88*b)*cos(a)+phase*3
     local v=y+(R+.88*b)*sin(a)*.5
     local value=(.9-phase)*power+.19*b
     local color=value>.89 and C.water_foam or value>.61 and C.crystal_hi or value>.34 and C.water_bright or C.water_sun
     if value>.39 then band(u-1,v+1,3,C.water_deep) end
     if value>.10 then band(u-1,v,3,color) end
    end
   end
  end
  local U,V=turn(15,-46,r)
  local function position(k)
   local p=clamp(k/62)
   local t=p*.72+curve(p)*.28
   return world(44+15*t,134-46*t)
  end
  local x,y=position(f)
  local a,b=position(0)
  local q,s=position(62)
  arc(a,b,f/42,29,1,.97)
  arc(a,b,(f-6)/48,34,2,.68)
  for i=1,3 do
   local t=(f-60-i*4)%96
   arc(q,s,t/46,47-i*2,i+3,1.05)
  end
  -- The bow wave peels off in two arms. A modest blue shadow follows
  -- under the belly, before the broken reflection of the dark head.
  for i=1,32 do
   local k=f-i
   if k>=4 and k<=64 then
    local u,v=position(k)
    for side=-1,1,2 do
     local t=i/32
     local xx=u+side*V/48*(4+t*11)
     local yy=v-side*U/96*(4+t*11)
     if sin(i*.72-f*.32+side)>.48+t*.33 or i<7 then
      band(xx-1,yy,3,t<.26 and C.crystal_hi or C.water_bright)
      band(xx-1,yy+1,3,C.water_deep)
     end
    end
   end
  end
  if f<70 then
   local side=U>0 and 1 or -1
   local yaw=abs(U)/48
   local pitch=curve((f-50)/10)
   local tail=curve((f-56)/8)
   local sink=curve((f-61)/9)
   local head=curve((f-1)/7)
   local rise=curve(f/6)
   local neck=round(2.7+3.3*yaw)
   local back=round(4+4*yaw)
   local bob=round(.62*sin(.385*f))
   local function feather(i,j,c)
    local u,v=x+i*side,y+j
    if v>y+1 then return end
    if v<y and j< -1 then
     local mx=u+floor(.85*sin(2.1*j+.39*f))
     if j%3~=0 then dot(mx,y-j+1,C.tunic_navy) end
    end
    dot(u,v,c)
   end
   local lifting=round((1-rise)*7+sink*10)
   for i=-back,back do
    local k=i/back
    local top=round(-3.8+3.2*k*k+lifting+tail*6*k)
    for j=top,1 do
     local c=j==1 and C.steel_dark or j==0 and C.steel_light or C.night_deep
     if j<0 and i<back-2 and (i+21)%3==0 and j%2==0 then c=C.paper_edge end
     feather(i,j,c)
    end
   end
   local elevation=round(-6.7*head+pitch*10+lifting+bob)
   if f<61 then
    local stretch=round(3*pitch)
    for j=elevation,0 do
     for i=neck-2,neck+1 do
      local c=(j==elevation+3 or j==elevation+4 and i%2==0) and C.paper_ivory or C.jungle_deep
      feather(i+round(stretch*j/min(-1,elevation)),j,c)
     end
    end
    for j=-2,2 do
     for i=-3,3 do
      if abs(i)+abs(j)<5 then feather(neck+i+stretch,elevation+j,j== -2 and C.jungle_shade or C.night_deep) end
     end
    end
    for i=2,6 do feather(neck+i+stretch,elevation+round(i*pitch*.52),C.ink_deep) end
    feather(neck+1+stretch,elevation-1,C.terra_mid)
   end
   if f>1 and f<67 then
    band(x-back-1,y+1,back+2,C.water_bright)
    band(x+1,y+1,back+1,C.crystal_hi)
   end
  end
  for i=1,11 do
   local t=(f-59-i%5)/13
   if t>=0 and t<=1 then
    local dx=hash(i,6)*(4+t*11)
    local dy=round((1-t)*t*(19+11*hash(i,13)))
    band(q+dx,s-dy,2,C.water_foam)
   end
  end
 end
 cycle(stem,"Dive",192,128,96,12,swim)
 local tx,ty=A-336,B-216
 local points={}
 for i=1,700 do
  local x=round(A+324*hash(37,i))
  local y=round(B-23+186*hash(52,i))
  if wet(x,y) then
   local near=not wet(x,y-3) or not wet(x+5,y) or not wet(x,y+4)
   points[#points+1]={x,y,i,near}
  end
 end
 local function light(img,f,n)
  local t=f/n
  local function pixel(x,y,c)
   if x>=tx and y>=ty and x<tx+672 and y<ty+388 and wet(x,y) then img:drawPixel(x-tx,y-ty,c) end
  end
  for _,v in ipairs(points) do
   local x,y,i,shoal=table.unpack(v)
   local s=(t+.5*hash(i,414))%1
   local p=sin(s*math.pi)
   local facet=sin((x+2*y)*.061-t*tau+3*noise(x/47,y/26))
   local peak=shoal and .47 or .78
   if facet>peak and p>.42 then
    local len=round((p-.39)*(3.7+2.6*hash(i,24)))+1
    local col=facet>.96 and p>.86 and C.water_foam or p>.74 and C.crystal_hi or C.water_bright
    local u=x+floor(s*10)-5
    local j=y+round(s*3)
    for k=-len,len do pixel(u+k,j,col) end
    if len>3 then
     for k=-2,2 do pixel(u+k-4,j+2,C.water_bright) end
    end
    if facet>.99 and p>.95 and hash(8,i)>.5 then
     for k=-1,1 do pixel(u,j+k,C.paper_ivory) end
    end
   end
  end
 end
 cycle(stem,"Glints",672,388,48,8,light)
 if site then
  local pin=assert(io.open(stem.."_pin.json","w"))
  pin:write(json.encode({x=ox-A,y=oy-B}));pin:close()
 end
 print("Motion",r,ox,oy,#points)
end

local function wisp(img,f,n)
 local t=f/n
 for i=0,10 do
  local u=(t+hash(4,i)+i*.13)%1
  local center=round(95+hash(i,15)*46+36*(u-.5))
  local v=round(19+hash(i,1)*8-7*u)
  local extent=sin(u*math.pi)^.64
  local w,h=floor((35+12*hash(i,8))*extent),floor((6+3*hash(32,i))*extent)
  if w>0 and h>0 then
   for j=-h,h do for k=-w,w do
    local off=1-(j/h)^2-(k/w)^2+noise(k/9+i,j/4)*.32+hash(k//3,j)*.15
    if off>.23 or off>.03 and ((k//3+j)%2==0) then
     local x,y=center+k,v+j
     if x>=0 and x<192 and y>=0 and y<36 then
      img:drawPixel(x,y,j<0 and C.crystal_hi or C.glass_tint)
     end
    end
   end end
  end
 end
end

survey()
for r=0,3 do
 build(r)
 if not site then visit(r) end
end
if not site then cycle(out.."/dawn","Mist",192,36,96,12,wisp) end
