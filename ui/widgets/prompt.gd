extends PanelContainer
const BESIDE := 38.0                     ## from the crosshair
const MOST_LINES := 3
## What the crosshair is on and which keys do something with it. Sits beside the crosshair.
var _title: Label
var _lines: VBoxContainer
var _acts: VBoxContainer
var _sig := ""
var _at := 0.0                           ## how far right of the middle it wants to stand

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_stylebox_override("panel", UITheme.plate()); visible = false
	var v := UITheme.vbox(5); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(v); _title = UITheme.label("", "head", 27); v.add_child(_title)
	_lines = UITheme.vbox(1); v.add_child(_lines); _acts = UITheme.vbox(5); v.add_child(_acts)
	for c: Control in [_lines, _acts]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE

## f: {title, lines, actions: [{key, text, hold}], warn}
func put(f: Dictionary) -> void:
	var title: String = str(f.get("title", "")); var lines: Array = Array(f.get("lines", [])).slice(0, MOST_LINES); var acts: Array = f.get("actions", [])
	if title == "" and lines.is_empty() and acts.is_empty(): visible = false; _sig = ""; return
	visible = true; var sig := "%s|%s|%s|%s" % [title, lines, acts, f.get("warn", false)]
	if sig == _sig: return
	_sig = sig; _title.text = title; _title.visible = title != ""; _title.add_theme_color_override("font_color", UITheme.WARN if f.get("warn", false) else UITheme.TEXT)
	_fill(lines); UITheme.clear(_acts); _lines.visible = not lines.is_empty(); _acts.visible = not acts.is_empty()
	for a: Dictionary in acts: _acts.add_child(key_row(a.get("key", "?"), a.get("text", ""), float(a.get("hold", 0.0)) > 0.0))
	reset_size(); position.y = get_parent_control().size.y * 0.5 - size.y * 0.5
## Clear of a small machine: right of its outline. Large ones are read across, so there it stays by the crosshair.
## Moves only when it is well off, so a swaying head does not shake it.
func stand_beside(cam: Camera3D, d: Device) -> void:
	if not visible: _at = 0.0; return
	var want := BESIDE; var mid := get_parent_control().size * 0.5
	if cam and d and d.structure:
		var b: AABB = Sets.box_of(d.def, d.xform); var left := INF; var right := -INF
		for i in 8:
			var p := d.structure.xform * b.get_endpoint(i)
			if cam.is_position_behind(p): right = INF; break
			var x := cam.unproject_position(p).x; left = minf(left, x); right = maxf(right, x)
		if right - left < mid.x * 0.55 and right - mid.x < mid.x * 0.5: want = maxf(BESIDE, right - mid.x + 16.0)
	if _at == 0.0 or absf(want - _at) > 26.0: _at = want
	position.x = minf(mid.x + _at, mid.x * 2.0 - size.x - 24.0)
func _fill(lines: Array) -> void:                        # labels are reused: readings change ten times a second
	while _lines.get_child_count() < lines.size(): _lines.add_child(UITheme.label("", "body", 18))
	for i in _lines.get_child_count():
		var l := _lines.get_child(i) as Label; l.visible = i < lines.size()
		if i >= lines.size(): continue
		l.text = str(lines[i]); l.add_theme_color_override("font_color", tone(l.text) if i == 0 else UITheme.TEXT.darkened(0.06))
static func tone(t: String) -> Color:
	for w in ["No ", "Broken", "Under water", "Torn", "Leaking", "Burst", "Tripped", "Cartridge spent", "Tray is full", "Damaged", "Opening it floods"]: if t.begins_with(w): return UITheme.WARN
	return UITheme.TEXT.darkened(0.06)
static func key_row(key: String, text: String, hold := false) -> HBoxContainer:
	var h := UITheme.hbox(9); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(UITheme.keycap(key))
	h.add_child(UITheme.label(("Hold: " + Fmt.low(text)) if hold else text, "body", 19)); return h
