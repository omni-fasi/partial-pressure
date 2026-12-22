extends Node
## Water surfaces, headless: the planar reflector (one surface at a time, the nearest in view, settings, modes, what the picture maps
## to), the water meshes (flat, facing up), the ring buffer, and the lander's moon pool and a half-flooded room getting their sheets.
var T
const RoomWater := preload("res://build/room_water.gd")
var cam: Camera3D

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _surface(at: Vector3, size: float) -> Node3D:
	var h := Node3D.new(); add_child(h); h.global_position = at
	var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(size, size); m.mesh = q
	var mat := ShaderMaterial.new(); mat.shader = load("res://build/water.gdshader"); m.material_override = mat
	h.add_child(m)
	return h

## planar_on of one sheet; an instance uniform never set reads as null, which means off.
func _on(g: GeometryInstance3D) -> float:
	var v: Variant = g.get_instance_shader_parameter("planar_on")
	return float(v) if v != null else 0.0

func _active() -> Node3D:
	var it := PlanarReflector.instance()
	if it == null or it._active == null: return null
	return it._active.node

func run() -> void:
	await _reflector()
	await _meshes()
	_rings()
	await _base()

# ------------------------------------------------------------------------------------------------- the reflector
func _reflector() -> void:
	var keep_q: Variant = Settings.value("video/quality"); var keep_r: Variant = Settings.value("video/reflections")
	var keep_env: Node = Game.env
	Game.env = null                                   # the settings decide, not a sea that is not there
	cam = Camera3D.new(); cam.fov = 75.0; add_child(cam); cam.current = true
	cam.global_position = Vector3(0, 1.6, 0); cam.look_at(Vector3(0, 0, -4), Vector3.UP)
	var a := _surface(Vector3(0, 0, -4), 2.0)
	var b := _surface(Vector3(0, 0, -8), 2.0)
	PlanarReflector.force = 1
	PlanarReflector.attach(a, 0.0, Vector2(2, 2))
	PlanarReflector.attach(b, 0.0, Vector2(2, 2))
	await _frames(3)
	var st := PlanarReflector.stats()
	T.check(st.active and st.mode == "mirror", "a camera above the water gets the mirror (%s)" % [st])
	T.check(_active() == a, "the nearest surface wins")
	T.check(st.surfaces == 2, "both surfaces are known")
	var it := PlanarReflector.instance()
	var geo := a.get_child(0) as GeometryInstance3D
	T.check(_on(geo) == 1.0, "the picked surface is told so")
	T.check(_on(b.get_child(0) as GeometryInstance3D) == 0.0, "the other keeps its fallback")
	T.check(it._vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "the mirror is drawn every frame")
	T.check(it._vp.size.x >= PlanarReflector.MIN_PX and it._vp.size.x <= PlanarReflector.MIRROR_PX["ultra"], "picture size is in its budget (%s)" % [it._vp.size])

	# the picture maps 1:1 onto the rectangle: a point of the room above, looked up the way planar.gdshaderinc does, lands where
	# the planar camera draws it
	var mat := geo.material_override as ShaderMaterial
	for x: Vector3 in [Vector3(0.6, 1.2, -4.5), Vector3(-0.9, 2.4, -3.3), Vector3(0.2, 0.7, -4.0)]:
		var e: Vector3 = mat.get_shader_parameter("planar_eye"); var c: Vector3 = mat.get_shader_parameter("planar_c")
		var ex: Vector3 = mat.get_shader_parameter("planar_ex"); var ez: Vector3 = mat.get_shader_parameter("planar_ez")
		var half: Vector2 = mat.get_shader_parameter("planar_half")
		var q := e + (x - e) * ((c.y - e.y) / (x.y - e.y))
		var l := q - c
		var uv := Vector2(0.5 + l.dot(ex) / (2.0 * half.x), 0.5 - l.dot(ez) / (2.0 * half.y))
		var px := it._cam.unproject_position(x) / Vector2(it._vp.size)
		T.check(uv.distance_to(px) < 0.01, "the lookup matches the planar camera at %s: %s vs %s" % [x, uv, px])
	var e2: Vector3 = mat.get_shader_parameter("planar_eye")
	T.near(e2.y, -1.6, 0.01, "the mirror camera sits mirrored under the plane")

	cam.global_position = Vector3(0.3, -1.5, -3.5); cam.look_at(Vector3(0, 0, -4), Vector3.FORWARD)
	await _frames(2)
	st = PlanarReflector.stats()
	T.check(st.active and st.mode == "window", "a camera under the water gets the window (%s)" % [st])
	T.check(it._vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "the window is not drawn every frame")
	var ups := 0
	for i in 30:
		await get_tree().process_frame
		if it._vp.render_target_update_mode == SubViewport.UPDATE_ONCE: ups += 1
	T.check(ups >= 1 and ups <= 6, "the window is redrawn a few times a second (%d in 30 frames)" % ups)

	cam.global_position = Vector3(0, 1.6, 0); cam.look_at(Vector3(0, 0, -4), Vector3.UP)
	a.visible = false
	await _frames(2)
	T.check(_active() == b, "a hidden surface drops out, the next one wins")
	T.check(_on(geo) == 0.0, "and it is told so")
	a.visible = true
	cam.look_at(Vector3(0, 1.6, 4), Vector3.UP)          # turned away
	await _frames(2)
	T.check(not PlanarReflector.stats().active, "nothing in view, nothing drawn")
	T.check(it._vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "and the camera is off")
	cam.global_position = Vector3(0, 1.6, 30); cam.look_at(Vector3(0, 0, -4), Vector3.UP)
	await _frames(2)
	T.check(not PlanarReflector.stats().active, "beyond reach, nothing drawn")

	cam.global_position = Vector3(0, 1.6, 0); cam.look_at(Vector3(0, 0, -4), Vector3.UP)
	PlanarReflector.force = 0
	await _frames(2)
	T.check(not PlanarReflector.stats().active, "switched off: nothing drawn")
	PlanarReflector.force = -1
	Settings.put("video/quality", "medium"); Settings.put("video/reflections", "auto")
	T.check(not PlanarReflector.allowed(), "medium quality has no planar reflection")
	Settings.put("video/quality", "high")
	T.check(PlanarReflector.allowed(), "high quality has it")
	Settings.put("video/reflections", "off")
	T.check(not PlanarReflector.allowed(), "reflections off: none")
	Settings.put("video/quality", "ultra"); Settings.put("video/reflections", "hybrid")
	await _frames(2)
	T.check(PlanarReflector.stats().active, "ultra draws it")
	Settings.put("video/quality", keep_q); Settings.put("video/reflections", keep_r)

	PlanarReflector.force = 1
	b.free()
	await _frames(2)
	T.check(PlanarReflector.stats().surfaces == 1, "a freed surface is forgotten")
	PlanarReflector.detach(a)
	await _frames(1)
	T.check(PlanarReflector.stats().surfaces == 0 and not PlanarReflector.stats().active, "a detached surface is let go")
	T.check(_on(geo) == 0.0, "and keeps its fallback")
	a.queue_free(); cam.queue_free()
	PlanarReflector.force = -1
	Game.env = keep_env if is_instance_valid(keep_env) else null

# ------------------------------------------------------------------------------------------------- meshes
func _meshes() -> void:
	var m: ArrayMesh = RoomWater._patch(1.92)
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	T.check(v.size() == (RoomWater.STEPS + 1) * (RoomWater.STEPS + 1), "the pool patch is a grid")
	var flat := true; var up := true
	for p in v: flat = flat and absf(p.y) < 1e-6
	for i in range(0, ix.size(), 3):
		# Godot's front faces wind clockwise seen from the front: from above that makes this cross product point down
		up = up and (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).y < 0.0
	T.check(flat and up, "the patch is flat and faces up")
	var ab := m.get_aabb()
	T.near(ab.size.x, 1.92, 0.001, "the patch is as wide as asked")
	T.near(ab.get_center().x, 0.0, 0.001, "and centred on its holder")
	await get_tree().process_frame

# ------------------------------------------------------------------------------------------------- rings
func _rings() -> void:
	RoomWater.materials()
	for i in RoomWater.RING_COUNT: RoomWater.splash(Vector3(i, 0, 0), 2.0)
	RoomWater.splash(Vector3(50, 0, 50), 0.5)
	var n := 0; var found := false
	for r: Vector4 in RoomWater._rings:
		if r.w > 0.0: n += 1
		if r.x == 50.0 and r.y == 50.0: found = true
	T.check(RoomWater._rings.size() == RoomWater.RING_COUNT and n == RoomWater.RING_COUNT and found, "a new ring takes a slot, the buffer stays %d long" % RoomWater.RING_COUNT)
	RoomWater.splash(Vector3(60, 0, 60), 1.0, 2.0)
	var late := false
	for r: Vector4 in RoomWater._rings:
		if r.x == 60.0: late = r.z > RoomWater._clock + 1.9
	T.check(late, "a delayed ring starts later")
	var weak_left := false
	for r: Vector4 in RoomWater._rings: weak_left = weak_left or r.x == 50.0
	T.check(not weak_left, "the weakest ring was the one replaced")

# ------------------------------------------------------------------------------------------------- the lander
func _base() -> void:
	var keep_env: Node = Game.env
	Game.env = null
	WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	var sm: Node = load("res://build/structure_manager.gd").new(); add_child(sm)
	load("res://main/starter_base.gd").build(Sim.base)
	if sm.has_method("start"): sm.call("start", true)
	var s: Structure = Sim.base
	await _frames(4)
	var view: Node = s.body
	var w: Node3D = view.get("water") if view else null
	T.check(w != null, "the lander has its water")
	if w == null: sm.queue_free(); Game.env = keep_env; return
	var pools: Array = w.get("_pools")
	T.check(pools.size() >= 1, "the moon pool has a surface (%d)" % pools.size())
	if pools.size() >= 1:
		var p = pools[0]
		T.check(p.holder.visible, "the moon pool shows: dry room above, the sea below")
		T.check(p.top != null and p.bottom != null and p.shimmer != null and p.spill != null, "top, underside and both light boxes")
		T.check(p.bottom.position.y < 0.0 and p.bottom.position.y > -0.1, "the underside sits just under the top")
		T.check(float(p.top.get_instance_shader_parameter("sea_below")) == 1.0, "it knows the sea is under it")
		T.check(p.top.layers == RoomWater.CAMERA_ONLY, "the water never gets into probes or the planar picture")
		T.check(PlanarReflector._surfaces.has(p.holder.get_instance_id()), "it is offered to the planar reflector")
		var top_y: float = p.shimmer.position.y + p.shimmer.scale.y * 0.5
		T.check(top_y >= Defs.CELL - 0.01, "the shimmer reaches the ceiling (%.2f)" % top_y)
	# half flood the first lander room is not wanted (the pool would go): build a sealed room beside it instead
	var cells: Array[Vector3i] = [Vector3i(5, 1, 0), Vector3i(6, 1, 0)]
	for c in cells:
		for d in Structure.DIRS:
			if cells.has(c + d): continue
			s.set_panel(Structure.face_key(c, d), "hull")
	s.rebuild_compartments()
	var room: Compartment = s.cell_comp.get(cells[0])
	T.check(room != null, "the test room is sealed")
	if room:
		room.water = room.volume * 0.38
		room.mix = GasMix.air(Ocean.pressure(s.to_world(Vector3(0, 5, 0)).y), room.gas_volume(), 290.0)
		await _frames(30)
		var mine = null
		for r in w.get("_rooms"):
			if r.comp == room: mine = r
		T.check(mine != null, "the flooded room has a surface")
		if mine:
			T.check(mine.holder.visible, "it shows")
			T.near(mine.holder.position.y, room.level(), 0.05, "at the water level")
			T.near(mine.size.x, Defs.CELL * 2.0, 0.01, "over both cells")
			T.check(PlanarReflector._surfaces.has(mine.holder.get_instance_id()), "it is offered to the planar reflector")
			room.water = 0.0
			await _frames(30)
			T.check(not mine.holder.visible, "a dry room has no surface")
	Sim.running = false
	sm.queue_free()
	await _frames(2)
	Game.env = keep_env
