-- Era-sensitive finishing for existing building cels. Work only inside
-- painted material runs. Exterior ink, luminous panes and empty pixels are
-- protected. Local coordinates keep animated walls still across frames.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local early=dofile(app.fs.joinPath(dir,"iso_early_finishes.lua"))
local blocks=dofile(app.fs.joinPath(dir,"iso_cut_stone.lua"))
local floor,min,max=math.floor,math.min,math.max
return function(L,C,day,norm,emit,stem)
  local modern=stem:find("_era5") or stem:find("roof_e5")
  local green=stem:find("_era4") or stem:find("_e4")
  local factory=stem:find("factory") or stem:find("mine") or stem:find("power_") or stem:find("sawmill")
  local original=Image(day)
  local px=app.pixelColor
  local ink={}
  local function ramp(name,colors)
    for i,v in ipairs(colors) do ink[v]={name=name,colors=colors,i=i} end
  end
  ramp("timber",{C.timber_dark,C.timber_mid,C.timber_warm,C.ochre_mid,C.ochre_light})
  ramp("brick",{C.terra_deep,C.terra_shade,C.brick_warm,C.terra_mid,C.terra_sun})
  ramp("slate",{C.slate_dark,C.slate_mid,C.slate_light})
  ramp("indigo",{C.night_indigo,C.tunic_navy,C.tunic_cobalt})
  ramp("steel",{C.coal_deep,C.coal_mid,C.steel_dark,C.steel_mid,C.steel_light})
  ramp("brass",{C.copper_mid,C.copper_hi})
  ramp("glass",{C.water_deep,C.water_mid,C.water_sun,C.water_bright})
  ramp("pane",{C.glass,C.glass_tint})
  ramp("stucco",{C.stone_mortar,C.stone_shade,C.plaster_shade,C.stone_mid,C.stone_light,
                 C.plaster_mid,C.stone_sun,C.plaster_sun,C.stone_crown})
  local broad=not stem:find("bridge") and not stem:find("_sails") and not stem:find("_wheel")
  if (modern or green) and broad then blocks(L,C,day,norm,emit) end
  local bevel=L.packNormal(-.36,.44,.82)
  local skylight=L.packNormal(.28,.56,.78)
  local rim=L.packNormal(-.60,.30,.70)
  local heel=L.packNormal(.19,-.32,.91)
  local left,right=L.packNormal(-.68,.08,.73),L.packNormal(.64,.13,.75)
  local function at(x,y)
    local rank=ink[L.getPx(original,x,y)]
    return rank and rank.name or ""
  end
  local function write(x,y,colour,normal)
    day:drawPixel(x,y,colour)
    if normal then norm:drawPixel(x,y,normal) end
  end
  for y=1,day.height-2 do
    for x=1,day.width-2 do
      local c=original:getPixel(x,y)
      local mat=ink[c]
      if mat and not L.isOpaque(emit:getPixel(x,y)) then
        local n=norm:getPixel(x,y)
        local nx,ny=px.rgbaR(n)-128,px.rgbaG(n)-128
        local d=nx<0 and -1 or 1
        local u=x*d
        local v=y+floor(u/2)
        local name=mat.name
        local west,east=at(x-1,y)==name,at(x+1,y)==name
        local north,south=at(x,y-1)==name,at(x,y+1)==name
        local function tint(k,face)
          write(x,y,mat.colors[min(#mat.colors,max(1,mat.i+k))],face)
        end
        if name=="timber" and not modern then
          -- End grain on the peg, broken parallel strokes along the beam.
          local post=north and south and not (west and east)
          local along,across=post and y or u,post and x or v
          local streak=(along+across*5+floor(across/5)*2)%17
          if post then
            if not west and streak<7 then tint(1,left)
            elseif not east and streak>=10 then tint(-1,right)
            elseif streak==9 and mat.i>2 then tint(-2,heel) end
          elseif west or east then
            if streak<5 and across%3==1 then tint(1,rim)
            elseif streak>13 and (north or south) then tint(-1)
            elseif across%4==0 and streak==7 then tint(1) end
          end
        elseif name=="brick" or (ny>30 and (name=="indigo" or name=="slate")) then
          -- A roof has overlapping tiles, a kiln wall has staggered bricks.
          local roof=ny>33
          local row=floor(v/(roof and 4 or 3))
          local joint=(u+row*(roof and 3 or 4))%(roof and 6 or 9)
          if (west or east) and (north or south) then
            if roof then
              if joint==0 and v%4<3 then tint(-1)
              elseif joint==1 and v%4==1 then tint(1,skylight)
              elseif v%4==3 and joint<4 and mat.i>2 then tint(-1,left) end
            elseif v%3==0 and joint<7 and mat.i>1 then tint(-1,heel)
            elseif joint==0 then tint(-1)
            elseif joint<=3 and v%3==1 and mat.i>1 then tint(1,rim) end
          end
        elseif name=="steel" then
          -- A rolling mill leaves a tight sky band and dark lower return.
          -- Never give coal-black holes or unlit louvers a silver face.
          local seam=(u+floor(v/6)*3)%19
          local band=(y+floor((x+1)/3))%14
          if mat.i>=2 and (west or east) and (north or south) then
            if not north and mat.i>2 and seam<12 then tint(1,skylight)
            elseif not west and south and band<5 then tint(1,bevel)
            elseif north and not south and mat.i>=3 then tint(-1,heel)
            elseif west and east and south then
              if band==4 and seam>3 and mat.i>=3 then tint(1,bevel)
              elseif band==5 and mat.i>=3 and seam>3 then tint(1,skylight)
              elseif band>=9 and band<=11 and mat.i>=3 then tint(-1)
              elseif seam==2 and v%6==1 and factory then tint(1,rim)
              elseif seam==1 and mat.i>=3 and factory then tint(-1) end
            end
          elseif mat.i==4 and south and not west and band==3 then tint(1,bevel) end
        elseif name=="brass" and (west or east) then
          local p=(x+floor(y/3))%13
          if p<3 then tint(1,bevel)
          elseif p==6 and south then write(x,y,C.timber_mid,heel)
          elseif p>=10 and north then tint(-1,right) end
        elseif name=="glass" or name=="pane" then
          -- Reflection changes direction across mullions. Water in a pool
          -- and tiny blue symbols don't have this long vertical section.
          if north and south and (east or west) and ny<88 then
            local diagonal=(x+floor(y*1.5))%15
            if diagonal<=1 then tint(1,skylight)
            elseif diagonal==8 and mat.i>1 then tint(-1,heel)
            elseif not west and mat.i==1 and name=="pane" then write(x,y,C.steel_dark,right) end
          end
        elseif name=="stucco" and not modern and not green and north and south and west and east then
          -- Coarse lime plaster sits between the warm timbers. Use a few
          -- mineral flecks, not regular masonry joints on an early cottage.
          local chip=(u+floor(v/4)*9)%17
          if chip==2 and v%5==1 then tint(-1,heel)
          elseif chip<=3 and v%5==2 and mat.i>3 then tint(1,rim)
          elseif v%7==5 and chip>11 and mat.i<6 then tint(-1) end
        end
      end
    end
  end
  if not modern then early(L,C,day,norm,emit,stem) end
end
