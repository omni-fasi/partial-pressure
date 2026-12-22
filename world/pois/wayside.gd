extends Node3D
## The small things between the finds: a lost creel, a net still fishing, an octopus at home, old bones, somebody's cairn. One or none in
## every CELL of seabed, chosen by the seed and by what the ground and the depth allow, so no half minute of swimming is empty. Each is
## one shared mesh and one box, there only while the diver is near. Most hold a handful of something. They are not places: they are on
## no map and have no names to find. Kept in the save: which have been emptied.
##   at(cell) -> {} or {cell, kind, v, pos, up, yaw}    pure for a world    take(cell, by)    live() -> Array of the nodes about now
const Shapes := preload("res://world/pois/wayside_kit.gd")
const Kit := preload("res://world/pois/kit.gd")
const Props := preload("res://world/sites/props.gd")
const CELL := 40.0                         ## m of seabed per thing
const CHANCE := 0.92
const SHOW := 72.0                         ## m
const DROP := 88.0
const HOME := 34.0                         ## m round the lander left to the first base
const VARIANTS := 2
## weight; d: depth band, m; low: grass would hide it; every: only in this one of five cells, so two never lie side by side; steep: may have caught on a slope; rock: may lie on bare rock (else sand only); flat: lies along the ground; box: what can be aimed at;
## deed: what the use key does; loot: [item, chance, least, most]
const KINDS := {
	"pot": {"w": 3.0, "d": [9.0, 75.0], "box": Vector3(1.1, 0.6, 0.8), "title": "Lost creel", "text": "Its line still goes up to a float nobody is looking for. Something is moving in it.", "deed": "Open it", "loot": [["raw_fish", 1.0, 1, 2]], "after": "Open. Nothing goes in and stays now."},
	"net": {"steep": true, "every": 2, "w": 4.0, "d": [12.0, 150.0], "rock": true, "box": Vector3(5.6, 2.4, 0.9), "title": "Lost net", "text": "Adrift for years and still fishing.", "deed": "Cut it down", "hold": 1.4, "loot": [["polymer", 1.0, 2, 3]], "gone": true, "say": "The net is down. It will not catch anything else."},
	"anchor": {"steep": true, "rock": true, "every": 0, "w": 4.0, "d": [9.0, 110.0], "box": Vector3(3.0, 1.6, 2.0), "title": "Old anchor", "text": "Iron, hand forged. The ship cut her cable and ran.", "deed": "Break off the loose chain", "hold": 1.0, "loot": [["salvage", 1.0, 2, 3]], "after": "The rest of it is staying here."},
	"reel": {"every": 1, "w": 3.5, "d": [14.0, 900.0], "box": Vector3(1.6, 1.4, 1.1), "title": "Cable drum", "text": "Rolled off a deck in weather. Good copper on it yet.", "deed": "Strip some cable", "hold": 1.0, "loot": [["copper_wire", 1.0, 3, 6]], "after": "Stripped."},
	"jars": {"low": true, "every": 3, "w": 3.5, "d": [10.0, 90.0], "box": Vector3(2.6, 0.7, 2.0), "title": "Stoneware", "text": "Somebody's cargo, two hundred years late.", "deed": "Look in the jars", "loot": [["copper_wire", 0.6, 1, 3], ["glass", 0.7, 1, 2], ["quartz_sand", 0.5, 1, 3]], "after": "Sand, and one annoyed goby."},
	"basket": {"steep": true, "low": true, "w": 1.6, "d": [14.0, 330.0], "rock": true, "box": Vector3(1.2, 0.9, 1.6), "title": "Tool basket", "text": "Slipped its hook. A diver above had a bad day.", "deed": "Pick out the tools", "loot": [["mechanical_parts", 1.0, 1, 1], ["flare", 0.5, 1, 2], ["data_tape", 0.05, 1, 1]], "after": "Empty."},
	"boots": {"low": true, "every": 4, "w": 1.6, "d": [18.0, 420.0], "box": Vector3(3.0, 0.6, 2.6), "title": "Sea boots", "text": "A carton of them, burst. All left feet.", "deed": "Take a few", "loot": [["polymer", 1.0, 1, 2]], "after": "Still all left feet."},
	"drums": {"low": true, "w": 1.0, "d": [20.0, 420.0], "box": Vector3(2.4, 0.9, 1.8), "title": "Drums", "text": "Whatever was in them is long gone.", "deed": "Cut out the good steel", "hold": 1.2, "loot": [["salvage", 1.0, 2, 4]], "after": "Rust, mostly."},
	"cores": {"low": true, "w": 1.5, "d": [18.0, 330.0], "box": Vector3(1.6, 1.5, 1.4), "title": "Survey station", "text": "Cores in a rack, never collected. The empty slot is the interesting one.", "deed": "Take the samples", "loot": [["quartz_sand", 0.6, 1, 3], ["nodule", 0.3, 1, 2], ["glass", 0.6, 1, 1], ["data_tape", 0.08, 1, 1]], "after": "The flag is still up."},
	"sonde": {"steep": true, "w": 1.8, "d": [85.0, 940.0], "rock": true, "box": Vector3(0.9, 3.6, 0.9), "title": "Current meter", "text": "Still counting the tide for people who stopped listening.", "deed": "Take its spare cell", "loot": [["battery_cell", 1.0, 1, 1], ["electronics", 0.25, 1, 1]], "after": "It has enough left to go on blinking.", "lamp": true},
	"cairn": {"w": 1.0, "d": [10.0, 70.0], "rock": true, "box": Vector3(1.6, 1.7, 1.6), "title": "Cairn", "text": "Stones do not stack themselves. There is something under the top one.", "deed": "Look under it", "loot": [["flare", 0.8, 1, 2], ["o2_ampoule", 0.4, 1, 1], ["ration", 0.3, 1, 1]], "after": "You put the stone back."},
	"shells": {"low": true, "w": 2.2, "d": [9.0, 60.0], "flat": true, "box": Vector3(2.8, 0.3, 2.8), "title": "Scallop bed", "text": "They all look at you, in their way.", "deed": "Gather some", "loot": [["coral_lime", 1.0, 2, 4], ["raw_fish", 0.4, 1, 1]], "after": "Enough left to start again."},
	"den": {"rock": true, "low": true, "w": 1.8, "d": [10.0, 130.0], "box": Vector3(1.6, 0.9, 1.9), "title": "Octopus den", "text": "It has swept the step and set out the good glass.", "deed": "Take a shiny thing", "loot": [["mechanical_parts", 0.6, 1, 1], ["glass", 0.7, 1, 1], ["calcite_spar", 0.05, 1, 1]], "after": "It has counted what is missing."},
	"bones": {"w": 1.3, "d": [40.0, 950.0], "flat": true, "box": Vector3(5.2, 1.5, 2.0), "title": "Whale bones", "text": "It fed this ground for years, and does a little yet.", "deed": "Break off some lime", "hold": 1.0, "loot": [["coral_lime", 1.0, 2, 4]], "after": "Leave the rest to the worms."},
	"eggs": {"rock": true, "low": true, "w": 1.2, "d": [10.0, 90.0], "box": Vector3(1.3, 0.5, 1.2), "title": "Squid eggs", "text": "A few thousand of them. Nobody is minding them."},
	"nodules": {"low": true, "w": 2.4, "d": [185.0, 960.0], "flat": true, "box": Vector3(4.0, 0.3, 4.0), "title": "Nodule field", "text": "Manganese. A millimetre in a million years, and nobody in the way.", "deed": "Pick the best", "loot": [["nodule", 1.0, 2, 4]], "after": "Come back in a million years."},
}

var pois: Node                             ## world/pois/pois.gd: where the finds and the places to keep clear of are
var taken := {}                            ## cell -> true
var _plan := {}                            ## cell -> at(), as far as anybody has been
var _live := {}                            ## cell -> Thing
var _arrays := {}                          ## "kind/v" -> surface arrays from the worker
var _meshes := {}                          ## "kind/v" -> ArrayMesh
var _noise: FastNoiseLite
var _task := -1
var _queue: Array[Vector2i] = []
var _last := Vector2i(1 << 20, 0)
var _t := 0.0
var _recheck := false

func _ready() -> void:
	name = "Wayside"
	_task = WorkerThreadPool.add_task(_model, false, "wayside")
	var again := func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: _recheck = true
	Events.built.connect(again); Events.structure_added.connect(again)
func _exit_tree() -> void: _join()
func _join() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
func _model() -> void:
	for kind: String in KINDS: for v in VARIANTS: _arrays["%s/%d" % [kind, v]] = Shapes.build(kind, v)
	_arrays["octopus/0"] = Shapes.build("octopus", 0)

## Another world, or another save of it.
func reset(empty: Array = []) -> void:
	for t: Node in _live.values(): t.queue_free()
	_live.clear(); _plan.clear(); _queue.clear(); taken.clear(); _last = Vector2i(1 << 20, 0)
	for c: Vector2i in empty: taken[c] = true

# ---- what lies where ----------------------------------------------------------------------------------------------------------
func at(c: Vector2i) -> Dictionary:
	if not _plan.has(c): _plan[c] = _lay(c)
	return _plan[c]
func _lay(c: Vector2i) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = hash("%d/way/%d/%d" % [Game.seed_, c.x, c.y])
	if r.randf() > CHANCE: return {}
	var turn := posmod(c.x + 2 * c.y, 5)
	for i in 24:
		var x := (c.x + r.randf_range(0.12, 0.88)) * CELL; var z := (c.y + r.randf_range(0.12, 0.88)) * CELL
		var pick := r.randf(); var yaw := r.randf() * TAU; var v := r.randi() % VARIANTS
		if x * x + z * z < HOME * HOME or absf(x) > WorldGen.X_MAX - 40.0 or z < WorldGen.Z_MIN + 20.0 or z > WorldGen.Z_MAX - 20.0: continue
		var y := WorldGen.height(x, z); var n := WorldGen.normal(x, z)
		var steep := n.y < 0.88
		if n.y < 0.70 or not _free(x, z): continue
		var grass := -y < 44.0 and _weed(x, z, 83.0) > -0.10; var kelp := -y < 72.0 and _weed(x, z, 11.0) > -0.03
		if (grass or kelp) and i < 14: continue                       # somewhere it can be seen, if there is such a place
		var stony: bool = WorldGen.surface(x, z, y, n.y).r > 0.5
		var sum := 0.0; var fit: Array[String] = []
		for kind: String in KINDS:
			var k: Dictionary = KINDS[kind]
			if -y < float(k.d[0]) or -y > float(k.d[1]) or (stony and not k.has("rock")) or (grass and k.has("low")) or (steep and not k.has("steep")) or int(k.get("every", turn)) != turn: continue
			fit.append(kind); sum += float(k.w)
		if fit.is_empty(): continue
		pick *= sum
		for kind in fit:
			pick -= float(KINDS[kind].w)
			if pick <= 0.0: return {"cell": c, "kind": kind, "v": v, "pos": Vector3(x, y, z), "up": Vector3.UP.slerp(n, 1.0 if KINDS[kind].has("flat") else 0.35), "yaw": yaw}
	return {}
## How thick a plant stands here: the noise world/flora.gd lays its patches with, `off` as in its RULES.
func _weed(x: float, z: float, off: float) -> float:
	if _noise == null or _noise.seed != Game.seed_ + 101:
		_noise = FastNoiseLite.new(); _noise.seed = Game.seed_ + 101; _noise.frequency = 0.021; _noise.fractal_octaves = 2
	return _noise.get_noise_2d(x + off * 311.0, z - off * 97.0)
func _free(x: float, z: float) -> bool:
	for e: Dictionary in pois.finds:
		var p: Vector3 = e.pos; var d := float(e.r) + 11.0
		if (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z) < d * d: return false
	for a: Array in pois.get("_avoid"):
		var p: Vector3 = a[0]; var d := float(a[1]) + 6.0
		if (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z) < d * d: return false
	if WorldGen.nearest_vent(Vector3(x, 0, z), 16.0) != Vector3.INF or (z > WorldGen.CABLE_Z.x and z < WorldGen.CABLE_Z.y and absf(x - WorldGen.cable_x(z)) < 4.5): return false
	var f := WorldGen.FORM_TILE
	for tx in range(floori((x - 6.0) / f), floori((x + 6.0) / f) + 1): for tz in range(floori((z - 6.0) / f), floori((z + 6.0) / f) + 1):
		for o: Dictionary in WorldGen.formations(tx, tz):
			var p: Vector3 = (o.xf as Transform3D).origin; var d := float(o.r) * 0.75 + 1.8
			if (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z) < d * d: return false
	return true

# ---- streaming ----------------------------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		_join()
	if _meshes.size() < _arrays.size():                            # one mesh a frame: no hitch when the first of a kind comes near
		for key: String in _arrays: if not _meshes.has(key): _mesh(key); return
	if not pois.streaming: return
	if not _queue.is_empty(): _bring(_queue.pop_front())
	_t -= dt
	if _t > 0.0: return
	_t = 0.4
	var eye: Vector3 = pois._eye()
	if eye == Vector3.INF: return
	var here := Vector2i(floori(eye.x / (CELL * 0.25)), floori(eye.z / (CELL * 0.25)))
	if here != _last or _recheck: _last = here; _select(eye)
	for t: Thing in _live.values(): t.watch(eye)

func _select(eye: Vector3) -> void:
	_queue.clear(); var n := ceili(SHOW / CELL); var cx := floori(eye.x / CELL); var cz := floori(eye.z / CELL); var want: Array = []
	for c: Vector2i in _live.keys():
		var t: Thing = _live[c]
		if t.global_position.distance_to(eye) > DROP or (_recheck and _built_over(t.e)): t.queue_free(); _live.erase(c)
	_recheck = false
	for x in range(cx - n, cx + n + 1): for z in range(cz - n, cz + n + 1):
		var c := Vector2i(x, z)
		if _live.has(c): continue
		want.append([Vector2((x + 0.5) * CELL - eye.x, (z + 0.5) * CELL - eye.z).length_squared(), c])
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w: Array in want: _queue.append(w[1])

func _bring(c: Vector2i) -> void:
	var e := at(c)
	if e.is_empty() or _live.has(c) or (e.pos as Vector3).distance_to(pois._eye()) > SHOW: return
	if (taken.has(c) and KINDS[e.kind].has("gone")) or _built_over(e): return
	_live[c] = _make(e)
func _make(e: Dictionary) -> Thing:
	var t := Thing.new(); t.way = self; t.e = e; add_child(t); return t
## Nothing lies inside what the player has built, nor in a wreck's clearing.
func _built_over(e: Dictionary) -> bool:
	var terrain := Game.sys("terrain")
	return terrain != null and terrain.has_method("is_occupied") and terrain.is_occupied((e.pos as Vector3) + Vector3(0, 0.6, 0), 2.0)

func _mesh(key: String) -> ArrayMesh:
	if _meshes.has(key): return _meshes[key]
	_join()
	var m := ArrayMesh.new(); var a: Dictionary = _arrays.get(key, {})
	for s: String in a: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[s]); m.surface_set_material(m.get_surface_count() - 1, Kit.resolve(s))
	_meshes[key] = m
	return m

func live() -> Array: return _live.values()
## Makes the thing of one cell now (tests and pictures).
func build_now(c: Vector2i) -> Node3D:
	var e := at(c)
	if not e.is_empty() and not _live.has(c): _live[c] = _make(e)
	return _live.get(c)

## What a thing holds: the same for the same cell, whoever asks and when.
func holds(c: Vector2i) -> Dictionary:
	var e := at(c); var out := {}
	if e.is_empty() or taken.has(c): return out
	var r := RandomNumberGenerator.new(); r.seed = hash("%d/way/%d/%d/in" % [Game.seed_, c.x, c.y])
	var list: Array = KINDS[e.kind].get("loot", [])
	for l: Array in list:
		var n := r.randi_range(int(l[2]), int(l[3]))
		if r.randf() < float(l[1]) and Registry.items.has(l[0]): out[l[0]] = n
	if out.is_empty() and not list.is_empty(): out[list[0][0]] = int(list[0][2])
	return out
func take(c: Vector2i, by: Node) -> void:
	var items := holds(c)
	if items.is_empty(): return
	taken[c] = true
	for id: String in items: if by and by.has_method("give"): by.give(id, int(items[id]))
	var t: Thing = _live.get(c); var k: Dictionary = KINDS[at(c).kind]
	if t: Sfx.play("pickup", t.global_position)
	if k.has("say"): Events.toast.emit(str(k.say), "good")
	if t and k.has("gone"): _live.erase(c); t.go()

## One of them.
class Thing extends StaticBody3D:
	var way: Node
	var e: Dictionary
	var _mi: MeshInstance3D
	var _host: MeshInstance3D                 ## the octopus at home
	var _in := 0.0
	func _ready() -> void:
		var k: Dictionary = KINDS[e.kind]; name = "%s_%d_%d" % [e.kind, e.cell.x, e.cell.y]
		collision_layer = Defs.L_ITEM; collision_mask = 0                 # aimed at, never bumped into
		transform = Transform3D(Basis(Quaternion(Vector3.UP, e.up)) * Basis(Vector3.UP, float(e.yaw)), e.pos)
		_mi = MeshInstance3D.new(); _mi.mesh = way._mesh("%s/%d" % [e.kind, e.v]); _mi.visibility_range_end = SHOW; add_child(_mi)
		var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = k.box; c.shape = b; c.position.y = b.size.y * 0.5; add_child(c)
		if e.kind == "den":
			_host = MeshInstance3D.new(); _host.mesh = way._mesh("octopus/0"); _host.visibility_range_end = 30.0; add_child(_host)
		if k.has("lamp"):
			var l := Props.Beacon.new(); l.position = Vector3(0.12, 3.64, 0.05); l.color = Color(0.35, 1.0, 0.55); l.pattern = "pulse"; l.period = 4.0; l.phase = float(e.yaw)
			l.energy = 0.0; l.halo = 2.2; l.power = 9.0; l.lens = 0.045; add_child(l)
	## It pulls in when somebody comes close, and looks out again when they have gone.
	func watch(eye: Vector3) -> void:
		if _host == null: return
		var to := 1.0 if eye.distance_to(global_position) < 3.6 else 0.0
		if to == _in: return
		_in = to
		var t := create_tween().set_parallel(); t.tween_property(_host, "position", Vector3(0, -0.12, -0.42) * to, 0.45 if to > 0.0 else 3.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(_host, "scale", Vector3.ONE * (0.55 if to > 0.0 else 1.0), 0.45 if to > 0.0 else 3.0)
	func go() -> void:
		collision_layer = 0; var t := create_tween()
		t.tween_property(_mi, "scale", Vector3(1.0, 0.04, 1.0), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN); t.tween_interval(2.0); t.tween_callback(queue_free)
	func interact_info(_player: Node) -> Dictionary:
		var k: Dictionary = KINDS[e.kind]
		if way.taken.has(e.cell): return {"title": k.title, "lines": [str(k.get("after", "Empty."))], "actions": []}
		var out := {"title": k.title, "lines": [str(k.text)], "actions": []}
		if k.has("deed"): out.actions = [{"action": "interact", "text": k.deed, "hold": float(k.get("hold", 0.5))}]
		return out
	func interact(player: Node, _action: String) -> void: way.take(e.cell, player)
	func scan_info() -> Dictionary:
		var k: Dictionary = KINDS[e.kind]
		return {"id": "way:" + str(e.kind), "title": str(k.title), "text": str(k.text)}
