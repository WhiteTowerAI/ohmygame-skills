-- A long sand drift over the original copper deposit. Ground registration
-- uses the same 2:1 pixels and 8px steps as the riverbank terrain.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(app.fs.joinPath(dir,"iso_bldg_lib.lua"))
local root=L.init()
local out=root.."/godot/assets/iso/sprites/"
local W,H=256,192
local sin,cos,fl,min,max,abs=math.sin,math.cos,math.floor,math.min,math.max,math.abs
local function rn(x) return fl(x+.5) end
local function sat(x) return min(1,max(0,x)) end
local function ease(x) x=sat(x); return x*x*(3-2*x) end
local function mix(a,b,t) return a+t*(b-a) end
local C={}
for i,e in ipairs(L.ORDER) do C[i-1]=e.px end
local g={"1110000001122334","1110000011123344","1100000112223444","1000000122223344",
  "0000001122222334","0000011222212333","0000112222212222","0001112222211122",
  "0011111111211111","0011111111111111","0111111111111111","1111111111111111","1111111111111111"}
local function ground(u,v)
  local a,b=7+(u+8)/16,8+(v+8)/16
  local i,j=fl(a),fl(b)
  local function h(x,y) return tonumber(g[y]:sub(x,x)) end
  return 8*(mix(mix(h(i,j),h(i+1,j),a-i),mix(h(i,j+1),h(i+1,j+1),a-i),b-j)-1)
end
local function ridge(u,v)
  -- Wind from the north eases sand up over the ledge. Shorter curls
  -- taper out toward the sides. None of the underlying stone is exposed.
  local t=(u-18)/72
  local spine=-20+21*t*t-6.4*sin(.047*u-.12)+1.5*sin(u*.093)
  local inland=-56+max(0,1-u*.051)*11
  local edge=max(inland,-55,-62-u,-38-u*0.76)
  if u< -24 then edge=max(edge,-41-u*.62) end
  local depth=(v-spine)
  local left=ease((u+55)/42)
  local amount=(20.5+1.3*cos(u*.135))*sat(1-t*t)^1.28*left
  local slope=depth<0 and ease((v-edge)/max(1,spine-edge))^.68 or (1-ease((v-spine)/max(1,7-spine))^.69)
  local h=amount*slope
  local curl=-49+sin((u+9)*.065)*6
  local second=8.5*sat(1-((u-34)/35)^2)*ease(1-abs(v-curl)/(v<curl and 17 or 24))
  second=second*ease((v+55)/13)
  if second>h then h=second; depth=v-curl end
  local tail=4*ease(1-abs(v+4+sin(u*.055)*3)/13)*ease(1-abs(u-77)/42)
  if tail>h then h=tail; depth=v+6 end
  local taper=min(ease((u+55)/13),ease((120-u)/15),ease((8-v)/7),
    ease((v+56)/11),ease((u+v+51)/11),ease((42-u*.28+v)/12))
  -- A narrow, low east tongue follows a natural gap between the rock props.
  if u>54 then taper=mix(taper,min(ease((8-v)/6),ease((v+24)/10),ease((119-u)/18)),ease((u-54)/12)) end
  if u>58 then taper=taper*mix(1,ease((v+8)/6),ease((u-58)/14)) end
  if u< -38 then taper=taper*ease((v+8)/6) end
  if u< -22 then taper=taper*ease((v+24)/8) end
  if u< -6 then taper=taper*ease((v+40)/8) end
  return h*taper,depth
end
local Y,raised,grade={},{},{}
local function key(u,v) return (v+92)*190+u+60 end
local starts={8,8,-8,-24,-40,-56}
local ends={40,40,72,72,88,120}
for u=-57,121 do for v=-89,9 do
  local row=1+fl((v+88)/16)
  local h,s=0,0
  if starts[row] and u>=starts[row] and u<ends[row] then h,s=ridge(u,v) end
  -- The secondary ripple is entirely on the booked, inland finger.
  if v< -50 and u>=8 and u<40 then
    local lip=-67+.025*(u-22)^2
    local drift=6*ease(1-abs(u-24)/16)*ease(1-abs(v-lip)/17)
    if drift>h then h=drift; s=v-lip end
  end
  local k=key(u,v)
  Y[k]=ground(u,v)+h
  raised[k]=h
  grade[k]=s
end end
local function turn(i,u,v)
  if i==1 then return -v,u elseif i==2 then return -u,-v elseif i==3 then return v,-u end
  return u,v
end
local function tint(u,v,h,d)
  local long=sin(u*.132+v*.09)+sin(v*.14-u*.044)
  local near=d+long*.51
  local salt=L.hash(fl(u/4),fl(v/2),52)%100
  local c
  if near<0 then
    c=near< -9 and 79 or near< -3 and 89 or 37
    if near< -4 and near%4.1<.86 and salt<58 then c=80 end
  else
    c=near<3.4 and 77 or near<9 and 78 or 79
    if near>8 and near<17 and near%4.1<.95 and salt<75 then c=78 end
    if near>=14 and near<17 and u>17 and u<38 then c=80 end
  end
  if near>-.38 and near<.66 then c=37 end
  if h<6 and (d< -1.2 or d>1.3) then c=d>0 and 78 or 79 end
  if h<3.5 then c=(salt<24 and 78 or 79) end
  if h<.28 or h<2.2 and salt>h*43 then return nil end
  return c
end
for i=0,3 do
  local spr,day,mask,norm=L.newBuildingSprite(W,H)
  spr.layers[2].name="Buried tile (pick only)"
  local zbuf={}
  for u=-56,119 do for v=-88,7 do
    local k=key(u,v)
    local c=tint(u,v,raised[k],grade[k])
    if c then
      local a,b=turn(i,u,v)
      local x,y=128+a-b,124+fl((a+b)/2)
      local h=rn(Y[k])
      local lo=rn(min(Y[k],Y[k-1],Y[k+1],Y[k-190],Y[k+190],Y[k-191],Y[k+191],Y[k-189],Y[k+189]))
      local dx,dy=turn(i,Y[k-1]-Y[k+1],Y[k-190]-Y[k+190])
      local n=L.packNormal((dx-dy)*.25,.78,.62+(dx+dy)*.14)
      for z=lo,h do
        local sy=y-z
        local depth=2*(a+b)+z
        local at=sy*W+x
        if (zbuf[at] or -1e6)<depth then
          zbuf[at]=depth
          day:drawPixel(x,sy,C[c])
          norm:drawPixel(x,sy,n)
          mask:drawPixel(x,sy,(u>=-8 and u<8 and v>=-8 and v<8) and app.pixelColor.rgba(255,255,255,255) or L.TRANSPARENT)
        end
      end
    end
  end end
  for y=1,H-2 do for x=1,W-2 do
    local k=y*W+x
    if zbuf[k] and not(zbuf[k-1] or zbuf[k+1] or zbuf[k-W] or zbuf[k+W]) then
      day:drawPixel(x,y,0) norm:drawPixel(x,y,0) mask:drawPixel(x,y,0)
    end
  end end
  -- From behind the sand crest fully covers the former cliff tile.
  -- Project the surveyed footprint to the visible column of sand. This
  -- is an invisible CPU pick mask and is never included in the day art.
  if i==1 or i==2 then
    mask:clear(L.TRANSPARENT)
    for dx=-13,13 do
      local x=128+dx
      local limit=rn((1-abs(dx)/15)*6)
      for y=48,170 do
        if L.isOpaque(day:getPixel(x,y)) then
          for j=0,limit*2 do
            local b=y+7-limit+j
            if L.isOpaque(day:getPixel(x,b)) then
              mask:drawPixel(x,b,app.pixelColor.rgba(255,255,255,255))
            end
          end
          break
        end
      end
    end
  end
  local stem="dune_cut_r"..i
  L.finalizeNormalMap(day,norm)
  spr:saveAs(root.."/aseprite/iso/"..stem..".aseprite")
  L.exportImagePng(day,out..stem..".png")
  L.exportNormalPng(norm,out..stem.."_n.png")
  L.exportNormalPng(mask,out..stem.."_pick.png")
  L.N=nil
  spr:close()
  print(stem)
end
