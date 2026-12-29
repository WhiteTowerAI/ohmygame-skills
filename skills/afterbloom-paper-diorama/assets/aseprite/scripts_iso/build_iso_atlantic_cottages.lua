-- Era I, 2x2 cottage, working from the same 80x80 frame and plot anchor.
local here = app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(app.fs.joinPath(here,"iso_bldg_lib.lua"))
local root,C=L.init()
local masters=app.fs.joinPath(root,"aseprite","iso")
local iso=app.fs.joinPath(root,"godot","assets","iso")
local x,y=40,42
local slate={C.night_indigo,C.tunic_navy,C.window_glass,C.stone_shade,C.stone_mid}
local function line(day,u,v,z,a,b,c,col,normal)
  local x1,y1=L.proj(x,y,u,v,z)
  local x2,y2=L.proj(x,y,a,b,c)
  L.line(day,x1,y1,x2,y2,col,normal or L.NORM_WALL_SW)
end
local function light(day,emit,u,v,z)
  local xx,yy=L.proj(x,y,u,v,z)
  L.rect(day,xx-1,yy-2,3,5,C.ink)
  L.vline(day,xx,yy-1,yy+1,C.emit_gold)
  L.px(day,xx,yy-2,C.timber_warm)
  L.vline(emit,xx,yy-1,yy+1,C.emit_gold)
end
local function bush(day,u,v,wide)
  local xx,yy=L.proj(x,y,u,v,2)
  L.drawFoliagePuff(day,xx,yy,wide,3,71+u,true)
  L.drawFoliagePuff(day,xx+2,yy+1,3,2,79+v,true)
end

local sun,shade,top=L.NORM_WALL_SW,L.NORM_WALL_SE,L.NORM_TOP
local function finish(s,d,e,n,key)
  L.addOuterOutline(d,C.ink)
  for py=0,79 do
    for px=0,79 do
      local col=L.getPx(d,px,py)
      if L.isOpaque(L.getPx(e,px,py)) and col~=C.glass and col~=C.water_foam and col~=C.tunic_navy and col~=C.glass_tint and col~=C.emit_gold then
        L.px(e,px,py,L.TRANSPARENT)
      end
    end
  end
  L.saveBuildingTriple(s,d,e,n,"bldg_cottage_"..key,masters,app.fs.joinPath(iso,"buildings"))
end
local function mark(d,u,v,z,col,norm)
  local a,b=L.proj(x,y,u,v,z)
  L.px(d,a,b,col)
  L.npxCol(a,b,norm or sun)
end
local function sash(d,e,u,v,z,side,w,h)
  for p=-1,w do
    for q=-1,h do
      local col
      if q==-1 then col=C.soil_dark
      elseif q==0 or q==h then col=side and C.stone_mid or C.paper_cream
      elseif p<0 or p==w then col=C.terra_deep
      elseif p==0 or p==w-1 then col=side and C.plaster_shd or C.stone_sun
      elseif q==h-1 then col=C.ink
      elseif p==w//2 or q==h//2 then col=side and C.stone_mortar or C.plaster_shd
      elseif q==h-2 then col=(p==1 or p==w//2+1) and C.water_foam or C.glass_tint
      elseif q==1 or q==h//2+1 then col=C.tunic_navy
      else col=C.glass end
      local a,b=u+(side and 0 or p),v+(side and p or 0)
      mark(d,a,b,z+q,col,side and shade or sun)
      if p>0 and p<w-1 and q>=1 and q<h-1 and q~=h//2 and p~=w//2 then
        local px,py=L.proj(x,y,a,b,z+q)
        L.px(e,px,py,q>h//2 and C.emit_core or C.emit_gold)
      end
    end
  end
end

-- Coastal clapboard. Full attic gable, framed dormer, raised and sheltered porch.
local function shore()
  local spr,d,e,n=L.newBuildingSprite(80,80)
  local function clap(lit)
    return function(pos,_,p,z)
      if z<5 then return L.plinthColor(pos,z,5,lit,17) end
      local worn=L.hash(pos//6,z//3,37)%7
      if z%3==0 then return lit and C.terra_deep or C.canyon_deep,0,-.13,.04 end
      if lit then
        if z<20 then return z%3==1 and C.brick_warm or C.terra_shd end
        return worn==0 and C.terra_sun or (z%3==1 and C.terra_mid or C.awning_red)
      end
      return z%3==1 and C.brick_warm or C.terra_deep
    end
  end
  L.paintWallSW(d,x,y,4,26,23,0,28,clap(true))
  L.paintWallSE(d,x,y,26,3,23,0,28,clap(false))
  L.paintGableSW(d,x,y,4,26,23,28,1.5,clap(true))
  for _,u in ipairs({4,25}) do
    line(d,u,23,4,u,23,28,C.paper_edge)
    line(d,u+1,23,4,u+1,23,28,C.stone_light)
  end
  line(d,26,3,4,26,3,28,C.stone_mid,shade)
  line(d,26,4,4,26,4,28,C.stone_shade,shade)
  -- Porch doors face the road. Leave a clear run between the pickets.
  -- Framed bottle-green entrance with two fanlight panes and a brass latch.
  for u=9,16 do
    for z=4,16 do
      local c=C.pine_deep
      if u==9 or u==16 then c=C.stone_light
      elseif z==4 or z==16 then c=C.soil_dark
      elseif u==10 or z==12 then c=C.ink
      elseif z>=9 and z<=11 and u~=13 then
        c=z==11 and C.glass_tint or C.tunic_navy
        local px,py=L.proj(x,y,u+3,26,z)
        L.px(e,px,py,z==11 and C.emit_core or C.emit_gold)
      elseif z==8 and u==15 then c=C.ochre_light
      elseif u==11 or u==14 then c=C.pine_shd end
      mark(d,u+3,26,z,c)
    end
  end
  light(d,e,8,23,11)
  sash(d,e,20,23,9,false,5,9)
  sash(d,e,11,23,25,false,9,10)
  for _,v in ipairs({6,15}) do sash(d,e,26,v,9,true,7,10) end
  L.drawChimney(d,x,y,7,10,5,5,30,45,"fieldstone")
  L.drawRoofSlopeSE(d,x,y,15,28,1,24,44,slate,517)
  L.drawGableBargeboardSW(d,x,y,2,28,24,25,1.5,slate)
  for u=3,27 do
    local z=42-math.floor(math.abs(15-u)*1.5)
    mark(d,u,24,z,C.paper_cream)
    mark(d,u,24,z-1,C.stone_sun)
    mark(d,u,24,z-2,C.terra_deep)
  end
  line(d,28,1,23,28,24,23,C.ink,shade)
  line(d,28,1,24,28,24,24,C.stone_mid,shade)
  -- A projecting single dormer on the shaded shingle slope.
  L.paintWallSW(d,x,y,20,25,15,29,35,function(a,b,u,z)
    if z<44-math.floor((u-15)*1.5) then return nil end
    return b%2==0 and C.plaster_mid or C.stone_light
  end)
  L.paintWallSE(d,x,y,25,7,15,29,35,function()return C.terra_shd end)
  L.paintGableSE(d,x,y,25,7,15,35,1.5,function()return C.terra_mid end)
  L.drawRoofSlopeSW(d,x,y,18,26,11,16,42,slate,222)
  L.drawGableBargeboardSE(d,x,y,26,6,16,34,1.5,slate)
  for v=7,15 do
    local z=40-math.floor(math.abs(v-11)*1.5)
    mark(d,26,v,z,C.stone_sun,shade)
    mark(d,26,v,z-1,C.stone_light,shade)
  end
  sash(d,e,25,9,29,true,5,7)
  -- Stone pier base, timber decking and return around the corner.
  for u=2,31 do
    for v=u>26 and 18 or (u>=12 and u<=19 and 26 or 23),30 do
      mark(d,u,v,4,v%2==0 and C.soil_mid or C.timber_warm,top)
    end
  end
  L.paintWallSW(d,x,y,2,31,30,0,4,function(p,z)
    if z==4 then return C.stone_sun end
    if z==3 then return C.timber_dark end
    return p%9<3 and C.stone_shade or C.ink_soft
  end)
  L.paintWallSE(d,x,y,31,18,30,0,4,function(p,z)
    if z==4 then return C.stone_mid end
    return p%8<3 and C.stone_mortar or C.ink
  end)
  for i=0,3 do
    line(d,15,30+i,4-i,23,30+i,4-i,C.stone_light,top)
    line(d,15,30+i,3-i,23,30+i,3-i,C.stone_mortar)
  end
  local function rail(side,a,b)
    local function dot(p,z,c)
      mark(d,side and 31 or p,side and p or 30,z,c,side and shade or sun)
    end
    for p=a,b do
      if (p-a)%2==0 then
        for z=5,9 do dot(p,z,side and C.stone_mid or C.stone_sun) end
      end
      dot(p,9,C.soil_dark)
      dot(p,10,side and C.stone_light or C.paper_cream)
    end
  end
  rail(false,3,14)
  rail(false,24,31)
  rail(true,18,30)
  local function post(u,v,isSide)
    local c=isSide and C.stone_light or C.paper_cream
    line(d,u,v,4,u,v,18,C.ink_soft)
    line(d,u+1,v,4,u+1,v,18,c)
    for _,z in ipairs({5,6,15,17}) do
      line(d,u,v,z,u+2,v,z,c)
    end
    line(d,u+1,v,13,u+4,v,16,c)
    if u>3 then line(d,u+1,v,13,u-2,v,16,c) end
  end
  for _,v in ipairs({18}) do post(30,v,true) end
  for _,u in ipairs({2,13,23,30}) do post(u,30,false) end
  -- Low blue-grey standing-seam porch canopy wraps the red house.
  for u=1,32 do
    for v=u<=26 and 24 or 18,31 do
      local t=math.max(v-24,u-26,0)
      local z=20-math.floor(t*.5)
      local side=u-26>v-24
      local m=side and v or u
      local c=side and C.steel_dark or C.glass
      if m%5==0 then c=side and C.tunic_navy or C.steel_dark end
      if m%5==1 and t%4~=0 then c=side and C.glass or C.steel_mid end
      if u-26==v-24 or t==0 then c=C.steel_light end
      mark(d,u,v,z-1,c,side and L.NORM_ROOF_SE or L.NORM_ROOF_SW)
      mark(d,u,v,z,c,side and L.NORM_ROOF_SE or L.NORM_ROOF_SW)
    end
  end
  for v=18,31 do
    local z=20-math.floor(math.max(v-24,6)*.5)
    mark(d,32,v,z,C.stone_mid,shade)
    mark(d,32,v,z-1,C.ink_soft,shade)
  end
  line(d,1,31,15,32,31,15,C.ink_soft)
  line(d,1,31,16,32,31,16,C.stone_light)
  line(d,1,31,17,32,31,17,C.paper_cream)
  bush(d,5,31,4)
  bush(d,30,7,3)
  finish(spr,d,e,n,"new_england")
end

shore()

-- Southern Portugal. A loggia under an open terrace, limewashed masonry,
-- cobalt ceramics, and a pierced chimney above the shallow clay pan tiles.
local function terrace()
  local spr,d,e,n=L.newBuildingSprite(80,80)
  local function lime(lit)
    return function(p,z)
      if z<2 then return lit and C.stone_mid or C.stone_mortar end
      if z==2 or z==5 then return lit and C.tunic_cobalt or C.tunic_navy end
      if z==3 or z==4 then
        return (p+z)%4<2 and (lit and C.paper_edge or C.stone_light) or C.water_deep
      end
      if z>=19 then return lit and C.stone_mid or C.stone_shade end
      if lit then return L.hash(p//5,z//4,747)%7==0 and C.plaster_sun or C.paper_edge end
      return L.hash(p//5,z//5,118)%9==0 and C.plaster_shd or C.stone_mid
    end
  end
  local function arch(side,base,first,last,center)
    local n=side and shade or sun
    for p=first,last do
      local dist=math.abs(p-center)
      local cut=({16,16,16,15,14,12})[dist+1] or 0
      for z=1,19 do
        local col
        if z<=cut then
          col=side and C.ink or C.ink_soft
          if dist<=4 and z<=cut-2 then col=side and C.steel_dark or C.slate_dark end
          if z<=3 then col=side and C.stone_mortar or C.stone_shade end
          if p==center-5 or z==cut then col=C.ink end
          if p>=center+4 and z<cut then col=side and C.stone_mortar or C.stone_shade end
          if z==1 then col=side and C.stone_shade or C.stone_light end
          if p==center+5 and z<=3 then col=C.stone_mortar end
        elseif dist==6 then
          col=lime(not side)(p,z)
          if z==12 or z==13 then col=side and C.stone_light or C.paper_ivory end
        elseif cut>0 and z==cut+1 then col=side and C.stone_shade or C.stone_mid
        elseif cut>0 and z<=cut+3 then col=side and C.stone_light or C.paper_ivory end
        if col then mark(d,side and base or p,side and p or base,z,col,n) end
      end
    end
  end
  L.paintWallSW(d,x,y,1,31,30,0,22,lime(true))
  L.paintWallSE(d,x,y,31,2,30,0,22,lime(false))
  arch(false,30,3,15,9)
  arch(false,30,17,29,23)
  arch(true,31,18,29,24)
  -- Retreating stair in the side arch, with warm interior light at the back.
  for v=20,27 do
    local h=5+math.floor((v-20)*.7)
    for z=2,h do
      local c=(z==h) and C.stone_mid or z==h-1 and C.slate_dark or
        z%2==0 and C.stone_shade or C.stone_mortar
      mark(d,31,v,z,c,shade)
    end
    if v==25 or v==26 then
      for z=10,13 do
        local c=(z==10 or z==13) and C.ink or C.emit_gold
        mark(d,31,v,z,c,shade)
        if c==C.emit_gold then
          local px,py=L.proj(x,y,31,v,z)
          L.px(e,px,py,c)
        end
      end
    end
  end
  -- A recessed blue round-topped door and a little lamp in the deep portico.
  for i=0,6 do
    local hi=13-(math.abs(i-3)==3 and 2 or math.abs(i-3)==2 and 1 or 0)
    for z=4,hi do
      local col=(i==0 or i==6 or z==hi) and C.night_indigo or
        (z==5 or z==10) and C.steel_dark or (i%2==1 and C.tunic_navy or C.tunic_cobalt)
      mark(d,21+i,30,z,col)
    end
  end
  mark(d,25,30,8,C.ochre_light)
  light(d,e,16,30,13)
  for v=3,17 do
    for z=19,23+math.floor(math.min(16-v,v-3)*.9) do
      mark(d,31,v,z,z>=22+math.floor(math.min(16-v,v-3)*.9) and C.stone_mortar or C.stone_mid,shade)
    end
  end
  -- Deep-set window protected by blue board shutters, with a small herb planter.
  L.drawWindowSE(d,e,x,y,31,7,9,7,9)
  for _,v in ipairs({4,14}) do
    for p=v,v+2 do
      for z=8,17 do
        local col=(z==9 or z==16) and C.tunic_navy or p==v and C.steel_dark or (p==v+1 and C.water_mid or C.tunic_cobalt)
        mark(d,31,p,z,col,shade)
      end
    end
  end
  L.drawWindowFlowerBoxSE(d,e,x,y,31,7,8,7,119)
  -- A shallow tiled roof over the enclosed rooms. Each run has a curved high
  -- tile beside a trough, and a broken sun line where the next tile overlaps.
  for u=0,32 do
    for v=2,18 do
      local dz=math.abs(v-10)
      local h=32-math.floor(dz*.94+.5)
      local c
      if v<10 then c=C.terra_deep
      elseif u%3==0 then c=C.terra_shd
      elseif u%3==1 then c=dz%3==0 and C.koi_coral or C.terra_sun
      else c=L.hash(u//3,dz//3,400)%5==0 and C.brick_warm or C.terra_mid end
      if v>10 and (dz+u//9)%4==1 then
        c=u%3==0 and C.terra_deep or u%3==1 and C.terra_mid or C.brick_warm
      end
      if v==10 then c=C.koi_coral end
      if v==18 then c=(u%3==0 and C.terra_deep or C.terra_sun) end
      local norm=u%3==1 and L.packNormal(-.6,.57,.52) or L.NORM_ROOF_SW
      for r=0,1 do mark(d,u,v,h-r,c,norm) end
    end
  end
  for u=0,32 do
    mark(d,u,18,22,C.ink_soft)
    mark(d,u,18,23,u%3==0 and C.ink or C.terra_deep)
    mark(d,u,18,24,u%3==0 and C.terra_shd or C.koi_coral,L.NORM_ROOF_SW)
    mark(d,u,10,33,u%4==1 and C.terra_mid or C.terra_sun,top)
  end
  for v=2,18 do
    local z=32-math.floor(math.abs(v-10)*.94+.5)
    mark(d,32,v,z,C.terra_mid,shade)
    mark(d,32,v,z-1,C.terra_deep,shade)
    mark(d,32,v,z-2,C.stone_light,shade)
    mark(d,32,v,z-3,C.stone_shade,shade)
  end
  -- A patterned, whitewashed Algarve chimney. Slender pierced upper section.
  local function stack(sw)
    return function(p,q)
      if q==5 or q==11 then return sw and C.terra_mid or C.terra_deep end
      if q>=7 and q<=9 and p%2==1 then return C.ink_soft end
      return sw and C.paper_ivory or C.stone_mid
    end
  end
  L.paintWallSW(d,x,y,22,27,10,31,43,stack(true))
  L.paintWallSE(d,x,y,27,5,10,31,43,stack(false))
  for u=21,28 do
    for v=4,11 do
      local edge=math.min(u-21,28-u,v-4,11-v)
      local col=edge==0 and C.terra_deep or edge==1 and C.terra_mid or C.terra_sun
      mark(d,u,v,43+edge,col,top)
      mark(d,u,v,44+edge,edge==0 and C.terra_sun or C.koi_coral,top)
    end
  end
  -- Open sun terrace. Shallow stone coping, tiled lip and visible paving.
  for u=1,31 do
    for v=18,30 do
      local c=(v%4==2 or u%5==1) and C.plaster_shd or C.plaster_mid
      if v<21 then c=C.stone_shade end
      mark(d,u,v,20,c,top)
    end
  end
  for z=19,23 do
    line(d,1,18,z,1,30,z,z==23 and C.paper_edge or C.stone_shade,shade)
    line(d,1,30,z,31,30,z,z==20 and C.water_deep or z==23 and C.paper_ivory or C.plaster_sun,sun)
    line(d,31,18,z,31,30,z,z==20 and C.tunic_navy or z==23 and C.stone_light or C.stone_mid,shade)
  end
  for u=2,30 do
    mark(d,u,29,23,C.stone_sun,top)
    if u%4<2 then mark(d,u,30,21,C.tunic_cobalt) end
  end
  line(d,30,18,23,30,29,23,C.stone_sun,top)
  -- Bougainvillea spilling from one corner. Leave the right arch free.
  local function bloom(a,b,size,seed)
    L.drawFoliagePuff(d,a,b,size,math.max(2,size-1),seed,false)
    local function fleck(p,q,c)
      L.px(d,a+p,b+q,c)
      L.npxCol(a+p,b+q,L.NORM_ROOF_SW)
    end
    for _,p in ipairs({-size+1,0,size-1}) do
      local q=L.hash(p,a,seed)%3-2
      fleck(p,q+1,C.sakura_deep)
      fleck(p+1,q+1,C.sakura_deep)
      fleck(p,q,C.sakura_mid)
      fleck(p+1,q,C.sakura_light)
      if p==0 then fleck(p,q-1,C.sakura_mid) end
    end
  end
  for _,a in ipairs({{20,37,4},{16,42,4},{13,45,3},{13,48,2},{24,40,3},{18,40,4},{23,38,3}}) do
    bloom(a[1],a[2],a[3],321+a[2])
  end
  for i=0,3 do
    L.hline(d,18+(i==3 and 1 or 0),23-(i==3 and 1 or 0),57+i,i==0 and C.terra_sun or C.terra_shd)
  end
  L.drawFoliagePuff(d,20,55,3,3,54,true)
  line(d,18,31,1,29,31,1,C.stone_mid,top)
  line(d,18,32,0,29,32,0,C.stone_light,top)
  bush(d,31,18,3)
  finish(spr,d,e,n,"algarve")
end
terrace()

-- The first two frames fit each upper landing. The third only appears
-- while a household without a balcony is using its yard clothesline.
local function fittings()
  local s,d,_,n=L.newBuildingSprite(240,80)
  local function bar(a,b,c,f,color,norm)
    L.line(d,a,b,c,f,color,norm or sun)
  end
  for coast=0,1 do
    local a=coast==0 and 17 or 101
    local b=coast==0 and 39 or 42
    local edge=coast==0 and C.paper_edge or C.stone_light
    local post=coast==0 and C.stone_light or C.tunic_navy
    local base=coast==0 and C.timber_dark or C.tunic_cobalt
    for i=0,18 do
      local px,py=a+i,b+i//2
      bar(px,py,px,py+1,base)
      bar(px,py-1,px,py-1,edge,top)
      if i%3==0 then bar(px,py-6,px,py-2,post) end
      bar(px,py-7,px,py-7,edge,top)
      bar(px,py-6,px,py-6,base)
    end
    for _,j in ipairs({0,18}) do
      local px,py=a+j,b+j//2
      bar(px,py-8,px,py,post)
      bar(px,py-8,px+4,py-10,edge,top)
      bar(px,py,px+4,py-2,base,shade)
      bar(px+4,py-10,px+4,py-2,post,shade)
    end
    -- Tiny growing boxes kept off the central standing area.
    local px,py=a+15,b+1
    bar(px-2,py,px+2,py+2,C.terra_deep)
    bar(px-2,py+1,px+2,py+3,C.terra_mid)
    L.drawFoliagePuff(d,px,py-1,3,2,93+coast,true)
  end
  for _,i in ipairs({0,16}) do
    local px,py=211+i,56-i//2
    bar(px,py-2,px,py+10,C.timber_dark,shade)
    bar(px+1,py-2,px+1,py+10,C.timber_warm)
    bar(px,py-2,px+1,py-2,C.ochre_light,top)
  end
  bar(211,56,227,48,C.soil_dark)
  for j=0,3 do
    bar(218,60+j,225,57+j,j%2==0 and C.timber_warm or C.ochre_mid,shade)
  end
  bar(218,59,225,56,C.stone_sun,top)
  L.addOuterOutline(d,C.ink)
  L.finalizeNormalMap(d,n)
  s:deleteLayer(s.layers[2])
  local name="props_atlantic_balconies"
  s:saveAs(app.fs.joinPath(masters,name..".aseprite"))
  L.exportImagePng(d,app.fs.joinPath(iso,"sprites",name..".png"))
  L.exportNormalPng(n,app.fs.joinPath(iso,"sprites",name.."_n.png"))
  L.N=nil
  s:close()
end
fittings()
