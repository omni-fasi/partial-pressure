extends "res://build/tool_base.gd"
## Pipes and cables. Click a port (or an existing run for a tee), walk, click the other end: the way is found by itself. Clicking a surface
## in between pins the run there. Ports of the chosen type light up around the player.
const Router := preload("res://build/line_router.gd")
const SLICE := 2500                               ## microseconds per tick for the way finder
const SEE := 16.0                                 ## ports further away are not marked

var _from := {}                                   ## {s, end, pos, dir} of the first click
var _pts := PackedVector3Array()                  ## finished part of the run
var _corner := Vector3.ZERO                       ## where the next stretch starts
var _marks: MultiMeshInstance3D
var _halo: MeshInstance3D
var _run: MeshInstance3D
var _ports: Array = []                            ## [structure, device, port, position, direction]
var _scan := 0.0
var _goal := Vector3.INF
var _goal_end := {}
var _busy := false                                ## the router is still at it
var _way := PackedVector3Array()
var _way_len := 0.0
var _block := ""
var _router := Router.new()
var _r := 0.03
var _own: ShaderMaterial

func start() -> void:
	_r = LineArt.radius(id, tier)
	var col := LineArt.color(id).lightened(0.2)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.no_depth_test = true; m.render_priority = 22; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_is_srgb = true
	var k := MeshKit.new(); k.ring(0.07, 0.014, Vector3.ZERO, m, Vector3.ZERO, 24, 6).sphere(0.03, Vector3.ZERO, m, 10)
	_marks = MultiMeshInstance3D.new(); _marks.multimesh = MultiMesh.new(); _marks.multimesh.transform_format = MultiMesh.TRANSFORM_3D; _marks.multimesh.use_colors = true; _marks.multimesh.mesh = k.mesh(); _marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _marks.extra_cull_margin = 60.0; b.add_child(_marks)
	var hm := StandardMaterial3D.new(); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hm.albedo_color = Color(col, 0.55); hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.no_depth_test = true; hm.render_priority = 23
	var hk := MeshKit.new(); hk.sphere(0.085, Vector3.ZERO, hm, 14); _halo = hk.node(false); _halo.visible = false; b.add_child(_halo)
	_run = MeshInstance3D.new(); _run.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.add_child(_run)

func stop() -> void:
	for n: Node in [_marks, _halo, _run]:
		if n: n.queue_free()
	_marks = null; _halo = null; _run = null

func back() -> bool:
	if _from.is_empty(): return false
	_busy = false; _goal = Vector3.INF; _way = PackedVector3Array(); _way_len = 0.0; _block = ""; _run.mesh = null
	if _pts.size() > 0: _pts = PackedVector3Array(); _corner = _from.pos
	else: _from = {}
	return true

# ------------------------------------------------------------------------------------------------- tick
func tick(aim: Dictionary, input: Dictionary, dt: float) -> void:
	_scan -= dt
	if _scan <= 0.0: _scan = 0.25; _find_ports(aim.from)
	if not _from.is_empty() and not _still_there(): _from = {}; _busy = false; _pts = PackedVector3Array(); _run.mesh = null
	var t := _target(aim); _halo.visible = t.has("end")
	if t.has("end"): _halo.global_position = (t.s as Structure).to_world(t.pos)
	if _from.is_empty(): _first(t, input)
	else: _second(t, input)

func _still_there() -> bool:
	var s: Structure = _from.s
	if not Sim.structures.has(s.uid): return false
	return s.devices.has(_from.end.dev) if _from.end.has("dev") else s.lines.has(_from.end.line)

func _first(t: Dictionary, input: Dictionary) -> void:
	var what := "port" if not LineArt.is_pipe(id) else "port or a pipe"
	if t.has("end"):
		b.show_hint(OK, "", _price(1.0), [_name_of(t), _contents(t), "" if Game.creative else "Costs this per metre", key("primary", "Start here")].filter(func(x: String) -> bool: return x != ""), 1)
		b.hint.cost = "" if Game.creative else "%s per metre" % b.hint.cost
		if input.get("just", false): _from = t; _corner = t.pos; _pts = PackedVector3Array(); _goal = Vector3.INF; _busy = false; _block = ""; Sfx.play("ui_click")
	else:
		b.show_hint(BAD, "Click a %s to start." % what if not _ports.is_empty() else "No %s ports near. Build a machine first." % id, {}, [key("secondary", "Put away")])
		if input.get("just", false): Sfx.play("ui_error")

func _second(t: Dictionary, input: Dictionary) -> void:
	var s: Structure = _from.s
	if t.is_empty(): _draw(s, BAD); b.show_hint(BAD, "Aim at a port or a surface.", _price(_len()), _keys(false)); return
	if t.s != s: _draw(s, BAD); b.show_hint(BAD, "Lines cannot cross from one hull to another.", _price(_len()), _keys(false)); return
	var done: bool = t.has("end"); var to: Vector3 = t.pos
	var clicked: bool = input.get("just", false)
	for pass_ in 2:                                             # a click waits for the answer to exactly this spot
		if not _busy and (to.distance_to(_goal) > (0.01 if done or clicked else 0.09) or _goal_end != t.get("end", {})):
			_goal = to; _goal_end = t.get("end", {}); _busy = true
			_router.begin(s, _corner, _from.dir if _pts.is_empty() else Vector3.ZERO, to, t.get("dir", Vector3.ZERO), _r)
		if _busy and _router.advance(1 << 60 if clicked else SLICE): _busy = false; _way = _router.points; _way_len = _router.length; _block = _router.blocked; _mesh()
		if not clicked: break
	var cost := _price(_len()); var state := OK; var why := ""
	if done and _same(t.end, _from.end): state = BAD; why = "That is where it starts."
	elif _block != "": state = BAD; why = _block
	elif not b.can_pay(cost): state = BAD; why = b.missing(cost)
	_draw(s, state)
	var lines: Array = _keys(done); lines.push_front("%.1f m" % _len())
	if done:
		lines.push_front(_name_of(t))
		var a := _net_of(_from); var c := _net_of(t)
		if a and a == c: lines.push_front("Already connected.")
		elif a and c and (id == "gas") and a.mix.total() > 0.5 and c.mix.total() > 0.5: lines.push_front("Joins %s with %s." % [_gas(a), _gas(c)])
	b.show_hint(state, why, cost, lines)
	if not clicked: return
	if state == BAD and (done or _block != ""): Sfx.play("ui_error"); return
	if done: _finish(s, t)
	else:                                                       # pin the run here
		if _pts.is_empty(): _pts = _way.duplicate()
		else: _pts.append_array(_way.slice(1))
		_corner = to; _goal = Vector3.INF; Sfx.play("ui_click")

func _keys(done: bool) -> Array: return [key("primary", "Connect" if done else "Pin it here"), key("secondary", "Step back")]
func _len() -> float:
	var l := _way_len
	for i in range(1, _pts.size()): l += _pts[i].distance_to(_pts[i - 1])
	return l
func _price(l: float) -> Dictionary: return LineArt.cost(id, tier, l)
static func _same(a: Dictionary, c: Dictionary) -> bool: return a == c

func _all() -> PackedVector3Array:
	if _pts.is_empty(): return _way
	var p := _pts.duplicate(); p.append_array(_way.slice(1)); return p

func _finish(s: Structure, t: Dictionary) -> void:
	var pts := Router._tidy(_all()); var cost := _price(_len())
	if not b.pay(cost): Sfx.play("ui_error"); return
	s.add_line(id, tier, _from.end, t.end, pts)
	b.built("line", id, s, s.to_world(t.pos))
	_from = {}; _pts = PackedVector3Array(); _way = PackedVector3Array(); _way_len = 0.0; _run.mesh = null; _scan = 0.0; _goal = Vector3.INF

# ------------------------------------------------------------------------------------------------- what is under the crosshair
## {s, end, pos, dir} on a port or a run, {s, pos} on a surface, {} on nothing. Positions are in structure space.
func _target(aim: Dictionary) -> Dictionary:
	var from: Vector3 = aim.from; var dir: Vector3 = aim.dir; var h: Dictionary = b.ray(from, dir, Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE); var wall: float = h.get("t", b.REACH); var best := {}; var score := INF
	var on: Device = h.collider.device if not h.is_empty() and h.collider is DeviceNode else null
	for e: Array in _ports:
		var s: Structure = e[0]; var w := s.to_world(e[3]) - from; var t := w.dot(dir)
		if t < 0.2 or t > b.REACH: continue
		var off := (w - dir * t).length()
		if e[1] == on:                                            # pointing at the machine picks its closest port
			var gap := s.to_world(e[3]).distance_to(h.position)
			if gap < 1.3 and 0.35 + gap * 0.1 < score: score = 0.35 + gap * 0.1; best = {"s": s, "end": {"dev": e[1].uid, "port": e[2]}, "pos": e[3], "dir": e[4]}
		if t > wall + 0.45 or off > 0.10 + 0.035 * t: continue
		if off / t < score: score = off / t; best = {"s": s, "end": {"dev": e[1].uid, "port": e[2]}, "pos": e[3], "dir": e[4]}
	if score < 0.35: return best
	var tee := _tee(from, dir, minf(wall + 0.12, b.REACH))
	if not tee.is_empty(): return tee
	if not best.is_empty(): return best
	if h.is_empty(): return {}
	var s: Structure = StructureView.of(h.collider).structure if StructureView.of(h.collider) else Sim.base
	var n: Vector3 = s.xform.basis.inverse() * (h.normal as Vector3); var p := s.to_local(h.position) + n * maxf(_r + 0.02, 0.05)
	if absf(n.x) < 0.7: p.x = snappedf(p.x, 0.125)
	if absf(n.y) < 0.7: p.y = snappedf(p.y, 0.125)
	if absf(n.z) < 0.7: p.z = snappedf(p.z, 0.125)
	return {"s": s, "pos": p}

func _tee(from: Vector3, dir: Vector3, reach: float) -> Dictionary:
	var best := {}; var close := 1.0
	for s: Structure in Sim.structures.values():
		if s.lines.is_empty(): continue
		var a := s.to_local(from); var z := s.to_local(from + dir * reach)
		for l: Line in s.lines.values():
			if l.type != id or l.broken: continue
			for i in range(1, l.points.size()):
				var c := Geometry3D.get_closest_points_between_segments(a, z, l.points[i - 1], l.points[i]); var d := c[0].distance_to(c[1]); var t := a.distance_to(c[1])
				if t < 0.2 or d > 0.05 + 0.02 * t or d / t > close: continue
				close = d / t; var u := (l.points[i] - l.points[i - 1]).normalized(); var o := _open_side(s, c[1], u)
				best = {"s": s, "end": {"line": l.uid}, "pos": c[1], "dir": o}
	return best
## A branch leaves towards the open room, square to the run.
static func _open_side(s: Structure, p: Vector3, u: Vector3) -> Vector3:
	var to := LineArt.surface_near(s, p, u)
	if to != Vector3.ZERO: return -to.normalized()
	return Vector3.UP if absf(u.y) < 0.7 else Vector3.RIGHT

func _find_ports(eye: Vector3) -> void:
	_ports.clear()
	for s: Structure in Sim.structures.values():
		var e := s.to_local(eye)
		for d: Device in s.devices.values():
			if d.xform.origin.distance_to(e) > SEE: continue
			for i in d.ports().size():
				if d.port_type(i) == id: _ports.append([s, d, i, s.port_local(d, i), s.port_dir(d, i).normalized()])
	var mm := _marks.multimesh; mm.instance_count = _ports.size(); var used := {}
	for e: Array in _ports:
		if not used.has(e[0]):
			var u := {}
			for l: Line in (e[0] as Structure).lines.values():
				for q: Dictionary in [l.a, l.b]: if q.has("dev"): u[[q.dev, q.port]] = true
			used[e[0]] = u
	var c := LineArt.color(id).lightened(0.25)
	for i in _ports.size():
		var e: Array = _ports[i]; var s: Structure = e[0]; var y: Vector3 = s.xform.basis * (e[4] as Vector3); var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).cross(y).normalized()
		var busy: bool = used[s].has([e[1].uid, e[2]]); var k := 0.8 if busy else 1.2
		mm.set_instance_transform(i, Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * k), s.to_world(e[3]) + y * 0.03)); mm.set_instance_color(i, Color(c, 0.5 if busy else 1.0))

# ------------------------------------------------------------------------------------------------- words
func _name_of(t: Dictionary) -> String:
	var s: Structure = t.s
	if t.end.has("line"): return "Tee into the %s" % String(Line.TIERS[id][(s.lines[t.end.line] as Line).tier].name).to_lower()
	var d: Device = s.devices[t.end.dev]; var n: String = d.ports()[t.end.port].get("name", "")
	return d.display_name() if n == "" or n == id else "%s, %s" % [d.display_name(), n]
func _net_of(t: Dictionary) -> Net:
	var s: Structure = t.s
	if t.end.has("line"): return (s.lines[t.end.line] as Line).net if s.lines.has(t.end.line) else null
	return (s.devices[t.end.dev] as Device).net(t.end.port) if s.devices.has(t.end.dev) else null
static func _gas(n: Net) -> String:
	var best := 0
	for i in Defs.GAS_COUNT: if n.mix.n[i] > n.mix.n[best]: best = i
	return "%s at %s" % [Defs.GAS_NAMES[best] if n.mix.fraction(best) > 0.9 else "a mix, mostly %s" % Defs.GAS_NAMES[best], Fmt.bar(n.pressure())]
func _contents(t: Dictionary) -> String:
	var n := _net_of(t)
	if n == null or (n.lines.is_empty() and n.mix.total() < 0.01): return ""
	match id:
		"gas": return "Holds %s" % _gas(n) if n.mix.total() > 0.01 else "Empty"
		"power": return "%s in, %s wanted" % [Fmt.watts(n.supply), Fmt.watts(n.demand)]
		"water": return Fmt.litres(n.water)
	return ""

# ------------------------------------------------------------------------------------------------- preview
func _mesh() -> void:
	var p := _all()
	_run.mesh = LineArt.preview(p, _r) if p.size() > 1 else null
func _draw(s: Structure, state: int) -> void:
	_run.global_transform = s.body.global_transform if s.body is Node3D and s.body.is_inside_tree() else s.xform
	if state == OK and _own == null:                            # a good run shows in the colour of what it carries
		_own = b.ghost(OK).duplicate(); _own.set_shader_parameter("tint", LineArt.color(id).lightened(0.25))
	_run.material_override = _own if state == OK else b.ghost(state)
