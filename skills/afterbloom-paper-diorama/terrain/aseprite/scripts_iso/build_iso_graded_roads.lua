-- 16 connected layouts x 15 corner profiles, across all five eras.
-- Use the same triangle diagonals and inclusive edge ownership as the native
-- Atlantic plates. A bend is an annulus tangent to both neighbouring roads.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(app.fs.joinPath(dir,"iso_lib.lua"))
local root,C=L.init()
local out=app.params.out or root.."/godot/assets/iso/tiles"
local masters=app.params.out or root.."/aseprite/iso"
local floor,abs,min,max,sqrt=math.floor,math.abs,math.min,math.max,math.sqrt
-- Five age-specific surfaces, with separate curb and transit details.
local ramps={
  {C.soil_dark,C.soil_warm,C.soil_hi,C.canyon_dust,C.delta_shade,C.delta_sand},
  {C.slate_dark,C.slate_mid,C.stone_shade,C.stone_mid,C.plaster_mid,C.stone_sun},
  {C.soil_dark,C.canyon_deep,C.slate_dark,C.slate_mid,C.slate_light,C.canyon_hi},
  {C.steel_dark,C.stone_mortar,C.stone_shade,C.stone_light,C.stone_sun,C.stone_crown},
  {C.night_deep,C.night_indigo,C.coal_mid,C.steel_dark,C.steel_mid,C.steel_light}
}
local tiles=root.."/godot/assets/iso/tiles/"
local function sheet(file)
  local doc=assert(app.open(tiles..file..".png"))
  local img=Image(doc.cels[1].image)
  doc:close()
  return img
end
local transit=sheet("roads_transit_era24")
local bays=sheet("roads_transit_bays")
local plaza=sheet("roads_era_variants")
local early=sheet("terrain_tiles")
local function edge(t,d)
  if d==0 then return floor(t/2) end
  return d==1 and 0 or t
end
local function pixel(road,x,y)
  -- Tile space centred at the intersection, with 32 units per edge.
  if road==3 or road==6 or road==12 or road==9 then
    local a=x-((road&2)~=0 and 16 or -16)
    local b=y-((road&4)~=0 and 16 or -16)
    return abs(sqrt(a*a+b*b)-16)
  end
  if road==0 then return sqrt(x*x+y*y) end
  if road==1 or road==4 then road=5 end
  if road==2 or road==8 then road=10 end
  local d=sqrt(x*x+y*y)
  if ((road&1)~=0 and y<=0) or ((road&4)~=0 and y>=0) then d=min(d,abs(x)) end
  if ((road&8)~=0 and x<=0) or ((road&2)~=0 and x>=0) then d=min(d,abs(y)) end
  return d
end
-- Grade changes affect the visible width of the verge. Keep the lane axis
-- on the same terrain triangles and let the shoulders follow the bend.
local function hillside(road,x,y,m,d,era,old)
  local bend=road==3 or road==6 or road==9 or road==12
  local shallow=m==6 or m==12 or m==4 or m==14
  local span=shallow and 14.2 or 12.15
  local along,lit
  if bend then
    local a,b=((road&2)~=0 and 16-x or 16+x),((road&4)~=0 and 16-y or 16+y)
    local radius=sqrt(a*a+b*b)
    local outside=radius>16
    -- Let the outside stones fan out near the apex. The end tangents
    -- follow the adjacent straight, even when one face is edge-on.
    local fan=2*a*b/max(1,radius*radius)
    span=span+fan*(outside and (shallow and 2.15 or .8) or -.38)
    along=math.atan(b,a)*16
    lit=pixel(road,x-.5,y-.8)>d
  else
    local horizontal=road==2 or road==8 or road==10
    along=horizontal and x+16 or y+16
    lit=pixel(road,x-.55,y-.75)>d
  end
  if d>span then return end
  local t=d*11.7/span
  local k=floor(along)
  local joint=(k%8==0)
  local block=(floor(along/6)*5+floor((x-y+32)/5)*3)%7
  local light=lit and not joint
  if era==1 then
    if t>10 then return light and C.ochre_mid or (block<2 and C.grass_ao or C.soil_hi) end
    if t>8.55 then return block==1 and C.soil_hi or C.canyon_dust end
    if abs(t-5.4)<1.23 then return block==4 and C.canyon_dust or C.ochre_mid end
    return block==1 and C.ochre_light or (block==5 and C.delta_shade or C.canyon_dust)
  end
  if t>=9.85 then
    if era==2 then return light and C.stone_mid or C.slate_mid end
    if era==3 then return light and C.terra_mid or C.terra_deep end
    if era==4 then return light and C.stone_mid or C.stone_mortar end
    return light and C.steel_light or C.steel_mid
  end
  if t>=8.05 then
    if era==2 then return joint and C.stone_shade or C.stone_sun end
    if era==3 then return joint and C.canyon_deep or C.brick_warm end
    if era==4 then return joint and C.stone_sun or C.copper_patina end
    return C.steel_dark
  end
  if era==5 then
    if t>5.92 then return (k%8<5) and C.ochre_light or C.steel_dark end
    return (block==1 and t>2) and C.steel_dark or C.tunic_navy
  end
  if t>7.15 then return era==3 and C.slate_dark or C.stone_shade end
  return old
end
local function paving(road,u,v,light,stone,era)
  local x,y=(u-.5)*32,(v-.5)*32
  local dist=pixel(road,x,y)
  if dist>11.7 then return end
  if era==1 then
    local seed=floor(u*14)*37+floor(v*14)*71
    local rut=abs(dist-5.6)
    if dist>9.6 then return seed%7==1 and C.grass_ao or C.soil_hi end
    if rut<1.2 then return seed%5==0 and C.soil_hi or C.ochre_mid end
    return seed%7==0 and C.delta_shade or (seed%11==0 and C.ochre_light or C.canyon_dust)
  end
  local row=floor((y+16)/4.55)
  local sx=(x+16+3*(row%2))%6
  local seam=(y+16)%4.55
  local block=floor((x+16+3*(row%2))/6)
  local chip=(row*11+block*13+row*block*3)%17
  local lip=pixel(road,x-.8,y-1.7)>dist
  if era==5 then
    if dist>10.6 then return stone[lip and 4 or 2] end
    if dist>9.1 then return C.steel_light end
    if dist>7.8 then return C.coal_mid end
    if dist>6.6 then return chip%3~=2 and C.ochre_light or C.timber_warm end
    if abs(seam)<.52 and row%3==0 then return C.coal_mid end
    return chip<3 and C.steel_dark or C.tunic_navy
  end
  if era==3 and dist>8.5 then
    return dist>10.6 and C.terra_deep or (seam<1 and C.terra_mid or C.brick_warm)
  end
  if era==4 and dist>8.5 and dist<10.5 then
    return chip%4==0 and C.stone_sun or C.copper_patina
  end
  if dist>10.6 then
    if not lip and dist>11.3 then return end
    return stone[lip and 3 or 2]
  end
  if dist>8.6 then return stone[lip and 6 or 4] end
  if dist>7.94 then return stone[3] end
  local value=4+((light<0 and chip%3==0) and -1 or 0)
  if chip<=2 then value=value-1 elseif chip>=10 then value=value+1 end
  if seam<.53 or sx<.43 then value=3
  elseif seam<1.38 and chip~=5 then value=value+1 end
  return stone[max(2,min(6,value))]
end
local function ramp(a,b,c,x,y)
  local d=(b[1]-a[1])*(c[2]-a[2])-(b[2]-a[2])*(c[1]-a[1])
  if d==0 then return end
  local j=((x-a[1])*(c[2]-a[2])-(y-a[2])*(c[1]-a[1]))/d
  local k=((b[1]-a[1])*(y-a[2])-(b[2]-a[2])*(x-a[1]))/d
  local i=1-j-k
  if min(i,j,k)<-.00001 then return end
  return i*a[3]+j*b[3]+k*c[3],i*a[4]+j*b[4]+k*c[4]
end
local spr=L.newSprite(1184,1800,{"Roads"})
local image=spr.cels[1].image
for m=0,14 do
  local n,e,s,w=m&1,(m>>1)&1,(m>>2)&1,(m>>3)&1
  local N,E,S,W={16,8-8*n,0,0},{32,16-8*e,1,0},{16,24-8*s,1,1},{0,16-8*w,0,1}
  local across=m==1 or m==4 or m==10 or m==11 or m==14
  local light=(w>e and -1 or 0)
  for x=0,31 do
    local top=x<16 and edge(15-x,w-n) or edge(x-16,e-n)
    local bottom=x<16 and (16-8*w+edge(x,s-w)) or (16-8*e+edge(31-x,s-e))
    for y=8-8*n+top,bottom do
      local u,v
      if across then
        u,v=ramp(W,N,E,x+.5,y+.5)
        if not u then u,v=ramp(W,E,S,x+.5,y+.5) end
      else
        u,v=ramp(W,N,S,x+.5,y+.5)
        if not u then u,v=ramp(N,E,S,x+.5,y+.5) end
      end
      if u then
        -- Project the existing transit, stop and plaza markings through
        -- exactly the same diamond as the regular lane below them.
        local sx=max(0,min(31,floor(16+16*(u-v)+.0001)))
        local sy=max(0,min(15,floor(8*(u+v)+.0001)))
        for era,colors in ipairs(ramps) do
          local dest=24*(m+15*(era-1))+y
          local source=32*max(0,min(2,era-2))+sy
          for r=0,15 do
            local col=paving(r,u,v,light,colors,era)
            if m~=0 and r~=0 then
              local a,b=32*u-16,32*v-16
              col=hillside(r,a,b,m,pixel(r,a,b),era,col)
            end
            if col then image:drawPixel(32*r+x,dest,col) end
            local c=transit:getPixel(32*r+sx,source)
            if app.pixelColor.rgbaA(c)>0 then image:drawPixel(32*(16+r)+x,dest,c) end
          end
          for side=0,3 do
            local c=bays:getPixel(32*side+sx,source)
            -- When the far triangle is edge-on, its two curb markings
            -- project to one scanline. Keep the nearest visible sample.
            if (m==10 or m==14) and y==8 and (side==0 or side==3) then
              for j=7,0,-1 do
                local mark=bays:getPixel(32*side+x,source-sy+j)
                if app.pixelColor.rgbaA(mark)>0 then c=mark;break end
              end
            end
            if app.pixelColor.rgbaA(c)>0 then image:drawPixel(32*(32+side)+x,dest,c) end
          end
          local c=(era<=2 and early or plaza):getPixel(7*32+sx,(era>=4 and 32 or 0)+sy)
          if app.pixelColor.rgbaA(c)>0 then image:drawPixel(36*32+x,dest,c) end
        end
      end
    end
  end
end
-- On a receding bend the outer arc and the crown can land on the same
-- scanline. Keep the cut bank on the inside. On the outside, set a low
-- coping stone one pixel above its footing and run the paving up to it.
-- Work from one projected crest. The other three use the same joints.
local function crest(era,m,road)
  local ox,oy=road*32,24*(m+15*(era-1))
  local reversed=road==9
  local function position(x,y)
    if m==6 then x=31-x end
    if reversed then x,y=31-x,23-y end
    return ox+x,oy+y
  end
  for x=3,27 do
    local foot=8+max(0,(x-16)//2)
    local rise=x>=7 and x<=20 and 1 or 0
    local top=foot-rise
    if x>=24 then top=top+1 end
    local joint=x==7 or x==13 or x==19 or x==24
    for y=top,min(15,top+4) do
      local i,j=position(x,y)
      local old=image:getPixel(i,j)
      local course=y-top
      local c
      if era==1 then
        if course==0 then c=joint and C.soil_hi or C.ochre_mid
        elseif course==2 then c=C.ochre_mid
        else c=(x//3+course)%4==0 and C.ochre_light or C.canyon_dust end
      elseif era==5 then
        if course==0 then c=joint and C.steel_mid or C.steel_light
        elseif course==1 then c=(x+1)%6<2 and C.ochre_light or C.steel_dark
        else c=C.tunic_navy end
      elseif course==0 then
        if era==3 then c=joint and C.terra_deep or C.terra_mid
        else c=joint and C.slate_mid or C.stone_mid end
      elseif course==1 then
        if era==3 then c=joint and C.canyon_deep or C.brick_warm
        elseif era==4 then c=joint and C.stone_sun or C.copper_patina
        else c=joint and C.stone_mid or C.stone_sun end
      else
        local block=(x+2*(course//2))%5
        local index=block==1 and 3 or ((x//5+course)%3==1 and 5 or 4)
        c=ramps[era][index]
      end
      -- No fill on the inner cut, and no extensions into adjacent arms.
      if (x>=6 and x<=22 and y<=foot+2) or old~=0 and course<=2 then
        image:drawPixel(i,j,c)
      end
    end
  end
end
for era=1,5 do
  for _,m in ipairs({6,12}) do
    crest(era,m,6)
    crest(era,m,9)
  end
end
-- A raised back edge can compress the last dash of a stop sign or an
-- avenue lip to one pixel. Extend it inward within its own cell only.
local function opaque(x,y)
  return app.pixelColor.rgbaA(image:getPixel(x,y))>0
end
for row=0,74 do
  for col=16,35 do
    local ox,oy=col*32,row*24
    for j=0,23 do for i=0,31 do
      local x,y=i+ox,j+oy
      if opaque(x,y) and not ((i>0 and opaque(x-1,y)) or (i<31 and opaque(x+1,y))
          or (j>0 and opaque(x,y-1)) or (j<23 and opaque(x,y+1))) then
        image:drawPixel(x+(i<16 and 1 or -1),y,image:getPixel(x,y))
      end
    end end
  end
end
spr:saveAs(masters.."/graded_roads.aseprite")
L.exportLayerPNG(spr,"Roads",out.."/graded_roads.png")
spr:close()
print("Five era roads exported")
