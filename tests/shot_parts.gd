extends Node3D
## The fourteen parts on a bench, and every frame as it is built.
##   tools/gd shot tests/shot_parts.gd              parts sheet, then two frame sheets (half fitted, welding, finished)
##   SHOTS=parts|frames  SHOT_IDS="a,b"  SHOT_YAW=deg  SHOT_OUT=name  SALVAGE=1 (frames take the parts from wrecks where there is one)
var T
const DIR := "user://shots/parts/"
const PARTS := ["part_motor", "part_gearbox", "part_propeller", "part_pump", "part_board", "part_cells", "part_rotor", "part_gauges",
	"part_gearbox_trawler", "part_cells_lander", "part_pump_dive", "part_propeller_brass", "part_motor_winch", "part_rotor_aircraft"]
var _vp: SubViewport
var _cam: Camera3D
var _key: OmniLight3D
var _rim: OmniLight3D
var _floor: Node3D
var _wall: Node3D
var _yaw := 34.0

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var what := OS.get_environment("SHOTS"); var ids := OS.get_environment("SHOT_IDS")
	if OS.get_environment("SHOT_YAW") != "": _yaw = OS.get_environment("SHOT_YAW").to_float()
	var out := OS.get_environment("SHOT_OUT")
	if what == "" or what == "parts": await _parts(ids.split(",", false) if ids != "" else PackedStringArray(PARTS), out if out != "" else "parts")
	if what == "" or what == "frames":
		var all: Array = Assembly.SPECS.keys() if ids == "" else Array(ids.split(","))
		var n := 0
		while n * 4 < all.size(): await _frames(all.slice(n * 4, n * 4 + 4), (out if out != "" else "frames") + "_%d" % n); n += 1

func _studio(tile: Vector2i) -> void:
	if _vp: _vp.queue_free()
	_vp = SubViewport.new(); _vp.size = tile; _vp.own_world_3d = true; _vp.msaa_3d = Viewport.MSAA_4X; _vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(_vp)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.03, 0.05, 0.055)
	var sky_mat := ProceduralSkyMaterial.new(); sky_mat.sky_top_color = Color(0.6, 0.7, 0.8); sky_mat.sky_horizon_color = Color(0.3, 0.36, 0.4); sky_mat.ground_bottom_color = Color(0.06, 0.07, 0.08); sky_mat.ground_horizon_color = Color(0.2, 0.22, 0.24)
	e.sky = Sky.new(); e.sky.sky_material = sky_mat; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.55, 0.62, 0.66); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.ssao_enabled = true; e.glow_enabled = true
	we.environment = e; _vp.add_child(we)
	_key = OmniLight3D.new(); _key.light_color = Color(1.0, 0.86, 0.68); _key.shadow_enabled = true; _vp.add_child(_key)
	_rim = OmniLight3D.new(); _rim.light_color = Color(0.55, 0.8, 1.0); _vp.add_child(_rim)
	var k := MeshKit.new(); k.box(Vector3(16, 0.1, 16), Vector3(0, -0.05, 0), Mats.tint("paint_dark", Color(0.24, 0.26, 0.26)), 0.0); _floor = k.node(); _vp.add_child(_floor)
	k = MeshKit.new(); k.box(Vector3(16, 12, 0.1), Vector3(0, 0, -0.05), Mats.tint("paint_white", Color(0.42, 0.45, 0.43)), 0.0); _wall = k.node(); _vp.add_child(_wall)
	_cam = Camera3D.new(); _cam.fov = 30.0; _cam.near = 0.02; _vp.add_child(_cam)

func _look(c: Vector3, radius: float, dist: float, pitch: float) -> void:
	_cam.position = c + Basis(Vector3.UP, deg_to_rad(_yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-pitch)) * Vector3(0, 0, dist); _cam.look_at(c)
	var s := maxf(radius, 0.35)
	_key.position = c + Vector3(-0.6, 1.3, 1.5) * s; _key.omni_range = s * 9.0; _key.light_energy = 1.7 * pow(s, 1.2)
	_rim.position = c + Vector3(1.9, 0.6, 0.5) * s; _rim.omni_range = s * 8.0; _rim.light_energy = 0.7 * pow(s, 1.2)

func _grab() -> Image:
	for f in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image(); img.convert(Image.FORMAT_RGB8); return img

func _parts(ids: PackedStringArray, out: String) -> void:
	var tile := Vector2i(440, 400); var cols := mini(4, ids.size()); _studio(tile)
	var sheet := Image.create(tile.x * cols, tile.y * ceili(ids.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in ids.size():
		var m := MeshInstance3D.new(); m.mesh = PartArt.mesh(ids[i]); _vp.add_child(m)
		var box := m.get_aabb(); m.position.y = -box.position.y
		var heavy: bool = Registry.item(ids[i]).heavy
		_floor.visible = true; _wall.position.z = -1.4
		var c := Vector3(0, box.size.y * 0.5, 0); var r := box.size.length() * 0.5
		_look(c, r, r * 4.0, 22.0)
		var img := await _grab(); sheet.blit_rect(img, Rect2i(Vector2i.ZERO, tile), Vector2i(i % cols, i / cols) * tile)
		var tris := 0; for s in m.mesh.get_surface_count(): tris += (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var far := box.size[box.size.max_axis_index()]
		print("%-22s %5d tris %2d surf  %.2v  centre %.2f %s" % [ids[i], tris, m.mesh.get_surface_count(), box.size, box.get_center().length(), "heavy" if heavy else ""])
		T.check(far <= (0.9001 if heavy else 0.5001) and far > 0.3 and box.get_center().length() < 0.1, ids[i] + " fits its box, centred")
		m.queue_free()
		var hand := MeshKit.new(); PartArt.build(hand, ids[i], ToolShapes.view); var hm := hand.mesh()     # nothing in the fist may poke through walls
		for n in hm.get_surface_count(): T.check(hm.surface_get_material(n).resource_name.begins_with("view_"), "%s in the hand: %s" % [ids[i], hm.surface_get_material(n).resource_name])
	sheet.save_png(DIR + out + ".png"); print("SHOT ", DIR + out + ".png")

func _item(type: String) -> String:
	if OS.get_environment("SALVAGE") != "": for id: String in PARTS.slice(8): if Assembly.part_type(id) == type: return id
	return Assembly.standard(type)

## One row per machine: half fitted (every other one with the next seat lit green), welding, finished.
func _frames(ids: Array, out: String) -> void:
	var tile := Vector2i(520, 440); _studio(tile)
	var sheet := Image.create(tile.x * 3, tile.y * ids.size(), false, Image.FORMAT_RGB8)
	Sim.reset(Vector3(0, -40, 0))
	for row in ids.size():
		var id: String = ids[row]; var def := Registry.device(id); var s: Vector3 = def.size; var on_wall: bool = def.mount == "wall"
		var c := Assembly.middle(def); var r := s.length() * 0.5
		_floor.visible = not on_wall; _wall.position.z = 0.0 if on_wall else -s.z * 0.5 - 0.4
		for col in 3:
			var d: Device = Sim.base.add_device(id, Transform3D(Basis.IDENTITY, Vector3(row * 10.0, 0, col * 10.0)))
			var n: Node3D
			if col == 2: n = Visuals.create(id); _vp.add_child(n); for f in 3: (n as DeviceVisual).refresh(0.05)
			else:
				Assembly.begin(d)
				var v := AssemblyView.new(); n = v; _vp.add_child(v); v.setup(d)
				var types := Assembly.slots(id)
				var count := types.size() if col == 1 else (types.size() + 1) / 2
				for i in count: Assembly.fit(d, _item(types[i]))
				if col == 1: Assembly.weld(d, 0.55)
				if col == 0 and row % 2 == 1: v.highlight(count, 0)        # "this part fits here"
				v.refresh()
				if col == 0:
					await get_tree().create_timer(0.5).timeout
					var meshes := n.find_children("*", "MeshInstance3D", true, false).size(); T.check(meshes <= 8, "%s: %d meshes" % [id, meshes])
			await get_tree().create_timer(0.45).timeout
			_look(c, r, r * 4.3 + (0.3 if on_wall else 0.0), 16.0)
			var img := await _grab(); sheet.blit_rect(img, Rect2i(Vector2i.ZERO, tile), Vector2i(col, row) * tile)
			n.queue_free(); Sim.base.remove_device(d.uid); await get_tree().process_frame
	sheet.save_png(DIR + out + ".png"); print("SHOT ", DIR + out + ".png")
