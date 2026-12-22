extends Control
## A gas mixture as one bar cut into its gases, with the shares written on it.
const Show := preload("res://ui/widgets/show.gd")
const LEAST := 0.004
var _f := PackedFloat32Array([0, 0, 0, 0, 0])
var _none := true
var empty_text := "Empty"

func _init() -> void: custom_minimum_size = Vector2(200, 34); size_flags_horizontal = Control.SIZE_EXPAND_FILL
func put(m: GasMix) -> void:
	var f := PackedFloat32Array(); var none := m == null or m.total() < 0.005
	for i in Defs.GAS_COUNT: f.append(0.0 if none else snappedf(m.fraction(i), 0.001))
	if f != _f or none != _none: _f = f; _none = none; tooltip_text = "" if none else Show.mix(m, 5); queue_redraw()
func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size); draw_rect(r, UITheme.BG)
	if _none: draw_string(UITheme.font("body"), Vector2(12, size.y * 0.5 + 6), empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.DIM)
	else:
		var x := 0.0
		for i: int in [Defs.Gas.O2, Defs.Gas.N2, Defs.Gas.HE, Defs.Gas.H2, Defs.Gas.CO2]:
			if _f[i] < LEAST: continue
			var w := maxf(_f[i] * size.x, 3.0); var c: Color = Defs.GAS_COLORS[i].lerp(UITheme.BG_2, 0.28); draw_rect(Rect2(x, 0, w - 1.0, size.y), c)
			var pc := _f[i] * 100.0; var t := "%s %s%%" % [Show.SHORT[i], ("%d" % roundi(pc)) if pc >= 9.95 else "%.1f" % pc]; var f := UITheme.font("bold"); var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			if tw + 14.0 < w: draw_string(f, Vector2(x + 8.0, size.y * 0.5 + 6.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("07100f"))
			x += w
	draw_rect(r.grow(-0.5), Color("2b2820"), false, 2.0)
