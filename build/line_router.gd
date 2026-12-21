extends RefCounted
## Finds a tidy way for a pipe or cable: square corners, hugging walls, floors and the seabed, through plates but not through
## windows, doorways or machines. Works on the few planes that matter (17 cm off every plate, plus the two ends) instead of a voxel grid,
## so a run across a whole base takes milliseconds.
const LineArt := preload("res://build/line_art.gd")
const OFF := 0.17
const LOW := 0.12                                 ## above a floor
const TURN := 0.4
const LIMIT := 2600                               ## search steps before settling for a plain L

var s: Structure
var points := PackedVector3Array()
var length := 0.0
var blocked := ""                                 ## why the result is not acceptable, "" if it is
var _ax: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var _ground := false
var _gy := {}
var _boxes: Array = []                            ## machines in the way: [inverse transform, half size, uid]
var _cost := {}
var _ends: Array = []
var _a2 := Vector3.ZERO
var _b2 := Vector3.ZERO
var _from := Vector3i.ZERO
var _goal := Vector3i.ZERO
var _target := Vector3.ZERO
var _open: Array = []
var _best := {}
var _prev := {}
var _steps := 0
var _end: Array = []

## Points from a to b. a_dir / b_dir point out of the port (zero for a free end). r = pipe radius.
func route(structure: Structure, a: Vector3, a_dir: Vector3, b: Vector3, b_dir: Vector3, r: float) -> PackedVector3Array:
	begin(structure, a, a_dir, b, b_dir, r); advance(1 << 60)
	return points

## The same in slices, so that a long run never costs a frame: begin(...), then advance(microseconds) until it returns true.
func begin(structure: Structure, a: Vector3, a_dir: Vector3, b: Vector3, b_dir: Vector3, r: float) -> void:
	s = structure; blocked = ""; _gy.clear(); _cost.clear(); _boxes.clear(); _ground = s.kind == "base"; _ends = [a, a_dir, b, b_dir]
	_a2 = a + a_dir * _stub(a, a_dir, r); _b2 = b + b_dir * _stub(b, b_dir, r)
	_gather(_a2, _b2, r)
	_from = Vector3i(_find(0, _a2.x), _find(1, _a2.y), _find(2, _a2.z)); _goal = Vector3i(_find(0, _b2.x), _find(1, _b2.y), _find(2, _b2.z))
	_open = []; _best = {}; _prev = {}; _target = _at(_goal); _steps = 0; _end = []
	_push(_open, 0.0, [_from, -1, 0.0]); _best[[_from, -1]] = 0.0

func advance(usec: int) -> bool:
	if _from != _goal and not _search(usec): return false
	_finish(_way())
	return true

func _finish(mid: PackedVector3Array) -> void:
	var pts := PackedVector3Array()
	if _ends[1] != Vector3.ZERO: pts.append(_ends[0])
	pts.append_array(mid)
	if _ends[3] != Vector3.ZERO: pts.append(_ends[2])
	pts = _tidy(pts); length = 0.0
	for i in range(1, pts.size()):
		length += pts[i].distance_to(pts[i - 1])
		for e: Array in LineArt.crossings(s, pts[i - 1], pts[i]):
			var p: Panel3 = s.panels[e[1]]
			var f: String = LineArt.Art.form(p.type)
			if (f.begins_with("window") or f == "door" or f == "hatch") and not LineArt.solid_at(e[1], p, e[0]): blocked = "Cannot run through a %s" % ("window" if f.begins_with("window") else f)
	points = pts

## A port needs a straight piece first, shorter when a wall is close behind it.
func _stub(p: Vector3, d: Vector3, r: float) -> float:
	if d == Vector3.ZERO: return 0.0
	var free := 0.13; var c := Structure.cell_of(p)
	for v: Vector3i in Structure.DIRS:
		if d.dot(Vector3(v)) > 0.8 and s.panels.has(Structure.face_key(c, v)):
			free = minf(free, absf(((Vector3(c) + Vector3.ONE * 0.5 + Vector3(v) * 0.5) * Defs.CELL - p).dot(Vector3(v))) - LineArt.H - r - 0.005)
	return maxf(free, 0.02)

func _gather(a: Vector3, b: Vector3, r: float) -> void:
	var m := Vector3.ONE * Defs.CELL * 1.6; var lo := a.min(b) - m; var hi := a.max(b) + m; var sets := [{}, {}, {}]
	for p: Vector3 in [a, b]:
		for i in 3: sets[i][snappedf(p[i], 0.001)] = true
	for k: Vector4i in s.panels:
		var c := Structure.face_center(k)
		if c.x < lo.x or c.y < lo.y or c.z < lo.z or c.x > hi.x or c.y > hi.y or c.z > hi.z: continue
		for o: float in [-OFF, OFF if k.w != 1 else LOW]: sets[k.w][snappedf(c[k.w] + o, 0.001)] = true
	for i in 3:
		var v: Array = sets[i].keys(); v.sort(); _ax[i] = PackedFloat32Array(v)
	for d: Device in s.devices.values():
		var c := d.xform * Vector3(0, 0, 0)
		if c.x < lo.x - 2.0 or c.z < lo.z - 2.0 or c.x > hi.x + 2.0 or c.z > hi.z + 2.0 or c.y < lo.y - 3.0 or c.y > hi.y + 3.0: continue
		if String(d.def.get("script", "")).ends_with("/dock.gd"): continue
		var DN := preload("res://build/device_node.gd")
		_boxes.append([(d.xform * Transform3D(Basis.IDENTITY, DN.centre(d.def))).affine_inverse(), (d.def.get("size", Vector3.ONE) as Vector3) * 0.5 + Vector3.ONE * minf(r, 0.02)])

func _g(x: float, z: float) -> float:              ## height of the seabed in structure space, a little above it
	var k := Vector2(x, z)
	if not _gy.has(k): var w := s.to_world(Vector3(x, 0, z)); _gy[k] = WorldGen.height(w.x, w.z) - w.y + 0.08
	return _gy[k]

# nodes are Vector3i into _ax; y = -1 lies on the seabed
func _at(n: Vector3i) -> Vector3:
	var x := _ax[0][n.x]; var z := _ax[2][n.z]
	return Vector3(x, _g(x, z) if n.y < 0 else _ax[1][n.y], z)
func _valid(n: Vector3i) -> bool: return not _ground or n.y < 0 or _ax[1][n.y] > _g(_ax[0][n.x], _ax[2][n.z]) + 0.02

func _step_to(n: Vector3i, d: int) -> Vector3i:    ## neighbour in direction d, or n itself when there is none
	var a := d / 2; var up := d % 2 == 0; var q := n
	if a != 1:
		q[a] += 1 if up else -1
		if q[a] < 0 or q[a] >= _ax[a].size(): return n
		return q if _valid(q) else n
	if up:
		if n.y < 0:
			for i in _ax[1].size():
				q.y = i
				if _valid(q): return q
			return n
		q.y += 1
		return q if q.y < _ax[1].size() else n
	if n.y < 0: return n
	q.y -= 1
	if q.y >= 0 and _valid(q): return q
	if not _ground: return n
	q.y = -1
	return q

func _edge(n: Vector3i, m: Vector3i, d: int) -> float:
	var key := [n, d] if d % 2 == 0 else [m, d - 1]
	if _cost.has(key): return _cost[key]
	var p := _at(n); var q := _at(m); var len := p.distance_to(q); var c := len; var mid := (p + q) * 0.5; var u := (q - p) / maxf(len, 1e-5)
	if not (n.y < 0 and m.y < 0):
		var steps := maxi(1, int(len / 1.2)); var free := 0.0
		for i in steps:
			var t := p.lerp(q, (i + 0.5) / steps); var w := _hold(t, u)
			if w == 0: free += len / steps
			elif w == 2: free += len / steps * 0.6
			elif w < 0: c += 30.0
		c += free * 1.3
		for e: Array in LineArt.crossings(s, p, q):
			var pan: Panel3 = s.panels[e[1]]
			c += 1.4 if LineArt.solid_at(e[1], pan, e[0]) else (0.6 if pan.def.get("always_open", false) or not pan.seals() else 60.0)
	for b: Array in _boxes:
		var h: Vector3 = b[1]
		if (b[0] as Transform3D * mid).length() > h.length() + len * 0.5: continue
		if AABB(-h, h * 2.0).intersects_segment(b[0] * p, b[0] * q): c += 25.0
	_cost[key] = c
	return c

## 1 something to fix it to, 2 only the floor (people walk there), 0 hanging free, -1 across a doorway, a hatch or a pane.
func _hold(p: Vector3, u: Vector3) -> int:
	var c := Structure.cell_of(p); var ok := 0
	for d: Vector3i in Structure.DIRS:
		if absf(u.dot(Vector3(d))) > 0.5: continue
		var k := Structure.face_key(c, d); var pan: Panel3 = s.panels.get(k)
		if pan == null: continue
		if absf((Structure.face_center(k) - p)[k.w]) > 0.32: continue
		if LineArt.solid_at(k, pan, p): ok = 1 if d.y != -1 or ok == 1 else 2
		elif not pan.type == "frame": return -1
	if ok == 0 and _ground and p.y - _g(p.x, p.z) < 0.3: ok = 1
	return ok

func _find(ax: int, v: float) -> int: return maxi(0, _ax[ax].bsearch(snappedf(v, 0.001) - 0.0004))

func _search(usec: int) -> bool:                    ## true when it is over, found or not
	var until := Time.get_ticks_usec() + usec
	while not _open.is_empty() and _steps < LIMIT:
		_steps += 1
		if _steps % 16 == 0 and Time.get_ticks_usec() > until: return false
		var cur: Array = _pop(_open); var n: Vector3i = cur[0]; var dir: int = cur[1]; var g: float = cur[2]
		if g > float(_best[[n, dir]]) + 1e-4: continue
		if n == _goal: _end = [n, dir]; return true
		for d in 6:
			if dir >= 0 and d == (dir ^ 1): continue
			var m := _step_to(n, d)
			if m == n: continue
			var ng := g + _edge(n, m, d) + (TURN if dir >= 0 and d != dir else 0.0); var st := [m, d]
			if ng < float(_best.get(st, INF)) - 1e-4:
				_best[st] = ng; _prev[st] = [n, dir]
				var p := _at(m); _push(_open, ng + (absf(p.x - _target.x) + absf(p.y - _target.y) + absf(p.z - _target.z)) * 1.15, [m, d, ng])
	return true

func _way() -> PackedVector3Array:
	var a := _a2; var b := _b2
	if _from == _goal: return PackedVector3Array([a, b])
	if _end.is_empty(): return PackedVector3Array([a, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), b])
	var chain: Array[Vector3i] = []; var st: Array = _end
	while true:
		chain.append(st[0])
		if not _prev.has(st): break
		st = _prev[st]
	chain.reverse()
	var out := PackedVector3Array([a])
	for i in range(1, chain.size()):
		var p := _at(chain[i - 1]); var q := _at(chain[i])
		if chain[i].y < 0 and chain[i - 1].y < 0:                # follow the seabed
			var n := maxi(1, roundi(p.distance_to(q) / 0.8))
			for j in range(1, n): var t := p.lerp(q, float(j) / n); out.append(Vector3(t.x, _g(t.x, t.z), t.z))
		out.append(q)
	out[out.size() - 1] = b
	return out

static func _tidy(p: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in p.size():
		if out.size() > 0 and out[out.size() - 1].distance_to(p[i]) < 0.012 and i < p.size() - 1: continue
		if out.size() > 1:
			var u := (out[out.size() - 1] - out[out.size() - 2]).normalized(); var w := (p[i] - out[out.size() - 1]).normalized()
			if u.dot(w) > 0.9995: out[out.size() - 1] = p[i]; continue
		out.append(p[i])
	return out

# ---- binary heap of [priority, payload]
static func _push(h: Array, k: float, v: Array) -> void:
	h.append([k, v]); var i := h.size() - 1
	while i > 0:
		var j := (i - 1) >> 1
		if h[j][0] <= h[i][0]: break
		var t: Array = h[i]; h[i] = h[j]; h[j] = t; i = j
static func _pop(h: Array) -> Array:
	var top: Array = h[0][1]; var last: Array = h.pop_back()
	if h.is_empty(): return top
	h[0] = last; var i := 0; var n := h.size()
	while true:
		var l := i * 2 + 1
		if l >= n: break
		if l + 1 < n and h[l + 1][0] < h[l][0]: l += 1
		if h[i][0] <= h[l][0]: break
		var t: Array = h[i]; h[i] = h[l]; h[l] = t; i = l
	return top
