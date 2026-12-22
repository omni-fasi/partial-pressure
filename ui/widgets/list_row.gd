extends PanelContainer
## One line of a list on enamel that can be chosen with the mouse or Enter. Put your controls into `box`.
signal chosen()
signal twice()
var box: HBoxContainer
var on := false:
	set(v): on = v; _paint()
var _hot := false
static func make(height := 44.0) -> PanelContainer: var r: PanelContainer = load("res://ui/widgets/list_row.gd").new(); r.custom_minimum_size.y = height; return r
func _init() -> void:
	focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; box = UITheme.hbox(11); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(box)
	mouse_entered.connect(func() -> void: _hot = true; _paint()); mouse_exited.connect(func() -> void: _hot = false; _paint()); focus_entered.connect(_paint); focus_exited.connect(_paint); _paint()
func _paint() -> void: add_theme_stylebox_override("panel", UITheme.row_box(on, _hot or has_focus()))
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if e.double_click: twice.emit()
		else: chosen.emit(); grab_focus()
		accept_event()
	elif e.is_action_pressed("ui_accept"): chosen.emit(); accept_event()
