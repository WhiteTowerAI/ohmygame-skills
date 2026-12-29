-- Repaint the wind atlas in its existing clump slots. The alpha,
-- normal / snow coordinates, wood and the moving shadow all stay registered.
local P={}
local abs,min,max,floor=math.abs,math.min,math.max,math.floor
local function shades(C)
 return {C.jungle_deep,C.pine_deep,C.pine_shade,C.jungle_moss,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun}
end
-- Each tuft has a sun-facing shelf, a bend and a ragged underside.
-- x, y, extent, height, light. Slots are drawn from the trunk up.
local tall={
 [2]={{14,46,6,4,5},{20,43,6,5,7},{27,44,5,5,6},{35,43,6,5,5},{44,44,6,4,4},{48,47,4,4,4},{32,47,6,5,4},{20,47,5,4,5},{41,47,5,3,4}},
 [3]={{14,36,5,5,6},{21,34,6,4,7},{30,34,6,5,5},{40,33,6,5,5},{25,37,6,5,6},{36,37,6,4,4},{46,37,5,4,4}},
 [4]={{22,26,6,4,7},{30,24,6,5,6},{38,24,5,5,5},{46,28,5,4,4},{29,28,6,4,6},{38,28,6,5,5}},
 [5]={{22,18,5,5,6},{29,17,7,5,7},{39,18,6,5,4},{32,12,5,5,6},{37,14,4,4,5},{29,10,4,4,7},{33,6,3,5,6}}
}
local low={
 [2]={{15,42,7,5,6},{23,40,7,5,7},{34,40,7,5,6},{44,40,6,4,5},{48,43,4,5,5},{28,43,6,5,6},{39,44,5,4,4},{18,44,5,4,5}},
 [3]={{17,33,6,5,7},{26,31,7,5,7},{34,31,5,5,6},{44,32,6,5,5},{22,34,6,5,6},{36,34,6,5,5}},
 [4]={{21,24,6,5,7},{28,22,6,5,7},{39,24,6,5,5},{44,24,4,4,4},{34,19,6,6,6},{28,17,5,5,7},{32,13,4,5,7}}
}
local function tuft(x,y,tableau)
 local v=2
 for i,b in ipairs(tableau)do
  local u=x-b[1]
  local dx=abs(u)
  local h=y-b[2]-floor(dx*.47)+1
  if dx<=b[3] and h>=-1 and h<b[4]-floor(dx*.27) then
   local shadow=(u>0 and 1 or 0)+(dx>=b[3]-1 and 1 or 0)
   local tone=b[5]-shadow-(h<0 and 1 or floor(h*.78))
   if h<0 and dx>b[3]-2 then tone=1 end
   if u<0 and h==0 and dx<4 and i%3==2 then tone=tone+1 end
   if h==2 and dx<4 and (x+y+i)%2==0 then tone=tone-1 end
   if h==3 and dx<3 and (x+y+i)%2==0 then tone=tone-1 end
   v=max(1,tone)
  end
 end
 return min(8,v)
end
function P.woods(L,C,root,out)
 local ramp=shades(C)
 for i,kind in ipairs({"0_pine_tall","1_pine_short"}) do
  local src=Image{fromFile=root.."/godot/assets/iso/weather_maps/trees/tree_flora_trees_"..kind.."_atlas.png"}
  local spr=L.newSprite(src.width,64,{"Trunk","Inner branches","Needle clusters"})
  local canopy=i==1 and tall or low
  for slot=0,src.width//64-1 do
   local dest=L.getLayerImage(spr,({"Trunk","Inner branches","Needle clusters"})[min(3,slot+1)])
   for x=0,63 do for y=0,63 do
    local xx=slot*64+x
    local original=src:getPixel(xx,y)
    if L.isOpaque(original)then
     local c=original
     if slot==1 then
      c=(x<28 and y<43) and C.pine_deep or C.jungle_deep
     elseif slot>1 then
      c=ramp[tuft(x,y,canopy[slot])]
      if not L.isOpaque(src:getPixel(xx,y+1)) or not L.isOpaque(src:getPixel(xx+1,y)) and x>34 then
       c=C.ink
      elseif not L.isOpaque(src:getPixel(xx-1,y)) and x<26 then c=C.pine_deep end
     end
     dest:drawPixel(xx,y,c)
    end
   end end
  end
  local stem=out.."/pine"..(i-1)
  L.saveAndExport(spr,stem..".aseprite",stem..".png")
  spr:close()
 end
end

-- Small pines live in the cliff layer. Their silhouettes are staggered,
-- with openings between branches and short bands of adjacent-tone dither.
function P.hills(L,C,grove,paint,trees)
 local ramp=shades(C)
 for _,tree in ipairs(grove)do
  local x,y,d,t,seed=table.unpack(tree)
  local function brush(dx,h,col,up)
   paint(trees,x+dx,y-h,col,L.packNormal(dx*.12,up or .62,.88),d)
  end
  for h=0,t-1 do brush(0,h,h<3 and C.soil_dark or ramp[1])end
  if t>=18 then brush(-1,1,C.timber_mid);brush(-1,0,C.timber_dark) end
  local tiers=t>21 and 5 or t>13 and 4 or 3
  local step=(t-3)/tiers
  for k=1,tiers do
   local base=2+floor((k-1)*step)
   local w=max(1,floor((t-base)*.28+.7))
   local height=math.ceil(step)+2
   local shift=(seed+k*7)%5
   for u=-w,w do
    local dx=abs(u)
    local top=min(t-1-math.ceil(1.1*dx),base+height-math.ceil(dx*.86))
    local bottom=base+floor((w-dx)*.47)+(((u+shift)%4==1 and dx>1) and 1 or 0)
    if u==w and shift==0 then bottom=bottom+1 end
    for v=bottom,top do
     local value
     if v==bottom then value=1
     elseif u<0 and v>=top-1 then value=6
     elseif u<1 and v>bottom+1 then value=5
     elseif u>0 and v<top then value=2
     elseif u>0 then value=3
     else value=4 end
     if v==top and u<0 and k>1 and shift>1 then value=7 end
     if w>=4 and v==top-2 and dx<3 and (u+v+seed)%2==0 then value=max(2,value-1) end
     if dx==w and v<top then value=1 end
     if u<0 and v==bottom and dx==w then value=3 end
     brush(u,v,ramp[value],v==bottom and .22 or .75)
    end
   end
  end
  brush(0,t+1,ramp[5]);brush(0,t,ramp[6]);brush(0,t-1,ramp[5]);brush(1,t-2,ramp[3])
 end
end
function P.joinGround(L,stone,trees)
 local function solid(x,y)return L.isOpaque(stone:getPixel(x,y))end
 for y=1,stone.height-2 do for x=1,stone.width-2 do
  if solid(x,y) and not (solid(x+1,y) or solid(x-1,y) or solid(x,y+1) or solid(x,y-1)) then
   for _,d in ipairs({{0,1},{1,0},{-1,0},{0,-1}})do
    local u,v=x+d[1],y+d[2]
    if L.isOpaque(trees:getPixel(u,v))then stone:drawPixel(u,v,stone:getPixel(x,y));break end
   end
  end
 end end
end
return P
