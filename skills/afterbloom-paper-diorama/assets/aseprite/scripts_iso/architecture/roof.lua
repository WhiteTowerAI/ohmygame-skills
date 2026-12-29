-- A roof is one continuous height field. Fill the intervals in a screen
-- column, including the valleys of asymmetrical and folded roofs. Ribs,
-- joints and reflected strips use distances along each pitch.
return function(S,p,shape,rise,skin)
  local a,b,A,B=p.a,p.b,p.A,p.B
  local C,L,dot=S.C,S.L,S.dot
  local glass=skin=="glass"
  local clay=skin=="tile"
  local copper=skin=="copper"
  local standing=skin=="zinc"
  local over=math.min(S.id=="hospital" and 1 or 2,a,b,S.W-A,S.H-B)
  local x0,y0,x1,y1=a-over,b-over,A+over,B+over
  if shape=="vault" then y0=b end
  local function profile(t,r,n)
    if shape=="shed" then return 1-t/n end
    if shape=="sail" then return 1-(t/n)^1.6 end
    if shape=="salt" then return math.min(t/(n*.33),(n-t)/(n*.67)) end
    if shape=="monitor" then return t<n*0.55 and 1-t/n or .8-1.7*(t/n-.55) end
    if shape=="wing" then return math.abs(2*t/n-1)^1.5 end
    if shape=="barn" then return math.min(r*3.1/n,.67+r*.66/n) end
    if shape=="vault" then return 1-math.abs(2*t/n-1)^2.35 end
    return r*2/n
  end
  local function height(u,v)
    local rx,ry=math.min(u-x0,x1-u),math.min(v-y0,y1-v)
    if rx<0 or ry<0 then return p.h end
    local across=shape=="gable" or shape=="barn" or shape=="wing" or (shape=="hip" and rx<ry)
    local t,r,n
    if shape=="hip" then t,r,n=0,math.min(rx,ry),math.min(x1-x0,y1-y0)
    elseif across then t,r,n=u-x0,rx,x1-x0
    else t,r,n=v-y0,ry,y1-y0 end
    local h=math.floor(rise*profile(t,r,n)+.5)
    return p.h+2+h,across,r
  end
  local top,sun,side=S.up,S.sun,S.side
  local roofA,roofB=L.NORM_ROOF_SW,L.NORM_ROOF_SE
  local bars=L.packNormal(-.38,.77,.62)
  local sky=L.packNormal(-.10,.84,.54)
  local wood=skin=="cedar"
  local function shade(across,i,j,t,h)
    local m=across and roofB or roofA
    local seam=j%5
    if h==p.h+rise+2 and shape~="shed" and not glass and not copper then
      if shape=="barn" and not clay and not wood then
        return t<h and C.steel_dark or (i%6==0 and C.steel_dark or C.steel_mid),m
      end
      return clay and C.terra_sun or wood and C.ochre_light or C.steel_light,top
    end
    if glass then
      local light=(i+2*j)//4%6
      if i%6==0 then return across and C.coal_mid or C.steel_dark,m end
      if j%7==0 then return across and C.steel_dark or C.glass,m end
      if i%6==1 and t==h then return across and C.glass_tint or C.copper_hi,bars end
      if light==1 and j%7~=1 then return across and C.glass_tint or C.steel_light,sky end
      if light==2 then return across and C.glass or C.crystal_mid,m end
      return across and C.tunic_navy or (j%7==1 and C.glass or C.glass_tint),m
    end
    if clay then
      if i%3==0 then return across and C.terra_deep or (seam==0 and C.terra_shd or C.brick_warm),m end
      if i%3==1 and seam~=0 then return across and C.terra_mid or C.terra_sun,m end
      return across and C.brick_warm or (seam==0 and C.terra_shd or C.terra_mid),m
    end
    if standing or copper then
      if i%6==0 then return copper and C.jungle_deep or C.coal_mid,m end
      if i%6==1 then return copper and C.copper_patina or C.steel_mid,m end
      if copper then return across and C.jungle_shade or (i%6>=4 and C.jungle_mid or C.jungle_moss),m end
      return across and C.steel_dark or C.glass,m
    end
    local pos=i+(j//3%2)*3
    local t0=(pos//6+3*(j//3))%5
    if j%3==0 and pos%6~=0 and h==t then
      return wood and (across and C.slate_mid or C.slate_light) or (across and C.steel_dark or C.glass),m
    end
    if j%3==2 or (pos%6==0 and t0<3) then
      return wood and (across and C.ink_soft or C.slate_dark) or (across and C.night_indigo or C.coal_mid),m
    end
    if wood then return across and C.slate_dark or (t0==2 and C.slate_light or C.slate_mid),m end
    return across and C.coal_mid or (t0==1 and C.tunic_navy or C.steel_dark),m
  end
  local function verge(front,i,u,v)
    local z=height(u,v)
    local face=S.face(front,front and B or A)
    local n=front and sun or side
    for k=p.h+1,z-1 do
      local c=front and (S.east and C.stone_sun or C.plaster_mid) or C.stone_shade
      if S.era==3 and not S.east then c=front and C.brick_warm or C.canyon_deep end
      if glass then
        c=i%5==0 and C.steel_dark or k%7==2 and C.glass or (front and C.glass_tint or C.tunic_navy)
      end
      if k>=z-2 then c=front and C.stone_shade or C.slate_dark end
      face(i,k,c,n)
    end
  end
  for i=a,A do verge(true,i,i,B) end
  for i=b,B-1 do verge(false,i,A,i) end
  for u=x0,x1 do for v=y0,y1 do
    local z,across,r=height(u,v)
    -- At a steep return, the far rake projects beyond the end wall.
    -- Fill the underside to the neighbouring pitch at the same gable.
    if shape=="vault" and u==x1 and v<=b and v<y1 then
      local next_height=height(u,v+1)
      for j=z,next_height-1 do dot(u,v,j,C.steel_dark,side,nil,6) end
    end
    local i=across and v-y0 or u-x0
    local next_z=height(u+1,v+1)
    local edge=u==x1 or v==y1
    local endRow=math.max(p.h+1,next_z)
    if edge then endRow=z-2 end
    if shape=="vault" and u==x1 and v-y0<2 then endRow=z end
    for t=z,endRow,-1 do
      local c,m=shade(across,i,r,t,z)
      if edge and t<z then
        local f=v==y1
        m=f and sun or side
        if t==z-1 then
          c=f and (glass and C.copper_hi or C.stone_sun) or (glass and C.copper_mid or C.stone_light)
        else c=f and C.ink_soft or C.coal_mid end
      end
      dot(u,v,t,c,m,nil,8)
    end
  end end
  -- Pegged bargeboards and a little depth beneath the eaves.
  for _,f in ipairs({false,true}) do
    local face=S.face(f,f and B or A)
    local mi,ma=f and a or b,f and A or B
    for j=mi+2,ma-1,5 do
      local z=height(f and j or A, f and B or j)
      if z-p.h<4 then
        face(j,p.h-1,glass and C.copper_mid or f and C.timber_mid or C.slate_dark,nil,nil,5)
      end
    end
  end
end
