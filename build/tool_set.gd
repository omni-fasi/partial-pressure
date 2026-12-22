extends "res://build/tool_base.gd"
## Ready-made rooms. The ghost shows the whole room with its machines, clicks onto the base, turns its door to it by itself, and only
## offers turnings that fit. Hold to place; the room then builds itself (Sets.step, driven by the builder).
const LAG := 14.0                                ## how fast the ghost follows, 1/s
const SETTLE := 0.12                             ## s on one spot before its cables are worked out
const SCAN := 0.4                                ## s between looks at a spot that did not change

var _plan: Dictionary
var _model: Node3D
var _state := -1
var _middle := Vector3.ZERO                      ## of the room, in set space: it turns around this
var _shown := Transform3D.IDENTITY               ## where the ghost is on its way to the spot
var _fresh := true                               ## it was hidden: appear in place
var _want := -1                                  ## turning the player asked for, -1 = the best one
var _turn := 0                                   ## turning on show
var _dock := Vector3i.ZERO                       ## side the base is on, zero on open ground
var _sig := 0
var _age := 0.0
var _still := 0.0
var _opts: Array = []                            ## per turning {at, why, survey}
var _bill := {}                                  ## what it costs here, once worked out
var _quote: Sets.Quote

func start() -> void:
	_plan = Sets.plan(id); _middle = (_plan.lo + _plan.hi) * 0.5
	_model = Node3D.new(); _model.visible = false; b.add_child(_model); var lists := {}
	for e: Array in _plan.parts:
		if e[0] == "panel":
			var g := "ghost/%s/%s" % [e[2], "floor" if (e[1] as Vector4i).w == 1 else "wall"]
			if not lists.has(g): lists[g] = []
			lists[g].append(StructureView.face_xf(e[1]))
		elif e[0] == "device": var v := Visuals.create(e[2]); v.transform = e[3]; _model.add_child(v); _strip(v)
	for g: String in lists:
		var n := MultiMeshInstance3D.new(); n.multimesh = MultiMesh.new(); n.multimesh.transform_format = MultiMesh.TRANSFORM_3D; n.multimesh.mesh = Art.mesh(g); n.multimesh.instance_count = lists[g].size()
		for i in lists[g].size(): n.multimesh.set_instance_transform(i, lists[g][i])
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _model.add_child(n)
	var k := MeshKit.new()                         # an arrow on the ground: this is the way in
	for sx: float in [-1.0, 1.0]: k.box(Vector3(0.12, 0.04, 0.62), Vector3(1.25 + sx * 0.2, 0.12, 3.12), "black", 0.01, Vector3(0, sx * 45.0, 0))
	_model.add_child(k.node(false))

func stop() -> void:
	if _model: _model.queue_free(); _model = null
func _strip(n: Node) -> void:                      ## a ghost has no lights, no shadows, no sound
	if n is Light3D: (n as Light3D).visible = false
	elif n is GPUParticles3D: (n as GPUParticles3D).emitting = false; (n as GPUParticles3D).visible = false
	elif n is GeometryInstance3D: (n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _strip(c)
func _paint(n: Node, m: Material) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).material_override = m
	for c in n.get_children(): _paint(c, m)

func _keys() -> Array: return [key("primary", "Hold to build"), key("rotate", "Turn"), key("secondary", "Put away")]

# ------------------------------------------------------------------------------------------------- every tick
func tick(aim: Dictionary, input: Dictionary, dt: float) -> void:
	var s := Sim.base; var spot := _spot(s, aim)
	if spot.is_empty() or spot.has("why"):
		_model.visible = false; _fresh = true; _sig = 0; b._held = 0.0
		b.show_hint(BAD, spot.get("why", "Aim at the seabed or at the base."), _plan.cost, _keys()); return
	if spot.dock != _dock: _dock = spot.dock; _want = -1
	_age += dt; _still += dt
	var sg := hash([spot, s.panels.size(), s.devices.size(), s.lines.size(), b.jobs.size()])
	if sg != _sig or _age > SCAN:
		if sg != _sig: _still = 0.0; _bill = {}; _quote = null
		_sig = sg; _age = 0.0; _opts = _options(s, spot)
	if input.get("rotate", false): _next(spot)
	var t := _pick(spot)
	if t != _turn: _turn = t; _still = 0.0; _bill = {}; _quote = null; b._held = 0.0
	var o: Dictionary = _opts[_turn]; var why: String = o.why
	if why == "": why = _in_the_way(s, o.survey.cells)
	if why == "" and _bill.is_empty() and _still >= SETTLE:
		if _quote == null: _quote = Sets.quote(s, id, o.at, _turn)
		elif _quote.advance(1500): _bill = _quote.res; _quote = null
	var cost: Dictionary = {}
	if why == "": cost = _bill.get("cost", _plan.cost); why = _short(cost)
	_pose(s, o.at, dt, BAD if why != "" else OK)
	b.show_hint(BAD if why != "" else OK, why, cost if not cost.is_empty() else _plan.cost, (_lines(s, o) if o.why == "" else []) + _keys())
	if why != "":
		b._held = 0.0
		if input.get("just", false): Sfx.play("ui_error")
	elif not _bill.is_empty() and b.confirm(input, dt): _put(s, o.at)

func _put(s: Structure, at: Vector3i) -> void:
	_bill = Sets.bill(s, id, at, _turn); var job := Sets.begin(s, id, at, _turn)           # the same bill: begin() reads it back
	if job.is_empty() or not _pay(_bill.cost): Sfx.play("ui_error"); _bill = {}; return
	for k: Vector4i in _bill.swap: b.give(b.panel_value(s, k)); b.loose.erase(b.frame_id(s, k))
	b.add_job(job); Sfx.play("frame_down", s.to_world(Structure.cell_center(at))); _want = -1; _sig = 0

# ------------------------------------------------------------------------------------------------- where
## {cell, dock (side the base is on, or zero), face (way the door looks by itself), ground} or {why}.
func _spot(s: Structure, aim: Dictionary) -> Dictionary:
	if s == null: return {}
	var h: Dictionary = aim.hit; var look: Vector3 = s.xform.basis.inverse() * (aim.dir as Vector3)
	var face := Vector3i(0, 0, -int(signf(look.z))) if absf(look.z) >= absf(look.x) else Vector3i(-int(signf(look.x)), 0, 0)
	if face == Vector3i.ZERO: face = Vector3i(0, 0, 1)
	if h.is_empty():                                 # open water: the first free cell next to a room
		var a := s.to_local(aim.from)
		for i in range(2, int(b.REACH * 2.0) + 1):
			var c := Structure.cell_of(a + look * i * 0.5)
			if s.cell_comp.has(c): return {}
			for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				if s.cell_comp.has(c + d): return {"cell": c, "dock": d, "face": d, "ground": false}
		return {}
	if h.view == null:
		if ((h.collider as CollisionObject3D).collision_layer & Defs.L_TERRAIN) == 0: return {}
		var c := Structure.cell_of(s.to_local(h.position)); c.y = _ground(s, c.x, c.z)
		for up: int in [0, 1, 2, -1]:                  # beside the base it takes the base's floor level and clicks on
			for d: Vector3i in [face, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var q := c + Vector3i(0, up, 0)
				if s.cell_comp.has(q + d) and not s.cell_comp.has(q): return {"cell": q, "dock": d, "face": d, "ground": false}
		return {"cell": c, "dock": Vector3i.ZERO, "face": face, "ground": true}
	if h.view.structure != s: return {"why": "Goes on the base, not on a boat."}
	var k: Vector4i = h.view.panel_of(h)
	if k == NO: return {}
	var cells := Structure.face_cells(k); var n: Vector3 = s.xform.basis.inverse() * (h.normal as Vector3); var i := 1 if n[k.w] > 0.0 else 0
	if s.cell_comp.has(cells[i]): i = 1 - i            # from inside, the room goes behind the wall
	var to := cells[1 - i] - cells[i]
	return {"cell": cells[i], "dock": to, "face": to if to.y == 0 else face, "ground": false}
func _ground(s: Structure, x: int, z: int) -> int:
	var top := -INF
	for i in 3: for j in 3: var w := s.to_world(Vector3((x + i * 0.5) * Defs.CELL, 0, (z + j * 0.5) * Defs.CELL)); top = maxf(top, WorldGen.height(w.x, w.z) - w.y)
	return ceili((top + 0.12) / Defs.CELL)

## Turning in which the door looks this way.
static func _towards(d: Vector3i) -> int: return {Vector3i(0, 0, 1): 0, Vector3i(1, 0, 0): 1, Vector3i(0, 0, -1): 2, Vector3i(-1, 0, 0): 3}[d]
## For each quarter turn the first way to lay the room on the spot: door cell there, else one of its other cells.
func _options(s: Structure, spot: Dictionary) -> Array:
	var out := []
	for t in 4:
		var best := {}
		for c: Vector3i in _plan.cells:
			var at: Vector3i = spot.cell - Sets.turned(c, Vector3i.ZERO, t)
			if spot.ground:
				var y := at.y
				for q: Vector3i in _plan.cells: var w := Sets.turned(q, at, t); y = maxi(y, _ground(s, w.x, w.z))
				at.y = y
			var v := Sets.survey(s, id, at, t)
			if best.is_empty() or v.why == "": best = {"at": at, "why": v.why, "survey": v}
			if v.why == "": break
		out.append(best)
	return out
func _pick(spot: Dictionary) -> int:
	if _want >= 0 and _opts[_want].why == "": return _want
	var first := _towards(spot.face)
	for i: int in [0, 1, 3, 2]: if _opts[(first + i) % 4].why == "": return (first + i) % 4
	return _want if _want >= 0 else first
## The next turning that fits. When none does, simply the next one, so that its reason can be read.
func _next(spot: Dictionary) -> void:
	var now := _pick(spot); var some := _opts.any(func(o: Dictionary) -> bool: return o.why == "")
	for i in [1, 2, 3]:
		if not some or _opts[(now + i) % 4].why == "": _want = (now + i) % 4; Sfx.play("ui_click"); return
	Sfx.play("ui_error"); Events.toast.emit("It only fits this way round here.", "info")

# ------------------------------------------------------------------------------------------------- is it allowed
## Rocks, wrecks, crates, the diver. Kelp is no obstacle: it goes when something is built on it.
func _in_the_way(s: Structure, cells: Array) -> String:
	var q := PhysicsShapeQueryParameters3D.new(); var box := BoxShape3D.new(); box.size = Vector3(2.2, 1.5, 2.2); q.shape = box
	q.collision_mask = Defs.L_PLAYER | Defs.L_RESOURCE | Defs.L_DEVICE | Defs.L_TERRAIN; var space: PhysicsDirectSpaceState3D = b.get_world_3d().direct_space_state
	for c: Vector3i in cells:
		if Game.player and Structure.cell_of(s.to_local(Game.player.global_position + Vector3(0, 0.6, 0))) == c: return "You are in the way."
		q.transform = s.xform * Transform3D(Basis.IDENTITY, Structure.cell_center(c) + Vector3(0, 0.4, 0))
		for r in space.intersect_shape(q, 8):
			var who: Object = r.collider
			if who == Game.player: return "You are in the way."
			if "flora" in who: continue
			if (who as CollisionObject3D).collision_layer & Defs.L_RESOURCE: return "Clear the rock first."
			return "Something is in the way."
	return ""

func _purse() -> Array: return Stores.near(Game.player.global_position) if Game.player else []
func _short(cost: Dictionary) -> String:
	if Game.creative: return ""
	var m := Stores.missing(b._pockets(), _purse(), cost); var words := []
	for i: String in m: if words.size() < 4: words.append("%d more %s" % [m[i], Registry.item_name(i).to_lower()])
	return "" if m.is_empty() else "Need " + ", ".join(words) + (" and %d other things." % (m.size() - 4) if m.size() > 5 else (" and 1 other thing." if m.size() == 5 else "."))
func _pay(cost: Dictionary) -> bool: return Game.creative or Stores.pay(b._pockets(), _purse(), cost)

## What the spot means, in at most four lines.
func _lines(s: Structure, o: Dictionary) -> Array:
	var out := ["Door opens into the base." if o.survey.door == "base" else "Door opens into the sea."]; var joins := []
	for e: Array in _bill.get("hooks", []): joins.append("cable" if e[1] == "power" else "oxygen pipe")
	if not joins.is_empty(): out.append("Joins the base by " + " and ".join(joins) + ".")
	for k: Vector4i in o.survey.swap:
		if (s.panels[k] as Panel3).type.begins_with("window"): out.append("The window there makes way for the door.")
	out.append("Comes dry, with good air in it.")
	return out

# ------------------------------------------------------------------------------------------------- the ghost
func _pose(s: Structure, at: Vector3i, dt: float, state: int) -> void:
	var to := s.xform * Sets.frame(at, _turn) * Transform3D(Basis.IDENTITY, _middle)
	_shown = to if _fresh or _shown.origin.distance_to(to.origin) > 12.0 else _shown.interpolate_with(to, 1.0 - exp(-LAG * dt)); _fresh = false
	_model.visible = true; _model.global_transform = _shown * Transform3D(Basis.IDENTITY, -_middle)
	if state != _state: _state = state; _paint(_model, b.ghost(state))
