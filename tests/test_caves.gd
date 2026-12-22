extends Node
## Caves: the plan is the same every time, the ways in are open in the colliders and shut beside them, a real diver swims down
## the Sink into a gallery and back, the pockets are breathable or deadly as designed, every place pays, and all of it is saved.
var T
class Stage extends Node3D:
	var sys := {}
var stage: Stage
var caves: Node
var terrain: Node
var p: Player

func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func _hit(a: Vector3, b: Vector3) -> Dictionary:
	return stage.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Defs.L_TERRAIN))
func _face(dir: Vector3) -> void:
	dir = dir.normalized()
	if Vector2(dir.x, dir.z).length() > 0.05: p.rotation.y = atan2(-dir.x, -dir.z)
	p.set("_pitch", asin(clampf(dir.y, -1.0, 1.0)))
## Puts the diver somewhere and waits for the ground and the rock there.
func _go(at: Vector3) -> void:
	p.teleport(at); p.velocity = Vector3.ZERO
	caves.warm(at, 30.0)
	for i in 90:
		await _ticks(1)
		p.global_position = at; p.velocity = Vector3.ZERO
## Swims with the forward key to each point in turn. Returns how many it reached.
func _swim(way: Array, each := 900) -> int:
	var n := 0
	Input.action_press("move_forward")
	for q: Vector3 in way:
		var ok := false
		for i in each:
			_face(q - p.eye_pos()); await _ticks(1)
			if p.global_position.distance_to(q) < 1.6: ok = true; break
		if not ok: print("  stuck at %s on the way to %s (void %.2f)" % [p.global_position, q, WorldGen.cave_void(p.global_position)]); break
		n += 1
	Input.action_release("move_forward")
	return n

func _plan() -> void:
	WorldGen.setup(1337)
	var a := var_to_str(WorldGen.caves()); var va := WorldGen.cave_void_count()
	WorldGen.setup(4242)
	T.check(var_to_str(WorldGen.caves()) != a, "another seed, other caves")
	for id: String in ["sink", "tubes", "fissure"]:
		var o := WorldGen.cave(id)
		T.check(not o.is_empty() and WorldGen.cave_void((o.pos as Vector3) + Vector3(0, -2.0, 0)) < 1.5, "seed 4242: the %s opens at its mouth" % id)
	WorldGen.setup(1337)
	T.check(var_to_str(WorldGen.caves()) == a and WorldGen.cave_void_count() == va, "the same seed gives the same caves")
	var sink := WorldGen.cave("sink"); var tubes := WorldGen.cave("tubes"); var fis := WorldGen.cave("fissure")
	T.near(sink.pos.y, -35.0, 5.0, "the Sink's rim depth")
	T.check(WorldGen.cave_floor((sink.pos as Vector3) + Vector3(0, -3, 0), 90.0) < -78.0, "the shaft goes down to about 90 m")
	T.check(Vector2(sink.pos.x, sink.pos.z).length() < 340.0, "the Sink is a swim from home")
	T.check(tubes.pos.y < -200.0 and tubes.pos.y > -330.0, "the tubes open in the vent field's depths (%.0f)" % tubes.pos.y)
	T.check(fis.pos.y < -400.0 and fis.pos.y > -500.0 and (fis.mouths[1] as Vector3).y < -600.0, "the Fissure runs from about 440 m to 640 m")
	for s: Dictionary in WorldGen.caves():
		for c: Dictionary in s.chambers: T.check(WorldGen.cave_void(c.pos) < 0.0, "%s: %s is a void" % [s.id, c.name])
		for i in range(1, (s.route as PackedVector3Array).size()):               # the way in to the cache is one open passage
			var a0: Vector3 = s.route[i]
			T.check(WorldGen.cave_void(a0) < 0.6 or a0.y > WorldGen.height(a0.x, a0.z) - 1.0, "%s: route point %d is in the cave" % [s.id, i])
		T.check(_reaches(s, s.spots.get("cache", s.spots.get("case"))), "%s: a diver fits all the way to its cache" % s.id)
	T.check(_reaches(sink, sink.spots.dome) and _reaches(sink, sink.spots.bell) and _reaches(sink, sink.ore[2]), "the Sink: a diver fits to the dome, the bell and the crystal room")
	T.check(_reaches(fis, fis.mouths[1] - Vector3(0, 0.5, 0)), "the Fissure goes right through")

## Flood fill on a 0.6 m grid through water at least 0.45 m from rock: is there a way from the mouth to a point?
func _reaches(s: Dictionary, goal: Vector3) -> bool:
	const G := 0.6
	var o: Vector3 = s.pos; var want := Vector3i(((goal - o) / G).round())
	var open: Array[Vector3i] = []; var seen := {}
	for x in range(-6, 7): for y in range(-6, 3): for z in range(-6, 7): 
		var c := Vector3i(x, y, z); var q := o + Vector3(c) * G
		if WorldGen.cave_void(q) < -0.45: open.append(c); seen[c] = true
	# nearest to the goal first: buckets by distance keep it quick
	var heap := {}; var best := 1 << 30; var got := 1 << 30; var got_at := Vector3i.ZERO
	for c in open:
		var d := int(Vector3(c - want).length()); (heap.get_or_add(d, []) as Array).append(c); best = mini(best, d)
	var n := 0
	while not heap.is_empty() and n < 200000:
		while not heap.has(best): best += 1
		var l: Array = heap[best]; var c: Vector3i = l.pop_back()
		if l.is_empty(): heap.erase(best)
		n += 1
		if best < got: got = best; got_at = c
		if best <= 3: return true
		for e: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
			var q := c + e
			if seen.has(q): continue
			seen[q] = true
			var at := o + Vector3(q) * G
			if WorldGen.cave_void(at) > -0.45:                                 # rock, or open sea: that only counts close to either end
				var y := at.y - WorldGen.height(at.x, at.z)
				if y < 0.45 or y > 6.0 or (at.distance_to(o) > 15.0 and at.distance_to(goal) > 15.0): continue
			var d := int(Vector3(q - want).length()); (heap.get_or_add(d, []) as Array).append(q); best = mini(best, d)
	print("  gave up after %d cells, %d cells short of %s" % [n, got, goal])
	print("  nearest at %s, %s" % [o + Vector3(got_at) * G, WorldGen.cave_info(o + Vector3(got_at) * G)])
	return false

func _doors() -> void:
	for id: String in ["sink", "tubes", "fissure"]:
		var s := WorldGen.cave(id); var into: Vector3 = (s.spots as Dictionary).get("into", Vector3.DOWN)
		var m: Vector3 = s.pos; var way := Vector3.DOWN if id == "sink" else into
		await _go(m - way * 7.0 + Vector3(0, 1.0 if id != "sink" else 0.0, 0))
		var from := m - way * 6.0 + Vector3(0, 0.0 if id == "sink" else 1.0, 0)
		var deep := m + way * (12.0 if id == "sink" else 5.0) + (Vector3.ZERO if id == "sink" else Vector3(0, -1.5, 0))
		var h := _hit(from, deep)
		T.check(h.is_empty(), "%s: the way in is open in the colliders %s" % [id, h.get("position", "")])
		var beside := Vector3(m.x, 0, m.z) + (into.cross(Vector3.UP).normalized() if id != "sink" else Vector3.RIGHT) * 17.0
		var y := WorldGen.height(beside.x, beside.z)
		h = _hit(Vector3(beside.x, y + 6.0, beside.z), Vector3(beside.x, y - 3.0, beside.z))
		T.check(not h.is_empty() and absf((h.position as Vector3).y - y) < 0.6, "%s: the seabed beside it is solid" % id)
	# no gap between the seabed's collider and the rock's round the Sink's rim: rays on a ring all land
	var c: Vector3 = WorldGen.cave("sink").pos
	await _go(c + Vector3(0, 5, 0))
	var missed := 0; var rays := 0
	for r: float in [9.0, 9.5, 10.0, 10.5, 11.0, 11.5, 12.0, 14.0]:
		for i in 24:
			var q := c + Vector3(cos(i * TAU / 24.0) * r, 0, sin(i * TAU / 24.0) * r)
			if WorldGen.cave_void(Vector3(q.x, WorldGen.height(q.x, q.z), q.z)) < 0.15: continue      # over the shaft
			rays += 1
			if _hit(q + Vector3(0, 6, 0), q + Vector3(0, -30, 0)).is_empty(): missed += 1
	T.check(missed == 0 and rays > 60, "no gaps in the rock round the rim (%d of %d rays fell through)" % [missed, rays])
	# the rock is one closed skin: every face's front looks into the water
	var wrong := 0; var seen := 0; var M := preload("res://world/caves/cave_mesher.gd")
	for at: Vector3 in [c + Vector3(6, -20, 3), WorldGen.cave("tubes").spots.case, WorldGen.cave("fissure").spots.marker]:
		var w: Array = M.build(Vector3i((at / M.SIZE).floor())).walls
		if w.is_empty(): continue
		var v: PackedVector3Array = w[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = w[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = w[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			seen += 1
			if (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]]).normalized().dot((nn[ix[t]] + nn[ix[t + 1]] + nn[ix[t + 2]]).normalized()) < -0.35: wrong += 1
	T.check(seen > 3000 and wrong * 500 < seen, "no holes in the walls (%d of %d faces look into the rock)" % [wrong, seen])
	# walls line up with the plan
	var off := 0.0; var n := 0
	for i in 24:
		var a := c + Vector3(0, -14, 0); var d := Vector3(cos(i * 0.26), 0, sin(i * 0.26))
		var h := _hit(a, a + d * 40.0)
		if not h.is_empty(): off = maxf(off, absf(WorldGen.cave_void(h.position))); n += 1
	T.check(n >= 18 and off < 0.7, "the collider follows the planned walls (%d hits, %.2f m off at most)" % [n, off])

func _dive() -> void:
	var s := WorldGen.cave("sink"); var r: PackedVector3Array = s.route; var c: Vector3 = s.pos
	await _go(c + Vector3(0, 4, 0))
	T.check(not caves.inside(p.eye_pos()), "above the Sink is not inside")
	var way: Array = [c + Vector3(0, -4, 0), c + Vector3(0, -12, 0), r[4], r[5], r[6]]
	var got := await _swim(way)
	T.check(got == way.size(), "swims down the shaft into the gallery (%d of %d)" % [got, way.size()])
	T.check(p.global_position.y < WorldGen.height(p.global_position.x, p.global_position.z) - 8.0, "well under the seabed at %s" % p.global_position)
	T.check(caves.inside(p.eye_pos()), "inside() says so")
	T.check(caves.is_found("sink"), "the Sink is found by going in")
	var at := p.global_position; await _ticks(60)
	T.check(p.global_position.distance_to(at) < 2.5, "nothing lifts the diver out of the cave")
	way.reverse(); way.append(c + Vector3(0, 3, 0))
	got = await _swim(way.slice(1))
	T.check(got == way.size() - 1, "and swims back out (%d of %d)" % [got, way.size() - 1])
	await _ticks(10)
	T.check(p.global_position.y > WorldGen.height(p.global_position.x, p.global_position.z) - 4.0, "out over the rim")

func _pockets() -> void:
	var dome: AirPocket = caves.pocket("sink:dome"); var bell: AirPocket = caves.pocket("sink:bell"); var gas: AirPocket = caves.pocket("tubes:gas")
	T.check(dome != null and bell != null and gas != null, "three pockets")
	if dome == null or bell == null or gas == null: return
	for q: AirPocket in [dome, bell, gas]:
		var top := Vector3(q.centre.x, q.surface_y() + 0.3, q.centre.z)
		var m := Sim.sample(top)
		T.check(m.comp == q and not m.wet, "%s: dry above its waterline" % q.name)
		T.check(WorldGen.cave_void(top) < 0.0 and Sim.sample(top - Vector3(0, 1.0, 0)).wet, "%s: it is in the cave, wet below" % q.name)
	T.check(bell.partial(Defs.Gas.O2) > 16.0 and bell.partial(Defs.Gas.O2) < 160.0 and bell.partial(Defs.Gas.CO2) < 1.5, "the bell is good air (O2 %.0f kPa, CO2 %.2f)" % [bell.partial(Defs.Gas.O2), bell.partial(Defs.Gas.CO2)])
	T.near(dome.mix.fraction(Defs.Gas.O2), 0.15, 0.01, "the dome's oxygen"); T.near(dome.mix.fraction(Defs.Gas.CO2), 0.04, 0.006, "the dome's CO2")
	T.check(gas.partial(Defs.Gas.O2) < 0.1 and gas.mix.fraction(Defs.Gas.H2) > 0.15 and gas.mix.fraction(Defs.Gas.CO2) > 0.25, "vent gas has no oxygen")
	T.check(caves.gas_line(gas)[1] == "bad" and caves.gas_line(dome)[1] == "warn" and caves.gas_line(bell)[1] == "good", "each is called out for what it is")
	for i in 400: Sim.step(0.5); caves._keep_pockets(0.5)
	T.near(dome.mix.fraction(Defs.Gas.CO2), 0.04, 0.012, "the dome is still stale after a while"); T.near(gas.mix.fraction(Defs.Gas.CO2), 0.3, 0.05, "and the vent gas still foul")
	T.check(bell.partial(Defs.Gas.CO2) < 1.5 and bell.surface_y() < bell.roof_y - 0.8, "the bell keeps its air")

func _things() -> void:
	for id: String in ["calcite_spar", "rare_earth"]: T.check(Registry.items.has(id), "item %s" % id)
	for id: String in ["flare", "battery_cell", "soda_lime", "o2_ampoule", "medkit", "data_tape"]: T.check(Registry.items.has(id), "cache item %s exists" % id)
	for id: String in preload("res://data/recipes/caves.gd").data():
		var r: Dictionary = preload("res://data/recipes/caves.gd").data()[id]
		for i: String in (r["in"] as Dictionary).keys() + (r.out as Dictionary).keys(): T.check(Registry.items.has(i), "recipe %s: %s exists" % [id, i])
	var logs: Dictionary = preload("res://data/logs/caves.gd").data()
	var want := {"remains": "bp_scooter", "sink_cache": "bp_rebreather", "tubes_case": "bp_thermal", "fissure_cache": "bp_hardsuit"}
	var ore := {"calcite_spar": 0, "rare_earth": 0}; var crystal: Node = null
	var props: Node = caves.get_node("props")
	for n in props.get_children():
		if "item" in n: ore[n.item] += int(n.total); crystal = n if crystal == null else crystal
		if n is Node3D and n.has_method("interact"):
			var at := (n as Node3D).global_transform * Vector3(0, 0.3, 0)
			T.check(WorldGen.cave_void(at) < 0.35 or at.y > WorldGen.height(at.x, at.z) - 0.1, "%s is in the water, not in rock (%.2f)" % [n.name, WorldGen.cave_void(at)])
	T.check(ore.calcite_spar >= 12 and ore.rare_earth >= 10, "enough crystals for the gear made of them: %s" % ore)
	Game.known = {}
	for key: String in want:
		var n := props.get_node_or_null(key)
		T.check(n != null, "%s is there" % key)
		if n == null: continue
		var i: Dictionary = n.interact_info(p)
		T.check(i.title != "" and not (i.actions as Array).is_empty(), "%s says what it is" % key)
		n.interact(p, "interact")
		T.check(Game.known.has(want[key]), "%s gives %s" % [key, want[key]])
		T.check(n.taken(), "%s is taken once" % key)
		if "log_id" in n: T.check(logs.has(n.log_id), "its log exists")
	if crystal:
		var had: int = p.inventory.count(crystal.item); crystal.interact(p, "interact")
		T.check(p.inventory.count(crystal.item) == had + 1 and crystal.left == crystal.total - 1, "a piece of %s comes loose by hand" % crystal.item)

func _api() -> void:
	var l: Array = caves.list()
	T.check(l.size() == 3, "three places")
	for e: Dictionary in l:
		for k: String in ["id", "name", "kind", "pos", "radius", "found", "heard"]: T.check(e.has(k), "list entry has %s" % k)
	caves._found.clear(); caves._heard.clear()
	T.check(caves.list()[1].name == "Unknown echo", "unfound names stay unknown")
	caves.hear("tubes"); T.check(caves.list()[1].heard and caves.list()[1].name == "The lava tubes", "heard of: named, on the map")
	var seen: Array = []; var f := func(id: String) -> void: seen.append(id)
	Events.discovered.connect(f); caves.discover("sink"); caves.discover("sink"); Events.discovered.disconnect(f)
	T.check(seen.count("sink") == 1 and caves.list()[0].found, "discovered once")
	var dome: Vector3 = WorldGen.cave("sink").spots.dome
	var near: Array = caves.chambers_near(dome, 5.0)
	T.check(near.any(func(c: Dictionary) -> bool: return c.name == "dome" and c.kind == "karst" and c.roof_y > c.floor_y), "chambers_near finds the dome")
	T.check(caves.chambers_near(Vector3(0, -20, 0), 10.0).is_empty(), "and none at home")
	T.check(caves.inside(dome) and not caves.inside(Vector3(0, -20, 0)) and not caves.inside(dome - Vector3(0, 60, 0)), "inside() is right in the dome, at home and in solid rock")
	var t0 := Time.get_ticks_usec()
	for i in 2000: caves.inside(dome + Vector3(sin(i), 0, cos(i * 1.7)) * 3.0)
	var us := (Time.get_ticks_usec() - t0) / 2000.0
	print("  inside(): %.1f us a call" % us); T.check(us < 120.0, "inside() is quick")
	var fi := WorldGen.cave("fissure"); var a: Vector3 = (fi.route as PackedVector3Array)[5].lerp((fi.route as PackedVector3Array)[6], 0.5)
	T.check(caves.current_at(a).length() > 0.4, "the current runs hard through the Fissure's squeeze (%.2f m/s)" % caves.current_at(a).length())

func _save() -> void:
	var dome: AirPocket = caves.pocket("sink:dome")
	dome.mix.n[Defs.Gas.O2] *= 0.5; dome.step(0.1)
	var o2: float = dome.mix.n[Defs.Gas.O2]
	caves.hear("fissure"); caves.ore_taken("sink_ore_0", 1)
	var data := {}; Events.game_saving.emit(data)
	var back: Dictionary = bytes_to_var(var_to_bytes(data.caves)); T.check(back.size() >= 5, "saves plain data")
	caves.start(true); T.check(caves.list().all(func(e: Dictionary) -> bool: return not e.found and not e.heard) and not caves.is_taken("sink_cache"), "a new game starts clean")
	T.check(absf(caves.pocket("sink:dome").mix.n[Defs.Gas.O2] - o2) > 1.0, "with fresh pockets")
	Events.game_loading.emit({"caves": back})
	T.check(caves.is_found("sink") and caves.list()[2].heard and caves.is_taken("sink_cache") and caves.ore_left("sink_ore_0", 4) == 1, "found, heard, taken and ore come back")
	T.near(caves.pocket("sink:dome").mix.n[Defs.Gas.O2], o2, 0.01, "and the gas in the dome")
	Events.game_loading.emit({}); T.check(not caves.is_found("sink"), "a save from before the caves loads")

func _cost() -> void:
	await _go((WorldGen.cave("sink").spots.dome as Vector3) + Vector3(0, -1, 0))
	await _ticks(60)
	var s: Dictionary = caves.stats()
	print("  streaming %.0f us a frame, %d chunks, %d colliders" % [s.usec, s.chunks, s.bodies])
	T.check(s.usec < 1500.0 and s.chunks < 130, "streaming stays in its budget")

func run() -> void:
	_plan()
	Game.seed_ = 1337; Sim.running = false; Sim.reset(Vector3(0, -200, -400)); Game.creative = false; Game.known = {}
	stage = Stage.new(); add_child(stage); Game.world = stage
	terrain = load("res://world/terrain.gd").new(); stage.sys["terrain"] = terrain; stage.add_child(terrain)
	caves = load("res://world/caves/caves.gd").new(); stage.sys["caves"] = caves; stage.add_child(caves)
	for n: Node in [terrain, caves]: if n.has_method("start"): n.start(true)
	p = Player.new(); stage.add_child(p); Game.player = p; p.start(true); p.suit.helmet = true
	Engine.physics_ticks_per_second = 60
	await _doors(); await _dive(); _pockets(); _things(); _api(); _save(); await _cost()
	Game.player = null; Game.world = null; Game.known = {}; Sim.running = false
	stage.queue_free(); await _ticks(2)
