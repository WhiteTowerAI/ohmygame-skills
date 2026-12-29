-- An oxbow and a backswamp beside the Conservatory. Work entirely on the
-- original continuous terrain, in logical map coordinates before rotation.
-- Run build_iso_continent_slabs.lua with --script-param wetland=1.
return function(c)
  local L,P,R=c.L,c.P,c.ROT
  local min,max,floor,sqrt=math.min,math.max,math.floor,math.sqrt
  local sections={}
  local function reach(a,b,d,e)
    local x,y,w=a[1],a[2],a[3]
    for i=1,10 do
      local t=i/10
      local s=1-t
      local function pos(k) return s*s*s*a[k]+3*s*s*t*b[k]+3*s*t*t*d[k]+t*t*t*e[k] end
      local u,v,r=pos(1),pos(2),pos(3)
      local dx,dy=u-x,v-y
      sections[#sections+1]={x,y,w,dx,dy,r-w,1/(dx*dx+dy*dy)}
      x,y,w=u,v,r
    end
  end
  -- Both ends run out into the river. Leave the trees on raised bars.
  reach({52.65,39.68,1.12},{50.70,39.34,1.52},{52.16,35.64,.71},{48.18,35.84,1.15})
  reach({48.18,35.84,1.15},{46.16,35.88,1.48},{46.98,37.61,.72},{45.99,38.75,.83})
  reach({45.99,38.75,.83},{45.47,39.52,.87},{45.57,41.16,.40},{46.70,41.73,.70})
  reach({46.70,41.73,.70},{48.10,42.39,1.10},{46.53,44.43,1.45},{49.05,44.89,1.18})
  -- Slow blind reach along the higher western terrace, with an open pool.
  reach({46.34,38.14,.74},{44.34,35.98,1.75},{42.46,37.37,1.36},{40.61,37.28,1.10})
  -- A narrow cutoff to the shallows behind the established reed line.
  reach({47.55,42.68,.67},{48.24,41.25,.76},{50.36,42.42,.53},{51.95,41.54,.65})
  -- The branch turns up the lower eastern valley and pools below the ridge.
  reach({43.80,36.96,.98},{41.57,34.78,.71},{37.35,35.18,1.49},{37.55,31.81,1.14})
  reach({37.55,31.81,1.14},{37.90,29.20,1.60},{42.41,31.09,.57},{44.06,28.16,1.05})
  reach({44.06,28.16,1.05},{45.01,26.19,1.53},{43.71,23.61,2.09},{41.97,23.82,1.17})
  reach({43.82,28.31,.85},{40.23,31.96,.30},{46.65,34.60,1.54},{46.31,37.39,.72})
  -- Two former bends in the west retain shallow water. Dry bars are left
  -- between them so the walking route through the forest stays open.
  reach({6.74,26.55,1.08},{6.16,30.76,2.50},{10.38,32.37,1.76},{13.03,29.09,.76})
  reach({13.03,29.09,.76},{16.24,25.01,.96},{14.29,23.40,1.38},{18.50,23.45,.65})
  reach({6.74,26.55,1.08},{7.55,24.19,.52},{5.90,19.99,.67},{8.67,18.22,1.41})
  reach({14.07,37.24,.72},{14.46,40.02,1.28},{17.95,39.51,1.47},{18.61,36.25,1.18})
  reach({18.61,36.25,1.18},{19.24,33.81,2.14},{23.03,31.90,1.43},{25.32,32.57,.79})
  local bars={
    {46.48,42.46,.51,.45},{46.53,40.48,.60,.58},{48.51,40.48,.73,.59},
    {47.48,39.53,1.00,.78},{49.53,39.40,.87,.64},{49.50,37.52,.84,.68},
    {47.51,37.51,.73,.64},{45.52,37.49,.68,.45},{48.51,36.50,.67,.46}
  }
  local function distance(u,v)
    if u<3.1 or u>54.4 or v<15.0 or v>46.6 or (u>28 and u<34) then return 9 end
    local n=c.noise(u*1.5,v*1.5,71)-.5
    local f=9
    for _,p in ipairs(sections) do
      local dx,dy=u-p[1],v-p[2]
      if dx*dx+dy*dy<12.25 then
        local t=max(0,min(1,(dx*p[4]+dy*p[5])*p[7]))
        local x,y=dx-p[4]*t,dy-p[5]*t
        f=min(f,sqrt(x*x+y*y)-p[3]-p[6]*t)
      end
    end
    if f>1.25 then return f end
    f=f+n*.18+(c.noise(u*.53+7.1,v*.53,45)-.5)*.36
    for _,bar in ipairs(bars) do
      local x,y=(u-bar[1])/bar[3],(v-bar[2])/bar[4]
      f=max(f,(1-sqrt(x*x+y*y))*.60+n*.12)
    end
    -- Protect the dry court and leave a small uneven shoulder at the bank.
    local court=min(45.07-u,v-38.92,u-36.9)
    return max(f,court+.12*n)
  end
  local function full(u,v)
    local old=c.river(u,v)
    local add=distance(u,v)
    local k=max(.40-math.abs(old-add),0)
    return min(old,add)-k*k*.625
  end
  local out=app.fs.joinPath(c.root,"godot","assets","iso","tiles","floodplain")
  app.fs.makeAllDirectories(out)
  local layers={"river_bed","ground_day","river_mask","ground_normal"}
  local suffix={"_river_bed","_ground","_river_mask","_ground_n"}
  local function paint(rot,tx,ty)
    local slug=c.stem(rot,tx,ty)
    local name="backwater_r"..rot.."_c"..tx.."_"..ty
    local spr=L.newSprite(768,560,layers)
    local pieces={}
    for i,layer in ipairs(layers) do
      local src=app.fs.joinPath(c.dir,slug..suffix[i]..".png")
      pieces[i]=L.getLayerImage(spr,layer,1)
      if app.fs.isFile(src) then
        local img=Image{fromFile=src}
        assert(img.width==768 and img.height==560,src)
        pieces[i]:drawImage(img,Point(0,0))
      else
        assert(i==1 or i==3,src)
      end
    end
    local bed,gnd,mask,normal=table.unpack(pieces)
    local old={Image(bed),Image(gnd),Image(mask),Image(normal)}
    local wet={}
    local du,dv=R.upDlu,R.upDlv
    local count,bank=0,0
    for y=0,559 do
      for x=0,767 do
        local wx,wy=(tx-2)*768+x+.5,(ty-1)*560+y-280+.5
        local u,v=R.toLogicalCont(48+wx/32+wy/16,48-wx/32+wy/16)
        local add=distance(u,v)
        local inside=((u-48.4)/2.8)^2+((v-40.2)/2.5)^2
        if inside<1.23 and add>=0 and L.isOpaque(gnd:getPixel(x,y)) then
          -- The old biome seam runs straight through this bar. Replace the
          -- dry ochre wedge with a low silt tongue and wet moss.
          local score=c.noise(u*.89+6,v*1.31-2,78)+.18*c.noise(u*5,v*6,28)
          local d=inside+(score-.6)*.45
          if d<1 then
            local dirt=c.noise(u*2.21+1,v*1.93-3,9)
            local col=score<.34 and P.jungle_shade or score<.67 and P.jungle_moss or P.jungle_mid
            if score>.79 and dirt>.54 then col=P.pine_mid end
            if add<.32 and dirt<.44 then col=P.soil_warm end
            if d<.86 or c.noise(x*.83,y*1.1,44)<.6 then gnd:drawPixel(x,y,col) end
          end
        end
        if add<1 and not L.isOpaque(mask:getPixel(x,y)) and L.isOpaque(gnd:getPixel(x,y)) then
          local before=c.river(u,v)
          local d=full(u,v)
          if d<before-.001 and d<.86 then
            local up=full(u+du*c.drop,v+dv*c.drop)
            local n=c.noise(u*1.75+3.2,v*1.75+7.5,31)
            local pebbles=c.noise(floor(wx/2)*2.17,floor(wy)*.83,49)
            if d<.30 or up<.30 then
              local shade=c.bed(u,v,floor(wx)+1536,floor(wy)+840,d,up,0,1,0,0)
              if shade==P.water_foam and pebbles>.25 then shade=P.water_sun end
              if shade==P.plaster_mid or shade==P.stone_light then
                shade=n>.53 and P.pine_shade or P.stone_shade
              end
              bed:drawPixel(x,y,shade)
            end
            if d<0 and up<0 then
              count=count+1
              wet[y*768+x]=true
              mask:drawPixel(x,y,c.mask)
              gnd:drawPixel(x,y,0)
              normal:drawPixel(x,y,0)
            elseif d<0 then
              local k=0
              for step=1,c.drop do
                if full(u+du*step,v+dv*step)>=0 then break end
                k=step
              end
              local nx=full(u+.13,v)-full(u-.13,v)
              local nz=full(u,v+.13)-full(u,v-.13)
              local len=max(.0001,sqrt(nx*nx+nz*nz))
              local rx,rz=R.vecToScreen(nx/len,nz/len)
              local col,norm=c.bank(u,v,k,rx,rz,0,1,0,0)
              if k>=2 and n<.62 then col=k==3 and P.soil_dark or P.soil_mid end
              gnd:drawPixel(x,y,col)
              normal:drawPixel(x,y,norm)
              bank=bank+1
            else
              -- Broken, low-value seams of silt instead of outlining the islands.
              local edge=d+(n-.5)*.37+(pebbles-.5)*.165
              if edge<.08 then
                gnd:drawPixel(x,y,n>.54 and P.soil_warm or P.jungle_shade)
              elseif edge<.25 and pebbles<.85 then
                gnd:drawPixel(x,y,n>.41 and P.jungle_moss or P.jungle_shade)
              elseif edge<.44 and pebbles<.39 then
                gnd:drawPixel(x,y,P.jungle_moss)
              end
            end
          end
        end
      end
    end
    assert(count>0,name.." has no water")
    -- Keep only the connected waterway. A subpixel cusp at the join
    -- can otherwise leave an isolated dot or cut a pinhole in the bank.
    local function xy(key) return key%768,floor(key/768) end
    local function restore(key)
      local x,y=xy(key)
      for i=1,4 do pieces[i]:drawPixel(x,y,old[i]:getPixel(x,y)) end
    end
    while next(wet) do
      local key=next(wet)
      wet[key]=nil
      local group={key}
      local connected=false
      for _,p in ipairs(group) do
        for _,step in ipairs{-1,1,-768,768} do
          local q=p+step
          if wet[q] then group[#group+1]=q;wet[q]=nil
          elseif q>=0 and q<768*560 and L.isOpaque(old[3]:getPixel(xy(q))) then connected=true end
        end
      end
      if #group<16 then
        for _,p in ipairs(group) do restore(p) end
        count=count-#group
      else
        assert(connected or #group>140,"Isolated river speckle "..name.." "..#group)
      end
    end
    c.clean(gnd,normal)
    for y=0,559 do for x=0,767 do
      if L.isOpaque(old[2]:getPixel(x,y)) and not L.isOpaque(gnd:getPixel(x,y)) and
         not L.isOpaque(mask:getPixel(x,y)) then
        mask:drawPixel(x,y,c.mask)
        bed:drawPixel(x,y,P.water_sun)
        count=count+1
      end
    end end
    c.clean(bed,nil)
    L.syncNormalMap(gnd,nil,normal,0,0,767,559,L.NORM_GROUND,L.NORM_GROUND)
    spr:saveCopyAs(app.fs.joinPath(c.ase,name..".aseprite"))
    for i,layer in ipairs(layers) do
      L.exportLayerPNG(spr,layer,app.fs.joinPath(out,name..suffix[i]..".png"))
    end
    print(name,"water",count,"bank",bank)
    spr:close()
  end
  for rot=0,3 do
    R.set(rot)
    paint(rot,rot<2 and 2 or 1,1)
    if rot==0 then paint(0,1,0)
    elseif rot==2 then paint(2,2,2)
    elseif rot==1 then paint(1,3,1)
    else paint(3,0,1) end
  end
  print("Eight wetland plates exported")
end
