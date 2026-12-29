-- Architectural additions for existing machinery. Compose detached layers
-- behind or in front of the main body. Process each driller pose in its own
-- 80px cell, and keep the silhouette, normals and lit pixels in lockstep.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local function part(name) return dofile(app.fs.joinPath(dir,name..".lua")) end
local planes,fittings=part("planes"),part("fittings")
-- This kit has one custom painter.
return function(L,C,d,e,n,id,era,east,ax,ay,w,h,custom)
  local painter=custom
  if not painter then return end
  local width=2*ax
  assert(d.width%width==0,id.." cell size")
  local function layer()
    local day,light,norm=Image(width,d.height),Image(width,d.height),Image(width,d.height)
    local S=planes(L,C,day,light,norm,ax,ay,w,h)
    S.era,S.east,S.id=era,east,id
    fittings(S)
    -- A narrow lean-to, return stair or storage court, built on free
    -- ground on one side of the parent structure.
    function S.lodge(a,b,A,B,height,style,rise)
      local x,y=(a+A)//2,(b+B)//2
      local left=east and C.plaster_sun or era==3 and C.brick_warm or C.stone_light
      local right=east and C.stone_mid or C.slate_mid
      S.box(a,b,A,B,0,height,left,right,C.stone_light)
      S.box(a,b,A,B,0,3,C.stone_mortar,C.slate_dark,C.stone_light)
      if A-a>=8 then S.bay(true,B,x,4,height-3,(A-a)//2-1,height<18 and "open" or "door") end
      if B-b>=8 then S.bay(false,A,y,5,height-3,(B-b)//2-1) end
      for i=a,A do S.dot(i,B,height-1,S.edge,S.sun,nil,7) end
      if era<5 then
        S.roof({a=a,b=b,A=A,B=B,h=height},style or "hip",rise or 6,S.pitch)
      else
        S.box(a-1,b-1,A+1,B+1,height-1,height+1,C.steel_dark,C.coal_mid,C.stone_sun)
        S.deck(a+1,b+1,A-1,B-1,height+1,C.steel_dark)
        if A-a>6 and B-b>6 then S.bed(a+1,b+1,A-1,B-1,height+2) end
      end
    end
    function S.commit(behind)
      S.finish()
      for p in day:pixels() do
        if L.isOpaque(p()) then
          for offset=0,d.width-1,width do
            local x,y=offset+p.x,p.y
            if not behind or not L.isOpaque(d:getPixel(x,y)) then
              d:drawPixel(x,y,p())
              e:drawPixel(x,y,light:getPixel(p.x,y))
              n:drawPixel(x,y,norm:getPixel(p.x,y))
            end
          end
        end
      end
    end
    return S
  end
  local back,front=layer(),layer()
  painter(back,front)
  back.commit(true)
  front.commit(false)
end
