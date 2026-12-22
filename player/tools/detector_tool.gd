class_name ToolDetector
extends HeldTool
## Pulse metal detector. Clicks in the earphones and a needle that both speed up over buried metal (Game.sys("pois").buried_near).
## Right on top of a cache, on sand, hold the trigger to dig it out (pois.dig gives the items).

const RANGE := 10.0                           ## the coil hears metal this far
const DIG_REACH := 1.8                        ## horizontal metres from the cache to dig it
const DIG_TIME := 2.0
const BOTTOM := 2.4                           ## the diver must be this close to the sand to dig

var strength := 0.0                           ## 0..1, what the needle shows
var target := Vector3.INF                     ## nearest buried thing heard, or INF
var _poll := 0.0
var _click := 0.0
var _dig := 0.0
var _dust := 0.0
var _needle: Node3D
var _lamp: StandardMaterial3D
var _shown := 0.0

static func shell(k: MeshKit, m: Callable) -> void:
	k.box(Vector3(0.034, 0.100, 0.040), Vector3(0, -0.004, 0.004), m.call("rubber"), 0.010)
	k.box(Vector3(0.110, 0.080, 0.090), Vector3(0, 0.082, 0.0), m.call("paint_white"), 0.014).box(Vector3(0.114, 0.014, 0.094), Vector3(0, 0.048, 0.0), m.call("paint_orange"), 0.004)
	# the meter on the back, facing the diver
	k.cyl(0.035, 0.008, Vector3(0, 0.086, 0.046), m.call("brass"), Vector3(90, 0, 0), 24, 0.002).cyl(0.031, 0.006, Vector3(0, 0.086, 0.048), m.call("black"), Vector3(90, 0, 0), 24, 0.0)
	k.cyl(0.027, 0.0015, Vector3(0, 0.086, 0.0512), m.call("paint_white"), Vector3(90, 0, 0), 24, 0.0)
	for i in 7: k.box(Vector3(0.0016, 0.006, 0.001), Vector3(sin(-0.9 + 0.3 * i) * 0.021, 0.076 + cos(-0.9 + 0.3 * i) * 0.021, 0.0522), m.call("paint_dark"), 0.0, Vector3(0, 0, rad_to_deg(0.9 - 0.3 * i)))
	k.box(Vector3(0.010, 0.006, 0.001), Vector3(0.018, 0.093, 0.0522), m.call("paint_orange"), 0.0, Vector3(0, 0, -50))
	k.cyl(0.006, 0.012, Vector3(-0.040, 0.112, 0.020), m.call("paint_orange"), Vector3.ZERO, 12, 0.002).cyl(0.008, 0.010, Vector3(0.040, 0.112, 0.020), m.call("black"), Vector3.ZERO, 12, 0.002)
	# shaft and coil
	k.cyl(0.009, 0.32, Vector3(0, 0.060, -0.200), m.call("steel"), Vector3(-90 + 28, 0, 0), 10, 0.002)
	k.ring(0.080, 0.012, Vector3(0, -0.020, -0.360), m.call("paint_orange"), Vector3(28, 0, 0), 26, 8).cyl(0.066, 0.008, Vector3(0, -0.020, -0.360), m.call("paint_dark"), Vector3(28, 0, 0), 26, 0.002)
	k.tube(PackedVector3Array([Vector3(0.04, 0.090, 0.040), Vector3(0.07, 0.05, 0.07), Vector3(0.05, -0.08, 0.12), Vector3(0.02, -0.18, 0.15)]), 0.006, m.call("rubber"), 8, 0.04)

func build() -> void:
	rest = Vector3(0.150, -0.205, -0.340); tilt = Vector3(-8, 12, -2)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m); ToolShapes.fist(k, Transform3D(Basis.IDENTITY, Vector3(0, -0.012, 0.004)), 1.0, m, sleeve, false, 0.019, Vector3(0.20, -0.62, 0.72)); add_model(k)
	_needle = Node3D.new(); _needle.position = Vector3(0, 0.076, 0.0530); add_child(_needle)
	var n := MeshKit.new(); n.box(Vector3(0.0018, 0.024, 0.0012), Vector3(0, 0.012, 0), m.call("paint_orange"), 0.0).cyl(0.0035, 0.003, Vector3.ZERO, m.call("black"), Vector3(90, 0, 0), 8, 0.0); add_model(n, _needle)
	_lamp = ToolShapes.view("glow:7fe08a:0.2").duplicate(); var l := MeshKit.new(); l.cyl(0.0055, 0.006, Vector3(0.040, 0.1185, 0.020), _lamp, Vector3.ZERO, 10, 0.001); add_model(l)

## Where the coil is: a little ahead of the diver, low.
func coil() -> Vector3:
	var f := -player.global_basis.z; f.y = 0.0
	return player.global_position + (f.normalized() if f.length_squared() > 0.001 else Vector3.FORWARD) * 0.8

func _pois() -> Node:
	var p := Game.sys("pois")
	return p if p and p.has_method("buried_near") else null

## Listens for buried metal. A few times a second, not every tick.
func listen() -> void:
	target = Vector3.INF; strength = 0.0
	var p := _pois()
	if p == null: return
	var c := coil(); var best := INF
	for v: Variant in p.call("buried_near", c, RANGE):
		if v is Vector3 and (v as Vector3).distance_to(c) < best: best = (v as Vector3).distance_to(c); target = v
	if target != Vector3.INF: strength = clampf(1.0 - best / RANGE, 0.0, 1.0)

## On top of the cache, close to the bottom, on sand rather than rock: {ok, why}.
func can_dig() -> Dictionary:
	if target == Vector3.INF: return {"ok": false, "why": ""}
	var me := player.global_position; var flat := Vector2(target.x - me.x, target.z - me.z).length()
	if flat > DIG_REACH: return {"ok": false, "why": ""}
	var caves := Game.sys("caves"); var cave := caves != null and caves.has_method("inside") and bool(caves.inside(me))
	var ground := target.y if cave else WorldGen.height(me.x, me.z)
	if me.y - ground > BOTTOM: return {"ok": false, "why": "Get down to the sand."}
	if not cave and WorldGen.normal(target.x, target.z).y < 0.72: return {"ok": false, "why": "Rock here. It cannot be dug."}
	return {"ok": true, "why": ""}

## Digs the cache out. Returns the items it gave.
func dig() -> Dictionary:
	var p := _pois()
	if p == null or target == Vector3.INF: return {}
	var at := target; var got: Variant = p.call("dig", at); var items: Dictionary = got if got is Dictionary else {}
	var names := PackedStringArray()
	for id in items:
		var n := int(items[id])
		if n > 0: player.give(String(id), n); names.append("%d %s" % [n, Registry.item_name(String(id)).to_lower()])
	var fx := Game.sys("fx")
	if fx and fx.has_method("burst"): fx.burst("silt", at, Vector3.UP, 1.4)
	Sfx.play("step_sand", at)
	Events.toast.emit("Dug up: %s." % ", ".join(names) if not names.is_empty() else "Nothing down there but sand.", "good" if not names.is_empty() else "info")
	_poll = 0.0
	return items

func use(dt: float, primary: bool, _secondary: bool, _just: bool, _just2: bool) -> void:
	_poll -= dt
	if _poll <= 0.0: _poll = 0.2; listen()
	if strength > 0.02:
		_click -= dt
		if _click <= 0.0: _click = lerpf(0.9, 0.05, pow(strength, 1.3)); Sfx.play("detector_tick", null, lerpf(-14.0, -6.0, strength), lerpf(0.8, 1.6, strength))
	var d := can_dig()
	if primary and bool(d.ok):
		_dig += dt; working = 1.0; effort = 0.5; loud = 0.2; _dust -= dt
		if _dust <= 0.0:
			_dust = 0.4; var fx := Game.sys("fx")
			if fx and fx.has_method("burst"): fx.burst("silt", target, Vector3.UP, 0.5)
		if _dig >= DIG_TIME: _dig = 0.0; dig()
	else: _dig = maxf(0.0, _dig - dt * 2.0); working = 0.0; effort = 0.0; loud = 0.0

func animate(dt: float) -> void:
	_shown = lerpf(_shown, strength, 1.0 - exp(-6.0 * dt))
	var jitter := sin(Time.get_ticks_msec() * 0.05) * 0.04 * _shown
	_needle.rotation.z = lerpf(0.9, -0.9, _shown) + jitter
	_lamp.emission_energy_multiplier = 4.0 if _click > 0.0 and _click < 0.04 + 0.03 * strength else 0.2
	if working > 0.0: position += Vector3(0, -0.02, -0.03) * absf(sin(Time.get_ticks_msec() * 0.012))
func stow() -> void: _dig = 0.0; working = 0.0; effort = 0.0; loud = 0.0

func info() -> Dictionary:
	var d := can_dig(); var acts: Array = []; var lines: Array = []
	if bool(d.ok): acts.append(act("primary", "Hold to dig"))
	elif String(d.why) != "": lines.append(String(d.why))
	elif _pois() == null: lines.append("Nothing to hear here.")
	elif strength <= 0.0: lines.append("Quiet.")
	return {"title": "", "lines": lines, "actions": acts, "progress": clampf(_dig / DIG_TIME, 0.0, 1.0)}
