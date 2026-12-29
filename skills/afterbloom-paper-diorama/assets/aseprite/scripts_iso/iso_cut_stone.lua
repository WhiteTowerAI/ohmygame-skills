-- Finish cut blocks in local masonry coordinates. Never add geometric
-- noise on glass, vegetation, trim or the outline. Alter colour and normal
-- together so a chipped face still reads as stone in an evening street.
return function(L,C,day,norm,emit)
  local swatch={C.slate_dark,C.stone_mortar,C.stone_shade,C.plaster_shade,
                C.stone_mid,C.stone_light,C.plaster_mid,C.stone_sun,C.plaster_sun,C.stone_crown}
  local id={}
  for k,c in ipairs(swatch) do id[c]=k end
  local before=Image(day)
  local mid=math.floor(day.width/2)
  local function rank(x,y) return id[L.getPx(before,x,y)] end
  local function faceted(x,y,c,n)
    if rank(x,y) and not L.isOpaque(emit:getPixel(x,y)) then
      day:drawPixel(x,y,c)
      norm:drawPixel(x,y,n)
    end
  end
  local dir={
    [-1]={L.packNormal(-.67,.04,.74),L.packNormal(-.54,.27,.80),L.packNormal(-.62,-.22,.75)},
    [1]={L.packNormal(.70,.03,.71),L.packNormal(.53,.32,.79),L.packNormal(.69,-.24,.70)}
  }
  local function clamp(r) return swatch[math.min(10,math.max(1,r))] end
  for y=2,day.height-3 do
    for x=2,day.width-3 do
      local r=rank(x,y)
      if r and r>=2 then
        local n=norm:getPixel(x,y)
        local nx=(app.pixelColor.rgbaR(n)-128)/127
        local ny=(app.pixelColor.rgbaG(n)-128)/127
        local d=nx<0 and -1 or 1
        local i=(x-mid)*d
        local j=y+math.floor(i/2)
        local row=math.floor((j+2)/5)
        local joint=(i+row*7+math.floor(row/3))%12
        local k=(j+2)%5
        local block=math.floor((i+row*7+math.floor(row/3))/12)
        local pattern=L.hash(block,row,47)%9
        if ny>.57 then
          -- Broad coping stones, pale edges, local abrasion on exposed
          -- upper corners. The seams follow the two projected axes.
          local u,v=y+math.floor(x/2),y-math.floor(x/2)
          if ((u%9==0 and v%7<4) or (v%11==0 and u%9<6)) and rank(x-1,y) and rank(x+1,y) then
            faceted(x,y,clamp(r-2),L.packNormal(-.16,.49,.82))
          elseif (u+v*3)%23<2 and (v+u)%13<4 then
            faceted(x,y,clamp(r-1),L.packNormal(.21,.61,.77))
          end
        elseif math.abs(nx)>.32 and rank(x,y-1) and rank(x,y+1) then
          local shade=(pattern<=2 and -1) or (pattern==6 and 1) or 0
          if k==0 and joint~=7 and rank(x-d,y) then
            faceted(x,y,clamp(r-2),dir[d][3])
          elseif joint==0 and k<4 and rank(x+d,y) then
            faceted(x,y,clamp(r-2),dir[d][3])
          elseif (k==1 and (joint<=4 or joint>=9)) or (k==2 and joint==1) then
            faceted(x,y,clamp(r+1),dir[d][2])
          elseif (joint==pattern and k==2) or (joint==pattern+1 and k==3) then
            faceted(x,y,clamp(r-1),dir[d][1])
          elseif shade~=0 and r>3 then
            faceted(x,y,clamp(r+shade),dir[d][1])
          end
        end
      end
    end
  end
end
