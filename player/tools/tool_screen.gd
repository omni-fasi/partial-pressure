class_name ToolScreen
extends SubViewport
## The little phosphor display on hand tools. Redraws only when its text changes.

var _title: Label
var _body: Label
var _bar: ColorRect
var _mat: StandardMaterial3D
var _was := ""

static func make(px: Vector2i, ink: Color) -> ToolScreen:
	var s := ToolScreen.new(); s.size = px; s.disable_3d = true; s.gui_disable_input = true; s.render_target_update_mode = SubViewport.UPDATE_ONCE
	var bg := ColorRect.new(); bg.color = Color(0.012, 0.026, 0.024); bg.size = px; s.add_child(bg)
	var line := ColorRect.new(); line.color = ink.darkened(0.45); line.position = Vector2(8, 38); line.size = Vector2(px.x - 16, 2); s.add_child(line)
	s._title = UITheme.label("", "label", 26, ink); s._title.position = Vector2(10, 4); s._title.size = Vector2(px.x - 20, 32); s._title.clip_text = true; s.add_child(s._title)
	s._body = UITheme.label("", "mono", 18, ink.lerp(Color.WHITE, 0.25)); s._body.position = Vector2(10, 46); s._body.size = Vector2(px.x - 20, px.y - 60); s._body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s._body.clip_contents = true
	s._body.add_theme_constant_override("line_spacing", 1); s.add_child(s._body)
	s._bar = ColorRect.new(); s._bar.color = ink; s._bar.position = Vector2(10, px.y - 12); s._bar.size = Vector2(0, 6); s.add_child(s._bar)
	return s

func write(title: String, body: String, progress := 0.0) -> void:
	var w := int((size.x - 20) * clampf(progress, 0.0, 1.0)); var key := "%s|%s|%d" % [title, body, w]
	if key == _was: return
	_was = key; _title.text = title; _body.text = body; _bar.size.x = w
	render_target_update_mode = SubViewport.UPDATE_ONCE

func material() -> StandardMaterial3D:
	if _mat: return _mat
	_mat = StandardMaterial3D.new(); _mat.albedo_color = Color.BLACK; _mat.emission_enabled = true; _mat.emission_texture = get_texture(); _mat.emission = Color.BLACK
	_mat.emission_energy_multiplier = 1.5; _mat.roughness = 0.25; ToolShapes.to_view(_mat)
	return _mat
