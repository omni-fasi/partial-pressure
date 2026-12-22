extends Node3D
## Streams the seabed around the camera: ground tiles in four detail levels, big rock formations, loose stones and smoking vents.
## Shapes come from WorldGen; worker threads fill the arrays, the main thread only uploads a few per frame.
## Colliders (ground and big rocks, L_TERRAIN) exist near the player, submarines and everything passed to add_collision_focus().

const LEVELS := 4                               ## tile edge is 32 << level metres
const CELLS: Array[int] = [64, 32, 32, 32]      ## quads per edge, so 0.5, 2, 4 and 8 m
const SPLIT: Array[float] = [0.0, 44.0, 112.0, 230.0]
const RANGE := 460.0
const BODY_TILE := 32.0
const BODY_N := 65                              ## collider samples per edge: the same grid as a level 0 tile
const PLAYER_REACH := 42.0
const FOCUS_REACH := 34.0
const ROCK_RANGE := 215.0
const ROCK_LOD: Array[float] = [20.0, 62.0]      ## full detail nearer than the first, coarse beyond the second
const STONE_TILE := 32.0
const STONE_RANGE := 58.0
const SOLID_FROM := 0.75                        ## smaller rocks have no collider
const VENT_RANGE := 95.0
const MAX_TASKS := 5
const COMMIT_USEC := 2200
const SMOKE_LAYER := 1 << 14                    ## smoke is lit by lamps, not by the glow in the vent's throat
const GLOW_SHADER := "res://art/shaders/glow.gdshader"

class Tile:
	var key: Vector3i                           ## level, x, z
	var node: MeshInstance3D
	var stale := false
	var shown := false

static var _material: ShaderMaterial
static var _stone_material: ShaderMaterial
static var _shapes := {}                        ## form -> {mesh: Array of three details, shape: Shape3D}
static var _stone_meshes: Array[Mesh] = []
static var _index := {}                         ## cells -> PackedInt32Array
static var _smoke_tex: ImageTexture

var _visual := true
var _tiles := {}                                ## Vector3i -> Tile
var _want := {}                                 ## Vector3i -> distance
var _split := {}
var _spans := {}                               ## Vector3i -> Vector2(low, high)
var _heights := {}                              ## Vector2i -> collider heights, kept for tiles that may need a body
var _bodies := {}                               ## Vector2i -> StaticBody3D
var _rocks := {}                                ## Vector2i -> {nodes, lod}; rock formations by WorldGen.FORM_TILE
var _rock_bodies := {}                          ## Vector2i -> StaticBody3D
var _stones := {}                               ## Vector2i -> Array of MultiMeshInstance3D
var _smokers := {}                              ## vent index -> Node3D
var _foci: Array[WeakRef] = []
var _clear: Array[Vector4] = []                 ## xyz + radius kept free of rocks (wrecks, landmarks)
var _base_cells := {}                           ## Vector2i column -> Vector2(lowest, highest y) taken by the seabed base
var _base_dirty := false
var _base_area := Rect2()                        ## all of the columns above, with a margin
var _queue: Array = []                          ## [priority, kind, key]
var _tasks := {}                                ## [kind, key] -> task id
var _done: Array = []
var _mx := Mutex.new()
var _eye := Vector3(INF, 0, 0)
var _t := 0.0
var _slow := 0.0

# ------------------------------------------------------------------------------------------------- public
## Keep the ground solid around this node as well (dropped cargo, a remote machine). Forgotten when the node is freed.
func add_collision_focus(node: Node3D) -> void:
	if node and not _foci.any(func(w: WeakRef) -> bool: return w.get_ref() == node): _foci.append(weakref(node))
func remove_collision_focus(node: Node3D) -> void:
	_foci = _foci.filter(func(w: WeakRef) -> bool: return w.get_ref() != null and w.get_ref() != node)

## Takes rocks out of a sphere for good, for example where a wreck lies.
func clear_area(pos: Vector3, radius: float) -> void:
	_clear.append(Vector4(pos.x, pos.y, pos.z, radius))
	_refresh_scatter(Rect2(pos.x - radius, pos.z - radius, radius * 2.0, radius * 2.0).grow(8.0))
	for k: int in _cable.keys():                                               # the cable goes under the new clearing: redraw those pieces
		var a := WorldGen.CABLE_Z.x + k * CABLE_PIECE
		if pos.z + radius + 5.0 > a and pos.z - radius - 5.0 < a + CABLE_PIECE: _cable[k].queue_free(); _cable.erase(k)

## True when a sphere touches the base or a cleared area. Rocks and ore there are hidden.
## Give a formation entry from WorldGen.formations() to test that rock's own oriented box instead of a sphere:
## a long ledge whose middle lies outside still counts when its end reaches in.
func is_occupied(p: Vector3, r: float, form: Dictionary = {}) -> bool:
	if not form.is_empty() and _shapes.has(form.kind): return _rock_occupied(form.xf, form.kind)
	for c in _clear:
		if Vector3(c.x, c.y, c.z).distance_squared_to(p) < (c.w + r * 0.7) * (c.w + r * 0.7): return true
	if _base_cells.is_empty(): return false
	var o := Sim.base.xform.origin; var q := r * 0.75
	for cx in range(floori((p.x - q - o.x) / Defs.CELL), floori((p.x + q - o.x) / Defs.CELL) + 1):
		for cz in range(floori((p.z - q - o.z) / Defs.CELL), floori((p.z + q - o.z) / Defs.CELL) + 1):
			var span = _base_cells.get(Vector2i(cx, cz))
			if span != null and p.y + q > span.x and p.y - q < span.y: return true
	return false

## The rock's box in its own unit space, against cleared spheres exactly and against base cell columns on the six face
## axes of both boxes (enough for slabs; only edge-to-edge near misses count as touching).
func _rock_occupied(xf: Transform3D, kind: int) -> bool:
	var box: AABB = _shapes[kind].box; var inv := xf.affine_inverse(); var s := xf.basis.get_scale().x
	for c in _clear:
		var q := inv * Vector3(c.x, c.y, c.z)
		if (q - q.clamp(box.position, box.end)).length() * s < c.w: return true
	if _base_cells.is_empty(): return false
	var wb := xf * box
	if not _base_area.intersects(Rect2(wb.position.x, wb.position.z, wb.size.x, wb.size.z)): return false
	var o := Sim.base.xform.origin
	for cx in range(floori((wb.position.x - o.x) / Defs.CELL), floori((wb.end.x - o.x) / Defs.CELL) + 1):
		for cz in range(floori((wb.position.z - o.z) / Defs.CELL), floori((wb.end.z - o.z) / Defs.CELL) + 1):
			var span = _base_cells.get(Vector2i(cx, cz))
			if span == null or wb.position.y > span.y or wb.end.y < span.x: continue
			if box.intersects(inv * AABB(Vector3(o.x + cx * Defs.CELL, span.x, o.z + cz * Defs.CELL), Vector3(Defs.CELL, span.y - span.x, Defs.CELL))): return true
	return false

## True once there is solid ground under this point.
func is_solid_at(pos: Vector3) -> bool: return _bodies.has(_body_key(pos))

## The skin of the seabed. Other rock-like things may use it too: vertex colour as described in terrain.gdshader.
static func material() -> ShaderMaterial:
	if _material == null: _material = _make_material()
	return _material

# ------------------------------------------------------------------------------------------------- life cycle
func _ready() -> void:
	_visual = DisplayServer.get_name() != "headless"
	WorldGen.setup(Game.seed_)
	_clear.append_array(WorldGen.cave_clearings())                          # no rocks in the ways into the caves
	if _visual: material()
	_make_shapes(); warm_shapes(self, _shapes.values().filter(func(e: Dictionary) -> bool: return e.has("shape")).map(func(e: Dictionary) -> Shape3D: return e.shape))
	Events.game_started.connect(_adopt_sites)
	_update(true)

func start(_is_new: bool) -> void:
	if Sim.base:
		Sim.base.compartments_changed.connect(_base_touched); Sim.base.panel_changed.connect(_base_touched)
	if Game.env and _visual and Game.env.has_method("haze_fade"): Game.env.haze_fade(_smoke_material())      # water does not dim transparent things by itself
	_read_base(); _update(true)
	if _visual:                                                                # compile the smoke now, under the sand, not at the first vent
		var warm := _smoke(PackedVector3Array([Vector3.ZERO]), 2, 0.1, "warm"); warm.position = _eye + Vector3(0, -12, 0); add_child(warm)
		get_tree().create_timer(2.0).timeout.connect(warm.queue_free)

func _exit_tree() -> void:
	for id: int in _tasks.values(): WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()

func _viewpoint() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam: return cam.global_position
	if Game.player and is_instance_valid(Game.player) and Game.player.is_inside_tree(): return Game.player.global_position
	return Vector3(0, WorldGen.START_Y + 1.5, 0)

func _process(delta: float) -> void:
	_t -= delta; _slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		if _base_dirty: _read_base()
		_update_smokers()
		if _visual: _update_cable()
	var eye := _viewpoint()
	if eye.distance_squared_to(_eye) > 6400.0: _update(true)              # teleported or just loaded: catch up now
	elif _t <= 0.0: _t = 0.2; _update(false)
	_collect(COMMIT_USEC); _pump()

func _physics_process(_delta: float) -> void:
	if Game.player == null or not is_instance_valid(Game.player) or not Game.player.is_inside_tree(): return
	var k := _body_key(Game.player.global_position)
	if not _bodies.has(k): _add_body(k, _heights.get(k, PackedFloat32Array()))    # never let the player fall through

func _update(now: bool) -> void:
	_eye = _viewpoint()
	if _visual: _select(); _select_scatter()
	_select_bodies()
	_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if not now: return
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and not (_queue.is_empty() and _tasks.is_empty()):
		_pump(); _collect(1 << 30); OS.delay_usec(300)

# ------------------------------------------------------------------------------------------------- jobs
func _ask(prio: float, kind: StringName, key: Variant) -> void:
	if _tasks.has([kind, key]): return
	for q: Array in _queue:
		if q[1] == kind and q[2] == key: q[0] = prio; return
	_queue.append([prio, kind, key])

func _pump() -> void:
	while _tasks.size() < MAX_TASKS and not _queue.is_empty():
		var q: Array = _queue.pop_front(); var kind: StringName = q[1]
		match kind:
			&"tile": if not _tiles.has(q[2]) or _tiles[q[2]].stale: continue
			&"body": if _bodies.has(q[2]): continue
		_tasks[[kind, q[2]]] = WorkerThreadPool.add_task(_job(kind, q[2], _done, _mx), false, "seabed")

## A worker's whole job. Made in a static function, so it holds no node: it reads WorldGen and writes plain data into `done`.
static func _job(kind: StringName, key: Variant, done: Array, mx: Mutex) -> Callable:
	return func() -> void:
		var r: Variant
		match kind:
			&"tile": r = _tile_arrays(key)
			&"body": r = _collider_heights(key)
			&"rocks": r = _rock_list(key)
			&"stones": r = _stone_list(key)
		mx.lock(); done.append([kind, key, r]); mx.unlock()

func _collect(budget: int) -> void:
	var t0 := Time.get_ticks_usec(); var touched := false
	while Time.get_ticks_usec() - t0 < budget:
		_mx.lock(); var d: Variant = _done.pop_front(); _mx.unlock()
		if d == null: break
		var id := [d[0], d[1]]
		if _tasks.has(id): WorkerThreadPool.wait_for_task_completion(_tasks[id]); _tasks.erase(id)
		_commit(d[0], d[1], d[2]); touched = touched or d[0] == &"tile"
	if touched: _settle()

func _commit(kind: StringName, key: Variant, r: Variant) -> void:
	match kind:
		&"tile": _commit_tile(key, r)
		&"body": _keep_heights(key, r); _add_body(key, r)
		&"rocks": _commit_rocks(key, r)
		&"stones": _commit_stones(key, r)

# ------------------------------------------------------------------------------------------------- ground tiles
func _select() -> void:
	_want.clear(); var split := {}
	var s := 32.0 * (1 << (LEVELS - 1))
	for x in range(floori((_eye.x - RANGE) / s), floori((_eye.x + RANGE) / s) + 1):
		for z in range(floori((_eye.z - RANGE) / s), floori((_eye.z + RANGE) / s) + 1): _visit(LEVELS - 1, x, z, split)
	_split = split
	for k: Vector3i in _tiles: _tiles[k].stale = not _want.has(k)
	for k: Vector3i in _want:
		if not _tiles.has(k): var t := Tile.new(); t.key = k; _tiles[k] = t
		if _tiles[k].node == null: _ask(_want[k], &"tile", k)
	_settle()

func _visit(level: int, tx: int, tz: int, split: Dictionary) -> void:
	var s := 32.0 * (1 << level); var x := tx * s; var z := tz * s
	var dx := maxf(maxf(x - _eye.x, _eye.x - x - s), 0.0); var dz := maxf(maxf(z - _eye.z, _eye.z - z - s), 0.0)
	if dx * dx + dz * dz > RANGE * RANGE: return
	var k := Vector3i(level, tx, tz); var span: Vector2
	if _spans.has(k): span = _spans[k]
	else:                                                                      # rough lowest and highest ground in the tile
		span = Vector2(INF, -INF)
		for i in 9: var y := WorldGen.height(x + s * 0.5 * (i % 3), z + s * 0.5 * (i / 3)); span = Vector2(minf(span.x, y), maxf(span.y, y))
		if _spans.size() > 4000: _spans.clear()
		_spans[k] = span
	var dy := maxf(maxf(span.x - _eye.y, _eye.y - span.y), 0.0)
	var d := sqrt(dx * dx + dy * dy + dz * dz)
	if level > 0 and d < SPLIT[level] * (1.18 if _split.has(k) else 1.0):
		split[k] = true
		for i in 4: _visit(level - 1, tx * 2 + (i & 1), tz * 2 + (i >> 1), split)
	elif d < RANGE: _want[k] = d

static func _overlap(a: Vector3i, b: Vector3i) -> bool:
	if a.x < b.x: var c := a; a = b; b = c
	var sh := a.x - b.x
	return (b.y >> sh) == a.y and (b.z >> sh) == a.z

## Old tiles stay until everything that replaces them is there, so the ground never blinks.
func _settle() -> void:
	var drop: Array[Vector3i] = []
	for k: Vector3i in _tiles:
		var t: Tile = _tiles[k]
		if not t.stale: continue
		var ok := true
		if t.node:
			for w: Vector3i in _want:
				if _tiles[w].node == null and _overlap(k, w): ok = false; break
		if ok: drop.append(k)
	for k in drop:
		if _tiles[k].node: _tiles[k].node.queue_free()
		_tiles.erase(k)
	for w: Vector3i in _want:
		var t: Tile = _tiles[w]
		if t.shown or t.node == null: continue
		var clear := true
		for k: Vector3i in _tiles:
			if _tiles[k].stale and _tiles[k].shown and _overlap(k, w): clear = false; break
		if clear: t.shown = true; t.node.visible = true

func _commit_tile(k: Vector3i, data: Array) -> void:
	if data.size() > 1: _keep_heights(Vector2i(k.y, k.z), data[1])
	if not _tiles.has(k) or _tiles[k].stale or _tiles[k].node: return
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data[0]); m.surface_set_material(0, material())
	var n := MeshInstance3D.new(); n.mesh = m; n.visible = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k.x < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = Vector3(k.y, 0, k.z) * 32.0 * (1 << k.x)
	add_child(n); _tiles[k].node = n

static func _sample(x0: float, z0: float, cell: float, n: int) -> PackedFloat32Array:
	var h := PackedFloat32Array(); h.resize(n * n); var i := 0
	for z in n:
		for x in n: h[i] = WorldGen.height(x0 + x * cell, z0 + z * cell); i += 1
	return h

## Vertices, normals, material weights and skirts for one tile. Returns [arrays] or [arrays, heights] for level 0.
static func _tile_arrays(k: Vector3i) -> Array:
	var cells := CELLS[k.x]; var size := 32.0 * (1 << k.x); var cell := size / cells; var n := cells + 1; var pad := maxi(1, int(4.0 / cell)); var w := n + pad * 2
	var x0 := k.y * size; var z0 := k.z * size
	var h := _sample(x0 - pad * cell, z0 - pad * cell, cell, w)
	var total := n * n + 4 * n
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var col := PackedColorArray()
	v.resize(total); nr.resize(total); col.resize(total)
	var i := 0; var far := pad * w; var reach := pad * cell
	var ring := WorldGen.cave_ring_touches(Rect2(x0, z0, size, size))
	for z in n:
		for x in n:
			var j := (z + pad) * w + x + pad; var y := h[j]
			var nn := Vector3(h[j - 1] - h[j + 1], 2.0 * cell, h[j - w] - h[j + w]).normalized()
			var c := WorldGen.surface(x0 + x * cell, z0 + z * cell, y, nn.y)
			c.a = clampf(1.0 - 0.9 * ((h[j - pad] + h[j + pad] + h[j - far] + h[j + far]) * 0.25 - y) / reach, 0.35, 1.0)         # hollows are darker
			if ring: c = WorldGen.cave_ground_tint(x0 + x * cell, z0 + z * cell, c)
			v[i] = Vector3(x * cell, y, z * cell); nr[i] = nn; col[i] = c; i += 1
	var drop := cell * 1.6 + 0.4
	for e in 4:                                                                # skirts close the cracks between detail levels
		for q in n:
			var src := q if e == 0 else (n * (n - 1) + q if e == 1 else (q * n if e == 2 else q * n + n - 1))
			v[i] = v[src] - Vector3(0, drop, 0); nr[i] = nr[src]; col[i] = col[src]; i += 1
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nr; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_INDEX] = _indices(cells)
	var cut := _cave_cut(k.x, x0, z0, size, cell, n, v) if k.x <= 1 else PackedByteArray()      # farther tiles cover the caves' ways in
	if not cut.is_empty():
		var src := _indices(cells); var idx := PackedInt32Array()
		for t in range(0, src.size(), 3):
			if not (cut[src[t]] or cut[src[t + 1]] or cut[src[t + 2]]): idx.append_array([src[t], src[t + 1], src[t + 2]])
		a[Mesh.ARRAY_INDEX] = idx
	if k.x > 0: return [a]
	var flat := PackedFloat32Array()
	for z in n: flat.append_array(h.slice((z + pad) * w + pad, (z + pad) * w + pad + n))
	for j in flat.size(): flat[j] = NAN if not cut.is_empty() and cut[j] else flat[j] * 2.0
	return [a, flat]

## Where a cave comes up through the seabed the ground opens: one flag per vertex (skirts copy theirs), empty when no cave
## is near. The cave system draws the rim and the walls below.
static func _cave_cut(_level: int, x0: float, z0: float, size: float, cell: float, n: int, v: PackedVector3Array) -> PackedByteArray:
	if not WorldGen.cave_touches(Rect2(x0, z0, size, size).grow(cell)): return PackedByteArray()
	var cut := PackedByteArray(); cut.resize(v.size()); var any := false
	for i in n * n:
		var p := v[i] + Vector3(x0, 0.0, z0)
		if WorldGen.cave_void_rough(p) < WorldGen.CAVE_CUT + 3.0 and WorldGen.cave_void(p) < WorldGen.CAVE_CUT: cut[i] = 1; any = true
	if not any: return PackedByteArray()
	for e in 4:
		for q in n:
			var src := q if e == 0 else (n * (n - 1) + q if e == 1 else (q * n if e == 2 else q * n + n - 1))
			cut[n * n + e * n + q] = cut[src]
	return cut

static func _indices(cells: int) -> PackedInt32Array:                       # filled for all sizes before any thread asks
	if _index.has(cells): return _index[cells]
	var n := cells + 1; var idx := PackedInt32Array()
	for z in cells:
		for x in cells:
			var a := z * n + x; var b := a + 1; var c := a + n; var d := c + 1
			if (x + z) & 1: idx.append_array([a, b, d, a, d, c])
			else: idx.append_array([a, b, c, b, d, c])
	for e in 4:
		for q in cells:
			var p := q if e == 0 else (n * (n - 1) + q if e == 1 else (q * n if e == 2 else q * n + n - 1))
			var r := p + (1 if e < 2 else n); var s := n * n + e * n + q
			idx.append_array([p, r, s, r, s + 1, s, p, s, r, r, s, s + 1])
	_index[cells] = idx
	return idx

# ------------------------------------------------------------------------------------------------- colliders
func _body_key(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / BODY_TILE), floori(p.z / BODY_TILE))

func _keep_heights(k: Vector2i, h: PackedFloat32Array) -> void:
	if _heights.size() > 160: _heights.clear()
	_heights[k] = h

func _select_bodies() -> void:
	var pts: Array[Vector4] = [Vector4(_eye.x, _eye.y, _eye.z, PLAYER_REACH)]
	if Game.player and is_instance_valid(Game.player) and Game.player.is_inside_tree():
		var p := Game.player.global_position; pts.append(Vector4(p.x, p.y, p.z, PLAYER_REACH))
	for s: Structure in Sim.structures.values():
		if s.kind == "sub": var o := s.xform.origin; pts.append(Vector4(o.x, o.y, o.z, PLAYER_REACH))
	for i in range(_foci.size() - 1, -1, -1):
		var n: Node3D = _foci[i].get_ref()
		if n == null: _foci.remove_at(i)
		elif n.is_inside_tree(): var g := n.global_position; pts.append(Vector4(g.x, g.y, g.z, FOCUS_REACH))
	_track(_bodies, pts, BODY_TILE, func(k: Vector2i, d: float) -> void:
		if _heights.has(k): _add_body(k, _heights[k])
		else: _ask(d - 40.0, &"body", k))
	var made := [0]
	_track(_rock_bodies, pts, WorldGen.FORM_TILE, func(k: Vector2i, d: float) -> void:
		if made[0] == 0 or d < 4.0: made[0] += 1; _add_rock_body(k))

## Adds missing tiles within reach of any point, frees those well out of reach.
func _track(have: Dictionary, pts: Array[Vector4], size: float, make: Callable) -> void:
	var keep := {}
	for p in pts:
		var far := p.w + 22.0
		for x in range(floori((p.x - far) / size), floori((p.x + far) / size) + 1):
			for z in range(floori((p.z - far) / size), floori((p.z + far) / size) + 1):
				var k := Vector2i(x, z)
				var dx := maxf(maxf(x * size - p.x, p.x - (x + 1) * size), 0.0); var dz := maxf(maxf(z * size - p.z, p.z - (z + 1) * size), 0.0)
				var d := sqrt(dx * dx + dz * dz)
				if d <= far: keep[k] = true
				if d <= p.w and not have.has(k): make.call(k, d)
	for k: Vector2i in have.keys():
		if not keep.has(k): have[k].queue_free(); have.erase(k)

func _add_body(k: Vector2i, h: PackedFloat32Array) -> void:
	if _bodies.has(k): return
	if h.is_empty(): h = _collider_heights(k)
	var shape := HeightMapShape3D.new(); shape.map_width = BODY_N; shape.map_depth = BODY_N; shape.map_data = h
	var b := _body(); var c := CollisionShape3D.new(); c.shape = shape; c.scale = Vector3.ONE * 0.5
	b.position = Vector3((k.x + 0.5) * BODY_TILE, 0, (k.y + 0.5) * BODY_TILE)
	b.add_child(c); add_child(b); _bodies[k] = b

## Doubled, because the shape has 1 m cells and a uniform scale of 0.5 turns them into 0.5 m ones.
static func _collider_heights(k: Vector2i) -> PackedFloat32Array:
	var h := _sample(k.x * BODY_TILE, k.y * BODY_TILE, 0.5, BODY_N)
	var caves := WorldGen.cave_touches(Rect2(k.x * BODY_TILE, k.y * BODY_TILE, BODY_TILE, BODY_TILE).grow(0.5))
	for i in h.size():
		h[i] *= 2.0
		if caves:                                                              # NaN is a hole the physics engine leaves open
			var p := Vector3(k.x * BODY_TILE + (i % BODY_N) * 0.5, h[i] * 0.5, k.y * BODY_TILE + (i / BODY_N) * 0.5)
			if WorldGen.cave_void_rough(p) < WorldGen.CAVE_CUT + 3.0 and WorldGen.cave_void(p) < WorldGen.CAVE_CUT: h[i] = NAN
	return h

static func _body() -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = Defs.L_TERRAIN; b.collision_mask = 0
	return b

## The physics engine cooks a shape when it first enters the world. Do that now, high above the sea, instead of mid-dive.
static func warm_shapes(parent: Node, shapes: Array) -> void:
	var b := _body(); b.collision_layer = 0; b.position = Vector3(0, 3000, 0)
	for s: Shape3D in shapes: b.shape_owner_add_shape(b.create_shape_owner(b), s)
	parent.add_child(b); b.queue_free()

func _add_rock_body(k: Vector2i) -> void:
	if _rock_bodies.has(k): _rock_bodies[k].queue_free()
	var b := _body(); _rock_bodies[k] = b
	for f: Dictionary in WorldGen.formations(k.x, k.y):
		var xf: Transform3D = f.xf
		if f.r < SOLID_FROM or _rock_occupied(xf, f.kind): continue
		var o := b.create_shape_owner(b); b.shape_owner_add_shape(o, _shapes[f.kind].shape); b.shape_owner_set_transform(o, xf)
	add_child(b)

# ------------------------------------------------------------------------------------------------- rocks and stones
func _select_scatter() -> void:
	var pts: Array[Vector4] = [Vector4(_eye.x, _eye.y, _eye.z, ROCK_RANGE)]
	_track_scatter(_rocks, pts, WorldGen.FORM_TILE, &"rocks")
	for k: Vector2i in _rocks:                                                 # swap detail by distance; same transforms, other mesh
		var e: Dictionary = _rocks[k]; if e.is_empty(): continue
		var s := WorldGen.FORM_TILE
		var d := Vector2(maxf(maxf(k.x * s - _eye.x, _eye.x - (k.x + 1) * s), 0.0), maxf(maxf(k.y * s - _eye.z, _eye.z - (k.y + 1) * s), 0.0)).length()
		var lod := 0 if d < ROCK_LOD[0] + (6.0 if e.lod == 0 else 0.0) else (1 if d < ROCK_LOD[1] + (8.0 if e.lod < 2 else 0.0) else 2)
		if lod == e.lod: continue
		e.lod = lod
		for n: MultiMeshInstance3D in e.nodes: n.multimesh.mesh = _shapes[n.get_meta(&"form")].mesh[lod]
	pts[0].w = STONE_RANGE
	_track_scatter(_stones, pts, STONE_TILE, &"stones")

func _track_scatter(have: Dictionary, pts: Array[Vector4], size: float, kind: StringName) -> void:
	var p := pts[0]
	for k: Vector2i in have.keys():
		var c := Vector2((k.x + 0.5) * size - p.x, (k.y + 0.5) * size - p.z)
		if c.length() > p.w + size * 1.3:
			if have[k].has("nodes"): for n: Node in have[k].nodes: n.queue_free()
			have.erase(k)
	for x in range(floori((p.x - p.w) / size), floori((p.x + p.w) / size) + 1):
		for z in range(floori((p.z - p.w) / size), floori((p.z + p.w) / size) + 1):
			var k := Vector2i(x, z); if have.has(k): continue
			var d := Vector2((x + 0.5) * size - p.x, (z + 0.5) * size - p.z).length()
			if d > p.w + size * 0.6: continue
			have[k] = {}; _ask(d + (10.0 if kind == &"rocks" else 30.0), kind, k)

## Worker side: packs [transform, colour, radius] entries into one multimesh buffer. Returns [buffer, centres, radii, bounds].
static func _pack(list: Array, grow: float) -> Array:
	var buf := PackedFloat32Array(); buf.resize(list.size() * 16); var at := PackedVector3Array(); var rad := PackedFloat32Array(); var i := 0; var box := AABB()
	for e: Array in list:
		var t: Transform3D = e[0]; var c: Color = e[1]; var b := t.basis
		buf[i] = b.x.x; buf[i + 1] = b.y.x; buf[i + 2] = b.z.x; buf[i + 3] = t.origin.x; buf[i + 4] = b.x.y; buf[i + 5] = b.y.y; buf[i + 6] = b.z.y; buf[i + 7] = t.origin.y
		buf[i + 8] = b.x.z; buf[i + 9] = b.y.z; buf[i + 10] = b.z.z; buf[i + 11] = t.origin.z; buf[i + 12] = c.r; buf[i + 13] = c.g; buf[i + 14] = c.b; buf[i + 15] = c.a; i += 16
		at.append(t.origin); rad.append(e[2]); var o := AABB(t.origin, Vector3.ZERO).grow(e[2] * grow); box = o if i == 16 else box.merge(o)
	return [buf, at, rad, box]

## Leaves out whatever stands in a room or a cleared area. Most tiles are nowhere near one and pass untouched.
## Rocks (kind >= 0) are tested by their true shape, stones by their sphere.
func _kept(p: Array, kind := -1) -> PackedFloat32Array:
	var box: AABB = p[3]; var claimed := false; var buf: PackedFloat32Array = p[0]
	for c in _clear: claimed = claimed or box.grow(c.w + 2.0).has_point(Vector3(c.x, c.y, c.z))
	if not claimed and not _base_area.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)): return buf
	var out := PackedFloat32Array()
	for i in p[1].size():
		var j: int = i * 16; var gone: bool
		if kind >= 0: gone = _rock_occupied(Transform3D(Vector3(buf[j], buf[j + 4], buf[j + 8]), Vector3(buf[j + 1], buf[j + 5], buf[j + 9]), Vector3(buf[j + 2], buf[j + 6], buf[j + 10]), Vector3(buf[j + 3], buf[j + 7], buf[j + 11])), kind)
		else: gone = is_occupied(p[1][i], p[2][i])
		if not gone: out.append_array(buf.slice(j, j + 16))
	return out

func _multimesh(mesh: Mesh, buf: PackedFloat32Array, box: AABB) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.custom_aabb = box
	mm.mesh = mesh; mm.instance_count = buf.size() / 16
	mm.set_instance_transform(0, Transform3D.IDENTITY)                         # makes the engine keep a CPU copy; without one, a mesh swap reads back from the GPU
	mm.buffer = buf
	var n := MultiMeshInstance3D.new(); n.multimesh = mm
	return n

static func _rock_list(k: Vector2i) -> Dictionary:
	var by := {}
	for f: Dictionary in WorldGen.formations(k.x, k.y):
		if not by.has(f.kind): by[f.kind] = []
		by[f.kind].append([f.xf, f.col, f.r])
	for kind: int in by: by[kind] = _pack(by[kind], 5.0 if kind == WorldGen.Form.CHIMNEY or kind == WorldGen.Form.CHIMNEY_THIN else 2.2)
	return by

func _commit_rocks(k: Vector2i, by: Dictionary) -> void:
	if not _rocks.has(k): return
	_free_nodes(_rocks[k])
	var nodes: Array[Node] = []
	for kind: int in by:
		var buf := _kept(by[kind], kind)
		if buf.is_empty(): continue
		var n := _multimesh(_shapes[kind].mesh[2], buf, by[kind][3]); n.set_meta(&"form", kind)
		add_child(n); nodes.append(n)
	_rocks[k] = {"nodes": nodes, "lod": 2}

func _commit_stones(k: Vector2i, lists: Array) -> void:
	if not _stones.has(k): return
	var nodes: Array[Node] = []
	_free_nodes(_stones[k])
	for i in lists.size():
		var buf := _kept(lists[i])
		if buf.is_empty(): continue
		var n := _multimesh(_stone_meshes[i], buf, lists[i][3]); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n); nodes.append(n)
	_stones[k] = {"nodes": nodes}

func _free_nodes(e: Dictionary) -> void:
	for n: Node in e.get("nodes", []): n.queue_free()

enum Stone { PEBBLE, SHARD, RUBBLE, NODULE }
static func _stone_list(k: Vector2i) -> Array:
	var out := [[], [], [], []]; var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector3i(k.x, k.y, WorldGen._seed + 99))
	for i in 150:
		var x := (k.x + rng.randf()) * STONE_TILE; var z := (k.y + rng.randf()) * STONE_TILE
		var a := rng.randf(); var b := rng.randf(); var yaw := rng.randf() * TAU; var tilt := rng.randf()
		if x * x + z * z < 60.0: continue
		var y := WorldGen.height(x, z); var n := WorldGen.normal(x, z); var c := WorldGen.surface(x, z, y, n.y)
		var kind := Stone.PEBBLE; var p := 0.16; var s := lerpf(0.07, 0.34, b * b * b)
		if y > -65.0:
			if c.b > 0.25: kind = Stone.RUBBLE if a < 0.55 else Stone.PEBBLE; p = 0.95; s = lerpf(0.12, 0.42, b * b)
			elif c.r > 0.4: kind = Stone.SHARD; p = 0.7; s *= 1.3
		elif y > -345.0:
			p = clampf(0.10 + c.r * 0.9, 0.0, 0.9); kind = Stone.SHARD if a < p * 0.7 else Stone.PEBBLE; s *= 1.5
		elif y > -760.0: p = clampf(0.25 + c.r * 0.7, 0.0, 0.9); kind = Stone.SHARD if a < p * 0.8 else Stone.PEBBLE; s *= 1.9
		else: p = 0.75; kind = Stone.NODULE if a < 0.68 else Stone.SHARD; s = lerpf(0.05, 0.13, b) if kind == Stone.NODULE else s
		if a > p: continue
		var bs := Basis(Quaternion(Vector3.UP, Vector3.UP.slerp(n, 0.8).normalized())) * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, (tilt - 0.5) * 0.9)
		if kind == Stone.NODULE:                                                 # they lie in fields, a few to the square metre
			for q in 7:
				var o := Vector3(rng.randfn(0.0, 0.55), 0, rng.randfn(0.0, 0.55)); o.y = -(n.x * o.x + n.z * o.z) / maxf(n.y, 0.3); var ss := s * rng.randf_range(0.6, 1.5)
				out[kind].append([Transform3D(Basis(Vector3.UP, yaw + q).scaled(Vector3.ONE * ss), Vector3(x, y + ss * 0.25, z) + o), Color(1, 1, 0, 1), 0.3])
			continue
		out[kind].append([Transform3D(bs.scaled(Vector3.ONE * s), Vector3(x, y + s * 0.18, z)), Color(1.0, c.g, c.b if y > -65.0 or c.b > 0.3 else 0.0, 1.0), 0.4])
	for i in out.size(): out[i] = _pack(out[i], 2.0)
	return out

func _refresh_scatter(area: Rect2) -> void:
	for e: Array in [[_rocks, WorldGen.FORM_TILE, &"rocks"], [_stones, STONE_TILE, &"stones"]]:
		for k: Vector2i in e[0]:
			if area.intersects(Rect2(Vector2(k) * e[1], Vector2.ONE * e[1])): _ask(0.0, e[2], k)
	for k: Vector2i in _rock_bodies.keys():
		if area.intersects(Rect2(Vector2(k) * WorldGen.FORM_TILE, Vector2.ONE * WorldGen.FORM_TILE)): _add_rock_body(k)

func _base_touched(_key := Vector4i.ZERO) -> void: _base_dirty = true

## Rooms push loose rock aside: collects the columns the seabed base fills.
func _read_base() -> void:
	_base_dirty = false
	if Sim.base == null: return
	var was := _base_cells; _base_cells = {}; _base_area = Rect2(); var o := Sim.base.xform.origin
	var add := func(c: Vector3i) -> void:
		var k := Vector2i(c.x, c.z); var lo := o.y + c.y * Defs.CELL - 0.2; var span: Vector2 = _base_cells.get(k, Vector2(lo, lo))
		_base_cells[k] = Vector2(minf(span.x, lo), maxf(span.y, lo + Defs.CELL + 0.2))
		var r := Rect2(Vector2(o.x, o.z) + Vector2(k) * Defs.CELL, Vector2.ONE * Defs.CELL).grow(9.0); _base_area = _base_area.merge(r) if _base_area.has_area() else r
	for c: Vector3i in Sim.base.cell_comp: add.call(c)
	for k: Vector4i in Sim.base.panels:
		if k.w == 1: add.call(Vector3i(k.x, k.y + 1, k.z))                       # above every floor plate
	var area := Rect2(); var any := false
	for d: Dictionary in [was, _base_cells]:
		for k: Vector2i in d:
			if was.get(k) == _base_cells.get(k): continue
			var r := Rect2(Vector2(o.x, o.z) + Vector2(k) * Defs.CELL, Vector2.ONE * Defs.CELL)
			area = area.merge(r) if any else r; any = true
	if any: _refresh_scatter(area.grow(6.0))

func _adopt_sites(_is_new := true) -> void:
	var sites := Game.sys("sites")
	if sites == null or not sites.has_method("list"): return
	for s in sites.list():
		if s is Dictionary and s.get("pos") is Vector3: clear_area(s.pos, float(s.get("radius", 13.0)))

# ------------------------------------------------------------------------------------------------- smoking vents
func _update_smokers() -> void:
	if not _visual: return
	var vents := WorldGen.vents()
	for i in vents.size():
		var d := vents[i].distance_to(_eye)
		if _smokers.has(i):
			if d > VENT_RANGE + 20.0: _smokers[i].queue_free(); _smokers.erase(i)
			else: _smokers[i].get_node(^"mid").emitting = not _capped(vents[i])
		elif d < VENT_RANGE: _smokers[i] = _make_smoker(i); add_child(_smokers[i])
	var cur := Ocean.current(_eye, Sim.time)
	for n: Node3D in _smokers.values():
		for p in n.get_children():
			if p is GPUParticles3D: p.process_material.gravity = Vector3(cur.x * 0.10, 0.05, cur.z * 0.10)
	if _halo_mat and Game.env and Game.env.has_method("visibility"): _halo_mat.set_shader_parameter("haze", 3.0 / maxf(float(Game.env.visibility()), 4.0))

# ------------------------------------------------------------------------------------------------- the KESTREL cable
## The armoured cable along WorldGen.cable_x(): from the shore down the shelf, then the canyon floor to the station. It
## dives under the sediment now and then and wherever a wreck lies. Yellow marker posts stand beside it every 80 m; most
## still pulse amber, so from inside the canyon the next one shows in the dark ahead.
const CABLE_STEP := 2.0
const CABLE_PIECE := 64.0                       ## m of z per drawn piece
const CABLE_SHOW := 170.0
const MARK_EVERY := 80.0
const PROPS := "res://world/sites/props.gd"
var _cable := {}                                ## piece index -> Node3D
static var _post_mesh: ArrayMesh

func _update_cable() -> void:
	var z0 := WorldGen.CABLE_Z.x; var last := floori((WorldGen.CABLE_Z.y - z0) / CABLE_PIECE)
	for k: int in _cable.keys():
		if _cable_gap(k) > CABLE_SHOW + 40.0: _cable[k].queue_free(); _cable.erase(k)
	for k in range(maxi(0, floori((_eye.z - CABLE_SHOW - z0) / CABLE_PIECE)), mini(last, floori((_eye.z + CABLE_SHOW - z0) / CABLE_PIECE)) + 1):
		if not _cable.has(k) and _cable_gap(k) < CABLE_SHOW: _cable[k] = _cable_piece(k); add_child(_cable[k])

func _cable_gap(k: int) -> float:                                            # from the eye to the nearest end of a piece, flat
	var a := WorldGen.CABLE_Z.x + k * CABLE_PIECE; var z := clampf(_eye.z, a, minf(a + CABLE_PIECE, WorldGen.CABLE_Z.y))
	return Vector2(WorldGen.cable_x(z) - _eye.x, z - _eye.z).length()

## 0 lying on the floor .. 1 under it: inside a cleared site, and in long stretches where the sediment has covered it.
func _buried(x: float, z: float) -> float:
	var b := smoothstep(0.62, 0.8, sin(z * 0.0173 + 0.7) * sin(z * 0.0411 + 2.0))
	for c in _clear: b = maxf(b, smoothstep(c.w + 4.0, c.w, Vector2(c.x - x, c.z - z).length()))
	return b

func _cable_piece(k: int) -> Node3D:
	var root := Node3D.new(); root.name = "cable_%d" % k
	var a := WorldGen.CABLE_Z.x + k * CABLE_PIECE; var b := minf(a + CABLE_PIECE, WorldGen.CABLE_Z.y)
	var pts := PackedVector3Array(); var z := a
	while z <= b + 0.01:
		var x := WorldGen.cable_x(z); pts.append(Vector3(x, WorldGen.height(x, z) + 0.06 - 0.5 * _buried(x, z), z)); z += CABLE_STEP
	var kit := MeshKit.new(); kit.tube(pts, 0.085, "rubber", 7, 0.0)
	var n := kit.node(false); n.visibility_range_end = CABLE_SHOW; root.add_child(n)
	var m := ceilf(a / MARK_EVERY) * MARK_EVERY
	while m < b: _add_mark(root, m); m += MARK_EVERY
	return root

func _add_mark(root: Node3D, z: float) -> void:
	var x := WorldGen.cable_x(z) + 1.4; var at := Vector3(x, WorldGen.height(x, z) - 0.05, z)
	if _clear.any(func(c: Vector4) -> bool: return Vector2(c.x - x, c.z - z).length() < c.w + 4.0): return      # not in a wreck's clearing
	var post := MeshInstance3D.new(); post.mesh = _post(); post.position = at; post.rotation.y = z * 0.37; root.add_child(post)
	if hash(Vector2i(int(z), WorldGen._seed)) % 10 < 3: return                 # three in ten have run flat
	var props: Variant = load(PROPS) if ResourceLoader.exists(PROPS) else null
	var kind: Variant = props.get("Beacon") if props is GDScript else null
	if not kind is GDScript: return
	var lamp: Node3D = (kind as GDScript).new(); lamp.position = at + Vector3(0, 1.66, 0)
	for e: Array in [["color", Color(1.0, 0.6, 0.16)], ["pattern", "pulse"], ["period", 3.2], ["phase", fposmod(z * 0.031, 3.2)], ["energy", 0.8], ["reach", 7.0], ["halo", 2.6], ["power", 10.0], ["lens", 0.05]]:
		lamp.set(e[0], e[1])
	root.add_child(lamp)

static func _post() -> ArrayMesh:                                            # a clump weight, a yellow post, a float with the lamp on top
	if _post_mesh: return _post_mesh
	var k := MeshKit.new()
	k.box(Vector3(0.62, 0.32, 0.62), Vector3(0, 0.12, 0), "concrete", 0.04)
	k.cyl(0.045, 1.45, Vector3(0, 0.95, 0), "paint_yellow", Vector3.ZERO, 10, 0.01)
	k.cyl(0.13, 0.3, Vector3(0, 1.5, 0), "paint_yellow", Vector3.ZERO, 14, 0.03)
	k.cyl(0.135, 0.06, Vector3(0, 1.42, 0), "paint_dark", Vector3.ZERO, 14, 0.01)
	k.cyl(0.05, 0.05, Vector3(0, 1.68, 0), "steel_dark", Vector3.ZERO, 10, 0.01)
	_post_mesh = k.mesh()
	return _post_mesh

## Something is built over the hole, so it stops smoking there (the ring of chimneys goes on).
func _capped(v: Vector3) -> bool:
	if Sim.base == null: return false
	for d: Device in Sim.base.devices.values():
		if (Sim.base.xform * d.xform.origin).distance_squared_to(v) < 9.0: return true
	return false

func _make_smoker(i: int) -> Node3D:
	var root := Node3D.new(); var v := WorldGen.vents()[i]; root.position = v
	var tops := PackedVector3Array()
	for q in WorldGen.chimneys(i):
		var sc := q.basis.get_scale().x; var top := q * Vector3(0, CHIMNEY_TOP[0 if sc > 1.6 else 1], 0) - v; tops.append(top)
		var h := _halo(top + Vector3(0, 0.22 * sc, 0), 0.85 * sc, 0.32)              # warm water over the mouth, seen from the side too
		if h: root.add_child(h)
	root.add_child(_smoke(tops, 44 * tops.size(), 1.0, "ring"))
	root.add_child(_smoke(PackedVector3Array([Vector3(0, 0.1, 0)]), 60, 1.2, "mid"))
	# the hole itself: a low cracked lip, hidden under a generator once one stands here
	var k := MeshInstance3D.new(); k.mesh = _shapes[-1].mesh[0]; root.add_child(k)
	var hh := _halo(Vector3(0, 0.3, 0), 1.8, 0.28)
	if hh: root.add_child(hh)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.36, 0.12); l.light_energy = 0.35; l.omni_range = 4.0; l.position.y = 0.5; l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0; l.distance_fade_length = 15.0; l.light_specular = 0.2; l.light_cull_mask = 0xFFFFF & ~SMOKE_LAYER; root.add_child(l)
	return root

## A soft halo that faces the camera (the shared glow shader). Null when that shader is missing.
static var _halo_mat: ShaderMaterial
static var _halo_quad: QuadMesh
func _halo(at: Vector3, size: float, power: float) -> MeshInstance3D:
	if _halo_mat == null:
		if not ResourceLoader.exists(GLOW_SHADER): return null
		_halo_mat = ShaderMaterial.new(); _halo_mat.shader = load(GLOW_SHADER); _halo_mat.set_shader_parameter("glow_color", Color(1.0, 0.40, 0.12))
		_halo_quad = QuadMesh.new(); _halo_quad.size = Vector2.ONE
	var h := MeshInstance3D.new(); h.mesh = _halo_quad; h.material_override = _halo_mat; h.position = at; h.scale = Vector3.ONE * size
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; h.set_instance_shader_parameter(&"power", power)
	return h

func _smoke(points: PackedVector3Array, amount: int, power: float, id: String) -> GPUParticles3D:
	var img := Image.create(points.size(), 1, false, Image.FORMAT_RGBF)
	for j in points.size(): img.set_pixel(j, 0, Color(points[j].x, points[j].y, points[j].z))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS; m.emission_point_texture = ImageTexture.create_from_image(img); m.emission_point_count = points.size()
	m.direction = Vector3.UP; m.spread = 7.0; m.initial_velocity_min = 1.3 * power; m.initial_velocity_max = 1.8 * power; m.damping_min = 0.10; m.damping_max = 0.18
	m.gravity = Vector3(0, 0.04, 0); m.angle_min = -180.0; m.angle_max = 180.0; m.angular_velocity_min = -14.0; m.angular_velocity_max = 14.0
	m.scale_min = 0.8; m.scale_max = 1.3
	var sc := Curve.new(); sc.max_value = 5.0; sc.add_point(Vector2(0, 0.42)); sc.add_point(Vector2(0.3, 1.7)); sc.add_point(Vector2(1, 4.2)); var sct := CurveTexture.new(); sct.curve = sc; m.scale_curve = sct
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.05, 0.40, 1.0])
	g.colors = PackedColorArray([Color(0.012, 0.018, 0.020, 0.0), Color(0.040, 0.044, 0.044, 0.36), Color(0.085, 0.092, 0.090, 0.50), Color(0.11, 0.12, 0.118, 0.0)])
	var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt
	m.turbulence_enabled = true; m.turbulence_noise_strength = 0.6; m.turbulence_noise_scale = 2.2; m.turbulence_influence_min = 0.004; m.turbulence_influence_max = 0.016        # a share per tick: more stops the smoke over the mouth, in balls
	var p := GPUParticles3D.new(); p.name = id; p.amount = amount; p.lifetime = 6.5; p.preprocess = 6.0; p.fixed_fps = 30; p.process_material = m; p.local_coords = false
	p.layers = SMOKE_LAYER; p.visibility_aabb = AABB(Vector3(-18, -2, -18), Vector3(36, 34, 36)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new(); q.size = Vector2.ONE * 0.9; q.material = _smoke_material(); p.draw_pass_1 = q
	return p

static var _smoke_mat: StandardMaterial3D
static func _smoke_material() -> StandardMaterial3D:
	if _smoke_mat: return _smoke_mat
	var n := FastNoiseLite.new(); n.seed = 4; n.frequency = 0.045; n.fractal_octaves = 4
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96: for x in 96:
		var r := Vector2(x - 47.5, y - 47.5).length() / 47.5; var v := n.get_noise_2d(x, y)
		img.set_pixel(x, y, Color(0.85 + v * 0.6, 0.85 + v * 0.6, 0.85 + v * 0.6, clampf((1.0 - r) * 1.7 + v * 1.1, 0.0, 1.0) * smoothstep(1.0, 0.55, r)))
	img.generate_mipmaps(); _smoke_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new(); m.albedo_texture = _smoke_tex; m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.roughness = 1.0; m.metallic_specular = 0.0
	m.proximity_fade_enabled = true; m.proximity_fade_distance = 0.7
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 34.0; m.distance_fade_max_distance = 12.0
	_smoke_mat = m
	return m

# ------------------------------------------------------------------------------------------------- material
static func _make_material() -> ShaderMaterial:
	var layers := ["sand", "rock", "basalt", "coral_rock"]
	var alb: Array[Image] = []; var nrm: Array[Image] = []; var ra: Array[Image] = []
	for l: String in layers:
		alb.append(_imported(l + "_albedo")); nrm.append(_imported(l + "_normal"))
		var r := _image(l + "_rough", Image.FORMAT_L8, 512).get_data(); var a := _image(l + "_ao", Image.FORMAT_L8, 512).get_data()
		var both := PackedByteArray(); both.resize(512 * 512 * 2)
		for i in 512 * 512: both[i * 2] = r[i]; both[i * 2 + 1] = a[i]
		ra.append(Image.create_from_data(512, 512, false, Image.FORMAT_RG8, both)); ra[-1].generate_mipmaps()
	alb = _uniform(alb, Image.FORMAT_RGB8); nrm = _uniform(nrm, Image.FORMAT_RG8)
	var m := ShaderMaterial.new(); m.shader = load("res://world/terrain.gdshader")
	m.render_priority = 1                                                   # after hulls, machines and wrecks: what they hide is then never shaded (the ground is the dearest skin there is)
	for e: Array in [["tex_albedo", alb], ["tex_normal", nrm], ["tex_ra", ra]]:
		var t := Texture2DArray.new(); t.create_from_images(e[1]); m.set_shader_parameter(e[0], t)
	var ch: Array[PackedByteArray] = []
	for f: float in [0.012, 0.02, 0.035, 0.028]:
		var n := FastNoiseLite.new(); n.seed = 60 + ch.size(); n.frequency = f; n.fractal_octaves = 5
		ch.append(n.get_seamless_image(256, 256).get_data())
	var px := PackedByteArray(); px.resize(256 * 256 * 4)
	for i in 256 * 256: px[i * 4] = ch[0][i]; px[i * 4 + 1] = ch[1][i]; px[i * 4 + 2] = ch[2][i]; px[i * 4 + 3] = ch[3][i]
	var ni := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, px); ni.generate_mipmaps()
	m.set_shader_parameter("tex_noise", ImageTexture.create_from_image(ni))
	_stone_material = m.duplicate(); _stone_material.set_shader_parameter("shrink_from", STONE_RANGE * 0.62); _stone_material.set_shader_parameter("shrink_to", STONE_RANGE * 0.95)
	return m

## A ground layer as imported (VRAM compressed, with mipmaps), or a flat stand-in when the file is missing.
static func _imported(id: String) -> Image:
	var path := "res://assets/textures/%s.jpg" % id
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	var img: Image = t.get_image() if t else null
	if img == null or img.is_empty(): img = Image.create(1024, 1024, false, Image.FORMAT_RGB8); img.fill(Color(0.5, 0.5, 1.0) if id.ends_with("normal") else Color(0.6, 0.6, 0.6))
	return img

## A texture array wants one size, format and mip chain. The imports normally give that already; anything else is
## unpacked to `format` at 1024 px and gets its mipmaps here.
static func _uniform(set_: Array[Image], format: Image.Format) -> Array[Image]:
	var a := set_[0]
	if set_.all(func(i: Image) -> bool: return i.get_format() == a.get_format() and i.get_size() == a.get_size() and i.has_mipmaps()): return set_
	var out: Array[Image] = []
	for i in set_: var c := _plain(i, format, 1024); c.generate_mipmaps(); out.append(c)
	return out

static func _image(id: String, format: Image.Format, size: int) -> Image: return _plain(_imported(id), format, size)

static func _plain(src: Image, format: Image.Format, size: int) -> Image:
	var img := src.duplicate() as Image
	if img.is_compressed(): img.decompress()
	img.clear_mipmaps()
	if img.get_width() != size or img.get_height() != size: img.resize(size, size, Image.INTERPOLATE_BILINEAR)
	img.convert(format)
	return img

# ------------------------------------------------------------------------------------------------- rock shapes (unit size, built once)
const CHIMNEY_TOP: Array[float] = [2.45, 2.75]

static func _make_shapes() -> void:
	for l in LEVELS: _indices(CELLS[l])
	if not _shapes.is_empty(): return
	var visual := DisplayServer.get_name() != "headless"
	for s in 5: _sphere(s)
	var kinds := WorldGen.Form.size(); var raw := []; raw.resize((kinds + 1) * 3)
	var tools: Array = []                                                      # noise and dice are made and set up here; workers only read them
	for i in raw.size(): tools.append(_form_tools(i / 3, i % 3))
	var id := WorkerThreadPool.add_group_task(func(i: int) -> void:
		if i % 3 > 0 or visual: raw[i] = _form_arrays(i / 3, i % 3, tools[i]), raw.size())
	WorkerThreadPool.wait_for_group_task_completion(id)
	tools.clear()                                                              # freed here, on the main thread
	for k in kinds + 1:
		var lo: Array = raw[k * 3 + 2]; var coarse := _mesh(lo)
		var e := {"mesh": [_mesh(raw[k * 3]), _mesh(raw[k * 3 + 1]), coarse] if visual else [coarse, coarse, coarse], "box": _bounds([raw[k * 3 + 1], lo])}
		if k == kinds: _shapes[-1] = e; break                                    # the lip of a vent has no collider
		if k == WorldGen.Form.ARCH or k == WorldGen.Form.TABLE: e.shape = coarse.create_trimesh_shape()
		else: var c := ConvexPolygonShape3D.new(); c.points = lo[Mesh.ARRAY_VERTEX] if lo[Mesh.ARRAY_VERTEX].size() > 60 else raw[k * 3 + 1][Mesh.ARRAY_VERTEX]; e.shape = c
		_shapes[k] = e
	if visual:
		for i in Stone.size(): var m := _mesh(_stone_arrays(i)); m.surface_set_material(0, _stone_material); _stone_meshes.append(m)

static func _bounds(arrays: Array) -> AABB:                                  # unit-space box of a shape over its detail levels
	var box := AABB(); var first := true
	for a: Array in arrays:
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]: box = AABB(v, Vector3.ZERO) if first else box.expand(v); first = false
	return box

static func _mesh(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if _material: m.surface_set_material(0, _material)
	return m

static var _spheres := {}
static func _sphere(sub: int) -> Array:                                       # [points, indices]
	if _spheres.has(sub): return _spheres[sub]
	var p := PackedVector3Array(); var idx := PackedInt32Array()
	if sub == 0:
		var t := (1.0 + sqrt(5.0)) / 2.0
		for v: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]: p.append(v.normalized())
		idx = PackedInt32Array([0, 5, 11, 0, 1, 5, 0, 7, 1, 0, 10, 7, 0, 11, 10, 1, 9, 5, 5, 4, 11, 11, 2, 10, 10, 6, 7, 7, 8, 1, 3, 4, 9, 3, 2, 4, 3, 6, 2, 3, 8, 6, 3, 9, 8, 4, 5, 9, 2, 11, 4, 6, 10, 2, 8, 7, 6, 9, 1, 8])
	else:
		var b := _sphere(sub - 1); p = b[0].duplicate(); var mid := {}
		var half := func(i: int, j: int) -> int:
			var k := Vector2i(mini(i, j), maxi(i, j))
			if not mid.has(k): mid[k] = p.size(); p.append(((p[i] + p[j]) * 0.5).normalized())
			return mid[k]
		var bi: PackedInt32Array = b[1]
		for i in range(0, bi.size(), 3):
			var x := bi[i]; var y := bi[i + 1]; var z := bi[i + 2]
			var xy: int = half.call(x, y); var yz: int = half.call(y, z); var zx: int = half.call(z, x)
			idx.append_array([x, xy, zx, y, yz, xy, z, zx, yz, xy, yz, zx])
	_spheres[sub] = [p, idx]
	return _spheres[sub]

## Merges vertex lists into mesh arrays with smooth normals and a baked shade (darker near the ground and in folds).
static func _finish(p: PackedVector3Array, idx: PackedInt32Array, ground := 0.12) -> Array:
	var n := PackedVector3Array(); n.resize(p.size())
	for i in range(0, idx.size(), 3):
		var a := p[idx[i]]; var f := (p[idx[i + 2]] - a).cross(p[idx[i + 1]] - a)
		n[idx[i]] += f; n[idx[i + 1]] += f; n[idx[i + 2]] += f
	var fold := PackedFloat32Array(); fold.resize(p.size())
	for i in p.size(): n[i] = n[i].normalized()
	for i in range(0, idx.size(), 3):                                          # how far the neighbours rise above each point
		for e in 3:
			var a := idx[i + e]; var b := idx[i + (e + 1) % 3]; var d := p[b] - p[a]; var l := maxf(d.length(), 1e-4)
			fold[a] += n[a].dot(d) / l; fold[b] -= n[b].dot(d) / l
	var c := PackedColorArray(); c.resize(p.size())
	for i in p.size(): c[i] = Color(1, 1, 1, clampf((0.5 + 0.5 * smoothstep(ground - 0.35, ground + 0.45, p[i].y)) * (1.0 - clampf(fold[i] * 0.16, -0.1, 0.5)), 0.2, 1.0))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = idx
	return a

## Dice and noise for one rock shape. A noise is a resource and its setters emit signals, so it is set up on the main thread.
static func _form_tools(kind: int, lod: int) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = 500 + kind
	var ns := FastNoiseLite.new(); ns.seed = 70 + kind; ns.frequency = 1.1; ns.fractal_octaves = 4 if lod < 2 else 2
	return [rng, ns]

## Runs on several threads at once. Untyped operators are a trap there: the engine writes the resolved operator into the script the first time
## a line runs, without a lock for readers, and a second thread on the same line jumps into nothing. So F is a constant, not a variable.
const F := WorldGen.Form
static func _form_arrays(kind: int, lod: int, tools: Array) -> Array:     # lod 0 fine, 1 middle, 2 coarse and also the collider
	var hi := lod < 2; var rng: RandomNumberGenerator = tools[0]; var ns: FastNoiseLite = tools[1]
	match kind:
		F.COLUMNS: return _columns(rng, hi)
		F.PILLOW: return _pillows(rng, ns, lod)
		F.CHIMNEY: return _chimney(ns, hi, 0.62, CHIMNEY_TOP[0], 0.26)
		F.CHIMNEY_THIN: return _chimney(ns, hi, 0.34, CHIMNEY_TOP[1], 0.14)
		F.ARCH: return _arch(ns, hi)
	if kind == F.size(): return _lip(ns)
	var big := kind in [F.LEDGE, F.SLAB, F.SPIRE, F.BLOCK]                       # cliff pieces are large; corals and boulders get by with less
	var sph := _sphere((4 if big else 3) - lod); var pts: PackedVector3Array = sph[0].duplicate()
	var size := Vector3(1.05, 0.85, 1.0); var planes: Array[Plane] = []; var rough := 0.10; var cuts := 0; var lo := 0.62; var top := 0.86
	match kind:
		F.BOULDER: cuts = 15
		F.BLOCK: size = Vector3(1.25, 1.1, 1.1); cuts = 7; rough = 0.06
		F.ROUND: size = Vector3(1.05, 0.78, 0.95); cuts = 5; lo = 0.72; top = 0.95; rough = 0.13
		F.SLAB: size = Vector3(1.4, 0.75, 1.1); planes = [Plane(Vector3(0.05, 1, 0.1).normalized(), 0.34), Plane(Vector3(-0.08, -1, 0.05).normalized(), 0.34)]; cuts = 7; lo = 0.8; top = 1.05; rough = 0.07
		F.LEDGE: size = Vector3(1.5, 0.95, 1.35); planes = [Plane(Vector3(0.04, 1, 0.12).normalized(), 0.33), Plane(Vector3(0.05, -0.80, 0.60).normalized(), 0.42)]; cuts = 6; lo = 0.92; top = 1.2; rough = 0.08
		F.SPIRE: size = Vector3(0.62, 1.95, 0.58); cuts = 9; lo = 0.40; top = 0.62; rough = 0.10
	if kind == F.BLOCK:
		var b := Basis.from_euler(Vector3(0.12, 0.3, -0.1))
		for v: Vector3 in [b.x, -b.x, b.y, -b.y, b.z, -b.z]: planes.append(Plane(v, rng.randf_range(0.6, 0.82)))
	for i in cuts:
		var d := Vector3(rng.randfn(), rng.randfn() * 0.8, rng.randfn()).normalized()
		planes.append(Plane(d, rng.randf_range(lo, top) * (1.9 if kind == F.SPIRE and absf(d.y) > 0.6 else 1.0)))
	var lumps: Array[Vector4] = []
	if kind == F.BOMMIE:
		for i in 11: var d := Vector3(rng.randfn(), rng.randf_range(-0.2, 1.1), rng.randfn()).normalized(); lumps.append(Vector4(d.x, d.y, d.z, rng.randf_range(0.18, 0.42)))
	for i in pts.size():
		var d := pts[i]; var p := d * size; var amp := rough
		match kind:
			F.BOMMIE:
				var r := 0.66
				for l in lumps: r += l.w * smoothstep(0.72, 0.98, d.dot(Vector3(l.x, l.y, l.z)))
				p = d * r; p.y = p.y * 1.15 + 0.1; amp = 0.10
				if d.y < 0.1: p *= Vector3(0.86, 1, 0.86)                            # waisted: worn by sand near the bottom
			F.HEAD: p = d * Vector3(1.0, 0.78, 0.95); p.y += 0.05; amp = 0.06
			F.TABLE:
				var y := d.y * 0.72; var ring := Vector2(d.x, d.z).normalized() if absf(d.y) < 0.999 else Vector2.ZERO; var flat := sqrt(maxf(0.0, 1.0 - d.y * d.y))
				var wide := lerpf(0.42, 1.18, smoothstep(-0.05, 0.42, d.y)) + 0.22 * smoothstep(-0.55, -0.9, d.y)
				p = Vector3(ring.x * wide * pow(flat, 0.7), minf(y, 0.55) + 0.25, ring.y * wide * pow(flat, 0.7)); amp = 0.11
			F.SPIRE: p.x *= 1.0 - 0.42 * clampf(d.y, -0.2, 1.0); p.z *= 1.0 - 0.42 * clampf(d.y, -0.2, 1.0); p.x += 0.10 * d.y * d.y
		for pl in planes:
			var o := pl.distance_to(p)
			if o > 0.0: p -= pl.normal * o * 0.94
		var nv := ns.get_noise_3dv(p * 1.3)
		p += d * nv * amp * 2.0
		if kind in [F.SLAB, F.LEDGE, F.BLOCK, F.SPIRE] and hi:                    # bedding planes: harder layers stand out
			var q := p.y * (9.0 if kind != F.SPIRE else 5.0) + nv * 1.5; var bed := smoothstep(0.3, 0.7, pingpong(q, 1.0))
			p.x *= 1.0 - 0.045 * bed; p.z *= 1.0 - 0.045 * bed
		elif kind == F.HEAD and hi: p += d * 0.035 * (1.0 - absf(ns.get_noise_3dv(d * 5.5)) * 5.0)       # brain coral furrows
		elif kind == F.BOMMIE or kind == F.TABLE: p += d * 0.07 * ns.get_noise_3dv(d * 4.0)
		pts[i] = p
	return _finish(pts, sph[1], -0.45 if kind == F.LEDGE or kind == F.SLAB else 0.12)

static func _columns(rng: RandomNumberGenerator, hi: bool) -> Array:         # cooled lava: a bundle of six-sided pillars
	var p := PackedVector3Array(); var idx := PackedInt32Array(); var r := 0.2
	for q in range(-2, 3):
		for w in range(-2, 3):
			if absi(q + w) > 2: continue
			var c := Vector2(q + w * 0.5, w * 0.866) * r * 1.86; var h := 1.25 - c.length() * 0.85 + rng.randf_range(-0.28, 0.28)
			var lean := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03)); var cap := Vector3(c.x, h, c.y) + lean; var tilt := rng.randf_range(-0.05, 0.05)
			for s in 6:                                                             # separate faces keep the edges crisp
				var a0 := TAU * s / 6.0; var a1 := TAU * (s + 1) / 6.0; var b := p.size()
				var o0 := Vector3(cos(a0), 0, sin(a0)) * r; var o1 := Vector3(cos(a1), 0, sin(a1)) * r; var base := Vector3(c.x, -0.9, c.y)
				var t0 := cap + o0 * 0.96 + Vector3(0, o0.x * tilt * 5.0, 0); var t1 := cap + o1 * 0.96 + Vector3(0, o1.x * tilt * 5.0, 0)
				if hi:                                                                 # joints: slight steps in the middle
					var m := rng.randf_range(0.35, 0.65); var m0 := (base + o0).lerp(t0, m); var m1 := (base + o1).lerp(t1, m); var out := (o0 + o1) * 0.05
					p.append_array([base + o0, base + o1, m1, m0, m0 + out, m1 + out, t1, t0]); idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3, b + 4, b + 5, b + 6, b + 4, b + 6, b + 7])
				else: p.append_array([base + o0, base + o1, t1, t0]); idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
				var e := p.size(); p.append_array([cap, t0, t1]); idx.append_array([e, e + 1, e + 2])
	return _finish(p, idx, 0.0)

static func _pillows(rng: RandomNumberGenerator, ns: FastNoiseLite, lod: int) -> Array:
	var p := PackedVector3Array(); var idx := PackedInt32Array(); var sph := _sphere(3 - lod)
	for i in 7:
		var a := i * 2.4 + rng.randf_range(-0.4, 0.4); var r := 0.0 if i == 0 else rng.randf_range(0.42, 0.68); var c := Vector3(cos(a) * r, rng.randf_range(-0.02, 0.18) + (0.3 if i == 0 else 0.0), sin(a) * r)
		var s := Vector3(rng.randf_range(0.36, 0.52), rng.randf_range(0.27, 0.36), rng.randf_range(0.36, 0.60)); var b := Basis(Vector3.UP, -a); var o := p.size()
		for v: Vector3 in sph[0]:
			var q := b * (v * s) + c; p.append(q + v * ns.get_noise_3dv(q * 1.6) * 0.09 + v * 0.02 * sin(q.x * 26.0 + q.z * 9.0))   # wrinkled skin
		for j: int in sph[1]: idx.append(j + o)
	return _finish(p, idx, 0.0)

static func _chimney(ns: FastNoiseLite, hi: bool, r0: float, top: float, r1: float) -> Array:
	var p := PackedVector3Array(); var idx := PackedInt32Array(); var seg := 20 if hi else 9; var rows := 34 if hi else 9
	for j in rows + 3:
		var u := minf(float(j) / rows, 1.0); var y := lerpf(-0.35, top, u)
		var r := lerpf(r0, r1, pow(u, 0.62)) * (1.0 + 0.30 * maxf(0.0, ns.get_noise_1d(u * 9.0)) * 2.0)                       # flanges
		if j == rows + 1: r *= 0.55
		elif j == rows + 2: r *= 0.45; y -= 0.35                                    # dark throat
		var off := Vector2(ns.get_noise_1d(y * 0.8 + 40.0), ns.get_noise_1d(y * 0.8 + 90.0)) * 0.35 * smoothstep(0.0, 1.0, y)
		if u >= 1.0: off = Vector2(ns.get_noise_1d(top * 0.8 + 40.0), ns.get_noise_1d(top * 0.8 + 90.0)) * 0.35
		for s in seg:
			var a := TAU * s / seg; var d := Vector3(cos(a), 0, sin(a)); var n := ns.get_noise_3d(d.x * 1.3, y * 1.8, d.z * 1.3)
			p.append(Vector3(off.x, y, off.y) + d * r * (1.0 + 0.55 * n) + Vector3(0, n * 0.08 if u < 1.0 else n * 0.16, 0))
	for j in rows + 2:
		for s in seg:
			var a := j * seg + s; var b := j * seg + (s + 1) % seg
			idx.append_array([a, b, b + seg, a, b + seg, a + seg])
	for i in p.size(): p[i] -= Vector3(ns.get_noise_1d(top * 0.8 + 40.0), 0, ns.get_noise_1d(top * 0.8 + 90.0)) * 0.35 * smoothstep(0.0, 1.0, p[i].y)    # opening straight above the foot
	var a := _finish(p, idx, 0.1); var uv := PackedVector2Array(); uv.resize(p.size())
	for j in rows + 3:                                                         # UV2: x heat (the throat glows, the rim a little), y height up the stack
		var heat: float = 0.0 if j < rows - 1 else [0.10, 0.42, 0.85, 1.0][j - rows + 1]
		for q in seg: uv[j * seg + q] = Vector2(heat, minf(float(j) / rows, 1.0))
	a[Mesh.ARRAY_TEX_UV2] = uv
	return a

static func _lip(ns: FastNoiseLite) -> Array:
	var p := PackedVector3Array(); var idx := PackedInt32Array(); var seg := 28
	var prof: Array[Vector2] = [Vector2(1.25, -0.12), Vector2(1.0, 0.03), Vector2(0.72, 0.12), Vector2(0.52, 0.20), Vector2(0.36, 0.17), Vector2(0.24, -0.05), Vector2(0.12, -0.5)]
	for q in prof:
		for s in seg: var a := TAU * s / seg; var n := ns.get_noise_2d(cos(a) * 2.2 + q.x, sin(a) * 2.2); p.append(Vector3(cos(a) * q.x * (1.0 + 0.45 * n), q.y * (1.0 + 0.9 * n), sin(a) * q.x * (1.0 + 0.45 * n)))
	for j in prof.size() - 1:
		for s in seg: var a := j * seg + s; var b := j * seg + (s + 1) % seg; idx.append_array([a, b, b + seg, a, b + seg, a + seg])
	var out := _finish(p, idx, -0.1); var col: PackedColorArray = out[Mesh.ARRAY_COLOR]; var uv := PackedVector2Array(); uv.resize(p.size())
	for i in p.size():
		col[i] = Color(1, 1, 1, col[i].a * (0.1 if i >= seg * 5 else 1.0))
		uv[i] = Vector2(1.0 if i >= seg * 6 else (0.75 if i >= seg * 5 else (0.25 if i >= seg * 4 else 0.0)), 1.0)      # the hole glows from inside
	out[Mesh.ARRAY_COLOR] = col; out[Mesh.ARRAY_TEX_UV2] = uv
	return out

static func _arch(ns: FastNoiseLite, hi: bool) -> Array:                    # spans local X, feet at x = +-0.85, crown near y = 1
	var p := PackedVector3Array(); var idx := PackedInt32Array(); var seg := 22 if hi else 9; var rows := 46 if hi else 15
	for j in rows + 1:
		var a := lerpf(-0.24, PI + 0.24, float(j) / rows); var c := Vector3(cos(a) * 0.85, sin(a) * 0.86, 0.0); var up := Vector3(cos(a), sin(a), 0)
		c.x += 0.10 * sin(a * 2.0 + 0.5)
		var r := 0.21 + 0.17 * pow(absf(cos(a)), 1.6) + 0.06 * ns.get_noise_1d(a * 3.0)
		for s in seg:
			var b := TAU * s / seg; var d := up * cos(b) + Vector3(0, 0, 1) * sin(b) * 1.25
			var q := c + d * r; p.append(q + d * ns.get_noise_3dv(q * 2.2) * 0.20)
	for j in rows:
		for s in seg: var a := j * seg + s; var b := j * seg + (s + 1) % seg; idx.append_array([a, b, b + seg, a, b + seg, a + seg])
	return _finish(p, idx, 0.0)

static func _stone_arrays(kind: int) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = 900 + kind; var ns := FastNoiseLite.new(); ns.seed = 12 + kind; ns.frequency = 1.0
	var p := PackedVector3Array(); var idx := PackedInt32Array()
	match kind:
		Stone.RUBBLE:                                                             # broken coral branches
			for i in 5:
				var a := Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.7, 0.7)); var d := Vector3(rng.randfn(), rng.randf_range(-0.1, 0.5), rng.randfn()).normalized() * rng.randf_range(0.5, 0.9)
				var u := d.cross(Vector3.UP).normalized(); var w := u.cross(d).normalized(); var r := rng.randf_range(0.10, 0.17); var o := p.size()
				for j in 4:
					var rr: float = r * [0.7, 1.0, 0.85, 0.35][j]
					for s in 5: p.append(a + d * (j / 3.0) + (u * cos(TAU * s / 5.0) + w * sin(TAU * s / 5.0)) * rr * rng.randf_range(0.8, 1.25))
				for j in 3: for s in 5: var q := o + j * 5 + s; var t := o + j * 5 + (s + 1) % 5; idx.append_array([q, t, t + 5, q, t + 5, q + 5])
		_:
			var sph := _sphere(1 if kind != Stone.PEBBLE else 2); var planes: Array[Plane] = []
			if kind == Stone.SHARD: for i in 8: planes.append(Plane(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.42, 0.75)))
			for v: Vector3 in sph[0]:
				var q := v * (Vector3(1.0, 0.62, 0.8) if kind != Stone.NODULE else Vector3(1.0, 0.85, 0.95))
				for pl in planes: var o := pl.distance_to(q); if o > 0.0: q -= pl.normal * o
				p.append(q + v * ns.get_noise_3dv(v * 1.6) * (0.35 if kind != Stone.SHARD else 0.12))
			idx = sph[1]
	return _finish(p, idx, -0.1)
