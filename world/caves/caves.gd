extends Node3D
## The flooded caves under the seabed: the Sink (a blue hole on the shelf), the lava tubes under the vent field and the Fissure
## in the wall. Their plan is WorldGen's (world_gen.gd, the caves section). This node streams the rock near the eye in 16 m
## chunks meshed on worker threads (cave_mesher.gd), keeps colliders round the diver, registers the air pockets with Sim, lays
## out the old guide lines, the remains, the caches and the crystals, and tells the rest of the game where the caves are.
##   list() -> [{id, name, title, kind, pos, radius, found, heard}]   discover(id)   hear(id)   is_found(id) -> bool
##   inside(pos) -> bool: in a void under the rock, past where daylight reaches (fast, fine every frame)
##   chambers_near(pos, radius) -> [{pos, radius, kind, floor_y, roof_y, name}]   current_at(pos) -> Vector3 (m/s)
##   info(pos) -> Dictionary (see WorldGen.cave_info)   pocket(id) -> AirPocket ("sink:dome", "sink:bell", "tubes:gas")
##   warm(pos, reach) builds the rock round a point at once (teleports, tests)   stats() -> Dictionary
## Saved under "caves": found, heard, taken, ore, pockets.
## While the diver is below the seabed in a cave this node runs the player's physics tick itself, the same steps without the
## guard that lifts a diver found under the seabed back onto it (player.gd _stay_above_ground). It only starts after that
## guard has been seen to lift the diver out of a cave, so once player.gd checks inside() itself this never happens.

const Mesher := preload("res://world/caves/cave_mesher.gd")
const Props := preload("res://world/caves/cave_props.gd")
const LOGS := preload("res://data/logs/caves.gd")
const CAVE_SHADER := "res://world/caves/cave.gdshader"
const POCKET_SHADER := "res://world/caves/pocket.gdshader"
const VIEW := 62.0                        ## rock chunks are drawn this far: past the lamp and the murk nothing shows anyway
const MOUTH_VIEW := 130.0                 ## those that hold a hole in the seabed, further (terrain opens out to about 130 m)
const DROP := 30.0                        ## beyond its view plus this a chunk is let go
const COLLIDE := 26.0
const MAX_JOBS := 3
const COMMIT_USEC := 1500
const KEEP_ARRAYS := 16                   ## meshed chunks remembered after they are let go
const FOUND_AT := 16.0                    ## m from a way in at which a cave counts as found
const KINDS := ["karst", "lava", "fissure"]
const SILT_KINDS := [1.0, 0.45, 0.8]      ## how much silt the floors of each kind hold
const SEEP := 1.0 / 40.0                  ## per s: how fast the rock tops a pocket's CO2 back up to what it was
const PLAYER_STEPS := ["_read_input", "_track_subs", "_frame", "_up", "eye_pos", "_update_aboard", "_measure_water", "_track_water_sounds", "just_pressed",
	"_tick_walk", "_tick_swim", "_tick_climb", "_tick_ledge", "_tick_helm", "_ease_eye", "_check_stuck", "_dim_lamp", "_update_noise", "_tick_dead"]
const PLAYER_VARS := ["aboard", "_lvel", "_prev_pos", "medium", "_regrab", "_ledge_probe", "_jump_buf", "mode", "swimming", "head", "_eye", "_pitch",
	"interactor", "lamp_on", "hands", "dead", "_water_t", "_target_current"]

class Chunk:
	var key: Vector3i
	var cell: AABB                        ## the chunk's own 16 m box
	var box: AABB                         ## its rock, once built
	var mouth := false                    ## holds seabed: seen from further
	var state := 0                        ## 0 not built, 1 building, 2 built, 3 nothing in it
	var walls: MeshInstance3D
	var ground: MeshInstance3D
	var faces := PackedVector3Array()
	var body: StaticBody3D

## Runs right after the player's physics tick.
class After extends Node:
	var caves: Node
	func _physics_process(dt: float) -> void: caves._after_player(dt)

var _visual := true
var _sys: Array = []
var _boxes: Array[AABB] = []
var _keys: Array = []                     ## per system: Array of Vector3i
var _chunks := {}                         ## Vector3i -> Chunk
var _built := {}                          ## Vector3i -> true
var _queue: Array = []
var _jobs := {}                           ## Vector3i -> task id
var _done: Array = []
var _mx := Mutex.new()
var _kept := {}
var _kept_order: Array = []
var _eye := Vector3(INF, 0, 0)
var _t := 0.0
var _slow := 0.0
var _body_t := 0.0
var _mat: ShaderMaterial
var _found := {}                          ## id -> Sim.time
var _heard := {}
var _taken := {}
var _ore := {}                            ## crystal key -> pieces left
var _pockets := {}                        ## id -> AirPocket
var _pocket_nodes := {}                   ## id -> MeshInstance3D
var _seep := {}                           ## id -> CO2 fraction the rock keeps it at
var _props: Node3D
var _lights: Array[OmniLight3D] = []
var _in_at := Vector3(INF, 0, 0)
var _in_was := false
var _cur_at := Vector3(INF, 0, 0)
var _cur := Vector3.ZERO
var _silt := 0.0
var _silt_t := 0.0
var _silt_in := false
var _murk_sent := 0.0
var _carry := false                       ## running the player's tick (see the top)
var _risk := false
var _was := Vector3.ZERO
var _was_v := Vector3.ZERO
var _can_carry := -1
var cost_usec := 0.0

# ------------------------------------------------------------------------------------------------- life cycle
func _ready() -> void:
	_visual = DisplayServer.get_name() != "headless"
	WorldGen.setup(Game.seed_)
	_sys = WorldGen.caves()
	process_physics_priority = -101                                            # just before the player (Player.PRIORITY is -100)
	var after := After.new(); after.caves = self; after.name = "AfterPlayer"; after.process_physics_priority = -99; add_child(after)
	for i in _sys.size(): _boxes.append(_sys[i].box as AABB); _keys.append(_chunk_keys(i))
	if _visual: _mat = _make_material()
	_props = Node3D.new(); _props.name = "props"; add_child(_props)
	_place_props()
	Events.game_saving.connect(_save); Events.game_loading.connect(_load)

func start(is_new: bool) -> void:
	if is_new: _found.clear(); _heard.clear(); _taken.clear(); _ore.clear()
	_make_pockets()
	_refresh_props()
	_eye = Vector3(INF, 0, 0)

func _exit_tree() -> void:
	for id: int in _jobs.values(): WorkerThreadPool.wait_for_task_completion(id)
	_jobs.clear()
	for p: AirPocket in _pockets.values(): Sim.remove_pocket(p)
	var pl := _player()
	if _carry and pl: _release(pl)

# ------------------------------------------------------------------------------------------------- public
func list() -> Array:
	var out: Array = []
	for s: Dictionary in _sys:
		var id: String = s.id; var known := _found.has(id) or _heard.has(id)
		out.append({"id": id, "name": String(s.name) if known else "Unknown echo", "title": s.name, "kind": KINDS[int(s.kind)], "pos": s.pos,
			"radius": float(s.radius), "found": _found.has(id), "heard": _heard.has(id) and not _found.has(id)})
	return out
func is_found(id: String) -> bool: return _found.has(id)

func discover(id: String) -> void:
	var s := WorldGen.cave(id)
	if s.is_empty() or _found.has(id): return
	_found[id] = Sim.time; _heard.erase(id)
	Events.discovered.emit("cave:" + id); Events.discovered.emit(id)
	Events.toast.emit("Found: %s." % s.name, "good")

## The place is known (a log, the radio, the sonar) but nobody has been there: it goes on the map.
func hear(id: String) -> void:
	if WorldGen.cave(id).is_empty() or _found.has(id) or _heard.has(id): return
	_heard[id] = true

## In a cave: in a void, under the rock, further in than daylight reaches.
func inside(p: Vector3) -> bool:
	if p == _in_at: return _in_was
	_in_at = p; _in_was = false
	var near := false
	for b in _boxes: if b.has_point(p): near = true; break
	if not near or p.y > WorldGen.height(p.x, p.z) - 0.6: return false
	var r := WorldGen.cave_probe(p)
	_in_was = r.x < 0.0 and r.y < 0.5
	return _in_was

func chambers_near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for i in _sys.size():
		if not _boxes[i].grow(radius + 20.0).has_point(pos): continue
		for c: Dictionary in _sys[i].chambers:
			if (c.pos as Vector3).distance_to(pos) < radius + float(c.radius): out.append(c)
	return out

## Water moving through the cave at a point (the Fissure carries a current up from the trench).
func current_at(pos: Vector3) -> Vector3:
	if pos.distance_squared_to(_cur_at) < 0.25: return _cur
	_cur_at = pos; _cur = Vector3.ZERO
	for b in _boxes:
		if not b.has_point(pos): continue
		var i := WorldGen.cave_info(pos)
		if not i.is_empty() and float(i.d) < 0.0: _cur = i.flow
		break
	return _cur

func info(pos: Vector3) -> Dictionary: return WorldGen.cave_info(pos)
func pocket(id: String) -> AirPocket: return _pockets.get(id)
func stats() -> Dictionary:
	return {"chunks": _built.size(), "jobs": _jobs.size(), "queued": _queue.size(), "bodies": _chunks.values().filter(func(c: Chunk) -> bool: return c.body != null).size(),
		"usec": cost_usec, "carry": _carry}

## Builds every chunk within `reach` of a point now, with colliders. Returns how many it built.
func warm(pos: Vector3, reach := 14.0) -> int:
	var n := 0
	for i in _sys.size():
		if not _boxes[i].grow(reach + 20.0).has_point(pos): continue
		for k: Vector3i in _keys[i]:
			var c: Chunk = _chunks[k]
			if c.state >= 2 or _dist(c.cell, pos) > reach: continue
			if c.state == 1:
				WorkerThreadPool.wait_for_task_completion(_jobs[k]); _jobs.erase(k); _collect(1 << 30)
				if c.state >= 2: continue
			_commit(k, _kept[k] if _kept.has(k) else Mesher.build(k)); n += 1
	_collect(1 << 30)
	for k: Vector3i in _built:
		var c: Chunk = _chunks[k]
		if c.body == null and not c.faces.is_empty() and _dist(c.box, pos) < COLLIDE: _add_body(c)
	return n

# ---- for the props
func took(key: String) -> void: _taken[key] = true
func is_taken(key: String) -> bool: return _taken.has(key)
func ore_left(key: String, n: int) -> int: return int(_ore.get(key, n))
func ore_taken(key: String, left: int) -> void: _ore[key] = left

## Shows a log through the sites system (journal, toast), or reads it out when there is none.
func read_log(id: String) -> void:
	var sites := Game.sys("sites")
	if sites and sites.has_method("read") and sites.has_method("log_entry") and not (sites.log_entry(id) as Dictionary).is_empty():
		sites.read(id); return
	var e: Dictionary = LOGS.data().get(id, {})
	if e.is_empty(): return
	Events.radio.emit(str(e.get("author", "")), str(e.get("text", "")))
	Events.discovered.emit("log:" + id)

# ------------------------------------------------------------------------------------------------- streaming
func _viewpoint() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam: return cam.global_position
	var p := _player()
	return p.global_position if p else Vector3(0, -30, 0)

func _player() -> CharacterBody3D:
	var p := Game.player as CharacterBody3D
	return p if p and is_instance_valid(p) and p.is_inside_tree() else null

static func _dist(b: AABB, p: Vector3) -> float: return (p - p.clamp(b.position, b.end)).length()

## Every chunk that any void of system i may reach into.
func _chunk_keys(i: int) -> Array:
	var keys := {}
	for n in WorldGen.cave_void_count():
		var d := WorldGen.cave_void_data(n * WorldGen.CP)
		if d.sys != i: continue
		var g := maxf((d.w as Vector2).x, (d.w as Vector2).y) + maxf((d.h as Vector2).x, (d.h as Vector2).y) + 3.0
		var box := AABB(d.a, Vector3.ZERO).expand(d.b).grow(g)
		for x in range(floori(box.position.x / Mesher.SIZE), floori(box.end.x / Mesher.SIZE) + 1):
			for y in range(floori(box.position.y / Mesher.SIZE), floori(box.end.y / Mesher.SIZE) + 1):
				for z in range(floori(box.position.z / Mesher.SIZE), floori(box.end.z / Mesher.SIZE) + 1): keys[Vector3i(x, y, z)] = true
	var out: Array = []
	for k: Vector3i in keys:
		if _chunks.has(k): out.append(k); continue
		var c := Chunk.new(); c.key = k; c.cell = AABB(Mesher.origin(k), Vector3.ONE * Mesher.SIZE); c.box = c.cell
		var lo := INF; var hi := -INF                                        # does the seabed pass through it where a cave opens it?
		for q in 9:
			var y := WorldGen.height(c.cell.position.x + (q % 3) * Mesher.SIZE * 0.5, c.cell.position.z + (q / 3) * Mesher.SIZE * 0.5); lo = minf(lo, y); hi = maxf(hi, y)
		c.mouth = c.cell.end.y > lo - 2.0 and c.cell.position.y < hi + 2.0 and WorldGen.cave_touches(Rect2(c.cell.position.x, c.cell.position.z, Mesher.SIZE, Mesher.SIZE))
		_chunks[k] = c; out.append(k)
	return out

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var eye := _viewpoint()
	if eye.distance_squared_to(_eye) > 3600.0: _eye = eye; _select(); warm(eye, 12.0)     # jumped here: the rock round the eye now
	else:
		_t -= dt
		if _t <= 0.0: _t = 0.25; _eye = eye; _select()
	_collect(COMMIT_USEC); _pump()
	_body_t -= dt
	if _body_t <= 0.0: _body_t = 0.1; _bodies()
	_slow -= dt
	if _slow <= 0.0: _slow = 0.5; _look_round(0.5)
	_kick_silt(dt)
	cost_usec = lerpf(cost_usec, Time.get_ticks_usec() - t0, 0.05)

func _select() -> void:
	var want := {}
	for i in _sys.size():
		if not _boxes[i].grow(MOUTH_VIEW).has_point(_eye): continue
		for k: Vector3i in _keys[i]:
			var c: Chunk = _chunks[k]
			var d := _dist(c.cell, _eye)
			if d < (MOUTH_VIEW if c.mouth else VIEW): want[k] = d
	for k: Vector3i in _built.keys():
		var c: Chunk = _chunks[k]
		if not want.has(k) and _dist(c.cell, _eye) > (MOUTH_VIEW if c.mouth else VIEW) + DROP: _drop(c)
	_queue = want.keys().filter(func(k: Vector3i) -> bool: return (_chunks[k] as Chunk).state == 0)
	_queue.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return float(want[a]) < float(want[b]))

func _pump() -> void:
	while _jobs.size() < MAX_JOBS and not _queue.is_empty():
		var k: Vector3i = _queue.pop_front()
		var c: Chunk = _chunks[k]
		if c.state != 0: continue
		if _kept.has(k): _commit(k, _kept[k]); continue
		c.state = 1
		_jobs[k] = WorkerThreadPool.add_task(_job(k, _done, _mx), false, "caves")

## A worker's whole job, made in a static function so it holds no node.
static func _job(k: Vector3i, done: Array, mx: Mutex) -> Callable:
	return func() -> void:
		var r := Mesher.build(k)
		mx.lock(); done.append([k, r]); mx.unlock()

func _collect(budget: int) -> void:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < budget:
		_mx.lock(); var d: Variant = _done.pop_front(); _mx.unlock()
		if d == null: break
		var k: Vector3i = d[0]
		if _jobs.has(k): WorkerThreadPool.wait_for_task_completion(_jobs[k]); _jobs.erase(k)
		_commit(k, d[1])

func _commit(k: Vector3i, r: Dictionary) -> void:
	var c: Chunk = _chunks[k]
	if (r.walls as Array).is_empty() and (r.ground as Array).is_empty(): c.state = 3; return
	_keep(k, r)
	c.state = 2; c.faces = r.faces; c.box = r.box; _built[k] = true
	if not _visual: return
	var far := (MOUTH_VIEW if c.mouth else VIEW) + 10.0
	if not (r.walls as Array).is_empty(): c.walls = _instance(r.walls, _mat, far, c.mouth)
	if not (r.ground as Array).is_empty(): c.ground = _instance(r.ground, _terrain_material(), far, true)

func _instance(arrays: Array, mat: Material, far: float, shadows: bool) -> MeshInstance3D:
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays); m.surface_set_material(0, mat)
	var n := MeshInstance3D.new(); n.mesh = m; n.visibility_range_end = far; n.visibility_range_end_margin = 8.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # deep rock: the lamp sits at the eye
	add_child(n)
	return n

func _keep(k: Vector3i, r: Dictionary) -> void:
	_kept[k] = r; _kept_order.erase(k); _kept_order.append(k)
	while _kept_order.size() > KEEP_ARRAYS: _kept.erase(_kept_order.pop_front())

func _drop(c: Chunk) -> void:
	for n: Node in [c.walls, c.ground, c.body]: if n: n.queue_free()
	c.walls = null; c.ground = null; c.body = null; c.faces = PackedVector3Array(); c.state = 0; c.box = c.cell
	_built.erase(c.key)

## Colliders round the diver (and anything that asks with warm()), made a couple at a time.
func _bodies() -> void:
	var p := _player()
	if p == null: return
	var at := p.global_position; var made := 0
	for k: Vector3i in _built:
		var c: Chunk = _chunks[k]
		var d := _dist(c.box, at)
		if c.body == null and d < COLLIDE and not c.faces.is_empty() and made < 2: _add_body(c); made += 1
		elif c.body and d > COLLIDE + 14.0: c.body.queue_free(); c.body = null

func _add_body(c: Chunk) -> void:
	var shape := ConcavePolygonShape3D.new(); shape.set_faces(c.faces)
	var b := StaticBody3D.new(); b.collision_layer = Defs.L_TERRAIN; b.collision_mask = 0; b.name = "rock_%d_%d_%d" % [c.key.x, c.key.y, c.key.z]
	var cs := CollisionShape3D.new(); cs.shape = shape; b.add_child(cs)
	add_child(b); c.body = b

# ------------------------------------------------------------------------------------------------- materials
func _make_material() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(CAVE_SHADER)
	var tm := _terrain_material()
	if tm: for p: String in ["tex_albedo", "tex_normal", "tex_ra", "tex_noise"]: m.set_shader_parameter(p, tm.get_shader_parameter(p))
	return m

func _terrain_material() -> ShaderMaterial:
	var t := Game.sys("terrain")
	if t and t.has_method("material"): return t.material()
	var sc: Variant = load("res://world/terrain.gd") if ResourceLoader.exists("res://world/terrain.gd") else null
	return sc.material() if sc is GDScript and (sc as GDScript).can_instantiate() else null

# ------------------------------------------------------------------------------------------------- air pockets
func _make_pockets() -> void:
	for p: AirPocket in _pockets.values(): Sim.remove_pocket(p)
	for n: Node in _pocket_nodes.values(): n.queue_free()
	_pockets.clear(); _pocket_nodes.clear(); _seep.clear()
	for s: Dictionary in _sys:
		for q: Dictionary in s.pockets:
			var id := "%s:%s" % [s.id, q.id]
			var c: Vector3 = q.centre
			var roof := WorldGen.cave_roof(c, 24.0)
			roof = (float(q.roof_y) if is_nan(roof) else roof) - 0.12
			var r := _measure(Vector3(c.x, roof - float(q.lip) * float(q.fill), c.z), float(q.radius))
			var p := AirPocket.make(Vector3(c.x, roof, c.z), r, roof, float(q.lip), q.mix, float(q.fill), String(q.name))
			p.owner_id = "caves:" + id
			Sim.add_pocket(p); _pockets[id] = p
			if float((q.mix as Array)[Defs.Gas.CO2]) > 0.01: _seep[id] = float((q.mix as Array)[Defs.Gas.CO2])
			if _visual: _pocket_nodes[id] = _pocket_surface(p, s.kind == WorldGen.CaveKind.LAVA)

## How far the void reaches round a point, level: a little less than the narrowest of sixteen directions' median.
func _measure(at: Vector3, guess: float) -> float:
	var ds: Array[float] = []
	for i in 16:
		var dir := Vector3(cos(i * TAU / 16.0), 0.0, sin(i * TAU / 16.0)); var d := 0.0
		while d < guess * 2.5 and WorldGen.cave_void(at + dir * (d + 0.25)) < 0.0: d += 0.25
		ds.append(d)
	ds.sort()
	return clampf(ds[4] * 0.95, 1.2, guess * 1.6)

func _pocket_surface(p: AirPocket, lava: bool) -> MeshInstance3D:
	var mesh := PlaneMesh.new(); mesh.size = Vector2.ONE * (p.radius * 2.0 + 3.0)
	var m := ShaderMaterial.new(); m.shader = load(POCKET_SHADER)
	m.set_shader_parameter("radius", p.radius + 1.5)
	if _mat: m.set_shader_parameter("tex_noise", _mat.get_shader_parameter("tex_noise"))
	if lava: m.set_shader_parameter("gas_tint", Vector3(0.95, 0.9, 0.72))
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 70.0; n.name = "waterline_" + p.owner_id.replace(":", "_")
	n.position = Vector3(p.centre.x, p.surface_y(), p.centre.z)
	_props.add_child(n)
	return n

## The rock keeps a stale or vent-gas pocket stale: CO2 seeps back in as fast as the sea takes it out.
func _keep_pockets(dt: float) -> void:
	for id: String in _pockets:
		var p: AirPocket = _pockets[id]
		if _seep.has(id) and not p.flooded():
			var want := float(_seep[id]) * p.mix.total() / maxf(1.0 - float(_seep[id]), 0.05) * (1.0 - p.mix.fraction(Defs.Gas.CO2))
			var have: float = p.mix.n[Defs.Gas.CO2]
			if have < want: p.add_gas(GasMix.make(0.0, 0.0, (want - have) * minf(1.0, SEEP * dt * 10.0), 0.0, 0.0, p.mix.temp))
		var n: MeshInstance3D = _pocket_nodes.get(id)
		if n:
			n.visible = not p.flooded()
			if absf(n.position.y - p.surface_y()) > 0.01: n.position.y = p.surface_y()

# ------------------------------------------------------------------------------------------------- now and then
func _look_round(dt: float) -> void:
	_keep_pockets(dt)
	var p := _player()
	if p == null: return
	var at := p.global_position
	for i in _sys.size():
		var s: Dictionary = _sys[i]
		if _found.has(s.id): continue
		var near := _boxes[i].has_point(at) and WorldGen.cave_void(at) < 0.0
		for m: Vector3 in s.mouths:
			if Vector2(m.x - at.x, m.z - at.z).length() < FOUND_AT + float(s.radius) * 0.5 and absf(m.y - at.y) < 30.0: near = true; break
		if near: discover(s.id)
	for l in _lights: l.visible = l.global_position.distance_to(at) < 90.0

## Kicking along a silt floor clouds the water: a puff at the fins and murk that takes a minute to settle.
func _kick_silt(dt: float) -> void:
	var p := _player()
	if p == null: return
	_silt_t -= dt
	if _silt_t <= 0.0:
		_silt_t = 0.12
		_silt_in = inside(p.global_position)
		if _silt_in:
			var v := p.velocity.length()
			var f := WorldGen.cave_floor(p.global_position + Vector3(0, 0.3, 0), 2.2)
			if v > 0.6 and not is_nan(f) and p.global_position.y - f < 1.4:
				var i := WorldGen.cave_info(p.global_position)
				var amount: float = SILT_KINDS[int(i.get("kind", 0))]
				var fx := Game.sys("fx")
				if fx and fx.has_method("burst"): fx.burst("silt", Vector3(p.global_position.x, f + 0.05, p.global_position.z), Vector3.UP, (0.5 + v * 0.45) * amount)
				_silt = minf(1.0, _silt + 0.045 * v * amount)
	_silt = maxf(0.0, _silt - dt / (55.0 if _silt_in else 8.0))                  # outside, the sea carries it off
	var want := clampf(_silt * 0.9, 0.0, 0.85)
	if absf(want - _murk_sent) > 0.03 or (want == 0.0 and _murk_sent > 0.0):
		var env := Game.env
		if env and env.has_method("set_murk"):
			var hz := Game.sys("hazards"); var other: Variant = hz.get("_murk") if hz else null
			env.set_murk(maxf(want, float(other) if other is float else 0.0))
		_murk_sent = want

# ------------------------------------------------------------------------------------------------- the diver under the seabed
func _physics_process(dt: float) -> void:
	var p := _player()
	if p == null: _risk = false; return
	if _carry:
		if _under(p): _carry_tick(p, dt); return
		_release(p)
	_risk = _under(p)
	if _risk: _was = p.global_position; _was_v = p.velocity

func _after_player(_dt: float) -> void:
	var p := _player()
	if p == null or _carry: return
	if _risk:
		var at := p.global_position
		if at.y - _was.y > 0.5 and absf(at.y - WorldGen.height(at.x, at.z) - 0.15) < 0.6 and _carry_ok(p):
			p.global_position = _was; p.velocity = _was_v; p.set("_prev_pos", p.position)
			p.set_physics_process(false); _carry = true
			return
	if p.get("_target_current") != null and inside(p.global_position): p.set("_target_current", current_at(p.global_position))

## Below the seabed in or at a void, swimming or walking: where the player's guard would lift it out.
func _under(p: CharacterBody3D) -> bool:
	if p.get("aboard") or int(p.get("mode")) > 2: return false
	var at := p.global_position
	if at.y > WorldGen.height(at.x, at.z) - 0.5: return false
	return WorldGen.cave_void(at) < 0.6 or WorldGen.cave_void(at + Vector3(0, 1.2, 0)) < 0.6

func _carry_ok(p: Node) -> bool:
	if _can_carry < 0:
		_can_carry = 1
		for m: String in PLAYER_STEPS: if not p.has_method(m): _can_carry = 0
		for v: String in PLAYER_VARS: if not v in p: _can_carry = 0
	return _can_carry == 1

func _release(p: CharacterBody3D) -> void:
	p.set_physics_process(true); _carry = false

## The player's physics tick (player.gd _physics_process) step by step, without _stay_above_ground, and with the cave's own
## current instead of the sea's.
func _carry_tick(p: CharacterBody3D, dt: float) -> void:
	p.call("_read_input")
	p.call("_track_subs")
	if p.get("aboard"): p.velocity = p.call("_frame") * p.get("_lvel")
	p.up_direction = p.call("_up")
	p.set("_prev_pos", p.position)
	p.set("medium", Sim.sample(p.call("eye_pos")))
	p.call("_update_aboard", dt)
	p.call("_measure_water")
	p.call("_track_water_sounds")
	p.set("_regrab", maxf(0.0, float(p.get("_regrab")) - dt)); p.set("_ledge_probe", maxf(0.0, float(p.get("_ledge_probe")) - dt))
	p.set("_jump_buf", 0.13 if p.call("just_pressed", "jump") else maxf(0.0, float(p.get("_jump_buf")) - dt))
	p.set("_water_t", 1.0); p.set("_target_current", current_at(p.global_position))
	var mode := int(p.get("mode"))
	p.call(["_tick_walk", "_tick_swim", "_tick_climb", "_tick_ledge", "_tick_helm"][clampi(mode, 0, 4)], dt)
	p.set("swimming", int(p.get("mode")) == 1)
	if p.get("aboard"): p.set("_lvel", (p.call("_frame") as Basis).inverse() * p.velocity)
	p.call("_ease_eye", dt)
	p.call("_check_stuck", dt)
	var head: Node3D = p.get("head")
	head.position = Vector3(0, float(p.get("_eye")), 0)
	head.rotation = Vector3(float(p.get("_pitch")), 0, 0)
	p.get("interactor").tick(dt)
	if p.get("lamp_on"): p.call("_dim_lamp", dt)
	p.get("hands").tick(dt)
	p.call("_update_noise", dt)
	if p.get("dead"): p.call("_tick_dead", dt)

# ------------------------------------------------------------------------------------------------- things in the caves
func _place_props() -> void:
	for s: Dictionary in _sys:
		var sp: Dictionary = s.spots
		match String(s.id):
			"sink":
				var r: Vector3 = sp.remains
				var rem := Props.Remains.new(self)
				_put(rem, _on_ground(r), _yaw_to(r, sp.rim) + 0.4)
				_props.add_child(_line(s, true))
				_put(Props.Case.new(self, "sink_cache", "Sealed dive case", "A dive case, sealed and heavy. Drawings in the lid.", "bp_rebreather", "The Sink", "sink_tag",
					{"soda_lime": 2, "o2_ampoule": 1}, "yellow"), _on_floor(sp.cache + (sp.line_dir as Vector3).rotated(Vector3.UP, 1.6) * 2.5), 0.7)
				_crystals(s, "calcite_spar", 3, 4)
			"tubes":
				_put(Props.Case.new(self, "tubes_case", "Survey case", "An aluminium case with HALDANE POWER stencilled on the lid.", "bp_thermal", "The lava tubes", "tubes_survey",
					{"battery_cell": 2, "data_tape": 1}, "grey"), _on_floor(sp.case), 2.1)
				_props.add_child(_line(s, false))
				_crystals(s, "rare_earth", 2, 3)
				if _visual:
					for h: Vector4 in s.heat:
						var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.42, 0.14); l.light_energy = 1.3 * h.w / 7.5; l.omni_range = h.w * 1.2
						l.omni_attenuation = 1.6; l.shadow_enabled = false; l.light_specular = 0.3
						l.distance_fade_enabled = true; l.distance_fade_begin = 55.0; l.distance_fade_length = 20.0
						l.position = Vector3(h.x, h.y + 0.6, h.z); _props.add_child(l); _lights.append(l)
			"fissure":
				var into: Vector3 = sp.into
				var wall := _snap(sp.marker, [into.cross(Vector3.UP).normalized(), -into.cross(Vector3.UP).normalized(), Vector3.DOWN])
				if not wall.is_empty():
					var mk := Props.Mark.new(self, "fissure_mark", "Brass plate")
					var n: Vector3 = wall[1]
					mk.transform = Transform3D(Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD), (wall[0] as Vector3) + n * 0.02 + Vector3(0, 0.6, 0))
					_props.add_child(mk)
				_put(Props.Case.new(self, "fissure_cache", "Survey cache", "A steel box chained to the rock. HALDANE SURVEY stencilled on it.", "bp_hardsuit", "The Fissure", "fissure_cache",
					{"o2_ampoule": 2, "medkit": 1}, "steel"), _on_floor(sp.cache), 0.3)
				_props.add_child(_line(s, false))

func _refresh_props() -> void:
	for n in _props.get_children():
		if n.has_method("set_left") and "key" in n: n.set_left(ore_left(String(n.get("key")), int(n.get("total"))))

func _put(n: Node3D, at: Array, yaw: float) -> void:
	if at.is_empty(): n.free(); return
	var up: Vector3 = at[1]
	var x := Vector3(cos(yaw), 0, -sin(yaw)); x = (x - up * x.dot(up)).normalized()
	n.transform = Transform3D(Basis(x, up, x.cross(up)), at[0])
	_props.add_child(n)

func _on_ground(p: Vector3) -> Array:
	var y := WorldGen.height(p.x, p.z)
	return [Vector3(p.x, y - 0.03, p.z), WorldGen.normal(p.x, p.z)]
func _on_floor(p: Vector3) -> Array: return _snap(p, [Vector3.DOWN])
static func _yaw_to(a: Vector3, b: Vector3) -> float: return atan2(-(b.z - a.z), b.x - a.x)

## The nearest wall along any of `dirs` from a point in a void: [position, normal into the water], or [] when none in 12 m.
static func _snap(p: Vector3, dirs: Array) -> Array:
	for dir: Vector3 in dirs:
		var d := 0.0
		if WorldGen.cave_void(p) >= 0.0: continue
		while d < 12.0 and WorldGen.cave_void(p + dir * d) < 0.0: d += 0.2
		if d >= 12.0: continue
		var lo := maxf(d - 0.2, 0.0); var hi := d
		for i in 8:
			var m := (lo + hi) * 0.5
			if WorldGen.cave_void(p + dir * m) < 0.0: lo = m
			else: hi = m
		var at := p + dir * lo
		return [at, _normal(at)]
	return []

## Into the water, from the field's gradient.
static func _normal(p: Vector3) -> Vector3:
	var e := 0.15
	var g := Vector3(WorldGen.cave_void(p + Vector3(e, 0, 0)) - WorldGen.cave_void(p - Vector3(e, 0, 0)),
		WorldGen.cave_void(p + Vector3(0, e, 0)) - WorldGen.cave_void(p - Vector3(0, e, 0)),
		WorldGen.cave_void(p + Vector3(0, 0, e)) - WorldGen.cave_void(p - Vector3(0, 0, e)))
	return -g.normalized() if g.length_squared() > 1e-8 else Vector3.UP

## Crystals in the system's ore spots, on the nearest wall or floor.
func _crystals(s: Dictionary, item: String, lo: int, hi: int) -> void:
	var i := 0
	for o: Vector3 in s.ore:
		var h := hash("%s:%d:%d" % [s.id, i, Game.seed_])
		var dirs: Array = [Vector3.DOWN, Vector3(1, -0.3, 0).normalized(), Vector3(-1, -0.3, 0).normalized(), Vector3(0, -0.3, 1).normalized(), Vector3(0, -0.3, -1).normalized(), Vector3.UP]
		if h & 1: dirs.push_front(dirs.pop_back())                       # some grow from the roof
		var at := _snap(o, dirs)
		if at.is_empty(): i += 1; continue
		var key := "%s_ore_%d" % [s.id, i]
		var c := Props.Crystal.new(self, key, item, lo + h % (hi - lo + 1), h)
		var up: Vector3 = at[1]
		var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		c.transform = Transform3D(Basis(x, up, x.cross(up)).rotated(up, float(h % 628) / 100.0), (at[0] as Vector3) - up * 0.06)
		_props.add_child(c); i += 1

## The old fixed line: the route's points moved down to the floor (or onto the shaft wall), tied off at each.
func _line(s: Dictionary, stake: bool) -> Node3D:
	var route: PackedVector3Array = s.route
	var pts := PackedVector3Array()
	var dir: Vector3 = (s.spots as Dictionary).get("line_dir", (s.spots as Dictionary).get("into", Vector3.FORWARD))
	for i in route.size():
		var p := route[i]
		if i == 0 and stake: pts.append(Vector3(p.x, WorldGen.height(p.x, p.z) + 0.55, p.z)); continue
		if WorldGen.cave_void(p) >= 0.0: continue
		var f := WorldGen.cave_floor(p, 8.0)
		if not is_nan(f) and p.y - f < 4.5: p.y = f + 0.45
		else:
			var w := _snap(p, [Vector3(dir.x, 0, dir.z).normalized(), Vector3.DOWN])
			if not w.is_empty(): p = (w[0] as Vector3) + (w[1] as Vector3) * 0.35
		pts.append(p)
	for pass_ in 2:                                                         # where a stretch cuts through rock, tie it off round it
		var out := PackedVector3Array()
		for i in pts.size():
			if i > 0:
				var m := pts[i - 1].lerp(pts[i], 0.5)
				if WorldGen.cave_void(m) > -0.1 and m.y < WorldGen.height(m.x, m.z) - 0.5:
					var g := m
					for k in 12:
						var d := WorldGen.cave_void(g)
						if d < -0.4: break
						g -= -_normal(g) * maxf(d + 0.5, 0.25)
					out.append(g)
			out.append(pts[i])
		pts = out
	return Props.guide_line(pts, 14.0, stake)

# ------------------------------------------------------------------------------------------------- saving
func _save(data: Dictionary) -> void:
	var pk := {}
	for id: String in _pockets: pk[id] = (_pockets[id] as AirPocket).to_data()
	data["caves"] = {"found": _found.duplicate(), "heard": _heard.keys(), "taken": _taken.keys(), "ore": _ore.duplicate(), "pockets": pk}

func _load(data: Dictionary) -> void:
	var d: Dictionary = data.get("caves", {})
	_found = (d.get("found", {}) as Dictionary).duplicate()
	_heard.clear(); for id: Variant in d.get("heard", []): _heard[String(id)] = true
	_taken.clear(); for k: Variant in d.get("taken", []): _taken[String(k)] = true
	_ore = (d.get("ore", {}) as Dictionary).duplicate()
	var pk: Dictionary = d.get("pockets", {})
	for id: String in pk: if _pockets.has(id): (_pockets[id] as AirPocket).from_data(pk[id])
	_refresh_props()
	_keep_pockets(0.0)
