-- Local growth for eaves, containers and wall trellises. Tip pixels belong
-- to an attached blade. Keep branches open between sprigs.
return function(S)
  local C=S.C
  local leaves={
    g=C.jungle_shade,d=C.pine_deep,v=C.pine_mid,l=C.pine_sun,h=C.grass_tip,
    b=C.sakura_deep,p=C.sakura_mid,f=C.sakura_light,y=C.sakura_hi,
    T=C.terra_sun,t=C.terra_mid,u=C.terra_shd,m=C.canyon_deep,o=C.ochre_light,
    s=C.stone_light,k=C.slate_dark,a=C.grass_mid
  }
  local herbs={
    "..hl..v..",
    "v..vlvg.h",
    ".lvggvdlv",
    ".gdvhvgg.",
    "..ogddm..",
    ".TTtttum.",
    "..uttum..",
    "..muuu...",
    "...mmm..."
  }
  local vine={
    "......hv....",
    "..h...lvl..v",
    "v.lvvpfgvdlg",
    ".lgbfypgvvd.",
    "..vbpblvg...",
    ".hhvdglvv...",
    "vlgvdgg.....",
    "..gdg.lv....",
    "..gog..v....",
    "..gvlv......",
    ".lfpbgg.....",
    "vgbfpd......",
    ".lvgglv.....",
    ".vg.g.v.....",
    "..g.v.......",
    "..g.........",
    ".g.........."
  }
  return {
    pot=function(u,v,z) S.stamp(u-2,v+2,z+8,herbs,leaves,S.sun,10) end,
    vine=function(u,v,z) S.stamp(u-1,v+1,z,vine,leaves,S.sun,10) end,
  }
end
