-- Station u travels downstream. v is transverse to the gorge.
local sin,cos,abs=math.sin,math.cos,math.abs
local function ramp(t)
 t=math.max(0,math.min(1,t))
 return t*t*(3-2*t)
end
local R={}
function R.axes(x,z) return .92388*x+.382683*z,-.382683*x+.92388*z end
function R.plane(u,v) return .92388*u-.382683*v,.382683*u+.92388*v end
function R.fall(u)
 return 10*ramp((-u-159)/90)+8*ramp((-u-43)/37)+11*ramp((49-u)/61)+6*ramp((134-u)/42)
end
function R.channel(u)
 local v=53*sin(.012*u+.37)-21*sin(.025*u+.26)-14+34*sin(.0041*u)
 local w=45+8*sin(.021*u-.6)+5*cos(.039*u+.28)+38*ramp((u-22)/142)+20*ramp((u-370)/144)
 return v,w
end
function R.rapid(u)
 return math.max(0,1-abs(u+194)/30,1-abs(u+61)/23,1-abs(u-18)/29,1-abs(u-115)/23)
end
return R
