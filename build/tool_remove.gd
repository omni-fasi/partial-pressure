extends "res://build/tool_base.gd"
## Takes things apart and gives every part back. Asks for a longer press when that lets the sea in, or when fitted parts come out with it.
var _mark: MeshInstance3D
var _shown := ""

func start() -> void: _mark = MeshInstance3D.new(); _mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _mark.visible = false; b.add_child(_mark)
func stop() -> void:
	if _mark: _mark.queue_free(); _mark = null

func tick(aim: Dictionary, input: Dictionary, dt: float) -> void:
	var t := _target(aim)
	if t.is_empty():
		_mark.visible = false; _shown = ""; b._held = 0.0
		b.show_hint(BAD, "Aim at a plate, a machine or a line.", {}, [key("secondary", "Put away")]); return
	var s: Structure = t.s; var state := OK; var why := ""; var lines: Array = [key("primary", "Take apart")]; var back := {}; var what := ""; var slow := false
	match t.kind:
		"panel":
			var p: Panel3 = s.panels[t.key]; what = p.def.name; back = b.panel_value(s, t.key); var on := riders(s, t.key)
			if p.type != "frame" and p.ruptured: back = p.def.cost
			if not on.is_empty(): state = BAD; why = "Take the %s off it first." % on[0].display_name().to_lower()
			else:
				why = flood_risk(s, t.key)
				if why != "": state = WARN; lines.push_front("An open frame stays behind.")
		"device":
			var d: Device = t.device; what = d.display_name(); back = Assembly.refund(d); slow = not Assembly.quick() and d.fit.any(func(p: String) -> bool: return p != "")
			var inv := d.inventory()
			if inv and not inv.is_empty():
				if Game.creative: pass
				else: state = BAD; why = "Empty it first."
			for job: Dictionary in d.state.get("queue", []):                       # what a fabricator was paid for and has not made yet
				for i: String in job.get("paid", {}): b.merge(back, {i: int(job.paid[i]) * int(job.n)})
			for l: Line in _hanging(s, d.uid): b.merge(back, LineArt.cost(l.type, l.tier, l.length))
			if state == OK:
				for i in d.ports().size():
					var n := d.net(i)
					if n and n.type == Defs.NET_GAS and d.port_volume(i) > 0.1 and n.pressure() > 150.0: state = WARN; why = "The gas in it is lost: %s." % Fmt.bar(n.pressure()); break
		"line":
			var l: Line = t.line; what = Line.TIERS[l.type][l.tier].name; back = {}
			for q: Line in _with_tees(s, l): b.merge(back, LineArt.cost(q.type, q.tier, q.length))
	if slow and state == OK: lines[lines.find(key("primary", "Take apart"))] = key("primary", "Hold: take apart")
	_draw(s, t, state)
	b.show_hint(state, why, {}, lines, 1, what)
	b.hint["refund"] = {} if Game.creative else back
	if not Game.creative and not back.is_empty(): b.hint["cost"] = "Returns " + Fmt.cost(back); (b.hint.lines as Array).push_front(b.hint.cost)
	if state == WARN or (slow and state == OK):
		if b.confirm(input, dt): _take(s, t, back)
	elif input.get("just", false):
		if state == OK: _take(s, t, back)
		else: Sfx.play("ui_error")

func _target(aim: Dictionary) -> Dictionary:
	var h: Dictionary = b.ray(aim.from, aim.dir, Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE | Defs.L_LINE); var reach: float = h.get("t", b.REACH)
	var best := {}; var close := INF                                # thin things get a little help
	for s: Structure in Sim.structures.values():
		var a := s.to_local(aim.from); var z := s.to_local(aim.from + aim.dir * (reach + 0.1))
		for l: Line in s.lines.values():
			for i in range(1, l.points.size()):
				var c := Geometry3D.get_closest_points_between_segments(a, z, l.points[i - 1], l.points[i]); var d := c[0].distance_to(c[1]); var t := maxf(a.distance_to(c[1]), 0.1)
				if d < 0.035 + 0.012 * t and d / t < close: close = d / t; best = {"kind": "line", "s": s, "line": l, "pos": c[1]}
	if not best.is_empty(): return best
	if h.is_empty(): return {}
	var v := StructureView.of(h.collider)
	if v == null: return {}
	if h.collider is DeviceNode: return {"kind": "device", "s": v.structure, "device": h.collider.device, "pos": h.collider.device.xform.origin}
	var u := v.line_uid_of(h)
	if u != 0 and v.structure.lines.has(u): return {"kind": "line", "s": v.structure, "line": v.structure.lines[u], "pos": v.structure.to_local(h.position)}
	var k := v.panel_of(h)
	return {"kind": "panel", "s": v.structure, "key": k, "pos": Structure.face_center(k)} if v.structure.panels.has(k) else {}

## A run and every branch that hangs off it.
static func _with_tees(s: Structure, l: Line) -> Array:
	var out := [l]; var i := 0
	while i < out.size():
		for q: Line in s.lines.values():
			if not q in out and (q.a.get("line", 0) == out[i].uid or q.b.get("line", 0) == out[i].uid): out.append(q)
		i += 1
	return out
static func _hanging(s: Structure, dev: int) -> Array:
	var out := []
	for l: Line in s.lines.values():
		if l.a.get("dev", 0) == dev or l.b.get("dev", 0) == dev:
			for q in _with_tees(s, l): if not q in out: out.append(q)
	return out

func _take(s: Structure, t: Dictionary, back: Dictionary) -> void:
	var part := ""
	match t.kind:
		"panel":
			var k: Vector4i = t.key; part = s.panels[k].type; var id_: String = b.frame_id(s, k)
			s.remove_panel(k)
			if s.panels.has(k): b.loose[id_] = true                    # the sea side stays framed; that frame is worth nothing
			else: b.loose.erase(id_)
		"device":
			part = t.device.def_id
			if t.device.fit.any(func(p: String) -> bool: return p != ""): Sfx.play("part_out", t.device.world_pos())
			s.remove_device(t.device.uid)
		"line": part = t.line.type; s.remove_line(t.line.uid)
	b.give(back); Events.removed.emit(t.kind, part, s); _shown = ""

func _draw(s: Structure, t: Dictionary, state: int) -> void:
	var sig := "%s %s %d" % [t.kind, str(t.get("key", t.device.uid if t.has("device") else (t.line.uid if t.has("line") else 0))), s.uid]; var xf := Transform3D.IDENTITY
	if t.kind == "panel": xf = StructureView.face_xf(t.key)
	elif t.kind == "device": xf = t.device.xform
	if sig != _shown:
		_shown = sig; b._held = 0.0                       # another thing under the crosshair: the press starts again
		match t.kind:
			"panel":
				var p: Panel3 = s.panels[t.key]; _mark.mesh = Art.mesh("ghost/%s/%s" % [p.type, "floor" if t.key.w == 1 else "wall"])
			"device": var k := MeshKit.new(); k.box((t.device.def.size as Vector3) + Vector3.ONE * 0.05, DeviceNode.centre(t.device.def), "black", 0.03); _mark.mesh = k.mesh()
			"line":
				var all := LineArt.Buf.new()
				for l: Line in _with_tees(s, t.line): all.tube(LineArt.rounded(l.points, 0.09), LineArt.radius(l.type, l.tier) * 1.5 + 0.012, Color.WHITE, 7, true)
				_mark.mesh = all.bake(null)
	_mark.visible = true; _mark.material_override = b.ghost(BAD if state == OK else state)
	_mark.global_transform = (s.body.global_transform if s.body is Node3D and s.body.is_inside_tree() else s.xform) * xf
