class_name GuideLine
extends Node3D
## A cave diver's guide line. points[0] is the first tie-off (home); the line runs on through the other anchors to `end`, which is
## the reel while someone lays it and the clip-off point once they let go. An anchor is a tie-off made by hand (ties[i] == 1, stays)
## or a bend where the line wraps round rock (0, comes free again when the diver swims back round it, or the rock is gone). A bend
## keeps the rock it rests on (rests) and the way the line turned there (turns). Drawn as one thin tube with an
## orange line arrow at every anchor pointing home. Lives under GearWorld, which saves it.

const MAX_LEN := 150.0
const R := 0.0065
const MAX_POINTS := 240
const WRAP_MASK := Defs.L_TERRAIN | Defs.L_STRUCTURE
const SHADER := preload("res://world/finds/guide_line.gdshader")
static var _mat: ShaderMaterial
static var _arrow_mesh: ArrayMesh

var uid := 0
var points := PackedVector3Array()
var ties := PackedByteArray()
var rests := PackedVector3Array()            ## per anchor: the rock a bend rests on (the anchor itself for a tie-off)
var turns := PackedVector3Array()            ## per anchor: (in x out) when the bend was made; ZERO for a tie-off
var end := Vector3.ZERO
var laying := false
var holder: Node                              ## who is laying it, while laying
var _seen := Vector3.INF                    ## the last free end the last anchor could see, for finding corners
var _fixed_len := 0.0
var _tube: MeshInstance3D
var _arrows: MultiMeshInstance3D
var _live: MeshInstance3D
var _knot: MeshInstance3D
var _tag: MeshInstance3D

static func line_material() -> ShaderMaterial:
	if _mat == null: _mat = ShaderMaterial.new(); _mat.shader = SHADER; _mat.resource_name = "guide_line"
	return _mat

## A new line tied off at `at`.
static func make(id: int, at: Vector3) -> GuideLine:
	var l := GuideLine.new(); l.uid = id; l.points.append(at); l.ties.append(1); l.rests.append(at); l.turns.append(Vector3.ZERO); l.end = at
	return l

func _ready() -> void:
	name = "GuideLine%d" % uid; top_level = true; global_transform = Transform3D.IDENTITY
	_tube = MeshInstance3D.new(); _tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _tube.extra_cull_margin = 4.0; add_child(_tube)
	_arrows = MultiMeshInstance3D.new(); _arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_arrows)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = arrow_mesh(); _arrows.multimesh = mm
	var c := CylinderMesh.new(); c.top_radius = R; c.bottom_radius = R; c.height = 1.0; c.radial_segments = 6; c.rings = 1; c.cap_top = false; c.cap_bottom = false; c.material = line_material()
	_live = MeshInstance3D.new(); _live.mesh = c; _live.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _live.extra_cull_margin = 4.0; add_child(_live)
	var k := MeshKit.new(); k.cyl(0.010, 0.05, Vector3.ZERO, "brass", Vector3(90, 0, 0), 10, 0.003); k.ring(0.040, 0.007, Vector3.ZERO, line_material(), Vector3(80, 0, 10), 14, 5).ring(0.034, 0.007, Vector3(0, 0, 0.012), line_material(), Vector3(100, 20, 0), 14, 5)
	k.box(Vector3(0.05, 0.004, 0.08), Vector3(0, -0.05, 0.0), "paint_orange", 0.001, Vector3(0, 0, 90))
	_knot = k.node(false); add_child(_knot)
	var t := MeshKit.new(); t.box(Vector3(0.018, 0.06, 0.018), Vector3.ZERO, "brass", 0.004).box(Vector3(0.004, 0.05, 0.07), Vector3(0, -0.05, 0.04), "paint_orange", 0.001)
	_tag = t.node(false); add_child(_tag)
	rebuild()

## Shared arrow: a flat triangle pointing along +X with the line through its middle.
static func arrow_mesh() -> ArrayMesh:
	if _arrow_mesh == null:
		var k := MeshKit.new(); k.cyl(0.036, 0.006, Vector3.ZERO, "paint_orange", Vector3.ZERO, 3, 0.0); k.cyl(0.010, 0.0065, Vector3(-0.004, 0, 0), "black", Vector3.ZERO, 8, 0.0)
		_arrow_mesh = k.mesh()
	return _arrow_mesh

# ---- geometry --------------------------------------------------------------------------------------------------------
func last() -> Vector3: return points[points.size() - 1]
## Metres of line out of the reel: every anchored stretch plus the one to the free end.
func length() -> float: return _fixed_len + last().distance_to(end)
func fixed_length() -> float: return _fixed_len

func add_point(p: Vector3, tie: bool, rest := Vector3.INF, turn := Vector3.ZERO) -> bool:
	if points.size() >= MAX_POINTS: return false
	_fixed_len += last().distance_to(p); points.append(p); ties.append(1 if tie else 0); rests.append(p if rest == Vector3.INF else rest); turns.append(turn)
	_seen = Vector3.INF; rebuild()
	return true
func pop_point() -> void:
	if points.size() <= 1: return
	var n := points.size(); _fixed_len -= points[n - 1].distance_to(points[n - 2])
	points.resize(n - 1); ties.resize(n - 1); rests.resize(n - 1); turns.resize(n - 1)
	_fixed_len = maxf(_fixed_len, 0.0); _seen = Vector3.INF; rebuild()

## Moves the free end. Cheap: only the last stretch follows it.
func set_end(p: Vector3) -> void:
	end = p
	if _live: _stretch(_live, last(), end)
	if _tag: _tag.visible = not laying and points.size() > 0 and end.distance_to(last()) > 0.05; _tag.position = end

## Keeps the line lying round rock. Called a few times a second while laying: a bend appears where the stretch from the last anchor
## to the reel would pass through rock. The bend goes on the corner the line swung onto, found by halving between the last end the
## anchor could see and the end it cannot. It comes free again when the diver swims back round it (the turn there reverses) or the
## rock it rested on is gone, and only if the anchor before it can see the reel.
func wrap(space: PhysicsDirectSpaceState3D, exclude: Array[RID]) -> bool:
	var a := last()
	if a.distance_to(end) > 0.4:
		var h := _ray(space, a, end, exclude)
		if h.is_empty(): _seen = end
		else:
			var c := _corner(space, a, h, exclude); _seen = Vector3.INF; var p: Vector3 = c.at
			if p.distance_to(a) > 0.25: return add_point(p, false, c.rest, (p - a).cross(end - p))
	var n := points.size()
	if n >= 2 and ties[n - 1] == 0:
		var b := points[n - 1]; var before := points[n - 2]; var t := turns[n - 1]
		var turned := t == Vector3.ZERO or (b - before).cross(end - b).dot(t) < 0.0
		var rest := rests[n - 1]; var gone := rest.distance_to(b) < 0.01 or _ray(space, b, rest + (rest - b) * 0.6, exclude).is_empty()
		if (turned or gone) and _ray(space, before, end, exclude).is_empty(): pop_point(); _seen = end; return true
	return false

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID]) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, WRAP_MASK, exclude))
## {at: where the bend goes, rest: the rock it rests on}.
func _corner(space: PhysicsDirectSpaceState3D, a: Vector3, h: Dictionary, exclude: Array[RID]) -> Dictionary:
	var hit_p: Vector3 = h.position; var hit_n: Vector3 = h.normal
	if _seen == Vector3.INF or _seen.distance_to(end) < 0.01: return {"at": hit_p + hit_n * 0.07, "rest": hit_p}
	var clear := _seen; var blocked := end
	for i in 10:
		var mid := clear.lerp(blocked, 0.5); var m := _ray(space, a, mid, exclude)
		if m.is_empty(): clear = mid
		else: blocked = mid; hit_p = m.position; hit_n = m.normal
	var dir := (blocked - a).normalized(); var out := clear - blocked; out -= dir * out.dot(dir)
	var side := out.normalized() if out.length_squared() > 1e-10 else hit_n
	return {"at": hit_p + side * 0.08 + hit_n * 0.03, "rest": hit_p}

## Nearest point of the line to `pos`: {dist, seg, point, t}. Stretch `seg` runs from points[seg] to points[seg + 1] (or the end).
func nearest(pos: Vector3) -> Dictionary:
	var best := INF; var seg := 0; var pt := points[0]; var t := 0.0; var n := points.size()
	for i in n:
		var a := points[i]; var b := points[i + 1] if i + 1 < n else end
		var ab := b - a; var l2 := ab.length_squared()
		var u := clampf((pos - a).dot(ab) / l2, 0.0, 1.0) if l2 > 1e-6 else 0.0
		var c := a + ab * u; var d := c.distance_squared_to(pos)
		if d < best: best = d; seg = i; pt = c; t = u
	return {"dist": sqrt(best), "seg": seg, "point": pt, "t": t}
## Unit direction along stretch `seg`: towards the tie-off (way < 0) or the free end (way > 0).
func along(seg: int, way: int) -> Vector3:
	var a := points[seg]; var b := points[seg + 1] if seg + 1 < points.size() else end
	var d := (b - a) if way > 0 else (a - b)
	return d.normalized() if d.length_squared() > 1e-6 else Vector3.ZERO
## True at the end of the line in that direction (the tie-off, or the free end).
func at_end(r: Dictionary, way: int) -> bool:
	if way < 0: return int(r.seg) == 0 and float(r.t) < 0.02
	return int(r.seg) == points.size() - 1 and float(r.t) > 0.98

# ---- drawing ---------------------------------------------------------------------------------------------------------
func rebuild() -> void:
	if _tube == null: return
	_tube.mesh = _tube_mesh()
	var mm := _arrows.multimesh; var n := maxi(points.size() - 1, 0); mm.instance_count = n
	for i in n:
		var p := points[i + 1]; var home := (points[i] - p)
		mm.set_instance_transform(i, _arrow_xf(p, home))
	_knot.position = points[0]; _knot.visible = true
	set_end(end)

static func _arrow_xf(p: Vector3, home: Vector3) -> Transform3D:
	var x := home.normalized() if home.length_squared() > 1e-6 else Vector3.RIGHT
	var side := x.cross(Vector3.UP) if absf(x.y) < 0.95 else x.cross(Vector3.RIGHT)
	side = side.normalized(); var z := x.cross(side).normalized()
	return Transform3D(Basis(x, side, z), p + x * 0.07)

## One six-sided prism per anchored stretch, all in one surface. No caps: the arrows hide the joints.
func _tube_mesh() -> ArrayMesh:
	var n := points.size()
	if n < 2: return null
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var idx := PackedInt32Array()
	var segs := n - 1; v.resize(segs * 12); nr.resize(segs * 12); idx.resize(segs * 36)
	for i in segs:
		var a := points[i]; var b := points[i + 1]; var d := (b - a).normalized()
		var u := d.cross(Vector3.UP) if absf(d.y) < 0.95 else d.cross(Vector3.RIGHT); u = u.normalized(); var w := d.cross(u)
		for k in 6:
			var ang := TAU * k / 6.0; var o := u * cos(ang) + w * sin(ang)
			v[i * 12 + k] = a + o * R; nr[i * 12 + k] = o; v[i * 12 + 6 + k] = b + o * R; nr[i * 12 + 6 + k] = o
		for k in 6:
			var k2 := (k + 1) % 6; var a0 := i * 12 + k; var a1 := i * 12 + k2; var b0 := a0 + 6; var b1 := a1 + 6; var j := i * 36 + k * 6
			idx[j] = a0; idx[j + 1] = b1; idx[j + 2] = b0; idx[j + 3] = a0; idx[j + 4] = a1; idx[j + 5] = b1
	_wind(v, nr, idx)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); m.surface_set_material(0, line_material())
	return m

## Godot draws clockwise faces (see MeshKit._tri). Every quad above is wound the same way, so one test decides for all of them.
static func _wind(v: PackedVector3Array, nr: PackedVector3Array, idx: PackedInt32Array) -> void:
	if idx.size() < 3: return
	var a := v[idx[0]]; var b := v[idx[1]]; var c := v[idx[2]]
	if (b - a).cross(c - a).dot(nr[idx[0]] + nr[idx[1]] + nr[idx[2]]) > 0.0:
		for j in range(0, idx.size(), 3): var t := idx[j + 1]; idx[j + 1] = idx[j + 2]; idx[j + 2] = t

static func _stretch(n: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a; var l := d.length()
	if l < 0.01: n.visible = false; return
	var dir := d / l; var q := Quaternion(Vector3.UP, dir) if dir.y > -0.9999 else Quaternion(Vector3.RIGHT, PI)
	n.visible = true; n.global_transform = Transform3D(Basis(q).scaled_local(Vector3(1.0, l, 1.0)), (a + b) * 0.5)

# ---- saving ----------------------------------------------------------------------------------------------------------
func to_data() -> Dictionary: return {"uid": uid, "pts": points.duplicate(), "ties": ties.duplicate(), "rests": rests.duplicate(), "turns": turns.duplicate(), "end": end}
static func from_data(d: Dictionary) -> GuideLine:
	var l := GuideLine.new(); l.uid = int(d.get("uid", 0)); l.points = PackedVector3Array(d.get("pts", [])); l.ties = PackedByteArray(d.get("ties", [])); l.end = d.get("end", Vector3.ZERO)
	if l.points.is_empty(): l.points.append(l.end); l.ties = PackedByteArray([1])
	while l.ties.size() < l.points.size(): l.ties.append(0)
	l.rests = PackedVector3Array(d.get("rests", [])); l.turns = PackedVector3Array(d.get("turns", []))
	while l.rests.size() < l.points.size(): l.rests.append(l.points[l.rests.size()])
	while l.turns.size() < l.points.size(): l.turns.append(Vector3.ZERO)
	l.ties.resize(l.points.size()); l.rests.resize(l.points.size()); l.turns.resize(l.points.size())
	for i in range(1, l.points.size()): l._fixed_len += l.points[i].distance_to(l.points[i - 1])
	return l
