-- A broad winding reach in the survey plane, with island wakes branching away.
local sin,cos=math.sin,math.cos
local R={}
function R.axes(x,z) return .927184*x-.374607*z,.374607*x+.927184*z end
function R.plane(u,v) return .927184*u+.374607*v,-.374607*u+.927184*v end
function R.axis(u) return 54*sin(.0091*u-.54)+32*sin(.016*u+.93)+27*sin(.0051*u-.4) end
return R
