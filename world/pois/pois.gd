extends Node3D
## Points of interest: forty to seventy small finds across the seabed (trawlers, an aircraft, lifeboats, containers, survey
## camps, landers, hydrophone lines, a salvage barge, the dive ship Halcyon, cable repeaters, moorings, cave divers' caches,
## a schooner, cars, debris fields) and the caches buried in the sand round them, which only the metal detector finds.
## Where everything lies is worked out from the seed (layout.gd); a find is modelled on a worker thread (build.gd) when the
## diver comes within BUILD_AT and freed beyond FREE_AT. Five finds hold placed blueprints (layout.gd FIRST).
##   list() -> Array[{id, name, kind, pos, radius, found, heard, depth}]    discover(id)    hear(id)    find(id) -> Dictionary
##   buried_near(pos, radius) -> Array[Vector3]    dig(pos) -> Dictionary (the items, already handed to the player)
##   holding(bp) -> String (id of the find that holds a blueprint)    node(id) -> Node3D (when built)
## Salvage parts (docs/ROUND4.md 4C), one of each, bolted to a find:
##   salvage_list() -> Array[{item, find_id, pos, heavy, state ("" on its wreck, "loose", "taken")}]
##   nearest_salvage(from, pocket_only) -> the nearest one still on its wreck, or {}    unbolt(item) -> bool
signal poi_found(id: String)
signal poi_heard(id: String)
signal cache_dug(pos: Vector3, items: Dictionary)

const Layout := preload("res://world/pois/layout.gd")
const Build := preload("res://world/pois/build.gd")
const Poi := preload("res://world/pois/poi.gd")
const Loot := preload("res://world/pois/loot.gd")
const Part := preload("res://world/finds/salvage_part.gd")
const SEE_PART := 14.0                     ## m: a part this close is noticed
const Kit := preload("res://world/pois/kit.gd")
const Wayside := preload("res://world/pois/wayside.gd")
const LOGS := preload("res://data/logs/pois.gd")
const BUILD_AT := 250.0                    ## m: model a find when the diver is this close
const FREE_AT := 285.0                     ## m: free it beyond this (a gap, so it does not flicker at the edge)
const FOUND_AT := 15.0                     ## m: seen from this far beyond the middle part of a find
const DIG_REACH := 2.6                     ## m: a dig finds a cache this close
const MAX_JOBS := 2                        ## finds modelled at once on worker threads
const LARGE := "Large metal echo"
const UNKNOWN := "Unknown echo"
## The first find of each kind teaches itself with one line.
const TEACH := {
	"trawler": "Trawlers kept stores in the galley and spares in the wheelhouse.",
	"aircraft": "Survey aircraft carried their instruments in the cabin.",
	"lifeboat": "Lifeboats carry rations, water, flares and a first aid kit.",
	"containers": "Sprung containers spill their cargo. Search what fell out.",
	"survey_camp": "Survey camps leave chests, cases and spare gas behind.",
	"research_lander": "Landers carry batteries and instruments. The recorder says where it came from.",
	"sonar_array": "The junction can holds the line's electronics.",
	"salvage_barge": "Salvage crews kept their tools in the deck lockers.",
	"dive_ship": "Dive ships carried a workshop and a medical lock on the chamber.",
	"cable_repeater": "Repeaters keep copper and boards in their splice boxes.",
	"mooring": "Mooring chain cuts into good salvage.",
	"diver_cache": "Cave divers stage gas on the line. Read a bottle before you breathe it.",
	"schooner": "Old wrecks are mostly copper, glass and ballast now.",
	"car": "Cars went down with whatever was in the boot.",
	"debris": "Debris fields are worth cutting for salvage.",
}
const DESCRIBE := {
	"trawler": "Side trawler, about 22 m. Gallows still rigged, net still on deck. She went down with her gear on the bottom.",
	"aircraft": "Twin-engined survey aircraft. Magnetometer boom on the tail. Ditched and sank whole.",
	"lifeboat": "Ship's lifeboat. Nobody in it.",
	"containers": "Twenty-foot containers off a deck cargo. Some doors sprung.",
	"survey_camp": "Northline seabed survey camp. Shelter dome, lamp, survey lines. Left in a hurry or not at all.",
	"research_lander": "University benthic lander. The acoustic release never fired.",
	"sonar_array": "Northline hydrophone line. Junction can, mast, hydrophones on the mud.",
	"salvage_barge": "Brekke Subsea salvage barge with a lattice crane. Lift bags still rigged.",
	"dive_ship": "Dive support vessel, 36 m. Deck chamber, bell, A-frame. Lying on the slope edge.",
	"cable_repeater": "Repeater on the KESTREL cable. Housing intact.",
	"mooring": "Concrete mooring sinker and chain.",
	"diver_cache": "A cave team's staged gas, clipped to a line.",
	"schooner": "Wooden schooner, nineteenth century. Frames, ballast, copper sheathing. A reef now.",
	"car": "A saloon car. Lost overboard, by the look of it.",
	"debris": "Wreckage spread over the sand.",
}

var _seed := 0
var _old := false                          ## laid out as in saves from before the plan was saved
var _avoid: Array = []
var _cave_list: Array = []
var finds: Array = []                      ## plan entries (layout.gd), in placement order
var caches: Array = []                     ## {pos, seed, near, dug}
var _by_id := {}
var _st := {}                              ## id -> {found, heard, loot: {key: Inventory}, scrap: {key: int}, bp_taken}
var _nodes := {}                           ## id -> Poi, built
var _jobs := {}                            ## id -> [task id, Job]
var _done: Array = []                      ## finished jobs waiting for the main thread
var _logs := {}
var _read := {}                            ## logs read here when the sites system does not know them
var _taught := {}
var _t := 0.0
var _dug_any := false
var salvage := {}                          ## item id -> find id (layout.gd salvage)
var salvage_state := {}                    ## item id -> "loose" (heavy, unbolted) or "taken"; absent: still on its wreck
var _parts := {}                           ## item id -> SalvagePart on a built find
var streaming := true                      ## tests turn this off and build by hand
var way: Node3D                            ## the small things between the finds (wayside.gd)
var _crates := {}                          ## crate id -> HeavyCrate (world/finds/heavy_crate.gd), live
var _crate_q: Array = []                   ## [crate id, poi id, floor point] waiting for the diver to come near
const HEAVY := "res://world/finds/heavy_crate.gd"
const CRATE_AT := 120.0                    ## m: heavy crates are made this close (each costs a few ms to make)

## A find being modelled on a worker thread. Plain data in, plain data out.
class Job extends RefCounted:
	var e: Dictionary
	var out: Dictionary
	func run() -> void: out = Build.build(e)

func _ready() -> void:
	way = Wayside.new(); way.pois = self; add_child(way)
	_logs = LOGS.data()
	var avoid: Array = []
	var cave_list: Array = []
	var sites := Game.sys("sites")
	if sites and sites.has_method("list"):
		for s: Variant in sites.list():
			if s is Dictionary and (s as Dictionary).get("pos") is Vector3: avoid.append([s.pos, float(s.get("radius", 14.0))])
	var caves := Game.sys("caves")
	if caves and caves.has_method("list"):
		for c: Variant in caves.list():
			if c is Dictionary and (c as Dictionary).get("pos") is Vector3:
				avoid.append([c.pos, float(c.get("radius", 30.0))]); cave_list.append([c.pos, float(c.get("radius", 30.0)), str(c.get("id", ""))])
	setup(Game.seed_, avoid, cave_list)
	Events.game_saving.connect(_save); Events.game_loading.connect(_load); Events.discovered.connect(_on_discovered)
	Events.scanned.connect(_on_scanned); Events.salvage_taken.connect(_on_salvage_taken)

## Works out every find and cache. Called from _ready; tests call it again with their own world.
func setup(seed_: int, avoid: Array, cave_list: Array = []) -> void:
	_avoid = avoid; _cave_list = cave_list; _seed = seed_
	_lay(false)
func _lay(old: bool) -> void:
	var plan := Layout.plan(_seed, _avoid, _cave_list, old)
	_use(plan, Layout.caches(_seed, plan, _avoid)); _old = old
## Makes `plan` and `buried` the finds and caches of this world, all untouched.
func _use(plan: Array, buried: Array) -> void:
	_clear_nodes(); _old = false
	finds = plan; caches = buried
	finds.append_array(Layout.extras(_seed, finds, _avoid + _built()))       # saves from before them get these; no other find moves
	way.reset()
	salvage = Layout.salvage(finds); salvage_state.clear()
	_by_id.clear(); _st.clear()
	for e: Dictionary in finds:
		_by_id[e.id] = e
		_st[e.id] = {"found": false, "heard": false, "loot": {}, "scrap": {}, "bp_taken": false}
		if e.kind == "diver_cache" and int(e.i) < _cave_list.size():               # the line runs off toward the cave
			var to: Vector3 = _cave_list[int(e.i)][0] - (e.pos as Vector3)
			e["aim"] = Basis(Vector3.UP, float(e.yaw)).inverse() * to
	var caves := Game.sys("caves")
	if caves and caves.has_method("inside"): caches = caches.filter(func(c: Dictionary) -> bool: return not caves.inside(c.pos))
	for c: Dictionary in caches: c["dug"] = false
	_read.clear(); _taught.clear(); _dug_any = false

## What the player has built so far, as places to keep clear of: a find that is new to an old save must not land on somebody's base.
func _built() -> Array:
	var spots := {}; var note := func(p: Vector3) -> void: spots[Vector2i(roundi(p.x / 8.0), roundi(p.z / 8.0))] = true
	for s: Structure in Sim.structures.values():
		for k: Vector4i in s.panels: note.call(s.to_world(Structure.face_center(k)))
		for d: Device in s.devices.values(): note.call(d.world_pos())
	return spots.keys().map(func(c: Vector2i) -> Array: return [Vector3(c.x * 8.0, 0, c.y * 8.0), 8.0])

func start(is_new: bool) -> void:
	prewarm()
	if not is_new: _restore_plan(Game.pending_load.get("pois", {}))
	_clear_ground()
func _clear_ground() -> void:
	var terrain := Game.sys("terrain")
	if terrain and terrain.has_method("clear_area"):
		for e: Dictionary in finds:
			if e.kind != "cable_repeater": terrain.clear_area(e.pos, maxf(float(e.r) * 0.8, 4.0))

## Makes the shared prop meshes, materials and the glyph atlas now, at load, so the first find made in play does not hitch.
func prewarm() -> void:
	for style: String in ["crate", "case", "bag", "suitcase", "locker", "drum", "chest", "tube", "papers", "clipboard", "tag", "plate", "jar", "box"]: Poi.prop_mesh(style)
	for v in 4: Poi.scrap_mesh(v)
	for key: String in ["vc:paint", "vc:rubber", "vc:matte", "rust", "steel", "steel_dark", "brass", "glass", "glass_dark", "hazard", "grate"]: Kit.resolve(key)
	var k := MeshKit.new(); DevKit.text(k, "PREWARM", Vector3.ZERO, Vector3.ZERO, 0.1); k.mesh()
	if ResourceLoader.exists(HEAVY):
		var crate: GDScript = load(HEAVY)
		if crate.can_instantiate(): crate.call("warm")

func _exit_tree() -> void:
	for id: String in _jobs: WorkerThreadPool.wait_for_task_completion(_jobs[id][0])
	_jobs.clear(); _done.clear()

# ---- the map ----------------------------------------------------------------------------------------------------------------
func list() -> Array:
	var out: Array = []
	for e: Dictionary in finds:
		var s: Dictionary = _st[e.id]
		out.append({"id": e.id, "name": label(e.id), "kind": e.kind, "pos": e.pos, "radius": float(e.r), "found": s.found, "heard": s.heard, "depth": float(e.depth)})
	return out
func find(id: String) -> Dictionary: return _by_id.get(id, {})
func node(id: String) -> Node3D: return _nodes.get(id)
func state(id: String) -> Dictionary: return _st.get(id, {})
## What the map calls a find: its name once found or heard of, else what a sonar would make of it.
func label(id: String) -> String:
	var e: Dictionary = _by_id.get(id, {})
	if e.is_empty(): return ""
	var s: Dictionary = _st[id]
	if s.found or s.heard: return str(e.name)
	return LARGE if bool(e.big) else UNKNOWN
func describe(e: Dictionary) -> String: return str(DESCRIBE.get(str(e.get("kind", "")), ""))
## The find that holds a placed blueprint, or "".
func holding(bp: String) -> String:
	for e: Dictionary in finds: if str(e.bp) == bp: return str(e.id)
	return ""

func discover(id: String) -> void:
	if not _st.has(id) or _st[id].found: return
	_st[id].found = true; _st[id].heard = true
	var e: Dictionary = _by_id[id]
	Events.discovered.emit("poi:" + id); poi_found.emit(id)
	_toast("Found: %s." % e.name, "good")
	if not _taught.has(e.kind):
		_taught[e.kind] = true
		if TEACH.has(e.kind): _toast(TEACH[e.kind], "info")

func hear(id: String) -> void:
	if not _st.has(id) or _st[id].heard: return
	_st[id].heard = true
	poi_heard.emit(id)

func drawings_taken(id: String) -> void:
	var e: Dictionary = _by_id.get(id, {})
	if e.is_empty() or str(e.bp) == "": return
	var learned := Game.learn(str(e.bp), str(e.name))
	if not learned: _toast("Nothing in these drawings you do not know.", "info")
	elif Events.learned.get_connections().is_empty(): _toast("Drawings: %s." % _unlocks(str(e.bp)), "good")
func _unlocks(bp: String) -> String:
	var ids: Array = Registry.blueprints().get(bp, [])
	if ids.is_empty(): return bp.trim_prefix("bp_").replace("_", " ")
	var names := PackedStringArray()
	for i: String in ids:
		var d: Dictionary = Registry.device(i)
		names.append(str(d.get("name", Registry.item_name(i))))
	return ", ".join(names)

# ---- buried caches ------------------------------------------------------------------------------------------------------------
## Undug caches within `radius` of `pos`.
func buried_near(pos: Vector3, radius: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var r2 := radius * radius
	for c: Dictionary in caches:
		if not c.dug and (c.pos as Vector3).distance_squared_to(pos) <= r2: out.append(c.pos)
	return out

## Digs at `pos`: the nearest undug cache within DIG_REACH is opened and gone for good. Returns the items (id -> count), or {}
## when nothing is buried here. The metal detector (player/tools/detector_tool.gd) hands the items over itself, with the silt
## and the sound; any other caller passes give = true and the player gets them here (dropped beside him if pockets are full).
func dig(pos: Vector3, give := false) -> Dictionary:
	var best: Dictionary = {}; var bd := DIG_REACH
	for c: Dictionary in caches:
		if c.dug: continue
		var p: Vector3 = c.pos
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d < bd and absf(p.y - pos.y) < 3.5: bd = d; best = c
	if best.is_empty(): return {}
	best.dug = true
	var items := Loot.roll("cache", -float((best.pos as Vector3).y), int(best.seed))
	var pl := Game.player
	if give and pl and is_instance_valid(pl) and pl.has_method("give"):
		for id: String in items:
			var v: Variant = items[id]
			if v is Dictionary: pl.give(id, 1, v)
			else: pl.give(id, int(v))
		var fx := Game.sys("fx")
		if fx and fx.has_method("burst"): fx.burst("silt", best.pos, Vector3.UP, 1.4)
		Sfx.play("pickup", best.pos)
	Events.discovered.emit("cache:%d,%d" % [roundi((best.pos as Vector3).x), roundi((best.pos as Vector3).z)])
	if not _dug_any:
		_dug_any = true
		_toast("Something was buried here. There will be more along the old lines.", "info")
	cache_dug.emit(best.pos, items)
	return items

# ---- logs (Props.Note reads through here) ---------------------------------------------------------------------------------------
func log_entry(id: String) -> Dictionary:
	var s := Game.sys("sites")
	if s and s.has_method("log_entry"):
		var d: Dictionary = s.log_entry(id)
		if not d.is_empty(): return d
	return _logs.get(id, {})
func log_read(id: String) -> bool:
	var s := Game.sys("sites")
	if s and s.has_method("log_entry") and not (s.log_entry(id) as Dictionary).is_empty(): return s.log_read(id)
	return _read.has(id)
func read(id: String) -> void:
	var s := Game.sys("sites")
	if s and s.has_method("read") and s.has_method("log_entry") and not (s.log_entry(id) as Dictionary).is_empty():
		s.read(id)
	elif _logs.has(id):                                            # the sites system does not load this folder: read it out ourselves
		if not _read.has(id): _read[id] = Sim.time; Events.discovered.emit("log:" + id)
		Sfx.play("pickup")
		var e: Dictionary = _logs[id]; Events.radio.emit(str(e.get("author", "")), str(e.get("text", "")))
	_hears(id)
## A log that names other finds puts them on the map.
func _hears(log_id: String) -> void:
	var e: Dictionary = _logs.get(log_id, {})
	for id: String in e.get("hears", []): hear(id)
func _on_discovered(what: String) -> void:
	if what.begins_with("log:"): _hears(what.trim_prefix("log:"))
## The scanner put on a find names it, from as far as the scanner reaches.
func _on_scanned(what: String) -> void:
	if what.begins_with("poi:"): discover(what.trim_prefix("poi:"))

# ---- streaming ----------------------------------------------------------------------------------------------------------------
func _eye() -> Vector3:
	var p: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	if p and is_instance_valid(p) and p.is_inside_tree(): return p.call("viewpoint") if p.has_method("viewpoint") else p.global_position
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam else Vector3.INF

func _process(dt: float) -> void:
	_collect()
	if not _done.is_empty():                                       # one find made per frame: no hitch when several finish together
		var j: Job = _done.pop_front()
		var at := _eye()
		if at != Vector3.INF and at.distance_to(j.e.pos) < FREE_AT and not _nodes.has(j.e.id): _make(j.e, j.out)
	if not _crate_q.is_empty(): _next_crate()
	_t -= dt
	if _t > 0.0 or not streaming: return
	_t = 0.25
	var at := _eye()
	if at == Vector3.INF: return
	for k in MAX_JOBS - _jobs.size():                             # the nearest finds not yet made, MAX_JOBS on worker threads at once
		var best := ""; var bd := BUILD_AT
		for e: Dictionary in finds:
			var d := at.distance_to(e.pos)
			if d < bd and not _nodes.has(e.id) and not _jobs.has(e.id) and not _queued(e.id): bd = d; best = e.id
		if best == "": break
		_submit(_by_id[best])
	for e: Dictionary in finds:
		if _nodes.has(e.id) and at.distance_to(e.pos) > FREE_AT: _drop(e.id)
	if Game.state == Game.State.PLAYING and Game.player and is_instance_valid(Game.player):
		for e: Dictionary in finds:
			if not _st[e.id].found and at.distance_to(e.pos) < float(e.r) * 0.6 + FOUND_AT: discover(e.id)
		_notice_parts(at)

func _queued(id: String) -> bool:
	for j: Job in _done: if j.e.id == id: return true
	return false

func _submit(e: Dictionary) -> void:
	var j := Job.new(); j.e = _plan_for(e)
	_jobs[e.id] = [WorkerThreadPool.add_task(j.run, false, "poi " + str(e.id)), j]

func _collect() -> void:
	if _jobs.is_empty(): return
	for id: String in _jobs.keys():
		var t: int = _jobs[id][0]
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			_done.append(_jobs[id][1]); _jobs.erase(id)

func _make(e: Dictionary, out: Dictionary) -> Node3D:
	var n: Node3D = Poi.new()
	n.id = e.id; n.kind = e.kind; n.title = e.name; n.e = e; n.st = _st[e.id]; n.sites = self; n.name = str(e.id)
	add_child(n); _nodes[e.id] = n
	n.make(out)
	_mount_parts(n, e)
	return n

func _drop(id: String) -> void:
	var n: Node3D = _nodes.get(id)
	_nodes.erase(id)
	if n and is_instance_valid(n): n.stash(); n.queue_free()
	_crate_q = _crate_q.filter(func(q: Array) -> bool: return q[1] != id)
	for cid: String in _crates.keys():                             # crates on a lift bag or towed away stay; GearWorld keeps the rest
		var c: Variant = _crates[cid]                    # a part crate frees itself when it gets home
		if not is_instance_valid(c): _crates.erase(cid); continue
		if (cid.begins_with("poi:%s:" % id) or cid.ends_with(":" + id)) and not (c.has_method("moved") and c.moved()): c.queue_free(); _crates.erase(cid)

# ---- salvage parts ------------------------------------------------------------------------------------------------------------
## The plan entry as the worker models it: told which salvage part hangs there, so the wreck leaves room for it.
func _plan_for(e: Dictionary) -> Dictionary:
	var c := e.duplicate(true)
	for item: String in salvage: if salvage[item] == e.id: c["salvage"] = item
	return c

func _mount_parts(n: Node3D, e: Dictionary) -> void:
	for item: String in salvage:
		if salvage[item] != e.id: continue
		var p: StaticBody3D = Part.new()
		p.setup(self, item, str(e.id), Part.mount(item, e)); n.add_child(p)
		_parts[item] = p
		var state := str(salvage_state.get(item, ""))
		if state != "": p.strip()
		if state == "loose": _hang(item, p)

## A heavy part off its bolts is a crate for the lift bag: it hangs where it was until somebody floats it away.
func _hang(item: String, p: Node3D) -> void:
	var s: GDScript = load(HEAVY)
	var cid := "salvage:%s:%s" % [item, salvage[item]]
	var fresh: bool = s.call("live", cid) == null and not (GearWorld.it and GearWorld.it.crates.has(cid))
	var at: Vector3 = p.global_position
	var c: Node3D = s.call("place", self, at - Vector3(0, 0.31, 0), {item: 1}, cid, Registry.item_name(item))
	if c == null or c.is_queued_for_deletion(): return
	p.loosen()
	if fresh:                                                  # swung down on its last chain, or tipped off its bed: nobody takes it for a bolted one
		c.hanging = true; var tipped := item == "part_motor_winch"
		c.global_transform = Transform3D(p.global_basis * (Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, 0.9)), at + (p.global_basis.x * 0.55 + Vector3(0, -0.16, 0) if tipped else Vector3(0, -0.27, 0)))
		if c.has_method("_show"): c._show()
	_crates[cid] = c

## Takes a part off its wreck: small ones into the pockets, heavy ones left hanging for a lift bag.
func unbolt(item: String, by: Node = null) -> bool:
	if not salvage.has(item) or salvage_state.has(item): return false
	var p: Node3D = _parts.get(item)
	Sfx.play("part_out", p.global_position if p and is_instance_valid(p) else null)
	if p and is_instance_valid(p): p.drop_bolts(); p.strip()
	discover(str(salvage[item]))
	if bool(Registry.item(item).get("heavy", false)):
		salvage_state[item] = "loose"
		if p and is_instance_valid(p): _hang(item, p)
		_toast("%s is off its bolts. Too heavy to carry: put a lift bag on it, or bring a boat with a locker beside it." % Registry.item_name(item), "info")
		return true
	salvage_state[item] = "taken"
	var pl: Node = by if by else Game.player
	if pl and is_instance_valid(pl) and pl.has_method("give"): pl.give(item, 1)
	_toast("%s in your pockets." % Registry.item_name(item), "good")
	Events.salvage_taken.emit(item, str(salvage[item]))
	return true

func _on_salvage_taken(item: String, _find_id: String) -> void:
	if salvage.has(item): salvage_state[item] = "taken"

## Where a part is bolted, in the world. Known without the find being built.
func salvage_pos(item: String) -> Vector3:
	var e: Dictionary = _by_id.get(salvage.get(item, ""), {})
	if e.is_empty(): return Vector3.INF
	return Part.world_xf(e, Part.mount(item, e)).origin

func salvage_list() -> Array:
	var out: Array = []
	for item: String in salvage:
		out.append({"item": item, "find_id": salvage[item], "pos": salvage_pos(item), "heavy": bool(Registry.item(item).get("heavy", false)), "state": str(salvage_state.get(item, ""))})
	return out

func nearest_salvage(from: Vector3, pocket_only := true) -> Dictionary:
	var best := {}; var far := INF
	for d: Dictionary in salvage_list():
		if d.state != "" or (pocket_only and d.heavy): continue
		var m := from.distance_to(d.pos)
		if m < far: far = m; best = d
	return best

## The first part a diver comes near says what it is, once.
func _notice_parts(at: Vector3) -> void:
	if _taught.has("salvage_seen"): return
	for item: String in _parts:
		var p: Variant = _parts[item]
		if not is_instance_valid(p) or salvage_state.has(item) or (p as Node3D).global_position.distance_to(at) > SEE_PART: continue
		_taught["salvage_seen"] = true
		var text := "That %s is better than anything you can make. Unbolt it." % str(Part.NOUNS[item])
		var story := Game.sys("story")
		if story and story.has_method("radio_up") and story.radio_up(): Events.radio.emit("Marigold", text)
		else: _toast(text, "good")
		return

# ---- heavy crates (world/finds/heavy_crate.gd, made by the gear system) ----------------------------------------------------------
## A find asks for a crate at `at` (world, on the floor). It is made when the diver comes within CRATE_AT, one per frame.
func want_crate(poi_id: String, key: String, at: Vector3) -> void:
	var cid := "poi:%s:%s" % [poi_id, key]
	if _crates.has(cid) and is_instance_valid(_crates[cid]): return
	for q: Array in _crate_q: if q[0] == cid: return
	_crate_q.append([cid, poi_id, at])
func _next_crate() -> void:
	if not ResourceLoader.exists(HEAVY): _crate_q.clear(); return
	var at := _eye()
	for i in _crate_q.size():
		var q: Array = _crate_q[i]
		if not streaming or (at != Vector3.INF and at.distance_to(q[2]) < CRATE_AT):
			_crate_q.remove_at(i)
			_place_crate(q[0], q[1], q[2])
			return
func _place_crate(cid: String, poi_id: String, at: Vector3) -> Node:
	var s: Variant = load(HEAVY)
	if not (s is GDScript and (s as GDScript).can_instantiate()): return null
	var e: Dictionary = _by_id.get(poi_id, {})
	var items := Loot.roll("heavy", float(e.get("depth", 100.0)), hash(cid + str(e.get("seed", 0))))
	for k: String in items.keys(): if not items[k] is int: items.erase(k)
	var c: Variant = (s as GDScript).call("place", self, at, items, cid, "Banded crate")
	if c is Node: _crates[cid] = c
	return c if c is Node else null
## Live heavy crates (tests).
func crates_live() -> Array: return _crates.values().filter(func(c: Variant) -> bool: return is_instance_valid(c))

func _clear_nodes() -> void:
	for id: String in _nodes.keys(): _drop(id)

## Models and makes one find right now, on this thread (tests and pictures).
func build_now(id: String) -> Node3D:
	if _nodes.has(id): return _nodes[id]
	if not _by_id.has(id): return null
	return _make(_by_id[id], Build.build(_plan_for(_by_id[id])))

# ---- saving -------------------------------------------------------------------------------------------------------------------
func _save(data: Dictionary) -> void:
	for id: String in _nodes: (_nodes[id] as Node).stash()
	var found: Array = []; var heard: Array = []; var bp: Array = []; var loot := {}; var scrap := {}
	for id: String in _st:
		var s: Dictionary = _st[id]
		if s.found: found.append(id)
		if s.heard: heard.append(id)
		if s.bp_taken: bp.append(id)
		if not (s.loot as Dictionary).is_empty():
			var l := {}
			for k: String in s.loot: l[k] = (s.loot[k] as Inventory).to_data()
			loot[id] = l
		if not (s.scrap as Dictionary).is_empty(): scrap[id] = (s.scrap as Dictionary).duplicate()
	var dug: Array = []
	for c: Dictionary in caches: if c.dug: dug.append(c.pos)
	data["pois"] = {"plan": finds.duplicate(true), "caches": caches.duplicate(true), "found": found, "heard": heard, "bp": bp, "loot": loot, "scrap": scrap, "dug": dug, "read": _read.duplicate(), "taught": _taught.keys(), "dug_any": _dug_any, "salvage": salvage_state.duplicate(), "way": way.taken.keys()}

## A save keeps the places its world was laid out with, so a later layout never moves what somebody has already found. Saves from
## before that get the first plan again, worked out from the seed. True when the finds changed.
func _restore_plan(d: Dictionary) -> bool:
	if d.is_empty(): return false
	var was: Array = finds.map(func(e: Dictionary) -> Vector3: return e.pos)
	if d.has("plan"): _use((d.plan as Array).duplicate(true), (d.get("caches", []) as Array).duplicate(true))
	elif not _old: _lay(true)
	return was != finds.map(func(e: Dictionary) -> Vector3: return e.pos)

func _load(data: Dictionary) -> void:
	var d: Dictionary = data.get("pois", {})
	if d.is_empty(): return
	if _restore_plan(d): _clear_ground()
	_clear_nodes()
	for id: String in _st:
		var s: Dictionary = _st[id]
		s.found = false; s.heard = false; s.bp_taken = false; s.loot = {}; s.scrap = {}
	for id: String in d.get("found", []): if _st.has(id): _st[id].found = true
	for id: String in d.get("heard", []): if _st.has(id): _st[id].heard = true
	for id: String in d.get("bp", []): if _st.has(id): _st[id].bp_taken = true
	var loot: Dictionary = d.get("loot", {})
	for id: String in loot:
		if not _st.has(id): continue
		var l: Dictionary = loot[id]
		for k: String in l:
			var inv := Inventory.new(12, k); inv.from_data(l[k]); _st[id].loot[k] = inv
	var scrap: Dictionary = d.get("scrap", {})
	for id: String in scrap: if _st.has(id): _st[id].scrap = (scrap[id] as Dictionary).duplicate()
	for c: Dictionary in caches: c.dug = false
	for p: Vector3 in d.get("dug", []):
		for c: Dictionary in caches:
			if (c.pos as Vector3).distance_to(p) < 1.0: c.dug = true; break
	_read = (d.get("read", {}) as Dictionary).duplicate()
	_taught.clear()
	for k: String in d.get("taught", []): _taught[k] = true
	_dug_any = bool(d.get("dug_any", false))
	salvage_state = (d.get("salvage", {}) as Dictionary).duplicate()
	way.reset(d.get("way", []))

func _toast(text: String, kind: String) -> void:
	if Game.ui and Game.ui.has_method("toast"): Game.ui.toast(text, kind)
	else: Events.toast.emit(text, kind)
