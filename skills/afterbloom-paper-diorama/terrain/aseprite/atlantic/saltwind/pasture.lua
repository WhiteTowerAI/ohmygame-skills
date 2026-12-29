-- The sea-facing face is aeolian sand. A low grass ribbon covers the
-- crests, breaking apart into tongues of reeds inside the sheltered bay.
local pasture,tidalBed,tidalBank
do
 local sand={C.soil_warm,C.delta_shade,C.ochre_mid,C.ochre_light,C.delta_sand,C.plaster_mid,C.stone_crown,C.plaster_sun,C.paper_edge}
 local green={C.jungle_deep,C.pine_shade,C.pine_mid,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
 local marsh={C.pine_deep,C.jungle_shade,C.jungle_moss,C.pine_mid,C.jungle_mid,C.grass_mid,C.jungle_sun,C.grass_sun}
 local function north(x,z)
  return z+.6*math.sin(.6*x)+.36*math.cos(.73*x+.21*z)
 end
 local function windward(x,z)
  local ridge=-2.38+.051*x+.072*(x+3.6)^2
  return north(x,z)<math.min(ridge,4+.77*sin(.86*x))
 end
 function tidalBed(u,v,px,py,r,ru,old)
  local x,z=u-201,v-105
  if x< -20 or x>21 or z< -14 or z>13 then return old end
  local d=-min(r,ru)
  local fleck=fastNoise2D(2.82*u,3.75*v,143)-.5
  local bar=fastNoise2D(.51*u,1.11*v,145)-.5
  local wave=.13*sin(2.43*x+1.6*z+2*bar)
  d=d+fleck*.24+wave+bar*.64
  if d>1.86 or x < -18.1 or x>20.6 or z< -11.4 or z>11 then return old end
  local w=windward(x,z)
  if d<.14 then return w and C.delta_sand or C.delta_shade end
  if w then
   if d<.31 then return C.water_foam end
   if d<.61 then return C.water_bright end
   if d<1.04 then return C.water_sun end
   if d<1.44+.14*sin(.7*x) then return C.water_mid end
   return C.water_deep
  end
  if d<.32 then return C.jungle_moss end
  if d<.79 then return C.copper_patina end
  if d<1.09 then return C.water_bright end
  if d<1.32+.32*bar then return C.water_sun end
  if d<1.62+.16*sin(x*.5-z*.22) then return C.water_mid end
  return C.water_deep
 end
 function tidalBank(u,v,d,old)
  local x,z=u-201,v-105
  if x< -18 or x>20 or z< -12 or z>11 then return old end
  if windward(x,z) then
   return d<2 and C.delta_shade or d<4 and C.ochre_light or C.delta_sand
  end
  return d<2 and C.pine_deep or d<4 and C.jungle_moss or C.grass_ao
 end
 function pasture(u,v,px,py,h,lit,steep,ny,water,cloud,brush,dither,old)
  local x,z=u-201,v-105
  if x< -18 or x>20 or z< -12 or z>12 then return old end
  local soft=fastNoise2D(x*.43+11,z*.61,34)-.5
  local tuft=fastNoise2D(x*1.68,z*1.58,56)-.5
  local grain=fastNoise2D(x*5.3,z*5.5,147)-.5
  local grit=fastHash100(floor((u-v)*5),floor((u+v)*6),85)*.01-.5
  local sun=(lit-.8)*12.4
  local ripple=sin(.7*x+.31*z+2*soft)*.27+.2*tuft
  local strand=water+.22*ripple+.16*tuft
  local sea=windward(x,z)
  local lee=north(x,z)-soft*1.8-tuft*.45
  if z>9.2+soft*4+tuft*1.2 and water>1.7 then return old end
  local line=min(3.3,-1.44+.061*(x+2)^2)+.88*soft+.57*tuft
  local dune=lee<line or (h>1.39 and x< -10)
  local wrack=lee-line
  local crest=math.abs(h-2.38-.45*sin(x*.73)-.15*math.cos(z*1.6))
  -- Keep the faces broad. The slight contour beneath a crest is a
  -- physical change in elevation, interrupted by sheltered patches.
  local sel,t
  local grain2=.14*grain+.09*grit+.04*dither
  if dune then
   sel=sand
   t=5.23+sun*1.28+.62*soft+.19*(h-1)+grain2
   if strand<.24 then t=t-1.55 elseif strand<.82 then t=t-.79 end
   if h>1.1 then
    local bank=crest+.09*tuft
    if bank<.23 then t=t+.73 end
    if sun<-.44 then t=t-.39 end
    local fold=math.sin(.88*x+.74*z+.24*soft)+.13*tuft
    if fold>.36 then t=t+.28 elseif fold<-.70 then t=t-.14 end
   end
   if x<9 and strand>.98 and (soft+.36*tuft+.12*grain+.10*(h-1))>.38 then
    sel=green
    t=6.15+sun*.92+tuft*.73+grain2
   end
  else
   sel=marsh
   t=4.68+sun+1.57*soft+.77*tuft+grain2
   if strand<.39 then t=t-1.39 elseif strand<.98 then t=t-.64 end
   if strand>1.6 and z>5 then sel=green;t=t+.34 end
  end
  return sel[max(1,min(#sel,floor(t+.5)))]
 end
end
