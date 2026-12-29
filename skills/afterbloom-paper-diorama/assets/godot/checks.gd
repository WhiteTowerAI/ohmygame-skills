extends SceneTree
const Grid = preload("res://scripts/iso/iso_grid_math.gd")
const Bank = preload("res://bank.tscn")
var total := 0
var failures := 0

func check(ok: bool, why: String) -> void:
	total += 1
	if not ok:
		failures += 1
		push_error(why)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	# The study shows one painted view. Test rotation on a nonsquare grid separately.
	for turn in 4:
		for x in 7:
			for z in 5:
				var cell := Vector2i(x,z)
				var screen := Grid.grid_to_world(Vector2(cell),7,5,turn)
				check(Grid.world_to_grid(screen,7,5,turn)==cell,"Bad inverse projection")
		var a := Vector2i(2,1)
		var fp := Vector2i(2,2)
		var c := Grid.footprint_center_world(a,fp,7,5,turn)
		check(Grid.footprint_bottom_world(a,fp,7,5,turn)==c+Vector2(0,16),"Pivot drift")
		check(Grid.footprint_sort_y(a,fp,7,5,turn)==Grid.cell_sort_y(Vector2(a)+Vector2(0.5,0.5),7,5,turn),"Sort drift")
	var bank := Bank.instantiate()
	root.add_child(bank)
	bank.frozen = true
	await process_frame
	var mask: Image = bank._tex("tiles/diorama_river_mask").get_image()
	var clip: Image = bank._tex("tiles/diorama_island_clip").get_image()
	var lots := {}
	for site in bank.SITES:
		for offset in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
			var cell: Vector2i = site+offset
			check(not lots.has(cell),"Overlapping lots")
			lots[cell] = true
	for cell in bank.WOOD:
		check(not lots.has(cell),"Tree on a lot")
		lots[cell] = true
	for cell in lots:
		var p := Vector2i(Grid.grid_to_world(Vector2(cell))-bank.ORIGIN)
		check(clip.get_pixelv(p).a>0.5 and mask.get_pixelv(p).a<0.5,"Wet or floating root or lot %s" % cell)
	check(mask.get_pixelv(Vector2i(Grid.grid_to_world(Vector2(5.5,5.5))-bank.ORIGIN)).a>0.5,"Dry bridge")
	var count: int = bank.world.get_child_count()
	check(count>7 and not bank.leaves.is_empty(),"No woodland")
	for era in [1,2,3,4,5,1]:
		bank._set_era(era)
		check(bank.world.get_child_count()==count and bank.casters.size()==count,"Missing subjects")
		check(bank.shadow.get_child_count()==count and bank.mirror.get_child_count()==count,"Missing passes")
		for hour in 3:
			bank.lighting(hour)
			for m in bank.layers:
				check(m.shader!=null and m.get_shader_parameter("night_amount")==float(hour==2),"Light drift")
		for tick in [0,3,11,0]:
			bank.pose(tick)
			for leaf in bank.leaves:
				var r: Rect2 = leaf.copies[0].region_rect
				check(r==leaf.copies[1].region_rect and r==leaf.copies[2].region_rect,"Mismatched pass")
				var row := int(r.position.y/64)
				check((tick==0 and row==0) or (tick==3 and row in [1,2]) or (tick==11 and row in [3,4]),"Bad leaf row")
		await process_frame
	bank.free()
	await process_frame
	await process_frame
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0,"Orphan nodes")
	print("Bank checks: %d passed, %d failed" % [total-failures,failures])
	quit(1 if failures else 0)
