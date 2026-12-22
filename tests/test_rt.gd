extends Node
## Ray-traced reflections, headless: the system loads, is a silent no-op without a GPU, offers its API, and its CPU side
## (tracking, selection, materials, ground tiles) behaves. Rendering is checked by tests/shot_rt.gd.
var T
const RT := "res://render/rt/rt_reflections.gd"

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func run() -> void:
	T.check(ResourceLoader.exists(RT), "rt system file exists")
	var s: GDScript = load(RT)
	T.check(s != null and s.can_instantiate(), "rt system loads")
	for f: String in ["res://render/rt/rt_effect.gd", "res://render/rt/rt_glass_effect.gd", "res://render/rt/rt_scene.gd", "res://render/rt/rt_shaders.gd"]:
		var g: GDScript = load(f)
		T.check(g != null and g.can_instantiate(), "loads " + f.get_file())
	# the system, headless: never errors, never claims support
	var rt: Node = s.new()
	add_child(rt)
	rt.start(true)
	T.check(rt.has_method("supported") and rt.has_method("set_mode") and rt.has_method("stats") and rt.has_method("track"), "API shape")
	T.check(not rt.supported(), "headless: not supported")
	var st: Dictionary = rt.stats()
	for k: String in ["ms_gpu", "rays", "blas", "tlas_instances", "vram_mb"]: T.check(st.has(k), "stats has " + k)
	T.check(st.ms_gpu is float and st.vram_mb is float and st.rays is int and st.blas is int and st.tlas_instances is int, "stats types")
	rt.set_mode(1); rt.set_mode(0); rt.set_mode(7)
	T.check(rt.mode == 1, "mode clamps to 0..1")
	var box := MeshInstance3D.new(); box.mesh = BoxMesh.new(); add_child(box)
	rt.track(box); rt.untrack(box); rt.track(null)
	await _frames(3)
	T.check(rt.stats().tlas_instances == 0, "headless: nothing traced")
	rt.queue_free(); box.queue_free()
	await _frames(2)
	_shaders()
	_triangles()
	for release: bool in [false, true]:                    # an exported game builds its triangles another way (see Soup in rt_scene.gd)
		load("res://render/rt/rt_scene.gd").soup = release
		await _scene_logic()
		_ground()
	load("res://render/rt/rt_scene.gd").soup = not OS.is_debug_build()

func _triangles() -> void:
	var Scene: GDScript = load("res://render/rt/rt_scene.gd"); var p := PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK]); var ids := PackedInt32Array([0, 1, 2, 2, 1, 3, 0])
	var one: RefCounted = Scene.Soup.new(p, ids); one.finish()
	T.check((one.out as PackedByteArray).to_vector3_array() == PackedVector3Array([p[0], p[1], p[2], p[2], p[1], p[3]]) and one.ready(), "triangles written out in the order of the indices, a loose end left off")

func _shaders() -> void:
	var S: GDScript = load("res://render/rt/rt_shaders.gd")
	var c: Dictionary = S.get_script_constant_map()
	for k: String in ["RAYGEN", "MISS", "CLOSEST_HIT", "TEMPORAL", "SPATIAL", "COMPOSITE", "GLASS"]:
		T.check(c.has(k) and String(c[k]).contains("void main()"), "shader " + k)
	T.check(String(c.RAYGEN).contains("traceRayEXT") and String(c.CLOSEST_HIT).contains("hitAttributeEXT"), "ray stages use the ray tracing extension")
	T.check(not String(c.RAYGEN).contains("rayQueryEXT"), "no inline ray queries (not supported on this card)")

func _scene_logic() -> void:
	var Scene: GDScript = load("res://render/rt/rt_scene.gd")
	var sc: RefCounted = Scene.new()
	sc.ground = false
	var root := Node3D.new(); add_child(root)
	var steel := StandardMaterial3D.new(); steel.metallic = 0.8; steel.roughness = 0.2; steel.albedo_color = Color(0.6, 0.6, 0.6)
	var glass := StandardMaterial3D.new(); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.albedo_color = Color(0.2, 0.3, 0.3, 0.1); glass.roughness = 0.05
	var halo := StandardMaterial3D.new(); halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var near := MeshInstance3D.new(); near.mesh = BoxMesh.new(); near.material_override = steel; near.position = Vector3(3, 0, 0); root.add_child(near)
	var far := MeshInstance3D.new(); far.mesh = near.mesh; far.material_override = steel; far.position = Vector3(400, 0, 0); root.add_child(far)
	var win := MeshInstance3D.new(); win.mesh = QuadMesh.new(); win.material_override = glass; win.position = Vector3(0, 0, -4); root.add_child(win)
	var glow := MeshInstance3D.new(); glow.mesh = QuadMesh.new(); glow.material_override = halo; root.add_child(glow)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = BoxMesh.new(); mm.instance_count = 5
	for i in 5: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(i * 2.0, 0, 6)))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; root.add_child(mmi)
	var hidden := MeshInstance3D.new(); hidden.mesh = SphereMesh.new(); hidden.visible = false; root.add_child(hidden)
	var skip := MeshInstance3D.new(); skip.mesh = SphereMesh.new(); skip.set_meta(&"rt_skip", true); root.add_child(skip)
	var ex := Node3D.new(); root.add_child(ex)
	var under := MeshInstance3D.new(); under.mesh = SphereMesh.new(); ex.add_child(under)
	sc.excluded.append(ex)
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false): sc.add(n)
	sc.update(Vector3.ZERO, 0.016)
	var items: Dictionary = sc.get("_items")
	T.check(items.has(near.get_instance_id()) and items.has(far.get_instance_id()) and items.has(mmi.get_instance_id()), "meshes are tracked")
	T.check(not items.has(skip.get_instance_id()), "rt_skip keeps a node out")
	T.check(not items.has(under.get_instance_id()), "excluded systems stay out")
	var near_list: Array = sc.get("_near")
	var picked := {}
	for it in near_list: picked[it.node] = true
	T.check(picked.has(near) and picked.has(mmi) and picked.has(win), "near meshes picked for the TLAS")
	T.check(not picked.has(far), "far mesh not picked")
	T.check(not picked.has(glow), "additive halo is not geometry")
	T.check(not picked.has(hidden), "hidden mesh not picked")
	var it_mm = items[mmi.get_instance_id()]
	T.check(it_mm.insts.size() == 5, "multimesh gives one instance per transform (%d)" % it_mm.insts.size())
	T.near((it_mm.insts[3] as RDAccelerationStructureInstance).transform.origin.x, mm.get_instance_transform(3).origin.x, 0.001, "multimesh instance transform")
	T.check(items[win.get_instance_id()].kind.mask == 2 and items[near.get_instance_id()].kind.mask == 1, "glass and solid masks")
	T.check(items[near.get_instance_id()].kind == items[far.get_instance_id()].kind, "same mesh and material share one kind")
	var e = items[near.get_instance_id()].kind.mesh
	T.check(e.state >= 1, "near mesh is queued for its BLAS")
	# a lamp that is switched on: another material, or the same one glowing
	var lamp := StandardMaterial3D.new(); lamp.emission_enabled = true; lamp.emission = Color(1, 1, 1); lamp.emission_energy_multiplier = 1.0
	near.material_override = lamp
	var it_near = items[near.get_instance_id()]
	sc.call("_refresh", it_near)
	T.near((it_near.kind.mats[0][3] as Color).r, 1.0, 0.001, "a changed material is followed")
	lamp.emission_energy_multiplier = 3.0
	for i in 12: sc.call("_watch_materials")
	T.near((it_near.kind.mats[0][3] as Color).r, 3.0, 0.001, "a brighter lamp is followed")
	near.material_override = steel
	sc.call("_refresh", it_near)
	# a multimesh change is seen, a removed node leaves
	mm.instance_count = 3
	for i in 3: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, i * 2.0, 6)))
	sc.call("_refresh", it_mm)
	T.check(it_mm.insts.size() == 3, "multimesh resize is followed")
	sc.remove(near)
	T.check(not (sc.get("_items") as Dictionary).has(near.get_instance_id()), "removed node is dropped")
	# reading mesh data (PrimitiveMesh arrays: no GPU stall)
	sc.set("_read_t", 0.0)
	sc.update(Vector3.ZERO, 0.5)
	T.check(e.state == 2 and e.packages.size() == 1, "mesh data read into one package per surface")
	if e.packages.size() == 1:
		var pk: Array = e.packages[0]
		T.check(pk[3] % 3 == 0 and pk[3] > 0 and (pk[4] & 1) == 1, "indexed triangles")
		T.check((pk[0] as PackedByteArray).size() == pk[2] * 24, "positions then normals, 24 bytes per vertex")
	sc.clear()
	root.queue_free()
	await _frames(1)

func _ground() -> void:
	WorldGen.setup(1337)
	var Scene: GDScript = load("res://render/rt/rt_scene.gd")
	var sc: RefCounted = Scene.new()
	sc.call("_make_tile", Vector2i(0, 0))
	var done: Array = sc.get("_tile_done")
	T.check(done.size() == 1, "ground tile made")
	if done.size() == 1:
		var vb: PackedByteArray = done[0][1]
		var n: int = Scene.get_script_constant_map().TILE_N
		T.check(vb.size() == n * n * 40, "tile: positions, normals, colours")
		var y := vb.decode_float(4)
		T.near(y, WorldGen.height(0.0, 0.0), 0.01, "tile height is the seabed")
