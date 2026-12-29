-- An editable, cyclic animation on the projection of the survey.
-- Flow is parametrised by transit time along the crest, flight and runout.
return function(m)
 local C,L,noise,hash=m.C,m.L,m.noise,m.hash
 local sin,cos,abs,floor,min,max,sqrt=math.sin,math.cos,math.abs,math.floor,math.min,math.max,math.sqrt
 local tau=2*math.pi
 local x0,y0=m.A-396,m.B-310
 local w,h,n=792,512,m.frames
 local cols=min(8,n)
 local names={"Current","Spindrift","Veil"}
 local doc=L.newSprite(w,h,names)
 local left,top,right,bottom=w,h,0,0
 local function clamp(f) return max(0,min(f,1)) end
 local function phase(s) return .26*sin(s*.077)+.21*noise(s/11,3)+.06*cos(s*.5) end
 local function delay(drop) return .385*sqrt(drop/96) end
 local function falltime(drop,d)
  if d<=21 then return 0 end
  return delay(96-drop)+.20
 end
 local pale,foam,sky,blue=C.crystal_hi,C.water_foam,C.water_bright,C.water_sun
 local ocean={C.water_mid,blue,C.crystal_mid,sky,pale,foam}
 -- Keep long streams coherent at the brink. Soften and break up on the way down.
 for _,p in ipairs(m.fall) do
  local x,y,d,s,gap,v,drop,l=table.unpack(p)
  local q=s+noise(s*.29,v*2)*1.35+sin(v*5+s*.16)*.88
  p[9]=falltime(drop,d)+v*delay(drop)
  p[10]=phase(s)
  p[11]=4.35+noise(q*.114,1.6)*1.75+noise(q*.41,v*.88)*1.14+.48*l
        +1.18*clamp(1-v*4)+1.05*clamp(6*v-5)-1.35*clamp(1-gap/3)+.14*hash(x//2,y//3)
  p[12]=3.1*noise(q*.163,3)+sin(q*.51)+noise(x*.36,y*.13)*.55
 end
 for _,p in ipairs(m.pond) do
  local x,y,d,s,gap,level,k=table.unpack(p)
  p[9]=phase(s)
  p[10]=noise(s*.29,4)+.57*noise(s*.083,d*.094)
  p[11]=noise(x*.104,y*.45)+.34*hash(x//2,y)
 end
 local function current(img,t)
  for _,p in ipairs(m.fall) do
   local t0=p[9]-t
   local pulse=sin(tau*(2*t0+p[10]))
   local wave=sin(tau*5*t0+p[12])+.59*sin(tau*8*t0-p[12]*1.83)
   local k=floor(p[11]+.88*pulse+wave*.95+.5)
   img:drawPixel(p[1]-x0,p[2]-y0,ocean[max(1,min(6,k))])
  end
  for _,p in ipairs(m.pond) do
   local x,y,d,s,gap,level,k=table.unpack(p)
   local c
   if level==1 then
    local approach=-d
    local time=d*.0065-.000033*d*d-t
    local swell=sin(tau*(time*2+p[9]))
    local ripple=sin(5*tau*time+p[10]*2.7)+.65*sin(8*tau*time-s*.31)
    local f=1.3*swell+.94*ripple+.77*p[10]+.59*p[11]+2.36-approach*.047
    if f>2.95 or approach<5+2*p[10]+swell then c=foam
    elseif f>2.2 then c=pale
    elseif f>1 then c=sky
    elseif f>.14 or f>-.85 and ripple>.63 then c=blue
    elseif approach<46+18*p[10] then c=C.water_mid end
   else
    local second=level==0 and k>21
    local dist=level==2 and d-21 or d-k
    local age=(second and .745 or level==2 and .28 or .385)-t+max(0,dist)*.011
    local surge=sin(tau*(age*2+p[9]))
    local curl=sin(4*tau*age+.64*p[10]+p[11]*1.77)
    local l=dist+max(0,-gap)*1.53-4*surge-4*p[10]-5*p[11]-3*curl
    if level==2 then l=min(l,(k-d)*1.38+3*curl) end
    if l<6 then c=foam elseif l<11 then c=pale
    elseif l<22 then c=curl>.5 and pale or sky
    elseif l<47 and curl>.7 and p[11]>.15 then c=dist<34 and pale or sky
    elseif l<65 and curl>.33 and p[11]>.29 then c=blue end
   end
   if c then img:drawPixel(x-x0,y-y0,c) end
  end
 end
 -- Visibility against the depth buffer keeps a foreground canopy over the spray.
 local function visible(x,y,z)
  return x>=x0 and x<x0+w and y>=y0 and y<y0+h and (m.depth[1+x+y*m.W] or 1000)<=z+6
 end
 local function dot(img,x,y,z,c)
  if visible(x,y,z) then img:drawPixel(x-x0,y-y0,c) end
 end
 local function cloud(img,x,y,z,rx,ry,c,seed)
  local R=floor(rx*1.29)
  local S=floor(ry*1.27)
  for j=-S,S do
   local y2=(j/ry)^2
   for i=-R,R do
    local f=(i/rx)^2+y2
    if f<1.5 and visible(x+i,y+j,z) then
     f=f+.52*noise(i*.137+seed,j*.151)+.16*hash(i//2+seed,j)
     if f<.90 or f<1.06 and (i//2+j)%2==0 then
      img:drawPixel(x+i-x0,y+j-y0,c)
     end
    end
   end
  end
 end
 local spectrum={C.koi_coral,C.emit_gold,C.emit_core,C.jungle_hi,C.water_bright,C.wifi_violet}
 local function mist(body,spray,veil,t)
  for _,p in ipairs(m.air) do
   local x,y,z,s,_,drop,d,gap,id=table.unpack(p)
   local power=clamp(drop/96)
   local lag=falltime(drop,d)+delay(drop)
   local wave=(2*(t-lag)-phase(s)+.25)%1
   local thrust=.78+.22*cos(wave*tau)
   local r=4+floor(thrust*(3+4*power)+hash(id,1)*2)
   -- The heel and the scallop of the breaking crest.
   cloud(body,x,y-1,z+7,r+3,r*.61,foam,id)
   cloud(spray,x+1,y-floor(3+thrust*5),z+10,r+6,r,foam,id+71)
   for i=1,6 do
    local q=(wave+hash(id,i)*.33+.5)%1
    local u=x+floor(hash(id,i+24)*(8+18*q))
    local v=y-floor(q*(1-q)*(38+25*power+28*hash(i,id))+4)
    local c=i%2==0 and pale or foam
    for a=-1,1 do dot(body,u+a,v,z+14,c) end
    if i%2==0 then dot(body,u,v-1,z+14,c);dot(body,u+1,v-1,z+14,c) end
   end
   -- Wind stretches a soft second layer over the churning water.
   for j=1,2 do
    local u=(t+hash(id,6)*.5+j*.5)%1
    local breath=sin(u*math.pi)
    local rise=9+u*(21+power*26)
    local X=x+floor(21*u+8*sin(4*u+s*.3))
    local Y=y-floor(rise)
    local a=(8+14*power)*breath
    if a>2 then cloud(veil,X,Y,z+16,a*1.47,a,foam,id+j) end
   end
   if id%(m.r==2 and 2 or 4)==0 and power>.75 and abs(s)<180 then
    local q=(t+hash(15,id))%1
    -- Finer droplets reach above the far edge of the chasm.
    local R=(21+10*hash(2,id))*sin(math.pi*q)^.52
    local X=x+floor(36*q)
    local Y=y-floor(22+(m.r==2 and 131 or 98)*q)
    if R>2 then cloud(veil,X,Y,z+9,R*1.44,R,pale,id+140) end
   end
  end
  -- A faint, broken bow is visible against the spray, away from the sun.
  if m.r==0 or m.r==3 then
   local cx,cy=m.A+(m.r==3 and 29 or 3),m.B-54
   for i=-135,135 do
    local fade=sin(i*.045+t*tau)*.22+noise(i*.048,3)*.6
    for j=1,12 do
     local y=cy+floor(.0027*i*i-58+j)
     local x=cx+i
     if veil:getPixel(x-x0,y-y0)~=0 and abs(i)<116+28*fade and fade+.26*hash(i//3,j//2)>-.24 then
      veil:drawPixel(x-x0,y-y0,spectrum[(j+1)//2])
     end
    end
   end
  end
 end
 for f=1,n do
  if f>1 then doc:newEmptyFrame() end
  doc.frames[f].duration=(floor(f*1000/24+.5)-floor((f-1)*1000/24+.5))/1000
  local layers={}
  for i,name in ipairs(names) do layers[i]=L.getLayerImage(doc,name,f) end
  current(layers[1],(f-1)/n)
  mist(layers[1],layers[2],layers[3],(f-1)/n)
  for i,img in ipairs(layers) do
   m.cluster(img)
   local box=img:shrinkBounds()
   left,top=min(left,box.x),min(top,box.y)
   right,bottom=max(right,box.x+box.width),max(bottom,box.y+box.height)
  end
 end
 doc:newTag(1,n).name="Cataracts"
 doc.layers[2].opacity=154;doc.layers[3].opacity=74
 -- Keep only the union of painted cels. The scene loads one direction
 -- on approach and releases it when the camera leaves the basin.
 local bw,bh=right-left,bottom-top
 local bounds=Rectangle(left,top,bw,bh)
 assert(bw>100 and bh>70 and bw*cols<=8192)
 for i,name in ipairs(names) do
  local strip=Image(bw*cols,bh*math.ceil(n/cols),ColorMode.RGB)
  for j=0,n-1 do
   local part=Image(doc.layers[i]:cel(j+1).image,bounds)
   strip:drawImage(part,Point(j%cols*bw,j//cols*bh))
  end
  strip:saveAs(m.stem.."_"..name..".png")
 end
 doc:crop(bounds)
 doc:saveAs(m.stem.."_flow.aseprite")
 local pin=assert(io.open(m.stem.."_pin.json","w"))
 pin:write(json.encode({x=bounds.x-396,y=bounds.y-310,w=bw,h=bh}))
 pin:close()
 doc:close()
 print("Water cycle",m.r,n,cols)
end
