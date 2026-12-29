-- Channel coordinates are in the original map plane before camera rotation.
local sin,cos,sqrt=math.sin,math.cos,math.sqrt
return function(x)
 local z=-18+139*sin((x-8)*.0089)+19*sin(.019*x+.48)+17*sin(x*.0044+.22)
 local slope=1.2371*cos((x-8)*.0089)+.361*cos(.019*x+.48)+.0748*cos(x*.0044+.22)
 z=z+math.max(0,-x-259)*.41+math.max(0,x-297)*.28+22*cos(x*.023+1)
 slope=slope-.506*sin(.023*x+1)
 local half=59+8*sin(.018*x)+7*cos(.032*x-.55)+18*sqrt(slope*slope+.16)+6*sin(x*.046)
 -- Broader inside shoulders at the two tightest bends.
 half=half+9*math.exp(-((x+160)/43)^2)-6*math.exp(-((x-110)/24)^2)
 return z,half,slope
end
