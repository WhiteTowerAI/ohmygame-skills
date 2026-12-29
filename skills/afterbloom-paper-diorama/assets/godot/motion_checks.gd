extends SceneTree
const Motion = preload("res://motion.gd")
var failures := 0
func test(ok: bool) -> void:
	if not ok:
		failures += 1
		push_error("Motion check failed")
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var bank = load("res://bank.tscn").instantiate()
	root.add_child(bank)
	bank.frozen = true
	bank.motion_on = true
	bank._set_era(4)
	var headings := {}
	for dir in [Vector2(2,1),Vector2(-2,1),Vector2(2,-1),Vector2(-2,-1)]:
		headings[Motion.facing(dir)] = true
		test(Motion.walk(dir,1.0,false).position.x==0)
		test(Motion.drive(dir,0.2,true).position.x==Motion.drive(dir,0.2,false).position.x+32)
	test(headings.size()==4)
	var air_frames := {}
	for i in 8:
		var d := Vector2(cos(i*PI/4),sin(i*PI/4)/1.6)
		air_frames[Motion.air(d,false)] = true
		test(Motion.air(d,true).position==Motion.air(d,false).position+Vector2(0,24))
	test(air_frames.size()==8)
	var samples := [{},{},{},{}]
	for f in 281:
		bank.traffic.sample(bank,f/20.0)
		for i in 4:
			var a: Array = bank.traffic.parts[i]
			var r: Rect2 = a[0].region_rect
			test(a[1].region_rect==r and a[2].region_rect==r)
			test(Rect2(Vector2.ZERO,a[0].texture.get_size()).encloses(r))
			test(a[0].offset == -Motion.PIN[i])
			samples[i][r] = true
	test(samples[0].size()==8 and samples[1].size()==8)
	test(samples[2].size()==4 and samples[3].size()>=4)
	var parked: Vector2 = bank.traffic.parts[0][0].position
	bank._process(0.2)
	test(bank.traffic.parts[0][0].position==parked)
	bank.motion_on = false
	bank._set_era(1)
	test(bank.traffic.parts.is_empty())
	bank.free()
	await process_frame
	await process_frame
	test(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0)
	print("Motion: 281 samples, %d failures" % failures)
	quit(1 if failures else 0)
