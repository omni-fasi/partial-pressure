extends Node3D
## Everything rooted: kelp forests, eelgrass, reef animals, vent worms, the lights of the deep. Streamed around the camera in square
## patches that worker threads lay out; one MultiMesh per kind and patch. Placement is deterministic, so only cut kelp is saved.
## The plants lean with Ocean.current(): kelp standing straight means slack water.
##   set_quality("low"|"medium"|"high")    nearest(pos, radius, item) -> {pos, title}   clear(pos) hides nothing by itself: bases and wrecks do it

const Plants := preload("res://world/creatures/plant_models.gd")
const PlantBody := preload("res://world/creatures/plant_body.gd")
const TALL := 0                                ## patch layers
const LOW := 1
const TILE: Array[float] = [24.0, 12.0]
const RANGE: Array[float] = [84.0, 37.0]       ## patches exist within this distance of the camera, m
const LOD_NEAR: Array[float] = [15.0, 9.0]     ## closer than this (to the patch edge) uses the detailed mesh
const REGROW := 2.0 * Defs.DAY_LENGTH
const BODIES := 18                             ## colliders, given to the plants nearest to the diver
const REACH := 7.0
const MAX_JOBS := 3
const COMMIT_USEC := 700

## Per kind: density per 100 m2, noise offset and threshold of its patches, scale range, how far it follows the slope, steepest ground (normal.y)
const RULES := {
	&"shelf": [
		["kelp", 7.0, 11.0, 0.10, 0.78, 1.12, 0.0, 0.74], ["kelp_low", 5.5, 11.0, -0.02, 0.7, 1.15, 0.0, 0.7], ["fan", 3.2, 31.0, -0.05, 0.6, 1.35, 0.35, 0.3], ["stag", 3.6, 47.0, 0.0, 0.7, 1.5, 0.5, 0.35],
		["plate", 2.0, 47.0, 0.05, 0.7, 1.6, 0.2, 0.4], ["tubes", 2.6, 61.0, -0.05, 0.6, 1.35, 0.3, 0.35], ["barrel", 0.7, 61.0, 0.0, 0.7, 1.5, 0.15, 0.5], ["anemone", 1.8, 73.0, -0.1, 0.7, 1.3, 0.8, 0.2],
		["grass", 110.0, 83.0, -0.10, 0.65, 1.25, 0.6, 0.72], ["weed", 34.0, 97.0, -0.08, 0.7, 1.6, 0.8, 0.35]],
	&"slope": [
		["kelp_low", 1.6, 11.0, 0.10, 0.6, 0.95, 0.0, 0.7], ["whip", 2.6, 31.0, 0.0, 0.7, 1.35, 0.25, 0.3], ["fan", 2.2, 31.0, -0.12, 0.7, 1.7, 0.4, 0.25], ["tubes", 1.3, 61.0, 0.0, 0.6, 1.2, 0.35, 0.3], ["barrel", 0.5, 61.0, 0.05, 0.8, 1.7, 0.15, 0.45],
		["anemone", 1.4, 73.0, 0.0, 0.7, 1.4, 0.8, 0.2], ["lily", 1.0, 89.0, 0.0, 0.8, 1.3, 0.2, 0.3], ["glass", 0.5, 101.0, 0.0, 0.8, 1.4, 0.4, 0.25], ["weed", 9.0, 97.0, 0.08, 0.6, 1.0, 0.8, 0.35]],
	&"plain": [["pen", 3.0, 113.0, 0.06, 0.7, 1.4, 0.1, 0.6], ["lily", 1.8, 89.0, 0.02, 0.8, 1.5, 0.1, 0.5], ["glass", 0.9, 101.0, 0.0, 0.7, 1.5, 0.3, 0.3], ["stalk", 0.45, 127.0, 0.05, 0.7, 1.1, 0.0, 0.6], ["anemone", 0.6, 73.0, 0.0, 0.7, 1.2, 0.8, 0.2]],
	&"vents": [["worms", 0.35, 131.0, 0.05, 0.6, 1.1, 0.5, 0.3], ["glass", 0.4, 101.0, 0.05, 0.7, 1.2, 0.3, 0.3], ["anemone", 0.9, 73.0, 0.0, 0.7, 1.2, 0.8, 0.2]],
	&"wall": [["bone_fern", 2.4, 31.0, 0.0, 0.7, 1.7, 0.55, 0.0], ["glass", 1.6, 101.0, 0.0, 0.7, 1.7, 0.6, 0.0], ["stalk", 1.0, 127.0, 0.05, 0.7, 1.25, 0.15, 0.2], ["anemone", 0.8, 73.0, 0.0, 0.8, 1.5, 0.9, 0.0], ["lily", 0.5, 89.0, 0.05, 0.8, 1.3, 0.2, 0.2],
		["glass_reef", 1.1, 139.0, 0.10, 0.75, 1.45, 0.25, 0.3]],
	&"trench": [["stalk", 1.9, 127.0, 0.04, 0.8, 1.45, 0.05, 0.5], ["bone_fern", 1.5, 31.0, 0.02, 0.6, 1.4, 0.3, 0.3], ["pen", 1.4, 113.0, 0.10, 0.8, 1.6, 0.1, 0.6], ["glass", 0.6, 101.0, 0.05, 0.7, 1.4, 0.3, 0.3]],
}
## Depth window where a kind is happy: [from, to]; it thins out over the last 15%.
const DEPTHS := {"kelp": [17.0, 44.0], "kelp_low": [11.0, 72.0], "stag": [8.0, 46.0], "plate": [10.0, 52.0], "grass": [8.0, 42.0], "weed": [8.0, 90.0], "lily": [90.0, 700.0], "glass": [140.0, 960.0], "glass_reef": [320.0, 800.0]}
## How much a kind wants reef rock under it (1) or open sand (-1).
const GROUND := {"kelp": -0.5, "kelp_low": -0.35, "grass": -1.0, "weed": 0.35, "fan": 0.85, "stag": 1.0, "plate": 1.0, "tubes": 0.8, "barrel": 0.55, "anemone": 0.5}
const SINK_CLEAR := 26.0
const BASE_CLEAR := 24.0                       ## no tall growth this close to the first building site
const FLOATS := 16                             ## numbers per instance: 3x4 transform + custom data
const SEEP_GRID := 90.0                        ## one cold seep at most per square this size on the plain

class Patch:
	var key: Vector3i                          ## layer, x, z
	var node: Node3D
	var kinds := {}                            ## id -> {mmi, buf, n, pos: PackedVector3Array, h: PackedFloat32Array, far: bool}
	var centre := Vector3.ZERO
	var near := false

var quality := "medium"
var _patches := {}                             ## Vector3i -> Patch
var _jobs := {}                                ## Vector3i -> task id
var _done: Array = []
var _mx := Mutex.new()
var _queue: Array[Vector3i] = []
var _cut := {}                                 ## Vector4i(x, z, kind number, index) -> [units left, time of the last cut]
var _noise: FastNoiseLite
var _sink := Vector2(INF, INF)                 ## the blue hole and the ring of pale sand round it stand clear of kelp: it has to be seen from afar
var _ids: Array = Plants.INFO.keys()
var _bodies: Array[PlantBody] = []
var _eye := Vector3(INF, 0, 0)
var _last_tile := Vector2i(1 << 20, 0)
var _flow := Vector3(0.4, 0, 0.2)
var _clock := 0.0
var _near_t := 0.0
var _regrow_t := 0.0
var _cover_t := -1.0
var _visitor := Vector3(0, 9999, 0)
var _share: Array[float] = [1.0, 1.0]          ## drawn part of each layer, from the quality setting
var _height := {}                              ## id -> plant height, copied on the main thread so workers never touch the model cache

func _ready() -> void:
	WorldGen.setup(Game.seed_); WorldGen.vents()
	var sk := WorldGen.cave("sink"); if not sk.is_empty(): _sink = Vector2(sk.pos.x, sk.pos.z)
	_noise = FastNoiseLite.new(); _noise.seed = Game.seed_ + 101; _noise.frequency = 0.021; _noise.fractal_octaves = 2
	for id: String in _ids: _height[id] = float(Plants.get_plant(id).height)
	for i in BODIES:
		var b := PlantBody.new(); b.flora = self; add_child(b); _bodies.append(b)
	Events.game_saving.connect(_save); Events.game_loading.connect(_load)
	Events.built.connect(func(kind: String, _id: String, _s: Structure) -> void: if kind == "panel" or kind == "device": _cover_t = 0.6)
	Events.removed.connect(func(_k: String, _id: String, _s: Structure) -> void: _cover_t = 0.6)
	Events.game_started.connect(func(_n: bool) -> void: _cover_t = 0.1)
	Events.structure_added.connect(func(_s: Structure) -> void: _cover_t = 0.6)
	Events.structure_removed.connect(func(_s: Structure) -> void: _cover_t = 0.6)

func start(_is_new: bool) -> void:
	for b in _bodies: b.ignore(Game.player)
	_eye = _viewpoint(); _select()
	for i in mini(_queue.size(), 26): _start_job(_queue.pop_front())      # what the first look around will show
	for t: int in _jobs.values(): WorkerThreadPool.wait_for_task_completion(t)
	_jobs.clear(); _commit(1 << 30)

func _exit_tree() -> void:
	for t: int in _jobs.values(): WorkerThreadPool.wait_for_task_completion(t)
	_jobs.clear()

func set_quality(level: String) -> void:
	quality = level
	_share = [0.6, 0.35] if level == "low" else ([1.0, 1.0] if level == "high" else [1.0, 0.75])
	for p: Patch in _patches.values(): _apply_share(p)

## Closest standing plant that yields `item`.
func nearest(pos: Vector3, radius: float, item := "kelp_fiber") -> Dictionary:
	var best := {}; var bd := radius * radius
	for p: Patch in _patches.values():
		for id: String in p.kinds:
			if not Plants.INFO[id].get("harvest", {}).has(item): continue
			var k: Dictionary = p.kinds[id]
			for i: int in k.n:
				var d := pos.distance_squared_to(k.pos[i])
				if d < bd and units_left(p.key, id, i) > 0: bd = d; best = {"pos": k.pos[i], "title": Plants.INFO[id].name}
	return best

# ------------------------------------------------------------------------------------------------- streaming
func _viewpoint() -> Vector3:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	if c: return c.global_position
	return Game.player.global_position if Game.player and is_instance_valid(Game.player) else Vector3(0, -20, 0)

func _process(dt: float) -> void:
	_eye = _viewpoint()
	var t := Vector2i(floori(_eye.x / TILE[LOW]), floori(_eye.z / TILE[LOW]))
	if t != _last_tile: _last_tile = t; _select()
	_pump(); _commit(COMMIT_USEC)
	var want := Ocean.current(_eye, Sim.time); _flow = _flow.lerp(want, minf(1.0, dt * 0.8)); _clock += dt * (0.55 + 1.15 * _flow.length())
	if Game.player and is_instance_valid(Game.player): _visitor = Game.player.global_position + Vector3.UP * 0.6
	for id: String in _ids:
		var m: ShaderMaterial = Plants.get_plant(id).mat
		m.set_shader_parameter(&"flow", _flow); m.set_shader_parameter(&"flow_clock", _clock); m.set_shader_parameter(&"visitor", _visitor)
	_near_t -= dt
	if _near_t <= 0.0: _near_t = 0.25; _place_bodies()
	_regrow_t -= dt
	if _regrow_t <= 0.0: _regrow_t = 20.0; _regrow()
	if _cover_t > 0.0:
		_cover_t -= dt
		if _cover_t <= 0.0: _refresh_cover()
	_boats_t -= dt
	if _boats_t <= 0.0: _boats_t = 0.4; _follow_boats()

## Picks the patches that should exist, frees the others, swaps detail.
func _select() -> void:
	_queue.clear(); var want: Array = []
	for layer in 2:
		var ts := TILE[layer]; var r := RANGE[layer]; var cx := floori(_eye.x / ts); var cz := floori(_eye.z / ts); var n := ceili(r / ts)
		for x in range(cx - n, cx + n + 1): for z in range(cz - n, cz + n + 1):
			var d := _gap(layer, x, z)
			if d > r: continue
			var k := Vector3i(layer, x, z)
			if not _patches.has(k) and not _jobs.has(k): want.append([d - (12.0 if layer == LOW else 0.0), k])
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w: Array in want: _queue.append(w[1])
	for k: Vector3i in _patches.keys():
		var d := _gap(k.x, k.y, k.z); var p: Patch = _patches[k]
		if d > RANGE[k.x] + TILE[k.x]: p.node.queue_free(); _patches.erase(k); continue
		_detail(p, d < LOD_NEAR[k.x] + (2.0 if p.near else 0.0))

## Horizontal distance from the camera to the edge of a tile.
func _gap(layer: int, x: int, z: int) -> float:
	var ts := TILE[layer]
	return Vector2(maxf(maxf(x * ts - _eye.x, _eye.x - (x + 1) * ts), 0.0), maxf(maxf(z * ts - _eye.z, _eye.z - (z + 1) * ts), 0.0)).length()

func _detail(p: Patch, near: bool, force := false) -> void:
	if p.near == near and not force: return
	p.near = near
	for id: String in p.kinds:
		var d := Plants.get_plant(id); var mmi: MultiMeshInstance3D = p.kinds[id].mmi
		if d.far: mmi.multimesh.mesh = d.mesh if near else d.far
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near and p.key.x == TALL else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mmi.layers = Defs.R_LIFE

func _pump() -> void:
	while _jobs.size() < MAX_JOBS and not _queue.is_empty(): _start_job(_queue.pop_front())
func _start_job(k: Vector3i) -> void:
	if _patches.has(k) or _jobs.has(k): return
	_jobs[k] = WorkerThreadPool.add_task(_work.bind(k, Game.seed_), false, "flora")      # the seed is read here: workers do not touch autoloads
func _work(k: Vector3i, world_seed: int) -> void:
	var r := _lay_out(k, world_seed)
	_mx.lock(); _done.append([k, r]); _mx.unlock()

func _commit(budget: int) -> void:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < budget:
		_mx.lock(); var e = _done.pop_front(); _mx.unlock()
		if e == null: return
		var k: Vector3i = e[0]
		if _jobs.has(k): WorkerThreadPool.wait_for_task_completion(_jobs[k]); _jobs.erase(k)
		if not _patches.has(k): _raise(k, e[1])

## Turns laid out data into nodes (main thread).
func _raise(k: Vector3i, data: Dictionary) -> void:
	var p := Patch.new(); p.key = k; p.node = Node3D.new(); add_child(p.node); _patches[k] = p; p.kinds = data
	var ts := TILE[k.x]; p.centre = Vector3((k.y + 0.5) * ts, 0, (k.z + 0.5) * ts)
	for id: String in data:
		var e: Dictionary = data[id]; var d := Plants.get_plant(id)
		_shape_growth(p, id, false)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = d.far if d.far else d.mesh; mm.instance_count = e.n; mm.buffer = e.buf
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = d.mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := AABB(e.pos[0], Vector3.ZERO); var top := 0.0
		for i: int in e.n: box = box.expand(e.pos[i]); top = maxf(top, e.h[i])
		box.end.y += top; mi.custom_aabb = box.grow(1.0 + top * 0.45); mi.visibility_range_end = float(d.mat.get_shader_parameter("fade_to")) + ts; p.node.add_child(mi); e.mmi = mi
	_detail(p, _gap(k.x, k.y, k.z) < LOD_NEAR[k.x], true); _apply_share(p)

func _apply_share(p: Patch) -> void:
	for id: String in p.kinds:
		var keep: float = 1.0 if Plants.INFO[id].has("harvest") else _share[p.key.x]
		p.kinds[id].mmi.multimesh.visible_instance_count = -1 if keep >= 1.0 else ceili(p.kinds[id].n * keep)

# ------------------------------------------------------------------------------------------------- laying out (worker thread: plain data only)
func _lay_out(k: Vector3i, world_seed: Variant = null) -> Dictionary:
	if world_seed == null: world_seed = Game.seed_
	var out := {}; var ts := TILE[k.x]; var ox := k.y * ts; var oz := k.z * ts
	if ox < WorldGen.X_MIN - 60.0 or ox > WorldGen.X_MAX + 60.0 or oz < WorldGen.Z_MIN - 60.0 or oz > WorldGen.Z_MAX + 60.0: return out
	var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector4i(k.x, k.y, k.z, int(world_seed) + 77))
	var rocks: Array = []; var taken: Array[Vector3] = []
	if k.x == TALL:
		for tx in range(floori((ox - 8.0) / WorldGen.FORM_TILE), floori((ox + ts + 8.0) / WorldGen.FORM_TILE) + 1): for tz in range(floori((oz - 8.0) / WorldGen.FORM_TILE), floori((oz + ts + 8.0) / WorldGen.FORM_TILE) + 1):
			for f: Dictionary in WorldGen.formations(tx, tz):
				var o: Vector3 = f.xf.origin
				if o.x > ox - f.r and o.x < ox + ts + f.r and o.z > oz - f.r and o.z < oz + ts + f.r: rocks.append(Vector3(o.x, o.z, float(f.r) * 0.62))
	var biomes := {}
	for q in 5: biomes[WorldGen.biome(ox + ts * [0.5, 0.05, 0.95, 0.05, 0.95][q], oz + ts * [0.5, 0.05, 0.05, 0.95, 0.95][q])] = true
	for bio: StringName in biomes:
		for r: Array in RULES[bio]:
			var id: String = r[0]
			if (Plants.INFO[id].layer == "tall") != (k.x == TALL): continue
			var amount: float = float(r[1]) * ts * ts * 0.01; var n := int(amount) + (1 if rng.randf() < fposmod(amount, 1.0) else 0)
			for i in n:
				var x := ox + rng.randf() * ts; var z := oz + rng.randf() * ts; var luck := rng.randf(); var turn := rng.randf(); var size := rng.randf()
				var v := _noise.get_noise_2d(x + float(r[2]) * 311.0, z - float(r[2]) * 97.0) - float(r[3])
				if v < 0.0 or luck > v * 9.0: continue
				_try(out, taken, rocks, id, bio, x, z, luck / minf(1.0, v * 9.0), turn, size, r)
	if k.x == TALL and biomes.has(&"vents"):                                   # worms crowd round the warm water
		for v in WorldGen.vents():
			if v.x < ox - 12.0 or v.x > ox + ts + 12.0 or v.z < oz - 12.0 or v.z > oz + ts + 12.0: continue
			var vr := RandomNumberGenerator.new(); vr.seed = hash(Vector2(v.x, v.z))
			for i in 34:
				var a := vr.randf() * TAU; var rad := WorldGen.VENT_FLAT + 0.9 + 7.5 * pow(vr.randf(), 1.7); var x := v.x + cos(a) * rad; var z := v.z + sin(a) * rad; var turn := vr.randf(); var size := vr.randf()
				if x >= ox and x < ox + ts and z >= oz and z < oz + ts: _try(out, taken, [], "worms", &"vents", x, z, 0.0, turn, size, ["worms", 0, 0, 0, 0.7, 1.35, 0.4, 0.25])
			for i in 14:                                                           # and orange bacteria between them, where it is warm
				var a := vr.randf() * TAU; var rad := WorldGen.VENT_FLAT + 0.4 + 6.5 * pow(vr.randf(), 1.4); var x := v.x + cos(a) * rad; var z := v.z + sin(a) * rad; var turn := vr.randf(); var size := vr.randf()
				if x >= ox and x < ox + ts and z >= oz and z < oz + ts: _try(out, taken, [], "bacteria", &"vents", x, z, 0.0, turn, size, ["bacteria", 0, 0, 0, 0.7, 1.5, 1.0, 0.3], 0.1 * turn)
	if k.x == TALL and biomes.has(&"plain"):                                       # cold seeps: mussels round white mats
		for c: Vector2 in seeps_near(Rect2(ox - 10.0, oz - 10.0, ts + 20.0, ts + 20.0), int(world_seed)):
			var sr := RandomNumberGenerator.new(); sr.seed = hash(c)
			for i in 30:
				var mus := i < 18; var a := sr.randf() * TAU; var rad := (0.4 + 4.5 * pow(sr.randf(), 1.6)) if mus else (0.2 + 6.0 * pow(sr.randf(), 1.3))
				var x := c.x + cos(a) * rad; var z := c.y + sin(a) * rad; var turn := sr.randf(); var size := sr.randf()
				if x < ox or x >= ox + ts or z < oz or z >= oz + ts: continue
				if mus: _try(out, taken, [], "mussels", &"plain", x, z, 0.0, turn, size, ["mussels", 0, 0, 0, 1.0, 1.6, 0.7, 0.55])
				else: _try(out, taken, [], "bacteria", &"plain", x, z, 0.0, turn, size, ["bacteria", 0, 0, 0, 1.0, 2.0, 1.0, 0.55], 0.85 + 0.15 * turn)
	return out

## Cold seeps whose middle lies in a rectangle of the seabed (x, z). Same answer on any thread for the same seed.
static func seeps_near(r: Rect2, world_seed: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for gx in range(floori(r.position.x / SEEP_GRID), floori(r.end.x / SEEP_GRID) + 1): for gz in range(floori(r.position.y / SEEP_GRID), floori(r.end.y / SEEP_GRID) + 1):
		var g := RandomNumberGenerator.new(); g.seed = hash(Vector3i(gx, gz, world_seed + 313))
		if g.randf() > 0.35: continue
		var c := Vector2((gx + 0.2 + 0.6 * g.randf()) * SEEP_GRID, (gz + 0.2 + 0.6 * g.randf()) * SEEP_GRID)
		if r.has_point(c) and WorldGen.biome(c.x, c.y) == &"plain": out.append(c)
	return out

func _try(out: Dictionary, taken: Array[Vector3], rocks: Array, id: String, bio: StringName, x: float, z: float, luck: float, turn: float, size: float, r: Array, tint := -1.0) -> void:
	var tall: bool = Plants.INFO[id].layer == "tall"; var away := x * x + z * z
	if tall and away < BASE_CLEAR * BASE_CLEAR: return
	if tall and (x - _sink.x) * (x - _sink.x) + (z - _sink.y) * (z - _sink.y) < SINK_CLEAR * SINK_CLEAR and id.begins_with("kelp"): return
	if not tall and away < 64.0 * 4.0 and luck > away / 256.0: return
	if GROUND.has(id) and bio == &"shelf":
		var g: float = GROUND[id]; var reef := WorldGen.reef(x, z)
		if luck > (1.0 - g * (1.0 - reef) if g > 0.0 else 1.0 + g * minf(1.0, reef * 2.0)): return
	var y := WorldGen.height(x, z); var d := -y
	if WorldGen._biome_at(d, x, z) != bio: return
	if DEPTHS.has(id):
		var w: Array = DEPTHS[id]; var edge: float = (w[1] - w[0]) * 0.15
		if luck > clampf(minf((d - w[0]) / edge, (w[1] - d) / edge), 0.0, 1.0): return
	for q: Vector3 in rocks:
		if (x - q.x) * (x - q.x) + (z - q.y) * (z - q.y) < q.z * q.z: return
	var nrm := WorldGen.normal(x, z)
	if nrm.y < float(r[7]): return
	var s := lerpf(r[4], r[5], size); var room := 0.0
	if tall:
		room = 0.45 if id.begins_with("kelp") else 0.55 * s
		for q in taken:
			if (q.x - x) * (q.x - x) + (q.y - z) * (q.y - z) < (q.z + room) * (q.z + room): return
		taken.append(Vector3(x, z, room))
	if id == "kelp": s = minf(s, (d - 2.5) / float(_height[id]))
	var up := Vector3.UP.slerp(nrm, float(r[6])); var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn * TAU)
	if id == "fan" or id == "bone_fern":                                       # fans stand across the tide
		var c := Ocean.current(Vector3(x, y, z), 175.0); b = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, atan2(c.x, c.z) + (turn - 0.5) * 0.7)
	b = b.scaled(Vector3.ONE * s)
	if not out.has(id): out[id] = {"n": 0, "buf": PackedFloat32Array(), "pos": PackedVector3Array(), "h": PackedFloat32Array()}
	var e: Dictionary = out[id]; var h: float = float(_height[id]) * s
	e.n += 1; e.pos.append(Vector3(x, y, z)); e.h.append(h)
	e.buf.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, y - 0.03, b.x.z, b.y.z, b.z.z, z, turn, fposmod(size * 7.31 + turn * 3.7, 1.0) if tint < 0.0 else tint, 1.0, h]))

# ------------------------------------------------------------------------------------------------- growth, cutting, cover
func _slot(k: Vector3i, id: String, i: int) -> Vector4i: return Vector4i(k.y, k.z, _ids.find(id), i)
func total_units(id: String) -> int:
	var h: Dictionary = Plants.INFO[id].get("harvest", {})
	return h.values()[0] if not h.is_empty() else 0

## 0..1: how much of the plant stands.
func growth(k: Vector3i, id: String, i: int) -> float:
	var c = _cut.get(_slot(k, id, i))
	if c == null: return 1.0
	return clampf(float(c[0]) / total_units(id) + (Sim.time - float(c[1])) / REGROW, 0.0, 1.0)
func units_left(k: Vector3i, id: String, i: int) -> int: return int(growth(k, id, i) * total_units(id) + 0.001)

## Takes n units; returns how many there were to take.
func harvest(k: Vector3i, id: String, i: int, n: int) -> int:
	var got := mini(n, units_left(k, id, i))
	if got <= 0: return 0
	_cut[_slot(k, id, i)] = [units_left(k, id, i) - got, Sim.time]
	var p: Patch = _patches.get(k)
	if p and p.kinds.has(id):
		var e: Dictionary = p.kinds[id]; var g := _stand(k, id, i); e.buf[i * FLOATS + 14] = g
		e.mmi.multimesh.set_instance_custom_data(i, Color(e.buf[i * FLOATS + 12], e.buf[i * FLOATS + 13], g, e.h[i]))
	return got
## Growth as the shader wants it: a stump stays after the last cut.
func _stand(k: Vector3i, id: String, i: int) -> float: return lerpf(0.05, 1.0, growth(k, id, i)) if total_units(id) > 0 else 1.0

## Writes growth (0 = hidden by a hull or a wreck) into the buffer; uploads it when `send`.
func _shape_growth(p: Patch, id: String, send: bool) -> void:
	var e: Dictionary = p.kinds[id]; var wrecks := _wrecks_by(p); var near_hull := _near_cover(p) or not wrecks.is_empty(); var kelp := id.begins_with("kelp"); var cuts := total_units(id) > 0 and not _cut.is_empty(); var terrain := Game.sys("terrain") if near_hull else null; var changed := false
	if not near_hull and not cuts and not send: return
	for i: int in e.n:
		var g := _stand(p.key, id, i) if cuts else 1.0
		if near_hull and (_covered(e.pos[i], e.h[i], kelp, terrain) or (not wrecks.is_empty() and _under_wreck(wrecks, e.pos[i], kelp))): g = 0.0
		if e.buf[i * FLOATS + 14] != g: e.buf[i * FLOATS + 14] = g; changed = true
	if send and changed: e.mmi.multimesh.buffer = e.buf

## Wrecks scour the sand round them: no kelp stands through or close round a find, and nothing at all under its middle. The edge is ragged.
var _finds: Array[Vector3] = []                ## x, z, radius
func _wrecks_by(p: Patch) -> Array[Vector3]:
	var ts := TILE[p.key.x]; var q := Rect2(p.key.y * ts, p.key.z * ts, ts, ts); var out: Array[Vector3] = []
	for f in _finds: if q.grow(f.z + 8.0).has_point(Vector2(f.x, f.y)): out.append(f)
	return out
func _under_wreck(list: Array[Vector3], pos: Vector3, kelp: bool) -> bool:
	for f in list:
		var r := f.z + 1.0 + 7.0 * fposmod(pos.x * 7.31 + pos.z * 3.17, 1.0) if kelp else f.z * 0.5
		if (pos.x - f.x) * (pos.x - f.x) + (pos.z - f.y) * (pos.z - f.y) < r * r: return true
	return false
func _near_cover(p: Patch) -> bool:
	var ts := TILE[p.key.x]; var q := Rect2(p.key.y * ts, p.key.z * ts, ts, ts)
	for h: Array in _hulls:
		if (h[1] as Rect2).grow(4.0).intersects(q): return true
	for s in _site_spots:
		if q.grow(45.0).has_point(s): return true
	return false
## Every structure with rooms, so that nothing grows inside a hull, a boat's cabin included:
## [Structure, Rect2 world xz, Vector2 world y span, inverse transform, solid cells {Vector3i: true}, transform when measured]
var _hulls: Array = []
var _site_spots: PackedVector2Array = []
var _boats_t := 0.0
const AROUND: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
func _covered(pos: Vector3, h: float, kelp: bool, terrain: Node) -> bool:
	for e: Array in _hulls:
		if _stem_in(e, pos, h, kelp): return true
	return not _site_spots.is_empty() and terrain != null and terrain.has_method("is_occupied") and terrain.is_occupied(pos + Vector3.UP * 0.4, 0.5)
## Does a plant standing at `pos`, `h` tall, reach into a room? Kelp sways, so its upper part is given room to lean.
func _stem_in(e: Array, pos: Vector3, h: float, kelp: bool) -> bool:
	var top := minf(h, 15.0); var span: Vector2 = e[2]
	if pos.y > span.y or pos.y + top < span.x or not (e[1] as Rect2).grow(3.0).has_point(Vector2(pos.x, pos.z)): return false
	var inv: Transform3D = e[3]; var solid: Dictionary = e[4]; var n := ceili(top / 0.8) + 1
	for i in n:
		var u := top * i / float(maxi(n - 1, 1)); var w := pos + Vector3.UP * u
		if solid.has(Structure.cell_of(inv * w)): return true
		var m := minf(0.3 + (0.22 * u if kelp else 0.0), 2.5)
		for o in AROUND:
			if solid.has(Structure.cell_of(inv * (w + o * m))): return true
	return false
static func _hull_of(s: Structure) -> Array:
	var solid := {}
	for c: Vector3i in s.cell_comp: solid[c] = true
	for k: Vector4i in s.panels:
		if k.w == 1: for c in Structure.face_cells(k): solid[c] = true                # floors and roofs cover the cells on both sides
	if solid.is_empty(): return []
	var lo := Vector3.INF; var hi := -Vector3.INF
	for c: Vector3i in solid: lo = lo.min(Vector3(c)); hi = hi.max(Vector3(c) + Vector3.ONE)
	var box := s.xform * AABB(lo * Defs.CELL, (hi - lo) * Defs.CELL)
	return [s, Rect2(box.position.x, box.position.z, box.size.x, box.size.z), Vector2(box.position.y, box.end.y), s.xform.affine_inverse(), solid, s.xform]

func _read_cover() -> void:
	_hulls.clear()
	for s: Structure in Sim.structures.values():
		var e := _hull_of(s)
		if not e.is_empty(): _hulls.append(e)
	_site_spots.clear(); var sites := Game.sys("sites")
	if sites and sites.has_method("list"):
		for s in sites.list():
			var at = s.get("pos") if s is Dictionary else null
			if at is Vector3: _site_spots.append(Vector2(at.x, at.z))
	_finds.clear(); var pois := Game.sys("pois")
	if pois and pois.has_method("list"):
		for e: Dictionary in pois.finds: _finds.append(Vector3(e.pos.x, e.pos.z, float(e.r) * (1.0 if e.big else 0.7)))
func _refresh_cover() -> void:
	var was: Array[Rect2] = []
	for e: Array in _hulls: was.append(e[1])
	_read_cover()
	for e: Array in _hulls: was.append(e[1])
	_reshape(was, true)
## Re-checks the plants in every patch that touches one of these areas (or any cover at all, when `all`).
func _reshape(areas: Array[Rect2], all := false) -> void:
	for p: Patch in _patches.values():
		var ts := TILE[p.key.x]; var q := Rect2(p.key.y * ts, p.key.z * ts, ts, ts); var hit := false
		for r in areas: hit = hit or r.grow(4.0).intersects(q)
		if hit or (all and (_near_cover(p) or not _wrecks_by(p).is_empty())):
			for id: String in p.kinds: _shape_growth(p, id, true)
## Boats move: plants they leave stand up again, plants they settle on vanish.
func _follow_boats() -> void:
	var moved: Array[Rect2] = []
	for i in _hulls.size():
		var e: Array = _hulls[i]; var s: Structure = e[0]
		if s.kind != "sub": continue
		var was: Transform3D = e[5]
		if was.origin.distance_squared_to(s.xform.origin) < 0.09 and was.basis.x.dot(s.xform.basis.x) > 0.9995 and was.basis.y.dot(s.xform.basis.y) > 0.9995: continue
		moved.append(e[1]); var now := _hull_of(s)
		if now.is_empty(): continue
		_hulls[i] = now; moved.append(now[1])
	if not moved.is_empty(): _reshape(moved)
func _regrow() -> void:
	if _cut.is_empty(): return
	for k: Vector4i in _cut.keys():
		if Sim.time - float(_cut[k][1]) > REGROW: _cut.erase(k)
	for p: Patch in _patches.values():
		for id: String in p.kinds:
			if total_units(id) > 0: _shape_growth(p, id, true)

# ------------------------------------------------------------------------------------------------- hands and scanners
## The few plants within reach get a real collider; everything else is only a picture.
func _place_bodies() -> void:
	var at := _visitor if _visitor.y < 9000.0 else _eye; var found: Array = []
	for x in range(floori((at.x - REACH) / TILE[TALL]), floori((at.x + REACH) / TILE[TALL]) + 1): for z in range(floori((at.z - REACH) / TILE[TALL]), floori((at.z + REACH) / TILE[TALL]) + 1):
		var p: Patch = _patches.get(Vector3i(TALL, x, z))
		if p == null: continue
		for id: String in p.kinds:
			var e: Dictionary = p.kinds[id]
			for i: int in e.n:
				var q: Vector3 = e.pos[i]; var dy := clampf(at.y - q.y, 0.0, e.h[i]); var d := Vector3(q.x - at.x, q.y + dy - at.y, q.z - at.z).length_squared()
				if d < REACH * REACH and e.buf[i * FLOATS + 14] > 0.1: found.append([d, p.key, id, i, q, e.h[i]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var keep := {}
	for i in mini(found.size(), BODIES): keep[_slot(found[i][1], found[i][2], found[i][3])] = found[i]
	var free_ := []
	for b in _bodies:
		if b.used and keep.has(b.slot): keep.erase(b.slot)
		else: b.drop(); free_.append(b)
	for s: Vector4i in keep:
		if free_.is_empty(): break
		var f: Array = keep[s]; (free_.pop_back() as PlantBody).take(s, f[1], f[2], f[3], f[4], f[5])

func _save(data: Dictionary) -> void: data["flora"] = {"cut": _cut.duplicate(true)}
func _load(data: Dictionary) -> void:
	_cut = (data.get("flora", {}) as Dictionary).get("cut", {}).duplicate(true); _regrow_t = 0.0
	for b in _bodies: b.drop()
