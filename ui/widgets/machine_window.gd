extends UIWindow
## Shared by the windows that belong to one machine: status line, switch, priority, name field, handbook link, closing when you drift away.
const Show := preload("res://ui/widgets/show.gd")
const Explain := preload("res://ui/widgets/explain.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const ControlRow := preload("res://ui/widgets/control_row.gd")
const REACH := 7.0
const PRIORITY := ["Life support", "Normal", "First to go"]

var device: Device
var _bar: ColorRect
var _state: Label
var _why: Label
var _switch: CheckButton
var _prio: Array[Button] = []
var _tick := 0.0
var remote := false                       ## looked at through a console: no need to stand next to it

func open(args: Dictionary) -> void:
	remote = args.get("remote", false)
	toggle_action = "interact"
	device = args.get("device")
	if device == null: _build(); return
	set_title(device.display_name())
	var a := article_id()
	if a != "": add_header(UITheme.button("Handbook", func() -> void: root.open("handbook", {"article": a, "device": device}), "quiet"))
	_build(); _refresh()
func _build() -> void: pass                       ## fill `content`
func _refresh() -> void: pass                     ## five times a second

## Handbook page for this machine, or "" when there is no handbook.
func article_id() -> String:
	return device.def_id if ResourceLoader.exists("res://ui/windows/handbook.gd") else ""

func _process(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.2
	if device:
		if device.structure == null or not device.structure.devices.has(device.uid): close(); return
		var p := Game.player
		if not remote and p and is_instance_valid(p) and p.is_inside_tree() and p.global_position.distance_to(device.world_pos()) > REACH + device.def.get("size", Vector3.ONE).length() * 0.5: close(); return
	_refresh()

func pockets() -> Inventory: return Game.player.inventory if Game.player and "inventory" in Game.player else null

## Colour bar, state, reason, and on the right the priority and the switch.
func status_block(with_priority := true) -> PanelContainer:
	var b := UITheme.block(0.0); var h := UITheme.hbox(14); b.add_child(h)
	_bar = ColorRect.new(); _bar.custom_minimum_size = Vector2(6, 66); h.add_child(_bar)
	var v := UITheme.vbox(1); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v)
	_state = UITheme.label("", "bold", 20); v.add_child(_state); _why = UITheme.text("", 16, UITheme.DIM); v.add_child(_why)
	if with_priority and float(device.def.get("watts", 0.0)) > 0.0:
		var pv := UITheme.vbox(3); pv.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(pv); pv.add_child(UITheme.label("When power runs short", "body", 15, UITheme.DIM))
		var ph := UITheme.hbox(3); pv.add_child(ph); var g := ButtonGroup.new(); _prio.clear()
		for i in 3:
			var x := Button.new(); x.text = PRIORITY[i]; x.toggle_mode = true; x.button_group = g; x.add_theme_font_size_override("font_size", 15); x.add_theme_stylebox_override("normal", UITheme.box2(UITheme.BG, UITheme.LINE, 1, 9, 4)); x.add_theme_stylebox_override("pressed", UITheme.box2(UITheme.TEXT.darkened(0.12), UITheme.TEXT, 1, 9, 4))
			x.add_theme_stylebox_override("hover", UITheme.box2(UITheme.BG_3, UITheme.LINE, 1, 9, 4)); x.add_theme_stylebox_override("hover_pressed", UITheme.box2(UITheme.TEXT, UITheme.TEXT, 1, 9, 4))
			x.tooltip_text = ["Served first, always.", "Served after life support.", "Goes dark first when there is not enough for everybody."][i]
			x.pressed.connect(func() -> void: device.priority = i; Sfx.play("ui_click")); ph.add_child(x); _prio.append(x)
	if switchable():
		_switch = CheckButton.new(); _switch.text = "On"; _switch.add_theme_font_override("font", UITheme.font("bold")); _switch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_switch.toggled.connect(func(on: bool) -> void: device.on = on; Sfx.play("relay"); _refresh_status()); h.add_child(_switch)
	var end := Control.new(); end.custom_minimum_size.x = 2; h.add_child(end)
	return b
func switchable() -> bool: return float(device.def.get("watts", 0.0)) > 0.0 or not device.ports().is_empty()
func _refresh_status() -> void:
	if _state == null: return
	var w := Explain.why(device); var c := UITheme.level_color(w.level, UITheme.OK if device.active else UITheme.DIM)
	_bar.color = c; _state.text = w.text; _state.add_theme_color_override("font_color", UITheme.level_color(w.level)); _why.text = w.detail; _why.visible = w.detail != ""
	if _switch: _switch.set_pressed_no_signal(device.on); _switch.text = "On" if device.on else "Off"
	for i in _prio.size(): _prio[i].set_pressed_no_signal(i == device.priority)

## Name and condition, along the bottom.
func footer() -> HBoxContainer:
	var h := UITheme.hbox(10); h.add_child(UITheme.label("Name", "body", 16, UITheme.DIM))
	var e := LineEdit.new(); e.text = device.label; e.placeholder_text = device.def.get("name", ""); e.max_length = 28; e.custom_minimum_size.x = 280; h.add_child(e)
	var done := func(_t := "") -> void: device.label = e.text.strip_edges(); set_title(device.display_name())
	e.text_submitted.connect(func(_t: String) -> void: done.call(); e.release_focus()); e.focus_exited.connect(done)
	h.add_child(UITheme.gap())
	if device.hp < 0.999: h.add_child(UITheme.label("Condition %d%%" % int(device.hp * 100.0), "body", 16, UITheme.level_color(2 if device.hp < 0.3 else (1 if device.hp < 0.6 else 0), UITheme.DIM)))
	return h
