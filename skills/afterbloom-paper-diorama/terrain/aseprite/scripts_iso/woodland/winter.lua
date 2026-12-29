-- On the five deciduous cells in the standard winter sheets, retain the
-- exact wood from the wind layers. Frost reveals the finest dormant tips.
-- Evergreens, rushes, undergrowth and both maple sheets are independent.
local shoots={
  blush={
    {14,30,11,27,10,22},{12,28,8,28,5,25},{11,32,8,32,6,36},
    {21,27,17,23,17,17},{18,24,13,20},{24,22,24,16,21,13},
    {20,20,20,14,17,11},{30,13,28,10,28,6},{29,11,32,8,35,7},
    {36,16,40,12,41,8},{36,19,34,15},{44,22,46,17,51,15},
    {42,27,47,25,50,20},{50,31,54,27,54,23},{51,34,55,34,57,37},
    {36,33,34,27},{38,29,41,23}
  },
  sweep={
    {10,29,7,25,4,24},{14,32,11,33,8,36},{14,26,11,21,7,20},
    {13,21,10,18,10,15},{17,17,14,13,10,13},{24,16,20,12,20,8},
    {21,13,24,10},{31,15,31,10,34,7},{27,22,27,16,25,14},
    {35,17,38,14,40,10},{38,26,42,22,48,21},{43,26,47,24,49,19},
    {44,35,42,32,42,28},{51,31,55,27,58,27},{49,36,55,35,58,38},
    {49,36,50,41},{17,34,14,37,14,40}
  },
  oak={
    {11,31,7,27,6,23},{10,30,6,31,4,34},{14,25,11,21,11,18},
    {16,22,18,17,17,13},{16,18,11,15},{21,28,20,21},{23,33,26,29},
    {26,15,21,12,20,9},{30,14,29,10,26,8},{32,15,34,10,37,9},
    {38,14,42,12,46,13},{41,20,44,18,45,15},{49,22,54,19,55,16},
    {52,30,56,26,59,25},{52,30,58,32,59,35},{46,34,52,36,54,39}
  },
  willow={
    {10,33,7,34,6,42},{11,30,6,30,5,36},{13,26,10,25,8,30,9,39},
    {15,35,14,39,14,46},{17,26,17,30,16,38},{20,23,15,22,12,26},
    {23,20,18,20,16,24},{23,27,24,33,23,40},{27,24,27,30,26,36},
    {31,17,28,15,25,16},{35,16,40,15,43,20},{39,22,43,22,45,27},
    {42,27,42,32,41,39},{46,32,46,38,47,43},{53,27,56,29,57,37},
    {52,31,51,36,51,46},{56,34,60,35,60,43}
  },
  cypress={
    {9,36,6,37,6,41},{10,36,12,38,12,43},{14,35,16,40,16,44},
    {11,29,7,31,5,34},{9,25,6,27,4,30},{13,16,10,16,9,22},
    {17,12,14,10,13,7},{22,10,19,7,19,4},{22,10,25,7,27,7},
    {25,14,31,12,33,15},{32,17,35,18,36,22},{29,23,34,22,36,25},
    {35,26,39,28,40,32},{40,35,44,36,44,40},{35,33,36,38,35,44},
    {29,34,30,39,30,43}
  }
}
-- These shorter terminal forks are visible under the leaves only in winter.
local spurs={
  oak={{11,31,10,35},{16,21,14,18},{22,29,24,25},{27,11,27,8},
       {34,10,33,7},{44,18,47,17},{54,19,56,20},{57,32,59,31}},
  blush={{10,26,7,24},{19,25,21,22},{20,15,23,13},{29,11,25,10},
         {35,16,36,12},{40,12,43,11},{46,17,46,14},{54,28,57,27},{49,36,53,39}},
  sweep={{10,18,8,18},{11,21,11,18},{20,12,17,11},{31,11,28,8},
         {37,15,41,14},{48,21,50,18},{54,28,54,24},{54,35,56,33}},
  willow={{8,30,9,35},{10,33,10,41},{18,34,19,40},{35,16,40,12},
          {41,16,45,18},{45,27,46,32},{50,31,49,40},{56,34,55,42}},
  cypress={{6,28,6,31},{16,27,13,25},{14,16,15,13},{30,12,30,10},
           {32,17,33,21},{35,25,34,29},{40,35,40,42},{30,39,28,41}}
}
local ledges={
  blush={{18,36,5},{26,40,5},{37,42,4},{42,34,4},{46,37,4},{30,25,3},{33,18,3}},
  sweep={{13,32,5},{23,38,6},{29,40,4},{35,35,5},{43,41,5},{50,35,3},{26,22,3}},
  oak={{15,33,6},{23,40,6},{31,41,5},{39,38,5},{46,34,7},{44,26,4},{26,25,4},{32,22,3}},
  willow={{11,33,4},{19,35,5},{25,39,4},{31,32,3},{39,35,5},{46,32,4},{52,31,5}},
  cypress={{9,36,4},{17,36,4},{16,27,4},{22,26,3},{28,34,5},{36,33,4},{23,19,4}}
}
return function(L,C,root,art,normals,shadow,name,col,width)
  local base=root.."/godot/assets/iso/weather_maps/trees/grove/"..name
  local rest=Image{fromFile=base..".png"}
  local light=Image{fromFile=base.."_n.png"}
  local x0=col*width
  local function mark(x,y,c,n)
    assert(x>0 and x<width-1 and y>0 and y<62)
    art:drawPixel(x0+x,y,c)
    normals:drawPixel(x0+x,y,n)
  end
  for x=0,width-1 do for y=0,63 do
    local u=L.isOpaque(rest:getPixel(x,y)) and x or x+width
    art:drawPixel(x0+x,y,rest:getPixel(u,y))
    normals:drawPixel(x0+x,y,light:getPixel(u,y))
    shadow:drawPixel(x0+x,y,0)
  end end
  local wood=L.packNormal(-.33,.39,.79)
  local ice=L.packNormal(-.23,.89,.4)
  local function solid(x,y) return L.isOpaque(art:getPixel(x0+x,y)) end
  local function twig(p,fine)
    for j=3,#p,2 do
      local a,b=p[j-2],p[j-1]
      local dx,dy=p[j]-a,p[j+1]-b
      local count=math.max(math.abs(dx),math.abs(dy))
      local px,py=a,b
      for k=0,count do
        local x=a+math.floor(dx*k/count+.5)
        local y=b+math.floor(dy*k/count+.5)
        if x~=px and y~=py and not solid(px,y) then mark(px,y,fine and C.ink_sepia or C.soil_dark,wood) end
        if not solid(x,y) then
          local tip=k==count and j==#p-1
          local c=tip and C.steel_mid or (fine or (k==1 and dy<0)) and C.soil_warm or C.soil_dark
          mark(x,y,c,wood)
        end
        px,py=x,y
      end
    end
  end
  for _,p in ipairs(shoots[name]) do twig(p,false) end
  for _,p in ipairs(spurs[name]) do twig(p,true) end
  -- Accumulation follows the supporting branch a pixel at a time. Leave
  -- the exposed side of a vertical twig bare.
  for _,step in ipairs(ledges[name]) do
    local x,y,w=table.unpack(step)
    for i=1,w do
      local u=x+i-1-w//2
      for v=y-4,y+1 do
        if not solid(u,v) and solid(u,v+1) then
          mark(u,v,i==w and C.steel_light or C.paper_edge,ice)
          if i>1 and i<w and not solid(u,v-1) then mark(u,v-1,C.paper_ivory,ice) end
          break
        end
      end
    end
  end
end
