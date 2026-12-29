-- Second residential plan for each era and coast. Stone steps and the
-- balcony position are fixed. Each generation reworks the back of the lot.
local join=app.fs.joinPath
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(join(dir,"..","iso_bldg_lib.lua"))
local root,C=L.init()
local planes=dofile(join(dir,"planes.lua"))
local details=dofile(join(dir,"fittings.lua"))
local function paint(E,east)
  local s,d,e,n=L.newBuildingSprite(80,80)
  local S=planes(L,C,d,e,n,40,58,32,32)
  S.era,S.id,S.east=E,"return house",east
  details(S)
  local dot,box,up,side=S.dot,S.box,S.up,S.side
  local trim=east and C.tunic_navy or C.jungle_shade
  local left=east and C.plaster_sun or E==1 and C.jungle_shade or E==3 and C.brick_warm or C.stone_sun
  local right=east and C.stone_mid or E==1 and C.jungle_deep or E==3 and C.canyon_deep or C.stone_shade
  local V=east and 20 or 23
  S.court(1,2,31,31)
  local function walls(a,b,A,B,h,base)
    box(a,b,A,B,base or 1,h,left,right,C.stone_light)
    if not base then box(a,b,A,B,0,3,C.stone_shade,C.slate_dark,C.stone_sun) end
    for _,front in ipairs({true,false}) do
      local face=S.face(front,front and B or A)
      local first,last=front and a or b,front and A or B-1
      local sun=front and C.paper_edge or C.stone_mid
      for i=first,last do
        if E<4 and not east then
          for z=base or 5,h-2 do
            if E==3 then
              local seam=i+(z//3%2)*3
              if z%3==0 and seam%7<4 or seam%7==0 then face(i,z,front and C.canyon_shade or C.soil_mid) end
            elseif z%3==0 then
              face(i,z,E==1 and C.pine_deep or front and C.plaster_shd or C.stone_mortar)
            end
          end
        end
        face(i,h,C.ink_soft)
        face(i,h-1,front and C.slate_light or C.slate_mid)
        if not base then face(i,4,front and trim or C.steel_dark) end
        if i==first or i==last then
          for z=base or 4,h-1 do face(i,z,sun) end
        end
      end
    end
    return {a=a,b=b,A=A,B=B,h=h}
  end
  local function entry(x)
    S.bay(true,V,x,2,16,5,"door")
    for i=0,1 do box(x-5,V+1+3*i,x+5,V+3+3*i,0,2-i,C.stone_mortar,C.slate_dark,C.stone_sun) end
    for i=x-3,x+3 do dot(i,V+1,3,i%2==1 and C.timber_mid or C.timber_dark) end
    S.lantern(x+6,V+1,11)
  end
  local function balcony()
    if east then S.porch(5,20,23,23,16,false)
    else S.porch(3,23,21,25,17,false) end
  end
  local function eaves(p,shape,h,material)
    S.roof(p,shape,h,material)
    for i=p.a,p.A do
      dot(i,p.B,p.h-2,i%4==0 and C.timber_mid or C.stone_sun,S.sun,nil,3)
    end
  end
  local function slate(x,v,z)
    local u=x-4
    box(u,v-7,x+4,v,z-12,z,C.plaster_sun,C.stone_mortar,C.stone_light)
    S.bay(true,v,x,z-9,z-1,4,"round")
    S.roof({a=u,b=v-7,A=x+4,B=v,h=z},"gable",5,"slate")
  end
  if E==1 then
    local p=walls(3,3,28,V,east and 19 or 26)
    entry(12)
    S.bay(true,V,23,6,15,4)
    S.bay(false,28,11,6,15,5)
    if east then
      -- A lower fishermen's house with walkable roof and shade arcade.
      S.rail(4,V,27,20,C.tunic_navy)
      S.bed(4,6,13,13,19)
      local room=walls(14,4,27,15,28,19)
      S.bay(true,15,20,20,27,5)
      eaves(room,"hip",6,"tile")
      S.spout(21,7,25,40)
      S.garden.vine(5,25,20)
    else
      for _,i in ipairs({9,20}) do
        S.bay(true,V,i,18,24,4)
        dot(i-4,V,24,C.plaster_mid)
      end
      eaves(p,"salt",13,"cedar")
      slate(15,22,36)
      S.spout(7,15,29,45)
    end
    balcony()
  elseif E==2 then
    local p=walls(2,3,29,V,east and 30 or 29)
    entry(12)
    S.bay(true,V,23,6,14,4,"round")
    for _,i in ipairs({9,21}) do S.bay(true,V,i,18,26,4,"round") end
    for _,v in ipairs({7,16}) do S.bay(false,29,v,6,21,4,"round") end
    balcony()
    if east then
      eaves(p,"long",7,"tile")
      -- Raised azure-edged frontispiece and inset ceramic star.
      for u=2,29 do
        local r=math.abs(u-15)
        local z=r<6 and 40-(r*r)//4 or r<10 and 33 or 31
        for t=27,z do
          local c=t==z and C.stone_crown or t==z-1 and C.tunic_navy or t==29 and C.copper_mid or C.stone_sun
          if r+math.abs(34-t)<=3 then c=(u==15 or t==34) and C.copper_hi or C.water_deep end
          dot(u,V+3,t,c)
        end
      end
      S.spout(21,7,29,44)
    else
      eaves(p,"gable",12,"slate")
      S.bay(true,V,15,30,37,4,"round")
      S.spout(7,15,27,46)
      S.garden.vine(4,27,20)
    end
  elseif E==3 then
    local p=walls(3,3,28,V,29)
    entry(12)
    S.bay(true,V,23,6,15,4)
    for _,u in ipairs({8,16,24}) do S.bay(true,V,u,18,26,3,"round") end
    for _,v in ipairs({7,16}) do
      for _,z in ipairs({5,17}) do S.bay(false,28,v,z,z+9,4) end
    end
    if east then
      -- A full-width, open terrace under a shorter tiled roof.
      S.bed(4,4,14,16,29)
      local room=walls(15,4,27,15,38,29)
      S.bay(true,15,21,30,37,5)
      S.hip(14,3,28,16,39,5,"tile")
      S.rail(4,20,26,30,C.steel_dark)
      S.spout(8,15,29,45)
    else
      eaves(p,"barn",11,"zinc")
      slate(10,23,37)
      S.spout(22,7,31,47)
      S.rail(6,V,24,17,C.coal_mid)
    end
    balcony()
  elseif E==4 then
    local p=walls(2,3,29,V,22)
    entry(11)
    S.bay(true,V,24,6,15,4)
    S.bay(false,29,12,6,18,7)
    balcony()
    if east then
      eaves(p,"wing",10,"glass")
      S.bay(true,V,12,16,21,7)
      S.spout(21,7,24,41)
      S.garden.vine(5,24,20)
    else
      S.bed(3,4,12,20,22)
      local p2=walls(13,4,28,21,30,22)
      S.bay(true,21,20,23,29,6)
      S.bay(false,28,12,23,29,6)
      eaves(p2,"vault",9,"glass")
      S.spout(6,12,21,44)
      S.rail(4,23,26,23,C.copper_patina)
    end
  else
    local p=walls(2,3,29,V,21)
    entry(12)
    S.bay(false,29,11,6,17,6)
    S.bay(true,V,23,5,16,4)
    S.bed(3,4,28,V-2,22)
    S.rail(4,V,26,24,C.steel_dark)
    local a=east and 3 or 17
    box(a,4,a+11,17,23,38,C.stone_light,C.stone_shade,C.stone_sun)
    S.bay(true,17,a+5,26,36,4)
    S.bay(false,a+11,10,26,35,5)
    box(a-1,3,a+12,18,37,39,C.steel_dark,C.coal_mid,C.stone_sun)
    S.deck(a+1,5,a+10,16,39,C.steel_dark)
    for i=a+2,a+9,3 do box(i,5,i,16,39,40,C.steel_mid,C.steel_dark,C.steel_mid) end
    if east then
      S.corner(24,5,28,12,22,34,C.copper_mid)
      for v=5,13,3 do box(13,v,25,v+1,32,33,C.stone_light,C.coal_mid,C.stone_sun) end
    else
      S.corner(4,6,8,11,21,31,C.copper_patina)
      S.bay(true,11,6,22,29,2)
    end
    S.porch(4,V,22,V+2,16,false)
    for u=3,28 do
      dot(u,V+1,21,C.steel_dark)
      dot(u,V+1,22,C.stone_sun,up)
      dot(u,V+1,20,u%5<2 and C.copper_mid or C.steel_mid)
    end
    for v=5,V-1,3 do
      for z=6,18 do dot(30,v,z,C.steel_mid,side) end
    end
  end
  S.pot(26,26,0)
  if E~=1 or not east then S.pot(5,28,0) end
  S.finish()
  local region=east and "algarve" or "new_england"
  local stem="bldg_return_e"..E.."_cottage_"..region
  L.saveBuildingTriple(s,d,e,n,stem,app.params.masters or join(root,"aseprite","iso"),
    app.params.output or join(root,"godot","assets","iso","buildings"))
  print("Return",stem)
end
for E=1,5 do paint(E,false);paint(E,true) end
