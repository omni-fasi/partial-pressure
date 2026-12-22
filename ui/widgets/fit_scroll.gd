extends ScrollContainer
## A list as high as what is in it, up to `most`; only then does it scroll. So a window with little to say is small.
## With `step` (height of a row and the gap under it) it shows whole rows only and scrolls row by row.
var most := 600.0
var step := 0.0
var gap := 0.0
var _in: MarginContainer

static func make(child: Control, most_: float, step_ := 0.0, gap_ := 0.0) -> ScrollContainer:
	var s: ScrollContainer = load("res://ui/widgets/fit_scroll.gd").new(); s.most = most_; s.step = step_; s.gap = gap_; s._hold(child)
	return s
func _hold(child: Control) -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; follow_focus = true; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_in = MarginContainer.new(); _in.add_theme_constant_override("margin_right", 12); _in.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _in.add_child(child); add_child(_in)
	_in.minimum_size_changed.connect(_fit); if step > 0.0: get_v_scroll_bar().value_changed.connect(_snap)
	_fit()
func _snap(v: float) -> void:
	var at := roundi(roundf(v / step) * step)
	if scroll_vertical != at: scroll_vertical = at
func _fit() -> void:
	var cap := most if step <= 0.0 else floorf((most + gap) / step) * step - gap
	var h := ceilf(minf(_in.get_combined_minimum_size().y, cap))
	if custom_minimum_size.y != h: custom_minimum_size.y = h; _show.call_deferred()
## The line with the focus was looked for before the list had its height.
func _show() -> void:
	if not is_inside_tree(): return
	var on := get_viewport().gui_get_focus_owner()
	if on and _in.is_ancestor_of(on): scroll_vertical = 0; ensure_control_visible(on)
