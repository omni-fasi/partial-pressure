extends Container
## Holds one window in the middle of the screen. Its top edge stays where it was when the window opened, so nothing moves away from
## under the mouse when a page is shorter or a line longer. A window too big for the screen (large text) is drawn a little smaller.
const SETTLE := 4                        ## frames until wrapped text knows its height
var _top := 0.0
var _was := Vector2.ZERO
var _born := 0
func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; _born = Engine.get_process_frames()
func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN and get_child_count() > 0: _place(get_child(0) as UIWindow)
func _place(w: UIWindow) -> void:
	if w == null or size.x < 1.0: return
	var need := w.get_combined_minimum_size(); var f := minf(1.0, minf(size.x / need.x, size.y / need.y)); var h := need.y * f
	if size != _was or Engine.get_process_frames() - _born < SETTLE: _was = size; _top = maxf(0.0, (size.y - maxf(h, minf(w.tall, size.y))) * 0.5)
	w.scale = Vector2(f, f); w.size = need; w.position = Vector2((size.x - need.x * f) * 0.5, clampf(_top, 0.0, size.y - h)).round()
