-- Finishes for the early town and the solar district. All edits are inside
-- existing forms and leave the lit panes in their original sockets.
return function(L,C,day,norm,emit,id)
  local floor,abs=math.floor,math.abs
  local pale,glow,light=C.stone_light,C.ochre_light,C.paper_ivory
  local deep,oak,amber=C.soil_dark,C.timber_mid,C.timber_warm
  local sky,high,glass,sea=C.glass_tint,C.crystal_hi,C.glass,C.water_deep
  local eave,lit,side,top=L.NORM_WALL_SW,L.packNormal(-.39,.63,.68),L.NORM_WALL_SE,L.NORM_TOP
  local function put(x,y,c,n)
    local old=L.getPx(day,x,y)
    if L.isOpaque(old) and old~=C.ink and old~=C.ink_deep and not L.isOpaque(emit:getPixel(x,y)) then
      day:drawPixel(x,y,c)
      norm:drawPixel(x,y,n)
    end
  end
  local legend={h=light,w=pale,r=C.terra_sun,d=deep,b=oak,u=amber,y=glow,
    G=C.grass_sun,g=C.pine_sun,f=C.pine_mid,o=C.pine_deep,s=C.steel_dark,
    a=C.copper_mid,c=C.copper_patina,l=C.steel_light,k=C.night_indigo}
  local function stamp(x,y,pixels)
    for j,row in ipairs(pixels) do
      for i=1,#row do
        local key=row:sub(i,i)
        if legend[key] then put(x+i-1,y+j-1,legend[key],key:find("[Ghylw]") and lit or eave) end
      end
    end
  end
  if id:find("_era4") or id=="tower_roof_e4" then
    -- A few broad bands reflect the sky across adjoining panes. Copper
    -- ribs, borders and deep blue eaves interrupt the reflection.
    local panes={[C.water_deep]=1,[C.water_mid]=2,[C.water_sun]=3,
      [C.water_bright]=4,[C.crystal_hi]=5,[C.water_foam]=6,[C.glass_tint]=3}
    local original=Image(day)
    local function is_pane(x,y) return panes[L.getPx(original,x,y)] end
    for y=1,day.height-2 do
      for x=1,day.width-2 do
        local tone=is_pane(x,y)
        if tone then
          local n=norm:getPixel(x,y)
          local east=app.pixelColor.rgbaR(n)>136
          local up=app.pixelColor.rgbaG(n)>200
          local pane=(y+floor(x*(east and -.5 or .5)))%11
          local reflection=(x+floor(y*1.45))%27
          local c=({sea,sea,C.water_mid,sky,C.water_bright,high})[tone]
          if east and tone<=3 then c=tone==1 and C.tunic_navy or glass end
          if not is_pane(x,y-1) and is_pane(x,y+1) then
            c=east and C.tunic_navy or sea
          elseif not is_pane(x-1,y) and is_pane(x+1,y) then
            c=east and glass or C.water_mid
          elseif (reflection<=2 or reflection==5) and tone>1 then
            c=(tone>=5 and up) and C.water_foam or (east and sky or high)
            n=lit
          elseif pane==0 and is_pane(x,y+1) and is_pane(x,y-1) then
            c=east and C.tunic_navy or sea
            n=side
          elseif pane==1 and tone>=4 then c=C.water_bright end
          put(x,y,c,n)
        end
      end
    end
  end
  -- Raised lettering, lintels, half-open shutters and crooked flower boxes.
  if id=="bldg_cottage_a" or id=="bldg_cottage_b" or id=="bldg_cottage_era2" then
    local autumn=id=="bldg_cottage_b"
    stamp(20,54,{"..Ggf..",".ggfGgo","foffgfo","uaaauab",".bbbdb."})
    stamp(46,56,{".fGf.h..","Gggofggf","ffogfogo","yaauubbd","dbbdbdd."})
    stamp(31,48,{"..d..","dbubd",".byb.",".bwb.","..d.."})
    if autumn then
      stamp(41,42,{"...Gf","..ggo",".fff.","go.f.","...o."})
    else
      stamp(30,15,{"..go.","Ggf..",".ofgo","...fo","...o."})
    end
  elseif id=="bldg_cottage_era3" then
    stamp(44,52,{"...slll","slllsss","sksk.sk",".k.k..k"})
    stamp(19,54,{"yab...","bsass.","d.slab","..k.ks"})
    stamp(46,57,{"..G.gf","gggffo","foooff","ubuubd"})
  elseif id=="bldg_cottage_era4" then
    stamp(42,43,{".....Gg.f.",".GrgGffggo","Ggofggofo.","fofcffoo..","yauubbb..."})
    stamp(17,54,{"..Gf...",".Ggff..","fgfoGgo",".guuabb","..bbbb."})
  elseif id=="bldg_market_stall" then
    -- Folded hem, rope hooks and three boxes of fruit under the canvas.
    for j=0,22 do
      local y=40+floor(j/2)
      put(22+j,y,j%6<=2 and C.terra_shade or C.plaster_shade,eave)
      put(22+j,y+1,j%6==0 and glow or deep,side)
    end
    stamp(27,54,{"...yy..","G.grrr.","gfgrryy","dbububu"})
  elseif id=="bldg_market_stall_era2" then
    stamp(33,33,{"....c..","..ccgo.","cGggff.",".fooof.","...oo.."})
    stamp(28,53,{".r.rGg.","ryrfgff",".aauubb"})
  elseif id=="bldg_market_stall_era3" then
    stamp(29,55,{"..ls...","slsssss","ks.kyks","...kb.k"})
  elseif id=="bldg_market_stall_era4" then
    stamp(29,52,{".Gg.f...","gfrgGgf.","foguufgo",".ybddubu"})
  end
end
