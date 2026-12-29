-- A color-only pass on the continuous canvas, before cutting plates. Keep
-- the water mask, the margin under the banks and all normal maps intact.
return function(L, C, ground, bed, mask, plains, toLogical)
  local sin, cos, floor = math.sin, math.cos, math.floor
  local function hash(x, y) return L.hash(x, y, 131) end
  local function wet(x, y) return L.isOpaque(L.getPx(mask, x, y)) end
  local function depth(x, y)
    for r = 1, 22 do
      if not wet(x, y+r) or not wet(x, y-r) or not wet(x+r, y) or not wet(x-r, y) then return r end
    end
    return 23
  end

  local grass = { [C.grass_shade]=true, [C.grass_mid]=true, [C.grass_sun]=true,
                  [C.grass_tip]=true, [C.crop_deep]=true }
  local blades = {
    {".a..b.", "..ba..", "..ccc."}, {"...a.", ".ab..", "..cc."},
    {"a...b.", ".b.a..", "..ccc."}, {"...b", "..b.", "cc.."},
  }
  local shade = {a=C.grass_sun, b=C.grass_mid, c=C.grass_shade}
  local light = {a=C.grass_tip, b=C.grass_tip, c=C.grass_mid}
  local rocks = {
    {"..hhll..", ".hlllms.", "lmmssoo.", ".sssoot."},
    {".hll.", "lmms.", "ssoo."}, {"hlm", "mso"},
  }
  local stone = {o=C.stone_mortar, s=C.stone_shade, m=C.stone_mid,
                 l=C.stone_light, h=C.stone_sun, t=C.delta_shade}
  local gravel = {".llm.", "mmss.", "..dd."}
  local gravelColors = {l=C.stone_light, m=C.stone_mid, s=C.stone_shade, d=C.water_deep}
  local ripple = {"..mmhh.", "hhbbb..", ".dd...."}
  local rippleColors = {m=C.water_sun, h=C.water_bright, b=C.water_mid, d=C.water_deep}

  local function stamp(image, x0, y0, rows, colors)
    for j, row in ipairs(rows) do
      for i = 1, #row do
        local c = colors[row:sub(i, i)]
        local x, y = x0+i-1, y0+j-1
        if c and L.isOpaque(L.getPx(plains, x, y)) then
          local old = image:getPixel(x, y)
          if (image == ground and grass[old]) or (image == bed and wet(x, y) and L.isOpaque(old)) then
            image:drawPixel(x, y, c)
          end
        end
      end
    end
  end

  -- Sample color pools in the unrotated meadow's coordinate system. Short
  -- blade and stone clusters stay upright as the camera turns.
  local function coordinates(x, y)
    local diff, sum = (x+0.5)/16 - ground.width/32, (y+0.5)/8 - 8
    local u, v = toLogical((sum+diff)/2, (sum-diff)/2)
    return floor((u-v)*16 + 768), floor((u+v)*8 - 496)
  end
  local function pool(u, v)
    return sin(u*.055+v*.079+sin(v*.163)*.7) + .72*cos(v*.141-u*.043)
           + .47*cos(u*.16+v*.066) + .24*sin(u*.33+v*.565)
  end
  local function lawn(old, u, v, h)
    local p = pool(u, v) + (h%8-4)*.052
    if p < -1.16 and old == C.grass_sun then return C.grass_mid end
    if p < -1.69 and old == C.grass_mid then return C.grass_shade end
    if p > 1.35 and old == C.grass_sun then return C.grass_tip end
    if p > 1.42 and old == C.grass_mid then return C.grass_sun end
    return old
  end
  local function channel(u, v, h, d)
    local t = sin(u*.067+v*.09) + .6*sin(u*.086+v*.33) + .39*sin(u*.145-v*.227)
    local n = d + t*2 + sin(v*.42+u*.13)*1.7 + (h%5-2)*.24
    if d < 4 and t > 1.3 then return C.water_foam end
    if d < 5 and h%6 == 0 then return C.stone_shade end
    if d > 4 and d < 10 and t < -.8 and h%5 < 2 then return C.copper_patina end
    if n < 1.6 then return C.delta_sand end
    if n < 3.4 then return C.stone_mid end
    if n < 5.2 then return C.water_bright end
    if n < 9.8 then return C.water_sun end
    if n > 14.8 then return C.water_deep end
    return C.water_mid
  end
  local function accents(x, y, u, v, h, d)
    if d == 2 and h%29 == 0 then
      local k = 1 + hash(v, u)%3
      stamp(bed, x-2, y-1, rocks[k], stone)
      if k == 1 then stamp(bed, x+5, y, rocks[3], stone) end
    elseif d > 6 then
      local m = sin(u*.051+v*.155) + cos(v*.054-u*.033) + sin(v*.33+u*.093)*.52
      if m > 1.08 then
        local bright = cos(v*1.7+u*.13) + sin(.83*u+.87*v)
        if bright > .52 then bed:drawPixel(x, y, d > 11 and C.water_mid or C.water_bright) end
        if bright < -.92 then bed:drawPixel(x, y, C.water_deep) end
      elseif d < 14 and m < -.94 and h%52 == 0 then
        stamp(bed, x, y, gravel, gravelColors)
      end
      if d > 10 and h%163 == 0 then stamp(bed, x, y, ripple, rippleColors) end
    end
  end
  local function tufts(x, y, u, v, h)
    if h%14 == 0 and (wet(x,y+4) or wet(x,y-4) or wet(x+4,y) or wet(x-4,y)) then
      stamp(ground, x, y, rocks[2+hash(v,u)%2], stone)
    elseif h%49 == 0 then
      local p = pool(u,v)
      if p >= -.92 and p <= 1.6 then return end
      for j = 0, 3 do
        for i = 0, 6 do
          if not grass[L.getPx(ground, x+i, y+j)] then return end
        end
      end
      stamp(ground, x, y, blades[1+hash(v,u)%4], p < 0 and shade or light)
    end
  end

  -- Color fields first, then clusters. A later pixel must not erase a stamp.
  for pass = 1, 2 do
    for pixel in plains:pixels() do
      if L.isOpaque(pixel()) then
        local x, y = pixel.x, pixel.y
        local u, v = coordinates(x, y)
        local h = hash(u, v)
        local old = ground:getPixel(x,y)
        if grass[old] then
          if pass == 1 then ground:drawPixel(x, y, lawn(old, u, v, h))
          else tufts(x, y, u, v, h) end
        elseif wet(x, y) and L.isOpaque(bed:getPixel(x, y)) then
          local d = depth(x, y)
          if pass == 1 then bed:drawPixel(x, y, channel(u, v, h, d))
          else accents(x, y, u, v, h, d) end
        end
      end
    end
  end
end
