extends Node3D
## Flora and fauna without a picture: placement, harvest, saving, caps, the rules of the hunters, and what it costs per frame.
var T
const Flora := preload("res://world/flora.gd")
const Fauna := preload("res://world/fauna.gd")
const Plants := preload("res://world/creatures/plant_models.gd")
const Models := preload("res://world/creatures/animal_models.gd")

## Stands in for the diver.
class Diver extends CharacterBody3D:
	var medium := Medium.new(); var noise := 0.05; var lamp_on := false; var aboard: Structure = null; var dead := false
	var facing := Vector3.FORWARD; var hurts: Array = []; var got := {}
	func eye_pos() -> Vector3: return global_position + Vector3.UP * 0.7
	func look_dir() -> Vector3: return facing
	func hurt(n: float, cause: String) -> void: hurts.append([n, cause])
	func give(id: String, n := 1, _m := {}) -> int: got[id] = got.get(id, 0) + n; return 0

## Stands in for the game scene, so that Game.sys("subs") finds a boat.
class World extends Node3D:
	var sys := {}
class Subs extends Node:
	var boats: Array = []
	func list() -> Array: return boats

var cam: Camera3D
var diver: Diver
var said: Array = []

func _place(p: Vector3) -> void: diver.global_position = p; cam.global_position = p + Vector3.UP * 0.7; diver.velocity = Vector3.ZERO; diver.hurts.clear(); diver.noise = 0.05; diver.lamp_on = false
func _over(x: float, z: float, up := 2.0) -> Vector3: return Vector3(x, WorldGen.height(x, z) + up, z)
func _run(f: Node, seconds: float, each := Callable()) -> void:            # faster than real time
	for i in int(seconds * 60.0):
		Sim.time += 1.0 / 60.0; f._physics_process(1.0 / 60.0)
		if each.is_valid() and each.call(): return
func _at_depth(want: float) -> Vector3:
	for z in range(0, 1890, 12):
		if -WorldGen.height(120.0, z) >= want: return _over(120.0, z)
	return _over(120.0, 1880)
func _box(s: Structure, size: Vector3i) -> void:
	for x in size.x: for y in size.y: for z in size.z:
		var c := Vector3i(x, y, z)
		for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.z < 0 or n.x >= size.x or n.y >= size.y or n.z >= size.z: s.set_panel(Structure.face_key(c, d), "hull_syn")
	s.rebuild_compartments()

func run() -> void:
	Game.seed_ = 1337; Game.world = null; Game.ui = null; Game.env = null; Game.creative = false; Game.difficulty = "standard"; Sim.running = false; WorldGen.setup(1337); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	Events.toast.connect(func(t: String, _k: String) -> void: said.append(t))
	cam = Camera3D.new(); add_child(cam); cam.current = true; diver = Diver.new(); add_child(diver); Game.player = diver; Game.state = Game.State.PLAYING
	_models(); await _flora(); await _fauna(); await _hunters(); await _light()
	Game.player = null; Sim.reset()

func _models() -> void:
	for id: String in Fauna.INFO:
		var d := Models.get_model(id); T.check(d.mesh.get_surface_count() == 1 and d.tris > 100 and d.tris < 36000, id + " model is one surface and not too heavy: %d" % d.tris)
		var a: Array = d.mesh.surface_get_arrays(0); var out := 0; var side := 0; var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var bad := 0
		for i in v.size():
			if not v[i].is_finite() or not n[i].is_finite(): bad += 1
		if id in ["bass", "courser", "harker", "tenant", "drover", "ray"]:              # the body loft comes first: its normals must point away from the spine
			for i in 600:
				if absf(n[i].x) > 0.5 and absf(v[i].x) > 0.01: side += 1; out += 1 if n[i].x * v[i].x > 0.0 else 0
			T.check(side > 20 and out == side, id + " skin faces outwards: %d of %d" % [out, side])
		T.check(bad == 0, id + " mesh is finite")
	for id: String in Plants.INFO: var d := Plants.get_plant(id); T.check(d.tris > 40 and d.tris < 7000, id + " plant builds")

func _flora() -> void:
	_place(_over(0, 0)); var f := Flora.new(); add_child(f); f.start(true); f.set_process(false)
	var kelp := {}; var near_base := 0; var total := 0
	for x in range(-9, 10): for z in range(-6, 9):
		var a: Dictionary = f._lay_out(Vector3i(0, x, z))
		for id: String in a:
			total += a[id].n; kelp[id] = kelp.get(id, 0) + a[id].n
			for i: int in a[id].n:
				var p: Vector3 = a[id].pos[i]; if Vector2(p.x, p.z).length() < Flora.BASE_CLEAR: near_base += 1
	print("  plants around the start: ", kelp)
	T.check(kelp.get("kelp", 0) > 60, "kelp forests near the start: %d" % kelp.get("kelp", 0)); T.check(near_base == 0, "building ground is clear"); T.check(kelp.size() >= 7, "a varied reef: %d kinds" % kelp.size())
	var one: Dictionary = f._lay_out(Vector3i(0, 2, 2)); var two: Dictionary = f._lay_out(Vector3i(0, 2, 2)); T.check(one.hash() == two.hash(), "placement is deterministic")
	var worms := 0; var v: Vector3 = WorldGen.vents()[0]
	for x in range(-1, 2): for z in range(-1, 2): worms += int((f._lay_out(Vector3i(0, floori(v.x / 24.0) + x, floori(v.z / 24.0) + z)) as Dictionary).get("worms", {"n": 0}).n)
	T.check(worms > 6, "worms crowd round a vent: %d" % worms)
	var deep := {}
	for x in range(-3, 4): for z in range(62, 72): for id: String in f._lay_out(Vector3i(0, x, z)): deep[id] = true
	T.check(deep.has("stalk") and not deep.has("kelp"), "the trench has its own growth: " + str(deep.keys()))
	# cutting
	var spot: Dictionary = {}
	for r in range(30, 200, 20):
		for a in 12:
			_place(_over(cos(a * 0.52) * r, sin(a * 0.52) * r)); f._eye = cam.global_position; f._select()
			for i in 40:
				f._pump(); for t: int in f._jobs.values(): WorkerThreadPool.wait_for_task_completion(t)
				f._jobs.clear(); f._commit(1 << 30); if f._queue.is_empty(): break
			spot = f.nearest(diver.global_position, 40.0)
			if not spot.is_empty(): break
		if not spot.is_empty(): break
	T.check(not spot.is_empty(), "kelp can be found")
	_place((spot.pos as Vector3) + Vector3(1.0, 1.0, 0)); f._visitor = diver.global_position; f._place_bodies()
	var b: Node = null
	for q in f._bodies: if q.used and q.collision_layer == Defs.L_RESOURCE and (b == null or q.global_position.distance_to(spot.pos) < b.global_position.distance_to(spot.pos)): b = q
	T.check(b != null, "kelp within reach has a collider")
	if b:
		var units: int = b._left(); T.check(units > 0 and not b.interact_info(diver).is_empty() and "kelp" in str(b.scan_info().title).to_lower(), "kelp can be picked and scanned")
		b.interact(diver, "interact"); T.check(diver.got.get("kelp_fiber", 0) == 2, "picking gives fibre"); var sum := 2
		for i in 60:
			var got: Dictionary = b.mine(0.1); sum += int(got.get("kelp_fiber", 0))
		T.check(sum == units, "cutting takes exactly what was there: %d of %d" % [sum, units]); T.check(b.mine(5.0).is_empty(), "a stump gives nothing")
		var save := {}; f._save(save); T.check(save.flora.cut.size() == 1, "the cut is saved"); f._cut = {}; f._load(save); var k: Vector4i = f._cut.keys()[0]; var id: String = f._ids[k.z]
		T.check(f.units_left(Vector3i(0, k.x, k.y), id, k.w) == 0, "still cut after loading"); var t0 := Sim.time; Sim.time += Flora.REGROW * 0.5; T.near(f.growth(Vector3i(0, k.x, k.y), id, k.w), 0.5, 0.02, "half grown after a day")
		Sim.time += Flora.REGROW; f._regrow(); T.check(f._cut.is_empty(), "grown back after two days"); Sim.time = t0
	# nothing grows inside a hull: a boat settles in the kelp, then leaves
	if not spot.is_empty():
		var kp: Vector3 = spot.pos; var sub := Sim.add_structure("sub", "Sub", Transform3D(Basis(Vector3.UP, 0.4), kp + Vector3(-2.5, 0.6, -3.0))); _box(sub, Vector3i(2, 2, 3))
		f._refresh_cover(); var poke := _poking(f, sub)
		T.check(poke.hidden > 0 and poke.shown == 0, "no plant shows inside a boat's cabin: %d hidden, %d showing" % [poke.hidden, poke.shown])
		var base_poke := _poking(f, Sim.base); T.check(base_poke.shown == 0, "nor inside the base: %d" % base_poke.shown)
		sub.xform.origin += Vector3(80, 0, 0); f._follow_boats(); var after := _poking(f, sub)
		var back := 0
		for p: Flora.Patch in f._patches.values():
			for id: String in p.kinds:
				var e: Dictionary = p.kinds[id]
				for i: int in e.n:
					if (e.pos[i] as Vector3).distance_to(kp) < 3.0 and e.buf[i * Flora.FLOATS + 14] > 0.5: back += 1
		T.check(back > 0 and after.shown == 0, "it stands up again when the boat moves on: %d" % back)
		Sim.remove_structure(sub); f._refresh_cover()
	f.set_process(true)
	for i in 5: await get_tree().process_frame
	f.queue_free(); await get_tree().process_frame

## Plants whose stem runs through a room of `s`: how many are hidden and how many still show.
func _poking(f: Node, s: Structure) -> Dictionary:
	var out := {"hidden": 0, "shown": 0}
	for p: Flora.Patch in f._patches.values():
		for id: String in p.kinds:
			var e: Dictionary = p.kinds[id]
			for i: int in e.n:
				var pos: Vector3 = e.pos[i]; var inside := false
				for k in 16:
					var w := pos + Vector3.UP * minf(e.h[i], 8.0) * k / 15.0
					if s.cell_comp.has(Structure.cell_of(s.to_local(w))): inside = true; break
				if inside: out["hidden" if e.buf[i * Flora.FLOATS + 14] <= 0.0 else "shown"] += 1
	return out

func _fauna() -> void:
	Sim.time = 10.0; _place(_over(14, 10)); var f := Fauna.new(); add_child(f); f.start(true); f.set_physics_process(false)
	T.check(f.creatures.size() >= 10, "the reef is alive at once: %d" % f.creatures.size())
	var under := 0; var most := 0; var bad := {"threat": 0};
	_run(f, 150.0, func() -> bool:
		if not f.threats().is_empty(): bad.threat += 1
		return false)
	for c in f.creatures:
		most += 1
		if c.global_position.y < WorldGen.height(c.global_position.x, c.global_position.z) - 0.25: under += 1; print("  in the ground: ", c.creature_id)
		if c.global_position.y > -0.3: under += 1; print("  out of the water: ", c.creature_id)
	T.check(under == 0, "everything stays in the water"); T.check(most <= Fauna.MAX_CREATURES + 4, "bounded: %d" % most); T.check(bad.threat == 0, "nothing dangerous near the base on day one")
	f._next.courser = 0.0; T.check(not f.hunters_allowed(cam.global_position), "day one rule holds even when one is due")
	print("  kinds: ", f.creatures.map(func(c) -> String: return c.creature_id)); print("  %d animals cost %.0f us per frame (headless)" % [most, f.cost_usec]); T.check(f.cost_usec < 1500.0, "under 1.5 ms per frame: %.0f us" % f.cost_usec)
	# a fish: scan, frighten, grab, spear
	var fish: Creature = f.spawn("bass", diver.global_position + Vector3(1.5, 1.0, 0)); fish.fade = 1.0; T.check(f.nearby(diver.global_position, 4.0).has(fish), "nearby finds it"); T.check(fish.scan_info().text.length() > 20, "it has a field note"); T.check(fish.collision_layer == Defs.L_CREATURE, "on the creature layer")
	diver.velocity = Vector3(3.6, 0, 0); _run(f, 0.6); T.check(fish.speed > 1.5, "it bolts from a sprinter: %.1f m/s" % fish.speed); diver.velocity = Vector3.ZERO
	fish._fear = 0.0; diver.got.clear(); for i in 20: if not fish.dead: fish._fear = 0.0; fish.interact(diver, "interact")
	T.check(diver.got.get("raw_fish", 0) == 2, "grabbed: %s" % str(diver.got)); T.check(fish.dead, "and gone from the sea")
	var two: Creature = f.spawn("perch", diver.global_position + Vector3(1.0, 0.8, 0)); diver.got.clear(); two.hit(34.0, diver); T.check(two.dead and diver.got.get("raw_fish", 0) == 1, "a spear at arm's length brings the fish along")
	# structures are walls for fish
	var s := Sim.add_structure("base", "Test", Transform3D(Basis.IDENTITY, _over(40, 0, 1.0))); _box(s, Vector3i(3, 2, 3)); f._slow(); f._read_world(0.02)
	T.check(f.away_from_hulls(s.xform * Vector3(-0.5, 2.0, 3.0), 1.5).x < -0.3, "hulls push animals away"); T.check(f.away_from_hulls(s.xform * Vector3(-9, 2.0, 3.0), 1.5) == Vector3.ZERO, "but not from afar"); Sim.remove_structure(s)
	var data := {}; f._save(data); f._next.courser = -5.0; f.seen = {}; f._load(data); T.check(f._next.courser == data.fauna.next.courser, "timers survive a save"); f.queue_free(); await get_tree().process_frame

## Living light: plankton that sparks round anything moving, only where the sun does not reach, and lights far off that come and go.
func _light() -> void:
	var f := Fauna.new(); add_child(f); f.set_physics_process(false); var l: Node3D = f.light; l.set_process(false)
	_place(_at_depth(400.0)); f._read_world(0.02); f._slow()
	for i in 40: f.eye = cam.global_position; l._process(0.1)
	T.check(l.dark > 0.9 and l._specks[0].visible, "the deep is dark enough for living light: %.2f" % l.dark)
	diver.velocity = Vector3(2.0, 0, 0); for i in 4: f._read_world(0.02); l._process(0.1)
	T.check(int(l._mats[0].get_shader_parameter("stir_n")) >= 1, "a swimming diver stirs the plankton")
	l.show_far(2, cam.global_position + Vector3(0, 2, -40)); T.check(l._far.any(func(m: MeshInstance3D) -> bool: return m.visible), "a chain of lights appears far off")
	l._next_far = 1.0e9; for i in 450: l._process(0.1)
	T.check(not l._far.any(func(m: MeshInstance3D) -> bool: return m.visible), "and goes again")
	diver.velocity = Vector3.ZERO; _place(_over(0, -40, 2.0)); Sim.time = Defs.DAY_LENGTH * 0.25        # noon on the shelf
	for i in 40: f.eye = cam.global_position; l._process(0.1)
	T.check(l.dark < 0.05 and not l._specks[0].visible, "none in daylight: %.2f" % l.dark)
	print("  living light: %.0f us per frame (headless)" % l.cost_usec); f.queue_free(); await get_tree().process_frame

func _hunters() -> void:
	var f := Fauna.new(); add_child(f); f.set_physics_process(false); Sim.time = Defs.DAY_LENGTH * 1.2; for id in f._next: f._next[id] = 1.0e9
	# 1. the courser circles, then bites
	_place(_over(180, 60, 3.0)); f._read_world(0.02); f._slow(); T.check(f.hunters_allowed(cam.global_position), "hunters may come from day two")
	var c = f.spawn("courser", diver.global_position + Vector3(20, 2, 0)); _run(f, 90.0, func() -> bool: return not diver.hurts.is_empty())
	T.check(not diver.hurts.is_empty(), "left alone it bites in the end"); T.check(c.global_position.y > WorldGen.height(c.global_position.x, c.global_position.z), "over the ground")
	c.go(c.CIRCLE); c._ring = 8.0; c._glare = 0.0; diver.lamp_on = true
	_run(f, 25.0, func() -> bool:
		diver.facing = (c.global_position + c.fwd * 1.4 - diver.eye_pos()).normalized()
		return c.state >= c.FLEE)
	T.check(c.state >= c.FLEE, "a lamp in the face sends it off"); diver.lamp_on = false; c.leaving = true; _run(f, 3.0)
	c = f.spawn("courser", diver.global_position + Vector3(9, 1, 0)); c.go(c.CIRCLE); c.hit(20.0, diver); T.check(c.state == c.FLEE, "so does a blow"); var d0: float = c.global_position.distance_to(diver.global_position); _run(f, 4.0); T.check(c.global_position.distance_to(diver.global_position) > d0 + 8.0, "and it really goes")
	c.leaving = true; _run(f, 3.0)
	# 2. the harker hears
	_place(_at_depth(250.0)); _run(f, 1.0); T.check(f.heard(diver.global_position + Vector3(30, 0, 0))[1] < 0.09, "a still diver in the dark is silent"); diver.hurts.clear()
	var h = f.spawn("harker", diver.global_position + Vector3(34, 6, 0)); _run(f, 25.0); T.check(h.state == h.DRIFT and diver.hurts.is_empty(), "it passes a quiet diver by: state %d" % h.state)
	diver.noise = 0.75; _run(f, 60.0, func() -> bool: return not diver.hurts.is_empty()); T.check(not diver.hurts.is_empty(), "a loud tool brings it"); T.check(said.any(func(t: String) -> bool: return "heard you" in t), "with a warning first")
	h.leaving = true; _run(f, 3.0); _place(diver.global_position); diver.noise = 0.75; h = f.spawn("harker", diver.global_position + Vector3(30, 5, 0)); var flare := Node3D.new(); flare.add_to_group("flares"); add_child(flare); flare.global_position = diver.global_position + Vector3(1, 0, 0); _run(f, 30.0); T.check(diver.hurts.is_empty(), "a flare keeps it off"); flare.free()
	h.leaving = true; diver.noise = 0.05; _run(f, 3.0)
	# 3. the tenant and a submarine
	_place(_at_depth(880.0)); var at := diver.global_position + Vector3(0, 14, 0); var sub := Sim.add_structure("sub", "Sub", Transform3D(Basis.IDENTITY, at)); _box(sub, Vector3i(2, 1, 3)); diver.aboard = sub; f._slow(); var hp := {"n": 0}
	var t = f.spawn("tenant", at + Vector3(70, 10, 0)); t.lay(at + Vector3(70, 10, 0), Vector3(0, 0, 1)); var dark := {"seen": false}; var hurt := func() -> bool: return sub.panels.values().any(func(p: Panel3) -> bool: return p.hp < 1.0)
	_run(f, 12.0); T.check(not hurt.call() and t.glow > 0.9, "a silent boat is left alone")
	var back := {"d": 1.0}
	_run(f, 90.0, func() -> bool:                                                # engine running: the boat goes to and fro at 5 m/s
		if sub.xform.origin.z > at.z + 40.0: back.d = -1.0
		elif sub.xform.origin.z < at.z - 40.0: back.d = 1.0
		sub.xform.origin.z += back.d * 5.0 / 60.0; dark.seen = dark.seen or t.glow < 0.05; return hurt.call())
	T.check(dark.seen, "its lights go out before it strikes"); T.check(hurt.call(), "it damages the hull of a loud boat")
	t._anger = 1.0; t.kind = "hull"; t.hull = sub; t.go(t.DARK); _run(f, 8.0); T.check(t.state == t.PASS or t.state == t.LEAVE, "quiet makes it give up: state %d" % t.state)
	print("  with the tenant: %.0f us per frame" % f.cost_usec); diver.aboard = null
	# 4. a ramming shoves the boat
	var boat := SubBody.new(); add_child(boat); boat.setup(sub); var world := World.new(); var subs := Subs.new(); subs.boats = [boat]; world.sys["subs"] = subs; Game.world = world
	var v0 := boat.velocity; f.strike_hull(sub, sub.xform.origin + Vector3(0, 0, -6), [0.01], Vector3(0, 0, 9.0e4))
	T.check(boat.velocity.z - v0.z > 0.5, "the tenant's blow shoves the boat: %.1f m/s" % (boat.velocity.z - v0.z))
	Game.world = null; world.free(); subs.free(); boat.detach(); boat.free(); Sim.remove_structure(sub)
	# 5. hunters about when the game is saved are there after loading: calm, wounded as they were, and not on top of the diver
	_place(_at_depth(300.0)); f._read_world(0.02); f._slow()
	var hk = f.spawn("harker", diver.global_position + Vector3(5, 1, 0)); hk.go(hk.STRIKE); hk.hp = 190.0
	var saved := {}; f._save(saved); T.check((saved.fauna.about as Array).any(func(e: Dictionary) -> bool: return e.id == "harker"), "the harker is saved")
	for q in f.creatures: q.queue_free()
	f.creatures.clear(); f._load(saved); await get_tree().process_frame
	var came: Array = f.threats().filter(func(q) -> bool: return q.creature_id == "harker")
	T.check(came.size() == 1, "and back after loading: %d" % came.size())
	if came.size() == 1:
		var h2 = came[0]; T.check(h2.global_position.distance_to(diver.global_position) >= 21.0 and h2.state == h2.DRIFT and is_equal_approx(h2.hp, 190.0), "calm, at a distance, still wounded: %.0f m state %d hp %.0f" % [h2.global_position.distance_to(diver.global_position), h2.state, h2.hp])
		T.check(h2.global_position.y > WorldGen.height(h2.global_position.x, h2.global_position.z), "in open water")
	for q in f.creatures: q.queue_free()
	f.creatures.clear(); Game.creative = true; f._load(saved); await get_tree().process_frame; T.check(f.threats().is_empty(), "not in creative"); Game.creative = false
	var w = f.spawn("drover", _at_depth(120.0) + Vector3(60, 14, 0)); w.aim(diver.global_position, 20.0); w.hit(30.0, diver); T.check(not w.dead and w.hp > 1000.0, "the drover shrugs"); f.queue_free(); await get_tree().process_frame
