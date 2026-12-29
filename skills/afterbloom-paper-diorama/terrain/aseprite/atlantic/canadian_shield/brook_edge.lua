-- The Shield's south-east skirt above Alder Brook, in survey space.
-- Leave the numbered lake survey and the original four paintings intact.
return function(C,noise,hash,curve,mix,atlas)
 local floor,min,max,abs=math.floor,math.min,math.max,math.abs
 local turf={C.pine_deep,C.pine_shade,C.pine_mid,C.grass_ao,C.grass_shade,
             C.grass_mid,C.grass_sun,C.grass_tip}
 local ledge={C.jungle_deep,C.slate_dark,C.slate_mid,C.stone_mortar,
              C.stone_shade,C.stone_mid,C.stone_light}
 local edge={}
 local function weight(x,z)
  if z<690 or x< -695 then return 0 end
  return curve((z-690)/112)*curve((x+695)/265)
 end
 -- A saddle below each stand carries a finger of trees towards the river.
 -- Let the meadow reach higher between them.
 local function contour(x,z)
  return 43*noise(x/111,z/152)+19*noise(x/45,z/55)+5*noise(x/19,z/21)
 end
 function edge.slope(x,z,h,d)
  local w=weight(x,z)
  if w==0 or d<=0 then return h end
  local r=atlas.distance(x,z)
  local c=contour(x,z)
  local t=curve((r-734+c*.84)/(236-c*.16))
  local foothill=4+5*noise(x/68,z/59)+2*noise(x/27,z/25)
  local s=(1-t)*(1-t*.44)
  local ridge=curve((r-780)/70)*curve((967-r)/84)
  local rock=ridge*(7*noise(x/68,z/57)+4*noise(x/34,z/17))
  local shelf=max(1.5,4+(h-4)*s+rock+foothill*ridge*.68)
  return mix(h,min(h,shelf),w*curve((d-10)/32))
 end
 function edge.crown(x,z,h)
  local w=weight(x,z)
  if w==0 then return h end
  local r=atlas.distance(x,z)
  local gap=curve((r+contour(x,z)*1.34-794)/177)*w
  local grove=noise(x/53,z/46)*.39+noise(x/22,z/22)*.12
  local keep=1-gap*(1.03+grove)
  if r>960 then keep=keep*mix(1,curve((985-r)/25),w) end
  if .5+.5*hash(x-52,z+39)>keep then return nil end
  return max(5,floor(h*(1-.27*gap)+.5))
 end
 function edge.color(x,z,h,d,lum,top,original)
  local w=weight(x,z)
  if w==0 or d<4 then return original end
  local r=atlas.distance(x,z)
  local c=contour(x,z)
  local apron=w*curve((r-747+c*.65)/97)*curve((d-4)/16)
  local chalk=noise(x/6,z/5)*.38+hash(x//3,z//3)*.11
  if apron<1 and noise(x/11,z/17)*.24+.51+chalk*.38>apron then return original end
  local low=curve((r-848+c*.68)/133)
  local swath=noise(x/65,z/46)*.61+noise(x/29,z/24)*.38
  local grain=noise(x/13,z/11)*.35+chalk*.84
  local lip=noise((x+z*.33)/49,(z-x*.22)/15)+swath*.28+grain*.38
  if lip>.49+.82*low or (not top and lip>.26+.9*low) then
   local k=floor(3.15+lum*1.6+grain+(top and 1.03 or -.81))
   return ledge[min(7,max(1,k))]
  end
  local value=4.02+2.72*low+swath*1.28+grain+(lum-.57)*(2.2-low)
  if not top then value=value-.69*(1-low) end
  return turf[min(8,max(1,floor(value+.32)))]
 end
 return edge
end
