extends Node3D
## The small things between the finds (world/pois/wayside.gd) and the finds added to older saves: the same for the same world, lying
## where such a thing could lie, clear of finds, sites, vents and rock, often enough on every bearing from the lander, emptied once,
## remembered by a save, and never on or in what the player has built.
var T
const Kit := preload("res://tests/balance_kit.gd")
const Layout := preload("res://world/pois/layout.gd")
const Way := preload("res://world/pois/wayside.gd")
const SEEDS := [1337, 7, 4242, 90210, 555001, 31, 88, 2026, 31415, 777777, 12, 640]

class Taker extends Node:
	var got := {}
	func give(id: String, n: int) -> void: got[id] = int(got.get(id, 0)) + n

func run() -> void:
	Game.creative = false; Game.known = {}; Game.world = self
	for seed_: int in SEEDS: _world(seed_)
	await _use_and_save()
	_base_in_the_way()
	Game.world = null

func _pois(seed_: int) -> Node3D:
	var w := Kit.world(seed_, self); var avoid: Array = []; var holes: Array = []
	for e: Dictionary in w.sites: avoid.append([e.pos, float(e.radius)])
	for c: Dictionary in w.caves: avoid.append([c.pos, float(c.radius)]); holes.append([c.pos, float(c.radius), c.id])
	Kit.drop(w)
	var P: Node3D = load("res://world/pois/pois.gd").new(); P.streaming = false; add_child(P); P.setup(seed_, avoid, holes)
	return P

func _world(seed_: int) -> void:
	Sim.reset(Vector3(0, 100, 0))
	var P := _pois(seed_); var way: Node3D = P.way; var kinds := {}; var bad: Array[String] = []; var first := {}
	for x in range(-11, 11): for z in range(-9, 21):
		var c := Vector2i(x, z); var e: Dictionary = way.at(c)
		if e.is_empty(): continue
		first[c] = e; kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
		var at: Vector3 = e.pos; var k: Dictionary = Way.KINDS[e.kind]
		if -at.y < float(k.d[0]) or -at.y > float(k.d[1]) or absf(at.y - WorldGen.height(at.x, at.z)) > 0.05: bad.append("%s at %s: wrong depth" % [e.kind, c])
		if Vector2(at.x, at.z).length() < Way.HOME: bad.append("%s at %s: on the first base" % [e.kind, c])
		for f: Dictionary in P.finds: if Kit.flat(f.pos, at) < float(f.r) + 5.0: bad.append("%s at %s: in %s" % [e.kind, c, f.id])
		if e.kind != "eggs" and way.holds(c).is_empty(): bad.append("%s at %s: holds nothing" % [e.kind, c])
	T.check(bad.is_empty(), "seed %d: %d small things, all where they could lie %s" % [seed_, first.size(), str(bad.slice(0, 4))])
	T.check(kinds.size() >= 14, "seed %d: %d kinds of them" % [seed_, kinds.size()])
	way.reset(); T.check(first.keys().all(func(c: Vector2i) -> bool: return way.at(c) == first[c]), "seed %d: laid the same again" % seed_)
	# nobody swims far without passing one: eight bearings, 600 m each, a thing in sight (15 m) at least every 140 m on nearly all of them
	var gaps: Array = []
	for b in 8:
		var gap := 0.0; var worst := 0.0; var dir := Vector2.from_angle(TAU * b / 8.0)
		for d in range(40, 600, 5):
			var q := dir * float(d); gap += 5.0
			if q.y < WorldGen.Z_MIN + 40.0 or absf(q.x) > WorldGen.X_MAX - 60.0: break
			for x in range(-1, 2): for z in range(-1, 2):
				var e: Dictionary = way.at(Vector2i(floori(q.x / Way.CELL) + x, floori(q.y / Way.CELL) + z))
				if not e.is_empty() and Vector2(e.pos.x, e.pos.z).distance_to(q) < 18.0: gap = 0.0
			for f: Dictionary in P.finds: if Vector2(f.pos.x, f.pos.z).distance_to(q) < float(f.r) + 20.0: gap = 0.0
			worst = maxf(worst, gap)
		gaps.append(worst)
	gaps.sort(); T.check(float(gaps[5]) <= 200.0, "seed %d: longest swim with nothing within 18 m, eight bearings: %s m" % [seed_, str(gaps)])
	remove_child(P); P.free()

func _use_and_save() -> void:
	Sim.reset(Vector3(0, 100, 0)); var P := _pois(1337); var way: Node3D = P.way; var by := {}
	for x in range(-11, 11): for z in range(-9, 21):
		var e: Dictionary = way.at(Vector2i(x, z))
		if not e.is_empty() and not by.has(e.kind): by[e.kind] = e
	T.check(by.size() == Way.KINDS.size(), "all %d kinds are in the first world (%d)" % [Way.KINDS.size(), by.size()])
	var h := Taker.new(); add_child(h)
	for kind: String in by:
		var c: Vector2i = by[kind].cell; var n: Node3D = way.build_now(c); await get_tree().process_frame
		var info: Dictionary = n.interact_info(h); var mesh: Mesh = n._mi.mesh
		T.check(mesh.get_surface_count() > 0 and mesh.get_aabb().size.length() < 12.0 and str(info.title) != "" and str(info.lines[0]) != "", "%s: made, says what it is" % kind)
		if not Way.KINDS[kind].has("deed"): T.check(info.actions.is_empty(), "%s: only to look at" % kind); continue
		h.got = {}; var holds: Dictionary = way.holds(c); n.interact(h, "interact")
		T.check(h.got == holds and not holds.is_empty(), "%s: gives what it holds %s" % [kind, holds])
		h.got = {}; way.take(c, h); T.check(h.got.is_empty(), "%s: once" % kind)
	var data := {}; P._save(data); data = bytes_to_var(var_to_bytes(data)); var had: Dictionary = way.taken.duplicate()
	way.reset(); P._load(data)
	T.check(way.taken == had and had.size() == by.size() - 1, "a save remembers the emptied ones (%d)" % had.size())
	(data.pois as Dictionary).erase("way"); P._load(data); T.check(way.taken.is_empty(), "a save from before them loads")
	remove_child(P); P.free(); h.queue_free()

## A save from before the later finds, with a base standing exactly where one of them would go.
func _base_in_the_way() -> void:
	Sim.reset(Vector3(0, 100, 0)); var P := _pois(7); var old := {}; P._save(old); old = bytes_to_var(var_to_bytes(old))
	var spots := {}
	for e: Dictionary in P.finds: if e.get("extra", false): spots[e.id] = e
	(old.pois as Dictionary).plan = ((old.pois as Dictionary).plan as Array).filter(func(e: Dictionary) -> bool: return not e.get("extra", false))
	T.check(spots.size() == Layout.SHALLOW.size() + Layout.DEEP.size(), "seed 7: all %d later finds have a place" % spots.size())
	for id: String in ["trawler_4", "research_lander_4", "containers_6"]:
		var e: Dictionary = spots[id]
		Sim.reset(e.pos + Vector3(0, 1, 0)); Sim.base.add_device("locker", Transform3D(Basis.IDENTITY, Vector3(1, 0, 1)))
		P._load(old.duplicate(true)); var now: Dictionary = P.find(id)
		T.check(now.is_empty() or Kit.flat(now.pos, e.pos) >= float(e.r) + 4.0, "%s keeps off a base that stands on its place (%s)" % [id, "left out" if now.is_empty() else "%.0f m away" % Kit.flat(now.pos, e.pos)])
	remove_child(P); P.free(); Sim.reset(Vector3(0, 100, 0))
