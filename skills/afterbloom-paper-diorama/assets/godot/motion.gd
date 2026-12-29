extends RefCounted
## Screen-facing regions for the included atlases. Position stays continuous until
## display snapping. Ground, height and road heading are independent of the sprite.
const Grid = preload("res://scripts/iso/iso_grid_math.gd")
const SPR := "sprites/"
const ACTORS := ["iso_villager_a","iso_farmer","vehicles_field_era14","hovercar"]
const SIZE := [Vector2(16,24), Vector2(16,24), Vector2(32,28), Vector2(32,24)]
const PIN := [Vector2(8,22), Vector2(8,22), Vector2(16,24), Vector2(16,18)]
var parts := []

static func facing(delta: Vector2) -> int:
	return (0 if delta.x >= 0 else 1) + (0 if delta.y >= 0 else 2)

static func walk(delta: Vector2, elapsed: float, moving: bool, rate := 5.6) -> Rect2:
	var column := int(elapsed*rate)%4 if moving else 0
	return Rect2(Vector2(column*16,facing(delta)*24),SIZE[0])

static func drive(delta: Vector2, elapsed: float, moving: bool, row := 4) -> Rect2:
	var wheel := int(elapsed*6.5)%2 if moving else 0
	return Rect2(Vector2((facing(delta)*2+wheel)*32,row*28),SIZE[2])

static func air(delta: Vector2, door_open: bool) -> Rect2:
	var heading := posmod(roundi(atan2(delta.y*1.6,delta.x)*4.0/PI),8)
	return Rect2(Vector2(heading*32,24 if door_open else 0),SIZE[3])

static func snap(point: Vector2, zoom := 2.0, eye := Vector2.ZERO) -> Vector2:
	return eye+((point-eye)*zoom).round()/zoom

func mount(bank) -> void:
	parts.clear()
	for i in ACTORS.size():
		var key: String = SPR+ACTORS[i]
		var mat: ShaderMaterial = bank._grade(key if i>=2 else "", "architectural", i>=2)
		mat.set_shader_parameter("architectural_finish",false)
		var nodes := []
		for parent in [bank.world,bank.shadow,bank.mirror]:
			var sprite: Sprite2D = bank._sheet(parent,key,Vector2.ZERO,0,null if parent==bank.shadow else mat)
			sprite.offset = -PIN[i]
			sprite.region_enabled = true
			nodes.append(sprite)
		parts.append(nodes)

func _show(i: int, foot: Vector2, z: int, lift: float, rect: Rect2, light: int) -> void:
	var sprites: Array = parts[i]
	for item in sprites:
		item.region_rect = rect
		item.z_index = z
	sprites[0].position = snap(foot-Vector2(0,lift))
	var axis: Vector2 = [Vector2(-0.76,-0.36),Vector2(-1.06,-0.42),Vector2(0.32,-0.18)][light]
	sprites[1].transform = Transform2D(Vector2.RIGHT,axis,(foot-axis*lift).round())
	sprites[2].transform = Transform2D(Vector2.RIGHT,Vector2(0,-0.82),(foot+Vector2(0,4+lift*0.82)).round())

# A journey with a short wait at either end. Sample a 10 Hz logical path
# and interpolate its centre between ticks. Keep the last heading at rest.
static func shuttle(t: float, seconds: float, rest: float) -> Vector4:
	var leg := seconds+rest
	var now := fposmod(t,2*leg)
	var u := fposmod(now,leg)
	var a := floorf(u*10.0)/10.0
	var f := lerpf(clampf(a/seconds,0,1),clampf((a+0.1)/seconds,0,1),(u-a)*10.0)
	return Vector4(f if now<leg else 1.0-f,1 if now<leg else -1,u,1 if u<seconds else 0)

func sample(bank, time: float) -> void:
	var a := shuttle(time,6.0,1.0)
	var tile := Vector2(5.6,lerpf(4.3,9.25,a.x))
	var arch := smoothstep(4.3,5.45,tile.y)*(1.0-smoothstep(5.55,6.85,tile.y))
	var z := maxi(Grid.cell_sort_y(tile)+2,94) if tile.y<7 else Grid.cell_sort_y(tile)+2
	_show(0,Grid.grid_to_world(tile)-Vector2(0,roundf(arch*8.0)),z,0,
		walk(Vector2(-2,1)*a.y,a.z,a.w>0),bank.light)
	var b := shuttle(time+1.0,3.8,1.2)
	tile = Vector2(lerpf(2.0,4.85,b.x),9.25)
	_show(1,Grid.grid_to_world(tile),Grid.cell_sort_y(tile)+2,0,
		walk(Vector2(2,1)*b.y,b.z,b.w>0),bank.light)
	var c := shuttle(time+2.2,4.0,1.0)
	tile = Vector2(lerpf(4.0,9.85,c.x),3.15+smoothstep(0.2,0.85,c.x))
	_show(2,Grid.grid_to_world(tile),Grid.cell_sort_y(tile)+2,0,
		drive(Vector2(2,1)*c.y,c.z,c.w>0),bank.light)
	var d := shuttle(time,5.0,2.0)
	var f := smoothstep(0.0,1.0,d.x)
	var height := 4.0+54.0*smoothstep(0,0.23,d.x)*(1.0-smoothstep(0.77,1,d.x))
	var point := Vector2(-140,0).lerp(Vector2(64,60),f)-Vector2(0,sin(f*PI)*22)
	var direction := Vector2(204,60-22*PI*cos(f*PI))*d.y
	_show(3,point,320,height,air(direction,d.w==0 and d.z>5.25 and d.z<6.75),bank.light)
	bank.refresh()
