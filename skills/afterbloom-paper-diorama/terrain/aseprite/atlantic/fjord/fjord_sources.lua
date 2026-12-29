-- Only this face of the north ridge exposes the two upper runs.
-- Each row is anchored to the start of its existing free fall.
-- Small offsets in the scarp tuck the water beneath the near bank.
local channels={
 [-15]={
  -- Meltwater below the broad saddle slows across a shelf, then spills.
  top=-27,
  rows={
   {-24,"sswwwwss"},
   {-25,"sswwwwwwwsi"},
   {-26,"ssssswwwssii"},
   {-26,"lsssiissiiig"},
   {-25,"liigggggggr"},
   {-24,"rmddgggdr"},
   {-24,"rmdbbbddr"},
   {-24,"rrdtccbgdm"},
   {-23,"rmbbctbgddr"},
   {-22,"rmbccctbgdr"},
   {-20,"rggbbctbgdr"},
   {-18,"mrrdbbtbbgdr"},
   {-17,"lrrgdgbccbgdrr"},
   {-17,"mlmrrdgtctbggdr"},
   {-21,"lmrrmmrrddbtcgggddrr"},
   {-23,"mmrlmmrddgggbcttbbggddrr"},
   {-26,"mmllrrggdbbbbbtcctbbbbbbggdr"},
   {-27,"lllrrddgbbbtttttttttttttbbbgggrm"},
   {-26,"llmgdgbbbtttbbbttccctttttttbbgdr"},
   {-25,"mrrddbbbbbbbbbbttttttttttcttggr"},
   {-24,"rrmrrgggbbbbbttttttttcccttbggr"},
   {-22,"mlllmrrddggggggbbbbttccctbggr"},
   {-21,"mmlllmmmrrggrddggbtttccctbgdr"},
   {-17,"rrrmmlmrrrddgbttttcccctbgdr"},
   {-15,"grrrggrrmmrrdgtttcccttbgdr"},
   {-12,"rrgggrrgddgbttcccctttbgdr"},
   {-8, "rrgddgbttcccccttbgdr"},
   {-6, "rgdbtccccctbgdr"},
   {-5, "ggdbtccctbgdr"},
   {-4, "ggddgggggdr"},
   {-3, "rrrddgggdr"},
   {-1, "rrrgggr"}
  }
 },
 [9]={
  -- A narrow rill threads behind a projecting rib on the shaded face.
  top=-48,
  rows={
   {-34,"sswsss"},
   {-35,"ssswssii"},
   {-35,"llsssssiii"},
   {-36,"mlsiiissiiig"},
   {-36,"llsssiiggggrr"},
   {-36,"msiigggggdrr"},
   {-35,"liggdbbggr"},
   {-35,"lrgdbtbggr"},
   {-35,"mggbtcbggr"},
   {-34,"gggbctbdr"},
   {-34,"rrgbctbgggr"},
   {-33,"rrggbtcbggdr"},
   {-32,"mrgggbctbbggr"},
   {-30,"rggddgbctbbggr"},
   {-30,"rrrggdgbbtcbggr"},
   {-28,"mmrrrgggbctbgdr"},
   {-27,"mllmrrgdbtcbggr"},
   {-25,"mllmrrgbbtbgggr"},
   {-26,"rrmlrrgbctbdggr"},
   {-26,"rmlmrdgbtcbddrr"},
   {-27,"rlmrrdgbtcbdrr"},
   {-28,"lmrrdgbbtcbdrr"},
   {-28,"llrddgbttcbdgr"},
   {-28,"rrrddgbcttbggr"},
   {-27,"mrrdggbtcbggdr"},
   {-26,"mlmrrdgbttbgdr"},
   {-25,"mmrrrddgbtbggr"},
   {-23,"rrrddgbbtbgdr"},
   {-21,"rdggbtbgdr"},
   {-20,"rggbtctbgdr"},
   {-19,"rrgbtcbbgdr"},
   {-18,"rrgbtcbgdr"},
   {-18,"rggbtcbdrr"},
   {-18,"rggbctbdrl"},
   {-18,"rgdbccbgdrm"},
   {-18,"rdggcttbbgdr"},
   {-17,"rddggtcttbbgdr"},
   {-16,"mrrrdggbttctbgdr"},
   {-15,"lmrrrggggbtccbgdr"},
   {-14,"mllmrrrdggbctbggdr"},
   {-13,"rmlmmrrddgbctbgdr"},
   {-12,"rrmllrrdgbbctbgdr"},
   {-11,"rrggmrdgbttttbgdr"},
   {-10,"rggggrggbcttbbgdr"},
   {-9, "rrggdggbttctbgdr"},
   {-7, "mrrgdbbtccctbgdr"},
   {-6, "rrrdbttcctbgdr"},
   {-5, "rrgbttcccbgdr"},
   {-4, "rgbtccctbgr"},
   {-3, "rrggbbggdr"},
   {-1, "rrggggdr"}
  }
 }
}
return function(C,course,x,y,fr,dot,bx,by)
 local spec=channels[course]
 if not spec then return false end
 if fr==0 then print("SOURCE",course,x-bx,y-by) end
 local colors={
  s=C.stone_sun,w=C.paper_ivory,i=C.steel_light,
  l=C.stone_mid,m=C.stone_shade,r=C.steel_mid,
  d=C.coal_mid,g=C.steel_dark,b=C.window_glass,
  t=C.glass_tint,c=C.crystal_hi
 }
 for row,line in ipairs(spec.rows) do
  local v=spec.top+row-1
  for j=1,#line[2] do
   local u=line[1]+j-1
   local k=line[2]:sub(j,j)
   local color=assert(colors[k])
   -- Two moving bands with different travel times over the shallows.
   -- The wet stone stays fixed, including across the loop boundary.
   local phase=(v*2+u+course-fr*(course<0 and 2 or 1))%24
   if k=="t" and phase<5 then color=C.crystal_hi end
   if k=="c" then
    if phase<4 then color=C.water_foam
    elseif phase>14 then color=C.steel_light end
   end
   if k=="b" and phase<3 and v>-12 then color=C.glass_tint end
   if course<0 and v>=-10 and v<=-6 and k=="t" then
    local crest=(u+fr//3)%11
    color=crest<3 and C.crystal_hi or crest<6 and C.water_mid or C.glass_tint
   end
   dot(1,x+u,y+v,color)
  end
 end
 return true
end
