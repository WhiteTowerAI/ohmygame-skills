-- The hooked tips of the fjord wall pines and the narrow Alpine leaders.
-- Stagger the whorls and split the low shelves to let the sky through.
local plan={
  spire={
    {2,31,38,16,11,6,4,0},{2,32,36,6,16,3,5,-1},
    {3,31,29,12,9,4,5,1},{3,32,25,7,13,3,6,0},
    {4,32,18,9,8,5,3,1},{5,32,11,6,5,2,4,1}
  },
  fjord_tall={
    {2,32,39,16,16,4,6,0},{2,31,36,12,9,4,4,-1},
    {3,33,30,17,11,6,3,0},{3,34,26,7,12,3,5,-1},
    {4,34,20,10,12,3,6,1},{5,36,12,9,6,5,4,1}
  },
  fjord_short={
    {2,32,37,14,18,5,6,0},{2,31,34,10,11,4,3,-1},
    {3,30,28,13,13,5,4,1},{4,29,20,7,10,3,6,1}
  }
}
local tips={
  {"..6","56654","5554444","43433333","33322132","2221..11"},
  {"...65","6556555","44455433","334333332","22232221","1..11"},
  {"....66","56665554","555444432","33323333","22112222","1...1"},
  {".66","56655","5555434","44333333","2231222","1..1..1"}
}
local function round(v) return math.floor(v+.5) end
return function(t)
  for j,b in ipairs(plan[t.name]) do
    local slot,x,y,w,e,left,right,lit=table.unpack(b)
    for _,side in ipairs{1,-1} do
      local dx=side>0 and e or w
      local dy=side>0 and right or left
      local shade=side>0 and -1 or lit
      local shape=1+(j+(side>0 and 1 or 0))%4
      local offset=math.max(0,dx-7)
      local function drop(k) return round(k*dy/dx) end
      for i=0,offset+3 do
        local u=x+i*side
        local v=y+drop(i)
        local size=6+((j+i)%5==1 and 1 or 0)
        for k=0,size do
          local level=({6,5,5,4,3,3,2,2})[k+1]
          t.leaf(slot,u,v+k,level+shade)
        end
      end
      t.patch(slot,x+side*offset,y+drop(offset),tips[shape],side,shade)
      if dx>=10 then
        t.patch(slot,x+side*(offset//2),y+drop(offset//2)-1,{"..65",".6655","55544","4443","332"},side,shade)
      end
    end
    if j%2==1 then t.patch(slot,x-4,y+3,{"..555","555544","43443333","333332","23222","..12"}) end
  end
  if t.name=="spire" then
    t.patch(5,28,3,{"....6","....66","...564","...555","...553","..65443",".555433",".5554443","665454334","544433333","4433332222","33332212",".221112"})
  elseif t.name=="fjord_tall" then
    t.patch(5,32,5,{".....65","....665","...6655","...65433","..655443",".56554434","655554433","5444333332","443333232","23322221","..2111"})
  else
    t.patch(4,24,12,{".....5","....665","...56544","...65444","..655443","..6554333","555544344","5554444333","4444333322","333333222",".2212211"})
  end
end
