extends UIWindow
## Shared by the windows that belong to one machine: status line, switch, priority, name field, handbook link, closing when you drift away.
const Show := preload("res://ui/widgets/show.gd")
const Explain := preload("res://ui/widgets/explain.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const Lamp := preload("res://ui/widgets/lamp.gd")
const ControlRow := preload("res://ui/widgets/control_row.gd")
const REACH := 7.0
const PRIORITY := ["Life support", "Normal", "First to go"]

var device: Device
var _lamp: Control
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

## The top of every machine: lamp, state and reason, who gets power first, and the main switch.
func status_block(with_priority := true) -> PanelContainer:
	var b := UITheme.block(12.0); b.add_theme_stylebox_override("panel", UITheme.block_box(10.0, UITheme.FACE_2)); var h := UITheme.hbox(18); b.add_child(h)
	_lamp = Lamp.make(46.0); _lamp.pulse = true; h.add_child(_lamp)
	var v := UITheme.vbox(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; v.custom_minimum_size.y = 72; h.add_child(v)
	_state = UITheme.label("", "head", 32); v.add_child(_state); _why = UITheme.text(""); v.add_child(_why)
	if with_priority and float(device.def.get("watts", 0.0)) > 0.0:
		var pv := UITheme.vbox(4); pv.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(pv); pv.add_child(UITheme.label("When power runs short"))
		var ph := UITheme.hbox(3); pv.add_child(ph); var g := ButtonGroup.new(); _prio.clear()
		for i in 3:
			var x := Button.new(); x.text = PRIORITY[i]; x.toggle_mode = true; x.button_group = g
			x.tooltip_text = ["Served first, always.", "Served after life support.", "Goes dark first when there is not enough for everybody."][i]
			x.pressed.connect(func() -> void: device.priority = i; Sfx.play("ui_click")); ph.add_child(x); _prio.append(x)
	if switchable():
		_switch = CheckButton.new(); _switch.theme_type_variation = "BigSwitch"; _switch.text = "On"; _switch.custom_minimum_size.x = 126; _switch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_switch.toggled.connect(func(on: bool) -> void: device.on = on; Sfx.play("relay"); _refresh_status()); h.add_child(_switch)
	return b
func switchable() -> bool: return float(device.def.get("watts", 0.0)) > 0.0 or not device.ports().is_empty()
func _refresh_status() -> void:
	if _state == null: return
	var w := Explain.why(device)
	_lamp.put(int(w.level) if w.level > 0 or device.active else -1)
	if _state.text != w.text: _state.text = w.text; _why.text = w.detail; _why.visible = w.detail != ""
	elif _why.text != w.detail: _why.text = w.detail; _why.visible = w.detail != ""
	if _switch: _switch.set_pressed_no_signal(device.on); _switch.text = "On" if device.on else "Off"
	for i in _prio.size(): _prio[i].set_pressed_no_signal(i == device.priority)

## Name and condition, along the bottom.
func footer() -> HBoxContainer:
	var h := UITheme.hbox(10)
	if not device.controls().any(func(c: Dictionary) -> bool: return c.key == "name"): _name_field(h)          # a helm names the boat, and one name field is enough
	h.add_child(UITheme.gap())
	if device.hp < 0.999: h.add_child(UITheme.label("Condition %d%%" % int(device.hp * 100.0), "body", 18, UITheme.ink_level(2 if device.hp < 0.3 else (1 if device.hp < 0.6 else 0), UITheme.INK_DIM)))
	return h
func _name_field(h: HBoxContainer) -> void:
	h.add_child(UITheme.label("Name"))
	var e := LineEdit.new(); e.text = device.label; e.placeholder_text = device.def.get("name", ""); e.max_length = 28; e.custom_minimum_size.x = 320; h.add_child(e)
	var done := func(_t := "") -> void: device.label = e.text.strip_edges(); set_title(device.display_name())
	e.text_submitted.connect(func(_t: String) -> void: done.call(); e.release_focus()); e.focus_exited.connect(done)
