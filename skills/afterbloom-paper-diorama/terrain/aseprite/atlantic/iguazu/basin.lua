-- Local survey in screen-width units. Each camera turn samples this same
-- basalt shelf, its tributaries and the two lips of the eastern cataracts.
local dir=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(dir.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local cluster=dofile(dir.."/clusters.lua")
local out=assert(app.params.out)
local floor,ceil,abs,min,max,sqrt,sin,cos,exp=math.floor,math.ceil,math.abs,math.min,math.max,math.sqrt,math.sin,math.cos,math.exp
local tau=math.pi*2
local W,H,A,B=1328,796,664,460
local wide=app.params.site=="1"
local atlas=dofile(dir.."/../wonders/site.lua")
local south=wide and app.params.layout=="9"
if south then atlas.radius=51 end
if wide then W,H,A,B=atlas.W,atlas.H,atlas.A,atlas.B end
local reach=wide and atlas.radius or 16
local rim=wide and 945 or 306
local span=wide and 1040 or 406
local shift=wide and 64 or 32
local count=tonumber(app.params.frames or "32")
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
local gaps={{-471,65},{-403,19},{-360,7},{-331,13},{-292,6},{-265,16},{-204,23},{-152,9},{-125,4},{-98,14},{-53,5},{-29,3},{27,6},{58,3},{80,11},{118,5},{151,24},{207,4},{228,7},{258,13},{292,6},{325,14},{372,6},{404,29},{470,15}}
local function flow(s)
 local amt=min(475-abs(s),22)
 for i=1,#gaps do
  local g=gaps[i]
  if s<g[1]-g[2]-25 then break end
  amt=min(amt,abs(s-g[1])-g[2]*.76)
 end
 return amt+1.27*sin(s*.32)+.9*sin(s*.153)
end
local function oval(x,z,u,v,w,h,k)
 local dx,dy=x-u,z-v
 return (1-sqrt(((dx+dy*k)/w)^2+((dy-dx*k)/h)^2))*min(w,h)
end
local function surface(a,b)
 local x,z=.928477*a+.371391*b,-.371391*a+.928477*b
 local w=noise(a/26,b/28)*5.1+noise(a/8,b/9)*1.8+noise(a/3,b/4)*.78
 local grove=noise(a/85,b/72)*25+noise(a/39,b/29)*8+w
 local bank=188+10*sin(.027*z)+3*sin(.059*z)
 local axis=x-18*sin(z*.011)*curve(z/185)
 local s,d
 if z>0 then
  s=(axis>0 and 1 or -1)*(295.31+z)
  d=bank+.20*z-abs(axis)
 else
  s=188*math.atan(x,-z)
  d=188-sqrt(x*x+z*z)
 end
 d=d+sin(s*.042)*8.4+sin(s*.096)*3.3
 local radius=wide and atlas.distance(a,b) or sqrt(a*a+b*b)
 local split=curve((abs(s)-(s>0 and 96 or 138))/62)*curve((420-abs(s))/64)
 local shelf=30+24*split+6*sin(s*.056)+.8*w
 local dist=d+w*.63
 local gap=flow(s+min(0,d)*.036+w*.36)+curve(dist/23)*(2.25*sin(s*.16+dist*.12)+1.1*w)
 local height=96
 local head=clamp(dist/21)
 local foot=clamp((dist-shelf)/17)
 local height1=height*(1-.47*split)
 local height2=height*.47*split
 local zfall=height-height1*(head^1.68)-height2*(foot^1.68)
 local high=dist<0
 local main=dist>=0 and dist<=21
 local second=split>.04 and dist>=shelf and dist<=shelf+17
 local bottom=dist>21 and (split<=.04 or dist>shelf+17)

 local offset=abs(x-43*sin(z*.008))
 local lowBank=offset-130+grove+21*sin(z*.023)
 local primary=0
 if bottom then
  primary=max(min(lowBank,(z-188)*.64),oval(x,z,-54,123,37,55,.3)+w,oval(x,z,93,68,23,30,-.47)+w*.71,oval(x,z,16,250,64,37,.48)+w,oval(x,z,41,294,24,27,-.14)+w)
  if z>0 and z<157 and abs(s)>447 then primary=max(primary,abs(s)-452+(abs(x)-136)*.52) end
 elseif high then
  primary=max(-gap-2.1-(max(0,-dist-18)*.49)+grove*.1,
   min(offset-160+grove,(z-79)*.62+grove),offset-312+grove*1.28,
   oval(x,z,-128,-250,48,80,.19)+w,oval(x,z,40,-294,27,58,-.25)+w,
   oval(x,z,126,-173,31,53,.55)+w,oval(x,z,-275,-111,76,37,.47)+w,
   oval(x,z,253,-53,39,68,.54)+w,oval(x,z,1,-439,72,105,.3)+w)
 else
  primary=-gap+w*.4
 end
 if bottom or high then
  if high and dist> -36 and abs(s)<410 then
   primary=mix(primary,-gap+grove*.09,curve((dist+36)/26))
  end
  -- Close each reservoir against a winding bank before the edge of the
  -- patch. The centre uses the approved drops, side ledges and islands.
  primary=max(primary,radius-(wide and 942 or 299)+grove*(wide and .25 or .56)+12*sin(s*.028))
  if primary>0 then
   local h=4+19*curve(primary/16)+5*noise(x/37,z/25)+w*.7
   return zfall+h,primary>5 and 2 or 1,dist,s,gap,w,0
  end
  if bottom then return 0,0,dist,s,gap,w,0,split>.04 and shelf+17 or 21 end
  return zfall,0,dist,s,gap,w,1
 end
 if gap>0 then
  if main or second then
   local p=main and head or foot
   return zfall,3,dist,s,gap,w,p,main and height1 or height2
  end
  return zfall,0,dist,s,gap,w,2,shelf
 end
 local st=dist+3*noise(a/5,b/7)
 local zrock=height-height1*(.24*curve((st-5)/3)+.42*curve((st-10)/4)+.34*curve((st-17)/4))-height2*curve((st-shelf)/16)
 local cover=curve(-gap/12)
 local growth=2+cover*10
 return max(2,zrock+growth+noise(a/7,b/8)*4),cover>.35 and 2 or 1,dist,s,gap,w,0
end
-- The walk mesh and the visual pick pass sample the same physical surface.
local function survey()
 local water,rock,corners={},{},{}
 for z=-reach,reach do for x=-reach,reach do
  if (wide and atlas.inside(x,z)) or (not wide and x*x+z*z<=reach*reach) then
   local a,b=(x-z)*16,(x+z)*16
   local _,kind=surface(a,b)
   local cells=(kind==0 or kind==3) and (wide or a*a+b*b<=rim^2) and water or rock
   cells[#cells+1]={x,z}
  end
  if (x-.5)^2+(z-.5)^2<(reach-.5)^2 and (not wide or math.abs(x-.5)+math.abs(z-.5)<63) then
   local h=surface(16*(x-z),16*(x+z-1))
   if south and x<=-39 then h=mix(h,1,curve((-x+.5-39)/11)) end
   corners[#corners+1]={x,z,min(6,max(1,floor(h/19+.5)))}
  end
 end end
 local f=assert(io.open(out.."/survey.json","w"))
 f:write(json.encode({water=water,rock=rock,corners=corners}))
 f:close()
end
local white=app.pixelColor.rgba(255,255,255,255)
local normal=L.packNormal(0,.88,.48)
local leaves={
 {C.jungle_deep,C.jungle_shade,C.jungle_mid,C.jungle_sun,C.jungle_hi},
 {C.pine_deep,C.pine_shade,C.pine_mid,C.grass_shade,C.grass_mid},
 {C.jungle_deep,C.jungle_shade,C.pine_mid,C.grass_mid,C.grass_sun}}
local stone={C.ink,C.coal_deep,C.ink_sepia,C.slate_dark,C.steel_dark,C.slate_mid,C.slate_light,C.stone_mid}
local function build(r)
 local spr=L.newSprite(W,H,{"Deep water","Basalt","Forest","River mask","Normals"})
 local bed,g,green,wet,norm
 for i,layer in ipairs(spr.layers) do
  local img=L.getLayerImage(spr,layer.name)
  if i==1 then bed=img elseif i==2 then g=img elseif i==3 then green=img elseif i==4 then wet=img else norm=img end
 end
 local inv=(4-r)%4
 local ax,az=turn(1,0,inv)
 local bx,bz=turn(0,1,inv)
 local fall,pond,air,plants,depth={},{},{},{},{}
 local landings,owner={},{}
 local function idx(x,y) return 1+x+y*W end
 local function flowpoint(x,y,k,d,s,gap,p,h,l)
  if abs(x-A)<390 and abs(y-B+60)<245 then
   local target=k==3 and fall or pond
   target[#target+1]={x,y,d,s,gap,p,h,l}
  end
 end
 local function grow(x,y,b,a0,b0,key)
  if x<=0 or x>=W-1 or y<=0 or y>=H-1 then return end
  local id=idx(x,y)
  if depth[id] and depth[id]>b+3 then return end
  green:drawPixel(x,y,key)
  g:drawPixel(x,y,key)
  norm:drawPixel(x,y,L.packNormal(-.13,.82,.56))
  bed:drawPixel(x,y,0)
  wet:drawPixel(x,y,0)
  depth[id]=b
  owner[id]=app.pixelColor.rgba(floor((a0+b0)/32+.5)+shift,floor((b0-a0)/32+.5)+shift,0,255)
 end
 for px=A-span,A+span do
  local x=px-A
  local front=H
  local started=false
  for y=span+4,-span-4,-2 do
   local a,b=ax*x+bx*y,az*x+bz*y
   local height,kind,d,s,gap,w,p,drop=surface(a,b)
   local radius=wide and atlas.distance(x,y) or sqrt(x*x+y*y)
   local edge=rim+47+noise(a/23,b/27)*9+noise(a/6,b/5)*4
   local gx,gz=floor((a+b)/32+.5),floor((b-a)/32+.5)
   -- Finish the outer shoulder before clipping. An unseen foreground
   -- cliff must never punch through the visible canopy behind it.
   if radius>rim then
    height=mix(height,2,curve((radius-rim+w)/44))
    kind=2
   end
   -- The western shoulder meets the Andean foothills in revision nine.
   -- Ease it down before projecting, so the upper canopy cannot overhang
   -- the neighbouring watershed when viewed from the east.
   if south and gx<=-40 then
    height=mix(height,1,curve((-(a+b)/32-39)/11))
   end
   local top=floor(B+y*.5-height+.5)
   -- Retain the physical splash points even when the near rim hides the pool.
   if kind==3 and gap>1 and p>.86 and drop>9 and abs(x)<345 and abs(s)<472 then
    local bucket=floor(s/7)*2+(d>21 and 1 or 0)
    if not landings[bucket] or p>landings[bucket][5] then
     landings[bucket]={px,floor(top+(1-p^1.68)*drop+.5),y,s,p,drop,d,gap,bucket}
    end
   end
   if radius>edge or gx*gx+gz*gz>reach*reach or (wide and not atlas.inside(gx,gz)) then
    if y>0 and not started then front=B+y//2 end
   elseif top<front then
    started=true
    if front<=0 then break end
    local texture=noise(a/10,b/10)
    local spray=(kind==0 and p~=1 and d>16 and d<115 and gap>-14)
    local incoming=kind==0 and p==1 and d> -98 and gap> -3 and abs(s)<475
    local light=noise(a/18,b/23)*1.6+noise(a/5,b/6)*.86
    local grove=kind==2 and height>3
    for j=max(0,top),front-1 do
     local id=idx(px,j)
     depth[id]=y
     local h=height-(j-top)
     local grain=hash(px//2,j)
     if kind==0 then
      local edge=p==1 and -d or (p==2 and 8 or d-23)
      local current=noise(px*.064,j*.72)*.9+noise(a/55,b/71)*.67
      local c=current<-.42 and C.water_deep or current>.8 and C.water_sun or C.water_mid
      if p==1 then c=current<-.29 and C.water_mid or current>.67 and C.water_bright or C.water_sun end
      if edge<5 and edge> -1 and gap>0 then c=C.water_bright end
      if p==0 and edge<24 and gap> -8 then c=grain>.4 and C.water_sun or C.water_bright end
      wet:drawPixel(px,j,white);bed:drawPixel(px,j,c)
      if spray or incoming or p==2 then flowpoint(px,j,0,d,s,gap,p,drop or 0,current) end
     elseif kind==3 and gap>0 then
      local v=clamp((p^1.68+(j-top)/max(1,drop))^.59524)
      local shade=texture+sin(s*.19)*.44
      local c=shade>.33 and C.water_foam or shade>-.41 and C.crystal_hi or C.water_bright
      g:drawPixel(px,j,c)
      norm:drawPixel(px,j,L.packNormal(-.1,.52,1))
      flowpoint(px,j,3,d,s,gap,v,drop,shade)
     else
      local level=h+texture*1.55
      local fiss=abs((a*.47+b*.91+level*.14)%11-5)
      local k=floor(4.2+light+grain*.38+(j==top and .8 or -.47)+(level%9<1.28 and -.83 or 0)-(fiss<.95 and .89 or 0))
      local c=stone[min(#stone,max(1,k))]
      if j-top>4 and (texture*.68+light*.19)>.18 then
       local moss=noise(a/8+h*.018,b/9)*.8+.18*grain
       if moss>.14 then c=light>1.32 and C.pine_mid or C.jungle_shade end
      end
      if grove and j-top<3 then
       c=leaves[2][max(1,min(5,k-1))]
      elseif texture+grain*.31>.31 and (gap<0 or grove) and j-top<8 then
       c=k>=5 and C.jungle_moss or C.jungle_shade
      end
      if radius>rim then
       -- The outer shoulder descends across the entire canopy. Group moss
       -- and stone by ledge, not by the steps of the height rasterizer.
       local vine=noise(px*.104,j*.084)+noise(px*.28,j*.24)*.44
       local crag=noise(a*.034,b*.04)*.72+noise(px/17,j/8)*.76+vine*.55
       local lightness=noise(px/10,j/15)*1.16+vine*.95+grain*.22
       if crag<-.67 then
        c=stone[max(1,min(6,floor(4.4+lightness+noise(px*.07,j*.32))))]
       else
        c=leaves[1][max(1,min(4,floor(2.9+lightness+crag*.4)))]
       end
       norm:drawPixel(px,j,L.packNormal(-.24+vine*.22,.62,.70))
      else
       norm:drawPixel(px,j,L.packNormal(-.28+.24*texture,j==top and .80 or .26,.76))
      end
      g:drawPixel(px,j,c)
     end
    end
    if grove and top>0 and (not south or gx> -47) then
     local size=radius>rim-2 and 8 or 14
     local u,v=a//size,b//size
     if a==2*floor((u+.5+.31*hash(u,v))*size*.5) and b==2*floor((v+.5+.31*hash(u+412,v))*size*.5) then
      plants[u*1024+v+size*100000]={px,top,y,hash(u-6,v),a,b}
     end
    end
    front=top
   end
  end
 end
 for i=-140,140 do
  if landings[i] then air[#air+1]=landings[i] end
 end
 local order={}
 for k,p in pairs(plants) do order[#order+1]=p end
 table.sort(order,function(a,b) if a[3]==b[3] then return a[1]<b[1] end return a[3]<b[3] end)
 for _,pt in ipairs(order) do
  local px,py,z,seed,a,b=table.unpack(pt)
  local function dot(x,y,c) grow(px+x,py+y,z,a,b,c) end
  local R=7+floor((seed+1)*4.9)
  local tall=R+floor(7*hash(a-11,b))+6
  local colors=leaves[hash(a,b-23)>.38 and 3 or seed>.06 and 1 or 2]
  for j=-tall-1,0 do dot(0,j,C.soil_dark);dot(-1,j,C.soil_warm) end
  for k=1,8 do
   local t=k*2.39996+seed
   local spread=(k<7 and .69 or .27)*R
   local cx,cy=floor(cos(t)*spread),floor(sin(t)*spread*.68)-tall-(k>6 and 3 or 0)
   local rad=R*(.49+.15*hash(a+k,b))
   for j=-ceil(rad),ceil(rad) do
    for i=-ceil(rad)-1,ceil(rad)+1 do
     local u,v=px+cx+i,py+cy+j
     local coarse=noise(u*.28,v*.37)
     local f=(i*i+j*j*1.32)/(rad*rad)+coarse*.54
     if f<1 then
      local tone=3.03-(i*.66+j*1.26)/rad+noise(u/2.6,v/2.3)*1.13+hash(u//2,v)*.16+(k>6 and .39 or -.36)
      local c=colors[max(1,min(5,floor(tone+.5)))]
      if seed>.87 and hash(u//3,v//2)>.83 and j<0 then c=C.jungle_blossom end
      dot(cx+i,cy+j,c)
     end
    end
   end
  end
 end
 -- At the sheltered end of the east wall, the canopy and the near bank
 -- hide the source on the other three turns. Show its short cut through the
 -- basalt here, using each visible stream's first row for an exact join.
 if r==3 and not wide then
  local edge={}
  for _,v in ipairs(fall) do
   local x,y=v[1],v[2]
   if x>=868 and x<=902 and y>=284 and y<=292 and not edge[x] then edge[x]=v end
  end
  for x=840,902 do
   local join=assert(edge[max(x,868)],x)
   local top=x<868 and 286 or join[2]
   for y=248,top-1 do
    local t=curve((y-248)/39)
    local u=(1-t)*852+t*885+sin((y-248)*.19)*1.55*(1-t)
    local half=8+10*t+noise(y*.19,34)*1.5
    local bank=half-abs(x-u)
    local j=top-y
    -- Two tiny basalt toes carry the roots just above the lip.
    local roots=y<267-abs(x-863.5)*.78+noise(x,4) or (x>=872 and y<269-abs(x-877)*.66)
    if not roots and (bank>0 or (j<=2 and x>=868)) and green:getPixel(x,y)==0 and wet:getPixel(x,y)==0 then
     local c=bank<2 and C.water_deep or noise(x/7,y/3)>.1 and C.water_sun or C.water_mid
     g:drawPixel(x,y,c)
     norm:drawPixel(x,y,L.packNormal(-.14,.85,.49))
     local dist=-j*2.17
     flowpoint(x,y,0,dist,join[4]+min(0,x-868)+(1-t)*4,bank,1,0,0)
    end
   end
  end
 end
 cluster(bed,function(x,y)
  wet:drawPixel(x,y,0)
  g:drawPixel(x,y,C.slate_dark)
  norm:drawPixel(x,y,normal)
 end)
 cluster(g,function(x,y)
  wet:drawPixel(x,y,white)
  bed:drawPixel(x,y,C.water_mid)
  norm:drawPixel(x,y,0)
  green:drawPixel(x,y,0)
 end)
 cluster(green)
 local function uncovered(list)
  local visible={}
  for _,p in ipairs(list) do if green:getPixel(p[1],p[2])==0 then visible[#visible+1]=p end end
  return visible
 end
 fall,pond=uncovered(fall),uncovered(pond)
 local stem=out.."/view"..r
 local picks=Image(W,H,ColorMode.RGB)
 for px=A-span,A+span do
  for j=0,H-1 do
   local y=depth[idx(px,j)]
   if y then
    local a,b=turn(px-A,y,inv)
    local gx,gz=floor((a+b)/32+.5),floor((b-a)/32+.5)
    local pixel=owner[idx(px,j)] or app.pixelColor.rgba(gx+shift,gz+shift,0,255)
    picks:drawPixel(px,j,pixel)
   end
  end
 end
 picks:saveAs(stem.."_pick.png")
 spr.layers[4].isVisible=false;spr.layers[5].isVisible=false
 spr:saveAs(stem..".aseprite")
 for _,p in ipairs({{"River mask","mask"},{"Deep water","bed"},{"Normals","normal"}}) do
  L.exportLayerPNG(spr,p[1],stem.."_"..p[2]..".png")
 end
 L.exportLayersPNG(spr,{"Basalt","Forest"},stem.."_ground.png")
 L.exportLayersPNG(spr,{"Basalt","Forest","Deep water"},stem.."_proof.png")
 -- Reflect the actual foliage and basalt at each wet boundary. Only reflect
 -- above the lower pool where the curtain actually touches the water.
 local mirror=L.newSprite(W,H,{"Bank light"})
 local echo=mirror.cels[1].image
 for x=0,W-1 do
  local bank=0
  for j=0,H-1 do
   if wet:getPixel(x,j)==0 then bank=j
   elseif bank>1 then
    local dist=j-bank
    local source=bank-floor(dist*1.08)
    if source>=0 and dist<42+floor(noise(x*.047,bank*.03)*11) then
     local c=g:getPixel(x,source)
     if c~=0 and (dist<24 or noise(x*.03,j*.67)>(dist-35)*.074) then
      echo:drawPixel(x,j,c)
     end
    end
   end
  end
 end
 cluster(echo)
 L.saveAndExport(mirror,stem.."_mirror.aseprite",stem.."_mirror.png")
 mirror:close()
 spr:close()
 print("IGUAZU",r,#fall,#pond,#air,#order)
 if count>1 and not wide then
  local effect=dofile(dir.."/curtains.lua")
  effect({cluster=cluster,L=L,C=C,W=W,H=H,A=A,B=B,fall=fall,pond=pond,air=air,depth=depth,r=r,stem=stem,frames=count,hash=hash,noise=noise,turn=turn})
 end
end
if (app.params.rots or "0123"):find("0") then survey() end
for r in string.gmatch(app.params.rots or "0123","%d") do build(tonumber(r)) end
