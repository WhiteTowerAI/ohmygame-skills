-- A single stone horn and the near lip of its pass. Coordinates a,b are the
-- two ground diagonals in native pixels. Every view samples this same relief.
local L=dofile(app.fs.joinPath(app.fs.filePath(debug.getinfo(1,"S").source:sub(2)),"iso_lib.lua"))
local root,C=L.init()
local dir=assert(app.params["out"])
local function save(path,s)
 local f=assert(io.open(dir.."/"..path,"w")); f:write(s);f:close()
end
local floor,ceil,abs,sqrt,sin,cos,min,max=math.floor,math.ceil,math.abs,math.sqrt,math.sin,math.cos,math.min,math.max
local function clamp(x,a,b) return min(max(x,a),b) end
local function smooth(d) d=clamp(d,0,1);return d*d*(3-2*d) end
local function hash(x,y)
 local v=((x*119323+y*912931+8123)~(x*720221-y*193))&0xffffffff
 v=((v~(v>>13))*2246822519)&0xffffffff
 return ((v~(v>>16))&0xffff)/32767.5-1
end
local function noise(x,y)
 local i,j=floor(x),floor(y)
 local a,b=smooth(x-i),smooth(y-j)
 return (hash(i,j)*(1-a)+hash(i+1,j)*a)*(1-b)+(hash(i,j+1)*(1-a)+hash(i+1,j+1)*a)*b
end
local function turn(a,b,r)
 if r==0 then return a,b elseif r==1 then return -b,a elseif r==2 then return -a,-b end
 return b,-a
end
local function key(x,y) return (y+500)*1024+x+500 end
local base,hm={},{}
local function face(A,B,D)
 local a,b=A[1],A[2]
 local x1,y1,x2,y2=B[1]-a,B[2]-b,D[1]-a,D[2]-b
 local det=x1*y2-x2*y1
 if abs(det)<0.001 then return end
 for j=floor(min(b,B[2],D[2])),ceil(max(b,B[2],D[2])) do
  for i=floor(min(a,B[1],D[1])),ceil(max(a,B[1],D[1])) do
   local u,v=((i-a)*y2-(j-b)*x2)/det,((j-b)*x1-(i-a)*y1)/det
   if u>=-0.0001 and v>=-0.0001 and u+v<=1.0001 then
    local k=key(i,j)
    base[k]=max(base[k] or 0,A[3]+u*(B[3]-A[3])+v*(D[3]-A[3]))
   end
  end
 end
end
local prev
local function crown(x,y,rotate,radii,levels)
 local ring={}
 for i=1,#radii do
  local theta=rotate+2*math.pi*(i-1)/#radii
  ring[i]={x+cos(theta)*radii[i],y+sin(theta)*radii[i],levels[i]}
 end
 if prev then
  for i=1,#ring do
   local j=i%#ring+1
   face(prev[i],prev[j],ring[i]);face(ring[i],prev[j],ring[j])
  end
 end
 prev=ring
end
-- Cornice, four broken aretes, two cirques, apron. The western crest
-- rises again in the middle distance while the eastern one drops sharply.
crown(-27,-15,-.27,
 {3,2,1,1,2,2,3,4,4,2,2,1,1,2,3,3},
 {189,190,191,191,192,192,191,189,188,188,189,191,191,191,191,190})
face(prev[1],prev[5],prev[9]);face(prev[1],prev[9],prev[13])
crown(-21,-12,-.23,
 {16,10,9,10,15,12,8,11,12,10,10,12,17,12,10,13},
 {174,170,168,171,175,170,165,169,176,175,169,168,177,171,168,170})
crown(-12,-5,-.15,
 {39,26,22,27,37,29,23,28,32,24,21,30,39,28,23,30},
 {148,115,111,128,136,117,107,119,132,128,129,134,149,135,110,124})
crown(-6,-5,-.10,
 {67,48,44,46,65,49,39,48,64,49,40,46,58,49,42,48},
 {91,76,68,81,99,80,61,77,102,74,74,81,109,86,67,74})
crown(-2,0,-.19,
 {86,76,63,75,90,78,62,84,91,80,61,76,82,68,69,70},
 {107,72,44,54,71,49,38,65,74,54,62,48,86,51,49,67})
crown(-1,2,-.11,
 {133,105,93,111,139,95,91,102,119,113,109,106,133,113,89,118},
 {44,37,26,28,44,31,19,31,61,43,27,29,67,36,19,41})
crown(0,0,-.15,
 {158,144,133,146,167,129,113,138,157,145,125,161,161,140,135,158},
 {18,9,7,13,17,5,6,8,23,13,12,20,18,11,8,17})
crown(0,0,-.18,
 {210,182,165,186,196,161,135,156,201,187,170,195,214,167,156,189},
 {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0})
local function mound(a,b,x,z,r,t,h)
 return h*smooth(1-sqrt(((a-x)/r)^2+((b-z)/t)^2))
end
local function at(a,b) return hm[key(a,b)] or 0 end
local function survey()
 for b=-227,227 do for a=-227,227 do
  local k=key(a,b)
  local warp=noise(a/20,b/24)*3+noise((a-b*.3)/7,b/10)*1.4
  local f=base[key(floor(a+warp+.5),floor(b+noise(b/18,a/16)*3+.5))] or 0
  local edge=201-(b-a)+6*noise(a/30,b/27)
  local h=f*smooth((edge+5)/79)
  h=h+mound(a,b,-22,116,51,57,13)+mound(a,b,-116,27,40,46,12)
  h=h+mound(a,b,99,-69,65,55,21)+mound(a,b,-67,-106,57,85,22)
  if h>0 then
   h=h+smooth(h/3)*smooth((28-h)/10)*(noise(a/27,b/17)*4+noise(a/9,b/11)*2)
   local s=clamp((h-12)/45,0,1)
   local v=a+f*.28
   local u=b+f*.19
   local fracture=noise(v/12,u/13)*5+noise((v+u*.58)/4,u/7)*2.6+noise(a/3,b/3)*.8
   local thin=math.max(0,1-abs(noise((a+b*.8)/9,(b-a*.6)/23)) * 4)
   h=h+smooth(h/14)*(fracture*(.38+.62*s)-thin*s*2.4)*smooth((194-h)/28)
   hm[k]=max(0,h)
  end
 end end
end
survey()
-- Survey the underlying walkable grid at shared tile corners. The cliff
-- core rises above the engine's last terrain tier and is reserved rock.
local corners,blocked={},{}
for z=-10,10 do for x=-10,10 do
 local h=at((x-z)*16,(x+z-1)*16)
 local v=math.min(7,math.floor(h/8+.5))
 if v>0 then corners[key(x,z)]=v end
end end
for step=1,7 do
 for k,v in pairs(corners) do
  for _,i in ipairs({-1025,-1024,-1023,-1,1,1023,1024,1025}) do v=min(v,(corners[k+i] or 0)+1) end
  corners[k]=v
 end
end
local data={corners={},rock={}}
for z=-10,10 do for x=-10,10 do
 local v=corners[key(x,z)]
 if v then data.corners[#data.corners+1]={x,z,v+1} end
 if at((x-z)*16,(x+z)*16)>12 then data.rock[#data.rock+1]={x,z} end
end end
save("profile.json",json.encode(data))
local W,H,ox,oy=480,352,240,226
local pal={
 {C.coal_mid,C.steel_dark,C.window_glass,C.steel_mid,C.stone_shade,C.stone_mid,C.stone_light,C.stone_sun},
 {C.tunic_navy,C.window_glass,C.glass_tint,C.steel_light,C.stone_sun,C.water_foam,C.paper_ivory},
 {C.pine_deep,C.pine_shade,C.jungle_moss,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
}
-- Altitude and aspect control where snow survives. The dark ribs split
-- open towards the foot. Fractures change pitch below the arête.
local function material(a,b,h,x,d,r)
 local function deriv(step)
  local aa,bb=turn(step,0,(4-r)%4)
  local p=(at(a+aa,b+bb)-at(a-aa,b-bb))/(2*step)
  local q=(at(a-bb,b+aa)-at(a+bb,b-aa))/(2*step)
  return p,q
 end
 local p,q=deriv(4)
 local s,t=deriv(1)
 local l,m=deriv(9)
 local nx,ny=p*.57+l*.33+s*.1,q*.57+m*.33+t*.1
 local slope=sqrt(nx*nx+ny*ny)
 local light=(.67*nx+.83-.19*ny)/sqrt(1+slope^2)
 local grain=noise(a/3.7,b/3.7)
 local line=noise(a/10+h*.22,b/8+h*.08)
 local band=sin((h+a*.22-b*.12+grain*1.7)*.74)
 local near=at(a+4,b)+at(a-4,b)+at(a,b+4)+at(a,b-4)
 local lip=clamp(h-near*.25,-2,2)
 local grade=(a*.32-b*.18+h)*.44
 local shelf=sin(grade*.65+grain*.56+line*.92)
 local cleft=noise((a+.4*h)/4,(b-.1*h)/15)
 local tint=light*.90+grain*.05+line*.083+lip*.084+band*.046+shelf*.08+cleft*.115-.07
 local k=1
 local faceIce=noise(a/13,b/19)*13+noise(a/6,b/7)*5
 local snow=h+faceIce+14*line+band*4-min(44,slope*12)-lip*8-5*cleft
 if h>=178 or snow>70 or (h>48 and slope<.84 and snow>48) or (h>38 and h<82 and line>.32 and slope<1.12 and lip<.12) then
  k=2
 elseif h < 35+noise(a/30,b/23)*14+grain*4 and (slope<1.08+line*.25 or h<9) then
  k=3
 end
 local val=floor(3.2+3.8*tint)
 if k==2 then val=floor(3.6+3.4*tint+min(1,(h-130)/72)) end
 if k==3 then
  val=floor(2.25+4.2*tint+grain*.6)
  if h<4 then val=floor(5.7+line*.9+grain*.9) end
 end
 if k==1 and h<24 and tint>.6 then val=val-1 end
 if k==1 and shelf<-.88 and slope>.82 then val=val-1 end
 if k==3 and h<4 then val=floor(6.2+line*.78+grain*.7) end
 return k,clamp(val,1,#pal[k]),nx,ny
end
local low=false
local function bake(r)
 local spr=L.newSprite(W,H,{"Pasture","Gneiss","Firn","Rim","Tree line","Normal"})
 local imgs={}
 for i,name in ipairs({"Pasture","Gneiss","Firn","Rim","Tree line","Normal"}) do imgs[i]=L.getLayerImage(spr,name) end
 local pix={}
 local function lookup(x,d) return turn(x,d,(4-r)%4) end
 local function idx(x,y) return y*W+x end
 local function hit(x,y) return pix[idx(x,y)] end
 for x=-226,226 do
  local prevY
  for d=-226,226 do
   local a,b=lookup(x,d)
   local h=at(a,b)
   local y=oy+floor(d*.5-h+.5)
   if h>.68 and h>.75+noise(a/5,b/4)*.65 then
    local k,v,p,q=material(a,b,h,x,d,r)
    if low and k==1 then v=clamp(v-1,2,6) end
    local cast=false
    for t=5,138,4 do
      local sx,sd=lookup(x-t,d-t)
      if at(sx,sd)>h+t/.72+1.5 then cast=true;break end
    end
    if cast and (v>2 or k==1) then v=max(1,v-1) end
    local top=prevY and min(y,prevY+1) or y
    local bottom=prevY and max(y,prevY-1) or y
    if y<bottom then top=y end
    for row=top,bottom do
     pix[idx(x+ox,row)]={k,v,p,q,d,h}
    end
   end
   prevY=y
  end
 end
 for i,o in pairs(pix) do
  local x,y=i%W,i//W
  local k,v,p,q,d,h=table.unpack(o)
  local layer=({2,3,1})[k]
  local col=pal[k][v]
  local across=0
  if h>70 and k~=3 then
   local strata=.7*noise((x+y*.42)/10,(y-x*.22)/3.6)+.55*noise((x-y*.16)/7,(y+x*.23)/6)
   if strata<-.53 then v=max(1,v-1) end
   if strata>.62 then v=min(#pal[k],v+1) end
   if k==2 and h<147 and strata<-.82 then k=1;layer=2;v=max(2,v-1) end
   col=pal[k][v]
  end
  for _,j in ipairs({-W,W,-1,1}) do
   local near=pix[i+j]
   if near then
    across=across+1
   end
  end
  if across>0 and (h>4 or noise(x/4,y/3)+.2*noise(x/9,y/7)<h*.35-.22) then
   if h>18 then
    local upl=pix[i-W]
    if not upl or (upl[5]<d-22 and k~=3) then
     layer=4
     col=k==2 and C.steel_mid or C.ink_sepia
    elseif pix[i+1] and pix[i+1][5]<d-14 and v<5 then
     layer=4;col=C.coal_mid
    end
   end
   imgs[layer]:drawPixel(x,y,col)
   imgs[6]:drawPixel(x,y,L.packNormal(-p,1,max(.2,.55-q)))
  end
 end
 local function dab(x,y,col,p,q)
  if x>=0 and x<W and y>=0 and y<H then
   imgs[5]:drawPixel(x,y,col)
   imgs[6]:drawPixel(x,y,L.packNormal(p,q,1))
  end
 end
 local function pine(x,y,tall,seed)
  local origin=y
  for j=0,2 do
   for i=-1,tall*.3-j do
    dab(x+i,y+j-1+floor(i*.5),j==0 and C.pine_shade or C.grass_ao,0,1)
   end
  end
  dab(x-1,y,C.soil_mid,-.2,0)
  for t=1,tall do
   local ww=max(0,(1-t/tall)*tall*.244)
   local teeth=((t+seed)%4)/4
   local w=floor(ww*(1.22-teeth*.45)+hash(seed,t)*.68+.38)
   if t<tall*.15 then
    dab(x,y-t,C.soil_dark,.1,0);dab(x-1,y-t,C.timber_mid,-.3,0)
   else
    for j=-w,w do
     local lit=hash(seed+floor(j*.56),floor(t*.53))*.32-j/max(1,ww)*.49+t/tall*.36-teeth*.13
     local c=lit>.74 and C.pine_sun or lit>.36 and C.pine_mid or lit>-.03 and C.pine_shade or C.pine_deep
     if t==tall then c=C.pine_mid end
     dab(x+j,y-t,c,j/max(ww,1),.6)
    end
   end
  end
 end
 local trees={}
 -- Clumps follow the breaks in the scree at the mouths of the gullies.
 for _,g in ipairs(low and {{-41,-48,8},{28,34,7},{-23,-5,5}} or {{-128,-74,14},{-73,-131,12},{-32,-142,9},{38,-139,11},{87,-87,15},
  {122,-56,11},{147,5,14},{114,70,13},{69,94,9},{-146,19,13},{-101,58,14},{-62,108,11},{-27,140,13},{40,124,10}}) do
  for j=1,g[3] do
   local a=g[1]+floor(hash(g[1],j)*26)
   local b=g[2]+floor(hash(g[2],j)*21)
   local h=at(a,b)
   local xx,dd=turn(a,b,r)
   if h>2 and h<31 and b-a<177 then
    trees[#trees+1]={xx+ox,oy+floor(dd*.5-h+.5),dd,floor((low and 13 or 21)+hash(a,b)*8+(18-h)*.44),a+b*3}
   end
  end
 end
 table.sort(trees,function(a,b) return a[3]<b[3] end)
 for _,ar in ipairs(trees) do
  local o=hit(ar[1],ar[2])
  if o and o[5]<ar[3]+7 and o[1]==3 then pine(ar[1],ar[2],ar[4],ar[5]) end
 end
 -- Remove orphan alpha left by a fading meadow or the last bough.
 local function solid(x,y) return x>=0 and y>=0 and x<W and y<H and L.isOpaque(imgs[6]:getPixel(x,y)) end
 for y=1,H-2 do for x=1,W-2 do
  if solid(x,y) and not (solid(x-1,y) or solid(x+1,y) or solid(x,y+1) or solid(x,y-1)) then
   for j=1,6 do imgs[j]:drawPixel(x,y,L.TRANSPARENT) end
  end
 end end
 -- At a one-pixel contact, carry the accent on its adjacent mass. This
 -- keeps each separately editable layer connected without changing the
 -- composite, including the tiny sky gaps in the canopies.
 local dirs={{1,0},{0,1},{-1,0},{0,-1}}
 for y=1,H-2 do for x=1,W-2 do
  if solid(x,y) then
   for k=5,1,-1 do
    local original=imgs[k]:getPixel(x,y)
    if L.isOpaque(original) then
     local adjacent,other=false,0
     for _,d in ipairs(dirs) do
      local a,b=x+d[1],y+d[2]
      if L.isOpaque(imgs[k]:getPixel(a,b)) then adjacent=true;break end
      if other==0 then
       for j=1,5 do if L.isOpaque(imgs[j]:getPixel(a,b)) then other=j;break end end
      end
     end
     if not adjacent and other>0 then
      local visible=original
      for j=5,k+1,-1 do
       local px=imgs[j]:getPixel(x,y)
       if L.isOpaque(px) then visible=px;break end
      end
      imgs[k]:drawPixel(x,y,L.TRANSPARENT)
      imgs[other]:drawPixel(x,y,visible)
     end
    end
   end
  end
 end end
 spr.layers[6].isVisible=false
 local stem=dir..(low and "/lip" or "/ridge")..r
 L.saveAndExport(spr,stem..".aseprite",stem..".png")
 L.exportLayerPNG(spr,"Normal",stem.."_n.png")
 spr:close()
 print("SLOPE",r)
end
for r=0,3 do bake(r) end
-- A grassy spur beyond the road, cut back where the stream bends.
low=true
hm={}
for b=-106,106 do for a=-106,106 do
 local x,z=(a+b)/32,(b-a)/32
 local ledge=abs(z+.27*sin(x*1.8)+.27*noise(a/9,b/14))
 local drop=smooth((1.6-z)/.84)*smooth((z+1.5)/.76)
 local h=23*smooth(1-ledge/2.35)*smooth(1-abs(x+.4)/4.2)
 h=h+mound(a,b,22,35,46,36,10)+mound(a,b,-39,-53,22,33,12)
 hm[key(a,b)]=max(0,h*drop*(1+noise(a/8,b/12)*.19))
end end
for z=-2,1 do for x=-5,5 do
 local f=at((x-z)*16,(x+z-1)*16)
 if z>=0 and f>3.9 then data.corners[#data.corners+1]={x-3,z+10,2} end
 if at((x-z)*16,(x+z)*16)>10 then data.rock[#data.rock+1]={x-3,z+10} end
end end
save("profile.json",json.encode(data))
for r=0,3 do bake(r) end
print("ALPINE COMPLETE",#data.corners,#data.rock)
