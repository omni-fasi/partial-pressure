extends Node3D
## Flora and fauna without a picture: placement, harvest, saving, caps, the rules of the hunters, and what it costs per frame.
var T
const Flora := preload("res://world/flora.gd")
const Fauna := preload("res://world/fauna.gd")
const Plants := preload("res://world/creatures/plant_models.gd")
const Models := preload("res://world/creatures/animal_models.gd")
const CaveLife := preload("res://world/creatures/cave_life.gd")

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
## Stands in for the caves system: one chamber, and "inside" is inside its ellipsoid.
class Caves extends Node:
	var list: Array = []
	func chambers_near(p: Vector3, r: float) -> Array: return list.filter(func(c: Dictionary) -> bool: return (c.pos as Vector3).distance_to(p) < r + float(c.radius))
	func inside(p: Vector3) -> bool:
		for c: Dictionary in list:
			if CaveLife.field(p, c, false) < 0.0: return true
		return false
## Stands in for Haldane.
class Town extends Node:
	var structure: Structure
	var pos := Vector3.ZERO
## Raw fish lying on the bottom.
class Bait extends Node3D:
	var item := "raw_fish"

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
	_models(); await _flora(); await _fauna(); await _hunters(); await _light(); _new_flora(); await _caves(); await _cave_animals(); await _town(); await _deep(); await _journal()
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
	T.check(Models.get_model("cave_eel").has("eye") and Models.get_model("angler").has("lure"), "the eel's eyes and the angler's lure are where the scripts look for them")
	for id: String in ["glow_worms", "bacteria", "glass_reef", "mussels", "plume"]:
		var m: ShaderMaterial = Plants.get_plant(id).mat; T.check(m.get_shader_parameter("fade_to") != null and float(m.get_shader_parameter("fade_to")) > 20.0, id + " fades out with distance like the rest")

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
	T.check(f.away_from_hulls(s.xform * Vector3(-0.5, 2.0, 3.0), 1.5).x < -0.3, "hulls push animals away"); T.check(f.away_from_hulls(s.xform * Vector3(-9, 2.0, 3.0), 1.5) == Vector3.ZERO, "but not from afar")
	# a room built round a fish: it goes at once, one outside stays
	var mid := s.xform * Vector3(3.0, 2.0, 3.0); T.check(f.in_room(mid) and not f.in_room(s.xform * Vector3(-3.0, 2.0, 3.0)), "it knows a room from the sea")
	var caught: Creature = f.spawn("bass", mid); caught.fade = 1.0; var free_: Creature = f.spawn("bass", s.xform * Vector3(-7.0, 2.0, 3.0)); free_.fade = 1.0
	_run(f, 1.5); T.check(not is_instance_valid(caught) or caught.is_queued_for_deletion() or caught.fade < 0.05, "a fish in a new room is gone in a moment"); T.check(is_instance_valid(free_) and not free_.leaving, "the one outside is left alone")
	Sim.remove_structure(s)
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


# ------------------------------------------------------------------------------------------------- round 3: the new places
## Glass reef on the wall, orange mats round the vents, mussels and white mats at the cold seeps of the plain.
func _new_flora() -> void:
	var f := Flora.new(); f._noise = FastNoiseLite.new(); f._noise.seed = Game.seed_ + 101; f._noise.frequency = 0.021; f._noise.fractal_octaves = 2
	for id: String in f._ids: f._height[id] = float(Plants.get_plant(id).height)
	var reef := 0; var wall_tiles := 0
	for z in range(0, 1890, 24):
		for x in range(-600, 600, 96):
			if WorldGen.biome(x, z) != &"wall" or -WorldGen.height(x, z) < 380.0: continue
			wall_tiles += 1; reef += int((f._lay_out(Vector3i(0, floori(x / 24.0), floori(z / 24.0))) as Dictionary).get("glass_reef", {"n": 0}).n)
	T.check(wall_tiles > 10 and reef > 4, "glass sponge reefs grow on the wall: %d in %d tiles" % [reef, wall_tiles])
	var v: Vector3 = WorldGen.vents()[0]; var orange := 0; var white := 0
	for x in range(-1, 2): for z in range(-1, 2):
		var e: Dictionary = (f._lay_out(Vector3i(0, floori(v.x / 24.0) + x, floori(v.z / 24.0) + z)) as Dictionary).get("bacteria", {"n": 0, "buf": PackedFloat32Array()})
		for i: int in e.n: if e.buf[i * Flora.FLOATS + 13] <= 0.12: orange += 1
	T.check(orange > 4, "orange bacteria round a vent: %d" % orange)
	var seeps := Flora.seeps_near(Rect2(-1200, -500, 2400, 2400), 1337); T.check(seeps.size() >= 3, "cold seeps on the plain: %d" % seeps.size())
	var mussels := 0
	if not seeps.is_empty():
		var c: Vector2 = seeps[0]; T.check(WorldGen.biome(c.x, c.y) == &"plain", "a seep is on the plain")
		for x in range(-1, 2): for z in range(-1, 2):
			var out: Dictionary = f._lay_out(Vector3i(0, floori(c.x / 24.0) + x, floori(c.y / 24.0) + z))
			mussels += int(out.get("mussels", {"n": 0}).n); var e: Dictionary = out.get("bacteria", {"n": 0, "buf": PackedFloat32Array()})
			for i: int in e.n: if e.buf[i * Flora.FLOATS + 13] >= 0.85: white += 1
	T.check(mussels > 4 and white > 2, "mussels round white mats at a seep: %d mussels, %d mats" % [mussels, white])
	T.check(Flora.seeps_near(Rect2(-1200, -500, 2400, 2400), 1337) == seeps, "seeps are the same every time")
	f.free()

## Growth laid out in the real caves of WorldGen and in a stand-in chamber: glow-worms only on roofs, mats and worms on warm rock,
## eel dens in walls, nothing broken.
func _caves() -> void:
	var heights := {}
	for id: String in CaveLife.GROWN: heights[id] = float(Plants.get_plant(id).height)
	var kinds := {}; var worms_roof := 0; var worms := 0; var hang := 0; var wrong := 0; var mats := 0; var tube := 0; var dens := 0; var bad := 0; var real := 0; var t0 := Time.get_ticks_usec(); var n := 0
	for sy: Dictionary in WorldGen.caves():
		for c: Dictionary in sy.chambers:
			if n >= 9 or kinds.get(c.kind, 0) >= 3: continue
			kinds[c.kind] = kinds.get(c.kind, 0) + 1; n += 1
			var out := CaveLife.lay_out(c, 1337, heights)
			if out.real: real += 1
			dens += (out.dens as Array).size()
			for id: String in out.kinds:
				var e: Dictionary = out.kinds[id]
				for i: int in e.n:
					var p: Vector3 = e.pos[i]; var nr: Vector3 = e.nrm[i]
					for q in 16: if not is_finite(e.buf[i * 16 + q]): bad += 1
					if WorldGen.cave_void(p + nr * 0.4) > 0.15 or WorldGen.cave_void(p - nr * 0.4) < -0.15: wrong += 1
					match id:
						"glow_worms":
							worms += 1; if nr.y < -0.55: worms_roof += 1
							if e.buf[i * 16 + 1] == 0.0 and e.buf[i * 16 + 5] < 0.0 and e.buf[i * 16 + 9] == 0.0: hang += 1
						"bacteria": mats += 1
						"worms": tube += 1
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("  cave growth in %d chambers (%s): %d glow-worm curtains, %d mats, %d tube worm clumps, %d eel dens, %.0f ms on one thread" % [n, str(kinds), worms, mats, tube, dens, ms])
	T.check(kinds.size() == 3, "chambers of all three kinds of cave were grown: %s" % str(kinds)); T.check(real >= n - 1, "%d of %d are real chambers of the cave field" % [real, n])
	T.check(worms > 20 and worms_roof == worms, "glow-worms hang only from roofs: %d of %d" % [worms_roof, worms]); T.check(hang == worms, "their threads fall straight down: %d of %d" % [hang, worms])
	T.check(mats > 5 and tube > 0, "the lava tubes have mats and tube worms: %d, %d" % [mats, tube]); T.check(dens > 3, "cracks for eels in the walls: %d" % dens)
	T.check(wrong <= (worms + mats + tube) / 20, "growth sits on the rock, water on one side and stone on the other: %d off" % wrong); T.check(bad == 0, "no NaN in the growth")
	# a stand-in chamber, away from every real cave
	var deep := _over(-1000, 600, -40.0); var fake := {"pos": deep, "radius": 9.0, "kind": "karst", "floor_y": deep.y - 4.0, "roof_y": deep.y + 5.0, "name": "test"}
	var out := CaveLife.lay_out(fake, 1337, heights); var e: Dictionary = out.kinds.get("glow_worms", {"n": 0, "pos": PackedVector3Array()}); var above := 0
	for i: int in e.n: if (e.pos[i] as Vector3).y > deep.y: above += 1
	T.check(not out.real and e.n > 20 and above == e.n, "a chamber from another caves system is grown from its own shape: %d curtains, %d on the roof" % [e.n, above])
	T.check((out.open as PackedVector3Array).size() >= 3, "and has open water for the swarms")

## The caves system in a fauna: grown in the background, residents moved in, nothing from the open sea, scanner targets, costs.
func _cave_animals() -> void:
	var deep := _over(-1000, 600, -40.0); var fake := {"pos": deep, "radius": 9.0, "kind": "karst", "floor_y": deep.y - 4.0, "roof_y": deep.y + 5.0, "name": "test"}
	var stub := Caves.new(); stub.list = [fake]; add_child(stub)
	var f := Fauna.new(); add_child(f); f.set_physics_process(false); f.caves.set_physics_process(false); f.town.set_physics_process(false); f.caves.source = stub
	Sim.time = Defs.DAY_LENGTH * 3.2; _place(deep + Vector3(2, -1.5, 0)); f.eye = cam.global_position; f._read_world(0.02); f._slow()
	T.check(f.in_cave, "the diver is in a cave")
	f.caves.look_round(); var room: CaveLife.Room = f.caves.rooms.values()[0] if not f.caves.rooms.is_empty() else null
	T.check(room != null, "the chamber is grown when the diver comes near")
	if room == null: f.queue_free(); stub.queue_free(); return
	f.caves.finish(); f.caves.look_round()
	T.check(room.node != null and f.caves.growth_count("glow_worms") > 20, "glow-worm curtains on its roof: %d" % f.caves.growth_count("glow_worms"))
	var ids := {}
	for c in f.creatures: ids[c.creature_id] = ids.get(c.creature_id, 0) + 1
	T.check(ids.get("cave_shrimp", 0) >= 1, "blind shrimp live in it: %s" % str(ids))
	for i in 600:
		Sim.time += 1.0 / 60.0; f._physics_process(1.0 / 60.0); f.caves._physics_process(1.0 / 60.0)
	var strangers := f.creatures.filter(func(c) -> bool: return not c.creature_id in ["cave_shrimp", "cave_fish", "cave_eel", "vent_crab"])
	T.check(strangers.is_empty() and f.threats().is_empty(), "nothing from the open sea comes into a cave: %s" % str(strangers.map(func(c) -> String: return c.creature_id)))
	var out := 0
	for c in f.creatures:
		if not (c.global_position as Vector3).is_finite() or CaveLife.field(c.global_position, fake, false) > 0.3: out += 1
	T.check(out == 0, "the residents stay inside the chamber")
	diver.global_position = room.kinds.glow_worms.pos[0] + Vector3.DOWN * 1.2; f._read_world(0.02); f.scanning = true; f.caves._place_spots()
	var spot: Node = f.caves._spots[0]; T.check(spot.collision_layer == Defs.L_CREATURE and spot.scan_info().get("id", "") == "glow_worms", "the scanner can name the glow-worms: %s" % str(spot.scan_info().get("id", "")))
	diver.lamp_on = true; for i in 600: f.caves._dim(1.0 / 60.0)
	T.check(f.caves.dim < 0.5, "a lamp held on them dims them: %.2f" % f.caves.dim); diver.lamp_on = false
	for i in 600: f.caves._dim(1.0 / 60.0)
	T.check(f.caves.dim > 0.95, "and they come back in the dark: %.2f" % f.caves.dim)
	print("  cave life: %.0f us per frame, fauna %.0f us (headless)" % [f.caves.cost_usec, f.cost_usec]); T.check(f.caves.cost_usec < 600.0, "cave life is cheap: %.0f us" % f.caves.cost_usec)
	T.check(_draws(f) < 120, "draw calls of all life near the diver: %d" % _draws(f))
	# the diver leaves: it is dropped, and grown the same again on the way back
	var was: int = f.caves.growth_count("glow_worms"); _place(deep + Vector3(400, 30, 0)); f.eye = cam.global_position; f.caves.look_round(); T.check(f.caves.rooms.is_empty(), "a chamber left behind is dropped")
	_place(deep + Vector3(2, -1.5, 0)); f.eye = cam.global_position; f.caves.look_round(); f.caves.finish()
	T.check(f.caves.growth_count("glow_worms") == was, "and the same on the way back: %d" % f.caves.growth_count("glow_worms"))
	f.queue_free(); stub.queue_free(); await get_tree().process_frame

## Draw calls of the life under a fauna node: each mesh is one, each shadow caster one more per shadow pass (two counted).
func _draws(n: Node) -> int:
	var k := 0
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		if not g.is_visible_in_tree(): continue
		k += 1 + (2 if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0)
	return k

func _town() -> void:
	var f := Fauna.new(); add_child(f); f.set_physics_process(false); f.caves.set_physics_process(false); f.town.set_physics_process(false)
	Sim.time = Defs.DAY_LENGTH * 3.3; var at := _over(-60, 380, 0.2); var s := Sim.add_structure("base", "Haldane test", Transform3D(Basis.IDENTITY, at)); _box(s, Vector3i(4, 1, 3))
	for c: Compartment in s.compartments: c.water = c.volume
	var town := Town.new(); town.structure = s; town.pos = at; add_child(town); f.town.test_city = town
	_place(at + Vector3(-12, 2, 4)); f.eye = cam.global_position; f._read_world(0.02); f._slow(); f.town.look_round()
	T.check(f.town.grown, "the town grows when the diver comes")
	var growth := 0; var inside := 0; var off := 0
	for id: String in f.town.kinds:
		var e: Dictionary = f.town.kinds[id]
		for i: int in e.n:
			growth += 1; var l := s.to_local(e.pos[i])
			if s.cell_comp.has(Structure.cell_of(l)): inside += 1
			var lo := Vector3.ZERO; var hi := Vector3(4, 1, 3) * Defs.CELL; var gap := l.distance_to(l.clamp(lo, hi))
			if gap > 0.2: off += 1
	T.check(growth > 15 and inside == 0 and off == 0, "anemones and sponges grow on the outside of the hull: %d, %d inside, %d off it" % [growth, inside, off])
	T.check(f.town.count("plume") + f.town.count("anemone") > 5, "plumes and anemones on the walls: %s" % str(f.town.kinds.keys()))
	var ids := {}
	for c in f.creatures: ids[c.creature_id] = ids.get(c.creature_id, 0) + 1
	T.check(ids.get("grouper", 0) >= 1 and ids.get("octopus", 0) == 1, "groupers and an octopus live in the flooded rooms: %s" % str(ids))
	for i in 900:
		Sim.time += 1.0 / 60.0; f._physics_process(1.0 / 60.0); f.town._physics_process(1.0 / 60.0)
	var out := 0; var g: Node = null; var o: Node = null
	for c in f.creatures:
		if c.creature_id == "grouper": g = c
		if c.creature_id == "octopus": o = c
		if c.creature_id in ["grouper", "octopus"] and not s.cell_comp.has(Structure.cell_of(s.to_local(c.global_position + Vector3.UP * 0.05))): out += 1
	T.check(out == 0, "they stay in their rooms: %d out" % out)
	if g: T.check(g.scan_info().id == "grouper" and g.scan_info().text.length() > 20, "the grouper scans")
	if o:
		var seat: Vector3 = o.global_position; _place(seat + Vector3(1.0, 0.1, 0.0)); f._read_world(0.02)
		for i in 120: Sim.time += 1.0 / 60.0; f._physics_process(1.0 / 60.0)
		T.check(o.global_position.distance_to(seat) > 1.2, "the octopus leaves for the far side when reached for: %.1f m" % o.global_position.distance_to(seat))
		T.check(diver.hurts.is_empty(), "and is harmless")
	for c: Compartment in s.compartments: c.water = 0.0
	for i in 240: Sim.time += 1.0 / 60.0; f._physics_process(1.0 / 60.0); f.town._physics_process(1.0 / 60.0)
	T.check(f.creatures.all(func(c) -> bool: return not c.creature_id in ["grouper", "octopus"] or c.leaving), "a room pumped dry loses its tenants")
	print("  town life: %.0f us per frame (headless)" % f.town.cost_usec); T.check(f.town.cost_usec < 400.0, "town life is cheap: %.0f us" % f.town.cost_usec)
	_place(at + Vector3(400, 0, 0)); f.eye = cam.global_position; f.town.look_round(); T.check(not f.town.grown, "and is dropped when the diver leaves")
	Sim.remove_structure(s); f.queue_free(); town.queue_free(); await get_tree().process_frame

## The eel, the swarms, the isopods, the angler and the siphonophore.
func _deep() -> void:
	var f := Fauna.new(); add_child(f); f.set_physics_process(false); f.caves.set_physics_process(false); f.town.set_physics_process(false)
	Sim.time = Defs.DAY_LENGTH * 3.4; said.clear()
	# 1. the eel: eyes in the lamp first, a warning, a bite only inside two metres, then it sulks
	var den := _at_depth(420.0) + Vector3(0, 3, 0); _place(den + Vector3(12, -0.8, 0)); f.eye = cam.global_position; f._read_world(0.02); f._slow()
	var e: Node = f.spawn("cave_eel", den); e.den_at(den, Vector3(1, 0, 0)); e.fade = 1.0
	diver.lamp_on = true; diver.facing = (e.global_position - diver.eye_pos()).normalized(); _run(f, 2.0)
	T.check(e.shine > 0.4, "its eyes throw the lamp back from twelve metres: %.2f" % e.shine); T.check(said.any(func(t: String) -> bool: return "eyes in the rock" in t), "and the diver is told once")
	diver.facing = Vector3.FORWARD; _run(f, 2.0); T.check(e.shine < 0.2, "no lamp on it, no eyes: %.2f" % e.shine)
	_place(den + Vector3(4.5, -0.8, 0)); _run(f, 3.0); T.check(e.state == e.WATCH and diver.hurts.is_empty(), "at four metres it comes out and gapes, but does not bite")
	_place(den + Vector3(1.6, -0.8, 0)); _run(f, 2.0, func() -> bool: return not diver.hurts.is_empty())
	T.check(not diver.hurts.is_empty() and diver.hurts[0][1] == "a crevice eel", "inside two metres it strikes: %s" % str(diver.hurts))
	diver.hurts.clear(); _run(f, 8.0); T.check(diver.hurts.is_empty() and e.state == e.SULK, "then it pulls back in and sulks: state %d" % e.state)
	T.check(e.scan_info().danger and e.scan_info().id == "cave_eel", "the scanner says it is dangerous")
	e.hit(200.0, diver); _run(f, 8.0); T.check(e.dead, "a spear kills it")
	# 2. swarms: kept inside their chamber, scattered by a kick, scannable
	var deep := _over(-1000, 600, -40.0); var fake := {"pos": deep, "radius": 9.0, "kind": "karst", "floor_y": deep.y - 4.0, "roof_y": deep.y + 5.0, "name": "test"}
	var stub := Caves.new(); stub.list = [fake]; add_child(stub); f.caves.source = stub
	_place(deep + Vector3(6, -2, 0)); f.eye = cam.global_position; var sw: Node = f.spawn("cave_shrimp", deep); sw.settle(fake, f.caves); sw.fade = 1.0; _run(f, 40.0)
	T.check(CaveLife.field(sw.global_position, fake, false) < 0.0, "the shrimp swarm stays inside its chamber")
	_place(sw.global_position + Vector3(1.5, -1.0, 0)); diver.velocity = Vector3(-1.6, 0, 0); _run(f, 0.5); T.check(sw._scare.w > 0.2, "a kick in the water scatters it: %.2f" % sw._scare.w); diver.velocity = Vector3.ZERO
	T.check(sw.scan_info().id == "cave_shrimp" and not sw.scan_info().danger, "the swarm scans")
	f.scanning = true; sw.set_solid(true); T.check(sw._body.collision_layer == Defs.L_CREATURE, "with the scanner out it has a body to hit"); f.scanning = false; sw.set_solid(true); T.check(sw._body.collision_layer == 0, "and not otherwise")
	# 3. isopods come to raw fish on the bottom
	var floor_ := _at_depth(800.0); _place(floor_ + Vector3(0, 6, 9)); f.eye = cam.global_position; f._read_world(0.02)
	var bait := Bait.new(); bait.add_to_group("item_drop"); add_child(bait); bait.global_position = Vector3(floor_.x + 2, WorldGen.height(floor_.x + 2, floor_.z), floor_.z)
	var iso: Node = f.spawn("isopod", Vector3(floor_.x - 6, 0, floor_.z)); iso.global_position = Vector3(floor_.x - 6, WorldGen.height(floor_.x - 6, floor_.z), floor_.z); iso.fade = 1.0
	_run(f, 150.0, func() -> bool: return Vector2(iso.global_position.x - bait.global_position.x, iso.global_position.z - bait.global_position.z).length() < 0.8)
	T.check(Vector2(iso.global_position.x - bait.global_position.x, iso.global_position.z - bait.global_position.z).length() < 0.8, "an isopod walks to raw fish on the bottom: %.1f m off" % iso.global_position.distance_to(bait.global_position))
	T.check(absf(iso.global_position.y - WorldGen.height(iso.global_position.x, iso.global_position.z)) < 0.1, "on the floor")
	bait.queue_free()
	# 4. the angler: a light that twitches, harmless, turns away
	var ap := floor_ + Vector3(0, 5, 0); _place(ap + Vector3(2.0, -0.8, 0)); f.eye = cam.global_position; var an: Node = f.spawn("angler", ap); an.fade = 1.0; diver.hurts.clear(); _run(f, 10.0)
	T.check(diver.hurts.is_empty() and an.glow > 0.0 and an._lamp.light_energy > 0.0, "the angler's lure is lit and it does no harm")
	T.check(an.global_position.distance_to(diver.global_position) > 2.6, "it drifts away from a diver: %.1f m" % an.global_position.distance_to(diver.global_position))
	# 5. the siphonophore keeps deep and off the floor
	var wall := _at_depth(520.0); _place(wall + Vector3(0, 30, 20)); f.eye = cam.global_position; var ch: Node = f.spawn("siphonophore", wall + Vector3(0, 14, 0)); ch.fade = 1.0; var hi := -INF; var lo := INF
	_run(f, 60.0, func() -> bool:
		hi = maxf(hi, ch.global_position.y); lo = minf(lo, ch.global_position.y - WorldGen.height(ch.global_position.x, ch.global_position.z)); return false)
	T.check(hi < -300.0 and lo > 2.0, "the siphonophore drifts below 300 m and off the floor: top %.0f, %.1f m clear" % [hi, lo])
	# 6. every new kind spawns anywhere, scans, and stays finite
	var nan := 0
	for c in f.creatures: c.queue_free()
	f.creatures.clear()
	for id: String in ["cave_shrimp", "cave_fish", "cave_eel", "grouper", "octopus", "siphonophore", "isopod", "angler"]:
		var c: Node = f.spawn(id, wall + Vector3(randf_range(-4, 4), 6, randf_range(-4, 4)))
		T.check(c != null and c.scan_info().id == id and String(c.scan_info().title).length() > 3 and String(c.scan_info().text).length() > 40, id + " spawns and scans")
	_run(f, 6.0)
	for c in f.creatures: if not (c.global_position as Vector3).is_finite(): nan += 1
	T.check(nan == 0, "no animal ends up at NaN")
	print("  deep life: %d animals, %.0f us per frame (headless)" % [f.creatures.size(), f.cost_usec])
	diver.lamp_on = false; f.queue_free(); stub.queue_free(); await get_tree().process_frame

## The journal's list of life, and the scanner filling it in.
func _journal() -> void:
	var f := Fauna.new(); add_child(f); f.set_physics_process(false); f.caves.set_physics_process(false); f.town.set_physics_process(false)
	var list: Array[Dictionary] = f.life_list(); var ids := list.map(func(e: Dictionary) -> String: return e.id)
	T.check(ids.size() == Fauna.INFO.size() + Plants.INFO.size(), "every animal and plant is in the journal list: %d" % ids.size())
	T.check(list.all(func(e: Dictionary) -> bool: return String(e.name).length() > 2 and String(e.where).length() > 3 and e.scanned == false), "each with a name and a place, none scanned yet")
	Events.scanned.emit("cave_eel"); Events.scanned.emit("glow_worms"); Events.scanned.emit("not_a_thing")
	var now := {}
	for e: Dictionary in f.life_list(): now[e.id] = e.scanned
	T.check(now.cave_eel and now.glow_worms and not now.angler, "the scanner ticks them off")
	var data := {}; f._save(data); f.scanned = {}; f._load(data); T.check(f.scanned.has("cave_eel") and not f.scanned.has("not_a_thing"), "and the list survives a save")
	f.queue_free(); await get_tree().process_frame
