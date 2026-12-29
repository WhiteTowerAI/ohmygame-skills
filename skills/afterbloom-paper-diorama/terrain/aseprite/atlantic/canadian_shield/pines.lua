-- The same wind direction shapes all the old shoreline pines. The lower
-- branches break and the leader bends furthest away from the windy shore.
return function(m)
 local C,noise,hash=m.C,m.noise,m.hash
 local min,max,abs,floor,sin,cos=math.min,math.max,math.abs,math.floor,math.sin,math.cos
 local function round(t) return floor(t+.5) end
 local needles={
  {C.night_deep,C.jungle_deep,C.pine_deep,C.pine_shade,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun},
  {C.night_indigo,C.jungle_deep,C.jungle_shade,C.jungle_moss,C.jungle_mid,C.jungle_sun,C.jungle_hi,C.grass_tip},
  {C.ink,C.soil_dark,C.soil_warm,C.canyon_shade,C.terra_mid,C.terra_sun,C.emit_orange,C.emit_gold},
  {C.pine_deep,C.pine_shade,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip,C.emit_core}}
 local S={}
 local function tree(x,z,H,bend,kind,hero)
  local h,d,soil=m.point(x,z)
  if not h or d<.5 then return end
  if m.edge then
   H=m.edge.crown(x,z,H)
   if not H then return end
  end
  local u,v=m.turn(x,z,m.rot)
  local col=m.px+u
  local row=m.py+v*.5
  if col< -45 or col>m.W+45 or row-h< -10 or row-h>m.H+H+10 then return end
  S[#S+1]={col,round(row-h),v,x,z,H,bend,kind,hero,round(row+h)}
 end
 local function add(x,z,H,b,k)
  tree(x,z,H,b,k or 1,true)
 end
 add(-24,-14,77,34)
 add(-49,-4,36,8,2)
 add(-63,4,22,5)
 add(24,-39,33,5)
 add(40,-42,23,2,2)
 add(52,-45,14,3,4)
 add(162,61,37,12)
 add(177,49,21,4,2)
 add(-144,111,25,7)
 add(-54,-170,24,7,2)
 for i=-75,75 do
  for j=-75,75 do
   local spacing=7
   local x,z=2*round((i+.34*hash(i,j))*spacing),2*round((j+.34*hash(j+73,i))*spacing)
   local h,d,s=m.point(x,z)
   local seed=hash(x,z)
   if d and d>5 and x*x+z*z>174^2 then
    local grove=noise(x/46,z/50)
    if d>18 and seed<.14+.72*s+.55*grove or seed<-.89 and d>8 then
     local choice=hash(x+2,z-8)+.42*noise(x/48,z/71)
     local kind=choice>1.07 and 3 or choice>.87 and 4 or choice>-.05 and 2 or 1
     local H=round((kind>2 and 16 or 20)+9*s+9*hash(x-27,z)+5*grove)
     tree(x,z,max(10,H),floor(3+4*hash(x-52,z)),kind,false)
    elseif d>2 and seed<-.03 then
     tree(x,z,6,1,hash(x,z-18)>.2 and 4 or 2,false)
    end
   end
  end
 end
 table.sort(S,function(a,b) if a[3]==b[3] then return a[1]<b[1] end return a[3]<b[3] end)
 local normal=m.L.packNormal(-.17,.81,.55)
 local bark=m.L.packNormal(-.33,.39,.79)
 local shadow={[C.stone_light]=C.stone_shade,[C.stone_mid]=C.slate_mid,[C.stone_sun]=C.stone_mid,[C.stone_shade]=C.slate_dark,[C.slate_light]=C.slate_dark,[C.slate_mid]=C.steel_dark,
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
     local ground=m.g:getPixel(a,b)
     local tone=shadow[ground]
     if m.edge and z>750 and x> -540 then
      if ground==C.grass_sun then tone=C.grass_shade end
      if ground==C.grass_tip then tone=C.grass_mid end
     end
     if tone then m.g:drawPixel(a,b,tone);shaded[id]=true end
    end
   end
   if row<0 or row>=m.H then return end
   local id=m.idx(col,row)
   if (m.depth[id] or -2048)>dep+5 then return end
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
  local t0=0
  for i=0,H do
   local t=i/H
   local u=trunk(t)
   local wide=floor((1-t)*H*.041+.26)
   if H>9 then
    for j=-wide,wide do twig(t0+j,1-i,u+j,-i,j<0 and C.soil_warm or C.ink) end
   end
   t0=u
  end
  if H>=18 then
   twig(-2,-4,-5,1,C.soil_dark);twig(1,-3,5,0,C.soil_mid)
   if hero then twig(0,-6,7,1,C.soil_warm);twig(7,1,11,1,C.soil_dark) end
  end
  if H>50 then
   -- The lower whorls have weathered away. Swept branches form separate
   -- flat fans with daylight between them, on one kinked trunk.
   local side=wind>0 and 1 or -1
   local crown={{.25,-13,-5,0},{.35,16,-1,0},{.45,-19,0,7},{.49,28,1,10},
    {.62,32,0,11},{.68,-13,-1,8},{.78,27,-1,10},{.86,12,0,9},{.92,-13,-1,8},{.99,13,-1,10}}
   for k,q in ipairs(crown) do
    local t,len,lift,R=table.unpack(q)
    local a=trunk(t)
    local b=-round(t*H)
    local dx=round(side*len*(.74+abs(wind)/115))
    local u,v=a+dx,b+lift
    local m1,m2=a+round(dx*.4),b+3
    twig(a,b+1,m1,m2+1,C.ink)
    twig(a,b,m1,m2,C.soil_warm)
    twig(m1,m2,u,v-2,C.ink)
    twig(m1,m2,m1+side*6,m2-5,C.soil_dark)
    if R>0 then
     for i=0,2 do
      local px=round(u-i*dx*.24)
      local py=v-4+(i%2==0 and 1 or -1)
      tuft(px,py,R-i,4,3.98+t*.4,k)
      tuft(px-2,py-3,R*.67,3,4.66+t*.67,k)
     end
    end
   end
   tuft(trunk(1),-H-3,9,4,5.5,9)
  elseif kind>2 then
   local size=H*.34
   for i=1,7 do
    local u=round(wind*.55+cos(2.4*i)*size*(i<7 and .6 or 0))
    local v=round(-H*.65+sin(2.4*i)*size*.61-(i==7 and size*.72 or 0))
    tuft(u,v,size*.62,size*.71,3.7+(i==7 and 1 or 0),i)
   end
  else
   local branches=H>15 and 7 or 5
   local width=hero and .42 or .30
   local low=hero and .34 or .15
   for i=1,branches do
    local t=low+(.95-low)*(i-1)/branches
    local side=(i%2==0 and 1 or -1)
    local u,v=trunk(t),-round(t*H)
    local length=H*width*(1.03-.7*t)*(.86+.29*hash(x-i,z))
    local reach=side*length+wind*.25
    local endx=u+round(reach)
    local endy=v+round((seed*.042+.018)*H+abs(reach)*.13)
    local forkx=round(u+reach*.38)
    local forky=endy+round(H*.055)
    twig(u,v,forkx,forky,C.soil_deep)
    twig(forkx,forky,endx,endy,C.ink)
    if H>45 then twig(u,v+1,forkx,forky+1,C.soil_dark) end
    if not hero or i>1 then
     local R=max(2.1,H*(.113+.022*hash(i+x,z)))
     tuft(endx,endy-1,R,R*.64,3.6+.65*t,i)
     tuft(forkx,endy-2,R*1.3,R*.93,3.28+.91*t,i)
     if H>20 then tuft(forkx+round(reach*.32),endy-round(R*.67),R*.91,R*.73,4.36+.55*t,i) end
    end
   end
   tuft(trunk(1),-H+1,H*.14,H*.12,5,99)
   tuft(trunk(.95)+round(.14*wind),-H-1,H*.102,H*.095,5.32,17)
  end
 end
 print("Tree clusters",#S)
end
