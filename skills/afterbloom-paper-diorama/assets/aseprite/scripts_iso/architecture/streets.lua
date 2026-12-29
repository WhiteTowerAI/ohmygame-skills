-- Only the two regional cottage profiles are used in the portable study.
local dir=app.fs.filePath(debug.getinfo(1,"S").source:sub(2))
local render=dofile(app.fs.joinPath(dir,"retrofit.lua"))
local cottage=dofile(app.fs.joinPath(dir,"high_street.lua")).cottage
return function(L,C,d,e,n,q,stem)
  render(L,C,d,e,n,"cottage",1,q.coast=="algarve",40,58,32,32,
    function(back,front) cottage(back,front,q.coast,stem) end)
end
