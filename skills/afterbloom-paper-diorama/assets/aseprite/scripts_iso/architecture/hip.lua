-- Small hipped roofs. Paint the two visible pitches with their own normals,
-- including between courses, to keep the bevel from flashing at sundown.
return function(S,a,b,A,B,z,rise,material)
  local C,L=S.C,S.L
  local run=math.min(A-a,B-b)//2
  local function height(u,v)
    local du,dv=math.min(u-a,A-u),math.min(v-b,B-v)
    local t=math.min(du,dv)
    return z+(t*rise+run//2)//run,du<dv,t,du==dv
  end
  local clay={C.canyon_deep,C.terra_shd,C.brick_warm,C.terra_mid,C.terra_sun,C.koi_coral}
  local mat=material or clay
  for u=a,A do for v=b,B do
    local high,side,q,seam=height(u,v)
    local normal=side and L.NORM_ROOF_SE or L.NORM_ROOF_SW
    local i=side and v-b or u-a
    local next_z=height(u+1,v+1)
    local low=math.max(z,next_z)
    for t=high,low,-1 do
      local c=side and mat[3] or mat[4]
      if i%3==1 and q%3~=2 then c=side and mat[2] or mat[5]
      elseif (i//3+q//3)%3==2 and t~=high then c=side and mat[2] or mat[3] end
      if seam then c=mat[5] end
      if q==run then c=mat[6]; normal=S.up end
      S.dot(u,v,t,c,normal,nil,6)
    end
    if v==B or u==A then
      S.dot(u,v,z-1,mat[1],v==B and S.sun or S.side)
      S.dot(u,v,z-2,v==B and C.stone_light or C.stone_shade,v==B and S.sun or S.side)
    end
  end end
end
