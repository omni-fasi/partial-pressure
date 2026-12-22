extends VBoxContainer
## One setting of a machine, built from an entry of Device.controls(): toggle, slider, number, text, enum or action.
var device: Device
var spec := {}
var _toggle: CheckButton
var _slider: HSlider
var _field: LineEdit
var _option: OptionButton
var _picks: Array[Button] = []
var _note: Label
var _quiet := false
var _unit := 1.0                       ## kPa in one of the units shown: whole pressures are in bar like on the dials, single gases in kPa

static func make(d: Device, c: Dictionary) -> Control:
	var r: Control = load("res://ui/widgets/control_row.gd").new(); r.device = d; r.spec = c; r.add_theme_constant_override("separation", 6); r._build(); r.refresh()
	return r
func _apply(v: Variant) -> void:
	if _quiet: return
	device.set_control(spec.key, v)

func _build() -> void:
	match String(spec.type):
		"toggle":
			_toggle = CheckButton.new(); _toggle.text = spec.label; _toggle.toggled.connect(func(on: bool) -> void: if not _quiet: Sfx.play("relay"); _apply(on)); add_child(_toggle)
		"action": var b := UITheme.button(spec.label, func() -> void: _apply(true)); b.custom_minimum_size.y = 44; add_child(b)
		"text":
			add_child(UITheme.label(spec.label)); _field = LineEdit.new(); _field.max_length = int(spec.get("max", 24)); _field.placeholder_text = str(spec.get("placeholder", "")); add_child(_field)
			_field.text_submitted.connect(func(_t: String) -> void: _field.release_focus()); _field.focus_exited.connect(func() -> void: _apply(_field.text.strip_edges()); refresh())
		"enum":
			add_child(UITheme.label(spec.label)); var o: Array = spec.options; var letters := 0
			for x in o: letters += str(x).length() + 3
			if o.size() <= 4 and letters <= 42:
				var h := UITheme.hbox(3); var g := ButtonGroup.new(); add_child(h)
				for x in o:
					var b := Button.new(); b.text = str(x); b.toggle_mode = true; b.button_group = g; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					b.pressed.connect(func() -> void: Sfx.play("ui_click"); _apply(x)); h.add_child(b); _picks.append(b)
			else:
				_option = OptionButton.new(); add_child(_option)
				for x in o: _option.add_item(str(x))
				_option.item_selected.connect(func(i: int) -> void: Sfx.play("ui_click"); _apply(o[i]))
		_:
			if spec.get("unit", "") == "kPa" and float(spec.get("max", 0.0)) > 400.0: _unit = 100.0
			var h := UITheme.hbox(8); add_child(h)
			var l := UITheme.text(spec.label); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(l)
			_field = LineEdit.new(); _field.custom_minimum_size = Vector2(96, 0); _field.alignment = HORIZONTAL_ALIGNMENT_RIGHT; _field.add_theme_font_override("font", UITheme.font("mono_bold")); _field.add_theme_constant_override("minimum_character_width", 0)
			_field.select_all_on_focus = true; _field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_field.text_submitted.connect(func(_t: String) -> void: _typed(); _field.release_focus()); _field.focus_exited.connect(_typed); h.add_child(_field)
			var u := UITheme.label("bar" if _unit > 1.0 else spec.get("unit", "")); u.custom_minimum_size.x = 38; u.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(u)
			if spec.type == "slider":
				_slider = HSlider.new(); _slider.min_value = spec.get("min", 0.0); _slider.max_value = spec.get("max", 100.0); _slider.step = spec.get("step", 1.0); _slider.custom_minimum_size.y = 34
				_slider.value_changed.connect(func(v: float) -> void: if not _quiet: _apply(v); refresh()); add_child(_slider)
			if _unit > 1.0: _note = UITheme.label("", "body", 18, UITheme.INK_DIM); add_child(_note)

func _typed() -> void:
	var t := _field.text.strip_edges().replace(",", ".")
	if t.is_valid_float(): _apply(clampf(snappedf(t.to_float() * _unit, spec.get("step", 0.001)), spec.get("min", -1e9), spec.get("max", 1e9)))
	refresh()

static func number(v: float, step: float) -> String:
	if step >= 1.0 or is_equal_approx(v, roundf(v)): return "%d" % int(roundf(v))
	return "%.1f" % v if step >= 0.1 else "%.2f" % v

## Shows what the machine holds now, unless the player is in the middle of changing it.
func refresh() -> void:
	var v: Variant = device.get_control(spec.key); _quiet = true
	if _toggle: _toggle.set_pressed_no_signal(v == true or (v is float or v is int) and float(v) > 0.5)
	elif _option or not _picks.is_empty():
		var o: Array = spec.options; var i: int = int(v) if v is int and not o.has(v) else o.find(v)
		if _option and not _option.get_popup().visible and i >= 0: _option.select(i)
		for k in _picks.size(): _picks[k].set_pressed_no_signal(k == i)
	elif _field and spec.type == "text":
		if not _field.has_focus() and _field.text != str(v if v != null else ""): _field.text = str(v if v != null else "")
	elif _field:
		var f: float = float(v) if v is float or v is int else 0.0
		if not _field.has_focus(): _field.text = "%.2f" % (f / _unit) if _unit > 1.0 else number(f, float(spec.get("step", 0.1)))
		if _slider: _slider.set_value_no_signal(f)
		if _note: _note.text = "Like the sea at %d m" % int((f - Defs.ATM) / Defs.RHO_G) if f > Defs.ATM + 5.0 else "One atmosphere" if f > Defs.ATM - 6.0 else ""
	_quiet = false
