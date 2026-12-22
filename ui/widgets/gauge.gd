extends Control
## Round brass gauge with a needle, like the ones on the bottle station.
##   var g := Gauge.make("Charge", 0, 100, "%", 170); g.bands = [[0, 15, 2]]; g.put(72)
## The dial is drawn once; the needle is a node of its own that only turns, so a live gauge costs next to nothing.
const START := 0.75 * PI               ## lowest reading, down left
const SWEEP := 1.5 * PI
var lo := 0.0
var hi := 100.0
var label := ""                        ## under the hub, on the dial
var unit := ""
var bands: Array = []                  ## [[from, to, level]]: level 0 green, 1 amber, 2 red, painted along the scale
var numbers := true
var value := 0.0
var _needle: Needle
var _at := 0.0                         ## where the needle stands, 0..1
var _to := 0.0
var _speed := 0.0
var _first := true

static func make(label_: String, lo_: float, hi_: float, unit_ := "", px := 160.0) -> Control:
	var g: Control = load("res://ui/widgets/gauge.gd").new(); g.label = label_; g.lo = lo_; g.hi = hi_; g.unit = unit_; g.custom_minimum_size = Vector2(px, px); return g
func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER; size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_needle = Needle.new(); add_child(_needle); set_process(false); resized.connect(_place)
func _place() -> void: _needle.position = size * 0.5; _needle.r = minf(size.x, size.y) * 0.5; _needle.queue_redraw(); _turn()
func scale_to(lo_: float, hi_: float, bands_: Array) -> void:
	if lo_ != lo or hi_ != hi or bands_ != bands: lo = lo_; hi = hi_; bands = bands_; queue_redraw()
func put(v: float) -> void:
	value = v; _to = clampf((v - lo) / maxf(hi - lo, 1e-6), -0.02, 1.02)
	if _first: _first = false; _at = 0.0 if is_visible_in_tree() else _to; _turn()       # a window's needles swing up when it opens
	if absf(_to - _at) > 0.0015: set_process(true)
func _process(dt: float) -> void:                      # a needle has weight: it goes a little past and settles
	dt = minf(dt, 0.05); _speed += ((_to - _at) * 90.0 - _speed * 14.0) * dt; _at += _speed * dt
	if absf(_to - _at) < 0.001 and absf(_speed) < 0.004: _at = _to; _speed = 0.0; set_process(false)
	_turn()
func _turn() -> void: _needle.rotation = START + SWEEP * _at

## Round steps for the numbers: about five of them.
static func step_for(span: float) -> float:
	var p := pow(10.0, floorf(log(maxf(span, 1e-6)) / log(10.0)))
	for k: float in [0.1, 0.2, 0.25, 0.5, 1.0]: if span / (k * p) <= 5.05: return k * p
	return 2.0 * p
func _draw() -> void:
	var c := size * 0.5; var r := minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(c + Vector2(0, 2), r + 1.0, Color(0, 0, 0, 0.35), true, -1.0, true); draw_circle(c, r, Color("2c2415"), true, -1.0, true)
	draw_circle(c, r * 0.985, UITheme.BRASS.darkened(0.12), true, -1.0, true)
	for i in 3: draw_arc(c, r * 0.94, PI * (1.0 + i * 0.07), PI * (1.72 - i * 0.07), 40, Color(1.0, 0.93, 0.70, 0.30), r * 0.07, true)      # light from the upper left
	draw_arc(c, r * 0.94, PI * 0.10, PI * 0.62, 32, Color(0.22, 0.13, 0.02, 0.35), r * 0.07, true)
	draw_circle(c, r * 0.885, Color("2c2415"), true, -1.0, true); draw_circle(c, r * 0.86, Color("d8ccad"), true, -1.0, true); draw_circle(c + Vector2(0, r * 0.012), r * 0.845, Color("f0e7d0"), true, -1.0, true)
	var out := r * 0.80; var a := func(v: float) -> float: return START + SWEEP * clampf((v - lo) / maxf(hi - lo, 1e-6), 0.0, 1.0)
	for b: Array in bands: draw_arc(c, out - r * 0.045, a.call(float(b[0])), a.call(float(b[1])), 40, [Color("4c8c5b"), Color("e0a02a"), Color("c23420")][int(b[2])], r * 0.09, true)
	var st := step_for(hi - lo); var ink := Color("1d1b15"); var f := UITheme.font("head"); var fs := maxi(roundi(r * 0.21), 18); var n := roundi((hi - lo) / st)
	for i in n * 5 + 1:
		var v := lo + st * i / 5.0
		if v > hi + st * 0.01: break
		var d := Vector2.from_angle(a.call(v)); var big := i % 5 == 0; draw_line(c + d * out, c + d * (out - r * (0.13 if big else 0.07)), ink, 2.4 if big else 1.2, true)
		if big and numbers and (r > 62.0 or i % 10 == 0):
			var t := ("%d" % roundi(v)) if st >= 1.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v; var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, c + d * (out - r * 0.27) + Vector2(-w * 0.5, fs * 0.34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	if unit != "": draw_string(f, c + Vector2(-r * 0.4, r * 0.44), unit, HORIZONTAL_ALIGNMENT_CENTER, r * 0.8, fs, Color("4d4838"))
	if label != "": draw_string(f, c + Vector2(-r * 0.5, r * 0.66), label.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r, fs, ink)

class Needle extends Control:
	var r := 80.0
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var l := r * 0.70
		draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.20, -r * 0.045 + 2), Vector2(l, 1), Vector2(l, 3), Vector2(-r * 0.20, r * 0.045 + 3)]), Color(0, 0, 0, 0.22))
		draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.20, -r * 0.05), Vector2(l, -0.9), Vector2(l, 0.9), Vector2(-r * 0.20, r * 0.05)]), Color("1b1a16"))
		draw_colored_polygon(PackedVector2Array([Vector2(l * 0.55, -r * 0.022), Vector2(l, -0.9), Vector2(l, 0.9), Vector2(l * 0.55, r * 0.022)]), Color("d2491f"))
		draw_circle(Vector2.ZERO, r * 0.115, Color("1b1a16"), true, -1.0, true); draw_circle(Vector2.ZERO, r * 0.075, UITheme.BRASS, true, -1.0, true)
