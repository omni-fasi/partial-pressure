extends RefCounted
## The seabed under Haldane with what the current laid on it since: drifts banked against every wall on its lee side, scoured thin
## where the water comes in, heaped over the loose modules. Everything that stands outside asks here how high the ground is, so
## nothing floats and nothing is swallowed, whatever seabed the world gives the town.
const Kit := preload("res://world/sites/city/kit.gd")
const STEP := 1.25                                 ## half a cell: the grid's lines run along the walls
const X0 := -20.0
const Z0 := -20.0
const NX := 98
const NZ := 72

var plan: RefCounted
var raw: Callable                                  ## (x, z) -> ground height in the town's frame, no silt
var piles: Array = []                              ## [Rect2, height of the drift, floor above it (INF for things on the ground)]
var clear: Array = []                              ## [x, z, radius, highest silt there]
var _h := PackedFloat32Array()
var _d := PackedFloat32Array()
var _n := FastNoiseLite.new()

func _init(plan_: RefCounted, raw_: Callable) -> void:
	plan = plan_; raw = raw_; _n.seed = plan.seed_; _n.frequency = 0.11
	var r: RandomNumberGenerator = plan.rng("drifts")
	var order: Array = plan.ORDER.duplicate()
	var deep := [r.randi_range(0, 7), r.randi_range(0, 7), r.randi_range(0, 7)]          # these are buried to the windows
	for i in order.size():
		var id: String = order[i]; piles.append([plan.rect(id), r.randf_range(1.9, 2.9) if deep.has(i) else r.randf_range(0.6, 1.5), plan.origin(id).y])
	piles.append([plan.tube_rect(), r.randf_range(0.7, 1.5), 0.0])
	for u: Dictionary in plan.hulks: piles.append([Rect2(u.at - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), r.randf_range(0.8, 1.5), INF])
	for id: String in order:                                     # doors, breakers and torn walls stay open
		var o: Vector3 = plan.origin(id); var dr: Array = plan.door(id); var p: Vector3 = dr[0]; var out: Vector3 = dr[1]
		for reach: float in [0.6, 2.4]: clear.append([p.x + out.x * reach, p.z + out.z * reach, 1.9, o.y - 0.25])
		var br: Array = plan.b[id].breaker; clear.append([(br[0].x + 0.5) * 2.5 + br[2] * (1.0 if br[1].z > 0 else -1.0), (br[0].z + (1.0 if br[1].z > 0 else 0.0)) * 2.5 + br[1].z, 1.8, o.y + 0.1])
	for w: Array in plan.torn: if (w[1] as Vector3i).y == 0: clear.append([(w[0].x + 0.5 + w[1].x) * 2.5, (w[0].z + 0.5 + w[1].z) * 2.5, 2.2, w[0].y * 2.5])
	for c: Vector3i in plan.pools: clear.append([(c.x + 0.5) * 2.5, (c.z + 0.5) * 2.5, 3.0, -INF])
	var wk: Vector3i = plan.b.workshop.lo; clear.append([(wk.x + 2.5) * 2.5, (wk.z + 4) * 2.5 + 1.5, 2.4, wk.y * 2.5 - 0.25])
	clear.append([(plan.gap.x + 1.0) * 2.5, 1.25, 3.2, 0.1]); clear.append([77.5, 6.5, 3.0, -INF])
	var bank: Rect2 = plan.bank_rect(); clear.append([bank.get_center().x, bank.get_center().y, 3.4, -INF])
	clear.append([plan.cut * 2.5, plan.CABLE_Z, 4.5, -INF])        # the burnt cable can always be reached
	_h.resize((NX + 1) * (NZ + 1)); _d.resize(_h.size())
	for j in NZ + 1: for i in NX + 1:
		var x := X0 + i * STEP; var z := Z0 + j * STEP; var y: float = raw.call(x, z); var k := j * (NX + 1) + i
		_h[k] = y; _d[k] = _pile(x, z, y, false)

## Silt at a point: the highest of the drifts that reach it. under: looked at from below a raised floor.
func _pile(x: float, z: float, y: float, under: bool) -> float:
	var top := -0.12; var p := Vector2(x, z); var flow: Vector2 = plan.flow; var nz := _n.get_noise_2d(x, z)
	for e: Array in piles:
		var r: Rect2 = e[0]
		if x < r.position.x - 9.0 or z < r.position.y - 9.0 or x > r.end.x + 9.0 or z > r.end.y + 9.0: continue
		var q := Vector2(clampf(x, r.position.x, r.end.x), clampf(z, r.position.y, r.end.y)); var d := q.distance_to(p); var n := (p - q) / d if d > 0.01 else (p - r.get_center()).normalized()
		var lee := clampf(0.5 + 0.5 * n.dot(flow), 0.0, 1.0); var tall: float = float(e[1]) * (0.12 + 0.88 * lee * lee)
		var run := 1.6 + 3.2 * lee
		top = maxf(top, tall * exp(-pow(d / run, 1.6)) * (0.78 + 0.55 * nz) - 0.10)
	for c: Array in clear:
		var d := Vector2(x - c[0], z - c[1]).length()
		if d < c[2] * 2.2: top = lerpf(minf(top, maxf(float(c[3]) - y, -0.12)), top, smoothstep(float(c[2]), float(c[2]) * 2.2, d))
	return top

func _grid(a: PackedFloat32Array, x: float, z: float) -> float:
	var u := clampf((x - X0) / STEP, 0.0, NX - 0.001); var v := clampf((z - Z0) / STEP, 0.0, NZ - 0.001); var i := int(u); var j := int(v); u -= i; v -= j
	var k := j * (NX + 1) + i; var w := NX + 1
	return lerpf(lerpf(a[k], a[k + 1], u), lerpf(a[k + w], a[k + w + 1], u), v)
## Top of the ground at a point outside: seabed or the silt on it.
func at(x: float, z: float) -> float: return float(raw.call(x, z)) + maxf(0.0, _grid(_d, x, z))
func on(x: float, z: float, up := 0.0) -> Vector3: return Vector3(x, at(x, z) + up, z)
func silt(x: float, z: float) -> float: return maxf(0.0, _grid(_d, x, z))
func normal(x: float, z: float) -> Vector3: return Vector3(at(x - 0.6, z) - at(x + 0.6, z), 1.2, at(x, z - 0.6) - at(x, z + 0.6)).normalized()
## A frame standing on the ground at (x, z), turned by `yaw` and leaning with the slope by `lean` (0 upright, 1 square to it).
func stand(x: float, z: float, yaw := 0.0, lean := 1.0, up := 0.0) -> Transform3D:
	var n := Vector3.UP.slerp(normal(x, z), lean).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, yaw), on(x, z, up))

## The drifts as one mesh in the seabed's own skin. Under raised floors the silt stops short of the plates.
func mesh() -> ArrayMesh:
	var rooms: Array = []
	for id: String in plan.ORDER: rooms.append([plan.rect(id), plan.origin(id).y - 0.18])
	rooms.append([plan.tube_rect(), -0.18])
	var at_ := {}; var v := PackedVector3Array(); var idx := PackedInt32Array(); var w := NX + 1
	for j in NZ: for i in NX:
		var k := j * w + i
		if _d[k] <= 0.0 and _d[k + 1] <= 0.0 and _d[k + w] <= 0.0 and _d[k + w + 1] <= 0.0: continue
		var c := Vector2(X0 + (i + 0.5) * STEP, Z0 + (j + 0.5) * STEP); var lid := INF; var who := -1
		for q in rooms.size(): if (rooms[q][0] as Rect2).has_point(c): lid = rooms[q][1]; who = q; break
		var id := PackedInt32Array()
		for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var n := (j + o.y) * w + i + o.x; var key := n * 16 + who + 1
			if not at_.has(key): at_[key] = v.size(); v.append(Vector3(X0 + (i + o.x) * STEP, minf(_h[n] + _d[n], lid), Z0 + (j + o.y) * STEP))
			id.append(at_[key])
		idx.append_array([id[0], id[1], id[2], id[0], id[2], id[3]])
	if v.is_empty(): return ArrayMesh.new()
	var nr := PackedVector3Array(); nr.resize(v.size())
	for q in v.size(): nr[q] = _soft(v[q].x, v[q].z)
	var col := PackedColorArray(); col.resize(v.size()); col.fill(Color(0, 0, 0, 1))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nr; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, Kit.mud())
	return m
func _soft(x: float, z: float) -> Vector3:
	var f := func(px: float, pz: float) -> float: return _grid(_h, px, pz) + _grid(_d, px, pz)
	return Vector3(f.call(x - STEP, z) - f.call(x + STEP, z), 2.0 * STEP, f.call(x, z - STEP) - f.call(x, z + STEP)).normalized()
