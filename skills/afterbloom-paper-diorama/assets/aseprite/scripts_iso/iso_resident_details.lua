-- Small costume pieces, registered to the existing foot and walk keys.
-- Walk keys, boots and frame tags stay in the builder. Equipment tracks the hands.
local M = {}

local function ink(C)
  return {
    K=C.ink_deep, k=C.ink, t=C.timber_dark, h=C.timber_mid, b=C.timber_warm,
    o=C.ochre_mid, y=C.ochre_light, w=C.paper_ivory, l=C.plaster_sun, m=C.plaster_mid,
    p=C.plaster_shade, f=C.skin_warm, s=C.skin_shade, a=C.amber, g=C.emit_gold,
    r=C.awning_red, R=C.terra_deep, u=C.koi_peach, z=C.koi_coral, v=C.wifi_violet,
    G=C.pine_mid, d=C.pine_shade, j=C.jungle_deep, e=C.grass_mid, L=C.grass_tip,
    q=C.copper_patina, c=C.glass_tint, B=C.tunic_navy, n=C.night_indigo, A=C.tunic_cobalt,
    i=C.steel_light, I=C.steel_mid, D=C.steel_dark, x=C.slate_dark, X=C.slate_mid,
    P=C.sakura_light, S=C.sakura_deep, H=C.stone_sun, U=C.soil_mid, T=C.soil_deep,
  }
end

-- Five rows of hair or headwear, three of face, then a collar. All directions
-- use the same local axes before the mirrored south-west/north-west passes.
local styles = {
  villager_b={
    top={"...KKKKK....","..KoyyooKK..",".KoywyoobbK.",".KyyoyobbPPK","KooobbohSPPK"},
    face={"KobffbfffhhK","KohffKffKbhK",".KhfsfffsbK."},
    back={"KoyobobbbohK","KboohhbbobhK",".KbhhbbhhbK."},
    front={"..KSRPllSK..","..KlellGelK.","..KbelwleGK.","..KebeeedGK.","..KeboeedGK.","..KGlmlpGdK."},
    rear={"..KhhSPSbK..","..KGeePeGK..","..KelGlddK..","..KebbbbGK..","..KeGlledK..","..KGelGedK.."},
  },
  farmer={
    top={"...KKKKKK...","..KyylyooK..","..KobooobK..",".KRRrrRRTkK.","KyyllyyooobK"},
    front={"..KrrylRK...","..KlBllbAK..","..KlgAAgBlK.","..KlAAccBk..","..KAtcABBK..","...KbohtK..."},
    rear={"..KhrRrrhK..","..KlbllblK..","..KlAbblBK..","..KlAbAhBK..","..KByohtAK..","...KbbhhK..."},
  },
  builder={
    top={"....KKKK....","..KKrrzRKK..",".KrzuzrrRRK.","KrzrrrRRRbRK","KRRRboyobhhK"},
    front={"..KmlwlbtK..","..KltmmtlK..","..KlobobhK..","..KboiyohK..","..KhbbohhK..","..KttgtttK.."},
    rear={"..KhhmmbhK..","..KlbllhlK..","..KllbhlmK..","..KlhoobmK..","..KbbttbbK..","..KttgtttK.."},
  },
  miner={
    top={"....KKKK....","..KKiiIiDK..",".KiiIIKggDK.",".KiIDXKwgDK.","KIDDDDDDDDnK"},
    front={"..KqccqjDK..","..KDbbyobK..","..KIoKooUK..","..KIbhoohK..","..KDobgobK..","..KttttyhK.."},
    rear={"..KttqqjdK..","..KXhobDiK..","..KbyhIDoK..","..KbhXDtUK..","..KXoDtohK..","..KthhttUK.."},
  },
  driller={
    top={"...KKKKKK...","..KyyzobbhK.",".KzroKggKbhK",".KrrbKwgyhhK","KohhttttbbhK"},
    front={"..KyocBybK..","..KlbAoghK..","..KAcAbbBK..","..KAAiAobK..","..KBAABByK..","..KttgthhK.."},
    rear={"..KhtbbhhK..","..KAbAbbBK..","..KAAbohBK..","..KAAbboBK..","..KBhoBBBk..","..KttgthhK.."},
  },
  sweeper={
    top={"...KKKK.....","..KylyyoKK..",".KyyoyooobK.",".KddGqGdGdK.","KylyyooobhK."},
    front={"..KllqmldK..","..KlqeGqdK..","..KlqeqqdK..","..KebqGjdK..","..KbybGjdK..","..KthgtttK.."},
    rear={"..KhhtthhK..","..KlbGqdlK..","..KlqbeGdK..","..KqGdbydK..","..KGqbGbbK..","..KthgtttK.."},
  },
  technician={
    top={"...KKKKKK...","..KoyyggoK..",".KyyogyobK..",".KobbrbbohK.","KbbhtthhtttK"},
    front={"..KqlBqqlK..","..KboAAobK..","..KAgyBogK..","..KBAAcABK..","..KbKhBhBK..","..KohtgohK.."},
    rear={"..KhhqqqhK..","..KlbABblK..","..KAbyygbK..","..KBtiIDtK..","..KBtqqDtK..","..KttbbttK.."},
  },
  healer={
    top={"...KKKKK....","..KbbhbhKK..",".KhoboheGhhK","KbbhhhyLldhK","KhhhbhttthhK"},
    face={"KthffhffshhK","KthffKffKhtK",".KhfsfffsbK."},
    back={"KbbhbhhhhhtK","KhhhtthbthtK",".KthhhthhtK."},
    front={"..KGellddK..","..KmlwlGlK..","..KlllrllK..","..KmlrrrmK..","..KlllrmpK..","..KohgbbhK.."},
    rear={"..KtheehtK..","..KlewwdmK..","..KlwblmpK..","..KllmblpK..","..KlmmbhpK..","..KhbgbhhK.."},
  },
  scholar={
    top={"...KKKKKK...","..KAcAABnnK.",".KAAAABnnnK.",".KnnnyynnoyK",".KHHmmpppyK."},
    face={".KlffsfffmK.",".KmffKffKpK.","..KfsfffsK.."},
    back={".KHHmlmmpIK.",".KmlmmpipIK.","..KmmmpppK.."},
    front={"..KmygmbAK..","..KAcylbBK..","..KAcyhwoK..","..KAoyhmoK..","..KBbyhphK..","..KBAynABK.."},
    rear={"..KmmyypIK..","..KAbAAAaK..","..KAbBBBbK..","..KAAhboBK..","..KBAbnnnK..","..KBbtyBnK.."},
  },
  firefighter={
    top={"....KKKK....","...KylgoK...","..KyylgoaK..",".KyoyoKygKK.","KayaoaRogroK"},
    front={"..KRrrylRK..","..KzzygrRK..","..KrryrgRK..","..KloyyyRK..","..KRArrRBK..","..KttgtttK.."},
    rear={"..KRryyrRK..","..KrbllbrK..","..KroilbrK..","..KroimboK..","..KrryyrrK..","..KttgtttK.."},
  },
  officer={
    top={"...KKKKKK...","..KcAAABnK..",".KAAAgyBBnK.",".KnnnygnnnK.","KnnnntbbonnK"},
    front={"..KBlBlBnK..","..KAcAgAnK..","..KABbyBnK..","..KBboBgnK..","..KBgbBBnK..","..KttgtttK.."},
    rear={"..KthtthtK..","..KAbAABBK..","..KABbABnK..","..KBBAbBnK..","..KBBBnbnK..","..KttgtttK.."},
  },
  steward={
    top={"...KKKKK....","..KeGGeGK...","..KGedGddK..",".KdddgyjdK..","KqGdddddhtK."},
    front={"..KrrzyrRK..","..KlGeGdlK..","..KlGgGdlK..","..KGeGgbbK..","..KebbyykK..","..KttgtthK.."},
    rear={"..KthrrRhK..","..KGbrGedK..","..KGebGddK..","..KbbobbdK..","..KtbyhtdK..","..KthhhhUK.."},
  },
}

local face = {".KhffsfffhK.",".KthfKffKtK.","..KfsfffsK.."}
local hair = {".KbhbbhhhtK.",".KhbthhbhtK.","..KthhtthK.."}
local function stamp(im,x,y,rows,pal,flip)
  for j,row in ipairs(rows) do
    assert(#row == 12, row)
    for i=1,12 do
      local c = row:sub(i,i)
      if c ~= "." then im:drawPixel(x+(flip and 12-i or i-1), y+j-1, assert(pal[c],c)) end
    end
  end
end

function M.walk(spr,L,name)
  local key = name:sub(5)
  local spec = styles[key]
  if not spec then return end -- Mayor and the approved resident A.
  local pal = ink(L.C)
  local equipment = key == "sweeper" or key == "technician" or key == "driller" or key == "firefighter"
  for i=1,16 do
    local im = spr.layers[1]:cel(i).image
    local phase = (i-1)%4
    local flip, rear = (i-1)%8 >= 4, i>8
    local y0 = phase%2 == 0 and 2 or 1
    local function px(x,y,v) im:drawPixel(flip and 15-x or x,y,v) end
    -- Only the costume changes. The original legs still define the contact pose.
    for y=0,16 do
      for x=0,15 do
        px(x,y,L.TRANSPARENT)
      end
    end
    stamp(im,2,y0,spec.top,pal,flip)
    stamp(im,2,y0+5,rear and (spec.back or hair) or (spec.face or face),pal,flip)
    stamp(im,2,y0+8,rear and spec.rear or spec.front,pal,flip)
    local gown = key == "villager_b" or key == "scholar" or key == "healer"
    -- Extend the waist into the original trouser or skirt row on the up beat.
    for y=y0+14,16 do
      for x=4,11 do
        local c=im:getPixel(flip and 15-x or x,17)
        if L.isOpaque(c) then px(x,y,c) end
      end
    end
    local left = phase == 1 and 2 or 3
    local right = (phase == 3 and not equipment) and 13 or 12
    local sleeve = ({builder="l",miner="I",firefighter="r",scholar="A",officer="B",steward="l"})[key] or "l"
    for _,x in ipairs{left,right} do
      local dir = x<8 and 1 or -1
      local raised = (phase==3 and x<8) or (phase==1 and x>8)
      local hand = y0 + (raised and 10 or 11)
      px(x,y0+9,pal.K)
      px(x,hand+1,pal.K)
      px(x,hand,pal.f)
      if not raised then px(x,y0+10,pal[sleeve]) end
      px(x-dir,y0+10,pal.K)
      px(x-dir,hand,pal.K)
      if (left==2 and x==left) or (right==13 and x==right) then
        px(x+dir,y0+9,pal.K)
        px(x+dir,y0+10,pal[sleeve])
        px(x+dir,hand,pal.K)
      end
    end
    -- A consistent grip through all four keys. The hand stays ahead of
    -- the handle, with the head of the tool outside the face.
    local function gear(x0,dy,rows)
      for j,row in ipairs(rows) do
        for x=1,#row do
          local c=row:sub(x,x)
          if c~="." then px(x0+x-1,y0+dy+j-1,pal[c]) end
        end
      end
    end
    if key=="driller" then
      gear(10,9,{"..K.K","..KiK",".KfDK","KbDK.","KoK..",".K..."})
    elseif key=="sweeper" then
      gear(11,4,{"..K..",".KbK.",".KhK.",".KhK.",".KhK.",".KhK.",".KhK.",".KfK.","KroyK","KgyoK","KoybK","KKKKK"})
    elseif key=="technician" then
      gear(12,5,{".KKK","KiiK","KIDK","KIDK","KIDK","KIDK","KfDK",".KK."})
    elseif key=="firefighter" then
      gear(1,10,{".KKK.",".KfK.","KiciK","KIDDK",".KKK."})
    end
    if gown then
      for y=16,18 do
        if L.isOpaque(im:getPixel(6,y)) then px(6,y,pal[key=="villager_b" and "L" or key=="healer" and "w" or "A"]) end
      end
    end
  end
end

-- Work poses have different hand positions and equipment. Keep their tools
-- and blade silhouettes, picking out a collar, belt buckle and hair glint.
local function detail(im,x0,y0,flip,points,C)
  for _,p in ipairs(points) do
    local x,y=x0+(flip and 15-p[1] or p[1]),y0+p[2]
    local old=im:getPixel(x,y)
    if app.pixelColor.rgbaA(old)>0 and old~=C.ink and old~=C.ink_deep then im:drawPixel(x,y,p[3]) end
  end
end

function M.actions(im,C)
  for r=0,1 do
    for col=0,7 do
      local role=math.floor(col/2)+1
      local trim=({C.awning_red,C.copper_patina,C.ochre_light,C.awning_red})[role]
      local y=col%2==1 and 1 or 0
      detail(im,col*16,r*24,r==1,{
        {5,5+y,C.ochre_light},{6,5+y,C.plaster_sun},{7,5+y,C.ochre_light},
        {6,10+y,trim},{7,10+y,trim},{8,11+y,trim},{9,11+y,C.plaster_sun},
        {6,13+y,C.timber_mid},{7,14+y,C.emit_gold},{8,14+y,C.timber_dark},
      },C)
    end
  end
end

function M.balcony(im,C)
  for col=0,7 do
    local trim=col<2 and C.awning_red or col<4 and C.sakura_light or C.plaster_sun
    detail(im,col*16,(col==1 or col==4 or col==5 or col==7) and -1 or 0,false,{
      {5,5,C.ochre_light},{6,5,C.plaster_sun},{7,5,C.ochre_light},{8,6,C.timber_warm},
      {6,10,trim},{7,10,trim},{8,10,C.paper_edge},{9,11,trim},{7,11,trim},
      {6,12,C.timber_mid},{7,13,C.timber_warm},{8,14,C.emit_gold},{9,14,C.timber_dark},
    },C)
  end
end
return M
