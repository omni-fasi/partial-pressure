extends Node3D
## Contact sheet of the gas, water, living and submarine machines: a lit corner of a room, one tile per machine.
## SHOT_IDS="a,b" picks machines, SHOT_YAW turns them, SHOT_OUT names the file, SHOT_COLS sets the sheet width, SHOT_FILL picks the zoom, SHOT_RISE looks higher.
## SHOT_SEA=1 shows them at work instead: a furnished base on the seabed, from inside and outside.
const IDS := ["electrolyzer", "scrubber_lime", "scrubber_amine", "room_vent", "passive_vent", "gas_pump", "gas_valve", "gas_regulator", "gas_mixer", "gas_filter", "tank_gas", "tank_gas_large",
	"sea_vent", "snorkel_buoy", "vent_collector", "bottle_filler", "bilge_pump", "desalinator", "tank_water", "water_tap", "heater", "chiller", "bed", "locker", "locker_large", "algae_tank", "galley",
	"sub_keel", "helm", "thruster", "thruster_large", "ballast_tank", "dock_collar", "sub_lamp", "drill_arm"]
const TILE := Vector2i(480, 440)
const V := preload("res://build/structure_view.gd")
const DIR := "/tmp/claude-1000/s/906258323848/scratchpad/devb/"
var T

func run() -> void:
	if OS.get_environment("SHOT_SEA") != "": await _sea(); return
	var ids: Array = IDS
	if OS.get_environment("SHOT_IDS") != "": ids = OS.get_environment("SHOT_IDS").split(",")
	var yaw := OS.get_environment("SHOT_YAW").to_float() if OS.get_environment("SHOT_YAW") != "" else 32.0
	var cols := OS.get_environment("SHOT_COLS").to_int() if OS.get_environment("SHOT_COLS") != "" else 3
	var fill := OS.get_environment("SHOT_FILL").to_float() if OS.get_environment("SHOT_FILL") != "" else 1.0
	var out := OS.get_environment("SHOT_OUT") if OS.get_environment("SHOT_OUT") != "" else "/tmp/claude-1000/s/906258323848/scratchpad/devb/sheet.png"
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var vp := SubViewport.new(); vp.size = TILE; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.03, 0.05, 0.055)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.55, 0.62, 0.66); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.ssao_enabled = true
	e.glow_enabled = true; we.environment = e; vp.add_child(we)
	var key := OmniLight3D.new(); key.light_color = Color(1.0, 0.86, 0.68); key.light_energy = 3.0; key.shadow_enabled = true; vp.add_child(key)
	var rim := OmniLight3D.new(); rim.light_color = Color(0.55, 0.8, 1.0); rim.light_energy = 1.0; vp.add_child(rim)
	var room := MeshKit.new(); room.box(Vector3(14, 0.1, 14), Vector3(0, -0.05, 0), Mats.tint("paint_dark", Color(0.24, 0.26, 0.26)), 0.0)
	var floor_ := room.node(); vp.add_child(floor_)
	var wk := MeshKit.new(); wk.box(Vector3(14, 9, 0.1), Vector3(0, 0, -0.05), Mats.tint("paint_white", Color(0.42, 0.45, 0.43)), 0.0)
	var wall := wk.node(); vp.add_child(wall)
	var cam := Camera3D.new(); cam.fov = 32.0; vp.add_child(cam)
	var sheet := Image.create(TILE.x * cols, TILE.y * int(ceil(ids.size() / float(cols))), false, Image.FORMAT_RGB8)
	for i in ids.size():
		var t0 := Time.get_ticks_usec(); var v := Visuals.create(ids[i]); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		vp.add_child(v)
		var s: Vector3 = v.def.size; var on_wall: bool = v.def.mount == "wall"
		var c := Vector3(0, 0, s.z * 0.5) if on_wall else Vector3(0, s.y * 0.5, 0)
		c.y += OS.get_environment("SHOT_RISE").to_float()
		floor_.visible = not on_wall; wall.position.z = 0.0 if on_wall else -s.z * 0.5 - 0.25
		var dist := s.length() * 1.95 / fill + 0.12
		cam.position = c + Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-17.0)) * Vector3(0, 0, dist); cam.look_at(c)
		wall.visible = absf(yaw) < 80.0
		key.position = c + Vector3(-0.5, 1.0, 1.1) * maxf(s.length(), 0.9); key.omni_range = s.length() * 5.0 + 2.0; key.light_energy = 1.1 * pow(maxf(s.length(), 0.9), 1.2)
		rim.position = c + Vector3(1.4, 0.5, 0.6) * maxf(s.length(), 0.9); rim.omni_range = key.omni_range; rim.light_energy = 0.4 * pow(maxf(s.length(), 0.9), 1.2)
		for f in 3: v.refresh(0.05); await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, TILE), Vector2i(i % cols, i / cols) * TILE)
		var box := bounds(v); var spare := box.size - s
		print("%-16s %5d tris  %3d surfaces  %5.0f ms  box %.2v %s" % [ids[i], tris(v), surfaces(v), ms, box.size, "OVER" if maxf(spare.x, maxf(spare.y, spare.z)) > 0.06 else ""])
		T.check(tris(v) > 200, ids[i] + " has a model")
		v.queue_free()
	sheet.save_png(out); print("SHOT ", out)

static func meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D and n.mesh: out.append(n)
	for c in n.get_children(): meshes(c, out)
	return out
static func tris(v: Node) -> int:
	var t := 0
	for m in meshes(v): for s in m.mesh.get_surface_count(): t += m.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
	return t
static func surfaces(v: Node) -> int:
	var t := 0
	for m in meshes(v): t += m.mesh.get_surface_count()
	return t
static func bounds(v: Node3D) -> AABB:
	var b := AABB(); var first := true
	for m in meshes(v):
		var a: AABB = v.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		b = a if first else b.merge(a); first = false
	return b

func _sea() -> void:
	Game.world = self; WorldGen.setup(1337); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 2.4, 0)); var s := Sim.base
	var cam := Camera3D.new(); cam.near = 0.04; cam.far = 600; add_child(cam); cam.make_current()
	var env: Node = load("res://world/sea_env.gd").new(); var ground: Node = load("res://world/terrain.gd").new(); var man: Node = load("res://build/structure_manager.gd").new()
	Game.env = env; add_child(ground); add_child(env); add_child(man)
	var f := func(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
	for x in 3: for z in 2: for d in Structure.DIRS:
		var q := Vector3i(x, 0, z) + d
		if q.x < 0 or q.x > 2 or q.y != 0 or q.z < 0 or q.z > 1: s.set_panel(f.call(Vector3i(x, 0, z), d), "hull")
	s.set_panel(f.call(Vector3i(1, 0, 1), Vector3i(0, 0, 1)), "door"); s.rebuild_compartments()
	for c in s.compartments: c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(s.xform.origin.y), c.volume); c.temp = 293.0
	var put := func(id: String, c: Vector3i, d: Vector3i, inside: int, u := 0.0, v := 0.0, turns := 0) -> Device: return s.add_device(id, V.mount(f.call(c, d), -inside * (d.x + d.y + d.z), u, v, turns))     # sides follow the axis
	var down := Vector3i.DOWN; var north := Vector3i(0, 0, -1); var south := Vector3i(0, 0, 1); var west := Vector3i(-1, 0, 0); var east := Vector3i(1, 0, 0)
	var rack: Device = put.call("locker_large", Vector3i(0, 0, 0), north, 1, 0.0, -0.1) if Registry.device("locker_large").mount == "wall" else put.call("locker_large", Vector3i(0, 0, 0), down, 1, 0.0, 0.85)
	for e: Array in [["algae_tank", 1, 0.55], ["galley", 2, 0.2], ["electrolyzer", 1, -0.6]]: put.call(e[0], Vector3i(e[1], 0, 0), down, 1, e[2], 0.88)
	put.call("bed", Vector3i(0, 0, 1), down, 1, -0.55, 0.0); put.call("helm", Vector3i(2, 0, 1), down, 1, 0.3, 0.3)
	put.call("scrubber_lime", Vector3i(0, 0, 1), west, 1, 0.0, 0.2); put.call("room_vent", Vector3i(2, 0, 0), east, 1, 0.3, 0.6); put.call("heater", Vector3i(2, 0, 1), east, 1, 0.0, -0.6)
	for e: Array in [["dock_collar", Vector3i(1, 0, 1), south], ["sub_lamp", Vector3i(2, 0, 1), south], ["sea_vent", Vector3i(0, 0, 1), south], ["thruster_large", Vector3i(2, 0, 1), east], ["ballast_tank", Vector3i(0, 0, 1), west]]: put.call(e[0], e[1], e[2], -1)
	for e: Array in [["snorkel_buoy", 13.0, 9.0], ["vent_collector", 15.0, 3.0], ["sub_keel", 10.0, 12.0], ["tank_gas_large", -4.0, 9.0]]: s.add_device(e[0], Transform3D(Basis(Vector3.UP, 0.4), s.to_local(Vector3(e[1], WorldGen.height(e[1], e[2]), e[2]))))
	if rack: for id in ["steel_plate", "pipe", "glass"]: rack.inventory().add(id, 60)
	s.rebuild_nets()
	for n: Node in [man, env, ground]: if n.has_method("start"): n.start(true)
	for p in [Vector3(1.25, 2.2, 2.4), Vector3(4.0, 2.2, 2.6), Vector3(6.4, 2.2, 2.4)]:
		var l := OmniLight3D.new(); l.position = s.to_world(p); l.light_color = Color(1.0, 0.86, 0.66); l.light_energy = 1.5; l.omni_range = 6.0; l.shadow_enabled = true; add_child(l)
	for i in 30: await get_tree().physics_frame
	for d: Device in s.devices.values(): d.powered = 1.0; d.active = true; d.status = ""
	Sim.set_physics_process(false); Sim.set_process(false)                       # hold them running for the pictures
	T.check(s.devices.size() >= 15, "%d machines stand in the sea" % s.devices.size())
	var shots := {"sea_in_a": [Vector3(6.6, 1.65, 4.4), Vector3(2.2, 1.0, 0.4)], "sea_in_b": [Vector3(2.9, 1.65, 0.9), Vector3(6.4, 0.9, 3.8)], "sea_in_c": [Vector3(4.3, 1.65, 1.2), Vector3(0.3, 0.8, 3.6)],
		"sea_out_a": [Vector3(9.4, 2.2, 9.2), Vector3(5.2, 0.9, 4.2)], "sea_out_b": [Vector3(-2.6, 1.9, 8.4), Vector3(2.6, 0.9, 4.2)], "sea_snorkel": [s.to_local(Vector3(9.5, WorldGen.height(9.5, 14.5) + 1.2, 14.5)), s.to_local(Vector3(13.4, WorldGen.height(13, 9) + 2.6, 8.0))]}
	for id: String in shots: cam.position = s.to_world(shots[id][0]); cam.look_at(s.to_world(shots[id][1])); cam.fov = 78.0; await T.shot(DIR + id + ".png", 24)
