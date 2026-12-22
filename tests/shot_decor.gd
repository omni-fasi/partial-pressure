extends Node3D
## Pictures of the furnishings: close-up sheets of all of them, and two views of a furnished, lamp-lit room.
##   GD_TIMEOUT=170 tools/gd shot tests/shot_decor.gd          (only=sheet_a,room in user://shots/decor/only.txt limits it)
const OUT := "user://shots/decor/"
const WALL_SHEETS := [["poster_gas", "poster_line", "poster_sleep", "sign_exit", "sign_hatch", "sign_o2", "sign_nosmoking"],
	["wall_clock", "radio", "desk_lamp", "kettle", "books", "ship_bell"],
	["dartboard", "photo", "notice_board", "flag", "trophy_shelf"],
	["tool_wall", "coat_hooks", "life_ring", "bunk_ladder"]]
const FLOOR_SHEETS := [["mess_table", "bench", "stool", "chair", "desk"], ["chart_table", "workbench", "rug"], ["shelf_unit", "filing_cabinet", "crate_stack", "gas_rack"],
	["curtain", "potted_kelp", "fish_tank", "helmet_stand"]]
var T
var cam: Camera3D

func run() -> void:
	cam = Camera3D.new(); add_child(cam)
	var only := ""
	if FileAccess.file_exists(OUT + "only.txt"): only = FileAccess.get_file_as_string(OUT + "only.txt").strip_edges()
	var t0 := Time.get_ticks_usec()
	for id: String in Registry.devices:
		if Registry.devices[id].cat != "decor": continue
		var v := Visuals.create(id)
		var tris := 0; var calls := 0
		for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
			calls += m.mesh.get_surface_count()
			for s in m.mesh.get_surface_count(): tris += (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		T.check(calls >= 1 and calls <= 3, "%s draws in %d calls" % [id, calls])
		print("%-22s tris %5d calls %d" % [id, tris, calls]); v.free()
	print("all models built in %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for i in WALL_SHEETS.size():
		var n := "wall_%d" % i
		if only == "" or n in only.split(","): await wall_sheet(n, WALL_SHEETS[i])
	for i in FLOOR_SHEETS.size():
		var n := "floor_%d" % i
		if only == "" or n in only.split(","): await floor_sheet(n, FLOOR_SHEETS[i])
	if only == "" or "room" in only.split(","): await room()

func _env(ambient: float, bg: Color) -> WorldEnvironment:
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = bg
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.70, 0.70, 0.68); e.ambient_light_energy = ambient
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 4.0; e.glow_enabled = true; e.glow_intensity = 0.35; e.glow_hdr_threshold = 1.0; e.ssao_enabled = true; e.ssao_radius = 0.4
	we.environment = e
	return we

func _studio(root: Node3D) -> void:
	root.add_child(_env(0.5, Color(0.10, 0.13, 0.145)))
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 30, 0); sun.light_energy = 1.25; sun.light_color = Color(1.0, 0.93, 0.82); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 20.0; root.add_child(sun)
	var back := DirectionalLight3D.new(); back.rotation_degrees = Vector3(-15, -60, 0); back.light_energy = 0.35; back.light_color = Color(0.6, 0.8, 0.95); root.add_child(back)

func _place(root: Node3D, id: String, pos: Vector3, yaw := 0.0) -> DeviceVisual:
	var v := Visuals.create("decor_" + id); v.position = pos; v.rotation_degrees.y = yaw; root.add_child(v)
	if v.get("light") != null: v.light.visible = true; v.light.light_energy = 0.9; v._set_lit(1.0)
	if id == "radio": v._set_lit(1.0)
	return v

func wall_sheet(name_: String, ids: Array) -> void:
	var root := Node3D.new(); add_child(root); _studio(root)
	var x := 0.0; var top := 0.0; var bottom := 0.0
	for id: String in ids:
		var s: Vector3 = Registry.device("decor_" + id).size
		x += s.x * 0.5; _place(root, id, Vector3(x, 0, 0)); x += s.x * 0.5 + 0.12
		top = maxf(top, s.y * 0.5); bottom = minf(bottom, -s.y * 0.5)
	var w := x - 0.12
	var k := MeshKit.new(); k.box(Vector3(w + 1.0, top - bottom + 0.8, 0.1), Vector3(w * 0.5, (top + bottom) * 0.5, -0.05), Mats.tint("paint_white", Color(0.42, 0.50, 0.50)), 0.0); root.add_child(k.node())
	cam.fov = 30.0
	var dist := maxf(w / 1.78, top - bottom) * 0.56 / tan(deg_to_rad(15.0))
	var c := Vector3(w * 0.5, (top + bottom) * 0.5, 0)
	cam.look_at_from_position(c + Vector3(-0.22, 0.10, 1.0).normalized() * dist, c)
	await T.shot(OUT + name_ + ".png", 20); root.queue_free(); await get_tree().process_frame

func floor_sheet(name_: String, ids: Array) -> void:
	var root := Node3D.new(); add_child(root); _studio(root)
	var x := 0.0; var top := 0.0
	for id: String in ids:
		var s: Vector3 = Registry.device("decor_" + id).size
		x += s.x * 0.5; _place(root, id, Vector3(x, 0, 0), -12.0); x += s.x * 0.5 + 0.28
		top = maxf(top, s.y)
	var w := x - 0.28
	var k := MeshKit.new(); k.box(Vector3(w + 8.0, 0.1, 8.0), Vector3(w * 0.5, -0.05, 0), Mats.tint("paint_white", Color(0.28, 0.33, 0.34)), 0.0); root.add_child(k.node())
	cam.fov = 30.0
	var dist := maxf(w / 1.78, top + 0.5) * 0.56 / tan(deg_to_rad(15.0))
	var c := Vector3(w * 0.5, top * 0.42, 0)
	cam.look_at_from_position(c + Vector3(-0.3, 0.42, 1.0).normalized() * dist, c)
	await T.shot(OUT + name_ + ".png", 20); root.queue_free(); await get_tree().process_frame

## A mess and ready room, 7 x 5 m, lit the way a base is: two ceiling lamps and the desk lamp.
func room() -> void:
	var root := Node3D.new(); add_child(root)
	root.add_child(_env(0.16, Color(0.01, 0.02, 0.025)))
	var k := MeshKit.new()
	k.box(Vector3(7.2, 0.1, 5.2), Vector3(0, -0.05, 0), Mats.tint("paint_white", Color(0.22, 0.28, 0.29)), 0.0)
	k.box(Vector3(7.2, 0.1, 5.2), Vector3(0, 2.55, 0), "paint_white", 0.0)
	var wall := Mats.tint("paint_white", Color(0.70, 0.71, 0.64))
	k.box(Vector3(7.2, 2.6, 0.1), Vector3(0, 1.25, -2.55), wall, 0.0); k.box(Vector3(7.2, 2.6, 0.1), Vector3(0, 1.25, 2.55), wall, 0.0)
	k.box(Vector3(0.1, 2.6, 5.2), Vector3(-3.55, 1.25, 0), wall, 0.0); k.box(Vector3(0.1, 2.6, 5.2), Vector3(3.55, 1.25, 0), wall, 0.0)
	for x in [-2.4, -1.2, 0.0, 1.2, 2.4]: k.box(Vector3(0.05, 2.5, 0.04), Vector3(x, 1.25, -2.49), "paint_grey", 0.008)
	k.box(Vector3(7.0, 0.09, 0.03), Vector3(0, 0.05, -2.485), "paint_dark", 0.005)
	root.add_child(k.node())
	for p: Array in [[Vector3(-1.7, 2.35, -0.6), 1.5], [Vector3(1.7, 2.35, -0.6), 1.5], [Vector3(0, 2.35, 1.5), 0.8]]:
		var o := OmniLight3D.new(); o.position = p[0]; o.light_energy = p[1]; o.omni_range = 6.0; o.light_color = Color(1.0, 0.84, 0.62); o.shadow_enabled = true; o.light_size = 0.15; root.add_child(o)
		var b := MeshKit.new(); b.box(Vector3(0.7, 0.08, 0.2), p[0] + Vector3(0, 0.16, 0), Mats.glow(Color(1.0, 0.85, 0.62), 2.0), 0.03); root.add_child(b.node(false))
	var back := -2.5
	# back wall, left to right
	_place(root, "coat_hooks", Vector3(-2.95, 1.12, back))
	_place(root, "shelf_unit", Vector3(-1.95, 0, back + 0.25))
	_place(root, "desk", Vector3(-0.6, 0, back + 0.38)); _place(root, "chair", Vector3(-0.75, 0, back + 1.0), 165.0)
	_place(root, "desk_lamp", Vector3(-0.15, 1.2, back)); _place(root, "radio", Vector3(-0.95, 1.35, back)); _place(root, "wall_clock", Vector3(-0.55, 1.95, back))
	_place(root, "photo", Vector3(-1.05, 1.82, back)); _place(root, "sign_o2", Vector3(-0.05, 1.95, back))
	_place(root, "notice_board", Vector3(0.82, 1.55, back)); _place(root, "poster_gas", Vector3(1.75, 1.5, back)); _place(root, "tool_wall", Vector3(2.75, 1.55, back))
	_place(root, "workbench", Vector3(2.75, 0, back + 0.38)); _place(root, "filing_cabinet", Vector3(0.45, 0, back + 0.33)); _place(root, "fish_tank", Vector3(1.45, 0, back + 0.25))
	# left wall
	_place(root, "flag", Vector3(-3.5, 1.9, -0.6), 90.0); _place(root, "gas_rack", Vector3(-3.27, 0, -0.9), 90.0); _place(root, "poster_line", Vector3(-3.5, 1.45, 0.5), 90.0)
	_place(root, "crate_stack", Vector3(-3.1, 0, 1.3), 90.0); _place(root, "life_ring", Vector3(-3.5, 1.75, 1.35), 90.0); _place(root, "helmet_stand", Vector3(-2.75, 0, -0.1), 60.0)
	# right wall
	_place(root, "dartboard", Vector3(3.5, 1.55, -0.9), -90.0); _place(root, "kettle", Vector3(3.5, 1.3, 0.0), -90.0); _place(root, "books", Vector3(3.5, 1.75, 0.05), -90.0)
	_place(root, "ship_bell", Vector3(3.5, 1.75, 0.8), -90.0); _place(root, "trophy_shelf", Vector3(3.5, 1.25, 1.05), -90.0); _place(root, "sign_exit", Vector3(3.5, 2.2, 0.0), -90.0)
	_place(root, "potted_kelp", Vector3(3.15, 0, -1.55)); _place(root, "curtain", Vector3(2.85, 0, 1.75), -55.0); _place(root, "bunk_ladder", Vector3(3.5, 1.0, 1.9), -90.0)
	# middle
	_place(root, "rug", Vector3(0.0, 0.0, -0.25)); _place(root, "mess_table", Vector3(0.0, 0.02, -0.25))
	_place(root, "bench", Vector3(0.0, 0.02, -0.92)); _place(root, "bench", Vector3(0.0, 0.02, 0.45)); _place(root, "stool", Vector3(1.12, 0, -0.2)); _place(root, "chart_table", Vector3(-1.85, 0, 0.55), 72.0)
	# the other wall, behind the second camera
	_place(root, "poster_sleep", Vector3(-0.8, 1.45, 2.5), 180.0); _place(root, "sign_hatch", Vector3(0.6, 1.9, 2.5), 180.0); _place(root, "sign_nosmoking", Vector3(1.6, 1.45, 2.5), 180.0)
	cam.fov = 74.0
	cam.look_at_from_position(Vector3(0.35, 1.75, 2.4), Vector3(-0.05, 0.95, -1.4)); await T.shot(OUT + "room.png", 30)
	cam.fov = 66.0
	cam.look_at_from_position(Vector3(-2.3, 1.7, 2.2), Vector3(1.5, 0.95, -1.2)); await T.shot(OUT + "room_b.png", 16)
	cam.look_at_from_position(Vector3(1.9, 1.65, 1.7), Vector3(-2.2, 0.95, -0.9)); await T.shot(OUT + "room_c.png", 16)
	root.queue_free(); await get_tree().process_frame
