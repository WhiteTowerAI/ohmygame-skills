-- The Alpine ridge, the north-facing fjord and the open Shield shore.
-- Keep the living trees separate from their distant landmark paintings.
local here=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local L=dofile(here.."/iso_lib.lua")
local root,C=L.init()
local dir=here.."/woodland/"
local paint=dofile(dir.."paint.lua")(L,C,root)
local mountain=dofile(dir.."mountain.lua")
local upland=dofile(dir.."upland.lua")
local needles=dofile(dir.."needles.lua")
local lake=dofile(dir.."shore.lua")
local pine={C.night_deep,C.jungle_deep,C.pine_deep,C.pine_shade,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun}
local moss={C.night_indigo,C.jungle_deep,C.jungle_shade,C.jungle_moss,C.jungle_mid,C.jungle_sun,C.jungle_hi,C.grass_tip}
local fjord={C.jungle_deep,C.pine_deep,C.pine_shade,C.jungle_moss,C.pine_mid,C.pine_sun,C.grass_mid,C.grass_sun}
local function tree(name,slots,ramp,stem,branches,crown)
  paint(name,64,slots,ramp,function(t)
    t.frame(stem,branches)
    if name=="shield_tall" or name=="crown" then
      t.patch(0,27,52,{"...3431","...4321","..442211",".44322211","3423222111","21.22111"})
    elseif name=="slope" or name=="fjord_short" then
      t.patch(0,27,52,{"....431","...3421","...34221",".33432111","3433221111","2.2211"})
    else
      t.patch(0,28,53,{"...431","..3421","..42211",".4322111","32.21111"})
    end
    crown(t)
    needles(t)
  end)
end

tree("spire",4,pine,{{32,56,4},{32,43,3},{31,36,3},{32,27,2},{32,10}},{
  {{31,46,2},{24,47},{19,45}},{{32,42,2},{39,45},{46,43}},
  {{31,36},{24,34},{21,33}},{{32,29},{39,30},{43,29}},
  {{32,24},{27,23}},{{32,16},{37,16}}
},mountain)

tree("crown",4,pine,{{32,56,4},{32,44,3},{31,34,3},{33,26,2},{31,13}},{
  {{32,47},{25,44},{20,45}},{{32,42,2},{40,43},{47,40}},
  {{32,32},{28,35},{23,33}},{{32,30},{37,32},{40,30}},
  {{32,22},{26,21}},{{31,18},{35,17}}
},upland.crown)

tree("lee",3,moss,{{32,56,4},{31,47,3},{31,41,2},{30,30,2},{28,19}},{
  {{31,46},{25,46},{20,44}},{{31,41},{36,43},{41,41}},
  {{30,34},{25,32}},{{30,30},{37,30}},{{29,23},{24,22}}
},upland.lee)

tree("slope",3,pine,{{32,56,4},{32,46,3},{34,39,2},{34,32,2},{36,18}},{
  {{32,48},{28,46},{24,45}},{{33,41},{39,42},{43,40}},
  {{34,34},{29,34},{26,32}},{{34,31},{39,29}},{{35,23},{31,23}}
},upland.slope)

tree("fjord_tall",4,fjord,{{32,56,4},{32,46,3},{33,36,3},{34,22,2},{36,12}},{
  {{32,45,2},{25,48},{19,46}},{{32,46},{38,48},{45,46}},{{33,37},{25,40},{18,38}},
  {{33,34},{39,35},{44,34}},{{34,25},{28,26}},{{34,23},{42,25}},{{35,17},{31,18}}
},mountain)

tree("fjord_short",3,fjord,{{32,56,4},{32,46,3},{30,33,2},{29,19}},{
  {{32,43,2},{25,45},{20,43}},{{31,42},{39,45},{46,44}},
  {{30,35},{24,37},{19,35}},{{30,34},{39,35}},{{29,25},{24,25}}
},mountain)

tree("shield_tall",4,pine,{{32,56,5},{32,50,4},{31,43,3},{32,33,3},{30,25,2},{29,12,1}},{
  {{31,53},{26,56},{23,56}},{{33,51},{37,55},{40,56}},
  {{31,40,2},{27,45},{21,43},{18,41}},{{31,37,2},{40,40},{47,38}},
  {{32,34,2},{24,35},{19,33}},{{31,28},{41,30},{45,28}},
  {{30,26},{22,27},{16,25}},{{29,19},{36,22}},{{29,15},{23,17}}
},lake.shield_tall)

tree("shield_short",3,moss,{{32,56,4},{32,44,3},{30,34,2},{28,24,2},{27,17}},{
  {{32,44,2},{29,45},{27,44}},{{31,39,2},{39,41},{44,39}},
  {{30,37},{23,38},{17,35}},{{30,32},{35,33}},{{28,26},{20,27}},{{28,23},{33,23}}
},lake.shield_short)
