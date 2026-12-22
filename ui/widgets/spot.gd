extends Control
## The goal, on the thing itself: a small mark over it from a stone's throw away, so it is found among grass and stones. Gone within reach.
const Glyph := preload("res://ui/widgets/glyph.gd")
const FAR := 45.0
const NEAR := 3.2

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; custom_minimum_size = Vector2(22, 22); size = custom_minimum_size; visible = false

## `pos` is the goal's Vector3, or anything else when it has none.
func put(cam: Camera3D, pos: Variant) -> void:
	visible = false
	if cam == null or not (pos is Vector3) or not (pos as Vector3).is_finite(): return
	var at: Vector3 = pos; var d := cam.global_position.distance_to(at)
	if d > FAR or d < NEAR or cam.is_position_behind(at): return
	var up := cam.unproject_position(at + Vector3(0, 0.55, 0)); var area := get_parent_control().size
	if up.x < 0.0 or up.y < 0.0 or up.x > area.x or up.y > area.y: return
	visible = true; position = up - size * 0.5; modulate.a = clampf((d - NEAR) / 1.5, 0.0, 1.0) * clampf((FAR - d) / 6.0, 0.0, 1.0)

func _draw() -> void:
	Glyph.draw_on(self, "goal", Rect2(Vector2.ZERO, size).grow(2.0), Color(0, 0, 0, 0.5)); Glyph.draw_on(self, "goal", Rect2(Vector2.ZERO, size), UITheme.ACCENT)
