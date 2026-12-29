local dir=app.fs.filePath(debug.getinfo(1,'S').source:sub(2))
local L=dofile(dir.."/../../scripts_iso/iso_lib.lua")
local root,C=L.init()
local cluster=dofile(dir.."/clusters.lua")
local out=assert(app.params.out)
local floor,ceil,abs,min,max,sqrt,sin,cos,exp=math.floor,math.ceil,math.abs,math.min,math.max,math.sqrt,math.sin,math.cos,math.exp
local tau=math.pi*2
local W,H,A,B=1328,796,664,432
local function clamp(t) return min(1,max(0,t)) end
local function curve(t) t=clamp(t);return t*t*(3-2*t) end
local function mix(a,b,f) return a+(b-a)*f end
local lut={}
for i=0,65535 do
 local v=((i+974)*2246822519)&0xffffffff
 v=((v~(v>>13))*3266489917)&0xffffffff
 lut[i]=((v~(v>>16))&65535)/32767.5-1
end
local function hash(x,y) return lut[(x*71+y*587)&65535] end
local function noise(x,y)
 local i,j=floor(x),floor(y)
 local u,v=curve(x-i),curve(y-j)
 local k=71*i+587*j
 return (lut[k&65535]*(1-u)+lut[(k+71)&65535]*u)*(1-v)+(lut[(k+587)&65535]*(1-u)+lut[(k+658)&65535]*u)*v
end
local function turn(x,y,r)
 if r==0 then return x,y elseif r==1 then return -y,x elseif r==2 then return -x,-y end
 return y,-x
end
local function round(x) return floor(x+.5) end
-- One shallow 3D branching scaffold per plant. Rotate it before making
-- stepped crowns, weathered limbs, blade arcs and tiny flower sprays.
local w,h,cx,cy,n=112,88,56,71,12
local pine={C.jungle_deep,C.pine_deep,C.jungle_shade,C.pine_shade,C.jungle_mid,C.pine_sun,C.grass_mid,C.grass_sun}
local thorn={C.pine_deep,C.jungle_shade,C.pine_shade,C.pine_mid,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
local myrtle={C.jungle_deep,C.jungle_shade,C.jungle_moss,C.jungle_mid,C.copper_patina,C.jungle_sun,C.jungle_hi,C.grass_tip}
local dry={C.soil_warm,C.grass_ao,C.grass_shade,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip,C.ochre_light}
local rush={C.jungle_deep,C.pine_deep,C.pine_shade,C.grass_ao,C.grass_shade,C.grass_mid,C.grass_sun,C.grass_tip}
local bark={C.ink_sepia,C.soil_mid,C.soil_warm,C.soil_hi,C.canyon_dust}
local log={C.slate_dark,C.soil_warm,C.slate_light,C.canyon_dust,C.stone_light}
local blossom={{C.sakura_deep,C.sakura_mid,C.sakura_light,C.sakura_hi},{C.jungle_blossom,C.sakura_mid,C.sakura_light,C.paper_edge},
 {C.ochre_mid,C.ochre_light,C.emit_gold,C.emit_core},{C.stone_shade,C.paper_edge,C.paper_cream,C.emit_gold}}
local function render(r,f,id)
 local im=Image(w,h,ColorMode.RGB)
 local phase=tau*f/n+.81*id
 local wind=sin(phase)*.78+.3*sin(2*phase+1.5)
 local gust=turn(1,.36,r)
 local function seed(i,j) return hash(i*3+id*11,j*5+id*17) end
 local function put(x,y,col)
  local i,j=round(x)+cx,round(y)+cy+(id<=4 and 8 or 0)
  if i>=0 and i<w and j>=0 and j<h then im:drawPixel(i,j,col) end
 end
 local function line(x,y,u,v,col,wide)
  local q=ceil(max(1,abs(u-x),abs(v-y)))
  for k=0,q do
   local px,py=x+(u-x)*k/q,y+(v-y)*k/q
   put(px,py,col)
   if wide then put(px-1,py,col) end
  end
 end
 local function point(a,b,z)
  local i,j=turn(a,b,r)
  return round(i),round(.5*j-z)
 end
 local function limb(a,b,width,pal)
  local x,y=point(table.unpack(a))
  local u,v=point(table.unpack(b))
  local k=width//2
  for j=0,width-1 do
   local hgt=abs(u-x)>abs(v-y)
   local dx,dy=hgt and 0 or j-k,hgt and j-k or 0
   local val=hgt and j or width-1-j
   line(x+dx,y+dy,u+dx,v+dy,pal[val==0 and 1 or val==width-1 and 5 or val==1 and 2 or 3])
  end
 end
 local function knot(x,y,size,k,pal,lit,roundness)
  local ry=size*roundness
  for j=-ceil(ry)-2,ceil(ry)+2 do
   for i=-ceil(size)-2,ceil(size)+2 do
    local t=i/size
    local v=j/ry
    local q=noise((i+k*11)*.34,(j+id*27)*.48)
    local fleck=seed(i+k,j)
    local edge=1-t*t-v*v+.36*q+.23*fleck
    if edge>0 then
     local step=noise(i*.61+9*k,j*.58+4*id)
     local a=3.6+lit-1.16*t-2.51*v+1.16*q+.81*step+.34*fleck
     if edge<.16 and v>-.33 then a=a-1.2 end
     if a%1>.44 and a%1<.63 then a=a+((i+j)%2==0 and .41 or -.23) end
     put(x+i,y+j,pal[max(1,min(#pal,floor(a+.51)))])
    end
   end
  end
 end
 local function crown(a,b,z,rad,k,pal,lit,roundness)
  local x,y=point(a,b,z)
  local lobe=round(4+rad*.44)
  local move=gust*wind*min(1,rad/10)
  knot(x,y,rad*.88,k,pal,lit-.47,roundness)
  for j=1,lobe do
   local theta=(j*.618+k*.37)*tau
   local dx=cos(theta)*rad*(.56+.19*seed(j,k))
   local dy=sin(theta)*rad*roundness*.54
   local sz=rad*(.37+.14*seed(k,j))
   local xx=x+round(dx+move*(.48+.32*seed(j,k)))
   local yy=y+round(dy-.17*rad)
   knot(xx,yy,max(1.6,sz),k+j*31,pal,lit-.67*sin(theta),roundness*1.14)
   if j%2==1 then
    local tx=xx+round(move*.7);local ty=yy-ceil(sz*roundness)
    line(tx-1,ty,tx+1,ty-1,pal[6+((j+k)%2)])
   end
  end
 end
 if id<=4 then
  -- Branch bases remain still. Briny wind sculpts the crown away
  -- from the beach, leaving windows between the lower branch tiers.
  local lean=({1,-.96,.83,-.67})[id]
  local q=({1.04,1.16,.78,.59})[id]
  local function pt(a,b,z) return {q*(a*lean-b*.26),q*(a*.39+b*.87),q*z} end
  local trunk={pt(0,0,0),pt(-2,0,7),pt(2.4,-1,15),pt(4,1,24),pt(10,0,31),pt(11,1,39),pt(17,0,45)}
  for j=1,6 do limb(trunk[j],trunk[j+1],max(2,round(q*(6-j*.73))),bark) end
  for j=1,6 do
   local a=j*tau/6
   limb(trunk[2],pt(5*cos(a),3*sin(a),.2),3,bark)
  end
  -- Low foliage at the roots breaks up the silhouette where the bark
  -- meets the ground. The root collar stays still as the canopy turns.
  knot(-2,0,6,72,pine,-.61,.37)
  for j=1,4 do
   local x=round(5.9*seed(j,88))
   local y=round(1.4*seed(j,54))
   knot(x,y-1,3.2,j+55,thorn,-.3,.56)
   line(x,y-1,x+round(2*seed(j,12)),y-4,C.grass_shade)
  end
  local limbs={{3,-11,-6,21,9},{3,1,12,19,8},{4,20,3,28,11},{4,-3,-13,29,10},{5,8,14,33,10},
   {5,26,-6,36,12},{6,1,4,41,12},{6,10,-10,43,10},{7,20,3,46,13},{7,10,8,47,10}}
  local crowns={}
  for j,v in ipairs(limbs) do
   local base=trunk[v[1]]
   local tip=pt(v[2]+seed(j,3)*3,v[3]+seed(j,4)*2,v[4]+seed(j,5)*2.4)
   local elbow={mix(base[1],tip[1],.74),mix(base[2],tip[2],.74),mix(base[3],tip[3],.25)}
   limb(base,elbow,max(2,round(q*3)),bark)
   limb(elbow,tip,2,bark)
   local _,depth=turn(tip[1],tip[2],r)
   crowns[#crowns+1]={tip,v[5]*q,j,depth}
  end
  table.sort(crowns,function(a,b)return a[4]<b[4] end)
  for _,v in ipairs(crowns) do
   local a,b,z=table.unpack(v[1])
   crown(a,b,z,v[2],v[3],id==3 and thorn or pine,(z/q-32)*.045,.54)
  end
 elseif id<=13 then
  local scale=({1.1,.91,.73,.6,.88,.64,.75,.52,.45})[id-4]
  local pal=id<=7 and pine or id<=10 and thorn or myrtle
  local parts={}
  for j=1,8 do
   local a=scale*14*seed(j,82)
   local b=scale*9*seed(7,j)
   local _,v=turn(a,b,r)
   local z=scale*(10.8-abs(a)*.36+4.3*seed(26,j))
   parts[#parts+1]={a,b,z,scale*(7.8+2.31*seed(81,j)),v,j}
  end
  table.sort(parts,function(a,b)return a[5]<b[5] end)
  for _,p in ipairs(parts) do
   local a,b,z,sz,_,j=table.unpack(p)
   limb({0,0,0},{a,b,z},2,bark)
   crown(a,b,z,sz,41+j,pal,.26+seed(j,21)*.48,.73)
   if id==9 or id==10 then
    local x,y=point(a,b,z+1)
    for k=1,3 do
     local dx,dy=round(x+seed(k,j)*sz*.68),round(y+seed(k+20,j)*sz*.34)
     put(dx,dy,C.terra_deep);put(dx,dy-1,C.koi_coral);put(dx+1,dy-1,C.ochre_light)
    end
   end
  end
 elseif id<=39 then
  local drySite=id<=20
  local big=id>=21 and id<=24
  local flowering=id>=30
  local pal=drySite and dry or rush
  local a=({12,18,9,15,7,11,6,22,18,19,15,12,8,10,6,5,12,8,10,6,12,7,11,5,9,6})[id-13]
  local width=(.54+seed(2,4)*.14)*a+4
  local groups=flowering and 5 or big and 3 or 3
  for j=1,groups do
   local x=round(seed(14,j)*width*.77)
   local y=round(seed(42,j)*width*.2)
   local ht=a*(.8+seed(5,j)*.26)
   local dx=gust*(wind*.059+.092+.091*seed(7,j))*ht
   knot(x,y-1,max(2.5,.48*width),j+6,pal,-.86,.43)
   for k=1,11 do
    local u=seed(j+16,k)*width
    local v=ht*(.71+seed(k+4,j)*.29)*(1-.46*abs(u/width))
    local col=floor(2.72+k*.22+seed(k,j)*.82)
    local sx,sy=x+round(seed(j,k)*width*.34),y
    local bend=round(sx+u*.37+dx*.49);local apex=round(y-v*.72)
    local ex=sx+round(u+dx);local ey=y-round(v+max(0,.32-abs(u/width))*ht*.31)
    line(sx,sy,bend,apex,pal[max(1,col-1)],k<7)
    line(bend,apex,ex,ey,pal[min(8,col+1)],false)
    if k%5==1 and not flowering and ht>8 then
     local tx=x+round(u*.57+dx)
     local ty=y-round(ht*(1.07+.15*seed(35,k)))
     line(sx,sy,tx,ty,pal[4])
     local tips=big and {C.soil_dark,C.soil_warm,C.ochre_light} or {C.ochre_mid,C.ochre_light,C.emit_core}
     line(tx,ty+1,tx+round(gust*1.8),ty-3,tips[1],true)
     line(tx,ty,tx+round(gust*1.8),ty-3,tips[2]);put(tx+round(gust*1.8),ty-3,tips[3])
    end
   end
   if flowering then
    local petals=blossom[({1,2,1,4,3,3,4,1,4,2})[id-29]]
    for k=1,3 do
     local xx=x+round(seed(k,j)*width*.56+dx*.78)
     local yy=y-round(ht*(1+.34*seed(k+1,j)))
     line(x,y-1,xx,yy,pal[4])
     line(xx-1,yy,xx+1,yy,petals[1]);put(xx,yy+1,petals[1])
     put(xx-1,yy-1,petals[2]);put(xx,yy-1,petals[3]);put(xx+1,yy-1,petals[2])
     if k==1 then put(xx-1,yy-2,petals[4]);put(xx,yy-2,petals[3]) end
    end
   end
  end
 elseif id<=42 then
  local dir=(id-40)*1.7+.43
  local function endpt(a,b,z)return {cos(dir)*a-sin(dir)*b,sin(dir)*a+cos(dir)*b,z}end
  local q=({1,.75,.61})[id-39]
  local p={endpt(-16*q,2,0),endpt(-5*q,0,2),endpt(6*q,0,1),endpt(14*q,2,2)}
  for j=1,3 do limb(p[j],p[j+1],j==2 and 4 or 3,log) end
  limb(p[2],endpt(-11*q,-6,5),2,log);limb(p[3],endpt(11*q,6,4),2,log)
  limb(p[1],endpt(-19*q,-1,3),2,log)
 else
  for j=1,5+id%4 do
   local x,y=point(seed(j,31)*13,seed(j,48)*4,0)
   local v=seed(12,j)
   local col=v<-.4 and C.stone_mid or v>.6 and C.koi_peach or C.paper_edge
   line(x-1,y,x+1,y,C.delta_shade);put(x-1,y-1,col);put(x,y-1,col)
   if v>.34 then put(x+1,y-1,C.stone_shade);put(x,y-2,C.paper_ivory) end
  end
 end
 cluster(im)
 return im
end
for r in (app.params.rots or "0123"):gmatch("%d") do
 local doc=L.newSprite(w,h*46,{"Shore plants"})
 local sheet=Image(w*n,h*46,ColorMode.RGB)
 for f=0,n-1 do
  if f>0 then doc:newEmptyFrame() end
  doc.frames[f+1].duration=.166
  local cel=L.getLayerImage(doc,"Shore plants",f+1)
  for id=1,46 do cel:drawImage(render(tonumber(r),f,id),Point(0,(id-1)*h)) end
  sheet:drawImage(cel,Point(f*w,0))
 end
 doc:newTag(1,n).name="Wind"
 doc:saveAs(out.."/grove"..r..".aseprite")
 sheet:saveAs(out.."/grove"..r..".png");doc:close()
 print("Shore",r)
end
