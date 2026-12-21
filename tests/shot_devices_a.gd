extends Node3D
## Contact sheets of the power, industry and control machines. Without arguments: everything; extra arguments pick ids.
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/devices_a/"
const SHEETS := ["battery_small battery_bank crank transformer breaker", "turbine_small", "turbine_large", "solar_mat thermo_vent", "fuel_cell reactor", "fabricator fabricator_mk2", "smelter chem_bench",
	"auto_miner", "wall_monitor alarm door_actuator airlock_panel logic_chip", "console sonar_station", "light_wall light_ceiling light_flood"]
var T
var cam: Camera3D
var sun: DirectionalLight3D
var spot: SpotLight3D

func run() -> void:
	studio()
	var ids := OS.get_cmdline_user_args()
	var only: Array[String] = []
	var f := FileAccess.open(OUT + "only.txt", FileAccess.READ)          # ids to render, one sheet per line
	if f: for l in f.get_as_text().strip_edges().split("\n", false): only.append(l)
	if only.is_empty(): only.assign(SHEETS)
	if ids.size() > 0 and only[0] == "lib": await board(); return
	for i in only.size():
		if only[i].begins_with("room"): await room(only[i])
		else: await sheet(only[i])

func studio(floor_ := true) -> void:
	cam = Camera3D.new(); cam.fov = 32.0; add_child(cam)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 32, 0); sun.light_energy = 1.35; sun.light_color = Color(1.0, 0.95, 0.86); sun.shadow_enabled = true; add_child(sun)
	var back := DirectionalLight3D.new(); back.rotation_degrees = Vector3(-20, -150, 0); back.light_energy = 0.5; back.light_color = Color(0.55, 0.8, 0.95); add_child(back)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.10, 0.13, 0.145)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.68, 0.72); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.glow_enabled = true; e.glow_intensity = 0.5; e.ssao_enabled = true; we.environment = e; add_child(we)
	if floor_:
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.22, 0.24, 0.25); m.roughness = 0.9
		var f := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(80, 80); f.mesh = p; f.material_override = m; add_child(f)

func look(from: Vector3, to: Vector3) -> void: cam.look_at_from_position(from, to)

## The same machines as the player sees them: a dark cabin, lamps doing the work.
func room(line: String) -> void:
	sun.visible = false; var fill := get_children().filter(func(n: Node) -> bool: return n is DirectionalLight3D); for f: Node3D in fill: f.visible = false
	var we: WorldEnvironment = get_children().filter(func(n: Node) -> bool: return n is WorldEnvironment)[0]; var e := we.environment; e.ambient_light_energy = 0.10; e.glow_intensity = 0.2; e.glow_hdr_threshold = 0.85; e.tonemap_white = 5.0; e.background_color = Color(0.0, 0.01, 0.015)
	var root := Node3D.new(); add_child(root); var k := MeshKit.new(); k.box(Vector3(5, 0.1, 5), Vector3(0, -0.05, 0), "grate", 0.0); k.box(Vector3(5, 0.1, 5), Vector3(0, 2.45, 0), "paint_white", 0.0); k.box(Vector3(5, 2.5, 0.1), Vector3(0, 1.2, -2.45), "paint_white", 0.0); k.box(Vector3(0.1, 2.5, 5), Vector3(-2.45, 1.2, 0), "paint_white", 0.0); k.box(Vector3(0.1, 2.5, 5), Vector3(2.45, 1.2, 0), "paint_teal", 0.0); root.add_child(k.node())
	var all: Array[DeviceVisual] = []; var plan := {"light_ceiling": [0, 2.4, -0.6, 0], "light_wall": [-2.4, 1.95, 0.6, 90], "console": [-1.35, 0, -1.9, 0], "fabricator": [0.55, 0, -1.9, 0], "smelter": [1.65, 0, -0.3, -90], "wall_monitor": [-2.4, 1.45, -0.6, 90], "alarm": [-2.4, 1.95, -0.6, 90], "battery_bank": [-2.0, 0, 0.9, 90]}
	if line.contains("reactor"): plan = {"light_ceiling": [0, 2.4, 0.8, 0], "reactor": [-0.4, 0, -1.1, 0], "fuel_cell": [1.7, 0, -1.9, 0], "airlock_panel": [2.4, 1.4, -0.4, -90], "logic_chip": [2.4, 1.4, 0.5, -90], "transformer": [-2.4, 1.4, 0.6, 90], "breaker": [-2.4, 1.4, 1.4, 90]}
	for id: String in plan: var v := Visuals.create(id); var p: Array = plan[id]; v.position = Vector3(p[0], p[1], p[2]); v.rotation_degrees.y = p[3]; root.add_child(v); all.append(v)
	cam.fov = 70.0; look(Vector3(0.5, 1.62, 2.35), Vector3(-0.2, 1.05, -1.0))
	for i in 30: for v in all: v.refresh(0.05)
	await T.shot(OUT + line.replace(" ", "_") + ".png", 12); root.queue_free(); await get_tree().process_frame

## Machines side by side at eye height. Wall machines hang on a wall, ceiling ones from a beam. "id@back" shows the rear, "id@near" fills the frame.
func sheet(line: String) -> void:
	var root := Node3D.new(); add_child(root); var x := 0.0; var top := 0.0; var depth := 0.0; var n := 0; var base := INF; var angle := -24.0; var names := []
	for w in line.split(" ", false):
		var id := w.get_slice("@", 0); var opt := w.get_slice("@", 1) if w.contains("@") else ""; var def := Registry.device(id); var size: Vector3 = def.size; var t := Time.get_ticks_usec()
		var dev: Device = null
		if opt == "dead" or opt == "live":
			if Sim.base == null: Sim.reset(Vector3(0, -40, 0))
			dev = Sim.base.add_device(id, Transform3D.IDENTITY); dev.powered = 1.0 if opt == "live" else 0.0; dev.active = opt == "live"; dev.status = "" if dev.active else "No power"
		var v := Visuals.create(id, dev); if dev: for i in 40: v.refresh(0.05)
		var ms := (Time.get_ticks_usec() - t) / 1000.0; var holder := Node3D.new(); root.add_child(holder); holder.add_child(v); names.append(id)
		x += size.x * 0.5; holder.position.x = x; x += size.x * 0.5 + 0.35; if opt == "back": holder.rotation_degrees.y = 180
		if opt == "turn": holder.rotation_degrees.y = 60
		match def.mount:
			"wall": holder.position.y = 1.2; if opt != "back": _slab(holder, Vector3(size.x + 0.5, size.y + 0.6, 0.1), Vector3(0, 0, -0.05))
			"ceiling": holder.position.y = 1.9; _slab(holder, Vector3(size.x + 0.5, 0.1, size.z + 0.5), Vector3(0, 0.05, 0))
		top = maxf(top, holder.position.y + (size.y if def.mount in ["floor", "seabed", "any"] else size.y * 0.5)); depth = maxf(depth, size.z); n += 1; base = minf(base, holder.position.y - (size.y * 0.5 if def.mount == "wall" else (size.y if def.mount == "ceiling" else 0.0)))
		var tris := 0; var calls := 0
		for m in v.find_children("*", "MeshInstance3D", true, false):
			if m.mesh is ArrayMesh:
				for s in m.mesh.get_surface_count(): tris += m.mesh.surface_get_array_index_len(s) / 3; calls += 1
			else: calls += 1; tris += 2
		var b := _bounds(v); print("%-16s tris %5d  surfaces %2d  build %.0f ms  box %s .. %s" % [id, tris, calls, ms, b.position.snapped(Vector3.ONE * 0.01), b.end.snapped(Vector3.ONE * 0.01)])
	var w_ := x - 0.35; root.position.x = -w_ * 0.5; var low := base
	cam.fov = 32.0; var span := maxf(w_ / 1.78, top - low) * (0.86 if w_ < 2.0 and depth < 0.5 else 1.08) + depth * 0.35; var c := Vector3(0, (top + low) * 0.5, 0); var dist := span * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
	look(c + Vector3(sin(deg_to_rad(angle)), 0.30, cos(deg_to_rad(angle))).normalized() * dist * 1.02 + Vector3(0, 0, depth * 0.5), c)
	await T.shot(OUT + "_".join(names.slice(0, 2)) + ("_b" if line.contains("@back") else "") + ("_dead" if line.contains("@dead") else "") + ".png", 8); root.queue_free(); await get_tree().process_frame
func _slab(p: Node3D, size: Vector3, pos: Vector3) -> void: p.add_child(MeshKit.new().box(size, pos, "paint_teal").node())
func _bounds(v: Node3D) -> AABB:
	var out := AABB(); var first := true
	for m in v.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY; var q: Node = m
		while q != v: t = (q as Node3D).transform * t; q = q.get_parent()
		var b: AABB = t * m.get_aabb(); out = b if first else out.merge(b); first = false
	return out

func board() -> void:
	var k := MeshKit.new(); k.box(Vector3(1.6, 0.9, 0.05), Vector3(0, 0.55, -0.025), "paint_white")
	DevKit.cover(k, Vector2(0.22, 0.18), Vector3(-0.65, 0.85, 0)); DevKit.round_cover(k, 0.08, Vector3(-0.42, 0.85, 0)); DevKit.grille(k, Vector2(0.25, 0.16), Vector3(-0.2, 0.85, 0))
	DevKit.wheel(k, 0.08, Vector3(0.05, 0.85, 0)); DevKit.handle(k, 0.14, Vector3(0.25, 0.85, 0)); DevKit.eye(k, Vector3(0, 1.0, 0)); DevKit.hazard(k, Vector2(0.4, 0.04), Vector3(0.55, 0.95, 0))
	DevKit.plate(k, "CURRENT TURBINE\n1600 W  24 V", Vector3(0.55, 0.87, 0)); DevKit.text(k, "DANGER 415 V", Vector3(0.55, 0.78, 0), Vector3.ZERO, 0.05)
	DevKit.fins(k, Vector2(0.2, 0.15), 0.04, 9, Vector3(-0.65, 0.62, 0)); DevKit.gland(k, Vector3(-0.42, 0.65, 0)); DevKit.toggle(k, Vector3(-0.35, 0.65, 0)); DevKit.knob(k, 0.02, Vector3(-0.28, 0.65, 0)); DevKit.bolt_frame(k, Vector2(1.5, 0.8), 9, 5, Vector3(0, 0.55, 0))
	var x := -0.6
	for t in ["power", "gas", "water", "data"]: DevKit.port(k, t, Vector3(x, 0.25, 0.1), Vector3.BACK, 0.1); x += 0.22
	DevKit.port(k, "gas", Vector3(0.9, 0.3, 0), Vector3.RIGHT); DevKit.port(k, "power", Vector3(0.7, 1.1, 0), Vector3.UP); DevKit.port(k, "water", Vector3(0.4, 0.45, -0.1), Vector3.FORWARD)
	add_child(k.node())
	var i := 0
	for s in 6: DevLamp.make(self, 0.014, Vector3(-0.2 + s * 0.05, 0.65, 0), Vector3.ZERO, s)
	for u in ["bar", "V", "°C"]:
		var d := DevDial.make(self, 0.07, Vector3(0.2 + i * 0.18, 0.62, 0), Vector3.ZERO, u, 0.75, i == 1); d.value = 0.3 + i * 0.25; d.step(9.0); i += 1
	var sc := DevScreen.make(self, Vector2(0.4, 0.26), 20, 9, Vector3(0.45, 0.3, 0.002)); sc.line(0, " MAIN BUS ", DevScreen.INVERSE, 0); sc.pair(1, "CHARGE", "64 %"); sc.bar(2, 0, 20, 0.64); sc.pair(3, "TEMP", "14.2°C", DevScreen.C_GREEN)
	var v := PackedFloat32Array(); for j in 64: v.append(0.5 + 0.4 * sin(j * 0.2))
	sc.plot(v, Rect2i(0, 5, 20, 4)); sc.commit(); sc.step(5.0)
	look(Vector3(0.3, 0.75, 2.1), Vector3(0, 0.6, 0)); await T.shot(OUT + "lib.png")
