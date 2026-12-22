extends UIWindow
## Sonar chart of the seabed: depth in bands with contours, bright where you have been, your base, boats, sonar contacts, your own marks
## and every place the sites, caves and pois systems know of: found ones by name, those only heard of as "?" in a ring.
## Drag to move, wheel to zoom, right click to put a mark or take one away, click a mark to name it. Marks are saved by the Recorder.
## Depths come from WorldGen; the sheet is sounded once per seed on worker threads.
const Kit := preload("res://ui/widgets/kit.gd")
const Recorder := preload("res://main/recorder.gd")
const Progress := preload("res://data/items/progress.gd")
const HEARD := Color(0.74, 0.66, 0.47)          ## places only heard of: a dim brass ring with a ?
const KINDS := [["Mark", Color("f2762e")], ["Ore", Color("f0b63a")], ["Danger", Color("ef5040")], ["Place", Color("9fd3e6")]]
var _chart: Chart
var _where: Label
var _list: VBoxContainer
var _marks: VBoxContainer
var _t := 0.0
var _sig := ""

func _init() -> void:
	super(); window_title = "Sonar map"; min_size = Vector2(1640, 900); toggle_action = "map"

func open(args: Dictionary) -> void:
	var h := UITheme.hbox(18); Kit.grow(h, true, true); content.add_child(h)
	_chart = Chart.new(); Kit.grow(_chart, true, true); h.add_child(_chart); _chart.marked.connect(_new_mark); _chart.picked.connect(_edit_mark); _chart.unmarked.connect(_drop_mark)
	var side := UITheme.vbox(10); side.custom_minimum_size.x = 380; h.add_child(side)
	var b := UITheme.hbox(8); side.add_child(b)
	b.add_child(Kit.grow(UITheme.button("Me", func() -> void: _chart.center_on(_chart.me())))); b.add_child(Kit.grow(UITheme.button("Base", func() -> void: _chart.center_on(_chart.base_pos())))); b.add_child(Kit.grow(UITheme.button("All of it", _chart.show_all)))
	var u := UITheme.block(12.0); side.add_child(u); _where = UITheme.label("", "mono", 16); _where.custom_minimum_size.y = 84; u.add_child(_where)
	side.add_child(Kit.section("On the chart")); _list = UITheme.vbox(3); side.add_child(UITheme.scroll(_list))
	side.add_child(Kit.section("Your marks")); _marks = UITheme.vbox(3); side.add_child(UITheme.scroll(_marks))
	var on := UITheme.hbox(6); side.add_child(on)
	for l: Array in [["contours", "Lines"], ["soundings", "Depths"], ["names", "Names"]]: on.add_child(Kit.toggle(_chart.get(l[0]), func(v: bool) -> void: _chart.set(l[0], v); _chart.redraw(), l[1]))
	var key := UITheme.hbox(14); side.add_child(key)
	for e: Array in [[UITheme.WARN, "Found"], [HEARD, "Heard of"], [UITheme.OK, "Base"], [KINDS[0][1], "Your mark"]]:
		var kh := UITheme.hbox(5); kh.add_child(Kit.Lamp.new(e[0], 12.0)); kh.add_child(UITheme.label(e[1], "body", 15, UITheme.INK_DIM)); key.add_child(kh)
	side.add_child(UITheme.text("Drag to move, wheel to zoom. Right click puts a mark, or takes one away. Click a mark to name it.", 15, UITheme.INK_DIM))
	if args.has("at"): _chart.center_on(args.at)
	elif args.get("device") is Device: _chart.center_on((args.device as Device).world_pos()); _chart.zoom_to(1.4)
	_refresh()

func _process(dt: float) -> void:
	_t += dt
	if _t > 0.25: _t = 0.0; _refresh()
	_tell()

static func bearing(from: Vector3, to: Vector3) -> int: return int(fposmod(rad_to_deg(atan2(to.x - from.x, -(to.z - from.z))), 360.0))
func _tell() -> void:
	var me := _chart.me(); var p := _chart.under_mouse()
	var t := "You\n%s down, seabed at %d m" % [Fmt.depth(me.y), int(-WorldGen.height(me.x, me.z))]
	if p != Vector3.INF:
		var known: bool = Recorder.it == null or Recorder.it.is_explored(p.x, p.z)
		t = "%s\n%d m away, bearing %03d" % ["Seabed %d m" % int(-p.y) if known else "Not surveyed", int(Vector2(p.x - me.x, p.z - me.z).length()), bearing(me, p)]
		if known: t += "\n%s, %s" % [String(WorldGen.biome(p.x, p.z)).capitalize(), Fmt.bar(Ocean.pressure(p.y))]
	if _where.text != t: _where.text = t

func _refresh() -> void:
	var things := _chart.collect(); var marks: Array = Recorder.it.markers if Recorder.it else []; var me := _chart.me()
	var sig := str(things.map(func(x: Dictionary) -> String: return x.name)) + str(marks)
	if sig != _sig:
		_sig = sig; UITheme.clear(_list); UITheme.clear(_marks)
		for x: Dictionary in things: _list.add_child(_line(x.name, x.color, func() -> void: _chart.center_on(x.pos)))
		for i in marks.size(): _marks.add_child(_line(marks[i].name, KINDS[marks[i].kind][1], func() -> void: _chart.center_on(Vector3(marks[i].x, 0, marks[i].z)), _edit_mark.bind(i)))
		if marks.is_empty(): _marks.add_child(UITheme.text("None yet.", 16, UITheme.INK_DIM))
	for i in things.size(): if i < _list.get_child_count(): Kit.put(_list.get_child(i).get_child(2), _far(me, things[i].pos), UITheme.INK_DIM)
	for i in marks.size(): if i < _marks.get_child_count(): Kit.put(_marks.get_child(i).get_child(2), _far(me, Vector3(marks[i].x, 0, marks[i].z)), UITheme.INK_DIM)
	_chart.redraw()
static func _far(a: Vector3, b: Vector3) -> String: return "%d m  %03d" % [int(Vector2(b.x - a.x, b.z - a.z).length()), bearing(a, b)]
func _line(name_: String, color: Color, go: Callable, edit := Callable()) -> Control:
	var h := UITheme.hbox(8); h.add_child(Kit.Lamp.new(color, 14.0)); var b := UITheme.button(name_, go, "quiet"); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; b.add_theme_color_override("font_color", UITheme.INK); h.add_child(Kit.grow(b))
	h.add_child(Kit.cell("", 112, "mono", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	if edit.is_valid(): h.add_child(UITheme.button("Edit", edit, "quiet"))
	return h

# ------------------------------------------------------------------------------------------------- marks
func _new_mark(at: Vector3) -> void:
	if Recorder.it == null: return
	Recorder.it.markers.append({"name": "Mark %d" % (Recorder.it.markers.size() + 1), "x": at.x, "z": at.z, "kind": 0}); Sfx.play("ui_good"); _refresh(); _edit_mark(Recorder.it.markers.size() - 1)
## Right click on a mark takes it away.
func _drop_mark(i: int) -> void:
	if Recorder.it == null or i < 0 or i >= Recorder.it.markers.size(): return
	Recorder.it.markers.remove_at(i); Sfx.play("ui_click"); _sig = ""; _refresh()
func _edit_mark(i: int) -> void:
	var marks: Array = Recorder.it.markers
	if i < 0 or i >= marks.size(): return
	var m: Dictionary = marks[i]; var pop := PopupPanel.new(); pop.theme = UITheme.theme(); add_child(pop); pop.popup_hide.connect(func() -> void: pop.queue_free(); _sig = ""; _refresh())
	var v := UITheme.vbox(10); v.custom_minimum_size.x = 340; pop.add_child(v); v.add_child(UITheme.label("Mark", "head", 24))
	var e := LineEdit.new(); e.text = m.name; e.max_length = 28; e.select_all_on_focus = true; v.add_child(e)
	e.text_changed.connect(func(t: String) -> void: if t.strip_edges() != "": m.name = t.strip_edges())
	e.text_submitted.connect(func(_x: String) -> void: pop.hide())
	v.add_child(Kit.choice(range(KINDS.size()).map(func(k: int) -> Array: return [k, KINDS[k][0]]), m.kind, func(k: int) -> void: m.kind = k; _chart.redraw()))
	var h := UITheme.hbox(8); v.add_child(h); h.add_child(UITheme.button("Delete", func() -> void: marks.erase(m); pop.hide(), "danger")); h.add_child(UITheme.gap()); h.add_child(UITheme.button("Done", pop.hide, "primary"))
	pop.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()).clamp(Vector2i(20, 20), Vector2i(get_viewport().get_visible_rect().size) - Vector2i(400, 260)), Vector2i(380, 0))); e.grab_focus()

# ------------------------------------------------------------------------------------------------- chart
class Chart extends Control:
	signal marked(at: Vector3)
	signal picked(index: int)
	signal unmarked(index: int)
	const N := 480                            ## height samples per side, 5 m apart
	const SPAN := 2400.0
	const CENTER := Vector2(0, 700)
	static var _seed := -1
	static var _h := PackedFloat32Array()
	static var _halt := false
	static var _task := -1
	static var _rows := []                    ## PackedFloat32Array per row, filled by the workers
	static var _lock := Mutex.new()
	static var _tex: ImageTexture
	static var _shown := -1
	static var _ink: Shader                   ## compiled once, not at every opening
	const CODE := """
shader_type canvas_item;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec2 origin; uniform float mpp; uniform vec2 px;      // world xz of the top left corner, metres per pixel, size in pixels
uniform float lines = 1.0;
const float N = 480.0;
float at(vec2 uv) {                                        // cubic B-spline from four linear fetches: contours without corners
	vec2 p = uv * N - 0.5; vec2 f = fract(p); p -= f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0; vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0; vec2 w3 = f * f * f / 6.0; vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 s0 = w0 + w1; vec2 s1 = w2 + w3; vec2 a = (p - 0.5 + w1 / s0) / N; vec2 b = (p + 1.5 + w3 / s1) / N;
	return mix(mix(textureLod(heights, vec2(a.x, a.y), 0.0).r, textureLod(heights, vec2(b.x, a.y), 0.0).r, s1.x), mix(textureLod(heights, vec2(a.x, b.y), 0.0).r, textureLod(heights, vec2(b.x, b.y), 0.0).r, s1.x), s1.y);
}
vec3 band(float d) {
	const vec3 c0 = vec3(0.300, 0.420, 0.392); const vec3 c1 = vec3(0.168, 0.318, 0.322); const vec3 c2 = vec3(0.095, 0.223, 0.250); const vec3 c3 = vec3(0.058, 0.142, 0.180); const vec3 c4 = vec3(0.030, 0.078, 0.112);
	float t = d;
	if (t < 40.0) return mix(c0, c1, smoothstep(8.0, 40.0, t));
	if (t < 130.0) return mix(c1, c2, smoothstep(40.0, 130.0, t));
	if (t < 330.0) return mix(c2, c3, smoothstep(130.0, 330.0, t));
	return mix(c3, c4, smoothstep(330.0, 900.0, t));
}
float seen_at(vec2 uv) {                                   // the survey mask is coarse: blur it so the edge reads as sonar range, not squares
	float s = 0.0; vec2 t = vec2(1.0 / 240.0);
	for (int i = -2; i <= 2; i++) for (int j = -2; j <= 2; j++) s += texture(seen, uv + vec2(float(i), float(j)) * t * 0.8).r;
	return s / 25.0;
}
float line(float d, float every, float w, float g) { float q = abs(fract(d / every - 0.5) - 0.5) * every; return 1.0 - smoothstep(w * 0.5, w * 0.5 + 1.0, q / max(g, 1e-4)); }
void fragment() {
	vec2 w = origin + UV * px * mpp; vec2 uv = (w - vec2(-1200.0, -500.0)) / 2400.0;
	vec3 sheet = vec3(0.035, 0.062, 0.068);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { COLOR = vec4(sheet * 0.6, 1.0); }
	else {
		float h = at(uv);
		float d = -h; float g = length(vec2(dFdx(d), dFdy(d)));
		float sn = seen_at(uv); float k = smoothstep(0.3, 0.6, sn);
		float step_ = mpp < 0.45 ? 5.0 : (mpp < 1.3 ? 10.0 : (mpp < 2.2 ? 25.0 : 50.0));
		float every = floor(d / step_) * step_ + step_ * 0.5;
		float e = 5.0 * max(1.0, mpp * 0.6); float sh = at(uv + vec2(-e, -e) / 2400.0) - at(uv + vec2(e, e) / 2400.0);
		vec3 col = band(mix(d, every, 0.55)) * (1.0 + clamp(-sh / e * 0.42, -0.42, 0.5));
		vec3 ink = vec3(0.90, 0.90, 0.80);
		float fade = 1.0 - smoothstep(step_ * 0.16, step_ * 0.42, g);          // too steep to draw apart
		col = mix(col, ink, line(d, step_, 1.0, g) * 0.30 * lines * fade);
		col = mix(col, ink, line(d, step_ * 5.0, 1.7, g) * 0.52 * lines);
		vec3 far = sheet + vec3(0.020, 0.034, 0.036) * (1.0 - smoothstep(0.0, 700.0, d));      // the old survey: only the big lines
		far = mix(far, ink, line(d, 100.0, 1.2, g) * 0.16);
		vec2 grid = abs(fract(w / 200.0 - 0.5) - 0.5) * 200.0 / mpp; col = mix(col, ink, (1.0 - smoothstep(0.4, 1.4, min(grid.x, grid.y))) * 0.05);
		float rim = smoothstep(0.15, 0.45, sn) * (1.0 - smoothstep(0.45, 0.75, sn));
		COLOR = vec4(h == 0.0 ? sheet : mix(far, col, k) + ink * rim * 0.05, 1.0);
	}
}
"""
	var contours := true
	var soundings := true
	var names := true
	var mid := Vector2.ZERO                   ## world x, z in the middle
	var mpp := 0.9                            ## metres per pixel
	var _sheet: ColorRect
	var _mat: ShaderMaterial
	var _over: Overlay
	var _seen: ImageTexture
	var _seen_dirty := true
	var _drag := false
	var _things: Array = []
	var _goal := Vector2.INF
	var _goal_mpp := 0.0

	func _init() -> void:
		clip_contents = true; mouse_default_cursor_shape = Control.CURSOR_CROSS; focus_mode = Control.FOCUS_CLICK
		_sheet = ColorRect.new(); _sheet.set_anchors_preset(Control.PRESET_FULL_RECT); _sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_sheet)
		_mat = ShaderMaterial.new(); _sheet.material = _mat
		if _ink == null: _ink = Shader.new(); _ink.code = CODE
		_mat.shader = _ink
		_over = Overlay.new(); _over.chart = self; _over.set_anchors_preset(Control.PRESET_FULL_RECT); _over.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_over)
		mid = Vector2(me().x, me().z)
	func _ready() -> void:
		sound_out(); resized.connect(redraw)
		if Recorder.it: Recorder.it.explored_changed.connect(_on_seen)
	func _exit_tree() -> void:
		if _task >= 0: _halt = true; WorkerThreadPool.wait_for_group_task_completion(_task); _task = -1; _halt = false; _gather()      # a job left running would hang the game on quit
		if Recorder.it and Recorder.it.explored_changed.is_connected(_on_seen): Recorder.it.explored_changed.disconnect(_on_seen)
	func _on_seen() -> void: _seen_dirty = true

	## Samples the seabed once per seed. The rows fill in from the north while you watch. Each worker writes only its own row.
	static func sound_out() -> void:
		if _seed == WorldGen._seed and _tex != null:
			if _shown < N and _task < 0: _shown = 0; _task = WorkerThreadPool.add_group_task(_sound_row, N, -1, false, "sea chart")      # closed half way: go on
			return
		if _task >= 0: WorkerThreadPool.wait_for_group_task_completion(_task); _task = -1
		WorldGen.height(0, 0); _seed = WorldGen._seed
		_rows = []; _rows.resize(N); _h = PackedFloat32Array(); _h.resize(N * N); _shown = 0
		_tex = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, _h.to_byte_array()))
		_task = WorkerThreadPool.add_group_task(_sound_row, N, -1, false, "sea chart")
	static func _sound_row(row: int) -> void:
		if _halt or _rows[row] is PackedFloat32Array: return
		var z := WorldGen.Z_MIN + (row + 0.5) * SPAN / N; var r := PackedFloat32Array(); r.resize(N)
		for x in N: r[x] = WorldGen.height(WorldGen.X_MIN + (x + 0.5) * SPAN / N, z)
		_lock.lock(); _rows[row] = r; _lock.unlock()
	func _rows_done() -> void: _shown = N; _gather(); _rows = []; redraw()
	static func progress() -> float: return _shown / float(N)
	static func _gather() -> void:
		var all := PackedFloat32Array(); var none := PackedFloat32Array(); none.resize(N); _lock.lock()
		for i in N: all.append_array(_rows[i] if _rows[i] is PackedFloat32Array else none)
		_lock.unlock(); _h = all
		_tex.update(Image.create_from_data(N, N, false, Image.FORMAT_RF, _h.to_byte_array()))

	func _process(dt: float) -> void:
		if _task >= 0:
			var n := WorkerThreadPool.get_group_processed_element_count(_task)
			var finished := WorkerThreadPool.is_group_task_completed(_task)
			if finished: WorkerThreadPool.wait_for_group_task_completion(_task); _task = -1; _rows_done()
			elif n - _shown >= 24: _shown = n; _gather(); redraw()
		if _goal != Vector2.INF:
			mid = mid.lerp(_goal, 1.0 - exp(-dt * 9.0)); mpp = lerpf(mpp, _goal_mpp, 1.0 - exp(-dt * 9.0))
			if mid.distance_to(_goal) < mpp * 0.5 and absf(mpp - _goal_mpp) < 0.004: _goal = Vector2.INF
			redraw()
		elif is_visible_in_tree(): _over.queue_redraw()
	func redraw() -> void:
		if _seen == null or _seen_dirty:
			_seen_dirty = false
			var bytes: PackedByteArray = Recorder.it.explored if Recorder.it else PackedByteArray()
			var img := Image.create_from_data(Recorder.N, Recorder.N, false, Image.FORMAT_L8, bytes) if bytes.size() == Recorder.N * Recorder.N else Image.create_empty(Recorder.N, Recorder.N, false, Image.FORMAT_L8)
			if _seen == null: _seen = ImageTexture.create_from_image(img)
			else: _seen.update(img)
		_mat.set_shader_parameter("heights", _tex); _mat.set_shader_parameter("seen", _seen); _mat.set_shader_parameter("mpp", mpp); _mat.set_shader_parameter("px", size)
		_mat.set_shader_parameter("origin", mid - size * 0.5 * mpp); _mat.set_shader_parameter("lines", 1.0 if contours else 0.0); _over.queue_redraw()

	# ---- where things are
	func to_px(p: Vector3) -> Vector2: return (Vector2(p.x, p.z) - mid) / mpp + size * 0.5
	func to_world(q: Vector2) -> Vector3: var w := (q - size * 0.5) * mpp + mid; return Vector3(w.x, WorldGen.height(w.x, w.y), w.y)
	func me() -> Vector3: return Game.player.global_position if Game.player and is_instance_valid(Game.player) and Game.player.is_inside_tree() else base_pos()
	func base_pos() -> Vector3:
		var s := Sim.base
		if s == null: return Vector3.ZERO
		return s.to_world(Structure.cell_center(_first_cell(s))) if s.panels.size() > 0 else s.xform.origin
	static func _first_cell(s: Structure) -> Vector3i:
		if s.compartments.size() > 0: return s.compartments[0].cells[0]
		var k: Vector4i = s.panels.keys()[0]
		return Vector3i(k.x, k.y, k.z)
	func center_on(p: Vector3) -> void: _goal = Vector2(p.x, p.z); _goal_mpp = mpp
	func zoom_to(v: float) -> void: _goal_mpp = v; if _goal == Vector2.INF: _goal = mid
	func show_all() -> void: _goal = CENTER; _goal_mpp = SPAN / maxf(minf(size.x, size.y), 1.0) * 1.02
	func under_mouse() -> Vector3:
		var m := get_local_mouse_position()
		if not Rect2(Vector2.ZERO, size).has_point(m): return Vector3.INF
		var w := to_world(m)
		return w if w.x > WorldGen.X_MIN and w.x < WorldGen.X_MAX and w.z > WorldGen.Z_MIN and w.z < WorldGen.Z_MAX else Vector3.INF

	## Everything with a name: [{name, pos, color, glyph, yaw?}]. Moving animals are drawn but not listed.
	func collect() -> Array:
		_things.clear(); var out := []
		if Sim.base and Sim.base.panels.size() > 0: out.append({"name": Sim.base.name, "pos": base_pos(), "color": UITheme.OK, "glyph": "base"})
		for s: Structure in Sim.structures.values():
			if s.kind == "sub": out.append({"name": s.name, "pos": s.xform.origin, "color": Color("9fd3e6"), "glyph": "sub", "yaw": atan2(-s.xform.basis.z.x, s.xform.basis.z.z)})
		for x: Dictionary in Progress.places():                # found by name; heard of as "?" in a ring the size of what is known
			if x.found: out.append({"name": x.name, "pos": x.pos, "color": Progress.place_color(x), "glyph": {"caves": "cave", "pois": "poi"}.get(x.system, "site")})
			else:
				var named: bool = not String(x.name) in ["Unknown echo", "Large metal echo", ""]
				out.append({"name": ("? " + String(x.name)) if named else "?", "label": String(x.name) if named else "", "pos": x.pos, "color": HEARD, "glyph": "heard", "range": maxf(float(x.radius) * 2.5, 45.0)})
		var story := Game.sys("story"); var goal: Dictionary = story.get("current") if story and story.get("current") is Dictionary else {}
		for k in ["pos", "target", "where"]:
			if goal.get(k) is Vector3:
				out.append({"name": goal.get("title", "Objective"), "pos": goal[k], "color": UITheme.ACCENT, "glyph": "goal"})
				for x: Dictionary in out: if x.glyph == "heard" and x.label == goal.get("title", "") and x.pos.distance_to(goal[k]) < x.range: x.label = ""   # the objective names it already
				break
		if Recorder.it:
			for v in WorldGen.vents(): if Recorder.it.is_explored(v.x, v.z): _things.append({"name": "", "pos": v, "color": Color("e58a6a"), "glyph": "vent"})
		for s: Structure in Sim.structures.values():
			for d: Device in s.devices.values():
				if not d.def_id in ["sonar_station", "sonar_mast"] or not d.active or not d.has_method("contacts"): continue
				_things.append({"name": "", "pos": d.world_pos(), "color": UITheme.OK, "glyph": "ping", "range": d.call("range_m")})
				for c: Dictionary in d.call("contacts"):
					if c.kind == "creature": _things.append({"name": c.name, "pos": c.pos, "color": UITheme.BAD, "glyph": "echo"})
					elif c.kind == "site" and not out.any(func(x: Dictionary) -> bool: return x.name == c.name and x.pos.distance_to(c.pos) < 5.0): out.append({"name": c.name, "pos": c.pos, "color": UITheme.DIM, "glyph": "echo"})
		_things.append_array(out)
		return out

	# ---- mouse
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					_drag = e.pressed
					if e.pressed: _goal = Vector2.INF; var hit := _mark_at(e.position); if hit >= 0: _drag = false; picked.emit(hit)
				MOUSE_BUTTON_RIGHT:
					if e.pressed:
						var hit := _mark_at(e.position)
						if hit >= 0: unmarked.emit(hit)
						else: marked.emit(to_world(e.position))
				MOUSE_BUTTON_WHEEL_UP: if e.pressed: _zoom(1.0 / 1.18, e.position)
				MOUSE_BUTTON_WHEEL_DOWN: if e.pressed: _zoom(1.18, e.position)
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			mid -= e.relative * mpp; mid = mid.clamp(CENTER - Vector2.ONE * SPAN * 0.5, CENTER + Vector2.ONE * SPAN * 0.5); redraw(); accept_event()
	func _zoom(k: float, at: Vector2) -> void:
		var w := (at - size * 0.5) * mpp + mid; _goal = Vector2.INF
		mpp = clampf(mpp * k, 0.18, 3.6); mid = w - (at - size * 0.5) * mpp; redraw()
	func _mark_at(q: Vector2) -> int:
		if Recorder.it: for i in Recorder.it.markers.size():
			var m: Dictionary = Recorder.it.markers[i]
			if to_px(Vector3(m.x, 0, m.z)).distance_to(q) < 14.0: return i
		return -1

	class Overlay extends Control:
		const Glyph := preload("res://ui/widgets/glyph.gd")
		var chart: Chart
		func _text(at: Vector2, t: String, c: Color, px := 16, center := false) -> void:
			var f := UITheme.font("body"); if center: at.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
			draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.02, 0.05, 0.06, 0.85)); draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
		func _draw() -> void:
			var c := chart; var here := Rect2(Vector2.ZERO, size)
			if c.soundings: _soundings()
			for x: Dictionary in c._things:
				var p := c.to_px(x.pos)
				if x.glyph == "ping":
					var r: float = x.range / c.mpp; var t := fposmod(Time.get_ticks_msec() * 0.001, 6.0) / 6.0
					draw_arc(p, r, 0, TAU, 128, Color(UITheme.OK, 0.22), 1.5, true); draw_arc(p, r * minf(t * 2.2, 1.0), 0, TAU, 128, Color(UITheme.OK, 0.5 * maxf(0.0, 1.0 - t * 2.2)), 2.0, true); continue
				if x.glyph == "heard":
					var r := maxf(float(x.range) / c.mpp, 13.0)
					if not here.grow(r).has_point(p): _pointer(p, x); continue
					for k in 24: draw_arc(p, r, TAU * k / 24.0, TAU * (k + 0.55) / 24.0, 4, Color(x.color, 0.8), 1.6, true)
					draw_circle(p, r, Color(x.color, 0.06)); _text(p + Vector2(0, 8), "?", x.color.lightened(0.2), 24, true)
					if c.names and String(x.get("label", "")) != "": _text(p + Vector2(0, -16), String(x.label), x.color.lightened(0.2), 16, true)
					continue
				if not here.grow(-6).has_point(p):
					if x.name != "" and x.glyph != "echo" and x.glyph != "poi": _pointer(p, x)
					continue
				match x.glyph:
					"vent": draw_circle(p, 3.0, x.color); draw_arc(p, 6.0, 0, TAU, 16, Color(x.color, 0.5), 1.0, true)
					"echo": draw_circle(p, 4.0, Color(x.color, 0.9)); draw_arc(p, 8.0, 0, TAU, 20, Color(x.color, 0.4), 1.5, true)
					"sub": draw_set_transform(p, float(x.yaw)); Glyph.draw_on(self, "up", Rect2(-9, -9, 18, 18), x.color); draw_set_transform(Vector2.ZERO)
					"site": draw_circle(p, 13.0, Color(0.03, 0.07, 0.08, 0.75)); Glyph.draw_on(self, "goal", Rect2(p - Vector2(8, 8), Vector2(16, 16)), x.color)
					"poi": draw_circle(p, 11.0, Color(0.03, 0.07, 0.08, 0.75)); draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), x.color); draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.03, 0.07, 0.08), false, 1.5)
					"cave": draw_circle(p, 13.0, Color(0.03, 0.07, 0.08, 0.75)); draw_arc(p + Vector2(0, 4), 7.5, PI, TAU, 14, x.color, 3.0, true); draw_line(p + Vector2(-10, 4), p + Vector2(10, 4), x.color, 2.0, true)
					_: draw_circle(p, 14.0, Color(0.03, 0.07, 0.08, 0.75)); Glyph.draw_on(self, x.glyph, Rect2(p - Vector2(9, 9), Vector2(18, 18)), x.color)
				if c.names and x.name != "": _text(p + Vector2(18, 6), x.name, x.color.lightened(0.25))
			if Recorder.it: for m: Dictionary in Recorder.it.markers:
				var p := c.to_px(Vector3(m.x, 0, m.z)); var k: Color = KINDS[clampi(m.kind, 0, 3)][1]
				if not here.has_point(p): continue
				draw_colored_polygon(PackedVector2Array([p, p + Vector2(-8, -15), p + Vector2(8, -15)]), k); draw_circle(p + Vector2(0, -17), 8.0, k); draw_circle(p + Vector2(0, -17), 3.0, UITheme.BG)
				if c.names: _text(p + Vector2(13, -11), m.name, k.lightened(0.25))
			_me(); _furniture()
		func _me() -> void:
			var pl := Game.player
			if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
			var p := chart.to_px(pl.global_position); var cam: Node3D = pl.get("camera") as Node3D; var f := -(cam if cam and cam.is_inside_tree() else pl).global_basis.z; var a := atan2(f.x, -f.z)
			if not Rect2(Vector2.ZERO, size).has_point(p): _pointer(p, {"name": "You", "color": UITheme.TEXT}); return
			var cone := PackedVector2Array([p]); for i in 9: var q := a - 0.55 + 1.1 * i / 8.0; cone.append(p + Vector2(sin(q), -cos(q)) * 46.0)
			draw_colored_polygon(cone, Color(UITheme.TEXT, 0.13)); draw_set_transform(p, a)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(9.5, 10), Vector2(0, 5), Vector2(-9.5, 10)]), Color(0.02, 0.05, 0.06)); draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(7, 7.5), Vector2(0, 3.5), Vector2(-7, 7.5)]), UITheme.TEXT); draw_set_transform(Vector2.ZERO)
		## Something off the edge: an arrow on the rim.
		func _pointer(p: Vector2, x: Dictionary) -> void:
			var m := size * 0.5; var d := p - m; var lim := m - Vector2(24, 24); var k := minf(lim.x / maxf(absf(d.x), 0.001), lim.y / maxf(absf(d.y), 0.001)); var q := m + d * k; var n := d.normalized(); var t := n.orthogonal()
			draw_colored_polygon(PackedVector2Array([q + n * 11.0, q - n * 6.0 + t * 7.0, q - n * 6.0 - t * 7.0]), x.color)
			if chart.names: _text(q - n * 26.0 + Vector2(0, 5), x.name, x.color, 15, true)
		## Spot depths like on a printed chart: a jittered grid that keeps its spacing on screen.
		func _soundings() -> void:
			var c := chart; var g := 25.0
			while g / c.mpp < 92.0: g *= 2.0
			var a := c.mid - size * 0.5 * c.mpp; var b := c.mid + size * 0.5 * c.mpp; var f := UITheme.font("mono")
			for iz in range(floori(a.y / g), ceili(b.y / g) + 1): for ix in range(floori(a.x / g), ceili(b.x / g) + 1):
				var r := hash(Vector2i(ix, iz)); var w := Vector2(ix + 0.3 + 0.4 * ((r & 255) / 255.0), iz + 0.3 + 0.4 * ((r >> 8 & 255) / 255.0)) * g
				if w.x < WorldGen.X_MIN + 10 or w.x > WorldGen.X_MAX - 10 or w.y < WorldGen.Z_MIN + 10 or w.y > WorldGen.Z_MAX - 10 or Recorder.it and not Recorder.it.is_explored(w.x, w.y): continue
				var i := clampi(int((w.y - WorldGen.Z_MIN) / SPAN * N), 0, N - 1) * N + clampi(int((w.x - WorldGen.X_MIN) / SPAN * N), 0, N - 1)
				if c._h[i] == 0.0: continue
				draw_string(f, c.to_px(Vector3(w.x, 0, w.y)) + Vector2(-20, 5), str(int(-c._h[i])), HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Color(0.92, 0.92, 0.84, 0.62))
		func _furniture() -> void:
			var m := 0.0                                         # scale bar in round metres
			for v in [10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0]: if v / chart.mpp < 190.0: m = v
			var w := m / chart.mpp; var o := Vector2(20, size.y - 24); draw_rect(Rect2(o.x - 10, o.y - 28, w + 20, 40), Color(0.03, 0.06, 0.07, 0.7))
			draw_line(o, o + Vector2(w, 0), UITheme.TEXT, 2.0); for x in [0.0, w * 0.5, w]: draw_line(o + Vector2(x, -5), o + Vector2(x, 1), UITheme.TEXT, 2.0)
			draw_string(UITheme.font("mono"), o + Vector2(0, -10), "%d m" % int(m), HORIZONTAL_ALIGNMENT_CENTER, w, 18, UITheme.TEXT)
			var n := Vector2(size.x - 34, 42); draw_circle(n, 22.0, Color(0.03, 0.06, 0.07, 0.7)); draw_colored_polygon(PackedVector2Array([n + Vector2(0, -17), n + Vector2(6, 2), n + Vector2(-6, 2)]), UITheme.ACCENT); draw_string(UITheme.font("head"), n + Vector2(-10, 17), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, UITheme.TEXT)
			if Chart._task >= 0: _text(Vector2(size.x * 0.5, 30), "Reading the survey, %d%%" % int(Chart.progress() * 100.0), UITheme.TEXT, 17, true)
			draw_rect(Rect2(Vector2.ZERO, size), UITheme.LINE, false, 2.0)
