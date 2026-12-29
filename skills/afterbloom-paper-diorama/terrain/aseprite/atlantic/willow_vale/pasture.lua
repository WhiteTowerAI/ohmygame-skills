-- Willow Vale. Light tracks the actual hillside. Field seams and the
-- moist fringe meander in world space so they survive the camera turn.
local pasture
do
  local grass={C.jungle_deep,C.pine_shade,C.pine_mid,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
  local wheat={C.soil_dark,C.soil_warm,C.ochre_mid,C.ochre_mid,C.ochre_light,C.delta_sand,C.emit_core,C.plaster_mid}
  local marsh={C.jungle_deep,C.pine_deep,C.jungle_shade,C.jungle_moss,C.pine_mid,C.jungle_mid,C.grass_mid,C.grass_sun}
  local function patch(x,z,u,v,a,b,s)
    local i,j=x-u,z-v
    return ((i+j*s)/a)^2+((j-i*s*.43)/b)^2
  end
  function pasture(u,v,px,py,h,lit,steep,ny,water,cloud,brush,dither,old)
    local x,z=u-307,v-115
    if math.abs(x)>20 or math.abs(z)>22 or water<.09 then return old end
    local tuft=fastNoise2D(u*1.36,v*1.4,578)-.5
    local fine=fastNoise2D(u*5,v*5,679)-.5
    local gravel=fastHash100(floor((x-z)*5),floor((x+z)*6),17)*.01-.5
    local outer=max((math.abs(x)-13)/6,(math.abs(z)-14)/7)
    if outer>.37+.36*(brush-.5)+.5*tuft+.32*fine then return old end
    local seam=.2*sin(x*.81+z*.48)+.13*sin(z*1.1)+tuft*.34
    local sun=4.61+(lit-.8)*16.8
    local roll=min(1,max(0,(h-1)*2.6))
    local slope=min(1,steep*22)
    local fold=h+.18*sin(z*.67)+.12*sin(x*1.3+z*.4)+tuft*.39
    local grain=.62*fine+.3*gravel+.13*dither
    local t=sun+.75*(cloud-.5)+.86*(brush-.5)+.62*tuft+grain
    t=t+roll*((min(1,max(0,(fold-1.3)/2.7))-.4)*3.19-.63*slope+.48)
    t=t-1.11*max(0,1-math.abs(fold-1.53)*2)*slope+.82*max(0,1-math.abs(fold-3.27)*3)
    local sel=grass
    local swale=water+tuft*.44+seam*.27
    -- Curved vine rows follow the shoulders. A retaining wall appears
    -- below each platform, with grass between individual raised blocks.
    local hay=min(patch(x,z,-11.2,-7.6,3.52,2.8,.4),patch(x,z,13.6,-4,2.36,4.3,-.3),
                  patch(x,z,-12.9,4.7,3.04,1.57,-.19))+seam*.52+fine*.14
    local vines=min(patch(x,z,-5.6,7.7,6.1,3.1,-.34),patch(x,z,-.5,-10.1,2.32,3.91,.17),
                    patch(x,z,14.5,7,2.85,4.34,.2))
    local lip=fold+.13*seam+.04*grain
    local apron= (x<0 and z>3.14 and z<11.6) or (x>10.4 and z>3.5) or (x< -4 and z< -4.5 and x> -11)
    local shelf=(lip+.23)%1.65
    if swale<.78+min(.31,math.abs(z)*.044) then
      sel=marsh
      t=t+.55*tuft+.6*sin(water*8+seam*2)
    elseif apron and shelf<.24 and h>1.18 and slope>.29 and ny<.12 and (z>0 or x< -6.4) then
      local block=fastHash100(floor((x+z)*2.34),floor((x-z)*2.1),61)
      if shelf>.168 then return sun>4 and C.stone_light or C.stone_mid end
      if block<27 then return C.slate_mid end
      return sun>4 and C.stone_shade or C.slate_dark
    elseif vines+seam*.48+grain*.12<1 and h>1.21 then
      local row= (z*.88+.31*x+.063*(x+5)^2+.27*h+.21*sin(x*.44+z*.11)+grain*.12)%1
      local tufted=fastNoise2D(u*2.1,v*3.6,999)
      local leaf=fastHash100(floor(u*4+v),floor(v*5),211)
      local bond=fastNoise2D(u*4.4,v*3.7,207)
      if row<.09+tufted*.16 then
        return t>5.05 and C.ochre_light or C.soil_warm
      elseif row<.37 then
        return t>5.1 and C.pine_mid or C.pine_shade
      elseif row<.77+tufted*.14 then
        if leaf<10 and bond>.47 then return C.jungle_deep end
        t=t+tufted+grain*2.11-1.2+.86*(bond-.5)
      else t=t+.57+.37*tufted end
    elseif hay<1 then
      sel=wheat
      t=t+.45*sin(26*(x*.45+z+.24*h+seam*.25))+.62*grain
    elseif hay<1.12 or vines<1.07 then t=t-1.25
    elseif slope>.32 and roll>.26 then
      local ledge=fold-2.4+.32*seam+.18*grain
      local stone=fastNoise2D(x*.72+2,z*.67-2,93)
      if stone>.43 and ledge>0 and ledge<.67*stone and ny<.19 then
        if ledge>.48*stone then return sun>4 and C.stone_light or C.stone_mid end
        return t>4 and C.stone_shade or C.slate_dark
      end
    end
    -- Paired blades, buttercup heads and grass seed on broken banks.
    local i,j=floor(px/6),floor(py/4)
    local seed=fastHash100(i,j,197)
    if seed<12 and fine+tuft>-.15 then
      local a,b=px%6,py%4
      if b==2 and a>=1 and a<=4 then t=t-1.4 end
      if (b==1 and a>=2 and a<=3) or (b==0 and a==3 and seed<4) then
        if seed<2 and sel==grass then return C.ochre_light end
        t=t+1.86
      end
    end
    return sel[max(1,min(8,floor(t+.55)))]
  end
end
