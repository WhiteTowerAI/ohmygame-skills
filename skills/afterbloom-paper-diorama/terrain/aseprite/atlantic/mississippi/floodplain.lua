local dir=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(dir.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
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

local terrain
local west=app.params.layout=="8"
local cx,cz=west and 157 or 174,west and 286 or 302
if site then
 local f=assert(io.open(root.."/godot/assets/data/atlantic_layout.json"))
 terrain=json.decode(f:read("*a")).terrain
 f:close()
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
local river=dofile(dir.."/river.lua")
local function field(x,z)
 local q=noise(x/35,z/29)+.38*noise(x/13,z/11)+.16*noise(x/4,z/5)
 local n=noise(x/135,z/115)
 local mid,width,slope=river(x)
 local side=z-mid
 local shore=(abs(side)-width)/sqrt(1+slope*slope)+6.7*q+8*n
 local ins=(mid+15)*side<0 and 1 or 0
 local bend=ins*curve(abs(mid+15)/136)
 local sweep=.66+.15*sin(.036*x+.7)+.12*cos(.016*x-.7)+.22*n
 if x>30 and x<335 then sweep=sweep+.19*exp(-((x-162)/61)^2) end
 local u,v=x-178,z+128
 local radius=sqrt((u*.87+.14*v)^2+(v-.00065*u*u)^2)
 local ox=abs(radius-98)-(20+11*curve((105-v)/155)+4*sin(.034*x))+.04*v+5*q
 ox=max(ox,v-38-.12*u+noise(x/30,z/30)*10)
 local slough=abs(z-147-.44*(x+206)-46*sin(x*.018))-(13+19*n)+10*q
 slough=max(slough,abs(x+220)-138)
 -- A pair of curved lobes. Taper each downriver and leave a deep slot
 -- between the spit and the dry bank, even in the narrowest projection.
 local bar=-250
 if shore<0 and x>-254 and x<241 then
  local a=(x+231)/133
  local b=(x-98)/126
  if a>-.2 and a<1.2 then
   local spine=mid+width*(.19+.065*sin(5*a))-.4*q
   local w=15.4*(max(0,sin(a*math.pi))^.61)*(1.32-.95*a)
   local normal=(z-spine)/sqrt(1+slope*slope*.77)
   bar=w-abs(normal)+1.55*q+1.9*sin(12*a+.38)+.58*noise(x/6,z/7)
   bar=min(bar,a*141,(1-a)*111)-max(0,-a,a-1)*70
  elseif b>-.2 and b<1.2 then
   local spine=mid-width*(.24+.112*sin(b*5.2))+.7*q
   local w=12.7*(max(0,sin(b*math.pi))^.69)*(1.39-.84*b)
   bar=w-abs((z-spine)/sqrt(1+.66*slope*slope))+1.38*q+1.52*sin(b*11+1.9)
   bar=min(bar,b*128,(1-b)*105)-max(0,-b,b-1)*70
  end
  bar=min(bar,-shore-18)
 end
 if shore<0 and bar>0 then return bar,.45+bar*.17,1.72 end
 if shore<0 then shore=max(shore,bar*1.75) end
 local d=min(shore,ox,slough)
 -- Blend outside the approved canvas. The coast opens onto the Gulf.
 if site then
  local extent=atlas.distance(x,z)
  if extent>902 then
   local tx,tz=floor((x+z)/32+.5)+cx,floor((z-x)/32+.5)+cz
   local sea=terrain[1+tx+384*tz]=="W"
   local blend=curve((extent-904+13*q+9*n)/81)
   if sea then
    d=min(d,941-extent+12*n+11*q)
   else
    d=mix(d,max(d,24),blend)
   end
  end
 end
 local silt=bend*max(0,1-abs(d)/59)+.16*n+.1*q
 if d<0 then return d,0,shore==d and 1 or 0 end
 local riverbank=curve(d/9)*(5.4-4.15*bend)+3.3*curve(d/25)
 local levee=curve((d-12)/42)*curve((150-d)/95)*(6.3+2.5*n)
 local raised=shore==d and riverbank+levee or curve(d/27)*5.2
 local ht=raised+curve(d/55)*(4.2*n+2*q+2)
 local marsh=min(ox,slough)<41+16*n+11*q and 1 or 0
 if marsh==1 and shore>21 then return d,max(.6,ht*.70),-1 end
 if shore==d and d<4+51*bend*sweep+5*q+7*n then return d,max(.55,ht),1+silt end
 return d,max(.8,ht),0
end
local stride,N=1081,1080
local function key(x,z) return 1+(x+N)//2+(z+N)//2*stride end
local Z,D,S={},{},{}
local function survey()
 for z=-N,N,2 do
  for x=-N,N,2 do
   local i=key(x,z)
   D[i],Z[i],S[i]=field(x,z)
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
-- The highest ground beside the abandoned channel has the oldest boundaries.
-- All distances and furrows remain in the survey plane as the camera turns.
local function fieldwork(x,z)
 if z<99 or x>110 or x< -697 or z>746 then return 0,0,0 end
 local u=x+.26*z+12*sin(z*.016)+9*sin(.013*x-.005*z)
 local v=z-.22*x+32*sin(x*.0091-.5)+7*sin(z*.021+x*.016)
 local drift=noise(x/38,z/31)*3+noise(x/12,z/13)*1.45
 local a=v-249-18*sin((u+32)*.014)+.00029*(u+204)^2
 local b=v-391-.11*u-17*cos(u*.018)
 local c=v-555-13*sin(u*.015+1)+.00023*(u+114)^2
 local top=u-101+.00155*(v-310)^2
 local bottom=-u-453+sin(v*.019)*32+.00058*(v-447)^2
 local t,edge,grain
 if b<0 then
  local split=u+177+.37*(v-291)+13*cos(.022*v)
  local far=u+308+.11*(v-290)+8*sin(v*.012)
  if far<0 then
   t=2;grain=far*1.01
  elseif split<0 then
   t=1;grain=(a*.58+b*.42)*.84
  else
   t=3;grain=u-.27*v+9*cos(.019*v)
  end
  edge=min(a,-b,abs(split)-2,abs(far))
 elseif c<0 then
  local split=u+55-.32*(v-471)-13*sin(.011*v)
  local west=u+266-.09*(v-401)+7*cos(.027*v)
  if west<0 then
   t=3;grain=(b+c)*.46
  elseif split<0 then
   t=4;grain=west*.83+v*.11
  else
   t=1;grain=split*.74
  end
  edge=min(b,c*-1,abs(split),abs(west)-3)
 else
  local split=u+132+.12*(v-582)+sin(v/96)*17
  t=split<0 and 1 or 2
  grain=(split<0 and c*.9 or u-.24*v)
  edge=min(c,abs(split),669-v-13*sin(u*.023))
 end
 edge=min(edge,-top,-bottom)+drift
 if edge<0 then return 0,edge,0 end
 local row=grain*.79+sin(x*.07+z*.05)*.21
 return t,edge,row
end
local grass={C.pine_deep,C.pine_shade,C.pine_mid,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip,C.emit_core}
local sand={C.soil_dark,C.soil_warm,C.slate_mid,C.ochre_mid,C.delta_shade,C.ochre_light,C.delta_sand,C.plaster_mid,C.stone_crown}
local rim={C.soil_dark,C.soil_mid,C.soil_warm,C.soil_hi,C.slate_light,C.delta_shade,C.delta_sand,C.ochre_light,C.ochre_mid}
local reed={C.jungle_deep,C.pine_deep,C.pine_shade,C.jungle_moss,C.jungle_mid,C.pine_sun,C.grass_shade,C.grass_mid,C.grass_sun}
local function paint(x,z,h,d,soil,px,j,lum,top)
 local patch=noise(x/57,z/39)
 local blade=noise(x/8,z/6)*.61+noise(x/3,z/3)*.39
 local tuft=.34*hash(px//2,j)+.19*hash(px,j)
 local l=5.96+patch*.83+blade*.93+tuft+1.8*(lum-.55)
 local pal=grass
 if soil>.5 then
  local lip=sin(d*.20+noise(x/49,z/35)*2.6+blade*.53)
  pal=soil>1.16 and sand or rim
  l=4.66+2.1*curve(d/13)+blade*.51+patch*.62+tuft*.77+lip*.31
  if soil>1.16 then
   local stripe=sin(.52*d+2.36*patch+z*.057+sin(x*.111))
   local ledge=curve((d+blade-1.5)/6)
   l=4.16+2.61*ledge+.42*patch+.4*tuft+.42*blade+.39*stripe
   if stripe<-.78 and patch<.23 then l=l-.6 end
   if d<1.9 and blade+patch*.35>.24 then l=7.76 end
   if d>9 and soil<1.67 and blade+patch*.67>.76 then pal=grass;l=5.15+blade end
  end
  if soil<1.16 then l=l-2.9 end
  if lip<-.78 and blade<-.23 then l=l-1.04 end
 elseif soil<0 then
  pal=reed
  l=l-.73+blade*1.35+sin(.31*x+.56*z+blade)*.65
  if d<3 then l=l-1.7 end
 elseif d<18 then
  l=l-1.7+blade
 elseif d>44 and z>100 and x<111 then
  local crop,edge,line=fieldwork(x,z)
  if crop>0 then
   local furrow=sin(line+.25*blade)
   local straw=noise(x/24,z/23)*.48+blade*.54+tuft*.64
   local worn=curve((edge-5)/14)*curve((d-44)/20)*(.84+.18*noise(x/37,z/23))
   if edge<4+blade or d<48+3*blade then
    l=4.68+1.23*blade+patch*.82+tuft
   elseif crop==1 then
    pal=sand
    l=5.66+straw+patch*.43+.74*furrow*worn
    if edge<10 then l=l-.73 end
    if furrow>.53 and blade>.24 then l=l+.7 end
   elseif crop==2 then
    l=5.19+straw+.69*furrow*worn
   elseif crop==3 then
    l=6.54+straw+.53*furrow*worn+.47*patch
   else
    pal=reed
    l=6.33+straw+.79*furrow*worn
   end
  end
 end
 if not top then l=l-.55 end
 if d<4 and soil<1.05 and not top then pal=rim;l=2.6+blade+tuft end
 if l%1>.44 and l%1<.62 then l=l+((px+j)%2==0 and .27 or -.25) end
 return pal[max(1,min(9,floor(l+.5)))]
end
local white=app.pixelColor.rgba(255,255,255,255)
local function build(r)
 local spr=L.newSprite(W,H,{"Soundings","Alluvium","Cypresses and reeds","Water mask","Normals"})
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
      local dep=(-d+3*tide)*(S[k]==1 and 1.03 or .84)
      local col=dep>45 and (tide<.45 and C.tunic_navy or C.water_deep) or dep>25 and C.water_deep or dep>10 and C.water_mid or dep>4 and C.water_sun or C.water_bright
      if S[k]==0 and dep>9 then col=tide>.35 and C.jungle_moss or C.jungle_mid end
      if dep<5 and S[k]==1 and tide>-.4 then col=dep<1.15 and C.delta_shade or C.glass_tint end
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
 local plant=dofile(dir.."/grove.lua")
 plant({C=C,L=L,px=A,py=B,W=W,H=H,rot=r,wood=wood,g=g,bed=bed,echo=echo,wet=wet,norm=norm,idx=idx,depth=depth,
   fieldwork=fieldwork,noise=noise,hash=hash,turn=turn,picks=picks,point=function(x,z)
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
 for _,pair in ipairs({{"Water mask","mask"},{"Soundings","bed"},{"Normals","normal"}}) do
  L.exportLayerPNG(spr,pair[1],stem.."_"..pair[2]..".png")
 end
 L.exportLayersPNG(spr,{"Alluvium","Cypresses and reeds"},stem.."_ground.png")
 local ref=L.newSprite(W,H,{"Reflected willows"})
 ref.cels[1].image:drawImage(echo,Point(0,0))
 L.saveAndExport(ref,stem.."_mirror.aseprite",stem.."_mirror.png")
 ref:close();spr:close()
 print("Meander",r)
end
survey()
for r in string.gmatch(app.params.rots or "0123","%d") do build(tonumber(r)) end
