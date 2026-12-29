-- Coupled to the same depth buffer as the masonry. All locations are
-- relative to the lot, so recesses and overhangs project onto both faces.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local roof=dofile(app.fs.joinPath(dir,"roof.lua"))
local plants=dofile(app.fs.joinPath(dir,"terrace_plants.lua"))
local hip=dofile(app.fs.joinPath(dir,"hip.lua"))
return function(S)
  local C,L,dot=S.C,S.L,S.dot
  local side,up,sun=S.side,S.up,S.sun
  local east,E=S.east,S.era
  S.garden=plants(S)
  S.brass=E>=4 and C.copper_hi or C.ochre_light
  S.edge=east and C.tunic_navy or C.jungle_shade
  S.steel=E>=3 and C.steel_dark or C.timber_dark
  S.body=E==5 and "stone" or east and "lime" or E==1 and "cedar" or E==3 and "brick" or E==4 and "stone" or "wood"
  S.pitch=E==4 and "glass" or east and "tile" or E==2 and "cedar" or "slate"
  function S.roof(p,shape,high,skin) roof(S,p,shape,high,skin or S.pitch) end
  function S.hip(a,b,A,B,z,rise,mat)
    local tones={
      slate={C.coal_deep,C.night_indigo,C.coal_mid,C.steel_dark,C.glass,C.steel_light},
      copper={C.ink_soft,C.jungle_deep,C.jungle_shade,C.jungle_mid,C.copper_patina,C.copper_hi},
      glass={C.coal_mid,C.tunic_navy,C.glass,C.glass_tint,C.crystal_mid,C.steel_light},
      zinc={C.coal_deep,C.coal_mid,C.steel_dark,C.glass,C.steel_mid,C.steel_light}
    }
    hip(S,a,b,A,B,z,rise,tones[mat or S.pitch])
  end
  function S.rail(a,v,A,z,ink)
    local c=ink or S.steel
    for u=a,A do
      dot(u,v,z,C.slate_dark)
      dot(u,v,z+4,c)
      dot(u,v,z+5,C.stone_sun,up)
      if (u-a)%3==0 or u==A then
        for t=1,3 do dot(u,v,z+t,c) end
      end
      if u==a or u==A then dot(u,v,z+6,S.brass,up) end
    end
  end
  function S.corner(a,b,A,B,z,hi,skin)
    S.box(a,b,A,B,z,hi,C.stone_light,C.stone_mortar,C.stone_sun)
    for j=z,hi do
      if (j-z)%5==0 then
        for i=a,A do dot(i,B,j,C.stone_mid,sun) end
        for i=b,B-1 do dot(A,i,j,C.slate_mid,side) end
      end
      if skin then dot(A-1,B,j,skin) end
    end
  end
  function S.bands(p,z,edge)
    p:course(z,C.stone_mortar,C.slate_dark)
    p:course(z+1,edge or C.stone_sun,C.stone_mid)
  end
  function S.pot(x,y,z) S.garden.pot(x,y,z) end
  function S.spout(i,j,base,hi)
    local tone=E>=3 and not east and C.canyon_shade or C.stone_sun
    local shade=E>=3 and not east and C.canyon_deep or C.stone_shade
    S.box(i-2,j-2,i+2,j+2,base,hi-1,tone,shade)
    S.box(i-3,j-3,i+3,j+3,hi-1,hi,C.ink_soft,C.coal_mid,C.stone_light)
    S.deck(i-1,j-1,i+1,j+1,hi,C.ink)
    for t=base+3,hi-2,5 do
      for u=i-2,i+2 do dot(u,j+2,t,east and C.tunic_cobalt or C.slate_light) end
    end
  end
  function S.lantern(u,v,z)
    for i=-1,1 do
      dot(u+i,v,z+2,C.coal_deep)
      dot(u+i,v,z-2,C.ink_soft)
      for j=-1,1 do
        dot(u+i,v,z+j,i==0 and C.emit_gold or C.timber_dark,sun,i==0 and C.emit_gold or nil,5)
      end
    end
    dot(u,v,z+3,S.brass,up)
  end
  -- Slab, floor shadows, paired supports and braces, with optional railing.
  function S.porch(a,b,A,B,z,railing)
    local post=E>=3 and S.steel or east and C.stone_light or C.timber_mid
    for _,i in ipairs({a+1,A-2}) do
      S.box(i,B-1,i+1,B,0,z-1,post,east and C.stone_mortar or C.ink_soft)
      S.box(i-1,B-1,i+2,B,0,2,C.stone_shade,C.slate_dark,C.stone_light)
      for k=0,3 do
        dot(i+(i==a+1 and k or 1-k),B,z-5+k,post)
      end
    end
    S.box(a,b,A,B+1,z-1,z,C.ink_soft,C.slate_dark,C.stone_mid)
    for i=a,A do
      dot(i,B+1,z,C.stone_sun,up)
      dot(i,B+1,z-1,i%5==1 and S.brass or S.edge)
    end
    if railing then S.rail(a,B+1,A,z+1) end
  end
  function S.flag(i,j,z,h,red)
    for k=z,z+h do dot(i,j,k,k==z+h and S.brass or C.timber_dark) end
    for dx=1,9 do
      local yy=(dx//3)%2
      for dz=0,5 do
        if dx<8 or math.abs(dz-3)>dx-8 then
          local col=red and (dx<4 and C.terra_mid or C.terra_shd) or (dx<4 and C.glass_tint or C.tunic_cobalt)
          if dz==1 and dx<8 then col=C.stone_sun end
          dot(i-dx,j,z+h-1-dz+yy,col)
        end
      end
    end
  end
  function S.bed(a,b,A,B,z)
    S.box(a,b,A,B,z,z+2,C.stone_mid,C.slate_dark,C.stone_sun)
    S.deck(a+1,b+1,A-1,B-1,z+2,C.jungle_deep)
    local leaf={l=C.grass_sun,h=C.grass_tip,d=C.jungle_deep,g=C.jungle_shade,m=C.pine_mid,v=C.pine_sun}
    for v=b+2,B-1,4 do
      for i=a+2+(v%3),A-1,4 do
        local tall=(i+v//2)%3==0
        local rows=tall and {"..lh..","v..lv.","ml.gvm",".glgdm","gdmgg.",".dgd.."} or
                            {"vm..l",".vgvm",".gmg.","..d.."}
        S.stamp(i-1,v+1,z+1+#rows,rows,leaf,sun,9)
      end
    end
  end
  -- Door and display glazing have side reveals and proper drip ledges.
  function S.bay(front,at,mid,lo,hi,r,mode)
    local face=S.face(front,at)
    local bronze=S.brass
    local mullion=E<=2 and C.timber_dark or C.coal_mid
    local open=mode=="open"
    local door=mode=="door"
    local curved=mode=="round"
    for x=-r,r do
      local k=math.abs(x)
      local high=hi-(curved and math.floor(3*x*x/(r*r)+.4) or 0)
      for z=lo,high do
        local col,light=front and C.tunic_navy or C.night_indigo,nil
        if k==r or z==high then col=front and C.stone_light or C.stone_shade
        elseif z==high-1 or k==r-1 then col=mullion
        elseif z==lo then col=C.slate_dark
        elseif door and z<hi-5 then
          col=x%2==0 and (east and C.water_deep or C.timber_mid) or (east and C.tunic_navy or C.soil_dark)
          if k==1 and z==lo+5 then col=bronze end
        elseif open then col=z==lo+1 and C.steel_dark or C.night_indigo
        elseif x==0 or z==hi-5 and hi-lo>7 then col=mullion
        else
          col=(z==high-2 or x==2-r) and C.glass_tint or front and C.glass or C.tunic_navy
          if E<5 then light=z<lo+3 and C.emit_orange or (front and C.emit_gold or C.ochre_light)
          elseif z==hi-3 and k<=2 then light=C.ochre_light end
        end
        face(mid+x,z,col,nil,light,7)
      end
      face(mid+x,lo-1,front and C.stone_sun or C.stone_mid,up,nil,7)
    end
  end
end
