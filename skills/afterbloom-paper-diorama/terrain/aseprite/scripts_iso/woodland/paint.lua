-- Terrain trees in the existing IsoTreeWind slots. Each bough has its own
-- rest drawing. The two wood slots are fixed in every gust and every season.
return function(L,C,root)
  local scripts=root.."/aseprite/scripts_iso/"
  local out=app.params.out or root
  local masters=out.."/aseprite/iso/grove/"
  local textures=out.."/godot/assets/iso/weather_maps/trees/grove/"
  app.fs.makeAllDirectories(masters)
  app.fs.makeAllDirectories(textures)
  local rgb=app.pixelColor.rgba
  local abs,min,max,floor=math.abs,math.min,math.max,math.floor
  local function round(x) return floor(x+.5) end
  local bark={C.ink,C.soil_dark,C.soil_mid,C.soil_warm,C.timber_warm,C.soil_hi,C.canyon_deep,C.canyon_shade}
  local normal={}
  for i,n in ipairs{{.23,.14,.93},{.20,.31,.93},{.09,.46,.88},{-.06,.62,.77},
      {-.17,.78,.56},{-.29,.82,.48},{-.36,.87,.37},{-.39,.88,.28}} do
    normal[i]=L.packNormal(table.unpack(n))
  end
  local trunk={L.packNormal(.35,.19,.86),L.packNormal(.21,.27,.85),
    L.packNormal(-.06,.33,.81),L.packNormal(-.33,.39,.79),L.packNormal(-.49,.53,.62)}
  local tips=dofile(scripts.."iso_leaf_tips.lua")
  return function(name,width,slots,palette,draw,bare)
    local sprite=L.newSprite(width*(2+slots),64,{"Trunk","Branches","Foliage","Normal","Snow"})
    local img={}
    for i,layer in ipairs(sprite.layers) do img[i]=L.getLayerImage(sprite,layer.name) end
    local t={name=name,colors=C}
    local function mark(slot,x,y,c,n,snow)
      assert(slot>=0 and slot<slots+2 and x>0 and x<width-1 and y>0 and y<62,
        name.." slot "..slot.." at "..x..","..y)
      local u=x+slot*width
      img[min(3,slot+1)]:drawPixel(u,y,c)
      img[4]:drawPixel(u,y,n)
      img[5]:drawPixel(u,y,snow or 0)
    end
    function t.wood(slot,x,y,k)
      assert(slot==0 or slot==1)
      mark(slot,x,y,bark[k],trunk[k] or trunk[k==7 and 2 or 4])
    end
    function t.stone(x,y,c,k)
      mark(0,x,y,c,normal[k])
    end
    function t.leaf(slot,x,y,k)
      assert(slot>=2)
      local rank=min(8,max(1,k))
      local cap=rank>=5 and rgb(max(1,8-rank),rank-4,0,255) or 0
      mark(slot,x,y,palette[rank],normal[rank],cap)
    end
    -- A line of numbers is one pixel row. A dot leaves the layer below
    -- showing through. The position is always relative to the sprite cell.
    function t.patch(slot,x,y,rows,side,shift)
      local put=slot<2 and t.wood or t.leaf
      for j,row in ipairs(rows) do
        for i=1,#row do
          local k=tonumber(row:sub(i,i))
          if k then put(slot,x+(i-1)*(side or 1),y+j-1,k+(shift or 0)) end
        end
      end
    end
    -- The exposed sunward face is a thin strip of warm timber. A small
    -- knuckle at diagonal joins keeps a one pixel twig from breaking off.
    function t.limb(slot,points)
      for i=2,#points do
        local a,b=points[i-1],points[i]
        local dx,dy=b[1]-a[1],b[2]-a[2]
        local steps=max(1,abs(dx),abs(dy))
        local vertical=abs(dy)>=abs(dx)
        local px,py=a[1],a[2]
        for j=0,steps do
          local f=j/steps
          local x,y=round(a[1]+dx*f),round(a[2]+dy*f)
          local size=round((a[3] or 1)*(1-f)+(b[3] or 1)*f)
          if x~=px and y~=py and size<=2 then t.wood(slot,px,y,2) end
          for k=0,size-1 do
            local off=k-size//2
            local shade=size==1 and 2 or k==size-1 and 1 or k==0 and 4 or k==1 and size>=4 and 3 or 2
            t.wood(slot,x+(vertical and off or 0),y+(vertical and 0 or off),shade)
          end
          px,py=x,y
        end
      end
    end
    function t.frame(stem,forks)
      for _,points in ipairs(forks) do t.limb(1,points) end
      t.limb(0,stem)
    end
    draw(t)
    sprite.layers[4].isVisible=false
    sprite.layers[5].isVisible=false
    local base=textures..name
    L.saveAndExport(sprite,masters..name..".aseprite",base..".png")
    L.exportLayerPNG(sprite,"Normal",base.."_n.png")
    L.exportLayerPNG(sprite,"Snow",base.."_cap_map.png")
    if bare then
      local winter=Image(width,64,ColorMode.RGB)
      local wn=Image(width,64,ColorMode.RGB)
      for _,i in ipairs{1,0} do
        local rect=Rectangle(i*width,0,width,64)
        winter:drawImage(Image(img[i+1],rect),Point(0,0))
        wn:drawImage(Image(img[4],rect),Point(0,0))
      end
      winter:saveAs(base.."_winter.png")
      wn:saveAs(base.."_winter_n.png")
    end
    sprite:close()
    tips(base,width)
    print("Painted",name)
  end
end
