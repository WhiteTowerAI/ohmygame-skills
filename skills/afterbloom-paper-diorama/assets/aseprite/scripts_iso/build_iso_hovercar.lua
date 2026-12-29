-- Directional skiff. Five hand-drawn profiles plus three reflected facings.
-- The second strip opens a gull door on the curb side, leaving the pin fixed.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(app.fs.joinPath(dir,"iso_bldg_lib.lua"))
local root,C=L.init()
local up,sw,se=L.NORM_TOP,L.NORM_WALL_SW,L.NORM_WALL_SE
local colors={k=C.night_deep,t=C.coal_mid,a=C.steel_dark,s=C.steel_mid,R=C.steel_light,w=C.stone_light,
 P=C.plaster_sun,b=C.copper_mid,d=C.ink_soft,B=C.brick_warm,g=C.ochre_light,y=C.emit_gold,K=C.coal_deep,
 v=C.window_glass,W=C.stone_shade,o=C.timber_dark,e=C.emit_core,r=C.terra_sun}
local east={
 ".....kkkkkkkkkk.....",
 "....kbPPPPwwwwgk....",
 "...kgkRvaaksskkgk...",
 "..kgwkvatkvakttkwk..",
 ".kwwwwwkkkkkkkkwwgkk",
 "kgPPPPwwwwwwwwwwggwk",
 "kyeeggBBBbbktkkyyek.",
 "kbbbggBBBbBkkktbbbk.",
 ".ktttkkkkkttttttkk..",
 "...kkk.....kkkkk...."}
local southeast={
 "...kkkkkk............",
 "..kgPPPwwkk..........",
 ".kkwgwwPPwwkk........",
 "kgkRvgwwwwwggkk......",
 "kwkvvkgkkgggkkak.....",
 "kwgktkvkRvvvvkkak....",
 "kwPgktkkavvvvttgkk...",
 ".kgPggbkkkkttkkwPBk..",
 "..kbgPggBggwwwwwwbbk.",
 "...ktbbgggPPPPwwwggek",
 "....kkttbbgwwyykkegyk",
 "......kkttbbbgBkktkk.",
 "........kktttttkkk...",
 "..........kkbkk......"}
local south={
 "....kkkkkkk....",
 "...kagwwwgak...",
 "..kgPPwwwwwgk..",
 "..kgPwwwwwwgk..",
 ".kRkkgggggkksk.",
 ".kgRvvvvavvtgk.",
 ".kgvvvvvatttgk.",
 "kPkkattatttkkwk",
 "kggPPPPwwwwwggk",
 "kbgwwwwwwwwwgbk",
 "keyggkkkkkggyek",
 "kbBBbkkkkkbBBbk",
 ".ktkktttttkkak.",
 "...kk.....kk..."}
local north={
 ".....kkkkk.....",
 "...kkwwwggkk...",
 "..kgggwwwwggk..",
 ".kgkRRsvaakkgk.",
 ".kgkvaaattkkgk.",
 "kggPPPPwwwWWggk",
 "kgkwPwwwwwWwkgk",
 "kakgggwwwgggkak",
 "kktRttttttttkkk",
 "krbbkkkkkkkbbrk",
 "krgtktkkktktgrk",
 ".kbkktttttkkbk.",
 "...kk.....kk..."}
local northeast={
 "...........kkkkkkk...",
 ".........kkwwwPPPgk..",
 ".......kkgPPwwwwwggk.",
 ".....kkgwwwwwwggkakk.",
 "....kgPPwwwggkRvkagk.",
 "...kggggggkRaktkkgwk.",
 "..kgkkvvtkkatkkbgPbk.",
 ".kgksvvvtkkkgggPwkk..",
 "kgPkkttkkgPPPggkk....",
 "kagwwwwgggBBbkk......",
 "krbtkkkkttrkk........",
 ".krttttttrk..........",
 "..kkakkakk...........",
 "....k..k............."}
local profiles={east,southeast,south,southeast,east,northeast,north,northeast}
local sprite,day,em,norm=L.newBuildingSprite(32,24)
local pages={Image(256,48),Image(256,48),Image(256,48)}
for f=0,15 do
  if f>0 then
    sprite:newEmptyFrame()
    day=sprite:newCel(sprite.layers[1],f+1).image
    em=sprite:newCel(sprite.layers[2],f+1).image
    norm=sprite:newCel(sprite.layers[3],f+1).image
  end
  L.setNormalImg(norm)
  local d=f%8
  local flip=d>=3 and d<=5
  local rows=profiles[d+1]
  local function set(x,y,k)
    if k=="." then return end
    if flip then x=31-x end
    local c=assert(colors[k],k)
    local n=(k=="P" or k=="w" or k=="R") and up or x<15 and sw or se
    local e=(k=="y" or k=="e") and C.emit_gold or (k=="r" or k=="g" and f>=8) and C.emit_orange or L.TRANSPARENT
    day:drawPixel(x,y,c)
    norm:drawPixel(x,y,n)
    em:drawPixel(x,y,e)
  end
  for j,row in ipairs(rows)do
    for i=1,#row do
      local y=17-#rows+j
      if d==0 or d==4 then y=y-1+(i-1)//9 end
      set(15-#row//2+i,y,row:sub(i,i))
    end
  end
  if f>=8 then
    for j,row in ipairs({"..kkk..",".kwPwgk","kakttkk",".kskyk.",".kkggk.","..kggk.","..kbbk.","..kkkk."})do
      for i=1,#row do set(8+i,3+j,row:sub(i,i))end
    end
  end
  L.finalizeNormalMap(day,norm)
  local at=Point(d*32,(f//8)*24)
  for z,im in ipairs({day,em,norm})do pages[z]:drawImage(im,at) end
  sprite.frames[f+1].duration=0.1
end
sprite:newTag(1,8).name="Headings"
sprite:newTag(9,16).name="Boarding"
sprite:saveAs(app.fs.joinPath(root,"aseprite","iso","hovercar.aseprite"))
local path=app.fs.joinPath(root,"godot","assets","iso","sprites","hovercar")
L.exportImagePng(pages[1],path..".png")
L.exportImagePng(pages[2],path.."_emit.png")
L.exportNormalPng(pages[3],path.."_n.png")
L.setNormalImg(nil)
sprite:close()
