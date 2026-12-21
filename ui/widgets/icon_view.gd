extends Control
## Picture of an item, machine, panel or line. Every picture in the interface comes from Icons.get_icon, which also stands in for missing ones.
var kind := "item"
var id := ""
var fade := 1.0
var _tex: Texture2D

static func make(kind_: String, id_: String, px := 48.0) -> Control:
	var v: Control = load("res://ui/widgets/icon_view.gd").new(); v.custom_minimum_size = Vector2(px, px); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.put(kind_, id_)
	return v
func put(kind_: String, id_: String) -> void:
	if kind_ == kind and id_ == id and _tex: return
	kind = kind_; id = id_; _tex = texture(kind, id) if id != "" else null; queue_redraw()

static func texture(kind_: String, id_: String) -> Texture2D: return Icons.get_icon(kind_, id_) if id_ != "" else null

func _draw() -> void: paint(self, Rect2(Vector2.ZERO, size), kind, id, fade)
static func paint(c: CanvasItem, r: Rect2, kind_: String, id_: String, alpha := 1.0) -> void:
	var t := texture(kind_, id_)
	if t: c.draw_texture_rect(t, r, false, Color(1, 1, 1, alpha))
