-- Five registered poses. Only local leaf edges, short veins and their
-- paired normals/caps may move by one pixel. No outline or limb translation.
-- The back two slots remain fixed in every pose.
return function(prefix, width)
  local inputs,outputs={},{}
  local paths={prefix..".png",prefix.."_n.png",prefix.."_cap_map.png"}
  for i,path in ipairs(paths) do
    local original=Image{fromFile=path}
    assert(original.height==64)
    inputs[i]=original
    outputs[i]=Image(original.width,320,ColorMode.RGB)
    for row=0,4 do outputs[i]:drawImage(original,Point(0,64*row)) end
  end
  local source=inputs[1]
  local function pixel(x,y) return source:getPixel(x,y) end
  local function solid(x,y) return app.pixelColor.rgbaA(pixel(x,y))>0 end
  local function light(x,y)
    local c=pixel(x,y)
    return app.pixelColor.rgbaG(c)*2+app.pixelColor.rgbaR(c)
  end
  for pose=1,4 do
    local direction=pose<=2 and 1 or -1
    local group=(pose-1)%2
    for slot=2,source.width//width-1 do
      local left=slot*width
      -- Follow the contours of a lit face, alternating the tips on the
      -- two sides of the same branch. Leave the lower junctions alone.
      local chosen={}
      for y=2,58 do
        local start=left+2
        local finish=left+width-3
        local x=direction==1 and start or finish
        while x>=start and x<=finish do
          local u=x+direction
          local advance=1
          if solid(x,y) and solid(x-direction,y) and
              ((x-left)//5+y//3+slot)%2==group and
              not chosen[x] and not chosen[u] then
            local lit=light(x,y)
            local inside=solid(u,y)
            local edge=not inside and (solid(u,y+1) or solid(u,y-1)) and
              solid(x,y+1) and solid(x-direction,y+1)
            local ridge=inside and lit-light(u,y)>74 and lit>317 and
              (not solid(x,y-1) or light(x,y-1)<lit)
            if edge or ridge then
              for k,original in ipairs(inputs) do
                local changed=outputs[k]
                changed:drawPixel(u,y+64*pose,original:getPixel(x,y))
                local old=inside and original:getPixel(u,y) or original:getPixel(x-direction,y)
                changed:drawPixel(x,y+64*pose,old)
              end
              chosen[x]=true
              chosen[u]=true
              advance=4
            end
          end
          x=x+advance*direction
        end
        if y%4==0 then chosen={} end
      end
    end
  end
  for i,path in ipairs(paths) do outputs[i]:saveAs(path) end
end
