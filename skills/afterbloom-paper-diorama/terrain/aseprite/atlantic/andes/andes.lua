local dir=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(dir.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local cluster=dofile(dir.."/clusters.lua")
local out=assert(app.params.out)
local floor,ceil,abs,min,max,sqrt,sin,cos,exp=math.floor,math.ceil,math.abs,math.min,math.max,math.sqrt,math.sin,math.cos,math.exp
local tau=math.pi*2
local site=app.params.site=="1"
local atlas=dofile(dir.."/../wonders/site.lua")
atlas.radius,atlas.extent=49,56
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
-- Slanted planes break at a line of short aretes and saddles.
local function horn(a,b,x,y,rx,ry,skew,h)
 local dx,dy=a-x,b-y
 if abs(dx)>rx*1.7 or abs(dy)>ry*1.7 then return 0 end
 local p,q=(dx+dy*skew)/rx,(dy-dx*skew)/ry
 local m=max(.94*abs(p)+.18*q,abs(q)-p*.14,abs(.63*p-.78*q),abs(.59*p+.73*q))
 return max(0,1-m)*h
end
local function oval(x,z,a,b,rx,ry,tilt)
 local dx,dz=x-a,z-b
 return (1-sqrt((dx/rx)^2+((dz-tilt*dx)/ry)^2))*min(rx,ry)
end
local function field(x,z)
 local u,v=R.axes(x,z)
 local mid,w=R.channel(u)
 local h0=R.fall(u)
 local side=v-mid
 local q=noise(x/27,z/28)*5.2+noise(z/12,x/11)*2.9+noise(x/4,z/5)*1.17
 local drift=noise(x/92,z/74)*21+noise(x/43,z/29)*8
 local hi=1-curve((u+276)/567)
 local b=abs(side)-w+q+drift*.28
 local edge=b
 if b<5 then
  local island=max(oval(u,side,184,-7,72,29,.12),oval(u,side,237,1,42,12,.13),
    oval(u,side,111,24,23,8,-.15),oval(u,side,361,26,93,28,.21),
    oval(u,side,-41,-15,13,8,.07),oval(u,side,-98,17,9,7,.36),
    oval(u,side,49,13,11,9,-.19),oval(u,side,318,-22,24,12,-.13))
  edge=max(b,island+q*.62)
  if edge<0 then return edge,h0,0 end
  if island>b then return edge,h0+max(.75,edge*.62+2.3*sin(edge*.32)+q*.37),.96 end
 end
 local localGrade=curve(b/153)
 local fold=abs(noise((u+.36*v)/55,(v-u*.26)/114))*31
 local a=u+drift*.48+q*.47+8*sin(v*.031)
 local c=v+drift*.35-q*.43
 local ribs=max(horn(a,c,-156,-329,189,128,.44,119),
  horn(a,c,-65,-158,118,79,-.18,48),horn(a,c,-279,-241,138,166,-.44,162),
  horn(a,c,68,-240,139,143,.31,78),horn(a,c,-376,58,195,106,.56,137),
  horn(a,c,-195,130,135,161,-.21,61),horn(a,c,22,249,181,107,.61,63),
  horn(a,c,245,159,118,122,-.42,65),horn(a,c,237,-236,153,110,.39,79))
 local back=curve((b-80)/337)*(16+41*hi+abs(noise(a/171,c/157))*43)
 local notch=abs(noise((a+.32*c)/34,c/106))*.84+abs(noise(a/12,c/57))*.39
 local peak=max(ribs,back)
 local ledge=3*curve(edge/7)+5*curve((edge-13)/8)+3*curve((edge-29)/14)
 local body=(23+25*hi)*curve(edge/144)+peak
 local wrinkles=drift*.31+fold*.48+q*.68+5*sin(.029*a-.01*c)-notch*(6+peak*.15)
 local h=ledge+localGrade*(body+wrinkles)+.061*min(145,edge)
 -- The two side valleys cut a saddle on the inside of the bend.
 -- Keep the rim well behind the step pools in both reverse views.
 local function saddle(cross,along,bank,span)
  local reach=bank-along
  local weight=curve((span-abs(cross))/48)*curve((reach-32)/44)
  if weight<.001 then return end
  local cap=.486*reach+R.fall(cross)-h0-10+3*notch+q*.72
  local over=max(0,h-cap)
  h=h-over*weight*curve((over+23)/24)
 end
 if z<0 and abs(x)<143 then
  saddle(x,z,.69*x+.000051*x*x*x,143)
 end
 if x<0 and abs(z)<150 then
  saddle(z,x,1.32*z-.000068*z*z*z,150)
 end
 local forest=clamp(.89-hi*.76+noise(a/65,c/79)*.34-curve((h-63)/87)*.57+.08)
 return edge,h0+max(1.2,h),forest
end
local function margin(x,z,d,h,forest)
 local dist=max(abs(x),abs(z),sqrt(x*x+z*z)-211)
 if not site or dist<761 then return d,h,forest end
 local i,j=230+floor((x+z)/32+.5),333+floor((z-x)/32+.5)
 local sea=terrain[1+i+384*j]=="W"
 local n=noise(x/39,z/36)*12+noise(x/14,z/12)*4
 local fade=curve((dist-765+n)/133)
 if sea then
  d=min(d,840-dist+n)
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
local shale={C.coal_mid,C.steel_dark,C.window_glass,C.slate_dark,C.slate_light,C.stone_shade,C.stone_mid,C.stone_light,C.stone_sun}
local gold={C.steel_dark,C.slate_dark,C.slate_mid,C.canyon_shade,C.soil_hi,C.canyon_sun,C.ochre_light,C.delta_sand,C.paper_edge}
local moss={C.jungle_deep,C.pine_deep,C.pine_shade,C.pine_mid,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
local ice={C.steel_dark,C.tunic_navy,C.window_glass,C.steel_mid,C.glass_tint,C.steel_light,C.stone_crown,C.water_foam,C.paper_ivory}
local function paint(x,z,h,d,f,px,j,lum,top,slope)
 local u,v=R.axes(x,z)
 local grain=noise(x/7,z/6)*.71+noise(x/3,z/3)*.5
 local fault=noise((u-.36*h)/10,(v+.23*h)/24)
 local wall=sin((h+.44*u-.22*v)*.43+grain*.63+fault)
 local seam=noise((u+.23*h)/27,v/52)
 local grit=hash(px//2,j)*.33+hash(px,j)*.11
 local light=4.02+max(lum,-.48)*2.84+grain*.86+seam*.73+wall*.39+grit+fault*.63
 local pal=shale
 if h>161+12*seam+12*fault+6*grain+min(23,slope*8) then
  pal=ice;light=light+1.43
 elseif d<3.5 and h<41 then
  light=6.16+grain+fault+.43*lum
 elseif h<121+21*seam+9*grain and (top or slope<.49) and slope<1.07+.32*fault+.28*seam and d>3 then
  pal=moss;light=light+.7-.87*f+.84*grain
  if h>69 and seam>.44 and grain>.04 then pal=gold end
 elseif seam<-.45 or (h<50 and wall>.56) then
  pal=gold
 end
 if wall<-.86 and slope>.62 then light=light-.95 end
 if not top then light=light-.35 end
 if light%1>.38 and light%1<.62 then light=light+((px+j)%2==1 and .3 or -.27) end
 return pal[max(1,min(9,floor(light+.5)))]
end
local white=app.pixelColor.rgba(255,255,255,255)
local function build(r)
 local spr=L.newSprite(W,H,{"Soundings","Stone ribs","Cloud forest","Water mask","Normals"})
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
  for sy=site and 1040 or 1078,site and -1040 or -990,-2 do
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
      local tide=noise(px/21,j/2.8)+.48*noise(x/55,z/55)
      local u,v=R.axes(x,z)
      local dep=-d+2.9*tide
      local current=R.rapid(u)
      local col=dep>36 and (tide<0 and C.tunic_navy or C.water_deep) or dep>19 and C.water_deep or dep>9 and C.water_mid or dep>3 and C.water_sun or C.water_bright
      if current>.44 and dep>5 and tide>-.46 then col=C.water_sun end
      if tide>.49 and (dep<1.8 or current>.83) then col=C.crystal_hi end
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
      local c=paint(x,z,h-(j-top),d,S[k],px,j,lum,j==top,sqrt(dx*dx+dy*dy))
      g:drawPixel(px,j,c)
      norm:drawPixel(px,j,n)
      depth[idx(px,j)]=sy
     end
    end
    front=top
   end
  end
  -- The reflected ray travels from the water surface back towards its bank.
  for sy=site and -930 or -866,site and 930 or 770,2 do
   local x,z=ax*sx+bx*sy,az*sx+bz*sy
   local h=value(Z,x,z)
   if h>0 then
    local level=R.fall(R.axes(x,z))
    local j0=B+sy//2
    local source=floor(j0-h+.5)
    if source>=0 and source<H then
     local col=g:getPixel(px,source)
     if col~=0 then
      local last=min(H-1,floor(j0+h-2*level))
      for j=max(0,floor(j0-level)),last do
       if wet:getPixel(px,j)~=0 then echo:drawPixel(px,j,col) end
      end
     end
    end
   end
  end
 end
 local plant=dofile(dir.."/grove.lua")
 plant({C=C,L=L,px=A,py=B,W=W,H=H,rot=r,wood=wood,g=g,bed=bed,echo=echo,wet=wet,norm=norm,idx=idx,depth=depth,
   R=R,noise=noise,hash=hash,turn=turn,picks=picks,inside=inside,point=function(x,z)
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
 L.exportLayersPNG(spr,{"Stone ribs","Cloud forest"},stem.."_ground.png")
 local ref=L.newSprite(W,H,{"Reflected slopes"})
 ref.cels[1].image:drawImage(echo,Point(0,0))
 L.saveAndExport(ref,stem.."_mirror.aseprite",stem.."_mirror.png")
 ref:close();spr:close()
 print("Andes",r)
end
survey()
for r in string.gmatch(app.params.rots or "0123","%d") do build(tonumber(r)) end
