return function(m)
 local C,noise,hash=m.C,m.noise,m.hash
 local min,max,abs,floor,sin,cos=math.min,math.max,math.abs,math.floor,math.sin,math.cos
 local function round(t) return floor(t+.5) end
 local needles={
  {C.night_deep,C.jungle_deep,C.pine_deep,C.pine_shade,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun},
  {C.night_indigo,C.jungle_deep,C.jungle_shade,C.jungle_moss,C.jungle_mid,C.jungle_sun,C.jungle_hi,C.grass_tip},
  {C.ink,C.soil_dark,C.soil_warm,C.canyon_shade,C.terra_mid,C.terra_sun,C.emit_orange,C.emit_gold},
  {C.pine_deep,C.pine_shade,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip,C.emit_core}}
-- Cypress families follow the levee. Low willow stools crowd the old channel.
-- Short bank vegetation on the sightlines over the two spits. Calculate
-- its maximum natural height once in world coordinates for all four views.
local spits={}
for x=-232,224,4 do
 if x< -96 or x>=96 then
  for z=-240,172,4 do
   local h,d,s=m.point(x,z)
   if s==1.72 then spits[#spits+1]={x,z} end
  end
 end
end
local function limit(x,z,h,H)
 if abs(x)>392 or abs(z)>383 then return H end
 local height=H
 for _,p in ipairs(spits) do
  local a,b=abs(p[1]-x),abs(p[2]-z)
  if a<b then a,b=b,a end
  -- Avoid a screen-space tangent between a crown and the exposed sand.
  local edge=(a*.5-h-10)/1.17
  if edge<height then
   height=min(height,max(edge,(b-11)/.78))
  end
 end
 return max(0,floor(height))
end
local S={}
local function scatter(x,z,H,bend,kind,form)
 local h,d,soil=m.point(x,z)
 if not h or d<.1 then return end
 if form~="pebble" then
  local cap=limit(x,z,h,H)
  if cap<3 then return end
  if cap<H then
   H=max(3,round(cap*(.87+.12*hash(x,z))))
   if H<15 then
    form=H<7 and "grass" or "hedge"; kind=4
   end
  end
 end
 local u,v=m.turn(x,z,m.rot)
 local col,row=m.px+u,m.py+v*.5
 if col< -51 or col>m.W+51 or row-h< -8 or row-h>m.H+H+18 then return end
 S[#S+1]={col,round(row-h),v,x,z,H,bend,kind,form,round(row+h)}
end
for iz=-86,86 do
 for ix=-86,86 do
  local x=ix*11+round(hash(iz,ix)*5)
  local z=iz*11+round(hash(ix,iz+28)*5)
  local h,d,soil=m.point(x,z)
  local n=noise(x/65,z/58)+.43*noise(x/31,z/41)
  local flip=hash(x,z)
  local crop,edge=m.fieldwork(x,z)
  if d and d>44 and crop>0 and soil==0 then
   if edge<5 and n>-.28 and flip>-.64 then
    scatter(x,z,round(7+4*flip),0,4,"hedge")
   end
  elseif d and d>0 then
   if soil<.5 and (d>7 or soil<0) and (ix+iz)%2==0 and hash(2*x,z)>0 and
      (n>.57 or (d<64 and n>.17) or (abs(x)>381 and n>.17)) and not (x<0 and z>185 and d>85) then
    local tall=round((38+flip*16+11*n)*(d<15 and .68 or 1))
    if x>75 and x<285 and z<0 then tall=round(tall*.66) end
    local k=hash(x+35,z)>.71 and 4 or (hash(x,z-71)>.32 and 2 or 1)
    if hash(x+16,z)<-.88 and d>42 then k=3 end
    scatter(x,z,tall,round(6*hash(z,x)),k,(soil<0 or flip>.08) and "cypress" or "willow")
   elseif (d<14 and soil<.5 and n>-.55) or (soil<0 and flip>.07) then
    scatter(x,z,round(5+3*flip),0,4,"reed")
   elseif soil>1.12 and soil<1.68 and d>14 and flip>.49 and n>.04 then
    scatter(x,z,round(4+flip*3),0,4,"grass")
   elseif soil>.5 and d>6 and flip>.76 then
    scatter(x,z,2,0,1,"pebble")
   elseif d>15 and soil==0 and flip>.61 then
    scatter(x,z,3,0,4,"meadow")
   end
  end
 end
end
 table.sort(S,function(a,b) if a[3]==b[3] then return a[1]<b[1] end return a[3]<b[3] end)
 local normal=m.L.packNormal(-.17,.81,.55)
 local bark=m.L.packNormal(-.33,.39,.79)
 local shadow={[C.grass_sun]=C.grass_shade,[C.grass_tip]=C.grass_mid,[C.jungle_mid]=C.jungle_deep,[C.delta_shade]=C.soil_warm,[C.stone_light]=C.stone_shade,[C.stone_mid]=C.slate_mid,[C.stone_sun]=C.stone_mid,[C.stone_shade]=C.slate_dark,[C.slate_light]=C.slate_dark,[C.slate_mid]=C.steel_dark,
 [C.canyon_hi]=C.canyon_mid,[C.canyon_sun]=C.canyon_shade,[C.canyon_mid]=C.soil_warm,[C.canyon_shade]=C.ink_sepia,[C.delta_sand]=C.slate_light,
 [C.grass_mid]=C.grass_ao,[C.grass_shade]=C.pine_shade,[C.grass_ao]=C.pine_deep,[C.pine_mid]=C.pine_deep,[C.pine_shade]=C.jungle_deep,[C.jungle_moss]=C.pine_deep}
 local shaded={}
 for _,pt in ipairs(S) do
  local px,py,dep,x,z,H,bend,kind,hero,my=table.unpack(pt)
  local wind=m.turn(bend,bend*.65,m.rot)
  local seed=hash(x,z-14)
  local pal=needles[kind]
  local function mark(u,v,c,isBark)
   local col,row=px+u,py+v
   if col<0 or col>=m.W then return end
   local mirror=my-v
   if mirror>=0 and mirror<m.H and m.wet:getPixel(col,mirror)~=0 then
    m.echo:drawPixel(col,mirror,c)
   end
   local a,b=col-round(v*.66),py+round(u*.12-v*.24)
   if a>=0 and a<m.W and b>=0 and b<m.H then
    local id=m.idx(a,b)
    if not shaded[id] and m.wood:getPixel(a,b)==0 then
     local tone=shadow[m.g:getPixel(a,b)]
     if tone then m.g:drawPixel(a,b,tone);shaded[id]=true end
    end
   end
   if row<0 or row>=m.H then return end
   local id=m.idx(col,row)
   if (m.depth[id] or 0)>dep+5 then return end
   m.wood:drawPixel(col,row,c)
   m.g:drawPixel(col,row,c)
   m.bed:drawPixel(col,row,0)
   m.wet:drawPixel(col,row,0)
   m.norm:drawPixel(col,row,isBark and bark or normal)
   m.depth[id]=dep
   if m.picks then
    m.picks:drawPixel(col,row,app.pixelColor.rgba(round((x+z)/32)+64,round((z-x)/32)+64,0,255))
   end
  end
  local function twig(ax,ay,bx,by,c)
   local length=max(1,abs(bx-ax),abs(by-ay))
   for i=0,length do mark(round(ax+(bx-ax)*i/length),round(ay+(by-ay)*i/length),c,true) end
  end
  local function tuft(u,v,R,tall,base,k)
   R=max(2,round(R));tall=max(2,round(tall))
   for j=-tall,tall do
    for i=-R,R do
     local a,b=i/R,j/tall
     local cr=noise((u+i+x)/2.3,(v+j+z)/2.4)
     local edge=a*a+b*b+cr*.53
     if edge<1 and j<tall-.24*abs(i)+1 then
      local l=base-1.63*b-.48*a+cr*.62+noise((i+u+x)/3.9,(j+v+z)/2.4)*1.23
      if j>0 and edge>.61 then l=l-1.04 end
      if edge>.57 and l%1>.65 and (i+j)%2==0 then l=l+.66 end
      mark(u+i,v+j,pal[max(1,min(8,floor(l+.53)))])
     end
    end
   end
  end
  local function trunk(t)
   return round(wind*(t*t*.7+.3*t)+sin(t*6+seed)*H*.05*t)
  end
  if hero=="reed" or hero=="meadow" then
   for i=-3,3 do
    local t=round(H*(1+.44*hash(i+x,z-5)))
    twig(i,0,i+round(i*.66),-t,i%2==1 and C.grass_shade or C.pine_mid)
    twig(i+1,0,i+1+round(i*.66),-t+1,hero=="reed" and C.grass_mid or C.grass_sun)
    if t>7 and i%3==0 then twig(i,-t,i,-t-2,C.ochre_mid) end
    if t<=4 and i%4==0 then twig(i,-t,i+1,-t,seed>.42 and C.stone_crown or C.grass_tip) end
   end
  elseif hero=="hedge" then
   tuft(0,-2,H,H*.55,4,12)
   tuft(2,-4,H*.67,H*.61,4.85,13)
  elseif hero=="grass" then
   for i=-2,2 do
    local t=round(H*(.61+.31*hash(i+x,z)))
    twig(i,0,i*2,-t,i%2==1 and C.grass_shade or C.grass_sun)
   end
  elseif hero=="pebble" then
   twig(-1,0,2,0,C.delta_shade)
   twig(-1,-1,0,-1,C.stone_crown)
   if seed>.32 then twig(-5,0,-4,0,C.slate_light) end
  else
   local cyp=hero~="willow"
   local radius=H*(cyp and .32 or .56)
   local base=round(H*.47)
   local spread=max(2,round(H*.076))
   for j=-spread,spread do
    local col=j<0 and C.soil_warm or C.soil_dark
    if j==0 then col=C.timber_warm end
    twig(j*2,0,j,-round(.17*H),col)
    twig(j,-round(.17*H),trunk(.64)+j//2,-round(H*.66),col)
    if cyp and j%2==1 then twig(3*j,1,3*j,1-round(H*.068),C.soil_mid) end
   end
   local branches=cyp and 9 or 12
   for i=1,branches do
    local k=i/branches
    local t=(cyp and .43 or .54)+k*(cyp and .56 or .4)
    local u,v=trunk(t),-round(t*H)
    local side=i%2==0 and 1 or -1
    local reach=side*radius*(1.13+.21*hash(z,i+x))*(cyp and (1-k*.89) or (.95-.51*k))
    local ex,ey=u+round(reach),v+round(H*(.05+.07*hash(x,z+i)))
    local fork=u+round(reach*.4)
    twig(trunk(t-.22),v+round(H*.22),fork,v+2,C.ink)
    twig(fork,v+2,ex,ey,C.ink_sepia)
    if i>1 then
     local R=max(2.2,H*(cyp and .125 or .17)*(1+.22*hash(x+i,z)))
     if not cyp or seed>.08 then
      for a=-3,3 do
       local len=round((.13+.083*hash(a+x,i)) * H * (cyp and .49 or 1))
       local col=hash(i,a+z)>.06 and C.pine_mid or C.jungle_moss
       local q=ex+round(a*R*.28)
       twig(q,ey,q+1,ey+len,col)
       if a%2==0 then twig(q-1,ey,q-1,ey+len//2,C.pine_shade) end
      end
     end
     tuft(u,v,R*1.14,R,3.65+k,i)
     tuft(ex,ey,R*1.18,R*.82,3.82+k,i)
     tuft(fork,v-3,R,R*.76,4.42+.65*k,i)
    end
   end
   tuft(trunk(.99),-H+1,H*.12,H*.113,5.28,17)
  end
 end
 print("Riparian groups",#S)
end
