-- Geiranger study. Signed distances follow the actual two water banks.
-- World coordinates a,b are in sixteenths of a tile, measured from (167,32).
local here=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(app.fs.joinPath(here,"..","..","scripts_iso","iso_lib.lua"))
local root,C=L.init()
local sources=dofile(here.."/fjord_sources.lua")
local Pines=dofile(here.."/fjord_pines.lua")
local dir=assert(app.params.out)
local floor,abs,min,max,cos,sin,sqrt=math.floor,math.abs,math.min,math.max,math.cos,math.sin,math.sqrt
local W,H,ox,oy=960,600,480,310
local function step(x) x=max(0,min(1,x));return x*x*(3-2*x) end
local function lerp(a,b,u)return a+(b-a)*u end
local function round(v)return floor(v+.5)end
local function betweenValue(v,l,h)return min(max(v,l),h) end
local function hash(x,y)
 local v=((x*119323+y*912931+8123)~(x*720221-y*193))&0xffffffff
 v=((v~(v>>13))*2246822519)&0xffffffff
 return ((v~(v>>16))&0xffff)/32767.5-1
end
local function noise(x,y)
 local i,j=floor(x),floor(y)
 local a,b=step(x-i),step(y-j)
 return lerp(lerp(hash(i,j),hash(i+1,j),a),lerp(hash(i,j+1),hash(i+1,j+1),a),b)
end
local function turn(x,y,r)
 if r==0 then return x,y elseif r==1 then return -y,x elseif r==2 then return -x,-y end
 return y,-x
end
local function project(a,b,r)
 local x,d=turn(a-b,a+b,r)
 return x+ox,d*.5+oy
end
local function world(x,d,r)
 local a,b=turn(x,d,(-r)%4)
 return (a+b)//2,(b-a)//2
end
local f=assert(io.open(here.."/banks.json"))
local survey=json.decode(f:read("*a"));f:close()
local banks={[-1]=survey.north,[1]=survey.south}
local profile={
 [-1]={{155,0},{156.6,19},{157.4,41},{158.6,37},{160,78},{161,72},{162.4,91},{163.4,89},{164.4,112},{165.3,96},{166.1,94},{166.9,109},{168.6,76},{169.6,83},{171.2,45},{173,59},{175,44},{176.8,31},{178,13},{180.2,0}},
 [1]={{157,0},{159.2,11},{160,25},{161.4,45},{162,42},{163,53},{164.7,29},{166.2,42},{167,66},{168,64},{169.8,102},{171.6,95},{172.8,104},{174,82},{175,87},{176,55},{177.1,63},{178,42},{180.6,0}}
}
local function crest(x,side)
 local t=profile[side]
 for n=2,#t do
  local u,v=t[n-1],t[n]
  if x>=u[1] and x<v[1] then return lerp(u[2],v[2],(x-u[1])/(v[1]-u[1])) end
 end
 return 0
end
local function water(a,side)
 local i=a/16+15
 local arr=banks[side]
 local function value(n)return arr[min(30,max(1,n))]end
 local k=floor(i)
 local function sm(j) return .24*value(j-1)+.52*value(j)+.24*value(j+1) end
 return (lerp(sm(k),sm(k+1),i-k)-32+side*.5)*16
end
local function key(a,b)return (b+512)*1024+a+512 end
local height,range,face={},{},{}
local function get(a,b)return height[key(a,b)] or 0 end
-- Buttresses run from water to skyline. Faces on one side share a
-- strike, but the breaks in a band should not line up across a ravine.
local function spur(a,side)
 local t=side==-1 and {{-162,4,17},{-118,12,21},{-94,7,9},{-55,5,18},{-31,4,9},{-8,12,21},{24,8,17},{64,13,24},{112,6,27}}
               or {{-99,6,20},{-31,13,26},{0,7,11},{23,6,16},{53,11,19},{89,6,11},{119,14,20},{161,8,23}}
 local mass=0
 for _,s in ipairs(t)do
  local z=a-s[1]
  mass=max(mass,s[2]*(1-abs(z)/s[3]*(z>0 and 1.4 or .85)))
 end
 return mass
end
for _,side in ipairs({-1,1})do
 for a=-213,224 do
  local line=water(a,side)
  local x=167+a/16
  local width=(side==-1 and 139 or 112)+noise(a/47,side*3)*26
  for j=-18,181 do
   local b=round(line+side*j)
   local block=noise(a/30,b/26)
   local grain=noise(a/6,b/7)
   local pitch=a+side*j*.21+block*3.2+grain
   local buttress=spur(pitch,side)
   local u=j-1.5*block+2.2*noise(a/14,side)+grain*.7+buttress*.83
   local roof=crest(x+block*.27+grain*.045,side)
   local far=step((width-j)/79)
   local apron=step((u+5)/11)
   local faceRise=betweenValue((u-3)/25,0,1)
   local shoulder=step(roof/36)
   local swell=step((u-19)/40)*max(0,1-(u-57)^2/2450)
   local crown=swell*(16+24*noise(a/24,b/16)+20*noise(a/62+5,b/40)+buttress*.45)
   local joint=1-abs(noise(pitch/14,b/35))*2
   local fractures=joint*6.6+noise(pitch/8,b/52)*4.7+grain*2.5+noise(a/3,b/6)*.85
   local h=far*(roof*(.74*faceRise+.115*apron+.145*step((u-5)/44))+
    shoulder*(crown+step(u/14)*(4.8*block+fractures+buttress*.64)))
   -- Grazing light catches the shelves left at joints in the gneiss.
   if j<57 and h>4 then
    local bend=a*.18+block*6
    local cut=h+bend
    for _,s in ipairs({-3,23,41,74,94})do
     local gate=(1-step((j-21)/18))*step(noise(a/37,s/34)+.56)
     h=h+(betweenValue((s-cut)*.82,-3.5,3.5)*(1-step((abs(s-cut)-4)/7)))*gate
    end
   end
   if h>0 then
    local k=key(a,b)
    height[k]=h
    range[k]=j
    face[k]=side
   end
  end
 end
end
local ramp={
 {C.coal_mid,C.steel_dark,C.window_glass,C.steel_mid,C.stone_shade,C.stone_mid,C.stone_light,C.stone_sun},
 {C.jungle_deep,C.jungle_shade,C.pine_shade,C.jungle_moss,C.pine_mid,C.pine_sun,C.jungle_sun,C.jungle_hi},
 {C.window_glass,C.glass_tint,C.steel_light,C.stone_sun,C.water_foam,C.paper_ivory}
}
local function tone(a,b,r,h,j)
 local function normal(s)
  local u,v=turn(s,0,(-r)%4)
  local x=(get(a+u,b-u)-get(a-u,b+u))/(4*s)
  local y=(get(a+v,b-v)-get(a-v,b+v))/(4*s)
  local z=(get(a+u,b+u)-get(a-u,b-u))/(4*s)
  local w=(get(a+v,b+v)-get(a-v,b-v))/(4*s)
  return x+w,z-y
 end
 local px,py=normal(4)
 local nx,ny=normal(1)
 local tx,ty=normal(10)
 nx,ny=nx*.14+px*.58+tx*.28,ny*.14+py*.58+ty*.28
 local slope=sqrt(nx*nx+ny*ny)
 local light=(.68*nx+.78-.32*ny)/sqrt(1+slope*slope)
 local shard=noise((a+h*.21)/17,b/52)
 local grain=noise((a+b*.21)/4,b/8)
 local k=1
 local v=3+light*2.7+shard*.56+grain*.34
 local meadow= (j>30 and (slope<.88+shard*.22 and h<83 or h<28+shard*13)) or
   j>18 and h<65 and slope<.48+shard*.25
 if meadow then
  k=2
  v=2.4+light*3.65+grain*.52+shard*.65
 end
 if h>100+shard*10+grain*4 and j>25 and slope<1.27+grain*.3 then
  k=3;v=2.4+light*3.0+grain*.4
 end
 if h<7 and j>15 then k=2;v=4.8+grain+shard end
 return ramp[k][max(1,min(#ramp[k],floor(v+.52)))],L.packNormal(-nx,1,max(.2,.57-ny)),k,light
end
-- Preserve two-pixel clusters for the small breaking waves. A solitary
-- reflection texel is discarded before it goes into the water viewport.
local function clean(im,w,h,connect)
 local function live(x,y)return L.isOpaque(im:getPixel(x,y)) end
 for y=1,h-2 do for x=1,w-2 do
  if live(x,y) and not (live(x-1,y) or live(x+1,y) or live(x,y-1) or live(x,y+1)) then
   if connect then
    local step=live(x-1,y+1) and -1 or 1
    im:drawPixel(x+step,y,im:getPixel(x,y))
   else im:drawPixel(x,y,L.TRANSPARENT) end
  end
 end end
end
-- Layered stone, with long planes of different value on either side
-- of a fault, a short lit bevel and an occasional undercut seam.
local function gneiss(a,b,h,j,r,light,side)
 local tilt=side*.21
 local low=noise(a/28,b/39)
 local grain=noise((a-h*.12)/3.8,(h+a*.27)/3.9)
 local z=h+.18*a+low*6+grain*.8
 local p=a-tilt*h+low*4.2+noise(a/9,z/12)*1.7+grain*.5
 local ridge=noise(p/20,side*10)
 local shear=noise(p/7,z/41)
 local fracture=noise(p/3,z/12)
 local f=2.82+.91*step(h/71)+light*1.77+ridge*1.21+shear*.94+fracture*.52+grain*.34
 local bed=noise(a/17,z/6)
 local fault=z+.08*p+noise(p/19,z/19)*3+noise(p/6,z/12)*1.3
 local k=math.huge
 for _,s in ipairs({-18,1,14,31,52,61,88,102,126})do
  if abs(fault-s)<abs(k) then k=fault-s end
 end
 local lit=light>.14
 if j<30 then
  f=f-.8
  if h<11 then f=f-.7 end
 end
 if shear<-.51 then f=f-.86 end
 local flake=noise(p/6,(z-p*.36)/13)+grain*.3
 if flake>.54 then f=f+.66 elseif flake<-.63 then f=f-.8 end
 if fracture<-.6 and shear<-.25 then f=f-.67 end
 if h>62 and light>.3 and flake>.38 then f=f+.63 end
 if k<0 and k>-2.1 and bed>.07 then
  f=f-1.2
 elseif k>=0 and k<1.7 and bed>-.06 then
  f=f+(lit and 1.3 or .75)
 end
 if h<4 then f=1.3+grain*.55+ridge*.58 end
 local moss=bed+.45*shear+grain*.24
 if (j>22 and h<66 and moss>.17 or h>5 and h<72 and k>-.8 and k<4.7 and moss>.27) then
  return ramp[2][betweenValue(round(f-.15+grain*.62),1,6)]
 end
 if j<30 and h<42 and shear<-.14 and f>2.6 and f<4.2 then return C.window_glass end
 return ramp[1][betweenValue(round(f+bed*.36),1,7)]
end
local function export(r)
 local day=Image(W,H,ColorMode.RGB)
 local norm=Image(W,H,ColorMode.RGB)
 local trees=Image(W,H,ColorMode.RGB)
 local depth,turf,waterlines={},{},{}
 local function slot(x,y) return y*W+x end
 local function inside(x,y)return x>0 and x<W-1 and y>0 and y<H-1 end
 local function paint(im,x,y,c,n,d)
  if not inside(x,y)then return end
  local k=slot(x,y)
  if (depth[k] or -999)>d+2 then return end
  im:drawPixel(x,y,c);norm:drawPixel(x,y,n)
  depth[k]=d
 end
 for sx=-478,478 do
  local prev=nil
  for d=-478+(sx%2),478,2 do
   local a,b=world(sx,d,r)
   local h=get(a,b)
   local y=oy+round(d*.5-h)
   if h>1.45+noise(a/5,b/5) and y>0 then
    local j=range[key(a,b)]
    local col,n,mat,light=tone(a,b,r,h,j)
    local x=sx+ox
    local bottom=(prev and prev>y) and prev-1 or y
    local top=(prev and prev<y) and prev+1 or y
    if face[key(a,b)]==((r==0 or r==3) and -1 or 1) and j<13 then waterlines[x]=max(waterlines[x] or 0,oy+round(d*.5)) end
    for yy=top,bottom do
     local c=col
     local alt=oy+d*.5-yy
     if mat==1 then
      c=gneiss(a,b,alt,j,r,light,face[key(a,b)])
     elseif mat==3 then
      local run=noise((a-alt*.19)/6,b/21)
      if run<-.41 then c=run<-.74 and C.window_glass or C.steel_light end
     end
     if h>6 or j<15 or noise(x/4,yy/4)<h*.22-.35 then
      paint(day,x,yy,c,n,d)
      turf[slot(x,yy)]=mat
     end
    end
   end
   prev=y
  end
 end
 for y=1,H-2 do for x=1,W-2 do
  local k=slot(x,y)
  if depth[k] then
    local q=depth[k-W] or -999
    if q<depth[k]-26 and turf[k]~=2 then day:drawPixel(x,y,turf[k]==3 and C.steel_mid or C.coal_mid) end
  end
 end end
 local grove={}
 for a=-197,217,6 do
  for b=-227,229,7 do
   local aa=a+round(hash(b,a)*2)
   local bb=b+round(hash(a,b)*3)
   local h=get(aa,bb)
   local j=range[key(aa,bb)] or 0
   local x,y=project(aa,bb,r)
   local d=round((y-oy)*2)
   y=round(y-h)
   local k=slot(x,y)
   local pack=noise(a/27+0.8,b/21)
   local hero=hash(a+31,b-9)
   if h>5 and h<85 and j>24 and (j>44 or abs(aa-50*face[key(aa,bb)])>69) and turf[k]==2 and (depth[k] or 0)<=d+3 and pack+hero*.60>-.04 then
    grove[#grove+1]={x,y,d,max(10,round(23+hero*6.4-h*.105)),aa*5+bb*3}
   end
  end
 end
 table.sort(grove,function(a,b)return a[3]<b[3] end)
 Pines.hills(L,C,grove,paint,trees)
 for y=1,H-2 do for x=1,W-2 do
  local i=slot(x,y)
  if depth[i] and not (depth[i-1] or depth[i+1] or depth[i-W] or depth[i+W]) then
   depth[i]=nil;day:drawPixel(x,y,0);norm:drawPixel(x,y,0);trees:drawPixel(x,y,0)
  end
 end end
 -- Avoid isolated needles in a transparent cutout, even at steep slopes.
 for y=1,H-2 do for x=1,W-2 do
  local function needle(u,v)return L.isOpaque(trees:getPixel(u,v)) end
  if needle(x,y) and not (needle(x+1,y) or needle(x-1,y) or needle(x,y+1) or needle(x,y-1))then
   if needle(x+1,y+1) or needle(x+1,y-1) then
    trees:drawPixel(x+1,y,trees:getPixel(x,y));norm:drawPixel(x+1,y,norm:getPixel(x,y))
   elseif needle(x-1,y+1) or needle(x-1,y-1) then
    trees:drawPixel(x-1,y,trees:getPixel(x,y));norm:drawPixel(x-1,y,norm:getPixel(x,y))
   else
    trees:drawPixel(x,y,0)
    if not L.isOpaque(day:getPixel(x,y)) then norm:drawPixel(x,y,0) end
   end
  end
 end end
 local spr=L.newSprite(W,H,{"Gneiss and turf","Pine woods"})
 local stone=L.getLayerImage(spr,"Gneiss and turf")
 stone:drawImage(day)
 -- Continue exposed rock pixels under the nearest opaque tree at the margin.
 Pines.joinGround(L,stone,trees)
 L.getLayerImage(spr,"Pine woods"):drawImage(trees)
 local stem=dir.."/rock"..r
 L.saveAndExport(spr,stem..".aseprite",stem..".png")
 -- Normals are packed vectors and have their own independent RGB file.
 norm:saveAs(stem.."_n.png")
 spr:close()
 print("BANK",r,#grove)
 local mirror=L.newSprite(W,H,{"Cliff reflection","Water trails"})
 local refl=L.getLayerImage(mirror,"Cliff reflection")
 local trails=L.getLayerImage(mirror,"Water trails")
 local side=(r==0 or r==3) and -1 or 1
 -- Re-project the elevated rock and pine samples below sea level.
 -- The projected far wall is filled back to front, never the near bank.
 for x,yb in pairs(waterlines)do
  local last
  for y=1,yb+2 do
   local d=depth[slot(x,y)]
   if d then
    local a,b=world(x-ox,d,r)
    local alt=max(0,oy+d*.5-y)
    if b*side>12 and alt<177 then
     local line=round(oy+d*.5+alt*.92)
     local c=trees:getPixel(x,y)
     if not L.isOpaque(c) then c=day:getPixel(x,y) end
     local y0=last and min(line,last-1) or line
     local y1=last and max(line,last+1) or line
     for v=max(y0,yb-5),min(H-2,y1) do
      local dist=v-yb
      local ripple=round((.6+step(dist/68)*2.65)*noise(x/24,v*.62))
      if L.isOpaque(c) and dist<92+28*noise(x/24,v*1.8) then
       local tone=c
       if c==C.steel_dark or c==C.window_glass then tone=C.coal_mid
       elseif c==C.steel_mid then tone=C.steel_dark end
       if dist>36+noise(x/27,v/1.5)*27 then
        if c==C.water_foam or c==C.paper_ivory or c==C.stone_light then tone=C.steel_light
        elseif c==C.coal_mid or c==C.steel_dark or c==C.jungle_deep then tone=C.steel_dark
        else tone=C.window_glass end
       end
       refl:drawPixel(x+ripple,v,tone)
      end
     end
     last=line
    end
   end
  end
 end
 local streams=side<0 and {{-88,2,2},{-70,4,3},{-55,10,0},{-47,3,5},{-30,2,7},{-15,5,3},{9,2,6}}
                       or {{18,2,5},{36,6,0},{44,2,7},{59,2,2},{74,10,3},{84,3,6},{108,2,1}}
 local courses={}
 local pi,tw,th=math.pi,256,256
 local bx,by=9999,9999
 for _,j in ipairs(streams)do
  local a,width,off=table.unpack(j)
  local edge=water(a,side)
  local top=23
  local h=get(a,round(edge)+side*top)
  for d=17,31 do
   local hh=get(a,round(edge)+side*d)
   if hh>h+.7 and hh<124 then top=d;h=hh end
  end
  local lipX,lipY=project(a,edge+side*top,r)
  local footX,footY=project(a+sin(off)*2.8,edge-side*(16+off*.45+width*.81),r)
  lipY=round(lipY-h);footY=round(footY)+4
  local drop=footY-lipY
  local path={}
  for i=0,drop do
   local u=i/drop
   local hit=.205+off*.019
   local advance=.38*step(u/hit)+.18*step((u-hit)/.34)+.44*sqrt(u)
   local x=round(lerp(lipX,footX,advance)+sin(u*7+off)*1.55*sin(u*pi))
   path[i]={x,round(lipY+i)}
   bx=min(bx,x);by=min(by,lipY)
  end
  -- A streak from a falling sheet is brightest below the impact.
  -- The stock mirror shader advects it along with the reflected rock.
  for n=2,min(97,drop-2)do
   local f=n/drop
   local jitter=noise(footX/33,(footY+n)*.7)
   local flare=noise(footX/9,(footY+n)*1.88)
   local strength=step(width/7)
   local core=width*(.54+.49*(1-f))+1
   local mid=path[drop-n][1]+jitter*(1.8+6*f)+flare*1.9
   if flare+jitter*.3>-.91+f*.97 and n<50+strength*42+flare*20 then
    local span=round(core*(.63+.35*flare+.37*f))
    local y=footY+n
    for x=round(mid)-span,round(mid)+span do
     local v=abs(x-mid)/max(1,span)
     local shine=(1-v*.61)*(1-f*.88)+flare*.26
     local col=shine>.87 and C.water_foam or shine>.63 and C.crystal_hi or
      shine>.48 and C.steel_light or shine>.32 and C.glass_tint or C.window_glass
     trails:drawPixel(x,y,col)
    end
   end
  end
  courses[#courses+1]={a,width,off,path,drop,top,edge}
 end
 clean(refl,W,H,false)
 clean(trails,W,H,false)
 L.saveAndExport(mirror,dir.."/reflection"..r..".aseprite",dir.."/reflection"..r..".png")
 mirror:close()
 bx=bx-45;by=by-(r==3 and 56 or 20)
 local frames=24
 local anim=L.newSprite(tw,th,{"Headwater","Ribbons","Foam","Spray"})
 local sheet=L.newSprite(tw*frames,th,{"Falls"})
 local strips=L.getLayerImage(sheet,"Falls")
 local pale,bright,ice=C.water_bright,C.water_foam,C.crystal_hi
 for fr=0,frames-1 do
  if fr>0 then anim:newEmptyFrame()end
  local t=fr/frames
  local planes={}
  for _,name in ipairs({"Headwater","Ribbons","Foam","Spray"})do planes[#planes+1]=L.getLayerImage(anim,name,fr+1)end
  local function dot(l,x,y,col)
   local xx,yy=round(x)-bx,round(y)-by
   assert(xx>=0 and xx<tw and yy>=0 and yy<th,"fall crop "..xx..","..yy)
   planes[l]:drawPixel(xx,yy,col)
  end
  local function dash(l,x,y,len,col)
   for u=0,len-1 do dot(l,x+u,y,col)end
  end
  for _,jet in ipairs(courses)do
   local a,width,off,path,drop,top,edge=table.unpack(jet)
   local seed=a*3+off
   local x,y=table.unpack(path[0])
   local dir= (r==0 or r==2) and -1 or 1
   local power=step((width-1)/7)
   local power2=step((width-1)/3)
   if r~=3 or not sources(C,a,x,y,fr,dot,bx,by) then
    local back=8+off+round(3*power)
    for k=back,0,-1 do
     local x0=x-dir*k+round(sin(k*.41)*1.3)
     local y0=y-floor(k*.45)+round(sin(.24*k)*1.23)
     local span=round(width*(1-k/back*.61)+sin(k*.89)*.95)+2
     local line=round(x0-span*.5)
     if k<back-1 then dash(1,line-1,y0+1,span+2,C.window_glass) end
     dash(1,line,y0,span,k<3 and ice or C.glass_tint)
     if ((k*.24+2*t+off*.13)%1)<.42 then dash(1,x0-1,y0,2,k<4 and bright or ice)end
    end
   end
   local last
   -- Broken ledges funnel the last shelf of water into the free fall.
   for i=0,round(drop*.47)do
    local xx,yy=table.unpack(path[i])
    local u=i/drop
    local curve=floor(noise(i/4,a)*2.45)
    local half=width//2+3+curve
    for j=-half-1,half+2 do
     if L.isOpaque(day:getPixel(xx+j,yy)) and abs(j)>width*.34 and u<.40+curve*.055 then
      local rim=abs(j)>half-1
      local c=rim and C.steel_dark or C.window_glass
      if rim and curve>0 and j<0 then c=C.steel_mid end
      if not rim and j>0 and curve<1 then c=C.coal_mid end
      dot(1,xx+j,yy,c)
     end
    end
   end
   for i=0,drop do
    local xx,yy=table.unpack(path[i])
    local u=i/drop
    local span=width*(.94+.32*step((.26-u)/.23)-.35*step(u/.62)+.79*step((u-.54)/.46))
    local time=2*pi*t
    local sweep=sin(u*10+off-time)
    local flutter=sin(16*u+seed-time*2)
    local fan=step((u-.49)/.51)
    local flow=sqrt(.011+u)
    local surge=2*pi*(flow*5.3-3*t+off*.113)
    local spread=span+.52*sweep+fan*(1.1+power*3.05+.61*flutter)
    local half=max(1,round(spread*.5))
    local center=xx+round(sweep*(.44+fan*.81))
    if last and abs(last-center)>1 then
     dash(2,min(last,center),yy,abs(last-center)+1,ice)
    end
    last=center
    for j=-half-1,half+1 do
     local v=j/half
     local edge=abs(v)
     local torrent=sin(surge+v*2.1+sin(v*5+flow*8-time))
     local vein=cos(j*1.71+sweep*1.45+.18*i-time*2+off)
     local gleam=.42+.25*torrent+.19*vein+.11*sin(surge*2/3+v)-.22*v
     local col
     if abs(j)>half then
      if u<.42 or torrent>.12 then col=vein>.57 and C.glass_tint or C.window_glass end
     else
      if u<.04 then gleam=gleam+.26 end
      if u>.68 then gleam=gleam+.11 end
      col=gleam>.67 and bright or gleam>.36 and ice or gleam>.20 and C.steel_light or C.glass_tint
      if edge>.67 and u>.12 then
       col=gleam>.56 and ice or gleam>.34 and C.glass_tint or C.window_glass
       if u>.53 and torrent<-.3 then col=nil end
      end
      if u>.18 and edge<.75 and width>5 and vein<-.81 and torrent<.06 then col=C.glass_tint end
     end
     if col then dot(2,center+j,yy,col)end
    end
    -- Thin beads tear away from the veil on the windward side.
    if u>.25 and u<.96 and width>2 then
     for bank=-1,1,2 do
      local roll=sin(surge+bank*1.97)
      local dist=half+2+round((2+power*3)*fan+.8*flutter)
      if roll>.16 then dash(2,center+dist*bank,yy,roll>.66 and 2 or 1,roll>.62 and ice or C.glass_tint) end
     end
    end
   end
   local ex,ey=table.unpack(path[drop])
   -- Stagger the breaking fronts. Project each wake as a partial ellipse
   -- and clip the uphill end against the actual rock rather than open air.
   local function wash(xx,yy,len,col)
    for z=0,len-1 do
     if not L.isOpaque(day:getPixel(round(xx)+z,round(yy))) then dot(3,xx+z,yy,col) end
    end
   end
   local radius=5+power2*4+power*8
   for ring=0,2 do
    local p=(ring/3+t+off*.073+seed*.016)%1
    local rad=radius+(12+power*22)*p
    for j=0,68 do
     local ang=j*pi/34
     local u,v=cos(ang),sin(ang)
     local slope=dir*u+v*1.65
     local amp=sin(j*.69+seed+ring*8)+.54*sin(j*.27+seed)+.35*sin(p*6.28+j*.32)
     if slope>-.46 and amp>-.55+p*.95 then
      local xx=ex+rad*u+dir*rad*.15
      local yy=ey+rad*(v*.36+.062)+.55*amp
      local c=p>.74 and C.water_mid or p>.46 and C.water_sun or p>.18 and pale or ice
      wash(xx-1,yy,2+round(abs(v)*2),c)
      if p<.42 and amp>.74 then wash(xx-2,yy+1,3,pale)end
     end
    end
   end
   -- Turquoise aerated water around a white core. Gyres of foam
   -- stretch downstream, then separate as they slow and dissolve.
   for v=-5,7 do
    local z=v/(2.65+power*3.55)
    local span=round(radius*sqrt(max(0,1-z*z)))
    for j=-span,span do
     local q=(j/radius)^2+z*z
     local wisp=sin(j*.65+seed-t*2*pi+v)+.6*cos(j*.38-v*1.7+4*pi*t)
     local a=q+wisp*.17
     if a<1 then
      local col=a<.22 and bright or a<.42 and ice or a<.66 and pale or C.water_sun
      wash(ex+j,ey+v,1,col)
     end
    end
   end
   -- A low fan of moving whitewater breaks up the base of the veil.
   -- Dense at contact, shedding broken crests in the wind.
   if width>=4 then
    local size=6+power*7
    for j=-round(size),round(size)do
     local q=j/size
     local lift=sin(q*9+t*2*pi+seed)+sin(q*5-t*4*pi)
     local dist=abs(q)
     local peak=round((1-dist*.72)*(size+3.2*lift+2.5*sin(j*1.7+t*2*pi)))
     for h=0,peak do
      local x0=ex+j+round(h*q*.59)
      local shimmer=sin(q*7-h*.72+t*4*pi)
      local edge=h/max(1,peak)+dist*.31+shimmer*.19
      local c=edge<.46 and bright or edge<.78 and ice or edge<1 and C.steel_light or C.glass_tint
      if edge<.94 or (x0+ey-h)%2==0 then dot(4,x0,ey-h,c)end
     end
    end
   end
   for k=0,9+round(power*16) do
    local p=(t*(k%3==0 and 1 or 2)+k*.618+off*.18)%1
    local side=k%2==0 and -1 or 1
    local vertical=(.52+.48*hash(seed,k))
    local travel=(4+radius*.86+5*vertical)*p
    local arc=4*p*(1-p)*(2.7+vertical*(3.7+power2*5+power*9))
    local px=ex+side*travel+dir*(p*3)
    local py=ey-arc+travel*.11
    if p<.87 then
     local w=2+round((1-p)*(power*2+1))
     dash(4,px-w*.5,py,w,p<.45 and bright or p<.61 and ice or C.steel_light)
     if p<.37 then dash(4,px-w*.5,py+1,w,ice) end
    end
   end
   if width>2 then
    -- Wind draws a ragged translucent-looking fringe of separate clusters.
    for k=0,14 do
     local p=(k*.362+off*.27+t)%1
     local px=ex+(hash(k,seed)*.65+dir*.69)*radius*(.55+p)
     local py=ey-3-p*(8+power*16)+2.4*sin(k*.5+2*pi*t)
     if p<.82 then dash(4,px,py,2+round((1-p)*3),p<.34 and ice or p<.57 and C.steel_light or C.glass_tint) end
    end
   end
  end
  for i=1,4 do clean(planes[i],tw,th,true);strips:drawImage(planes[i],Point(fr*tw,0)) end
  anim.frames[fr+1].duration=(fr%3==0 and .041 or .042)
 end
 local tag=anim:newTag(1,frames);tag.name="Freefall"
 anim:saveAs(dir.."/falls"..r..".aseprite"); anim:close()
 sheet:saveCopyAs(dir.."/falls"..r..".png");sheet:close()
 local m=assert(io.open(dir.."/pin"..r..".json","w"))
 m:write(json.encode({x=bx-ox,y=by-oy,width=tw,height=th,count=frames}));m:close()
end
Pines.woods(L,C,root,dir)
for r=0,3 do export(r) end
print("FJORD DONE")
