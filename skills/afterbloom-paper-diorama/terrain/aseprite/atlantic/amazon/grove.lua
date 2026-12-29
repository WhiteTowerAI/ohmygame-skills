return function(m)
 local C,noise,hash=m.C,m.noise,m.hash
 local min,max,abs,floor,sin,cos=math.min,math.max,math.abs,math.floor,math.sin,math.cos
 local function round(t) return floor(t+.5) end
 local needles={
  {C.night_deep,C.jungle_deep,C.pine_deep,C.pine_shade,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun},
  {C.night_indigo,C.jungle_deep,C.jungle_shade,C.jungle_moss,C.jungle_mid,C.jungle_sun,C.jungle_hi,C.grass_tip},
  {C.jungle_deep,C.pine_deep,C.terra_deep,C.brick_warm,C.terra_mid,C.terra_sun,C.koi_coral,C.emit_gold},
  {C.pine_deep,C.pine_shade,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip,C.emit_core}}
local S={}
local function plant(x,z,H,kind,habit,h,bend)
 if m.picks and not m.inside(x,z) then return end
 local u,v=m.turn(x,z,m.rot)
 local col,row=m.px+u,m.py+v*.5
 if col< -68 or col>m.W+68 or row-h< -16 or row-h>m.H+H+8 then return end
 S[#S+1]={col,round(row-h),v,x,z,H,bend,kind,habit,round(row+h)}
end
for iz=-95,95 do for ix=-95,95 do
 local x=ix*10+round(hash(iz,ix)*5)
 local z=iz*10+round(hash(ix,iz+47)*5)
 local h,d,f=m.point(x,z)
 local t=hash(x+69,z-31)
 local n=noise(x/44,z/57)+.34*noise(x/18,z/21)
 local bend=round(6*hash(z+4,x))
 if d>0 and f<1.05 then
  if d>8 and (t>-.32 or n>.44) then
   local hgt=round((21+7*n+9*hash(x,z))*(.47+.64*math.min(1,d/32)))
   local hue=noise(x/55,z/64)+.47*t
   local k=hue<-.1 and 1 or hue>.49 and 4 or 2
   if d>10 and t>.978 and n>-.24 then k=3 end
   if t>.84 and d<33 then
    plant(x,z,hgt+27,k,"palm",h,bend*2)
   elseif t<-.34 and d>25 and n>.52 then
    plant(x,z,hgt+15,1,"giant",h,bend)
   else
    plant(x,z,max(12,hgt),k,"wood",h,bend)
   end
  elseif d<12 and t>-.34 then plant(x,z,round(7+t*3),2,"rush",h,0)
  else plant(x,z,round(9+4*n),1,"bush",h,bend) end
 elseif d< -5 and d> -39 and t>.23 and n>.21 then
  plant(x,z,round(4+2.1*t),4,"lily",0,0)
 elseif d> -10 and d< -2 and n<-.64 and t>.55 then
  plant(x,z,round(13+8*hash(x,z)),1,"root",0,bend)
 end
end end
 table.sort(S,function(a,b) if a[3]==b[3] then return a[1]<b[1] end return a[3]<b[3] end)
 local normal=m.L.packNormal(-.17,.81,.55)
 local bark=m.L.packNormal(-.33,.39,.79)
 local shadow={[C.jungle_sun]=C.jungle_moss,[C.jungle_hi]=C.pine_shade,[C.jungle_shade]=C.jungle_deep,[C.grass_sun]=C.grass_shade,[C.grass_tip]=C.grass_mid,[C.jungle_mid]=C.jungle_deep,[C.delta_shade]=C.soil_warm,[C.stone_light]=C.stone_shade,[C.stone_mid]=C.slate_mid,[C.stone_sun]=C.stone_mid,[C.stone_shade]=C.slate_dark,[C.slate_light]=C.slate_dark,[C.slate_mid]=C.steel_dark,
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
   if hero~="lily" and mirror>=0 and mirror<m.H and m.wet:getPixel(col,mirror)~=0 then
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
  if hero=="lily" then
   local function pad(cx,cy,r)
    local v=max(1,round(r*.49))
    for j=-v,v do for i=-r,r do
     local edge=(i/r)^2+(j/v)^2
     if edge<=1 and not (i>r*.12 and j==0 and r>3) then
      local c=edge>.66 and (j>0 and C.pine_shade or C.grass_sun) or j<0 and C.grass_mid or C.grass_shade
      mark(cx+i,cy+j+1,C.jungle_deep)
      mark(cx+i,cy+j,c)
     end
    end end
   end
   pad(0,0,H)
   pad(-H-3,2,H-2)
   if seed>.34 then
    pad(H-1,-5,3)
    twig(-2,-2,2,-2,C.sakura_mid)
    twig(-1,-3,1,-3,C.paper_ivory)
    twig(0,-3,0,-4,C.emit_core)
   end
  elseif hero=="root" then
   local u=round(6*seed)
   twig(0,1,u,-H,C.ink)
   twig(-1,0,u-1,-H+1,C.soil_warm)
   twig(0,0,round(-u*.7),1,C.pine_deep)
   twig(round(u*.48),-H//2,u+round(5*hash(x-31,z)),-H+2,C.soil_dark)
   if seed>.08 then tuft(u,-H,4,3,4.1,1) end
   if seed<-.33 then twig(u,-H,u-4,-H-3,C.ink_sepia) end
  elseif hero=="palm" then
   local prev=0
   for i=1,H do
    local u=round(wind*(i/H)^1.67)
    twig(prev,1-i,u,-i,C.soil_deep)
    twig(prev-1,1-i,u-1,-i,i%4==0 and C.soil_warm or C.timber_warm)
    prev=u
   end
   for k=1,11 do
    local angle=k*.571+seed+.09
    local reach=H*(.39+.11*hash(k+x,z))
    for j=0,17 do
     local t=j/17
     local u=wind+round(cos(angle)*reach*t)
     local v=round(-H+reach*(.48*sin(angle)*t+.67*t*t-.56*t))
     local fall=round((1.8+1.3*sin(angle*4))*(1-t*t)+1)
     if j%4~=2 then
      twig(u,v,u+round(cos(angle)*2),v+fall,k%2==0 and C.pine_deep or C.pine_shade)
     end
     twig(u,v,u+1,v,sin(angle)<-.12 and C.grass_sun or C.pine_sun)
    end
   end
  elseif hero=="rush" then
   for i=-3,3 do
    local t=round(H*(.66+hash(i+x,z)*.36))
    twig(i,0,2*i,-t,C.pine_shade)
    twig(i+1,0,2*i+1,-t+1,i%3==0 and C.grass_sun or C.jungle_sun)
   end
  elseif hero=="bush" then
   tuft(0,-round(H*.55),H,H*.58,3.9,1)
   tuft(3,-H,H*.72,H*.47,4.73,2)
  else
   local b=round(wind*.82)
   local root=round(H*.62)
   local a=round(H*(hero=="giant" and .51 or .43))
   for i=-1,1 do
    local t=round(i*H*.15)
    twig(t,1,0,-round(H*.28),i<=0 and C.soil_dark or C.ink)
    if i==0 then twig(t-1,0,-1,-round(H*.24),C.soil_warm) end
   end
   twig(0,0,b,-root,C.ink)
   twig(-1,0,b-1,-root,C.timber_warm)
   twig(1,0,b+1,-root,C.soil_dark)
   for i=-1,1,2 do twig(0,-root//2,b+i*a,-root,C.ink) end
   if hero~="root" then
    local k=H*(hero=="giant" and .41 or .34)
    tuft(b,-root,k*1.61,k,2.99,1)
    tuft(b-a,-root-2,k*1.13,k*.89,3.82,2)
    tuft(b+a,-root+1,k*1.07,k*.83,3.6,3)
    tuft(b+round(seed*k*.6),-round(.84*H),k*1.28,k*.91,4.49,4)
    tuft(b-round(k*.76),-round(.78*H),k*.9,k*.72,4.78,5)
    if H>25 then
     tuft(b+round(k*.81),-round(.8*H),k*.68,k*.49,4.91,6)
     for j=1,3 do
      local u=b+round(a*hash(j+x,z))
      local length=round(H*(.21+hash(j+x,z+8)*.13))
      twig(u,-root+3,u,-root+length,C.pine_shade)
      if j==2 then twig(u+1,-root+4,u+1,-root+length-2,C.jungle_moss) end
     end
    end
   end
  end
 end
 print("Flooded forest groups",#S)
end
