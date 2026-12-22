extends "res://main/menu_kit.gd"
## The menu pieces for enamel windows: same calls as main/menu_kit.gd (preload this one inside ui/windows), dark ink instead of cream.
static func section(title: String, size := 26, above := 6) -> MarginContainer:
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_top", above)
	var h := UITheme.hbox(12); m.add_child(h); var l := UITheme.label(title, "head", size); l.uppercase = true; h.add_child(l)
	var line := UITheme.rule(); grow(line); line.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(line)
	return m
static func cell(t: String, width: float, kind := "mono", size := 18, color := UITheme.INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UITheme.label(t, kind, size, color); l.custom_minimum_size.x = width; l.horizontal_alignment = align; l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l
static func put(l: Label, t: String, color := UITheme.INK) -> void:
	if l.text != t: l.text = t
	if l.get_theme_color("font_color") != color: l.add_theme_color_override("font_color", color)
static func slider(lo: float, hi: float, step: float, value: float, show: Callable, changed: Callable) -> HBoxContainer:
	var h := UITheme.hbox(14); var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = value; grow(s)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.custom_minimum_size = Vector2(200, 34); h.add_child(s)
	var l := cell(show.call(value), 88, "mono", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_RIGHT); h.add_child(l)
	s.value_changed.connect(func(v: float) -> void: l.text = show.call(v); changed.call(v))
	return h
