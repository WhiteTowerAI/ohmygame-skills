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
local function plant(x,z,H,kind,habit,h)
 if m.picks and not m.inside(x,z) then return end
 local u,v=m.turn(x,z,m.rot)
 local col,row=m.px+u,m.py+v*.5
 if col< -38 or col>m.W+38 or row-h< -16 or row-h>m.H+H+6 then return end
 local level=m.R.fall(m.R.axes(x,z))
 S[#S+1]={col,round(row-h),v,x,z,H,round(5*hash(z,x)),kind,habit,round(row+h-2*level)}
end
for iz=-106,106 do
 for ix=-106,106 do
  local x=ix*9+round(hash(iz,ix)*4)
  local z=iz*9+round(hash(ix,iz+49)*4)
  local h,d,f=m.point(x,z)
  if d>0 and h>0 then
   local q=hash(x+37,z)
   local patch=noise(x/38,z/44)+noise(x/17,z/18)*.51
   local dx=m.point(x+5,z)-m.point(x-5,z)
   local dy=m.point(x,z+5)-m.point(x,z-5)
   local grade=math.sqrt(dx*dx+dy*dy)
   if d>10 and grade<10 and h<119 and f+patch*.41+.22*q>.53 then
    local n=round((11+f*11+5*q+patch*2)*math.min(1,.36+d/57))
    local k=hash(x,z)>.62 and 4 or (q>.12 and 2 or 1)
    if q<-.95 and patch>.51 then k=3 end
    plant(x,z,max(n,7),k,"wood",h)
   elseif d>=3 and grade<12 and h<111 and q>.42 then
    plant(x,z,round(3+q*2),4,"brush",h)
   elseif d<12 and h<48 and q<-.47 then
    plant(x,z,round(2-q*2),1,"rock",h)
   end
  end
 end
end
 table.sort(S,function(a,b) if a[3]==b[3] then return a[1]<b[1] end return a[3]<b[3] end)
 local normal=m.L.packNormal(-.17,.81,.55)
 local bark=m.L.packNormal(-.33,.39,.79)
 local shadow={[C.jungle_sun]=C.jungle_moss,[C.steel_mid]=C.steel_dark,[C.window_glass]=C.coal_mid,[C.jungle_hi]=C.pine_mid,[C.grass_sun]=C.grass_shade,[C.grass_tip]=C.grass_mid,[C.jungle_mid]=C.jungle_deep,[C.delta_shade]=C.soil_warm,[C.stone_light]=C.stone_shade,[C.stone_mid]=C.slate_mid,[C.stone_sun]=C.stone_mid,[C.stone_shade]=C.slate_dark,[C.slate_light]=C.slate_dark,[C.slate_mid]=C.steel_dark,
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
  if hero=="rock" then
   twig(-H,0,H,0,C.coal_deep)
   for i=1,H do
    twig(-H+i//2,-i,H-i,-i,i==H and C.stone_light or i>1 and C.slate_light or C.steel_dark)
   end
  elseif hero=="brush" then
   for i=-2,2 do
    local v=round(-H*(.7+.27*hash(i+x,z)))
    twig(i,0,i*2,v,i%2==0 and C.grass_ao or C.pine_shade)
    twig(i*2,v,i*2+1,v,seed>.65 and C.ochre_light or C.grass_mid)
   end
  else
   local lean=round(wind*.59)
   local root=round(H*.57)
   twig(0,1,lean,-root,C.ink)
   twig(-1,0,lean-1,-root,C.soil_warm)
   local a=round(H*.41)
   twig(0,-root//2,-a,-root,C.ink)
   twig(0,-root//2,a,-root-1,C.ink)
   local k=H*.31
   tuft(lean,-root,k*1.65,k*1.15,3.45,1)
   tuft(lean-a,-root-1,k,k*.79,4.03,2)
   tuft(lean+a,-root+1,k*1.1,k*.88,3.63,3)
   tuft(lean+round(seed*k*.6),-round(.82*H),k*1.25,k*.92,4.6,4)
   if H>17 then
    tuft(lean-round(k*.7),-round(.8*H),k*.69,k*.58,4.92,5)
    tuft(lean+round(k*.77),-round(.73*H),k*.55,k*.49,4.56,6)
   end
  end
 end
 print("Andean thickets",#S)
end
