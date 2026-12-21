extends "res://build/tool_base.gd"
## Plates. Finds the face you are looking at: open faces that touch what is already built come first, looking straight at a plate
## replaces it, an empty seabed starts a new base. Hold and drag for a row or a whole wall; in room mode drag out a closed box.
const T_JOINT := 6.0                              ## a wall in the middle of a floor is rarely what you want
const MAX_SPAN := 11
const ROOM_MAX := Vector3i(8, 3, 8)

var room := false
var _def: Dictionary
var _cycle := 0
var _top := NO                                    ## best face last tick; moving on to another one resets the cycle
var _floors := 1                                  ## room height
var _drag := {}                                   ## {s, key, swap} plate drag or {s, cell} room drag
var _plan: Array = []                             ## [key, state, reason] shown right now
var _sig := 0
var _s: Structure
var _mm := {}                                     ## "state orient" -> MultiMeshInstance3D

func start() -> void: _def = Registry.panel(id)
func stop() -> void:
	for n: Node in _mm.values(): n.queue_free()
	_mm.clear()
func back() -> bool:
	if _drag.is_empty(): return false
	_drag = {}; b._need_release = true
	return true

func _fits(axis: int) -> bool:
	match _def.get("orient", "any"):
		"wall": return axis != 1
		"floor": return axis == 1
	return true

func tick(aim: Dictionary, input: Dictionary, dt: float) -> void:
	if input.get("alt", false) and _def.get("orient", "any") == "any" and _drag.is_empty(): room = not room; _cycle = 0; Sfx.play("ui_click")
	if input.get("rotate", false):
		Sfx.play("ui_click")
		if room: _floors = _floors % ROOM_MAX.y + 1
		else: _cycle += 1
	if room: _tick_room(aim, input, dt)
	else: _tick_face(aim, input, dt)

# ------------------------------------------------------------------------------------------------- which face
## Every sensible face along the view, best first: [score, structure, key, swap].
func _candidates(aim: Dictionary) -> Array:
	var out := []; var h: Dictionary = aim.hit; var t_hit: float = h.get("t", INF); var aboard: Structure = Game.player.medium.structure if Game.player and "medium" in Game.player else null
	for s: Structure in Sim.structures.values():
		var a := s.to_local(aim.from); var d := s.xform.basis.inverse() * (aim.dir as Vector3); var found := {}; var here := -0.75 if s == aboard else 0.0
		if s.panels.is_empty():
			if s.kind == "sub":
				for e: Array in _crossed(a, d, minf(t_hit, b.REACH)):
					var c := Structure.face_cells(e[1])
					if c[0] == Vector3i.ZERO or c[1] == Vector3i.ZERO: out.append([e[0], s, e[1], false])
			continue
		for e: Array in _crossed(a, d, minf(t_hit + 0.02, b.REACH)):
			var k: Vector4i = e[1]
			if not _fits(k.w) or e[0] < 0.45 or s.panels.has(k): continue
			var j := _joints(s, k)
			if j == Vector2i.ZERO: continue
			# Look ahead for walls, down or up for floors; the middle of a face counts more than its rim.
			var q: Vector3 = (a + d * e[0] - Structure.face_center(k)) / 1.25; q[k.w] = 0.0; var rim := maxf(absf(q.x), maxf(absf(q.y), absf(q.z)))
			found[k] = e[0] + (T_JOINT if j.x == 0 else 0.0) - 0.15 * (j.x + j.y) + here + 3.0 * rim * rim + (maxf(0.0, absf(d.y) - 0.42) * 10.0 if k.w != 1 else 0.0)
		if not h.is_empty() and h.view and h.view.structure == s:
			var k: Vector4i = h.view.panel_of(h); var p: Panel3 = s.panels.get(k)
			if p:
				if _fits(k.w) and p.type != id: out.append([t_hit - (1.5 if p.type != "frame" else 3.0) + here, s, k, true])
				_around(s, k, s.to_local(h.position), s.xform.basis.inverse() * (h.normal as Vector3), t_hit + here, found)
		for k: Vector4i in found: out.append([found[k], s, k, false])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return out

## Grid faces a ray passes through: [distance, key].
static func _crossed(a: Vector3, d: Vector3, reach: float) -> Array:
	var out := []
	for ax in 3:
		if absf(d[ax]) < 1e-4: continue
		var lo := minf(a[ax], a[ax] + d[ax] * reach) / Defs.CELL; var hi := maxf(a[ax], a[ax] + d[ax] * reach) / Defs.CELL
		for i in range(ceili(lo), floori(hi) + 1):
			var t := (i * Defs.CELL - a[ax]) / d[ax]; var c := Structure.cell_of(a + d * t); c[ax] = i - 1
			out.append([t, Vector4i(c.x, c.y, c.z, ax)])
	return out

## The three other faces on each edge of k: [coplanar neighbour, one side, other side] per edge.
static func _edge_faces(k: Vector4i) -> Array:
	var out := []; var c := Vector3i(k.x, k.y, k.z); var n := Structure.axis_vec(k.w)
	for e: int in [(k.w + 1) % 3, (k.w + 2) % 3]:
		for sg: int in [1, -1]:
			var d := Structure.axis_vec(e) * sg; var flat := c + d
			out.append([Vector4i(flat.x, flat.y, flat.z, k.w), Structure.face_key(c + n, d), Structure.face_key(c, d), d])
	return out
## x = edges that would carry on or close something, y = edges that only meet the middle of a flat run.
static func _joints(s: Structure, k: Vector4i) -> Vector2i:
	var good := 0; var tee := 0
	for e: Array in _edge_faces(k):
		var flat: bool = s.panels.has(e[0]); var up: bool = s.panels.has(e[1]); var down: bool = s.panels.has(e[2])
		if up and down and not flat: tee += 1
		elif flat or up or down: good += 1
	return Vector2i(good, tee)

## Looking at a plate: offer the faces on its nearest edge.
func _around(s: Structure, k: Vector4i, p: Vector3, n: Vector3, t: float, found: Dictionary) -> void:
	var q := p - Structure.face_center(k); var best := -INF; var edge := []
	for e: Array in _edge_faces(k):
		var r := q.dot(Vector3(e[3]))
		if r > best: best = r; edge = e
	var side := 1 if n[k.w] > 0.0 else 2; var order: Array = [edge[side], edge[0], edge[3 - side]] if k.w == 1 else [edge[0], edge[side], edge[3 - side]]
	for i in 3:
		var f: Vector4i = order[i]
		if not _fits(f.w) or s.panels.has(f): continue
		var score := t + 0.3 + i * 0.25 + (1.0 if best < 0.55 else 0.0) + (T_JOINT if _joints(s, f).x == 0 else 0.0)
		if score < float(found.get(f, INF)): found[f] = score

## Storey of the grid that clears the seabed in this column.
static func _ground_level(s: Structure, x: int, z: int) -> int:
	var top := -INF
	for i in 3: for j in 3:
		var w := s.to_world(Vector3((x + i * 0.5) * Defs.CELL, 0, (z + j * 0.5) * Defs.CELL)); top = maxf(top, WorldGen.height(w.x, w.z) - w.y)
	return ceili((top + 0.12) / Defs.CELL)
static func _seabed(aim: Dictionary) -> bool: return not (aim.hit as Dictionary).is_empty() and aim.hit.view == null and ((aim.hit.collider as CollisionObject3D).collision_layer & Defs.L_TERRAIN) != 0

# ------------------------------------------------------------------------------------------------- single plates and rows
func _tick_face(aim: Dictionary, input: Dictionary, dt: float) -> void:
	var held: bool = input.get("primary", false)
	if not _drag.is_empty():
		var s: Structure = _drag.s
		if not held: _commit_drag(); return
		_show(s, _judge(s, _span(s, aim), _drag.swap)); _tell_many(["Release to build", key("secondary", "Stop")]); return
	var list := _candidates(aim); var pick: Array = []
	if not list.is_empty():
		if list[0][2] != _top: _top = list[0][2]; _cycle = 0
		pick = list[posmod(_cycle, list.size())]
	elif _seabed(aim):
		var s := Sim.base; var c := Structure.cell_of(s.to_local(aim.hit.position)); c.y = _ground_level(s, c.x, c.z)
		if _top != Vector4i(c.x, 9999, c.z, 1): _top = Vector4i(c.x, 9999, c.z, 1); _cycle = 0
		pick = [0.0, s, Vector4i(c.x, c.y - 1 + posmod(_cycle, 3), c.z, 1), false]
		if not _fits(1): _hide(); b.show_hint(BAD, "Start with a floor.", _def.cost, []); return
	if pick.is_empty():
		_hide(); _top = NO; b._held = 0.0
		b.show_hint(BAD, "Aim at the seabed or at a plate.", _def.cost, _keys()); return
	var s: Structure = pick[1]; var swap: bool = pick[3]
	_show(s, _judge(s, [pick[2]], swap))
	var state: int = _plan[0][1]; var why: String = _plan[0][2]; var lines := _keys(list.size() > 1 or _seabed(aim))
	var old: Panel3 = s.panels.get(pick[2])
	if swap and old: lines.push_front("Replaces %s" % String(old.def.name).to_lower())
	if state == OK: why = _comment(s, pick[2])
	b.show_hint(state, why, _def.cost, lines)
	if state == WARN:
		if b.confirm(input, dt): _build(s, _plan); _sig = 0
	elif held and state == OK: _build(s, _plan); _drag = {"s": s, "key": pick[2], "swap": swap}; _sig = 0
	elif input.get("just", false): Sfx.play("ui_error")

func _keys(more := false) -> Array:
	var l: Array = [key("primary", "Build, drag for a row")]
	if more: l.append(key("rotate", "Other face"))
	if _def.get("orient", "any") == "any": l.append(key("alt_interact", "Whole room"))
	return l

## Something worth knowing about a face that is fine to build on.
func _comment(s: Structure, k: Vector4i) -> String:
	if id != "moonpool": return ""
	var c: Compartment = s.cell_comp.get(Structure.face_cells(k)[1])
	return "" if c == null else "The air in %s holds the water down." % c.name

## All faces of the rectangle between the first plate and the one under the crosshair, in its plane.
func _span(s: Structure, aim: Dictionary) -> Array:
	var k0: Vector4i = _drag.key; var a := s.to_local(aim.from); var d := s.xform.basis.inverse() * (aim.dir as Vector3); var c := Structure.face_center(k0)
	var p := c
	if absf(d[k0.w]) > 0.02:
		var t := (c[k0.w] - a[k0.w]) / d[k0.w]; p = a + d * (t if t > 0.0 else 30.0)
	else: p = a + d * a.distance_to(c)
	var to := Structure.cell_of(p); var u := (k0.w + 1) % 3; var v := (k0.w + 2) % 3; var out := []
	var o := Vector3i(k0.x, k0.y, k0.z)
	for i in 3: to[i] = clampi(to[i], o[i] - MAX_SPAN, o[i] + MAX_SPAN)
	for i in absi(to[u] - o[u]) + 1: for j in absi(to[v] - o[v]) + 1:
		var q := o; q[u] += i * signi(to[u] - o[u]); q[v] += j * signi(to[v] - o[v]); var k := Vector4i(q.x, q.y, q.z, k0.w); var p2: Panel3 = s.panels.get(k)
		if p2 == null if not _drag.swap else (p2 != null and p2.type != id): out.append(k)
	return out

func _commit_drag() -> void:
	var s: Structure = _drag.s; _drag = {}
	if not _plan.is_empty(): _build(s, _plan)
	_sig = 0

func _tell_many(lines: Array) -> void:
	var good := 0; var bad := ""; var state := OK
	for e: Array in _plan:
		if e[1] != BAD: good += 1
		elif bad == "": bad = e[2]
	if bad != "": state = WARN if good > 0 else BAD
	b.show_hint(state, bad, b.times(_def.cost, good), lines, good)

# ------------------------------------------------------------------------------------------------- checks
## [key, state, reason] for each face. Runs out of parts in order, so a long row builds as far as the pockets go.
func _judge(s: Structure, keys: Array, swap: bool) -> Array:
	var sg := hash([s.uid, keys, swap, s.panels.size(), _stock(), int(Sim.time * 4.0)])
	if sg == _sig: return _plan
	_sig = sg
	var out := []; var used := {}
	for k: Vector4i in keys:
		var r := _check(s, k, swap)
		if r[0] != BAD:
			b.merge(used, _def.cost)
			if not b.can_pay(used): r = [BAD, b.missing(used)]
		out.append([k, r[0], r[1]])
	return out
func _stock() -> int:
	var n := 0
	if b._pockets():
		for i: String in _def.cost: n = n * 1000 + b._pockets().count(i)
	return n

func _check(s: Structure, k: Vector4i, swap: bool) -> Array:
	var xf := s.xform * StructureView.face_xf(k)
	if s.kind == "base":
		var c := Structure.face_center(k); var w := s.to_world(c); var g := WorldGen.height(w.x, w.z)
		if w.y > -1.5: return [BAD, "Too close to the surface."]
		if k.w == 1 and g > w.y + 0.1 or k.w != 1 and g > w.y - 0.55: return [BAD, "The seabed is in the way."]
	var hit: Node = b.occupant(xf, Vector3(2.2, 2.2, 0.09), Defs.L_PLAYER | Defs.L_CREATURE)
	if hit == null and Game.player is CollisionObject3D and not Game.creative and _near_player(xf): hit = Game.player
	if hit: return [BAD, "You are in the way." if hit == Game.player else "Something alive is in the way."]
	hit = b.occupant(xf, Vector3(2.2, 2.2, 0.06), Defs.L_DEVICE)
	if hit and not swap: return [BAD, "%s is in the way." % hit.device.display_name() if "device" in hit and hit.device else "A machine is in the way."]
	if swap:
		var on := riders(s, k)
		if not on.is_empty() and not id.begins_with("hull") and not (Art.form(id) == "door" and String(on[0].def.get("script", "")).ends_with("/dock.gd")): return [BAD, "Take the %s off it first." % on[0].display_name().to_lower()]
		if not _def.get("seals", true) or _def.get("always_open", false):
			var risk := flood_risk(s, k, id == "moonpool")
			if risk != "": return [WARN, risk]
	if id == "moonpool":
		var c := Structure.face_center(k); var w := s.to_world(c); var gap := w.y - WorldGen.height(w.x, w.z)
		if s.kind == "base" and gap < 1.15 and not s.cell_comp.has(Vector3i(k.x, k.y, k.z)): return [WARN, "Only %.1f m of water under it. Tight for a diver." % gap]
	return [OK, ""]
func _near_player(xf: Transform3D) -> bool:       ## the query ignores the diver's own body in some states: measure instead
	var p := xf.affine_inverse() * (Game.player.global_position + Vector3(0, 0.6, 0))
	return absf(p.x) < 1.35 and absf(p.y) < 1.5 and absf(p.z) < 0.26

# ------------------------------------------------------------------------------------------------- doing it
func _build(s: Structure, plan: Array) -> void:
	var n := 0; var xfs := []; var at := Vector3.ZERO; var rooms := s.compartments.size()
	for e: Array in plan:
		if e[1] == BAD or not b.pay(_def.cost): continue
		var k: Vector4i = e[0]; var old: Panel3 = s.panels.get(k)
		if old: b.give(b.panel_value(s, k)); b.loose.erase(b.frame_id(s, k))
		s.set_panel(k, id); xfs.append(StructureView.face_xf(k)); at = s.to_world(Structure.face_center(k)); n += 1
	if n == 0: Sfx.play("ui_error"); return
	b.built("panel", id, s, at)
	b.flash(s, Art.mesh("ghost/%s/%s" % [id, "floor" if (plan[0][0] as Vector4i).w == 1 else "wall"]), xfs)
	if s._dirty_rooms and s.body and not Sim.running: s.rebuild_compartments()
	b.watch_rooms(s, rooms)

# ------------------------------------------------------------------------------------------------- rooms
func _tick_room(aim: Dictionary, input: Dictionary, dt: float) -> void:
	var held: bool = input.get("primary", false); var s: Structure; var c0: Vector3i; var c1: Vector3i
	if _drag.is_empty():
		var st := _room_start(aim)
		if st.is_empty(): _hide(); b.show_hint(BAD, "Aim at the seabed or at a hull.", {}, _room_keys(), 0, "Room, " + b.title().to_lower()); return
		s = st[0]; c0 = st[1]; c1 = c0
		if held: _drag = {"s": s, "cell": c0, "to": c0}
	else:
		s = _drag.s; c0 = _drag.cell; c1 = _room_end(s, aim, c0); _drag.to = c1
	var lo := c0.min(c1); var hi := c0.max(c1); hi.y = lo.y + _floors - 1; var keys := _shell(s, lo, hi)
	var plan := []; var bad := ""; var cost: Dictionary = b.times(_def.cost, keys.size())
	var sg := hash([s.uid, lo, hi, s.panels.size(), _stock(), int(Sim.time * 3.0)])
	if sg == _sig: plan = _plan
	else:
		_sig = sg
		for k: Vector4i in keys: var r := _check(s, k, false); plan.append([k, r[0], r[1]])
		if not b.can_pay(cost):
			for e: Array in plan: e[1] = BAD; e[2] = b.missing(cost)
	for e: Array in plan:
		if e[1] == BAD and bad == "": bad = e[2]
	_show(s, plan)
	var size := hi - lo + Vector3i.ONE; var name_ := "Room %d x %d x %d, %s" % [size.x, size.z, size.y, b.title().to_lower()]
	if keys.is_empty(): bad = "Already closed on every side."
	b.show_hint(BAD if bad != "" else OK, bad, cost, ["%d plates, %d m³" % [keys.size(), int(size.x * size.y * size.z * Defs.CELL_VOL)]] + _room_keys(), keys.size(), name_)
	if not _drag.is_empty() and not held:
		_drag = {}
		if bad == "": _build(s, plan)
		else: Sfx.play("ui_error")
		_sig = 0

func _room_keys() -> Array: return [key("primary", "Hold and drag out the floor"), key("rotate", "Height %d" % _floors), key("alt_interact", "Single plates")]

func _room_start(aim: Dictionary) -> Array:
	var h: Dictionary = aim.hit
	if h.is_empty():                                             # in open water: the first free cell next to something built
		for s: Structure in Sim.structures.values():
			var a := s.to_local(aim.from); var d := s.xform.basis.inverse() * (aim.dir as Vector3)
			if s.panels.is_empty() and s.kind == "sub":
				if Structure.cell_of(a + d * 3.0).length_squared() < 7: return [s, Vector3i.ZERO]
				continue
			for i in range(3, int(b.REACH * 2.0)):
				var c := Structure.cell_of(a + d * i * 0.5)
				if s.cell_comp.has(c): break
				for q in Structure.DIRS:
					if s.panels.has(Structure.face_key(c, q)): return [s, c]
		return []
	if h.view == null:
		if not _seabed(aim): return []
		var s := Sim.base; var c := Structure.cell_of(s.to_local(h.position)); c.y = _ground_level(s, c.x, c.z)
		return [s, c]
	var s: Structure = h.view.structure; var k: Vector4i = h.view.panel_of(h)
	if k == NO: return []
	var cells := Structure.face_cells(k); var n: Vector3 = s.xform.basis.inverse() * (h.normal as Vector3); var near := cells[1] if n[k.w] > 0.0 else cells[0]; var far := cells[0] if n[k.w] > 0.0 else cells[1]
	return [s, far if s.cell_comp.has(near) else near]            # from inside, the new room goes behind the wall

func _room_end(s: Structure, aim: Dictionary, c0: Vector3i) -> Vector3i:
	var a := s.to_local(aim.from); var d := s.xform.basis.inverse() * (aim.dir as Vector3); var p := Vector3.ZERO; var y := c0.y * Defs.CELL
	if absf(d.y) > 0.04 and (y - a.y) / d.y > 0.0: p = a + d * minf((y - a.y) / d.y, 40.0)
	else:
		var flat := Vector3(d.x, 0, d.z).normalized(); p = a + flat * (Vector2(a.x, a.z).distance_to(Vector2(c0.x + 0.5, c0.z + 0.5) * Defs.CELL) + 2.0 * Defs.CELL * d.y + 0.01)
	var c := Structure.cell_of(p); c.y = c0.y
	for i: int in [0, 2]: c[i] = clampi(c[i], c0[i] - ROOM_MAX[i] + 1, c0[i] + ROOM_MAX[i] - 1)
	return c

static func _shell(s: Structure, lo: Vector3i, hi: Vector3i) -> Array:
	var out := []
	for x in range(lo.x, hi.x + 1): for y in range(lo.y, hi.y + 1): for z in range(lo.z, hi.z + 1):
		for d in Structure.DIRS:
			var q := Vector3i(x, y, z) + d
			if q.x < lo.x or q.y < lo.y or q.z < lo.z or q.x > hi.x or q.y > hi.y or q.z > hi.z:
				var k := Structure.face_key(Vector3i(x, y, z), d)
				if not s.panels.has(k): out.append(k)
	return out

# ------------------------------------------------------------------------------------------------- preview
func _hide() -> void:
	_plan = []; _sig = 0
	for n: MultiMeshInstance3D in _mm.values(): n.visible = false

func _show(s: Structure, plan: Array) -> void:
	_plan = plan; _s = s; var lists := {}
	for e: Array in plan:
		var g := "%d %s" % [e[1], "floor" if (e[0] as Vector4i).w == 1 else "wall"]
		if not lists.has(g): lists[g] = []
		lists[g].append(e[0])
	for g: String in _mm:
		if not lists.has(g): _mm[g].visible = false
	for g: String in lists:
		if not _mm.has(g):
			var n := MultiMeshInstance3D.new(); n.multimesh = MultiMesh.new(); n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			n.multimesh.mesh = Art.mesh("ghost/%s/%s" % [id, g.get_slice(" ", 1)]); n.material_override = b.ghost(int(g.get_slice(" ", 0))); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.extra_cull_margin = 40.0; b.add_child(n); _mm[g] = n
		var m: MultiMeshInstance3D = _mm[g]; var l: Array = lists[g]
		m.visible = true; m.global_transform = s.body.global_transform if s.body is Node3D and s.body.is_inside_tree() else s.xform
		if m.multimesh.instance_count != l.size(): m.multimesh.instance_count = l.size()
		for i in l.size(): m.multimesh.set_instance_transform(i, StructureView.face_xf(l[i]))
