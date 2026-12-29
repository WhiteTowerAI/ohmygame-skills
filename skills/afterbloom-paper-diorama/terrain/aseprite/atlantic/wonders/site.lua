-- The three review canvases are always pasted whole. Only the apron
-- outside them may slope down to the surrounding Atlantic terrain.
local site={}
site.W,site.H,site.A,site.B=2176,1344,1088,700
site.radius=53
site.extent=63
function site.inside(x,z)
 return x*x+z*z<=site.radius^2 and math.abs(x)+math.abs(z)<=site.extent
end
function site.distance(x,z)
 -- At the review corners: sqrt(664^2+956^2) < 1165.
 return math.max(math.sqrt(x*x+z*z)-183,math.abs(x),math.abs(z))
end
function site.id(x,z)
 return app.pixelColor.rgba(math.floor((x+z)/32+.5)+64,math.floor((z-x)/32+.5)+64,0,255)
end
return site
