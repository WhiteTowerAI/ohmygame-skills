-- Work in the building's local u,v,z space. One rising unit is one screen
-- pixel. Keep the nearest visible sample and its light and normal together.
return function(L,C,d,e,n,ax,ay,w,h)
  local ox,oy=ax-(w-h)//2,ay-(w+h)//4
  local depth={}
  local S={L=L,C=C,W=w,H=h,sun=L.NORM_WALL_SW,side=L.NORM_WALL_SE,up=L.NORM_TOP}
  local function place(x,y,t,c,normal,light)
    assert(x>0 and y>0 and x<d.width-1 and y<d.height-1,
      string.format("%s E%d outside canvas (%d, %d)",S.id or "study",S.era or 0,x,y))
    local i=y*d.width+x
    if depth[i] and depth[i]>t then return end
    depth[i]=t
    assert(type(c)=="number" and type(normal)=="number" and (not light or type(light)=="number"),
      (S.id or "building").." needs a palette colour and a tangent normal")
    d:drawPixel(x,y,c)
    n:drawPixel(x,y,normal)
    e:drawPixel(x,y,light or 0)
  end
  -- Screen-aligned cutwork on a separate drawing plane, for curved ribs.
  function S.pixel(x,y,c,m,lit)
    place(x,y,0,c,m,lit)
  end
  function S.dot(u,v,z,c,m,light,layer)
    local x,y=L.proj(ox,oy,u,v,z)
    place(x,y,(u+v)*16+(layer or 0),c,m or S.sun,light)
  end
  -- Short hand-drawn stamps for details curving away from a planar face.
  function S.stamp(u,v,z,rows,palette,normal,delta)
    local x,y=L.proj(ox,oy,u,v,z)
    for j,line in ipairs(rows) do
      for i=1,#line do
        local k=line:sub(i,i)
        if k~="." then
          local c=assert(palette[k],k)
          place(x+i-1,y+j-1,(u+v)*16+(delta or 5),c,normal or S.sun)
        end
      end
    end
  end
  function S.face(front,at)
    local m=front and S.sun or S.side
    return function(i,z,c,norm,lit,bias)
      S.dot(front and i or at,front and at or i,z,c,norm or m,lit,bias or 2)
    end
  end
  function S.deck(a,b,A,B,z,c)
    assert(c and z < d.height, "missing surface or elevation")
    for u=a,A do for v=b,B do
      S.dot(u,v,z,type(c)=="function" and c(u,v) or c,S.up)
    end end
  end
  function S.box(a,b,A,B,lo,hi,left,right,cap)
    assert(A>=a and B>=b and hi>=lo)
    for z=lo,hi do
      for i=a,A do S.dot(i,B,z,left,S.sun) end
      for i=b,B-1 do S.dot(A,i,z,right,S.side) end
    end
    if cap then S.deck(a,b,A,B,hi,cap) end
  end
  function S.court(a,b,A,B)
    S.box(a,b,A,B,-1,0,C.stone_mortar,C.slate_dark)
    S.deck(a,b,A,B,0,function(u,v)
      if u==A or v==B or u==a or v==b then
        return (u+v)%7==3 and C.stone_shade or C.stone_light
      end
      local x=u+(v//5%2)*4
      if v%5==0 or x%9==0 then return C.stone_mid end
      return (x//9+v//5)%4==0 and C.stone_sun or C.stone_light
    end)
  end
  function S.finish()
    L.addOuterOutline(d,C.ink)
    L.finalizeNormalMap(d,n)
  end
  return S
end
