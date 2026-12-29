-- Pima study. North is -b. Orthographic sections sample a single eroded
-- surface, so the headlands, inner gorge and tributaries turn together.
local src=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(src.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local out=assert(app.params.out,"Pass --script-param out=... for the build directory")
app.fs.makeAllDirectories(out)
local wide=app.params.site=="1"
local atlas=dofile(src.."/../wonders/site.lua")
local centerX,centerZ=wide and 56 or 39,wide and 318 or 295
local reach=wide and atlas.radius or 14
local rim=wide and 992 or 300
local endpoint=wide and 1015 or 254
local f=assert(io.open(root.."/godot/assets/data/atlantic_layout.json"))
local terrain=json.decode(f:read("*a"))
f:close()
local function corner(x,z)
 return terrain.corner_heights[(z+centerZ)*385+x+centerX+1]
end
local function old(a,b)
 local x,z=(a+b)/32+.5,(b-a)/32+.5
 local i,j=math.floor(x),math.floor(z)
 x,z=x-i,z-j
 return 8*((corner(i,j)*(1-x)+corner(i+1,j)*x)*(1-z)
    +(corner(i,j+1)*(1-x)+corner(i+1,j+1)*x)*z-1)
end
local abs,min,max,sqrt,floor,sin,cos=math.abs,math.min,math.max,math.sqrt,math.floor,math.sin,math.cos
local function unit(a) return min(1,max(0,a)) end
local function sig(a) a=unit(a);return a*a*(3-2*a) end
local lut={}
for i=0,65535 do
 local k=(i*152839+7312919)&0xffffffff
 k=((k~(k>>13))*2246822519)&0xffffffff
 lut[i]=((k~(k>>16))&65535)/32767.5-1
end
local function hash(x,y) return lut[(x*13+y*457)&65535] end
local function noise(x,y)
 local i,j=floor(x),floor(y)
 local a,b=x-i,y-j
 a,b=a*a*(3-2*a),b*b*(3-2*b)
 local k=i*13+j*457
 return (lut[k&65535]*(1-a)+lut[(k+13)&65535]*a)*(1-b)
  +(lut[(k+457)&65535]*(1-a)+lut[(k+470)&65535]*a)*b
end
local function rotate(x,y,r)
 if r==0 then return x,y elseif r==1 then return -y,x elseif r==2 then return -x,-y end
 return y,-x
end
local W,H=wide and atlas.W or 704,wide and atlas.H or 512
local mid,sea=wide and atlas.A or 352,wide and atlas.B or 316
local function stream(t)
 return 83*sin(t*.012-.37)+24*sin(t*.021+1.8)+26*sin(t*.006)
end
local function flood(t,n)
 local slope=.996*cos(.012*t-.37)+.504*cos(.021*t+1.8)+.156*cos(.006*t)
 local v=(n-stream(t))/sqrt(1+.73*slope*slope)
 return abs(v)-25-4.8*sin(t*.037)-3.9*sin(t*.069+.2)-noise(t/18,n/11)*3,v
end
local function mesa(a,b,x,y,rx,ry,tilt)
 local i,j=a-x,b-y
 if abs(i)>rx*1.8 or abs(j)>ry*1.8 then return -100 end
 local u,v=abs((i+tilt*j)/rx),abs((j-tilt*i)/ry)
 return 1-max(u*.93+v*.17,v*.92+u*.17,u*.64+v*.73)
end
local function ravine(t,x,s,len,crest)
 local y=abs(s)
 return max(0,1-abs(t-x-.30*s-18*sin(y*.029+x))/len)*unit(y/110)*crest
end
-- Discontinuities in slope form weak shale aprons between resistant cliffs.
local function shelves(d)
 if d<0 then return 0 end
 if d<9 then return 1+d*.16 end
 if d<27 then return 3+sig((d-9)/18)*9 end
 if d<48 then return 12+(d-27)*.14 end
 if d<57 then return 15+(d-48)*1.65 end
 if d<97 then return 30+(d-57)*.21 end
 if d<105 then return 39+(d-97)*2.25 end
 if d<143 then return 57+(d-105)*.34 end
 if d<150 then return 70+(d-143)*2.36 end
 if d<182 then return 87+(d-150)*.22 end
 if d<190 then return 94+(d-182)*2.70 end
 if d<214 then return 116+(d-190)*.29 end
 if d<221 then return 123+(d-214)*1.9 end
 return 137+min(4,(d-221)*.05)
end
local extent=wide and 1220 or 650
local stride=extent+1
local function index(a,b) return (a+extent)//2+((b+extent)//2)*stride+1 end
local Z,D={},{}
local function height(a,b)
 local t,n=.89442719*a+.4472136*b,.89442719*b-.4472136*a
 local radius=wide and atlas.distance(a,b) or sqrt(a*a+b*b)
 if radius>=rim+25 then return wide and 0 or old(a,b),400 end
 local river,side=flood(t,n)
 -- Close the ends in two narrow clefts. Keep the approved central meander.
 river=max(river,abs(t)-endpoint+noise(a/22,b/18)*5)
 if wide then river=max(river,radius-955+noise(a/22,b/18)*4) end
 if river<0 then return 0,river end
 local warp=noise(a/49,b/43)*16+noise(a/17,b/20)*5.3+noise(a/5,b/6)*1.54
 local k=unit(river/72)
 local x,y=a+warp*.42,b+noise(b/36,a/58)*11
 local d=river+(noise(a/142,b/122)*61+warp+17*sin(t*.037+side*.006))*k
 -- Amphitheatres cut behind broken promontories. Do not cut a second river.
 if side<0 then
  d=d-ravine(t,-163,side,86,128)-ravine(t,121,side,70,92)-ravine(t,340,side,80,146)
 else
  d=d-ravine(t,-292,side,93,142)-ravine(t,10,side,98,165)-ravine(t,271,side,74,147)
 end
 d=max(d,river*.32+warp*.35*k)
 -- Broken, flat-topped islands resist the cut inside each amphitheatre.
 local tooth=4*noise(a/12,b/14)+2.2*noise(a/5,b/7)
 local i,j=a+tooth*.7,b+warp*.21
 local main=mesa(i,j,-115,-20,82,76,.31)
 local seat=mesa(i,j,197,-35,89,90,-.48)
 local cap=mesa(i,j,38,173,73,67,.28)
 local pier=mesa(i,j,-285,-14,53,75,-.58)
 local shoulder=mesa(i,j,-71,-43,38,39,.03)
 local spur=mesa(i,j,242,8,41,51,-.1)
 local island=max(225+230*(main-1),249+247*(seat-1),184+179*(cap-1),
  167+151*(pier-1),163+161*(shoulder-1),178+167*(spur-1))
 d=min(d,river*.89+8*k)
 d=d-k*max(0,1-abs(main-.04)*2.9)*42
 d=d-k*max(0,1-abs(seat-.09)*3.1)*56
 d=max(d,min(island+tooth,river*1.92))
 if d>45 then
  local edge=min(abs(57-d),abs(100-d),abs(146-d),abs(188-d),abs(218-d))
  d=d+min(1,(d-45)*.04)*(tooth*.36+min(1,edge*.1)*4*noise(a/13,b/10))
 end
 local tilt=1.6*sin(a*.018+b*.009)+noise(a/115,b/137)*1.4+noise(a/12,b/12)*.63
 local lift=shelves(d)+tilt*unit(river/48)
 local weight=sig((rim-radius+warp*.28)/69)
 local floorLevel=wide and 0 or old(a,b)
 local endwall=sig((abs(t)-endpoint+5+warp*.24)/21)
 lift=max(lift,endwall*(floorLevel+28+noise(a/22,b/23)*8))
 if radius>rim-30 then lift=max(lift, floorLevel*sig((radius-rim+30)/19)) end
 return weight*lift+(1-weight)*floorLevel,river
end
local function survey()
 for b=-extent,extent,2 do
  for a=-extent,extent,2 do
   local i=index(a,b)
   Z[i],D[i]=height(a,b)
  end
 end
end
local function at(field,a,b)
 local i=index(a,b)
 local x,y=a%2,b%2
 if x==0 then
  if y==0 then return field[i] end
  return (field[i]+field[i+stride])*.5
 end
 if y==0 then return (field[i]+field[i+1])*.5 end
 return (field[i]+field[i+1]+field[i+stride]+field[i+stride+1])*.25
end
local rock={C.ink,C.soil_deep,C.soil_dark,C.canyon_deep,C.canyon_shade,C.canyon_mid,C.canyon_sun,C.canyon_hi,C.delta_sand,C.paper_edge}
local red={C.soil_deep,C.soil_dark,C.canyon_deep,C.terra_deep,C.terra_shade,C.terra_mid,C.terra_sun,C.canyon_sun,C.canyon_hi}
local ochre={C.ink_sepia,C.soil_mid,C.soil_warm,C.soil_hi,C.slate_light,C.canyon_dust,C.canyon_hi,C.delta_sand,C.paper_edge}
local shale={C.ink,C.coal_deep,C.slate_dark,C.slate_mid,C.slate_light,C.canyon_dust,C.stone_mid,C.stone_light,C.stone_sun}
local function stone(z,light,flat,k,scale,erosion)
 local l=z+scale
 local ramp=rock
 local step=0
 if l<5 then ramp=ochre;step=.55
 elseif l<15 then ramp=shale;step=-.7
 elseif l<30 then ramp=rock;step=-.66
 elseif l<37 then ramp=ochre;step=-.12
 elseif l<61 then ramp=red;step=-.15
 elseif l<67 then ramp=rock;step=.45
 elseif l<89 then ramp=rock;step=-.12
 elseif l<98 then ramp=red;step=.12
 elseif l<118 then ramp=rock;step=.18
 elseif l<126 then ramp=rock;step=.62
 elseif l<135 then ramp=ochre;step=.55
 else ramp=ochre;step=1.3 end
 local lip=(l>27.6 and l<30) or (l>54.7 and l<57.8) or (l>84 and l<87.8) or (l>114.4 and l<117) or (l>134 and l<137.2)
 local band=(l+erosion*.36)%7.6
 if band<1.25 then step=step-.95 elseif band>6.5 then step=step+.34 end
 if lip then step=step+1.48 elseif l%19<1.6 then step=step-.50 end
 if l>136 then return light<-.13 and C.slate_light or (erosion+.28*k>.68 and C.stone_light or erosion+.28*k<-.35 and C.canyon_dust or C.delta_sand) end
 local val=4.96+light*2.72+flat*.65+step+erosion*.80+k*.36
 return ramp[max(1,min(#ramp,floor(val+.5)))]
end
local function surveyCells()
 local heights,water,rock={},{},{}
 for z=-reach,reach do
  for x=-reach,reach do
   local a,b=16*(x-z),16*(x+z)
   if (wide and atlas.inside(x,z)) or (not wide and x*x+z*z<=reach*reach) then
    local _,dist=height(a,b)
    if dist<0 then water[#water+1]={x,z} else rock[#rock+1]={x,z} end
   end
   if (x-.5)^2+(z-.5)^2<(reach-1)^2 and (not wide or math.abs(x-.5)+math.abs(z-.5)<63) then
    local h=unit(height(a,b-16)/137)
    heights[#heights+1]={x,z,1+floor(h*7+.5)}
   end
  end
 end
 local f=assert(io.open(out.."/survey.json","w"))
 f:write(json.encode({corners=heights,water=water,rock=rock}))
 f:close()
end
local function make(r)
 local spr=L.newSprite(W,H,{"River bed","Strata","Junipers","River mask","Normals"})
 local bed,g,brush,wet,norm
 for i,layer in ipairs(spr.layers) do
  local img=L.getLayerImage(spr,layer.name)
  if i==1 then bed=img elseif i==2 then g=img elseif i==3 then brush=img elseif i==4 then wet=img else norm=img end
 end
 local white=app.pixelColor.rgba(255,255,255,255)
 local plants={}
 local inv=(4-r)%4
 local au,av=rotate(1,0,inv)
 local bu,bv=rotate(0,1,inv)
 local total=0
 local picks=Image(W,H,ColorMode.RGB)
 for px=0,W-1 do
  local x=px-mid
  local bottom=H
  for y=wide and 1120 or 584,wide and -1120 or -642,-2 do
   local a,b=au*x+bu*y,av*x+bv*y
   local z=at(Z,a,b)
   local top=floor(sea+y*.5-z+.5)
   if top<bottom then
    if bottom<=0 then break end
    local d=at(D,a,b)
    local radius=wide and atlas.distance(a,b) or sqrt(a*a+b*b)
    -- Continue the wall down to its toe. Break the contact into low
    -- stone clusters only where the two projected surfaces coincide.
    local edge=rim-radius+noise(a/25,b/27)*9+noise(a/7,b/7)*2
    if (edge>0 or d<0) and (not wide or atlas.inside(floor((a+b)/32+.5),floor((b-a)/32+.5))) then
     local vx,vz=floor((a+b)/32+.5),floor((b-a)/32+.5)
     local pick=wide and atlas.id(a,b) or app.pixelColor.rgba(vx+32,vz+32,0,255)
     for row=max(0,top),bottom-1 do picks:drawPixel(px,row,pick) end
    if d<0 then
     local i=hash(px//3,top)
     local ripple=noise(px/16,top/2.6)
     local shallow=d+1.7*i
     local c=C.water_deep
     if shallow>-.45 and ripple>.12 then c=C.water_foam elseif shallow>-3 then c=C.water_bright
     elseif shallow>-7 then c=C.water_sun elseif shallow>-13 or ripple>.33 then c=C.water_mid end
     if ripple>.68 and i>.28 then c=C.water_bright end
     for j=max(0,top),bottom-1 do
      wet:drawPixel(px,j,white);bed:drawPixel(px,j,c);total=total+1
     end
    else
     local east=at(Z,a+au*3,b+av*3)
     local west=at(Z,a-au*3,b-av*3)
     local front=at(Z,a+bu*3,b+bv*3)
     local back=at(Z,a-bu*3,b-bv*3)
     local dx=(east-west)/6
     local dy=(front-back)/6
     local steep=sqrt(dx*dx+dy*dy)
     local flat=unit(1-steep*1.8)
     local light=(.65*dx+.30*dy+.38)/sqrt(1+steep*steep)
     local erosion=noise(a/15,b/16)*.85+noise(a/5.8,b/5.4)*.68
     local tilt=-1.6*sin(a*.018+b*.009)-noise(a/115,b/137)*1.4+erosion*.48
     local cast=0
     for _,ds in ipairs({12,25,47,75,110,161}) do
      local aa=a-ds*au-ds*bu//3
      local bb=b-ds*av-ds*bv//3
      if abs(aa)<extent-5 and abs(bb)<extent-5 and at(Z,aa,bb)>z+ds*.72+1.5 then cast=1;break end
     end
     local crease=unit(((east+west+front+back)*.25-z)*.5)
     light=light-cast*.53-crease*.23
     local normal=L.packNormal(-dx*.53,1,max(.18,.72-dy*.52))
     for j=max(0,top),bottom-1 do
      local l=max(0,z-(j-top))
      local ch=hash(px//2,j)
      local ribs=erosion
      if steep>.51 and l>8 then
       local rib=noise(a/5.8+l*.019,b/8)*.54+noise(a/17,b/12)*.45
       ribs=ribs+.68*floor(2.8*rib+.4)
       if rib<-.59 then ribs=ribs-1 end
      end
      local col=stone(l,light,flat,ch,tilt,ribs)
      if d<2 and z<3 then col=d<.8 and C.delta_shade or C.stone_light end
      if edge<24 and d>8 and steep<.85 then
       local soil=erosion+ch*.21-.6*cast
       col=soil<-.50 and C.canyon_mid or (soil>.48 and C.canyon_hi or C.canyon_sun)
      end
      g:drawPixel(px,j,col);norm:drawPixel(px,j,normal)
     end
     if steep<.59 and d>6 and top>0 then
      local spacing=(z>126 or radius>rim-31) and 16 or 10
      local q=a//spacing
      local w=b//spacing
      local chance=hash(q+918,w-127)+noise(a/71,b/81)*.39
      local freq=radius>rim-31 and .72 or (z>126 and .62 or (z<9 and .54 or .86))
      if chance>freq and a==2*floor((q+.5+.36*hash(q,w+127))*spacing/2) and b==2*floor((w+.5+.38*hash(q+59,w))*spacing/2) then
       plants[q*1024+w]={px,top,hash(q-6,w),radius>rim-31 and 129 or z}
      end
     end
    end
    end
    bottom=top
   end
  end
 end
 -- A sliver of water behind a steep outcrop can collapse to one
 -- isolated screen pixel. Close it with a piece of the adjacent shore.
 for py=1,H-2 do for px=1,W-2 do
  if wet:getPixel(px,py)~=0 then
   local count=0
   for i=-1,1 do for j=-1,1 do if wet:getPixel(px+i,py+j)~=0 then count=count+1 end end end
   if count==1 then
    wet:drawPixel(px,py,0);bed:drawPixel(px,py,0)
    g:drawPixel(px,py,C.slate_mid);norm:drawPixel(px,py,L.packNormal(-.12,.84,.56))
   end
  end
 end end
 local order={}
 for _,p in pairs(plants) do order[#order+1]=p end
 table.sort(order,function(a,b) return a[2]==b[2] and a[1]<b[1] or a[2]<b[2] end)
 local function dot(x,y,c)
  if x>=0 and x<W and y>=0 and y<H and g:getPixel(x,y)~=0 and wet:getPixel(x,y)==0 then
   brush:drawPixel(x,y,c);norm:drawPixel(x,y,L.packNormal(-.12,.84,.56))
  end
 end
 local function tuft(x,y,v)
  local low=v<-.42 and C.soil_warm or C.pine_deep
  local high=v<-.42 and C.ochre_light or C.grass_shade
  for k=-2,2 do dot(x+k,y,low) end
  for k=-1,1 do dot(x+k,y-1,C.pine_shade) end
  dot(x-2,y-1,high);dot(x-1,y-2,high);dot(x,y-2,high)
 end
 for _,p in ipairs(order) do
  local x,y,v,z=table.unpack(p)
  if z>122 and v>-.04 then
   local radius=4+floor(v*6)
   local h=radius+3
   local crown={}
   for j=-h-radius,-3 do
    for i=-radius-3,radius+3 do
     local warp=noise(i/3+x,j/3+y)
     local s=1-((i+1)/(radius+1))^2-((j+h)/(radius*.76))^2+warp*.48
     if s>0 then
      local sh=warp-.06*i-.07*(j+h)
      local c=sh<-.56 and C.pine_deep or sh<-.12 and C.pine_shade or sh<.40 and C.pine_mid or sh<.96 and C.grass_shade or C.grass_mid
      crown[#crown+1]={i,j,c}
      dot(x+i-floor(j*.93),y+floor(i*.27-j*.23),C.slate_mid)
     end
    end
   end
   for j=0,h-1 do dot(x,y-j,C.soil_dark);dot(x-1,y-j,C.soil_warm) end
   for _,v0 in ipairs(crown) do dot(x+v0[1],y+v0[2],v0[3]) end
  elseif v>.1 or z>121 then tuft(x,y,v)
  else dot(x,y,C.canyon_shade);dot(x+1,y,C.canyon_deep);dot(x,y-1,C.canyon_hi) end
 end
 local stem=out.."/view"..r
 picks:saveAs(stem.."_pick.png")
 spr.layers[4].isVisible=false;spr.layers[5].isVisible=false
 spr:saveAs(stem..".aseprite")
 for _,entry in ipairs({{"River bed","bed"},{"River mask","mask"},{"Normals","normal"}}) do
  L.exportLayerPNG(spr,entry[1],stem.."_"..entry[2]..".png")
 end
 L.exportLayersPNG(spr,{"Strata","Junipers"},stem.."_ground.png")
 L.exportLayersPNG(spr,{"River bed","Strata","Junipers"},stem.."_proof.png")
 print("CANYON",r,total,"wet pixels",#order,"plants")
 spr:close()
end
-- The reflected ray travels into the far bank behind each water pixel.
-- Use exactly the height and strata of the main survey.
local function mirror(r)
 local sheet=L.newSprite(W,H,{"Reflected cliffs"})
 local pixels=sheet.cels[1].image
 local water=assert(app.open(out.."/view"..r.."_mask.png"))
 local mask=Image(W,H,ColorMode.RGB)
 mask:drawSprite(water,1)
 water:close()
 local inv=(4-r)%4
 local au,av=rotate(1,0,inv)
 local bu,bv=rotate(0,1,inv)
 local count=0
 for x=0,W-1 do
  for y=0,H-1 do
   if app.pixelColor.rgbaA(mask:getPixel(x,y))>0 then
    local a,b=rotate(x-mid,(y-sea)*2,inv)
    for dz=3,148,2 do
     local u,v=a-2*dz*bu,b-2*dz*bv
     if abs(u)>640 or abs(v)>640 then break end
     local z=at(Z,u,v)
     if z>dz then
      local dx=(at(Z,u+au*3,v+av*3)-at(Z,u-au*3,v-av*3))/6
      local shade=dx/sqrt(1+dx*dx)*.63+.03
      local color=stone(dz,shade,0,0,noise(u/55,v/37),noise(u/18,v/21))
      pixels:drawPixel(x,y,color)
      count=count+1
      break
     end
    end
   end
  end
 end
 assert(count>50 and count<(wide and 120000 or 50000), count)
 local path=out.."/view"..r.."_mirror"
 sheet:saveAs(path..".aseprite")
 sheet:saveCopyAs(path..".png")
 sheet:close()
 print("Mirror",r,count)
end
survey()
surveyCells()
for r=0,3 do make(r);mirror(r) end
