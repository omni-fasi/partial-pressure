extends Node3D
## Life in the caves, kept by world/fauna.gd. A chamber near the diver is grown once: a worker thread walks its rock with the cave
## field (WorldGen.cave_void) and lays out glow-worm curtains on the roof, bacteria mats and tube worms where the rock is warm;
## the main thread puts them on the real rock and moves in the residents: blind shrimp, ghostfish, a crevice eel in a crack,
## vent crabs in the warm tubes. Karst: worms on the roof, shrimp, ghostfish, often an eel. Fissure: the same, narrower, more eels.
## Lava tubes: mats and worms round the heat, crabs, shrimp. A resident killed stays gone for a long while.
##   source: anything with chambers_near(pos, radius) and inside(pos) (tests); else Game.sys("caves"), else WorldGen's own plan.
##   chambers_near(pos, r) -> Array   inside(pos) -> bool   growth_count(id) -> int   rooms -> {key: Room}   cost_usec
const Plants := preload("res://world/creatures/plant_models.gd")
const REACH := 85.0                            ## chambers whose middle is this close are grown
const DROP := 125.0                            ## and dropped beyond this
const RAYS := {"karst": 260, "fissure": 190, "lava": 210}
const CAP := {"glow_worms": 150, "bacteria": 70, "worms": 46}
const FLOATS := 16
const SNAP_PER_FRAME := 24
const SPOTS := 6                               ## scanner targets lent to the growth nearest the diver
const BACK_AFTER := 900.0                      ## s before a killed resident is replaced
const GROWN := ["glow_worms", "bacteria", "worms"]

class Room:
	var key := ""
	var c := {}                                ## the chamber: pos, radius, kind, floor_y, roof_y
	var job := -1
	var node: Node3D
	var kinds := {}                            ## plant id -> {n, buf, pos, nrm, h, mmi}
	var dens: Array = []                       ## [mouth, out of the rock]
	var open := PackedVector3Array()           ## open water for swarms
	var warm := PackedVector3Array()           ## warm floor for crabs
	var slots: Array = []                      ## residents: {id, at, out, node, back}
	var snap := -1                             ## next instance to settle on the rock; -1 not begun, -2 done
	var real := false

class ScanSpot extends StaticBody3D:
	const P := preload("res://world/creatures/plant_models.gd")
	var id := ""
	var _shape := CollisionShape3D.new()
	func _init() -> void:
		collision_layer = 0; collision_mask = 0; var s := SphereShape3D.new(); s.radius = 0.4; _shape.shape = s; _shape.disabled = true; add_child(_shape)
	func put(id_: String, at: Vector3, r: float) -> void:
		id = id_; global_position = at; (_shape.shape as SphereShape3D).radius = r; _shape.disabled = false; collision_layer = Defs.L_CREATURE
	func clear() -> void:
		if id != "": id = ""; collision_layer = 0; _shape.set_deferred("disabled", true)
	func scan_info() -> Dictionary:
		if id == "": return {}
		var d: Dictionary = P.INFO[id]; var lines: Array[String] = [d.note]
		return {"id": id, "kind": "plant", "title": d.name, "name": d.name, "desc": d.note, "text": d.note, "lines": lines}

var fauna: Node
var source: Object                             ## tests put a stand-in caves system here
var rooms := {}                                ## key -> Room
var cost_usec := 0.0
var dim := 1.0                                 ## glow-worm brightness: a lamp kept on them dims them
var _t := 0.0
var _spot_t := 0.0
var _done: Array = []
var _mx := Mutex.new()
var _heights := {}
var _spots: Array[ScanSpot] = []
var _worm_mat: ShaderMaterial
var _sent_dim := -1.0

func _ready() -> void:
	for id: String in GROWN: _heights[id] = float(Plants.get_plant(id).height)
	_worm_mat = Plants.get_plant("glow_worms").mat
	for i in SPOTS: var s := ScanSpot.new(); add_child(s); _spots.append(s)

func _exit_tree() -> void:
	for r: Room in rooms.values():
		if r.job >= 0: WorkerThreadPool.wait_for_task_completion(r.job); r.job = -1

func _source() -> Object: return source if source else Game.sys("caves")

## Chambers near a point: from the caves system if there is one that answers, else straight from WorldGen's cave plan.
func chambers_near(pos: Vector3, r: float) -> Array:
	var s := _source()
	if s and s.has_method("chambers_near"): return s.chambers_near(pos, r)
	var out := []
	for sy: Dictionary in WorldGen.caves():
		for c: Dictionary in sy.chambers:
			if (c.pos as Vector3).distance_to(pos) < r + float(c.radius): out.append(c)
	return out

## Inside a cave (under the seabed, in a void)?
func inside(p: Vector3) -> bool:
	var s := _source()
	if s and s.has_method("inside"): return s.inside(p)
	return WorldGen.cave_void(p) < 0.0 and p.y < WorldGen.height(p.x, p.z) - 0.5

func growth_count(id: String) -> int:
	var n := 0
	for r: Room in rooms.values(): if r.kinds.has(id): n += int(r.kinds[id].n)
	return n

# ------------------------------------------------------------------------------------------------- every frame
func _physics_process(dt: float) -> void:
	if Game.state == Game.State.PAUSED or fauna == null: return
	var t0 := Time.get_ticks_usec()
	_t -= dt
	if _t <= 0.0: _t = 1.0; look_round()
	_commit(); _settle()
	_spot_t -= dt
	if _spot_t <= 0.0: _spot_t = 0.4; _place_spots()
	_dim(dt)
	cost_usec = lerpf(cost_usec, Time.get_ticks_usec() - t0, 0.03)

## Grows the chambers that came near, drops the far ones, and keeps their residents.
func look_round() -> void:
	var eye: Vector3 = fauna.eye
	for c: Dictionary in chambers_near(eye, REACH):
		var key := _key(c)
		if not rooms.has(key): _grow(c, key)
	for key: String in rooms.keys():
		var r: Room = rooms[key]
		if eye.distance_to(r.c.pos) > DROP + float(r.c.radius): _drop(r)
	for r: Room in rooms.values(): _keep(r, eye)

func _key(c: Dictionary) -> String: var p: Vector3 = c.pos; return "%d:%d:%d" % [roundi(p.x), roundi(p.y), roundi(p.z)]

func _grow(c: Dictionary, key: String) -> void:
	var r := Room.new(); r.key = key; r.c = c.duplicate(); rooms[key] = r
	var pockets := []
	for sy: Dictionary in WorldGen.caves():
		for q: Dictionary in sy.get("pockets", []):
			if (q.centre as Vector3).distance_to(c.pos) < float(c.radius) + float(q.radius) + 6.0: pockets.append([q.centre, float(q.radius), float(q.roof_y) - float(q.lip)])
	r.job = WorkerThreadPool.add_task(_work.bind(key, r.c.duplicate(), Game.seed_, _heights.duplicate(), pockets), false, "cave life")
func _work(key: String, c: Dictionary, world_seed: int, heights: Dictionary, pockets: Array) -> void:
	var out := lay_out(c, world_seed, heights, pockets)
	_mx.lock(); _done.append([key, out]); _mx.unlock()

func _drop(r: Room) -> void:
	if r.job >= 0: WorkerThreadPool.wait_for_task_completion(r.job); r.job = -1
	if r.node: r.node.queue_free()
	for s: Dictionary in r.slots:
		if is_instance_valid(s.node): (s.node as Node).set("leaving", true)
	rooms.erase(r.key)

func _commit() -> void:
	if _done.is_empty(): return
	_mx.lock(); var list := _done.duplicate(); _done.clear(); _mx.unlock()
	for e: Array in list:
		var r: Room = rooms.get(e[0])
		if r == null or r.node != null: continue                                     # dropped, or a stale copy of one raised already
		if r.job >= 0: WorkerThreadPool.wait_for_task_completion(r.job); r.job = -1
		raise(r, e[1])

## Waits for every chamber still being laid out and raises it (tests, and a load that should not show bare rock).
func finish() -> void:
	for r: Room in rooms.values():
		if r.job >= 0: WorkerThreadPool.wait_for_task_completion(r.job); r.job = -1
	_commit()

## Turns a laid out chamber into nodes and plans its residents (main thread).
func raise(r: Room, data: Dictionary) -> void:
	r.node = Node3D.new(); r.node.name = "cave_" + r.key.replace(":", "_"); add_child(r.node); r.kinds = data.kinds; r.dens = data.dens; r.open = data.open; r.warm = data.warm; r.real = data.real
	for id: String in r.kinds:
		var e: Dictionary = r.kinds[id]; var d := Plants.get_plant(id)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = d.mesh; mm.instance_count = e.n; mm.buffer = e.buf
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = d.mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = Defs.R_LIFE
		var box := AABB(e.pos[0], Vector3.ZERO)
		for i: int in e.n: box = box.expand(e.pos[i])
		mi.custom_aabb = box.grow(2.2); mi.visibility_range_end = float(d.mat.get_shader_parameter("fade_to")) + float(r.c.radius); r.node.add_child(mi); e.mmi = mi
	r.snap = -1; _plan(r)

## Who lives here, decided once from the chamber's own seed so it is the same every visit.
func _plan(r: Room) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = hash(r.key + str(Game.seed_)); var kind: String = r.c.get("kind", "karst"); var big := float(r.c.radius) > 7.0
	var spot := func(i: int) -> Vector3: return r.open[i % r.open.size()] if not r.open.is_empty() else (r.c.pos as Vector3)
	match kind:
		"lava":
			r.slots.append({"id": "cave_shrimp", "at": spot.call(0)})
			for i in mini(r.warm.size(), 2 + rng.randi() % 3): r.slots.append({"id": "vent_crab", "at": r.warm[(i * 7 + rng.randi()) % r.warm.size()]})
		_:
			r.slots.append({"id": "cave_shrimp", "at": spot.call(0)})
			if big: r.slots.append({"id": "cave_shrimp", "at": spot.call(2)})
			if float(r.c.radius) > 3.0 and rng.randf() < (0.85 if kind == "karst" else 0.5): r.slots.append({"id": "cave_fish", "at": spot.call(1)})
			if not r.dens.is_empty() and rng.randf() < (0.45 if kind == "karst" else 0.75):
				var d: Array = r.dens[rng.randi() % r.dens.size()]; r.slots.append({"id": "cave_eel", "at": d[0], "out": d[1]})
	for s: Dictionary in r.slots: s.node = null; s.back = 0.0

## Residents come back when the diver does; the dead stay dead for a while.
func _keep(r: Room, eye: Vector3) -> void:
	var near := eye.distance_to(r.c.pos) < minf(float(fauna.sight) * 1.2 + 10.0, REACH)
	for s: Dictionary in r.slots:
		if is_instance_valid(s.node):                                                  # test it before it is typed: a freed one cannot be assigned
			var n: Node = s.node
			if n.get("dead") and s.back <= Sim.time: s.back = Sim.time + BACK_AFTER
			if n.get("leaving"): s.node = null
			continue
		s.node = null
		if not near or Sim.time < float(s.back): continue
		var c: Node = fauna.spawn(s.id, s.at)
		if c == null: return
		s.node = c
		if c.has_method("den_at"):                                                     # the crack as the rock really is, where there is a collider
			var at: Vector3 = s.at; var o: Vector3 = s.out
			var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + o * 1.0, at - o * 1.5, Defs.L_TERRAIN))
			if not h.is_empty() and absf((h.normal as Vector3).y) < 0.6: at = h.position; o = h.normal
			c.den_at(at, o)
		elif c.has_method("settle"): c.settle(r.c, self)
		elif "home" in c: c.home = r.c

# ------------------------------------------------------------------------------------------------- the real rock
## Moves each growth onto the cave collider, a few rays a frame, once the diver is near enough for it to exist.
func _settle() -> void:
	var eye: Vector3 = fauna.eye; var best: Room = null; var bd := 50.0
	for r: Room in rooms.values():
		if r.node == null or r.snap == -2: continue
		var d := eye.distance_to(r.c.pos)
		if d < bd: bd = d; best = r
	if best == null: return
	if best.snap == -1: best.snap = 0
	var space := get_world_3d().direct_space_state; var left := SNAP_PER_FRAME; var i: int = best.snap
	for id: String in best.kinds:
		var e: Dictionary = best.kinds[id]; var n: int = e.n
		if i >= n: i -= n; continue
		while i < n and left > 0:
			var p: Vector3 = e.pos[i]; var nr: Vector3 = e.nrm[i]
			var q := PhysicsRayQueryParameters3D.create(p + nr * 0.8, p - nr * 1.0, Defs.L_TERRAIN); var h := space.intersect_ray(q)
			if not h.is_empty():
				var shift := (h.position as Vector3) - p; var b: PackedFloat32Array = e.buf; var o := i * FLOATS; var ps: PackedVector3Array = e.pos
				b[o + 3] += shift.x; b[o + 7] += shift.y; b[o + 11] += shift.z; e.buf = b; ps[i] = h.position; e.pos = ps
			i += 1; left -= 1; best.snap += 1
		if i >= n: (e.mmi as MultiMeshInstance3D).multimesh.buffer = e.buf; i = 0
		if left <= 0: return
	best.snap = -2

## Lends the scanner a target on the growth nearest the diver.
func _place_spots() -> void:
	var d: Node3D = fauna.diver(); var found: Array = []
	if d and bool(fauna.get("scanning")):
		var at := d.global_position + Vector3.UP * 0.8
		for r: Room in rooms.values():
			if r.node == null or at.distance_to(r.c.pos) > float(r.c.radius) + 16.0: continue
			for id: String in r.kinds:
				var e: Dictionary = r.kinds[id]
				for i: int in e.n:
					var p: Vector3 = e.pos[i]; var mid := p + (Vector3.DOWN * 0.45 if id == "glow_worms" else (e.nrm[i] as Vector3) * 0.2)
					var dd := at.distance_squared_to(mid)
					if dd < 196.0: found.append([dd, id, mid])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in SPOTS:
		if i < found.size(): _spots[i].put(found[i][1], found[i][2], 0.45 if found[i][1] == "glow_worms" else 0.35)
		else: _spots[i].clear()

## The larvae turn their lights down under a lamp held on them, and come back in the dark.
func _dim(dt: float) -> void:
	var d: Node3D = fauna.diver(); var want := 1.0
	if d and d.get("lamp_on") and growth_count("glow_worms") > 0:
		for r: Room in rooms.values():
			if r.kinds.has("glow_worms") and d.global_position.distance_to(r.c.pos) < float(r.c.radius) + 4.0: want = 0.3; break
	dim = move_toward(dim, want, dt * (0.12 if want < dim else 0.2))
	if absf(dim - _sent_dim) > 0.01: _sent_dim = dim; _worm_mat.set_shader_parameter(&"dim", dim)

# ------------------------------------------------------------------------------------------------- laying out (worker thread: plain data only)
## The cave field: WorldGen's where the chamber is a real one, else an ellipsoid between floor_y and roof_y.
static func field(p: Vector3, c: Dictionary, real: bool) -> float:
	if real: return WorldGen.cave_void(p)
	var top: float = c.roof_y; var bot: float = c.floor_y; var r: float = c.radius; var h := maxf((top - bot) * 0.5, 0.8); var o: Vector3 = c.pos
	var q := p - Vector3(o.x, (top + bot) * 0.5, o.z)
	return (Vector3(q.x / r, q.y / h, q.z / r).length() - 1.0) * minf(r, h)

## First rock along a ray from inside the water: [point, normal into the water], or [] when there is none within reach.
static func hit(o: Vector3, dir: Vector3, reach: float, c: Dictionary, real: bool) -> Array:
	var d := field(o, c, real)
	if d >= 0.0: return []
	var t := 0.0
	while t < reach:
		var prev := t; t += clampf(-d * 0.8, 0.12, 2.5); d = field(o + dir * t, c, real)
		if d < 0.0: continue
		var lo := prev; var hi := t
		for i in 5:
			var m := (lo + hi) * 0.5
			if field(o + dir * m, c, real) >= 0.0: hi = m
			else: lo = m
		var p := o + dir * ((lo + hi) * 0.5); var e := 0.2
		var g := Vector3(field(p + Vector3(e, 0, 0), c, real) - field(p - Vector3(e, 0, 0), c, real), field(p + Vector3(0, e, 0), c, real) - field(p - Vector3(0, e, 0), c, real),
			field(p + Vector3(0, 0, e), c, real) - field(p - Vector3(0, 0, e), c, real))
		if g.length_squared() < 1e-8: return []
		return [p, -g.normalized()]
	return []

static func lay_out(c: Dictionary, world_seed: int, heights: Dictionary, pockets := []) -> Dictionary:
	var at: Vector3 = c.pos; var kind: String = c.get("kind", "karst"); var r: float = c.radius; var top: float = c.roof_y; var bot: float = c.floor_y
	var real := WorldGen.cave_void(at) < 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector4i(roundi(at.x), roundi(at.y), roundi(at.z), world_seed + 911))
	var out := {"kinds": {}, "dens": [], "open": PackedVector3Array(), "warm": PackedVector3Array(), "real": real}
	var mid := Vector3(at.x, lerpf(bot, top, 0.5), at.z)
	if field(mid, c, real) > -0.3: mid = at
	var n: int = RAYS.get(kind, 180); var reach := r * 1.9 + 4.0
	for i in n:
		var y := 1.0 - (i + 0.5) / n * 2.0; var ring := sqrt(maxf(0.0, 1.0 - y * y)); var a := i * 2.399963 + rng.randf() * 0.3
		var dir := Vector3(cos(a) * ring, y, sin(a) * ring)
		var o := mid + Vector3(rng.randf_range(-0.3, 0.3) * r, rng.randf_range(-0.15, 0.15) * (top - bot), rng.randf_range(-0.3, 0.3) * r)
		if field(o, c, real) > -0.4: o = mid
		var h := hit(o, dir, reach, c, real)
		if h.is_empty(): continue
		var p: Vector3 = h[0]; var nr: Vector3 = h[1]
		if (p - at).length() > r * 2.2 + 3.0: continue                                  # ran out of this chamber into the next
		_place(out, rng, kind, p, nr, c, real, heights, pockets)
	for i in 24:                                                                         # open water for the swarms
		if out.open.size() >= 6: break
		var q := mid + Vector3(rng.randf_range(-0.5, 0.5) * r, rng.randf_range(-0.3, 0.3) * (top - bot), rng.randf_range(-0.5, 0.5) * r)
		if field(q, c, real) < -1.4 and not _gassy(q, pockets): out.open.append(q)
	return out

static func _gassy(p: Vector3, pockets: Array) -> bool:
	for q: Array in pockets:
		var ctr: Vector3 = q[0]
		if Vector2(p.x - ctr.x, p.z - ctr.z).length() < float(q[1]) + 1.0 and p.y > float(q[2]) - 0.4: return true
	return false

static func _place(out: Dictionary, rng: RandomNumberGenerator, kind: String, p: Vector3, nr: Vector3, c: Dictionary, real: bool, heights: Dictionary, pockets: Array) -> void:
	var roof := nr.y < -0.55; var flat := nr.y > 0.55; var wall := not roof and not flat
	var heat := 0.0; var sky := 0.0
	if real and (kind == "lava" or roof):
		var info := WorldGen.cave_info(p); heat = float(info.get("heat", 0.0)); sky = float(info.get("sky", 0.0))
	match kind:
		"lava":
			if flat and heat > 0.22 and rng.randf() < 0.75: _put(out, "worms", rng, p, nr, heights, rng.randf_range(0.6, 1.15), 0.32, rng.randf())
			if (flat or wall) and rng.randf() < (0.85 if heat > 0.05 else 0.18): _put(out, "bacteria", rng, p, nr, heights, rng.randf_range(0.8, 1.9), 1.0, rng.randf_range(0.0, 0.12) if heat > 0.05 else rng.randf_range(0.55, 0.8))
			if flat and heat > 0.04 and heat < 0.7 and out.warm.size() < 12: out.warm.append(p + nr * 0.05)
		_:
			if roof and sky < 0.25 and not _gassy(p, pockets) and rng.randf() < (0.9 if kind == "karst" else 0.7):
				for j in (1 + int(rng.randf() < 0.55)):                                 # in clumps: one or two curtains near each place found
					var at := p; var an := nr
					if j > 0 or rng.randf() < 0.7:                                       # moved along the roof, off the pattern of the rays
						var tj := nr.cross(Vector3.RIGHT if absf(nr.x) < 0.9 else Vector3.FORWARD).normalized(); var tk := nr.cross(tj)
						var again := hit(p + (tj * rng.randf_range(-1.0, 1.0) + tk * rng.randf_range(-1.0, 1.0)) * 0.9 + nr * 0.7, -nr, 1.8, c, real)
						if again.is_empty() or (again[1] as Vector3).y > -0.55: continue
						at = again[0]; an = again[1]
					var below := hit(at + an * 0.15 + Vector3.DOWN * 0.15, Vector3.DOWN, 7.0, c, real); var room := 7.0
					if not below.is_empty(): room = at.y - (below[0] as Vector3).y
					var drop := minf(rng.randf_range(0.5, 1.2), (room - 0.7) / 1.7)
					if drop > 0.18: _put(out, "glow_worms", rng, at, an, heights, rng.randf_range(0.85, 1.25), drop, 0.0)
			elif flat and kind == "fissure" and rng.randf() < 0.22: _put(out, "bacteria", rng, p, nr, heights, rng.randf_range(0.6, 1.3), 1.0, rng.randf_range(0.85, 1.0))
			elif wall and absf(nr.y) < 0.35 and p.y > float(c.floor_y) + 0.6 and p.y < float(c.roof_y) - 0.9 and out.dens.size() < 10: out.dens.append([p + nr * 0.04, nr])

## One instance. Roof growth hangs: its basis has Y pointing down and X, Z along the roof, so the threads fall straight whatever
## the slope of the rock. Everything else stands on the rock along its normal.
static func _put(out: Dictionary, id: String, rng: RandomNumberGenerator, p: Vector3, nr: Vector3, heights: Dictionary, s: float, stretch: float, tint: float) -> void:
	if not out.kinds.has(id): out.kinds[id] = {"n": 0, "buf": PackedFloat32Array(), "pos": PackedVector3Array(), "nrm": PackedVector3Array(), "h": PackedFloat32Array()}
	var e: Dictionary = out.kinds[id]
	if int(e.n) >= int(CAP[id]): return
	var turn := rng.randf(); var b: Basis; var o: Vector3; var h: float = float(heights.get(id, 1.0)) * s
	if id == "glow_worms":
		var t1 := nr.cross(Vector3.RIGHT if absf(nr.x) < 0.9 else Vector3.FORWARD).normalized().rotated(nr, turn * TAU); var t2 := nr.cross(t1).normalized()
		b = Basis(t1 * s * rng.randf_range(0.8, 1.9), Vector3.DOWN * stretch, t2 * s * rng.randf_range(0.6, 1.2)); o = p - nr * 0.1; h = float(heights.get(id, 1.0)) * stretch
	else:
		var up := nr if id == "bacteria" else Vector3.UP.slerp(nr, stretch).normalized()
		b = (Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn * TAU)).scaled(Vector3.ONE * s); o = p - nr * (0.03 if id == "worms" else 0.004)
	e.n += 1; e.pos.append(p); e.nrm.append(nr); e.h.append(h)
	e.buf.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, turn, tint, 1.0, h]))
