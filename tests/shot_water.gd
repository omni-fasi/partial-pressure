extends Node
## Water surfaces in the real game: the lander's moon pool from above (lit room) and from below, the sea surface from 10 m down at
## noon, and a half-flooded room from above and below; with the planar reflection and without (the fallback). Prints GPU time.
##   WATER_ONLY=<part of a name>[,<part>...] renders only the matching views.
##   WATER_DEBUG=1 also saves each view again, with the light boxes boosted, without the water, without the sea pass, and the
##   planar picture itself; prints the lamps the pools picked and the frame time with no water surfaces at all.
var T
const OUT := "user://shots/water/%s.png"
const RoomWater := preload("res://build/room_water.gd")
var cam: Camera3D

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _look(from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	var up := Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.FORWARD
	cam.look_at(to, up)

func _gpu(frames := 30) -> float:
	var v := get_viewport().get_viewport_rid(); var t := 0.0
	await _frames(8)
	for i in frames:
		await get_tree().process_frame
		t += RenderingServer.viewport_get_measured_render_time_gpu(v)
	return t / frames

## A sealed two-cell room next to the lander, partly full of water, with a lamp and a window.
func _flood_room(s: Structure) -> Compartment:
	var cells: Array[Vector3i] = [Vector3i(5, 1, 0), Vector3i(6, 1, 0)]
	for c in cells:
		for d in Structure.DIRS:
			if cells.has(c + d): continue
			s.set_panel(Structure.face_key(c, d), "window" if d == Vector3i(0, 0, 1) else "hull")
	s.rebuild_compartments()
	var room: Compartment = s.cell_comp.get(cells[0])
	if room == null: return null
	room.water = room.volume * 0.38
	room.mix = GasMix.air(Ocean.pressure(s.to_world(Vector3(0, 5, 0)).y), room.gas_volume(), 290.0)
	var o := OmniLight3D.new(); o.omni_range = 7.0; o.light_energy = 1.8; o.light_color = Color(1.0, 0.85, 0.66); o.shadow_enabled = true
	add_child(o); o.global_position = s.to_world(Vector3(15.0, 4.6, 1.25))
	var view: Node = s.body
	if view and view.get("water"): (view.get("water") as Node).call("_scan_lights")
	o.reparent(view if view else self)
	return room

## The real lander (main/starter_base.gd) and the real sea (world/sea_env.gd) on a patch of sand, without the rest of the game:
## other systems may be half built while this runs. The reflection probes come along when they load.
func _stage() -> Node3D:
	var root := Node3D.new(); add_child(root)
	WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	var env: Node = load("res://world/sea_env.gd").new(); Game.env = env; root.add_child(env)
	var sm: Node = load("res://build/structure_manager.gd").new(); root.add_child(sm)
	load("res://main/starter_base.gd").build(Sim.base)
	var c := Sim.base.xform.origin
	var ground := StandardMaterial3D.new(); ground.albedo_texture = load("res://assets/textures/sand_albedo.jpg"); ground.normal_enabled = true
	ground.normal_texture = load("res://assets/textures/sand_normal.jpg"); ground.uv1_triplanar = true; ground.uv1_world_triplanar = true; ground.uv1_scale = Vector3.ONE * 0.3
	var n := 120; var o := Vector3(c.x - n * 0.5, 0, c.z - n * 0.5)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in n: for x in n:
		var q := o + Vector3(x, 0, z); q.y = WorldGen.height(q.x, q.z); st.set_uv(Vector2(q.x, q.z) * 0.3); st.add_vertex(q)
	for z in n - 1: for x in n - 1:
		var a := z * n + x
		for i in [a, a + 1, a + n, a + 1, a + n + 1, a + n]: st.add_index(i)
	st.generate_normals(); st.generate_tangents()
	var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = ground; root.add_child(m)
	if ResourceLoader.exists("res://art/reflection_probes.gd"):
		var pr: Script = load("res://art/reflection_probes.gd")
		if pr and pr.can_instantiate(): var probes: Node = pr.new(); root.add_child(probes); if probes.has_method("start"): probes.call("start", true)
	if env.has_method("start"): env.call("start", true)
	if sm.has_method("start"): sm.call("start", true)
	Sim.running = true
	return root

func run() -> void:
	Game.seed_ = 1337
	var g := _stage()
	await _frames(60)
	var only := OS.get_environment("WATER_ONLY").split(",", false)
	cam = Camera3D.new(); cam.fov = 75.0; cam.near = 0.05; cam.far = 1500.0; add_child(cam); cam.current = true
	var env: Node = Game.env
	if env and env.has_method("set_quality"): env.call("set_quality", "high")
	var s: Structure = Sim.base
	T.check(s != null, "there is a base")
	if s == null: return
	print("  lander floor at %.1f m" % s.to_world(Vector3(0, 2.5, 0)).y)
	var room := _flood_room(s)
	T.check(room != null, "the test room is sealed")
	Sim.time = (0.5 - 0.33 + 1.0) * Defs.DAY_LENGTH          # noon
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var pool := s.to_world(Vector3(1.25, 2.5, 1.25))            # the moon pool: floor of the first lander cell
	# every view in the air comes before the first one under water: coming up out of the water runs the faceplate effect of
	# world/sea_env.gd (water running down the glass) for a few seconds, which would bend the whole picture
	var views := {
		"pool_above": [s.to_world(Vector3(2.3, 4.25, 2.15)), pool + Vector3(-0.25, 0, -0.35)],
		"pool_above_low": [s.to_world(Vector3(4.6, 3.6, 0.9)), pool + Vector3(-0.6, 0.2, 0.1)],
		"pool_ceiling": [s.to_world(Vector3(2.2, 3.4, 2.2)), pool + Vector3(-0.5, 2.5, -0.6)],
		"room_above": [s.to_world(Vector3(13.2, 4.4, 2.0)), s.to_world(Vector3(15.5, 2.0, 0.8))],
		"room_rings": [s.to_world(Vector3(13.6, 4.6, 1.25)), s.to_world(Vector3(15.6, 3.45, 1.25))],
		"pool_below": [pool + Vector3(1.4, -3.2, 1.6), pool + Vector3(0, 0.6, 0)],
		"pool_below_steep": [pool + Vector3(0.3, -2.4, 0.4), pool + Vector3(-0.2, 1.0, -0.3)],
		"pool_spill": [pool + Vector3(4.5, -0.8, 5.0), pool + Vector3(0.5, -3.0, 0.5)],
		"pool_spill_night": [pool + Vector3(2.5, -1.2, 4.5), pool + Vector3(-2.6, -3.4, 0.0), 0.71],
		"pool_below_night": [pool + Vector3(1.4, -3.2, 1.6), pool + Vector3(0, 0.6, 0), 0.71],
		"sea_below": [Vector3(pool.x + 20.0, -10.0, pool.z + 6.0), Vector3(pool.x + 24.0, 0.0, pool.z - 4.0)],
		"sea_below_sun": [Vector3(pool.x + 20.0, -10.0, pool.z + 6.0), Vector3(pool.x + 21.0, 0.0, pool.z + 8.0)],
		"room_below": [s.to_world(Vector3(13.4, 2.8, 2.0)), s.to_world(Vector3(16.0, 4.6, 0.6))],
	}
	for k: String in views:
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return k.contains(o)): continue
		_look(views[k][0], views[k][1])
		Sim.time = (float(views[k][2]) if views[k].size() > 2 else 0.5 - 0.33 + 1.0) * Defs.DAY_LENGTH    # noon unless the view says
		PlanarReflector.force = -1
		await _frames(40)
		if k == "room_rings":                                 # a diver surfacing, and bubbles a moment later beside him
			RoomWater.splash(s.to_world(Vector3(15.4, 3.45, 1.1)), 1.6)
			RoomWater.splash(s.to_world(Vector3(16.3, 3.45, 1.6)), 0.8, 0.25)
			await _frames(25)
		await T.shot(OUT % k, 2)
		if k.begins_with("pool") or k.begins_with("room"):
			var st := PlanarReflector.stats()
			var on: float = await _gpu()
			var pl := PlanarReflector.stats()
			PlanarReflector.force = 0
			await _frames(10)
			await T.shot(OUT % (k + "_fallback"), 2)
			var off: float = await _gpu()
			print("  %s: planar %s %s, frame %.2f ms GPU with it, %.2f ms without (planar camera %.2f ms)" % [k, st.mode, st.size, on, off, pl.ms])
			if OS.get_environment("WATER_DEBUG") != "":
				PlanarReflector.force = -1
				await _frames(10)
				await T.shot(OUT % (k + "_again"), 2)
				var it := PlanarReflector.instance()
				if it: it._vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT % (k + "_planar")))
				var w := s.body.get("water") as Node3D
				w.set_process(false)
				for pp in w.get("_pools"): print("    pool lamp %s col %s spill %s %s" % [pp.lamp, pp.lamp_col, pp.spill.visible, pp.spill.scale])
				for l: Light3D in w.get("_lights"):
					var cm: Compartment = s.comp_at_local(s.to_local(l.global_position))
					print("    light %s at %s energy %.2f comp %s" % [l.name, s.to_local(l.global_position), l.light_energy, cm.id if cm else -1])
				for pp in w.get("_pools"):
					pp.shimmer.set_instance_shader_parameter("opening", Vector4(1, 1, 60, 0)); pp.spill.set_instance_shader_parameter("opening", Vector4(1, 1, 60, 0))
				await _frames(3); await T.shot(OUT % (k + "_hot"), 2); w.set_process(true)
				w.visible = false
				await _frames(3); await T.shot(OUT % (k + "_nowater"), 2)
				var dry: float = await _gpu()
				print("    %s: frame %.2f ms GPU with no water surfaces at all" % [k, dry])
				w.visible = true
				var sp := (Game.env as Node).get_node_or_null("SeaPass") as Node3D
				if sp: sp.visible = false; await _frames(3); await T.shot(OUT % (k + "_nosea"), 2); sp.visible = true
				for r in (s.body.get("water") as Node).get("_rooms"): print("    room level %.2f shown %.2f visible %s" % [r.comp.level(), r.y, r.holder.visible])
			if st.active: T.check(pl.ms < 2.0, "%s: the planar picture costs under 2 ms GPU (%.2f)" % [k, pl.ms])
	PlanarReflector.force = -1
	Sim.running = false; Game.env = null
	g.queue_free()
	await _frames(2)
