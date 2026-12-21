class_name StructureView
extends Node3D
## Shows one Structure: plates as MultiMeshes per 10 m block, one static body with a shape set per plate, doors, machines,
## lines, water, legs. Listens to the structure's signals, owns no state, and only rebuilds what changed.
##
## For others:  panel_of(hit) -> Vector4i (NO_KEY if none)      mount(key, side, u, v) -> Transform3D for a machine on that face
##              device_node(uid), line_uid_of(hit)               flush() brings everything up to date at once
const Art := preload("res://build/panel_art.gd")
const Batch := preload("res://build/batch.gd")
const DoorNode := preload("res://build/door_node.gd")
const DeviceNode := preload("res://build/device_node.gd")
const RoomWater := preload("res://build/room_water.gd")
const LineArt := preload("res://build/line_art.gd")
const NO_KEY := Vector4i(1 << 30, 0, 0, 0)
const BLOCK := 4                                  ## cells per block edge
const NEAR := 20.0                                ## machine models animate within this distance
const LEG_MAX := 9.0

var structure: Structure
var solid: StaticBody3D                           ## every fixed plate
var line_body: StaticBody3D                       ## pipes and cables, L_LINE
var water: Node3D

var _batches := {}                                ## "block|mesh" -> Batch
var _slots := {}                                  ## Vector4i -> Array of Batch.Slot
var _owners := {}                                 ## Vector4i -> Array[int] shape owners of `solid`
var _owner_key := {}                              ## shape owner -> Vector4i
var _sides := {}                                  ## Vector4i -> what the plate looked like: rooms on both sides
var _edges := {}                                  ## Vector4i (corner, axis) -> Array of slots
var _nodes := {}                                  ## Vector3i corner -> slot
var _doors := {}                                  ## Vector4i -> DoorNode
var _dev := {}                                    ## uid -> DeviceNode
var _lines := {}                                  ## uid -> {node, owners, line, faces}
var _line_owner := {}                             ## shape owner -> uid
var _dressed := {}                                ## [key, side] -> number of things mounted there; busy faces stay plain
var _dirty := {}
var _rooms_dirty := false
var _legs := {}                                   ## Vector3i corner -> [height, shape owner, slots]
var _leg_body: StaticBody3D
var _legs_dirty := false
var _marker: MeshInstance3D
var _scan := 0.0
var _wear := 0.0
var _near: Array = []

func setup(s: Structure) -> void:
	structure = s; name = "%s%d" % [s.kind.capitalize(), s.uid]; transform = s.xform
	process_physics_priority = 10                  # after the submarines have moved
	solid = StaticBody3D.new(); solid.name = "Hull"; solid.collision_layer = Defs.L_STRUCTURE; solid.collision_mask = 0; add_child(solid)
	_leg_body = StaticBody3D.new(); _leg_body.name = "Legs"; _leg_body.collision_layer = Defs.L_STRUCTURE; _leg_body.collision_mask = 0; add_child(_leg_body)
	line_body = StaticBody3D.new(); line_body.name = "Lines"; line_body.collision_layer = Defs.L_LINE; line_body.collision_mask = 0; add_child(line_body)
	water = RoomWater.new(); water.name = "Water"; water.structure = s; add_child(water)
	s.panel_changed.connect(_on_panel); s.compartments_changed.connect(_on_rooms)
	s.device_added.connect(_on_device); s.device_removed.connect(_on_device_gone)
	s.line_added.connect(_on_line); s.line_removed.connect(_on_line_gone)
	Events.panel_creak.connect(_on_creak)
	for k: Vector4i in s.panels: _dirty[k] = true
	for d: Device in s.devices.values(): _on_device(d)
	for l: Line in s.lines.values(): _on_line(l)
	_rooms_dirty = true; _legs_dirty = true
	set_physics_process(s.kind != "base")

func detach() -> void:                             ## before this view is thrown away
	for c: Array in [[structure.panel_changed, _on_panel], [structure.compartments_changed, _on_rooms], [structure.device_added, _on_device], [structure.device_removed, _on_device_gone], [structure.line_added, _on_line], [structure.line_removed, _on_line_gone]]:
		if (c[0] as Signal).is_connected(c[1]): (c[0] as Signal).disconnect(c[1])
	if structure.body == self: structure.body = null
	set_process(false); set_physics_process(false); water.set_process(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for e in _batches.values(): e.dispose()

func _physics_process(_dt: float) -> void:
	if transform != structure.xform: transform = structure.xform

# ------------------------------------------------------------------------------------------------- for other systems
## Which plate a ray hit ({collider, shape, position, normal}).
func panel_of(hit: Dictionary) -> Vector4i:
	if hit.is_empty(): return NO_KEY
	var n: Node = hit.collider
	if n == solid: return _owner_key.get(solid.shape_find_owner(hit.shape), NO_KEY)
	while n and n != self:
		if n is DoorNode: return n.key
		n = n.get_parent()
	return NO_KEY
func line_uid_of(hit: Dictionary) -> int: return _line_owner.get(line_body.shape_find_owner(hit.shape), 0) if not hit.is_empty() and hit.collider == line_body else 0
func device_node(uid: int) -> Node3D: return _dev.get(uid)
## The view a collider belongs to, or null.
static func of(n: Node) -> StructureView:
	while n and not n is StructureView: n = n.get_parent()
	return n as StructureView

## Panel space to structure space. side +1 looks along the positive axis.
static func face_xf(key: Vector4i, side := 1) -> Transform3D:
	var z := Vector3(Structure.axis_vec(key.w)) * side; var y := Vector3.UP
	if key.w == 1: y = Vector3(0, 0, -side)
	return Transform3D(Basis(y.cross(z), y, z), Structure.face_center(key))
## Where a machine sits on a face: u to the right and v up in metres from the middle, turned by `turns` quarter turns.
static func mount(key: Vector4i, side := 1, u := 0.0, v := 0.0, turns := 0) -> Transform3D:
	var f := face_xf(key, side); var at := f * Vector3(u, v, Art.H)
	if key.w == 1: return Transform3D(Basis(Vector3.UP, turns * PI * 0.5), at)
	return Transform3D(f.basis * Basis(Vector3.BACK, turns * PI * 0.5), at)

# ------------------------------------------------------------------------------------------------- signals
func _on_panel(key: Vector4i) -> void:
	_dirty[key] = true
	_legs_dirty = true
	var up := Vector4i(key.x, key.y + 1, key.z, key.w)            # the plate above may have just become (or stopped being) the bottom row
	if key.w != 1 and structure.panels.has(up): _dirty[up] = true
	if _doors.has(key): _doors[key].sync()
func _on_rooms() -> void: _rooms_dirty = true
func _on_creak(s: Structure, key: Vector4i, _ratio: float) -> void:
	if s == structure and _slots.has(key): _wear_of(key)

func _on_device(d: Device) -> void:
	if _dev.has(d.uid): return
	var n := DeviceNode.new(); n.setup(d); add_child(n); _dev[d.uid] = n; _scan = 0.0
	_dress(_faces_of_device(d), 1)
func _on_device_gone(d: Device) -> void:
	if not _dev.has(d.uid): return
	_near.erase(_dev[d.uid]); _dev[d.uid].queue_free(); _dev.erase(d.uid)
	_dress(_faces_of_device(d), -1)

func _on_line(l: Line) -> void:
	if _lines.has(l.uid): return
	var n := MeshInstance3D.new(); n.mesh = LineArt.mesh(l, structure); n.visibility_range_end = 90.0; add_child(n)
	var owners: Array[int] = []
	for i in range(1, l.points.size()):
		var a := l.points[i - 1]; var b := l.points[i]; var d := b - a
		if d.length() < 0.01: continue
		var o := line_body.create_shape_owner(self); var r := LineArt.radius(l.type, l.tier) * 2.0 + 0.03
		line_body.shape_owner_set_transform(o, Transform3D(LineArt.along(d), (a + b) * 0.5)); line_body.shape_owner_add_shape(o, _segment(r, d.length()))
		owners.append(o); _line_owner[o] = l.uid
	var faces := _faces_of_line(l); _lines[l.uid] = {"node": n, "owners": owners, "faces": faces}; _dress(faces, 1)
func _on_line_gone(l: Line) -> void:
	if not _lines.has(l.uid): return
	var e: Dictionary = _lines[l.uid]; _lines.erase(l.uid); e.node.queue_free()
	for o: int in e.owners: line_body.remove_shape_owner(o); _line_owner.erase(o)
	_dress(e.faces, -1)
static func _segment(r: float, l: float) -> BoxShape3D: var b := BoxShape3D.new(); b.size = Vector3(r, r, l); return b

## Faces that carry something lose their clutter (notice boards, nets) so nothing pokes through a machine.
func _dress(faces: Array, by: int) -> void:
	for f: Array in faces:
		var n: int = _dressed.get(f, 0) + by
		if n > 0: _dressed[f] = n
		else: _dressed.erase(f)
		if (n == 1 and by > 0) or n == 0: _dirty[f[0]] = true
func _faces_of_device(d: Device) -> Array:
	var s: Vector3 = d.def.get("size", Vector3.ONE); var out := []
	if d.def.get("mount", "floor") == "wall":
		for u: float in [-0.5, 0.0, 0.5]:
			_add_face(out, d.xform * Vector3(u * s.x, 0, 0.12), -d.xform.basis.z)
	else:                                          # tall floor machines stand against walls
		var c := d.xform * Vector3(0, minf(s.y, 1.6) * 0.8, 0)
		for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var reach: float = absf((d.xform.basis.x * s.x).dot(dir)) * 0.5 + absf((d.xform.basis.z * s.z).dot(dir)) * 0.5 + 0.3
			if Structure.cell_of(c) != Structure.cell_of(c + dir * reach): _add_face(out, c, dir)
	return out
func _faces_of_line(l: Line) -> Array:
	var out := []
	for i in range(1, l.points.size()):
		var a := l.points[i - 1]; var b := l.points[i]; var n := maxi(1, int(a.distance_to(b) / 0.6))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				if Structure.cell_of(p) != Structure.cell_of(p + dir * 0.32): _add_face(out, p, dir)
	return out
static func _add_face(out: Array, p: Vector3, dir: Vector3) -> void:
	var d := Vector3i(dir.round()); var f := [Structure.face_key(Structure.cell_of(p), d), -1 if d.x + d.y + d.z > 0 else 1]
	if not out.has(f): out.append(f)

# ------------------------------------------------------------------------------------------------- keeping up
func _process(dt: float) -> void:
	if not _dirty.is_empty() or _rooms_dirty or _legs_dirty: flush()
	_wear -= dt
	if _wear <= 0.0: _wear = 0.7; _all_wear()
	_scan -= dt
	if _scan <= 0.0: _scan = 0.25; _find_near()
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO; var ahead := -cam.global_basis.z if cam else Vector3.ZERO
	for n: DeviceNode in _near:
		if not n.get_meta(&"lit", true) and (n.global_position - eye).dot(ahead) < -3.0: continue     # behind the viewer and casting no light
		n.visual.refresh(dt)

func _find_near() -> void:
	_near.clear()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var at := structure.to_local(cam.global_position)
	for n: DeviceNode in _dev.values():
		var s: Vector3 = n.device.def.get("size", Vector3.ONE); var d := at.distance_to(n.position); var big := maxf(s.x, maxf(s.y, s.z))
		n.visual.visible = d < 45.0 + big * 30.0
		if d < NEAR + big * 4.0:
			_near.append(n)
			if not n.has_meta(&"lit"): n.set_meta(&"lit", not n.visual.find_children("*", "Light3D", true, false).is_empty())     # its lamps light what is in view

func flush() -> void:
	if _rooms_dirty or structure._dirty_rooms:
		if structure._dirty_rooms and structure.compartments.is_empty(): structure.rebuild_compartments()    # first build, before the simulation runs
		_rooms_dirty = false; water.rebuild()
		for k: Vector4i in structure.panels:
			if _sides.get(k, -1) != _look_of(k): _dirty[k] = true
	var edges := {}; var floors := false
	for k: Vector4i in _dirty:
		_panel(k); floors = floors or k.w == 1
		for e in _edges_of(k): edges[e] = true
	_dirty.clear()
	var corners := {}
	for e: Vector4i in edges: _edge(e); corners[Vector3i(e.x, e.y, e.z)] = true; corners[Vector3i(e.x, e.y, e.z) + Structure.axis_vec(e.w)] = true
	for c: Vector3i in corners: _corner(c)
	if floors: water.rebuild()
	if _legs_dirty: _legs_dirty = false; _stand()
	if structure.kind == "sub": _show_marker(structure.panels.is_empty())

## Changes whenever a plate needs a different model: type, torn, which sides are rooms.
func _look_of(k: Vector4i) -> int:
	var c := Structure.face_cells(k); var p: Panel3 = structure.panels[k]
	return (1 if structure.cell_comp.has(c[1]) else 0) | (2 if structure.cell_comp.has(c[0]) else 0) | (4 if p.ruptured else 0) | (8 if p.open else 0)

func _clear_panel(k: Vector4i) -> void:
	for s: Batch.Slot in _slots.get(k, []): s.batch.remove(s)
	_slots.erase(k)
	for o: int in _owners.get(k, []): solid.remove_shape_owner(o); _owner_key.erase(o)
	_owners.erase(k); _sides.erase(k)

func _panel(k: Vector4i) -> void:
	_clear_panel(k)
	var p: Panel3 = structure.panels.get(k)
	var moving := p != null and Art.form(p.type) in ["door", "hatch"] and not p.ruptured
	if _doors.has(k) and (not moving or _doors[k].panel != p): _doors[k].queue_free(); _doors.erase(k)
	if p == null: return
	_sides[k] = _look_of(k)
	var slots := []
	for e: Array in _pieces(k, p): slots.append(_batch(k, e[0]).add(e[1], e[2]))
	_slots[k] = slots
	if moving and not _doors.has(k):
		var d := DoorNode.new(); d.transform = face_xf(k); add_child(d); d.setup(structure, k); _doors[k] = d
	if not (moving and Art.form(p.type) == "door"):          # a door brings its own wall, which answers to the hand
		var xf := face_xf(k); var own: Array[int] = []
		for b: Array in Art.boxes(p.type, p.ruptured):
			var o := solid.create_shape_owner(self); solid.shape_owner_set_transform(o, xf * Transform3D(Basis.IDENTITY, b[1])); solid.shape_owner_add_shape(o, Art.shape(b[0]))
			own.append(o); _owner_key[o] = k
		_owners[k] = own
	_wear_of(k)

## [mesh id, transform, instance data] for everything that makes up one plate.
func _pieces(k: Vector4i, p: Panel3) -> Array:
	var h := absi(hash(k)); var seed_ := (h % 997) / 997.0; var cells := Structure.face_cells(k); var out := []
	var room_up := structure.cell_comp.has(cells[1]); var room_down := structure.cell_comp.has(cells[0])
	var foul := 0.0 if room_up or room_down else 0.25 + 0.35 * seed_
	if p.ruptured:
		var tier := "hull"
		if p.type in ["window_ti", "hull_ti", "door_ti", "hatch_ti"]: tier = "hull_ti"
		elif p.type == "hull_syn": tier = "hull_syn"
		return [["torn/" + tier, face_xf(k, -1 if p.load_kpa < 0.0 else 1), Color(seed_, 0.0, 0.0, 0.0)]]
	match p.type:
		"deck", "ladder", "frame", "moonpool": return [[p.type, face_xf(k), Color(seed_, 0, 0, foul * 0.7)]]
	for side in [1, -1]:
		var inside: bool = room_up if side > 0 else room_down
		var at := "wall" if k.w != 1 else ("floor" if side > 0 else "ceil")
		var v := 0; var r := (h / 7 + (31 if side > 0 else 0)) % 20
		if p.type.begins_with("hull") and not _dressed.has([k, side]):
			if inside: v = {"wall": 0 if r < 10 else (1 if r < 13 else (2 if r < 17 else 3)), "floor": 0 if r < 12 else (1 if r < 17 else 2), "ceil": 0 if r < 15 else 1}[at]
			elif p.type == "hull": v = {"wall": 1 if r < 15 else (2 if r < 18 else 3), "floor": 0 if r < 13 else 1, "ceil": 0}[at]
		out.append(["%s/%s/%s/%d" % [p.type, "in" if inside else "out", at, v], face_xf(k, side), Color(seed_, 0, 0, 0.0 if inside else _outside_data(k, seed_))])
	if p.def.get("transparent", false): out.append(["glass/%s/%s" % [p.type, "wall" if k.w != 1 else "floor"], face_xf(k), Color(seed_, 0, 0, 0)])
	if Art.form(p.type) == "hatch" and room_down: out.append(["rungs", face_xf(k), Color(seed_, 0, 0, 0)])
	return out

## Instance data of an outer face: how much has grown on it, plus 1 on the bottom row of walls, which wears a dark boot-top band.
func _outside_data(k: Vector4i, seed_: float) -> float:
	var low := k.w != 1 and not structure.panels.has(Vector4i(k.x, k.y - 1, k.z, k.w))
	return 0.08 + 0.17 * seed_ + (1.0 if low else 0.0)

func _batch(k: Vector4i, id: String) -> Batch:
	var b := Vector3i((Vector3(k.x, k.y, k.z) / BLOCK).floor()); var bk := "%d,%d,%d|%s" % [b.x, b.y, b.z, id]
	if not _batches.has(bk):
		var size := Vector3.ONE * BLOCK * Defs.CELL; var n := Batch.new(Art.mesh(id), AABB(Vector3(b) * BLOCK * Defs.CELL - Vector3.ONE * 2.7, size + Vector3.ONE * 5.4), 130.0)
		if id.begins_with("glass"): n.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_batches[bk] = n; add_child(n.node)
	return _batches[bk]

# ---- damage on the paint
func _wear_of(k: Vector4i) -> void:
	var p: Panel3 = structure.panels.get(k)
	if p == null or p.ruptured: return
	var dmg := clampf((1.0 - p.hp) * 1.15, 0.0, 1.0); var stress := clampf(p.stress_ratio() if p.seals() else 0.0, 0.0, 2.0)
	for s: Batch.Slot in _slots.get(k, []):
		var c: Color = s.batch.custom(s)
		if absf(c.g - dmg) > 0.015 or absf(c.b - stress) > 0.04: s.batch.set_custom(s, Color(c.r, dmg, stress, c.a))
	if _doors.has(k): _doors[k].set_damage(Vector4(0.0, dmg, stress, 0.0))
func _all_wear() -> void:
	for k: Vector4i in _slots:
		var p: Panel3 = structure.panels.get(k)
		if p and (p.hp < 1.0 or p.stress_ratio() > 0.7 or (not _slots[k].is_empty() and _slots[k][0].batch.custom(_slots[k][0]).g > 0.0)): _wear_of(k)

# ---- round beams where plates meet at an angle
static func _edges_of(k: Vector4i) -> Array[Vector4i]:
	var o := Vector3i(k.x, k.y, k.z); o[k.w] += 1; var u := (k.w + 1) % 3; var v := (k.w + 2) % 3
	var ou := o; ou[u] += 1; var ov := o; ov[v] += 1
	return [Vector4i(o.x, o.y, o.z, u), Vector4i(ov.x, ov.y, ov.z, u), Vector4i(o.x, o.y, o.z, v), Vector4i(ou.x, ou.y, ou.z, v)]

func _plate(cell: Vector3i, axis: int) -> bool:
	var p: Panel3 = structure.panels.get(Vector4i(cell.x, cell.y, cell.z, axis))
	return p != null
func _edge(e: Vector4i) -> void:
	for s: Batch.Slot in _edges.get(e, []): s.batch.remove(s)
	_edges.erase(e)
	var b := (e.w + 1) % 3; var c := (e.w + 2) % 3; var o := Vector3i(e.x, e.y, e.z)
	var eb := Structure.axis_vec(b); var ec := Structure.axis_vec(c)
	# quadrants 0..3 counter-clockwise: (+b +c) (-b +c) (-b -c) (+b -c); walls[i] stands between quadrant i-1 and i
	var quad: Array[Vector3i] = [o, o - eb, o - eb - ec, o - ec]
	var walls := [_plate(o - ec, c), _plate(o - eb, b), _plate(o - eb - ec, c), _plate(o - ec - eb, b)]
	if not ((walls[0] or walls[2]) and (walls[1] or walls[3])): return
	var slots := []
	var mid := (Vector3(o) + Vector3(Structure.axis_vec(e.w)) * 0.5) * Defs.CELL
	for i in 4:
		if not walls[i]: continue
		var n := 1                                             # quadrants open to each other from this wall on
		while n < 4 and not walls[(i + n) % 4]: n += 1
		if n == 2: continue                                    # flat run, nothing to round off
		for j in n:
			var q := (i + j) % 4; var x := [eb, ec, -eb, -ec][q] as Vector3i; var y := [ec, -eb, -ec, eb][q] as Vector3i
			var id := "beam/in" if structure.cell_comp.has(quad[q]) else "beam/out"
			slots.append(_batch(e, id).add(Transform3D(Basis(Vector3(x), Vector3(y), Vector3(x).cross(Vector3(y))), mid), Color(fposmod(hash(e) * 0.001, 1.0), 0, 0, 0.0 if id == "beam/in" else 0.3)))
	if not slots.is_empty(): _edges[e] = slots

func _corner(c: Vector3i) -> void:
	if _nodes.has(c): _nodes[c].batch.remove(_nodes[c]); _nodes.erase(c)
	var axes := 0
	for a in 3:
		var m := c - Structure.axis_vec(a)
		if _edges.has(Vector4i(c.x, c.y, c.z, a)) or _edges.has(Vector4i(m.x, m.y, m.z, a)): axes += 1
	if axes >= 2: _nodes[c] = _batch(Vector4i(c.x, c.y, c.z, 0), "node").add(Transform3D(Basis.IDENTITY, Vector3(c) * Defs.CELL), Color(0.3, 0, 0, 0.3))

# ---- legs down to the seabed
func _stand() -> void:
	if structure.kind != "base": return
	var at := {}; var want := {}
	for k: Vector4i in structure.panels:
		if k.w != 1 or not (structure.panels[k] as Panel3).seals(): continue
		if structure.cell_comp.has(Vector3i(k.x, k.y, k.z)) or _plate(Vector3i(k.x, k.y - 1, k.z), 1): continue
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var c := Vector3i(k.x + d.x, k.y + 1, k.z + d.y); at[c] = at.get(c, 0) + 1
	for c: Vector3i in at:
		if at[c] % 2 == 0 and (c.x + c.z) % 2 != 0: continue     # corners always, the middle only every other post
		if _edges.has(Vector4i(c.x, c.y - 1, c.z, 1)): continue   # a wall already carries it
		var w := structure.to_world(Vector3(c) * Defs.CELL); var drop := w.y - WorldGen.height(w.x, w.z)
		if drop >= 0.12 and drop <= LEG_MAX: want[c] = drop
	for c: Vector3i in _legs.keys():
		if absf(float(want.get(c, -1.0)) - float(_legs[c][0])) < 0.01: want.erase(c); continue
		for sl: Batch.Slot in _legs[c][2]: sl.batch.remove(sl)
		_leg_body.remove_shape_owner(_legs[c][1]); _legs.erase(c)
	for c: Vector3i in want:
		var top := Vector3(c) * Defs.CELL; var drop: float = want[c]; var foot := top - Vector3(0, drop, 0); var data := Color(fposmod(c.x * 0.37 + c.z * 0.61, 1.0), 0, 0, 0.6); var k := Vector4i(c.x, c.y - 1, c.z, 0)
		var o := _leg_body.create_shape_owner(self); _leg_body.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, top - Vector3(0, drop * 0.5, 0))); _leg_body.shape_owner_add_shape(o, _segment_y(drop))
		_legs[c] = [drop, o, [_batch(k, "leg").add(Transform3D(Basis.from_scale(Vector3(1, drop, 1)), foot), data), _batch(k, "foot").add(Transform3D(Basis.IDENTITY, foot), data)]]
static func _segment_y(l: float) -> BoxShape3D: var b := BoxShape3D.new(); b.size = Vector3(0.15, l, 0.15); return b

## Corner marks of the first cell, so that an empty hull can be found and built on.
func _show_marker(on: bool) -> void:
	if on and _marker == null:
		var k := preload("res://build/panel_kit.gd").new()
		for x in [0.0, 1.0]: for y in [0.0, 1.0]: for z in [0.0, 1.0]:
			var p := Vector3(x, y, z) * Defs.CELL; var s := Vector3(1 - 2 * x, 1 - 2 * y, 1 - 2 * z) * 0.2
			for a in 3: var d := Vector3.ZERO; d[a] = s[a]; var size := Vector3.ONE * 0.035; size[a] = 0.4; k.box(size, p + d, "l_power", 0.0)
		_marker = k.node(false); add_child(_marker)
	if _marker: _marker.visible = on
