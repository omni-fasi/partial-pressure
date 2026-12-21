extends Node3D
## Terrain functions, streaming, colliders, ore. PP_MAP=/path.png also writes a shaded map of the whole seabed.
var T

func run() -> void:
	for sd in [0, 7, 4242, 90210, 777777, 1337]:
		WorldGen.setup(sd); _layout(sd)
	WorldGen.setup(1337)
	_speed()
	if OS.has_environment("PP_MAP"): _map(OS.get_environment("PP_MAP"))
	Game.seed_ = 1337; Sim.reset(Vector3(0, -23.0, 0))
	await _terrain()
	await _ore()

func _layout(sd: int) -> void:
	var tag := "seed %d: " % sd
	T.near(WorldGen.height(0, 0), -24.0, 0.01, tag + "start depth")
	var flat := 0.0
	for i in 40: flat = maxf(flat, absf(WorldGen.height(cos(i) * 13.0, sin(i) * 13.0) + 24.0))
	T.check(flat < 0.35, tag + "start area is level (%.2f)" % flat)
	var seen := {}; var hi := -INF; var lo := INF
	for z in range(-480, 1890, 30):
		for x in range(-1080, 1090, 60):
			var h := WorldGen.height(x, z); hi = maxf(hi, h); lo = minf(lo, h); seen[WorldGen.biome(x, z)] = int(seen.get(WorldGen.biome(x, z), 0)) + 1
	T.check(seen.size() == 6, tag + "all six biomes exist %s" % seen)
	T.check(hi <= -8.0 and lo < -900.0 and lo > -1030.0, tag + "depth range %.0f .. %.0f" % [hi, lo])
	T.check(WorldGen.vents().size() >= 14, tag + "%d vents" % WorldGen.vents().size())
	for v in WorldGen.vents():
		var worst := 0.0
		for i in 8: worst = maxf(worst, absf(WorldGen.height(v.x + cos(i) * 4.5, v.z + sin(i) * 4.5) - v.y))
		if worst > 0.05 or absf(WorldGen.height(v.x, v.z) - v.y) > 0.01: T.check(false, tag + "vent shoulder is level (%.2f)" % worst)
	# the canyon leads down to the trench: never uphill much, never too steep, always below its rims
	var prev := WorldGen.height(WorldGen.canyon(130).x, 130); var up := 0.0; var steep := 0.0; var below := 0; var n := 0
	for z in range(140, 1400, 10):
		var c := WorldGen.canyon(z); var h := WorldGen.height(c.x, z)
		up = maxf(up, h - prev); steep = maxf(steep, prev - h); prev = h
		var rim := maxf(WorldGen.height(c.x + 150.0, z), WorldGen.height(c.x - 150.0, z))
		n += 1; below += int(rim > h + 8.0)
	T.check(up < 9.0 and steep < 26.0, tag + "canyon floor can be followed (up %.1f, down %.1f per 10 m)" % [up, steep])
	T.check(below > n * 0.8, tag + "canyon is a canyon (%d of %d)" % [below, n])
	T.check(WorldGen.height(WorldGen.canyon(1400).x, 1400) < -800.0, tag + "canyon reaches the trench")

func _speed() -> void:
	var t := Time.get_ticks_usec(); var s := 0.0
	for i in 20000: s += WorldGen.height(fmod(i * 7.31, 2000.0) - 1000.0, fmod(i * 3.17, 2300.0) - 450.0)
	var per := (Time.get_ticks_usec() - t) / 20000.0
	print("  height: %.2f us per call" % per); T.check(per < 25.0, "height() is fast")

func _map(path: String) -> void:
	var w := 800; var hh := 800; var img := Image.create(w, hh, false, Image.FORMAT_RGB8); var st := 3.0
	var bc := {&"shelf": Color(0.85, 0.78, 0.55), &"slope": Color(0.45, 0.6, 0.55), &"plain": Color(0.35, 0.42, 0.55), &"vents": Color(0.75, 0.4, 0.25), &"wall": Color(0.4, 0.35, 0.5), &"trench": Color(0.22, 0.25, 0.35)}
	var id := WorkerThreadPool.add_group_task(func(j: int) -> void:
		for i in w:
			var x := -1200.0 + i * st; var z := -500.0 + j * st; var h := WorldGen.height(x, z)
			var n := Vector3(h - WorldGen.height(x + st, z), st, h - WorldGen.height(x, z + st)).normalized()
			var c: Color = bc[WorldGen._biome_at(-h, x, z)] * (0.25 + 0.9 * maxf(0.0, n.dot(Vector3(-0.5, 0.7, -0.5).normalized())))
			if fposmod(-h, 100.0) < 2.0: c = c * 0.5
			img.set_pixel(i, j, c), hh, 5)
	WorkerThreadPool.wait_for_group_task_completion(id)
	for v in WorldGen.vents(): img.fill_rect(Rect2i(int((v.x + 1200) / st) - 2, int((v.z + 500) / st) - 2, 4, 4), Color.YELLOW)
	img.fill_rect(Rect2i(398, 165, 5, 5), Color.RED)
	img.save_png(path)

class World extends Node3D:                      ## stands in for the game scene so that Game.sys() works
	var sys := {}

func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Defs.L_TERRAIN))

func _terrain() -> void:
	var w := World.new(); add_child(w); Game.world = w
	var t0 := Time.get_ticks_msec()
	var t: Node3D = load("res://world/terrain.gd").new(); w.sys["terrain"] = t; w.add_child(t); t.start(true)
	print("  terrain ready in %d ms, %d colliders" % [Time.get_ticks_msec() - t0, t._bodies.size()])
	for k: int in t._shapes:                      # inside-out rocks would be invisible
		var a: Array = t._shapes[k].mesh[0].surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var vol := 0.0
		for i in range(0, ix.size(), 3): vol -= v[ix[i]].dot(v[ix[i + 1]].cross(v[ix[i + 2]])) / 6.0
		if k >= 0: T.check(vol > 0.02, "rock %d faces outwards (volume %.2f)" % [k, vol])
	for i in 4:
		var a: Array = t._stone_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var vol := 0.0
		for j in range(0, ix.size(), 3): vol -= v[ix[j]].dot(v[ix[j + 1]].cross(v[ix[j + 2]])) / 6.0
		T.check(vol > 0.0, "stone %d faces outwards (%.3f)" % [i, vol])
	await get_tree().physics_frame; await get_tree().physics_frame
	var worst := 0.0; var missing := 0
	for i in 60:
		var x := cos(i * 1.7) * (i * 0.6); var z := sin(i * 1.7) * (i * 0.6); var h := WorldGen.height(x, z); var r := _hit(Vector3(x, h + 60.0, z), Vector3(x, h - 20.0, z))
		if r.is_empty(): missing += 1
		elif r.position.y < h + 0.6: worst = maxf(worst, absf(r.position.y - h))
	T.check(missing == 0, "ground is solid round the start (%d holes)" % missing); T.check(worst < 0.12, "collider matches height() (off by %.3f)" % worst)
	# streaming: the main thread's share while a fast submarine crosses the shelf and dives down the canyon
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; t.set_process(false); var most := 0; var sum := 0; var over := 0
	for i in 420:
		var z := i * 0.8; cam.position = Vector3(WorldGen.canyon(z + 60.0).x * minf(1.0, i / 100.0), 0, z); cam.position.y = WorldGen.height(cam.position.x, z) + 8.0
		var u := Time.get_ticks_usec(); t._process(1.0 / 60.0); u = Time.get_ticks_usec() - u; most = maxi(most, u); sum += u; over += int(u > 6000)
		await get_tree().process_frame
	t.set_process(true); print("  streaming: %.2f ms mean, %.1f ms worst, %d of 420 frames over 6 ms" % [sum / 420000.0, most / 1000.0, over]); T.check(over < 12, "streaming does not stall"); cam.queue_free()
	# a far focus gets ground too, and gives it back
	var far := Node3D.new(); w.add_child(far); far.position = Vector3(420, WorldGen.height(420, 1500), 1500); t.add_collision_focus(far)
	for i in 40: await get_tree().physics_frame
	T.check(not _hit(far.position + Vector3.UP * 30, far.position + Vector3.DOWN * 10).is_empty(), "collision focus far away is solid"); T.check(t.is_solid_at(far.position), "is_solid_at")
	far.queue_free()
	for i in 30: await get_tree().physics_frame
	T.check(not t.is_solid_at(Vector3(420, 0, 1500)), "ground is released when the focus is gone")
	# a submarine keeps its own ground
	var sub := Sim.add_structure("sub", "Test", Transform3D(Basis.IDENTITY, Vector3(-300, WorldGen.height(-300, 200) + 6.0, 200)))
	for i in 40: await get_tree().physics_frame
	T.check(t.is_solid_at(sub.xform.origin), "ground under a submarine"); Sim.remove_structure(sub)
	# big rocks stop a diver, the base pushes them aside
	var f := {}; var fk := Vector2i.ZERO
	for x in range(-2, 2):
		for z in range(-2, 2):
			for q: Dictionary in WorldGen.formations(x, z):
				if q.kind == WorldGen.Form.ARCH or q.r < 1.0: continue
				if f.is_empty() or q.xf.origin.length() < f.xf.origin.length(): f = q; fk = Vector2i(x, z)
	var c: Vector3 = f.xf.origin
	var probe := Node3D.new(); w.add_child(probe); probe.position = c; t.add_collision_focus(probe)
	for i in 30: await get_tree().physics_frame
	var top := _hit(c + Vector3.UP * 20.0, c + Vector3.DOWN * 5.0)
	T.check(not top.is_empty() and top.position.y > WorldGen.height(c.x, c.z) + 0.2, "big rock has a collider")
	t.clear_area(c, 3.0)
	for i in 10: await get_tree().physics_frame
	top = _hit(c + Vector3.UP * 20.0, c + Vector3.DOWN * 5.0)
	T.check(not top.is_empty() and top.position.y < WorldGen.height(c.x, c.z) + 0.3, "cleared area has no rock"); probe.queue_free()
	# a long ledge counts by its own shape: its far end reaching into a cleared spot hides it, a spot past the end does not
	var ledge := {}
	for x in range(-6, 6): for z in range(1, 8):
		for q: Dictionary in WorldGen.formations(x, z): if q.kind == WorldGen.Form.LEDGE and q.r > float(ledge.get("r", 2.5)): ledge = q
	var lx: Transform3D = ledge.xf; var lb: AABB = t._shapes[WorldGen.Form.LEDGE].box; var had: int = t._clear.size()
	var tip := lx * Vector3(lb.end.x - 0.05, lb.get_center().y, lb.get_center().z); var past := lx * Vector3(lb.end.x + 0.35, lb.get_center().y, lb.get_center().z)
	t._clear.append(Vector4(tip.x, tip.y, tip.z, 0.6))
	T.check(t.is_occupied(Vector3.ZERO, 0.0, ledge) and tip.distance_to(lx.origin) > 0.6 + float(ledge.r) * 0.7, "a %.1f m ledge whose end pokes into a cleared spot is hidden (a sphere would miss it)" % float(ledge.r))
	t._clear[had] = Vector4(past.x, past.y, past.z, 0.6)
	T.check(not t.is_occupied(Vector3.ZERO, 0.0, ledge), "a spot just past the end of the ledge leaves it standing"); t._clear.resize(had)
	# the KESTREL cable: on the map, clear of the base, down the canyon floor, and no rock lies across it
	var near_home := INF; var off := 0.0; var across := 0; var seen := {}
	for z in range(int(WorldGen.CABLE_Z.x), int(WorldGen.CABLE_Z.y), 4):
		var cx := WorldGen.cable_x(z); near_home = minf(near_home, Vector2(cx, z).length())
		if z > 150: off = maxf(off, absf(cx - WorldGen.canyon(z).x))
		var tile := Vector2i(floori(cx / WorldGen.FORM_TILE), floori(z / WorldGen.FORM_TILE))
		if seen.has(tile): continue
		seen[tile] = true
		for q: Dictionary in WorldGen.formations(tile.x, tile.y):
			if not t._shapes.has(q.kind): continue
			var xf: Transform3D = q.xf; var box: AABB = t._shapes[q.kind].box
			for dz in range(-24, 25, 2):                                           # the cable line near this rock, in the rock's own frame
				var cz := xf.origin.z + dz; var p := xf.affine_inverse() * Vector3(WorldGen.cable_x(cz), WorldGen.height(WorldGen.cable_x(cz), cz) + 0.08, cz)
				if box.grow(-0.05).has_point(p): across += 1; break
	T.check(near_home > 60.0 and off < 6.0, "cable keeps %.0f m from the base and within %.1f m of the canyon floor" % [near_home, off])
	T.check(across == 0, "no rock lies across the cable (%d do)" % across)
	# rooms claim their space
	var cell := Vector3i(3, 0, 3)
	for d in Structure.DIRS: Sim.base.set_panel(Structure.face_key(cell, d), "hull")
	Sim.base.rebuild_compartments(); t._read_base()
	T.check(t.is_occupied(Sim.base.to_world(Structure.cell_center(cell)), 0.5) and not t.is_occupied(Vector3(-30, -24, -30), 0.5), "rocks keep out of rooms")

func _ore() -> void:
	var w: Node3D = Game.world
	var t0 := Time.get_ticks_msec()
	var f: Node3D = load("res://world/resource_field.gd").new(); w.sys["resources"] = f; w.add_child(f); f.start(true)
	print("  ore ready in %d ms" % (Time.get_ticks_msec() - t0))
	var count := {}
	for e in f.outcrops(Vector3(0, -24, 0), 110.0): count[e.item] = int(count.get(e.item, 0)) + 1
	print("  within 110 m of the start: ", count)
	for id in ["ore_iron", "ore_copper", "quartz_sand", "coral_lime"]: T.check(int(count.get(id, 0)) >= 4, "%s near the start" % id)
	T.check(f.outcrops(Vector3(0, -24, 0), 18.0).is_empty(), "building ground is free of ore")
	for q: Array in [[&"slope", "ore_titanium"], [&"vents", "sulfide_chunk"], [&"wall", "ore_uranium"], [&"trench", "nodule"], [&"plain", "lithium_clay"]]:
		var spot := Vector3.INF
		for i in 4000:
			var x := fmod(i * 137.7, 1900.0) - 950.0; var z := fmod(i * 61.3, 1500.0) + 150.0
			if WorldGen.biome(x, z) == q[0] and (q[0] != &"vents" or not WorldGen.vents().is_empty()): spot = Vector3(x, WorldGen.height(x, z), z); break
		T.check(not f.nearest(spot, 160.0, q[1]).is_empty(), "%s grows on the %s" % [q[1], q[0]])
	# mining
	var e: Dictionary = f.nearest(Vector3(0, -24, 0), 60.0, "ore_iron"); var n: Node = e.node
	T.check(n != null and n.collision_layer == Defs.L_RESOURCE, "near outcrop is a node on L_RESOURCE")
	var got := 0; var time := 0.0; var had: int = e.left
	while got < 2 and time < 20.0: time += 0.1; got += int(n.mine(0.1).get("ore_iron", 0))
	T.near(time, 4.0, 0.25, "two pieces of iron take about four seconds")
	T.check(n.interact_info(null).lines[0].begins_with(str(had - 2)), "prompt counts down"); T.check(n.scan_info().id == "ore_iron", "scan_info")
	while got < had and time < 60.0: time += 0.1; got += int(n.mine(0.1).get("ore_iron", 0))
	T.check(got == had and n.mine(5.0).is_empty(), "an outcrop ends")
	T.check(f.nearest(e.pos, 0.5, "ore_iron").is_empty(), "spent outcrop is not offered again")
	# saved, restored, regrown
	var data := {}; f._save(data); var second := load("res://world/resource_field.gd").new() as Node3D; w.add_child(second); second._load(bytes_to_var(var_to_bytes(data)))
	T.check(second.nearest(e.pos, 0.5, "ore_iron").is_empty() and not second.outcrops(e.pos, 60.0).is_empty(), "mined state survives a save"); second.queue_free()
	Sim.time += 3.0 * Defs.DAY_LENGTH; for k in f._live.keys(): for m in f._live[k]: if is_instance_valid(m): m.queue_free()
	f._live.clear(); f._select(); while not f._wanted.is_empty(): f._grow(f._wanted.pop_front())
	T.check(not f.nearest(e.pos, 0.5, "ore_iron").is_empty(), "it grows back after some days"); Sim.time = 0.0
	for sd in [1337, 7, 90210, 4242]: _gather(f, sd)
	WorldGen.setup(1337); Game.seed_ = 1337
	w.queue_free(); await get_tree().process_frame; Game.world = null

## A plain diver collects what a first five-cell annex costs: 22 plates of hull, two of them windows, wire and a scrubber's worth of parts.
func _gather(f: Node3D, sd: int) -> void:
	WorldGen.setup(sd); Game.seed_ = sd; f._data.clear(); f._state.clear(); f._rich.seed = sd + 101
	var need := {"ore_iron": 48, "ore_copper": 9, "quartz_sand": 6, "coral_lime": 4}; var left := {}
	for e in f.outcrops(Vector3(0, -24, 0), 260.0): left[e.pos] = e
	var pos := Vector3(0, -24, 0); var clock := 0.0; var out := 0.0; var reach := 0.0; var trips := 1
	var known := {}; var rng := RandomNumberGenerator.new(); rng.seed = sd; var goal := pos
	while need.values().any(func(v: int) -> bool: return v > 0) and not left.is_empty() and clock < 7200.0:
		var best: Variant = null; var bd := INF
		for p: Vector3 in left:
			if p.distance_to(pos) < 26.0: known[p] = true                      # what shows through the haze
			if known.has(p) and int(need.get(left[p].item, 0)) > 0 and p.distance_to(pos) < bd: bd = p.distance_to(pos); best = p
		if best == null:                                                          # nothing useful in sight: swim on, stay within 110 m
			while Vector2(goal.x - pos.x, goal.z - pos.z).length() < 20.0: var a := rng.randf() * TAU; goal = Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 120.0
			pos += (Vector3(goal.x - pos.x, 0, goal.z - pos.z)).normalized() * 18.0; pos.y = WorldGen.height(pos.x, pos.z); clock += 18.0 / 2.3; out += 18.0 / 2.3
			continue
		var e: Dictionary = left[best]; left.erase(best); reach = maxf(reach, Vector2(e.pos.x, e.pos.z).length())
		# 2.3 m/s, half as far again because nobody swims straight in haze, a few seconds to look round, cutting at 85 %
		var spent := bd * 1.5 / 2.3 + 6.0 + int(e.left) * float(preload("res://world/ore_node.gd").DEF[e.item].hard) / 0.85
		clock += spent; out += spent; need[e.item] -= int(e.left); pos = e.pos
		if out > 270.0: var home := pos.distance_to(Vector3(0, -24, 0)) * 1.2 / 2.3 + 50.0; clock += home; out = 0.0; pos = Vector3(0, -24, 0); trips += 1
	var short := need.values().filter(func(v: int) -> bool: return v > 0)
	print("  seed %d: annex gathered in %.1f min, %d dives, out to %d m" % [sd, clock / 60.0, trips, reach])
	T.check(short.is_empty() and clock > 480.0 and clock < 1140.0, "seed %d: first annex is 8 to 19 minutes of perfect work (%.1f)" % [sd, clock / 60.0])
