extends Control
## Systems overlay: pressures, gases, watts and water written onto the rooms, pipes and cables themselves, through the walls.
## One key steps through Air, Power, Water and off.
const Show := preload("res://ui/widgets/show.gd")
const MODES := ["", "Air and gas", "Power", "Water"]
const REACH := 70.0
const MOST := 46
var mode := 0
var _labels: Array = []                ## {pos (world), lines: [[text, color, font kind]], color, near}
var _runs: Array = []                  ## [PackedVector3Array world, Color, width]
var _next := 0.0
var avoid: Array[Control] = []          ## HUD blocks the labels keep clear of

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); visible = false
func step() -> void: set_mode((mode + 1) % MODES.size())
func set_mode(m: int) -> void:
	mode = m; visible = mode > 0; _next = 0.0; _labels.clear(); _runs.clear(); queue_redraw(); Sfx.play("ui_click")
func _process(dt: float) -> void:
	if mode == 0: return
	_next -= dt
	if _next <= 0.0: _next = 0.25; _collect()
	queue_redraw()

func _collect() -> void:
	_labels.clear(); _runs.clear(); var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := cam.global_position
	for s: Structure in Sim.structures.values():
		if mode != 2: _rooms(s, eye)
		_nets(s, eye, ["", "gas", "power", "water"][mode]); _machines(s, eye)
	_labels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.near < b.near)
	if _labels.size() > MOST: _labels.resize(MOST)
func _put(at: Vector3, eye: Vector3, lines: Array, c: Color) -> void:
	var d := at.distance_to(eye)
	if d < REACH and d > 0.6: _labels.append({"pos": at, "lines": lines, "color": c, "near": d})

func _rooms(s: Structure, eye: Vector3) -> void:
	for c in s.compartments:
		var mid := Vector3.ZERO
		for q in c.cells: mid += Structure.cell_center(q)
		var at := s.to_world(mid / c.cells.size()); var head := [c.name, UITheme.TEXT, "head"]
		if mode == 3: _put(at, eye, [head, ["Flooded" if c.flooded() else ("Dry" if c.water < 0.005 else "%d cm, %s" % [int(c.water_depth() * 100.0), Fmt.litres(c.water)]), UITheme.TEXT if c.water < 0.05 else UITheme.WARN, "mono"]], UITheme.NET_COLORS.water); continue
		if c.flooded(): _put(at, eye, [head, ["Flooded", UITheme.WARN, "mono"]], UITheme.WARN); continue
		var o2 := c.partial(Defs.Gas.O2); var co2 := c.partial(Defs.Gas.CO2); var lv := maxi(Show.level("o2", o2), Show.level("co2", co2))
		_put(at, eye, [head, ["%s  %s" % [Fmt.bar(c.pressure()), Fmt.temp(c.temp)], UITheme.TEXT, "mono"], ["O2 %s" % Show.pp(o2), UITheme.level_color(Show.level("o2", o2)), "mono"], ["CO2 %s" % Show.pp(co2), UITheme.level_color(Show.level("co2", co2)), "mono"]], UITheme.level_color(lv, UITheme.OK))

func _nets(s: Structure, eye: Vector3, type: String) -> void:
	for n in s.nets:
		if n.type != type or n.lines.is_empty(): continue
		var col: Color = UITheme.NET_COLORS[type]; var trouble := false; var lines := []
		match type:
			"power":
				trouble = n.demand > 1.0 and n.satisfaction < 0.95; var over := n.overload > 0.0
				lines = [["%s of %s" % [Fmt.watts(n.delivered), Fmt.watts(n.demand)], UITheme.TEXT if not trouble else UITheme.BAD, "mono"], ["made %s" % Fmt.watts(n.supply), UITheme.DIM, "mono"]]
				if n.stored_max > 0.0: lines.append(["battery %d%%, %s" % [int(100.0 * n.stored / n.stored_max), "steady" if absf(n.battery_flow) < 1.0 else ("%s out" % Fmt.watts(n.battery_flow) if n.battery_flow > 0.0 else "%s in" % Fmt.watts(-n.battery_flow))], UITheme.DIM, "mono"])
				if over: lines.append(["cable at its limit", UITheme.BAD, "body"])
			"gas":
				trouble = n.pressure() > n.capacity() * 0.92; lines = [[Fmt.bar(n.pressure()), UITheme.TEXT if not trouble else UITheme.BAD, "mono"]]
				if n.mix.total() > 0.01: lines.append([Show.mix(n.mix), UITheme.DIM, "body"])
			"water": lines = [["%d of %d L" % [int(n.water * 1000.0), int(n.volume * 1000.0)], UITheme.TEXT, "mono"]]
		var best: Line = null; var best_d := INF
		for l in n.lines:
			var pts := PackedVector3Array()
			for p in l.points: pts.append(s.to_world(p))
			if pts.size() < 2: continue
			_runs.append([pts, UITheme.BAD if trouble or l.broken else col, 2.5 if l.tier == 0 else 4.0])
			var d := pts[pts.size() / 2].distance_to(eye) - l.length * 0.4
			if d < best_d: best_d = d; best = l
		if type != "power":                                # a tank on the net already says the same thing, closer to the eye
			for q: Array in n.ports: if (q[0] as Device).def.has("volume"): best = null; break
		if best: var k := best.points.size() / 2; _put(s.to_world((best.points[k] + best.points[maxi(k - 1, 0)]) * 0.5) + Vector3(0, 0.12, 0), eye, lines, col)

func _machines(s: Structure, eye: Vector3) -> void:
	for d: Device in s.devices.values():
		var at := d.world_pos() + s.xform.basis * (d.xform.basis * Vector3(0, float((d.def.get("size", Vector3.ONE) as Vector3).y) * (0.85 if d.def.get("mount", "floor") != "wall" else 0.0), 0))
		if at.distance_to(eye) > REACH: continue
		var c: Color = [UITheme.TEXT, UITheme.NET_COLORS.gas, UITheme.NET_COLORS.power, UITheme.NET_COLORS.water][mode]; var name_ := [d.display_name(), UITheme.TEXT if d.status == "" or d.active else UITheme.WARN, "label"]
		if not d.finished(): _put(at, eye, [name_, [d.status, UITheme.WARN, "body"]], UITheme.WARN); continue
		match mode:
			1:
				if d.def.has("volume") and d.port_type(0) == "gas" and d.net(0): _put(at, eye, [name_, [Fmt.bar(d.net(0).pressure()), UITheme.TEXT, "mono"], [Suit.mix_name(d.net(0).mix.to_data()), UITheme.DIM, "body"]], c)
				elif "flow" in d and d.def.get("cat", "") == "gas" and absf(d.get("flow")) > 0.0005: _put(at, eye, [name_, ["%.2f mol/s" % absf(d.get("flow")), UITheme.TEXT, "mono"]], c)
				elif d.def.get("cat", "") == "gas" and d.status != "" and not d.active: _put(at, eye, [name_, [d.status, UITheme.WARN, "body"]], UITheme.WARN)
			2:
				for i in d.ports().size():
					if d.port_type(i) != "power": continue
					var make := d.supply(i); var want := d.demand(i)
					if d.is_battery(i): _put(at, eye, [name_, ["%d%%" % int(100.0 * d.battery_stored() / maxf(d.battery_capacity(), 1.0)), UITheme.TEXT, "mono"]], c)
					elif make > 0.5 or d.def.has("rated"): _put(at, eye, [name_, ["+" + Fmt.watts(make), UITheme.OK if make > 1.0 else UITheme.WARN, "mono"]], c)
					elif want > 0.5: _put(at, eye, [name_, [Fmt.watts(want) + ("" if d.powered > 0.95 else ", gets %d%%" % int(d.powered * 100.0)), UITheme.TEXT if d.powered > 0.95 else UITheme.BAD, "mono"]], c if d.powered > 0.95 else UITheme.BAD)
					break
			3:
				if d.def.has("volume") and d.port_type(0) == "water" and d.net(0): _put(at, eye, [name_, ["%d%% full" % int(d.net(0).fill() * 100.0), UITheme.TEXT, "mono"]], c)
				elif String(d.def.get("script", "")).get_file() in ["bilge_pump.gd", "desalinator.gd", "water_tap.gd"]: _put(at, eye, [name_, [d.status if d.status != "" else ("Running" if d.active else "Idle"), UITheme.TEXT if d.status == "" or d.active else UITheme.DIM, "body"]], c)

func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if mode == 0 or cam == null: return
	var fwd := -cam.global_basis.z; var eye := cam.global_position; var zoom := size / get_viewport().get_visible_rect().size
	for r: Array in _runs:
		var p: PackedVector3Array = r[0]
		for i in range(1, p.size()):
			var a := p[i - 1]; var b := p[i]; var da := (a - eye).dot(fwd) - 0.15; var db := (b - eye).dot(fwd) - 0.15
			if da <= 0.0 and db <= 0.0: continue
			if da <= 0.0: a = a.lerp(b, da / (da - db))
			elif db <= 0.0: b = b.lerp(a, db / (db - da))
			var far := clampf(1.0 - eye.distance_to((a + b) * 0.5) / REACH, 0.12, 1.0); var u := cam.unproject_position(a) * zoom; var v := cam.unproject_position(b) * zoom
			draw_line(u, v, Color(0, 0, 0, 0.35 * far), r[2] + 3.0, true); draw_line(u, v, Color(r[1], 0.85 * far), r[2], true)
	var taken: Array[Rect2] = []
	for c in avoid: if is_instance_valid(c) and c.is_visible_in_tree() and c.size.x > 1.0: taken.append(c.get_global_rect().grow(6.0))
	for l: Dictionary in _labels:
		if (l.pos - eye).dot(fwd) < 0.3: continue
		var at: Vector2 = cam.unproject_position(l.pos) * zoom; var w := 0.0; var h := 9.0
		for t: Array in l.lines: var fs := _fs(t[2]); w = maxf(w, UITheme.font(t[2]).get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x); h += fs + 5.0
		var r := Rect2(at - Vector2(w * 0.5 + 9.0, h * 0.5), Vector2(w + 18.0, h))
		if not Rect2(Vector2.ZERO, size).intersects(r): continue
		var clash := false
		for q in taken: if q.intersects(r): clash = true; break
		if clash: draw_circle(at, 4.0, Color(l.color, 0.8)); continue                     # nearer things win; the rest stays a dot
		taken.append(r.grow(3.0)); var a := clampf(1.25 - l.near / REACH, 0.35, 1.0)
		draw_rect(r, Color(UITheme.PLATE, 0.86 * a)); draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), Color(l.color, a)); var y := r.position.y + 3.0
		for t: Array in l.lines: var fs := _fs(t[2]); y += fs + 3.0; draw_string(UITheme.font(t[2]), Vector2(r.position.x + 10.0, y - 1.0), t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(t[1], a)); y += 2.0
static func _fs(kind: String) -> int: return 21 if kind == "head" or kind == "label" else 18
