extends UIWindow
## Airlock controller: a section through the lock with both sides, its water and its doors, and the buttons that run it. args {device}
const Kit := preload("res://ui/widgets/kit.gd")
const Tube := preload("res://ui/widgets/tube.gd")
var _dev: Device
var _view: Section
var _state: Label
var _hint: Label
var _bar: ProgressBar
var _in: Button
var _out: Button
var _rel: Button

func _init() -> void:
	super(); window_title = "Airlock"; min_size = Vector2(1080, 700)

func open(args: Dictionary) -> void:
	_dev = args.get("device") as Device
	if _dev == null: content.add_child(UITheme.text("No airlock controller here.")); return
	set_title(_dev.display_name())
	var top := UITheme.hbox(14); content.add_child(top)
	_state = UITheme.label("", "head", 26); top.add_child(Kit.grow(_state)); _bar = ProgressBar.new(); _bar.show_percentage = false; _bar.custom_minimum_size = Vector2(300, 14); _bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _bar.step = 0.1; top.add_child(_bar)
	_view = Section.new(); _view.dev = _dev; _view.custom_minimum_size.y = 300; Kit.grow(_view, true, true); var tube := Tube.make("", 12.0); Kit.grow(tube, true, true); Kit.grow(tube.body, true, true); content.add_child(tube); tube.body.add_child(_view)
	_hint = UITheme.text("", 17, UITheme.INK_DIM); _hint.custom_minimum_size.y = 26; content.add_child(_hint)
	var b := UITheme.hbox(10); content.add_child(b)
	var inside := String(_dev.state.get("side", "")) != "out"      # the way you are not is the orange key
	_in = UITheme.button("Go in", _press.bind("go_in"), "normal" if inside else "primary"); _out = UITheme.button("Go out", _press.bind("go_out"), "primary" if inside else "normal"); _rel = UITheme.button("Emergency release", _press.bind("release"), "danger", "Frees both doors at once. Needs no power.")
	for x: Button in [_in, _out]: x.custom_minimum_size = Vector2(170, 46); b.add_child(x)
	b.add_child(UITheme.gap()); b.add_child(_rel)
	content.add_child(UITheme.rule())
	var o := UITheme.hbox(24); content.add_child(o)
	for c: Dictionary in _dev.controls():
		if c.type == "toggle": o.add_child(Kit.toggle(_dev.get_control(c.key) == true, _flip.bind(c.key), c.label))
	o.add_child(UITheme.gap()); o.add_child(UITheme.button("Swap inside and outside", _press.bind("swap"), "quiet"))
	_refresh()

func _flip(on: bool, key: String) -> void: _dev.set_control(key, on)
func _press(key: String) -> void:
	if key != "release" and key != "swap" and _dev.has_method("start"):
		var why := String(_dev.call("start", key.trim_prefix("go_")))
		if why != "": root.toast(why + ".", "warn")
	else: _dev.set_control(key, true)
	_refresh()

func _process(_dt: float) -> void: if _dev: _refresh()
func _refresh() -> void:
	if _dev.structure == null: close(); return
	var r := {}
	for x: Dictionary in _dev.readouts(): r[x.key] = x.value
	var running: bool = _dev.has_method("cycling") and _dev.call("cycling")
	Kit.put(_state, String(r.get("step", "")) if _dev.status == "" else _dev.status, UITheme.INK_WARN if _dev.status != "" else UITheme.INK)
	_bar.value = float(r.get("progress", 0.0)); _bar.modulate.a = 1.0 if running else 0.0
	var side := int(r.get("side", 0)); var ok := _dev.is_running() and not running
	_in.disabled = not ok or side == 0 and _open(_dev.state.get("inner")); _out.disabled = not ok or side == 1 and _open(_dev.state.get("outer"))
	_rel.disabled = not running
	var goal := "in" if side == 1 else "out"; var risk := String(_dev.call("_risk", Game.player, goal)) if _dev.has_method("_risk") and not running else ""
	if risk != "": Kit.put(_hint, risk, UITheme.INK_WARN)
	elif running: Kit.put(_hint, "Stand clear of the doors. The lock opens the far side when both push equally.", UITheme.INK_DIM)
	else: Kit.put(_hint, "You can go %s now without waiting for your blood." % goal if Game.player else "", UITheme.INK_DIM)
	_view.queue_redraw()
func _open(key: Variant) -> bool:
	var p: Panel3 = _dev.structure.panels.get(key) if key is Vector4i else null
	return p != null and p.open

## Three chambers side by side: inside, the lock, outside.
class Section extends Control:
	var dev: Device
	var _shown := [0.0, 0.0, 0.0]           ## water heights, eased
	func _ready() -> void: _shown = [_fill(0), _fill(1), _fill(2)]
	func _process(dt: float) -> void:
		for i in 3: _shown[i] = lerpf(_shown[i], _fill(i), 1.0 - exp(-dt * 6.0))
	func _key(i: int) -> Variant: return dev.state.get("inner" if i == 0 else "outer")
	func _room(i: int) -> Compartment:
		if i == 1: return dev.room()
		return dev.call("_behind", _key(i)) if _key(i) is Vector4i and dev.structure and dev.structure.panels.has(_key(i)) else null
	func _known(i: int) -> bool: return i == 1 or _key(i) is Vector4i
	func _fill(i: int) -> float:
		if dev == null or dev.structure == null: return 0.0
		var r := _room(i)
		if r == null: return 1.0 if i != 1 else 0.0
		return 1.0 if r.flooded() else clampf(r.water_depth() / (r.layers.size() * Defs.CELL), 0.0, 1.0)
	func _draw() -> void:
		if dev == null or dev.structure == null: return
		var w := size.x; var h := size.y; var side := w * 0.30; var gap := 26.0
		var boxes := [Rect2(0, 0, side, h), Rect2(side + gap, 0, w - 2.0 * (side + gap), h), Rect2(w - side, 0, side, h)]
		for i in 3: _chamber(i, boxes[i])
		_door(0, Rect2(side, 0, gap, h)); _door(2, Rect2(w - side - gap, 0, gap, h))
	func _chamber(i: int, r: Rect2) -> void:
		var room := _room(i); var sea := room == null and i != 1; draw_rect(r, Color(UITheme.TUBE, 0.05))
		var y := r.end.y - r.size.y * float(_shown[i])
		if _shown[i] > 0.004:
			draw_rect(Rect2(r.position.x, y, r.size.x, r.end.y - y), Color(UITheme.TUBE, 0.20 if not sea else 0.13))
			if _shown[i] < 0.995:
				var p := PackedVector2Array(); var t := Time.get_ticks_msec() * 0.001
				for k in 25: p.append(Vector2(r.position.x + r.size.x * k / 24.0, y + sin(k * 0.9 + t * 2.2 + i) * 1.6))
				draw_polyline(p, UITheme.TUBE, 2.0, true)
		draw_rect(r, UITheme.TUBE_DIM, false, 2.0)
		if i == 1: _figure(Vector2(r.get_center().x, r.end.y - 10.0), r.size.y * 0.42)
		var head := UITheme.font("head"); var mono := UITheme.font("mono_bold"); var body := UITheme.font("body"); var x := r.position.x + 16.0; var wide := r.size.x - 28.0
		var name_: String = room.name if room else ("Open sea" if sea else "No room")
		draw_string(head, Vector2(x, r.position.y + 32), ["Inside", "The lock", "Outside"][i], HORIZONTAL_ALIGNMENT_LEFT, wide, 24, UITheme.TUBE_DIM)
		if not _known(i): draw_string(body, Vector2(x, r.position.y + 62), "No door found", HORIZONTAL_ALIGNMENT_LEFT, wide, 18, UITheme.WARN); return
		draw_string(body, Vector2(x, r.position.y + 58), name_, HORIZONTAL_ALIGNMENT_LEFT, wide, 18, UITheme.TUBE)
		var pr := room.pressure() if room else dev.outside_pressure()
		draw_string(mono, Vector2(x, r.position.y + 96), Fmt.bar(pr), HORIZONTAL_ALIGNMENT_LEFT, wide, 28, UITheme.TUBE)
		if room and not room.flooded():
			var o2 := room.partial(Defs.Gas.O2); var co2 := room.partial(Defs.Gas.CO2); var bad := o2 < 16.0 or o2 > 140.0 or co2 > 2.0
			draw_string(body, Vector2(x, r.position.y + 122), "O2 %.1f, CO2 %.2f kPa" % [o2, co2], HORIZONTAL_ALIGNMENT_LEFT, wide, 18, UITheme.WARN if bad else UITheme.TUBE_DIM)
	func _door(i: int, r: Rect2) -> void:
		var key: Variant = _key(i); var p: Panel3 = dev.structure.panels.get(key) if key is Vector4i else null
		var top := r.position.y + r.size.y * 0.34; var white := UITheme.TUBE
		draw_rect(Rect2(r.position, Vector2(r.size.x, top - r.position.y)), Color(UITheme.TUBE, 0.28)); draw_rect(Rect2(r.position.x, r.end.y - 12, r.size.x, 12), Color(UITheme.TUBE, 0.28))
		if p == null: return
		var leaf := Rect2(r.position.x + 7, top, r.size.x - 14, r.end.y - 12 - top)
		if p.open:
			draw_rect(Rect2(leaf.position, Vector2(leaf.size.x, 10)), white)          # slid up, only its edge shows
		else:
			draw_rect(leaf, Color(white, 0.62)); draw_rect(leaf, white, false, 1.5)
			var c := leaf.get_center(); draw_arc(c, 8.0, 0, TAU, 20, UITheme.TUBE_BG, 3.0, true)
		draw_circle(Vector2(r.get_center().x, top - 18.0), 7.0, UITheme.TUBE_BG); draw_circle(Vector2(r.get_center().x, top - 18.0), 5.0, UITheme.OK if p.open else (UITheme.WARN if p.locked else UITheme.TUBE_DIM))
	func _figure(foot: Vector2, h: float) -> void:            ## a diver for scale, when the player stands in the lock
		if not dev.has_method("_occupied") or not dev.call("_occupied"): return
		var c := UITheme.TUBE; var u := h / 8.0
		draw_circle(foot + Vector2(0, -7.2 * u), 0.95 * u, UITheme.TUBE); draw_circle(foot + Vector2(0.2 * u, -7.2 * u), 0.5 * u, UITheme.TUBE_BG)
		draw_line(foot + Vector2(0, -6.2 * u), foot + Vector2(0, -3.4 * u), c, 1.9 * u, true)
		for s in [-1.0, 1.0]: draw_line(foot + Vector2(0.45 * u * s, -3.4 * u), foot + Vector2(0.6 * u * s, 0), c, 0.85 * u, true); draw_line(foot + Vector2(0.9 * u * s, -5.8 * u), foot + Vector2(1.5 * u * s, -3.4 * u), c, 0.65 * u, true)
