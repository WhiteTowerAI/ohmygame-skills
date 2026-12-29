-- The oldest households keep the timber SE balcony and its clothesline.
-- Kitchens and shops have their own service side and overhanging signs.
local street={}
local function canopy(S,a,A,v,h,d,skin)
  local C=S.C
  for _,i in ipairs({a+1,A-1}) do
    S.box(i,v,i+1,v+1,0,h,C.timber_mid,C.ink_soft,C.ochre_light)
    S.box(i-1,v,i+1,v+1,0,2,C.stone_mid,C.slate_dark,C.stone_light)
  end
  S.roof({a=a,b=v-d,A=A,B=v+1,h=h},"long",4,skin)
end
function street.cottage(B,F,coast,stem)
  local C,E=B.C,B.era
  if coast then
    -- A dormer over the service stair in the north, a pergola returning
    -- over the side patio in the south. Never enter the balcony deck.
    if B.east then
      B.box(22,2,30,10,0,17,C.stone_sun,C.stone_shade,C.stone_light)
      for v=3,11,3 do B.box(20,v,31,v+1,18,20,C.timber_dark,C.ink_soft,C.ochre_light) end
      B.bed(21,2,30,10,20)
      F.pot(29,22,0)
    else
      B.lodge(1,17,11,29,22,"long",9)
      B.pot(2,26,0)
      F.bed(24,23,30,28,0)
    end
    return
  end
  if E==1 then
    if stem=="bldg_cottage_a" then
      -- Red roof and deep porch, open at the street.
      canopy(B,2,12,29,15,8,"tile")
      F.garden.vine(4,29,17)
      F.pot(6,29,0)
    else
      B.lodge(2,18,12,29,21,"gable",6)
      B.bed(2,19,7,25,0)
      F.rail(6,30,14,0,C.timber_mid)
    end
  elseif E==2 then
    B.lodge(1,14,13,29,34,"gable",10)
    B.bay(true,29,7,24,32,4,"round")
    F.garden.vine(4,29,19)
    F.pot(5,29,0)
  elseif E==3 then
    B.lodge(2,18,12,28,22,"hip",8)
    B.spout(6,24,20,36)
    F.rail(4,29,11,0,C.coal_mid)
    F.pot(12,28,0)
  elseif E==4 then
    B.lodge(2,13,12,29,24,"vault",10)
    F.bed(3,23,9,29,0)
    F.garden.vine(6,27,17)
  end
end
return street
