extends PanelContainer
## A green screen set into the panel, like the air monitor on the wall. Labels put on it are green by themselves.
##   var t := Tube.make(); t.body.add_child(...)      or    t.lines([["Pressure", "3.07", "bar", 0], ...])   (level 0 fine, 1 amber, 2 red)
const GLASS := preload("res://ui/shaders/tube.gdshader")
var body: VBoxContainer
var _head: Label
var _rows: Array = []

static func make(title := "", pad := 14.0) -> PanelContainer:
	var t: PanelContainer = load("res://ui/widgets/tube.gd").new(); t._build(title, pad); return t
func _build(title: String, pad: float) -> void:
	theme = UITheme.tube(); var b := UITheme.Bevel.make(UITheme.Bevel.WELL, UITheme.TUBE_BG, 0, 0, 9); b.edge = Color("0b0d0c"); b.set_content_margin_all(5.0); add_theme_stylebox_override("panel", b)
	var m := MarginContainer.new(); m.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(m)
	for s in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, int(pad))
	body = UITheme.vbox(3); body.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.add_child(body)
	_head = UITheme.label("", "head", 21, UITheme.TUBE_BG); _head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _head.uppercase = true; _head.add_theme_stylebox_override("normal", UITheme.box2(UITheme.TUBE, UITheme.TUBE, 0, 8, 0, 2)); body.add_child(_head); set_title(title)
	var glass := ColorRect.new(); glass.mouse_filter = Control.MOUSE_FILTER_IGNORE; var mat := ShaderMaterial.new(); mat.shader = GLASS; glass.material = mat; add_child(glass)
	glass.resized.connect(func() -> void: mat.set_shader_parameter("size", glass.size))
func set_title(t: String) -> void: _head.text = t; _head.visible = t != ""

## Fills the screen with name / value lines. Labels are reused, so this may run several times a second.
func lines(rows: Array) -> void:
	while _rows.size() < rows.size(): var r := Row.new(); body.add_child(r); _rows.append(r)
	for i in _rows.size():
		_rows[i].visible = i < rows.size()
		if i < rows.size(): _rows[i].put(rows[i][0], rows[i][1], rows[i][2] if rows[i].size() > 2 else "", rows[i][3] if rows[i].size() > 3 else 0)
static func tone(level: int) -> Color: return UITheme.level_color(level, UITheme.TUBE)

class Row extends HBoxContainer:
	var name_: Label
	var value: Label
	var unit: Label
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_constant_override("separation", 8)
		name_ = UITheme.label("", "mono", 18, UITheme.TUBE_DIM); name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL; name_.clip_text = true; name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; add_child(name_)
		value = UITheme.label("", "mono_bold", 21); value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(value); unit = UITheme.label("", "mono", 18, UITheme.TUBE_DIM); unit.custom_minimum_size.x = 44; add_child(unit)
	func put(n: String, v: String, u: String, level := 0) -> void:
		if name_.text != n: name_.text = n
		if value.text != v: value.text = v
		if unit.text != u: unit.text = u
		var c := UITheme.level_color(level, UITheme.TUBE)
		if value.get_theme_color("font_color") != c: value.add_theme_color_override("font_color", c)
