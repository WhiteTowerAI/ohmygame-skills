-- Feather the foot of the Shield into the existing valley. Pick complete
-- pixels from one landscape at a time, including normals and water masks.
return function(L,C)
 local floor,abs,min,max,sin=math.floor,math.abs,math.min,math.max,math.sin
 local leaf=L.packNormal(-.17,.81,.55)
 local wood=L.packNormal(-.33,.39,.79)
 -- Keep a small bank under low pines as the river rounds the bend.
 -- Wood and crown normals distinguish the trees from grass of the same hue.
 local function footing(p,i,j)
  local best=0
  for y=-5,5 do for x=-11,11 do
   if p[2]:getPixel(i+x,j+y)==wood then
    best=max(best,1-(x*x/121+y*y/25))
   end
  end end
  return best
 end
 local function hash(i,j)
  local a=(i*741103597+j*39853121)&0xffffffff
  a=((a~(a>>13))*1597334677)&0xffffffff
  return ((a~(a>>15))&65535)/32767.5-1
 end
 local function field(x,z,n)
  local i,j=floor(x/n),floor(z/n)
  local a,b=x/n-i,z/n-j
  a=a*a*(3-2*a);b=b*b*(3-2*b)
  return (hash(i,j)*(1-a)+hash(i+1,j)*a)*(1-b)+(hash(i,j+1)*(1-a)+hash(i+1,j+1)*a)*b
 end
 return function(p,r,i,j,water)
  local x,z=i-1088,(j-700)*2
  for k=1,r do x,z=z,-x end
  if z<720 or x< -530 or p[4]:getPixel(i,j)~=0 then return false end
  local n=p[2]:getPixel(i,j)
  if n==leaf or n==wood then return false end
  local radius=max(z,abs(x),math.sqrt(x*x+z*z)-183)
  if radius<804 then return false end
  local m=field(x,z,43)
  local fine=field(x,z,11)*6+field(x,z,5)*4+hash(x//2,z//2)*2
  local bay=sin(x*.024)*14+sin(x*.057)*6
  if water then
   -- Fold around the old river. The last few pixels are a damp bank.
   local inlet=field(x,z,83)*16+bay*.62+m*13
   local depth=radius-960+inlet+fine*.54
   if depth> -12 then
    local roots=footing(p,i,j)
    if roots>0 then depth=min(depth,2-roots*25+fine*.27) end
   end
   if depth>0 then return true end
   if depth> -10 then
    local bank=depth> -2 and C.stone_mortar or depth> -5 and C.pine_mid or C.grass_ao
    p[1]:drawPixel(i,j,bank)
   end
   return false
  end
  -- Sun patches break up the edge but the understorey retains the
  -- shadows that bind each isolated tree to the ground.
  local col=p[1]:getPixel(i,j)
  if col==C.pine_deep or col==C.pine_shade then return false end
  local notch=field(x,z,105)*31+m*23+fine
  return radius+notch+max(0,radius-940)*.48>914
 end
end
