extends Node3D
## Life in Haldane, kept by world/fauna.gd. Five years under water: plumed anemones and anemones on the hull plates, sponges and
## tube worms on the roofs, groupers living in the flooded rooms and an octopus that has taken one of them for itself.
## Grown once when the diver comes near the town, dropped again when he leaves.
##   test_city: a stand-in site (tests): any Node with `structure`, `pos`. Otherwise Game.sys("sites").site("city").
##   The site may offer growth_spots() -> Array of [world position, outward normal] (signs, lamp posts) to grow on too.
const Plants := preload("res://world/creatures/plant_models.gd")
const CaveLife := preload("res://world/creatures/cave_life.gd")
const NEAR := 150.0
const FAR := 200.0
const CAP := {"plume": 80, "anemone": 90, "barrel": 24, "tubes": 40}
const FLOATS := 16
const BACK_AFTER := 900.0
const SPOTS := 3

var fauna: Node
var test_city: Node
var structure: Structure
var grown := false
var kinds := {}                                ## plant id -> {n, buf, pos, nrm, h, mmi}
var slots: Array = []                          ## residents: {id, room, node, back}
var cost_usec := 0.0
var _t := 0.0
var _spot_t := 0.0
var _node: Node3D
var _spots: Array = []

func _ready() -> void:
	for i in SPOTS: var s: StaticBody3D = CaveLife.ScanSpot.new(); add_child(s); _spots.append(s)

func city() -> Node:
	if test_city and is_instance_valid(test_city): return test_city
	var sites := Game.sys("sites")
	return sites.site("city") if sites and sites.has_method("site") else null

func _physics_process(dt: float) -> void:
	if Game.state == Game.State.PAUSED or fauna == null: return
	var t0 := Time.get_ticks_usec(); _t -= dt; _spot_t -= dt
	if _t <= 0.0: _t = 1.0; look_round()
	if _spot_t <= 0.0 and grown: _spot_t = 0.4; _place_spots()
	cost_usec = lerpf(cost_usec, Time.get_ticks_usec() - t0, 0.03)

func look_round() -> void:
	var c := city()
	if c == null: return
	var s: Structure = c.get("structure"); var at: Vector3 = c.get("pos") if c.get("pos") is Vector3 else Vector3.INF
	if s == null or at == Vector3.INF: return
	var d: float = (fauna.eye as Vector3).distance_to(at)
	if grown and (d > FAR or s != structure): drop()
	if not grown and d < NEAR: grow(c, s)
	if grown: _keep()

## Hull growth and the residents' plan, from the town's own seed.
func grow(c: Node, s: Structure) -> void:
	structure = s; grown = true; kinds = {}
	var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector3i(roundi(s.xform.origin.x), roundi(s.xform.origin.y), int(Game.seed_)))
	for k: Vector4i in s.panels:
		var pn = s.panels[k]
		if pn.ruptured or not String(pn.type).begins_with("hull"): continue
		var f := Structure.face_cells(k); var a_in := s.cell_comp.has(f[0]); var b_in := s.cell_comp.has(f[1])
		if a_in == b_in: continue
		var ln := Vector3(Structure.axis_vec(k.w)) * (1.0 if a_in else -1.0); var nr := (s.xform.basis * ln).normalized()
		if nr.y < -0.5: continue
		var mid := Structure.face_center(k); var t1 := Vector3(Structure.axis_vec((k.w + 1) % 3)); var t2 := Vector3(Structure.axis_vec((k.w + 2) % 3))
		for j in 2:
			var p := s.to_world(mid + (t1 * rng.randf_range(-1.0, 1.0) + t2 * rng.randf_range(-1.0, 1.0)) * Defs.CELL * 0.42 + ln * 0.06)
			_choose(rng, p, nr)
	if c.has_method("growth_spots"):
		for e in c.growth_spots():
			if e is Array and e.size() >= 2 and e[0] is Vector3 and e[1] is Vector3: _choose(rng, e[0], (e[1] as Vector3).normalized())
	_node = Node3D.new(); _node.name = "town_growth"; add_child(_node)
	for id: String in kinds:
		var e: Dictionary = kinds[id]; var dd := Plants.get_plant(id)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = dd.mesh; mm.instance_count = e.n; mm.buffer = e.buf
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = dd.mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = Defs.R_LIFE
		var box := AABB(e.pos[0], Vector3.ZERO)
		for i: int in e.n: box = box.expand(e.pos[i])
		mi.custom_aabb = box.grow(2.0); mi.visibility_range_end = float(dd.mat.get_shader_parameter("fade_to")) + 30.0; _node.add_child(mi); e.mmi = mi
	_plan(rng)

func _choose(rng: RandomNumberGenerator, p: Vector3, nr: Vector3) -> void:
	var roll := rng.randf()
	if nr.y > 0.5:
		if roll < 0.10: _put("barrel", rng, p, nr, rng.randf_range(0.6, 1.0), 0.0)
		elif roll < 0.26: _put("tubes", rng, p, nr, rng.randf_range(0.6, 1.1), 0.2)
		elif roll < 0.46: _put("anemone", rng, p, nr, rng.randf_range(0.7, 1.2), 0.9)
	else:
		if roll < 0.24: _put("plume", rng, p, nr, rng.randf_range(0.6, 1.0), 1.0)
		elif roll < 0.46: _put("anemone", rng, p, nr, rng.randf_range(0.6, 1.1), 1.0)

func _put(id: String, rng: RandomNumberGenerator, p: Vector3, nr: Vector3, s: float, lean: float) -> void:
	if not kinds.has(id): kinds[id] = {"n": 0, "buf": PackedFloat32Array(), "pos": PackedVector3Array(), "nrm": PackedVector3Array(), "h": PackedFloat32Array()}
	var e: Dictionary = kinds[id]
	if int(e.n) >= int(CAP[id]): return
	var turn := rng.randf(); var up := Vector3.UP.slerp(nr, lean).normalized(); var h := float(Plants.get_plant(id).height) * s
	var b := (Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn * TAU)).scaled(Vector3.ONE * s)
	e.n += 1; e.pos.append(p); e.nrm.append(nr); e.h.append(h)
	e.buf.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, turn, rng.randf(), 1.0, h]))

## Groupers take the flooded rooms the diver can look into; the octopus takes a small one of its own.
func _plan(rng: RandomNumberGenerator) -> void:
	slots = []; var rooms: Array = []
	for r: Compartment in structure.compartments:
		if r.cells.size() >= 2 and r.flooded(): rooms.append([_openings(r) * 10 + mini(r.cells.size(), 9) + rng.randf(), r])
	rooms.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(rooms.size(), 3):
		var r: Compartment = rooms[i][1]
		for j in (2 if r.cells.size() >= 8 else 1): slots.append({"id": "grouper", "room": r})
	if not rooms.is_empty():
		var small: Compartment = rooms[0][1]                                            # the smallest room the groupers do not want first
		for e: Array in rooms.slice(1):
			if small == rooms[0][1] or (e[1] as Compartment).cells.size() < small.cells.size(): small = e[1]
		slots.append({"id": "octopus", "room": small})
	for s: Dictionary in slots: s.node = null; s.back = 0.0

## Open or broken doors and windows on the outside of a room.
func _openings(r: Compartment) -> int:
	var n := 0
	for c: Vector3i in r.cells:
		for d: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK, Vector3i.UP]:
			if structure.cell_comp.has(c + d): continue
			var pn = structure.panels.get(Structure.face_key(c, d))
			if pn == null or pn.ruptured or pn.open: n += 1
	return n

func _keep() -> void:
	var near := (fauna.eye as Vector3).distance_to(structure.to_world(Vector3.ZERO)) < FAR
	for s: Dictionary in slots:
		var n: Node = s.node
		if n and is_instance_valid(n):
			if n.get("dead") and float(s.back) <= Sim.time: s.back = Sim.time + BACK_AFTER
			if n.get("leaving"): s.node = null
			continue
		s.node = null; var r: Compartment = s.room
		if not near or Sim.time < float(s.back) or not structure.compartments.has(r) or not r.flooded(): continue
		var cell: Vector3i = r.cells[randi() % r.cells.size()]; var at := structure.to_world(Structure.cell_center(cell))
		if (fauna.eye as Vector3).distance_to(at) > float(fauna.sight) * 1.3 + 10.0: continue
		var c: Node = fauna.spawn(s.id, at)
		if c == null: return
		s.node = c
		if c.has_method("settle"): c.settle(structure, r)

func drop() -> void:
	grown = false; structure = null
	if _node: _node.queue_free(); _node = null
	for s: Dictionary in slots:
		var n: Node = s.node
		if n and is_instance_valid(n): n.set("leaving", true)
	slots = []; kinds = {}
	for sp in _spots: sp.clear()

func count(id: String) -> int: return int(kinds[id].n) if kinds.has(id) else 0

func _place_spots() -> void:
	var d: Node3D = fauna.diver(); var found: Array = []
	if d and bool(fauna.get("scanning")):
		var at := d.global_position + Vector3.UP * 0.8
		for id: String in kinds:
			var e: Dictionary = kinds[id]
			for i: int in e.n:
				var p: Vector3 = (e.pos[i] as Vector3) + (e.nrm[i] as Vector3) * 0.2; var dd := at.distance_squared_to(p)
				if dd < 196.0: found.append([dd, id, p])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in SPOTS:
		if i < found.size(): _spots[i].put(found[i][1], found[i][2], 0.35)
		else: _spots[i].clear()
