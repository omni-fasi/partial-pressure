extends Node3D
## Ore on the seabed. Placement is a pure function of the seed; only what was cut out is remembered and saved.
## Outcrops exist as nodes near the player; a worked one grows back after two days if nobody is around.

const OreNode := preload("res://world/ore_node.gd")
const TILE := 24.0
const ACTIVE := 80.0                        ## nodes exist within this distance, m
const RELEASE := 100.0
const SLOTS := 6                            ## tries per tile
const REGROW := 2.0 * Defs.DAY_LENGTH
const START_CLEAR := 19.0                   ## building ground round the first base stays free
## Chance that a try becomes an outcrop, before the richness map.
const DENSITY := {&"shelf": 0.125, &"slope": 0.23, &"plain": 0.17, &"vents": 0.36, &"wall": 0.24, &"trench": 0.24}

var _data := {}                             ## Vector2i -> Array of outcrop dictionaries (deterministic, cached)
var _live := {}                             ## Vector2i -> Array of OreNode
var _state := {}                            ## Vector3i(tile x, tile z, index) -> [pieces left, Sim.time of the last cut]
var _wanted: Array[Vector2i] = []
var _rich: FastNoiseLite
var _t := 0.0
var _base_dirty := false
var _task := -1
var _made: Array = []                       ## [tile, outcrops] from the worker
var _bursts: Array[GPUParticles3D] = []
var _next_burst := 0

func _ready() -> void:
	WorldGen.setup(Game.seed_)
	_rich = FastNoiseLite.new(); _rich.seed = Game.seed_ + 101; _rich.frequency = 0.017; _rich.fractal_octaves = 2
	Events.game_saving.connect(_save); Events.game_loading.connect(_load)

func start(_is_new: bool) -> void:
	if Sim.base:
		Sim.base.panel_changed.connect(_base_touched); Sim.base.compartments_changed.connect(_base_touched)
	load("res://world/terrain.gd").warm_shapes(self, OreNode.prepare_all())
	_select(); while not _wanted.is_empty(): _grow(_wanted.pop_front())
	if DisplayServer.get_name() != "headless": for i in 3: _bursts.append(_make_burst())

# ------------------------------------------------------------------------------------------------- public
## Closest outcrop that still holds something: {item, title, pos, left, node (null when far away)}, or {} when there is none.
func nearest(pos: Vector3, radius: float, item := "") -> Dictionary:
	var best := {}; var bd := radius
	for e in outcrops(pos, radius, item):
		var d := pos.distance_to(e.pos)
		if d <= bd: bd = d; best = e
	return best

## Everything worth cutting within `radius`, for sonar and scanners. Same entries as nearest().
func outcrops(pos: Vector3, radius: float, item := "") -> Array:
	var out := []
	for x in range(floori((pos.x - radius) / TILE), floori((pos.x + radius) / TILE) + 1):
		for z in range(floori((pos.z - radius) / TILE), floori((pos.z + radius) / TILE) + 1):
			var k := Vector2i(x, z); var list := _tile(k)
			for i in list.size():
				var e: Dictionary = list[i]
				if (item != "" and e.item != item) or pos.distance_to(e.pos) > radius: continue
				var left := _left(Vector3i(x, z, i), e.n)
				if left > 0 and not _occupied(e.pos): out.append({"item": e.item, "title": Registry.item_name(e.item), "pos": e.pos, "left": left, "node": _node_at(k, i)})
	return out

# ------------------------------------------------------------------------------------------------- placement
func _tile(k: Vector2i) -> Array:
	if _data.has(k): return _data[k]
	if _data.size() > 1500: _data.clear()
	_data[k] = _make_tile(k, Game.seed_, _rich)
	return _data[k]

## Also runs on a worker, so it is static: no node, no autoload. The seed and the richness noise come from the main thread.
static func _make_tile(k: Vector2i, world_seed: int, rich: FastNoiseLite) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector3i(k.x, k.y, world_seed * 3 + 11)); var out := []
	for i in SLOTS:
		var x := (k.x + rng.randf()) * TILE; var z := (k.y + rng.randf()) * TILE; var roll := rng.randf(); var pick := rng.randf(); var sd := rng.randi()
		var p := _density(x, z, rich)
		if roll > p: continue
		var id := _choose(WorldGen.ore_table(x, z), pick)
		_place(out, x, z, id, sd)
		if roll < p * 0.28: var a := pick * 97.0; _place(out, x + cos(a) * 2.6, z + sin(a) * 2.6, id, sd + 1)      # a vein: two close together
	for e: Array in _starters():
		if floori(e[1] / TILE) == k.x and floori(e[2] / TILE) == k.y: _place(out, e[1], e[2], e[0], hash(e))
	return out

static func _density(x: float, z: float, rich: FastNoiseLite) -> float:
	return DENSITY[WorldGen.biome(x, z)] * clampf(1.0 + 1.7 * rich.get_noise_2d(x, z), 0.35, 1.8)

static func _choose(table: Dictionary, pick: float) -> String:
	var sum := 0.0
	for w: float in table.values(): sum += w
	pick *= sum
	for id: String in table:
		pick -= table[id]
		if pick <= 0.0: return id
	return table.keys()[0]

static func _place(out: Array, x: float, z: float, id: String, sd: int) -> void:
	if x * x + z * z < START_CLEAR * START_CLEAR or x < WorldGen.X_MIN or x > WorldGen.X_MAX or z < WorldGen.Z_MIN or z > WorldGen.Z_MAX: return
	var p := Vector3(x, WorldGen.height(x, z), z)
	if WorldGen.nearest_vent(p, WorldGen.VENT_FLAT - 0.5) != Vector3.INF: return       # keep the generator's seat free
	for tx in range(floori((x - 8.0) / WorldGen.FORM_TILE), floori((x + 8.0) / WorldGen.FORM_TILE) + 1):      # not inside a big rock
		for tz in range(floori((z - 8.0) / WorldGen.FORM_TILE), floori((z + 8.0) / WorldGen.FORM_TILE) + 1):
			for f: Dictionary in WorldGen.formations(tx, tz):
				if f.xf.origin.distance_to(p) < f.r * 1.15 + 0.5: return
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var n := WorldGen.normal(x, z); var up := Vector3.UP.slerp(n, 0.9 if n.y < 0.75 else 0.7).normalized()
	var s := rng.randf_range(0.85, 1.3); var span: Array = OreNode.DEF[id].n
	out.append({"item": id, "pos": p - up * 0.08 * s, "basis": Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU), "scale": s,
		"variant": rng.randi() % OreNode.VARIANTS, "n": rng.randi_range(span[0], span[1])})

## Whatever the seed does, the first dive finds these within sight of the base.
static func _starters() -> Array:
	var h := WorldGen._home.normalized(); var side := h.orthogonal(); var out := []
	for e: Array in [["ore_iron", 24.0, 6.0], ["ore_iron", 36.0, -15.0], ["ore_copper", 21.0, -9.0], ["quartz_sand", 26.0, 17.0], ["coral_lime", 47.0, 5.0], ["coral_lime", 54.0, -11.0], ["ore_iron", -22.0, 12.0]]:
		var q: Vector2 = _off_rocks(h * e[1] + side * e[2]); out.append([e[0], q.x, q.y])
	return out

## A starter that would land inside a big rock (where _place drops it) is moved out to the rock's foot instead.
static func _off_rocks(q: Vector2) -> Vector2:
	for i in 3:
		var moved := false
		for tx in range(floori((q.x - 8.0) / WorldGen.FORM_TILE), floori((q.x + 8.0) / WorldGen.FORM_TILE) + 1):
			for tz in range(floori((q.y - 8.0) / WorldGen.FORM_TILE), floori((q.y + 8.0) / WorldGen.FORM_TILE) + 1):
				for f: Dictionary in WorldGen.formations(tx, tz):
					var o := Vector2(f.xf.origin.x, f.xf.origin.z); var r: float = f.r * 1.15 + 0.6
					if q.distance_to(o) < r: q = o + ((q - o).normalized() if q.distance_to(o) > 0.01 else Vector2.RIGHT) * r; moved = true
		if not moved: break
	return q

# ------------------------------------------------------------------------------------------------- streaming
func _centre() -> Vector3:
	if Game.player and is_instance_valid(Game.player) and Game.player.is_inside_tree(): return Game.player.viewpoint() if Game.player.has_method("viewpoint") else Game.player.global_position
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else Vector3(0, WorldGen.START_Y, 0)

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.4; _select()
		if _base_dirty: _base_dirty = false; _clear_base()
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _data[_made[0]] = _made[1]
	if _wanted.is_empty(): return
	var k: Vector2i = _wanted[0]
	if _data.has(k): _wanted.pop_front(); _grow(k)
	else: _made = [k, null]; _task = WorkerThreadPool.add_task(_job(_made, Game.seed_, _rich), false, "ore")

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

## The worker's job, built in a static function so that it holds no node. It fills made[1].
static func _job(made: Array, world_seed: int, rich: FastNoiseLite) -> Callable:
	return func() -> void: made[1] = _make_tile(made[0], world_seed, rich)

func _select() -> void:
	var p := _centre()
	for k: Vector2i in _live.keys():
		if _gap(k, p) > RELEASE:
			for n: Variant in _live[k]: if is_instance_valid(n): n.queue_free()      # a rock that was cut away is freed already: a typed loop stops on it, and no ore ever comes again
			_live.erase(k)
	_wanted.clear()
	for x in range(floori((p.x - ACTIVE) / TILE), floori((p.x + ACTIVE) / TILE) + 1):
		for z in range(floori((p.z - ACTIVE) / TILE), floori((p.z + ACTIVE) / TILE) + 1):
			var k := Vector2i(x, z)
			if not _live.has(k) and _gap(k, p) < ACTIVE: _wanted.append(k)
	_wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _gap(a, p) < _gap(b, p))

static func _gap(k: Vector2i, p: Vector3) -> float:
	return Vector2(maxf(maxf(k.x * TILE - p.x, p.x - (k.x + 1) * TILE), 0.0), maxf(maxf(k.y * TILE - p.z, p.z - (k.y + 1) * TILE), 0.0)).length()

func _grow(k: Vector2i) -> void:
	if _live.has(k): return
	var nodes: Array = []; _live[k] = nodes; var list := _tile(k)
	for i in list.size():
		var id := Vector3i(k.x, k.y, i); var e: Dictionary = list[i]
		if _state.has(id) and Sim.time - float(_state[id][1]) > REGROW: _state.erase(id)
		var left := _left(id, e.n)
		if left <= 0 or _occupied(e.pos): continue
		var n: StaticBody3D = OreNode.new(); n.setup(e, id, left)
		n.mined.connect(_on_mined); add_child(n); nodes.append(n)

func _left(id: Vector3i, n: int) -> int: return int(_state[id][0]) if _state.has(id) else n
func _node_at(k: Vector2i, i: int) -> Node:
	for n: Variant in _live.get(k, []):
		if is_instance_valid(n) and n.key.z == i and n.left > 0: return n
	return null

func _occupied(p: Vector3) -> bool:
	var t := Game.sys("terrain")
	return t != null and t.has_method("is_occupied") and t.is_occupied(p, 0.7)

func _base_touched(_key := Vector4i.ZERO) -> void: _base_dirty = true
func _clear_base() -> void:
	for k: Vector2i in _live:
		for n: Variant in _live[k]:
			if is_instance_valid(n) and _occupied(n.position): n.queue_free()

# ------------------------------------------------------------------------------------------------- mining
func _on_mined(n: StaticBody3D, _count: int) -> void:
	_state[n.key] = [n.left, Sim.time]
	if _bursts.is_empty(): return
	var b := _bursts[_next_burst]; _next_burst = (_next_burst + 1) % _bursts.size()
	b.global_position = n.global_position + Vector3(0, 0.35 * n.scale.x, 0)
	(b.draw_pass_1.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(Registry.item(n.item).get("color", "888888"))
	b.restart(); b.emitting = true

func _make_burst() -> GPUParticles3D:
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.3
	m.direction = Vector3.UP; m.spread = 70.0; m.initial_velocity_min = 0.7; m.initial_velocity_max = 2.0; m.gravity = Vector3(0, -1.5, 0); m.damping_min = 0.8; m.damping_max = 1.6
	m.angular_velocity_min = -160.0; m.angular_velocity_max = 160.0; m.scale_min = 0.5; m.scale_max = 1.6; m.particle_flag_rotate_y = true
	var sc := Curve.new(); sc.add_point(Vector2(0, 1)); sc.add_point(Vector2(0.75, 0.9)); sc.add_point(Vector2(1, 0)); var ct := CurveTexture.new(); ct.curve = sc; m.scale_curve = ct
	var p := GPUParticles3D.new(); p.amount = 16; p.lifetime = 1.8; p.one_shot = true; p.explosiveness = 0.95; p.emitting = false; p.process_material = m; p.local_coords = false; p.visibility_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	var q := PrismMesh.new(); q.size = Vector3(0.055, 0.045, 0.04); var mat := StandardMaterial3D.new(); mat.roughness = 0.7; q.material = mat; p.draw_pass_1 = q
	add_child(p)
	return p

# ------------------------------------------------------------------------------------------------- saving
func _save(data: Dictionary) -> void:
	for id: Vector3i in _state.keys():
		if Sim.time - float(_state[id][1]) > REGROW: _state.erase(id)
	data["resources"] = {"mined": _state.duplicate(true)}

func _load(data: Dictionary) -> void:
	_state = (data.get("resources", {}) as Dictionary).get("mined", {}).duplicate(true)
	for k: Vector2i in _live:
		for n: Variant in _live[k]: if is_instance_valid(n): n.queue_free()
	_live.clear(); _select()
