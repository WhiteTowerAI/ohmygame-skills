-- Art pixels require an edge-connected neighbour. An exposed pixel in a
-- shoreline mask becomes an outcrop. A loose glint disappears into its bed.
return function(img,on_remove,diagonals)
 local w,h=img.width,img.height
 local src=img.bytes
 local stride=w*4
 local n=0
 for y=0,h-1 do
  local row=y*stride
  for x=0,w-1 do
   local a=row+4*x+4
   if src:byte(a)>0 and (x==0 or src:byte(a-4)==0) and (x==w-1 or src:byte(a+4)==0)
    and (y==0 or src:byte(a-stride)==0) and (y==h-1 or src:byte(a+stride)==0)
    and (not diagonals or
      ((x==0 or y==0 or src:byte(a-stride-4)==0)
       and (x==0 or y==h-1 or src:byte(a+stride-4)==0)
       and (x==w-1 or y==0 or src:byte(a-stride+4)==0)
       and (x==w-1 or y==h-1 or src:byte(a+stride+4)==0))) then
    if on_remove then on_remove(x,y) end
    img:drawPixel(x,y,0)
    n=n+1
   end
  end
 end
 return n
end
