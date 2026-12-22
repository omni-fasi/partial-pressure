extends Node
## Points of interest (world/pois): the plan is deterministic and sensible, every kind builds, blueprints are placed and
## learned once, caches dig once, logs put other finds on the map, and everything survives a save.
var T
const Layout := preload("res://world/pois/layout.gd")
const Build := preload("res://world/pois/build.gd")
const Loot := preload("res://world/pois/loot.gd")
const LOGS := preload("res://data/logs/pois.gd")
const BPS := {"bp_detector": "survey_camp", "bp_pinger": "research_lander", "bp_lift_bag": "salvage_barge", "bp_sonar_mast": "sonar_array", "bp_chamber": "dive_ship"}

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Game.creative = false; Game.known = {}
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	var sites: Node3D = load("res://world/sites.gd").new(); add_child(sites)
	var avoid: Array = []
	for s: Dictionary in sites.list(): avoid.append([s.pos, float(s.radius)])
	var t0 := Time.get_ticks_usec()
	var P: Node3D = load("res://world/pois/pois.gd").new(); P.streaming = false; add_child(P)
	P.setup(1337, avoid)
	var plan_ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("  plan + caches: %.0f ms, %d finds, %d caches" % [plan_ms, P.finds.size(), P.caches.size()])
	_plan(P, avoid)
	_caches(P)
	await _builds(P)
	_blueprints(P)
	_map(P)
	_save_load(P, avoid)
	_old_saves(P, avoid)
	_logs(P)
	_loot()
	await _streaming(P)
	P.queue_free(); sites.queue_free(); Game.known = {}
	await get_tree().process_frame

## The game path: finds near the eye are modelled on worker threads and made one a frame; far ones are freed.
func _streaming(P: Node) -> void:
	for id: String in P._nodes.keys(): P._drop(id)
	await get_tree().process_frame
	var cam := Camera3D.new(); add_child(cam); cam.make_current()
	var e: Dictionary = P.find(P.holding("bp_chamber"))
	cam.global_position = (e.pos as Vector3) + Vector3(0, 12, 0)
	P.streaming = true
	var frames := 0; var worst := 0.0; var t := Time.get_ticks_usec(); var t_end := t + 6000000
	while Time.get_ticks_usec() < t_end and not P._nodes.has(e.id):
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); worst = maxf(worst, (now - t) / 1000.0); t = now
		frames += 1
	T.check(P._nodes.has(e.id), "streaming makes the find the eye is over (%d frames)" % frames)
	var near := 0
	for x: Dictionary in P.finds: if (x.pos as Vector3).distance_to(cam.global_position) < P.BUILD_AT: near += 1
	t_end = Time.get_ticks_usec() + 8000000
	while Time.get_ticks_usec() < t_end and P._nodes.size() < near:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); worst = maxf(worst, (now - t) / 1000.0); t = now
	T.check(P._nodes.size() == near, "every find within 250 m is made (%d of %d)" % [P._nodes.size(), near])
	print("  streaming: %d finds made near the dive ship, longest frame %.1f ms" % [near, worst])
	cam.global_position = Vector3(0, -2000, -3000)
	t_end = Time.get_ticks_usec() + 2000000
	while Time.get_ticks_usec() < t_end and not P._nodes.is_empty(): await get_tree().process_frame
	T.check(P._nodes.is_empty(), "far from everything, nothing is kept (%d)" % P._nodes.size())
	P.streaming = false; cam.queue_free()

func _plan(P: Node, avoid: Array) -> void:
	var f: Array = P.finds
	T.check(f.size() >= 40 and f.size() <= 70, "40 to 70 finds (%d)" % f.size())
	var by := {}
	for e: Dictionary in f: by[e.kind] = int(by.get(e.kind, 0)) + 1
	T.check(by.size() >= 14, "at least 14 kinds placed (%d): %s" % [by.size(), by])
	for kind: String in Layout.KINDS:
		var n := int(Layout.KINDS[kind].n) + int(Layout.SHALLOW.has(kind)) + Layout.DEEP.filter(func(l: Array) -> bool: return l[0] == kind).size()
		T.check(by.get(kind, 0) == n, "%s: %d of %d placed" % [kind, by.get(kind, 0), n])
	# the same world gives the same plan
	var again := Layout.plan(1337, avoid)
	var same := again.size() == f.size()
	for i in mini(again.size(), f.size()): same = same and again[i].id == f[i].id and (again[i].pos as Vector3).is_equal_approx(f[i].pos) and again[i].seed == f[i].seed
	T.check(same, "the plan is deterministic")
	var other := Layout.plan(4242, avoid)
	T.check(other.size() > 0 and not (other[0].pos as Vector3).is_equal_approx(f[0].pos), "another seed moves things")
	# no overlaps, clear of home and the sites, on the seabed, depths that make sense
	var worst := INF; var pair := ""
	for i in f.size():
		for j in range(i + 1, f.size()):
			var a: Dictionary = f[i]; var b: Dictionary = f[j]
			var gap := Vector2((a.pos as Vector3).x - (b.pos as Vector3).x, (a.pos as Vector3).z - (b.pos as Vector3).z).length() - float(a.r) - float(b.r)
			if gap < worst: worst = gap; pair = "%s / %s" % [a.id, b.id]
	T.check(worst > 0.0, "no two finds overlap (closest %s, %.1f m apart)" % [pair, worst])
	var ok_home := true; var ok_sites := true; var ok_ground := true; var ok_map := true
	for e: Dictionary in f:
		var p: Vector3 = e.pos
		ok_home = ok_home and Vector2(p.x, p.z).length() > Layout.HOME_CLEAR - 0.1
		for a: Array in avoid: ok_sites = ok_sites and Vector2(p.x - (a[0] as Vector3).x, p.z - (a[0] as Vector3).z).length() > float(a[1]) + float(e.r)
		ok_ground = ok_ground and absf(p.y - WorldGen.height(p.x, p.z)) < 0.01 and absf(-p.y - float(e.depth)) < 0.01
		ok_map = ok_map and absf(p.x) < 1100.0 and p.z > WorldGen.Z_MIN and p.z < WorldGen.Z_MAX
	T.check(ok_home, "nothing in the first base's back yard")
	T.check(ok_sites, "clear of the story sites")
	T.check(ok_ground and ok_map, "every find sits on the seabed inside the map")
	for e: Dictionary in f:
		match str(e.kind):
			"schooner": T.check(float(e.depth) < 60.0, "%s lies on the shelf (%.0f m)" % [e.id, e.depth])
			"aircraft": T.check(float(e.depth) >= 60.0 and float(e.depth) <= 190.0, "%s lies on the slope (%.0f m)" % [e.id, e.depth])
			"dive_ship": T.check(float(e.depth) >= 95.0 and float(e.depth) <= 160.0 and Layout._drop((e.pos as Vector3).x, (e.pos as Vector3).z, (e.pos as Vector3).y) >= 10.0, "%s on the slope edge (%.0f m)" % [e.id, e.depth])
			"survey_camp": T.check(float(e.depth) < 75.0, "%s on the shelf (%.0f m)" % [e.id, e.depth])
			"cable_repeater":
				var p: Vector3 = e.pos
				T.check(absf(p.x - WorldGen.cable_x(p.z)) < 0.5, "%s sits on the cable" % e.id)
	var deep := f.filter(func(e: Dictionary) -> bool: return float(e.depth) > 330.0).size()
	T.check(deep >= 4, "some finds below 330 m (%d)" % deep)

func _caches(P: Node) -> void:
	var c: Array = P.caches
	T.check(c.size() >= 20 and c.size() <= 40, "20 to 40 buried caches (%d)" % c.size())
	var sandy := true; var apart := true
	for i in c.size():
		var p: Vector3 = c[i].pos
		sandy = sandy and WorldGen.normal(p.x, p.z).y >= 0.86 and absf(p.y - WorldGen.height(p.x, p.z)) < 0.01
		for j in range(i + 1, c.size()): apart = apart and (c[j].pos as Vector3).distance_to(p) >= 12.0
	T.check(sandy, "caches lie in level sand")
	T.check(apart, "caches are spread out")
	var near_route := c.filter(func(x: Dictionary) -> bool: return str(x.near) in ["cable", "line"]).size()
	T.check(near_route >= 6, "some caches along the old routes (%d)" % near_route)
	var p0: Vector3 = c[0].pos
	var found: Array = P.buried_near(p0 + Vector3(3, 1, 0), 6.0)
	T.check(found.has(p0), "buried_near hears a cache 3 m off")
	T.check(P.buried_near(p0 + Vector3(40, 0, 0), 6.0).is_empty() or not P.buried_near(p0 + Vector3(40, 0, 0), 6.0).has(p0), "and not from 40 m")
	T.check(P.dig(p0 + Vector3(6, 0, 0)).is_empty(), "digging 6 m off finds nothing")
	var items: Dictionary = P.dig(p0 + Vector3(1.0, 0.2, 0.5))
	T.check(not items.is_empty(), "digging over a cache gives items: %s" % [items])
	T.check(items.values().all(func(v: Variant) -> bool: return v is int and int(v) > 0), "cache items are plain counts (the detector hands them over)")
	var known := true
	for id: String in items: known = known and Registry.items.has(id)
	T.check(known, "cache items are real items")
	T.check(P.dig(p0).is_empty(), "a cache digs only once")
	T.check(not P.buried_near(p0, 3.0).has(p0), "a dug cache is gone from the detector")
	T.check(Loot.roll("cache", 50.0, int(c[1].seed)) == Loot.roll("cache", 50.0, int(c[1].seed)), "cache contents are deterministic")

func _builds(P: Node) -> void:
	var kinds := {}
	var slow := ""; var slowest := 0.0; var slow_make := 0.0; var slow_make_id := ""
	P.prewarm()
	for e: Dictionary in P.finds:
		var want := not kinds.has(e.kind) or str(e.bp) != ""
		if not want: continue
		kinds[e.kind] = true
		var t0 := Time.get_ticks_usec()
		var out := Build.build(e)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		t0 = Time.get_ticks_usec()
		var n: Node3D = P._make(e, out)
		var make_ms := (Time.get_ticks_usec() - t0) / 1000.0
		for again in 2:                                                                # slow once may be the machine's other work, slow three times is ours
			if n == null or make_ms < 12.0: break
			n.free(); out = Build.build(e); t0 = Time.get_ticks_usec(); n = P._make(e, out); make_ms = minf(make_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		if ms > slowest: slowest = ms; slow = e.id
		if make_ms > slow_make: slow_make = make_ms; slow_make_id = e.id
		T.check(n != null and n.mesh != null and n.mesh.get_surface_count() > 0, "%s builds a mesh" % e.id)
		if n == null: continue
		var shapes: int = n.body.get_children().filter(func(c: Node) -> bool: return c is CollisionShape3D).size()
		T.check(shapes >= 1 and n.body.collision_layer == Defs.L_TERRAIN, "%s collides (%d boxes)" % [e.id, shapes])
		T.check(n.tris > 300 and n.tris < 90000, "%s has a sensible size (%d triangles)" % [e.id, n.tris])
		T.check(n.mesh.get_surface_count() <= 16, "%s draws in few calls (%d surfaces)" % [e.id, n.mesh.get_surface_count()])
		var loot: int = n.get_children().filter(func(c: Node) -> bool: return c.get_script() != null and c.has_method("interact") and "inv" in c).size()
		T.check(loot >= 1, "%s holds something to search (%d)" % [e.id, loot])
		T.check(n.has_method("scan_info") and str(n.scan_info().get("title", "")) == str(e.name), "%s scans by name" % e.id)
		print("  %-20s %5.1f m  %6d tris  %2d surfaces  %2d boxes  model %3.0f ms  make %4.1f ms" % [e.id, e.depth, n.tris, n.mesh.get_surface_count(), shapes, ms, make_ms])
	T.check(kinds.size() == Layout.KINDS.size(), "every kind was built (%d)" % kinds.size())
	print("  slowest model: %s %.0f ms (a worker thread in the game); slowest make: %s %.1f ms (main thread)" % [slow, slowest, slow_make_id, slow_make])
	T.check(slow_make < 12.0, "making a find on the main thread stays under 12 ms (%.1f)" % slow_make)
	# heavy crates for the lift bag, at the barge and the containers, when the gear system has them
	if ResourceLoader.exists(P.HEAVY):
		for i in 6: P._next_crate()
		var live: Array = P.crates_live()
		T.check(live.size() >= 2, "heavy crates are placed at the barge and the containers (%d)" % live.size())
		T.check(live.all(func(c: Node) -> bool: return c.is_in_group("liftable") and c.has_method("lift")), "they take a lift bag")
		P._drop(P.holding("bp_lift_bag"))
		T.check(P.crates_live().size() < live.size(), "crates at rest go with their find")
		P.build_now(P.holding("bp_lift_bag"))
	# the worker thread path gives the same model
	var e0: Dictionary = P.finds[0]
	var j = P.Job.new(); j.e = e0.duplicate(true)
	var task := WorkerThreadPool.add_task(j.run)
	while not WorkerThreadPool.is_task_completed(task): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var direct := Build.build(e0)
	T.check((j.out.arrays as Dictionary).keys() == (direct.arrays as Dictionary).keys() and (j.out.boxes as Array).size() == (direct.boxes as Array).size(), "a worker thread builds the same find")

func _blueprints(P: Node) -> void:
	for bp: String in BPS:
		var id: String = P.holding(bp)
		T.check(id != "" and str(P.find(id).kind) == BPS[bp], "%s is placed at a %s (%s)" % [bp, BPS[bp], id])
		if id == "": continue
		var e: Dictionary = P.find(id)
		var band: Array = Layout.FIRST[e.kind].d
		T.check(float(e.depth) >= band[0] - 0.01 and float(e.depth) <= band[1] + 0.01, "%s at a sensible depth (%.0f m)" % [id, e.depth])
		var n: Node3D = P.build_now(id)
		var dr: Array = n.get_children().filter(func(c: Node) -> bool: return c.has_method("interact") and "poi" in c)
		T.check(dr.size() == 1, "%s has its drawings" % id)
		if dr.is_empty(): continue
		T.check(not Game.known.has(bp), "%s not known before" % bp)
		dr[0].interact(null, "interact")
		T.check(Game.known.has(bp) and str(Game.known[bp].from) == str(e.name), "%s learned from %s" % [bp, e.name])
		T.check(bool(P.state(id).bp_taken) and (dr[0].interact_info(null).actions as Array).is_empty(), "the tube is empty afterwards")
		T.check(P.state(id).found, "taking the drawings counts as finding the place")
	T.check(P.holding("bp_rov") == "", "no other blueprints placed here")
	Game.known = {}

func _map(P: Node) -> void:
	var l: Array = P.list()
	T.check(l.size() == P.finds.size(), "list has every find")
	var shape := true
	for d: Dictionary in l:
		for k in ["id", "name", "kind", "pos", "radius", "found", "heard"]: shape = shape and d.has(k)
	T.check(shape, "list entries carry id, name, kind, pos, radius, found, heard")
	var trawler: Dictionary = l.filter(func(d: Dictionary) -> bool: return d.id == "trawler_1")[0]
	var car: Dictionary = l.filter(func(d: Dictionary) -> bool: return d.id == "car_1")[0]
	T.check(trawler.name == "Large metal echo" and car.name == "Unknown echo", "unfound finds are echoes (%s, %s)" % [trawler.name, car.name])
	var heard := []
	var f := func(id: String) -> void: heard.append(id)
	Events.discovered.connect(f)
	P.hear("car_1")
	T.check(P.label("car_1") == "Sunken car" and not P.state("car_1").found, "heard of: named, not found")
	P.discover("trawler_1"); P.discover("trawler_1")
	T.check(heard.count("poi:trawler_1") == 1 and P.state("trawler_1").found and P.label("trawler_1") == str(P.find("trawler_1").name), "discover once, by name")
	Events.discovered.disconnect(f)
	var n: Node3D = P.build_now("car_2")
	Events.scanned.emit(str(n.scan_info().id))
	T.check(P.state("car_2").found, "the scanner on a find names it")
	P._drop("car_2")

func _save_load(P: Node, avoid: Array) -> void:
	var id: String = P.holding("bp_lift_bag")
	var n: Node3D = P.build_now(id)
	var l: Node = n.loots.values()[0]
	var inv: Inventory = l.inv
	var first: Dictionary = {}
	for s: Dictionary in inv.slots: if not s.is_empty(): first = s; break
	inv.remove(first.id, int(first.count))
	var key: String = n.scraps.keys()[0]
	n.scraps[key].mine(100.0)
	var left: int = n.scraps[key].left
	P.state(id).bp_taken = true
	P.discover("mooring_2"); P.hear("lifeboat_3")
	var c: Dictionary = P.caches[2]
	P.dig(c.pos)
	var data := {}
	P._save(data)
	T.check(data.has("pois"), "pois saves under its own key")
	# a fresh game of the same world, then the save on top
	P.setup(1337, avoid)
	T.check(not P.state("mooring_2").found and not (P.caches[2] as Dictionary).dug, "a new game starts clean")
	P._load(data)
	T.check(P.state("mooring_2").found and P.state("lifeboat_3").heard and not P.state("lifeboat_3").found, "found and heard come back")
	T.check(bool(P.state(id).bp_taken), "taken drawings stay taken")
	T.check((P.caches[2] as Dictionary).dug and P.dig(c.pos).is_empty(), "a dug cache stays dug")
	var n2: Node3D = P.build_now(id)
	var inv2: Inventory = n2.loots[l.key].inv
	T.check(inv2.count(first.id) == 0, "what was taken from a crate stays taken")
	T.check(n2.scraps[key].left == left, "cut scrap stays cut (%d)" % left)
	# freeing a find and making it again keeps its state too
	P._drop(id)
	var n3: Node3D = P.build_now(id)
	T.check(n3.scraps[key].left == left and n3.loots[l.key].inv.count(first.id) == 0, "a find made again remembers")

## A save from before the finds were spread out: it has no plan in it, and its world was laid out the first way.
func _old_saves(P: Node, avoid: Array) -> void:
	for sd: int in [1337, 7]:
		if sd != 1337: WorldGen.setup(sd)
		P.setup(sd, avoid)
		var now: Array = P.finds.duplicate(true); P._lay(true); var old: Array = P.finds.duplicate(true); var moved := 0
		for e: Dictionary in now:
			for o: Dictionary in old: if o.id == e.id and (o.pos as Vector3).distance_to(e.pos) > 5.0: moved += 1
		T.check(old.size() < now.size() and moved > 5, "seed %d: the first plan is a different one (%d finds, %d now, %d moved)" % [sd, old.size(), now.size(), moved])
		# play in that world: one plan taken, one cache dug, one box emptied; then the save as the old code wrote it
		P.state("research_lander_0").bp_taken = true; P.state("research_lander_0").found = true; P.discover("containers_0"); P.hear("trawler_1")
		var dug: Vector3 = P.caches[3].pos; P.dig(dug); var n: Node3D = P.build_now("containers_0"); var key: String = n.loots.keys()[0]; var inv: Inventory = n.loots[key].inv
		for s: Dictionary in inv.slots.duplicate(true): if not s.is_empty(): inv.remove(s.id, int(s.count))
		var data := {}; P._save(data); (data.pois as Dictionary).erase("plan"); (data.pois as Dictionary).erase("caches"); data = bytes_to_var(var_to_bytes(data))
		P.setup(sd, avoid); P._load(data)
		var same: bool = P.finds.size() == old.size()
		for i in mini(old.size(), P.finds.size()): same = same and P.finds[i].id == old[i].id and (P.finds[i].pos as Vector3).is_equal_approx(old[i].pos)
		T.check(same, "seed %d: an old save gets its own finds back, where they were" % sd)
		_kept(P, sd, dug, key, "old save")
		# saved again it carries its plan, and loads the same whatever the layout does by then
		data = {}; P._save(data); data = bytes_to_var(var_to_bytes(data)); T.check((data.pois.plan as Array).size() == old.size() and not (data.pois.caches as Array).is_empty(), "the plan is in the save now")
		P.setup(sd, avoid); P._load(data); same = P.finds.size() == old.size()
		for i in mini(old.size(), P.finds.size()): same = same and P.finds[i] == old[i]
		T.check(same, "seed %d: and comes back out of it exactly" % sd); _kept(P, sd, dug, key, "saved again")
		var made := 0
		for e: Dictionary in P.finds: if e.id in ["survey_camp_0", "dive_ship_0", "debris_6", "containers_4"]: made += int(P.build_now(e.id) != null)
		T.check(made == 4, "its finds can still be made")
	WorldGen.setup(1337); P.setup(1337, avoid)
func _kept(P: Node, sd: int, dug: Vector3, key: String, what: String) -> void:
	T.check(P.state("research_lander_0").bp_taken and P.state("containers_0").found and P.state("trawler_1").heard, "seed %d, %s: taken, found and heard are kept" % [sd, what])
	T.check(P.dig(dug).is_empty() and P.buried_near(dug, 3.0).is_empty(), "seed %d, %s: the dug cache is gone for good" % [sd, what])
	var left := 0
	var n: Node3D = P.build_now("containers_0")
	for s: Dictionary in n.loots[key].inv.slots: left += int(not s.is_empty())
	T.check(left == 0, "seed %d, %s: the emptied box is empty" % [sd, what])
	for bp: String in ["bp_detector", "bp_lift_bag", "bp_sonar_mast", "bp_chamber"]:
		var id: String = P.holding(bp); T.check(id != "" and not P.state(id).bp_taken, "seed %d, %s: %s can still be had" % [sd, what, bp])

func _logs(P: Node) -> void:
	var logs: Dictionary = LOGS.data()
	var ids := {}
	for e: Dictionary in P.finds: ids[e.id] = true
	var ok := true; var hears_ok := true; var voice := true
	for id: String in logs:
		var d: Dictionary = logs[id]
		for k in ["title", "author", "date", "site", "text"]: ok = ok and d.has(k)
		ok = ok and ids.has(str(d.site))
		for h: String in d.get("hears", []): hears_ok = hears_ok and ids.has(h)
		voice = voice and not str(d.text).contains("!") and str(d.text).length() < 480
	T.check(ok, "every poi log has the fields and names a real find")
	T.check(hears_ok, "logs only point at real finds")
	T.check(voice, "logs are short and dry")
	var old: Dictionary = preload("res://data/logs/logs.gd").data()
	T.check(logs.keys().all(func(k: String) -> bool: return not old.has(k)), "no log id clashes with logs.gd")
	P.read("camp_board")
	T.check(P.state("research_lander_0").heard, "reading the camp board puts the lander on the map")
	T.check(P.log_read("camp_board"), "the log counts as read")

func _loot() -> void:
	var ok := true
	for table: String in Loot.TABLES:
		for depth: float in [30.0, 150.0, 500.0]:
			var a := Loot.roll(table, depth, 77); var b := Loot.roll(table, depth, 77)
			ok = ok and a == b and not a.is_empty()
			for id: String in a: ok = ok and Registry.items.has(id)
	T.check(ok, "every loot table rolls real items, the same way twice")
	var deep := Loot.roll("gas", 200.0, 5)
	var mix: Array = (deep.get("bottle_small", {}) as Dictionary).get("mix", [])
	T.check(mix.size() >= 4 and float(mix[3]) > 0.0, "a deep diver's bottle holds a helium mix")
