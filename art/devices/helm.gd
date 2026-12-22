extends DeviceVisual
## Pilot's console: yoke, big depth gauge, turning compass card, throttle, a small amber terminal and a strip of six lamps on top.
## Pilot sits on the +Z side. Until the boat is started only one lamp burns; the start wakes the strip lamp by lamp and swings the needles.
const B := preload("res://art/devices/lib_b.gd")
var _yoke: Node3D
var _depth: DevDial
var _scale := 10                                       ## the depth dial's printed multiplier: 0 to 50 m, then more
var _bar: DevDial
var _card: Node3D
var _lever: Node3D
var _lamp: DevLamp
var _screen: DevScreen
var _strip: Array[DevLamp] = []
var _boat_state := ""
var _yaw := 0.0
var _turn := 0.0
var _pos := Vector3.ZERO
var _speed := 0.0
var _wait := 0.0
var _primed := false

func build() -> void:
	B.parts(self, "helm", _make)
	_yoke = B.part(self, "helm_yoke", func(k: MeshKit) -> void:
		k.cyl(0.05, 0.05, Vector3.ZERO, "steel_dark", Vector3(90, 0, 0), 20, 0.008); k.cyl(0.035, 0.012, Vector3(0, 0, 0.03), "paint_orange", Vector3(90, 0, 0), 16, 0.003)
		k.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(-0.16, -0.02, 0), Vector3(-0.19, 0.12, 0.0)]), 0.014, "steel", 10, 0.05); k.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.16, -0.02, 0), Vector3(0.19, 0.12, 0.0)]), 0.014, "steel", 10, 0.05)
		for s in [-1.0, 1.0]: k.capsule(0.022, 0.14, Vector3(0.186 * s, 0.1, 0), "rubber", Vector3(0, 0, -12.0 * s), 12); k.cyl(0.008, 0.012, Vector3(0.196 * s, 0.17, 0.008), B.red(), Vector3(60, 0, 0), 8, 0.002), Vector3(0, 0.93, 0.37), Vector3(-14, 0, 0))
	_depth = B.dial(self, Vector3(-0.32, 1.155, -0.115), 0.1, "m", 0.85, Vector3(-8, 0, 0), 0.35, true); _bar = B.dial(self, Vector3(0.36, 1.18, -0.118), 0.062, "volt", 0.0, Vector3(-8, 0, 0), 0.8, true)
	_card = B.part(self, "helm_card", func(k: MeshKit) -> void:
		k.cyl(0.082, 0.006, Vector3.ZERO, "black", Vector3.ZERO, 32, 0.0)
		for i in 24: var a := TAU * i / 24.0; k.box(Vector3(0.0025, 0.001, 0.014 if i % 6 == 0 else 0.008), Vector3(sin(a) * 0.073, 0.0035, -cos(a) * 0.073), "paint_white", 0.0, Vector3(0, -rad_to_deg(a), 0))
		for i in 4: var a := TAU * i / 4.0; DevKit.text(k, "NESW"[i], Vector3(sin(a) * 0.05, 0.0035, -cos(a) * 0.05), Vector3(-90, 0, 0) if i == 0 else Vector3(-90, -90.0 * i, 0), 0.032, Color(1.0, 0.5, 0.15) if i == 0 else DevKit.CHALK), Vector3(0, 1.048, -0.055), Vector3.ZERO, false)
	_lever = B.part(self, "helm_lever", func(k: MeshKit) -> void: k.box(Vector3(0.016, 0.16, 0.012), Vector3(0, 0.08, 0), "steel", 0.003); k.sphere(0.024, Vector3(0, 0.17, 0), "paint_orange", 12), Vector3(0.43, 0.87, 0.16))
	_lamp = B.lamp(self, Vector3(0.52, 1.22, -0.124), 0.015, Vector3(-8, 0, 0))
	_screen = DevScreen.make(self, Vector2(0.27, 0.15), 14, 5, Vector3(0.09, 1.175, -0.107), Vector3(-8, 0, 0))
	for i in 6: _strip.append(B.lamp(self, Vector3(-0.35 + 0.14 * i, 1.330, -0.113), 0.015, Vector3(-8, 0, 0)))
	_print(0.0, 0.0, 0.0, 1.0)

func _print(depth: float, heading: float, knots: float, volts: float) -> void:
	_screen.pair(0, "DEPTH", "%d m" % int(depth), DevScreen.BRIGHT); _screen.pair(1, "HEADING", "%03d" % (int(heading) % 360)); _screen.pair(2, "SPEED", "%.1f m/s" % knots); _screen.pair(3, "POWER", "%d%%" % int(volts * 100.0), DevScreen.NORMAL if volts > 0.95 else DevScreen.C_RED); _screen.bar(4, 0, 14, volts); _screen.commit()

func refresh(dt: float) -> void:
	if device == null: B.follow(_lamp, device, dt)
	_screen.step(dt); _depth.step(dt); _bar.step(dt)
	if device == null: return
	var s := device.structure; var fwd := -s.xform.basis.z; var yaw := atan2(fwd.x, -fwd.z); var at := s.xform.origin
	if not _primed: _primed = true; _yaw = yaw; _pos = at
	var ease_ := 1.0 - exp(-4.0 * dt)
	_turn = lerpf(_turn, clampf(angle_difference(_yaw, yaw) / maxf(dt, 0.001), -1.0, 1.0), ease_); _yaw = yaw
	var v := (at - _pos) / maxf(dt, 0.001); _pos = at; _speed = lerpf(_speed, minf(v.length(), 20.0), ease_ * 0.6); var b := SubBody.of(s)
	if b: _speed = absf(b.speed)
	_yoke.rotation.z = -_turn * 1.1; _card.rotation.y = yaw + device.xform.basis.get_euler().y
	_lever.rotation.x = lerpf(_lever.rotation.x, -clampf(v.dot(fwd) * 0.14, -0.6, 0.6), ease_ * 0.5)
	var depth := maxf(0.0, -device.world_pos().y); var up: bool = device.state.get("started", true); var going := b != null and b.starter.running()
	if depth > _scale * 5.0 or _scale > 10 and depth < _scale * 1.6: _scale = 10 if depth < 45.0 else (20 if depth < 90.0 else (50 if depth < 220.0 else 100))
	var real := depth / (_depth.times(_scale)._times * 5.0)
	_depth.value = b.starter.needle(real) if going else (real if up else 0.0); _bar.value = b.starter.needle(device.powered) if going else (device.powered if up else 0.0)
	_lamps(b, up, going, dt)
	_screen.lit = device.powered > 0.2 and (up or going and b.starter.share() > 0.3); _wait -= dt
	if _wait <= 0.0: _wait = 0.25; _print(depth, fposmod(rad_to_deg(yaw), 360.0), _speed, device.powered)

## Power, hull, air, trim, drive, water: green when fine, amber when it wants looking at. Before the start one amber lamp asks for it.
func _lamps(b: SubBody, up: bool, going: bool, dt: float) -> void:
	if up or going: B.follow(_lamp, device, dt)
	else: _lamp.set_state(DevKit.AMBER if device.powered > 0.2 else DevKit.OFF, true); _lamp.step(dt)
	var lit := b.starter.lamps() if going else (6 if up and device.powered > 0.2 else 0)
	for i in 6:
		var l := _strip[i]; var good := true
		if b and lit > i:
			match i:
				0: good = b.energy().charge > 0.15
				1: good = minf(b.margin, b.margin_up) > 14.0
				2: good = b._tanks.is_empty() or b._tanks.any(func(t: Device) -> bool: return t.call("can_blow"))
				3: good = b.trim_angles().length() < 12.0
				4: good = not b._engines.is_empty() and b._engines.all(func(e: RefCounted) -> bool: return e.dev.ready())
				5: good = b.flood_kg < 500.0
		l.set_state(DevKit.OFF if i >= lit else (DevKit.GREEN if good else DevKit.AMBER)); l.step(dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	var side := Vector3(0, -90, 0)                       # outline drawn in (z, y)
	var body := PackedVector2Array([Vector2(-0.4, 0.06), Vector2(0.06, 0.06), Vector2(0.1, 0.5), Vector2(0.3, 0.7), Vector2(0.3, 0.77), Vector2(-0.1, 1.0), Vector2(-0.4, 1.0)])
	B.prism(k, body, 1.12, Vector3.ZERO, "paint_white", side, 0.015)
	for s in [-1.0, 1.0]: B.prism(k, PackedVector2Array([Vector2(-0.43, 0.0), Vector2(0.1, 0.0), Vector2(0.14, 0.5), Vector2(0.34, 0.69), Vector2(0.34, 0.8), Vector2(-0.08, 1.04), Vector2(-0.14, 1.3), Vector2(-0.38, 1.3), Vector2(-0.43, 1.24)]), 0.035, Vector3(0.58 * s, 0, 0), "paint_orange", side, 0.008)
	# instrument panel, leaning back 8 degrees, and sun visor
	k.box(Vector3(1.12, 0.29, 0.2), Vector3(0, 1.145, -0.22), "paint_dark", 0.01, Vector3(-8, 0, 0)); k.box(Vector3(1.12, 0.014, 0.12), Vector3(0, 1.296, -0.13), "paint_dark", 0.003, Vector3(6, 0, 0))
	B.bolt_rect(d, Vector2(1.08, 0.25), 5, 2, Vector3(0, 1.16, -0.119), 0.007, "steel", Vector3(-8, 0, 0)); DevKit.frame(k, Vector2(0.31, 0.19), Vector3(0.09, 1.175, -0.115), Vector3(-8, 0, 0), 0.02, 0.016, "steel_dark")
	B.plate(d, "DEPTH", Vector3(-0.47, 1.23, -0.12), 0.014, Vector3(-8, 0, 0)); B.plate(d, "BUS", Vector3(0.36, 1.095, -0.112), 0.012, Vector3(-8, 0, 0))
	for i in 5: DevKit.toggle(d, Vector3(-0.51 + 0.02 * (i / 5) + 0.0, 1.07 + 0.0 * i, -0.105) + Vector3(0.028 * i, 0, 0), Vector3(-8, 0, 0), i != 2)
	k.box(Vector3(0.94, 0.085, 0.05), Vector3(0, 1.330, -0.145), "paint_white", 0.012, Vector3(-8, 0, 0)); k.box(Vector3(0.96, 0.012, 0.056), Vector3(0, 1.370, -0.150), "paint_orange", 0.003, Vector3(-8, 0, 0))
	for i in 6: B.text(d, ["POWER", "HULL", "AIR", "TRIM", "DRIVE", "DRY"][i], Vector3(-0.35 + 0.14 * i, 1.356, -0.1215), 0.014, Vector3(-8, 0, 0))
	# desk: slope is 30 degrees back from flat
	var o := k.xf; var o2 := d.xf; var desk := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-60.1)), Vector3(0, 0.885, 0.1)); k.xf = o * desk; d.xf = o2 * desk
	k.box(Vector3(1.06, 0.4, 0.012), Vector3(0, 0, 0.004), "paint_teal", 0.004)
	k.box(Vector3(0.1, 0.24, 0.02), Vector3(0.43, 0.0, 0.018), "paint_dark", 0.004); k.box(Vector3(0.022, 0.2, 0.004), Vector3(0.43, 0.0, 0.029), "black", 0.0)
	for i in 5: d.box(Vector3(0.016, 0.003, 0.002), Vector3(0.462, -0.08 + 0.04 * i, 0.029), "paint_white", 0.0)
	B.text(d, "AHEAD", Vector3(0.36, 0.09, 0.0105), 0.014, Vector3.ZERO, DevKit.CHALK); B.text(d, "ASTERN", Vector3(0.355, -0.09, 0.0105), 0.014, Vector3.ZERO, DevKit.CHALK)
	for r in 2: for i in 4: k.box(Vector3(0.042, 0.036, 0.012), Vector3(-0.47 + 0.058 * i, 0.06 - 0.056 * r, 0.015), ["paint_white", "paint_white", "paint_orange", "paint_dark"][(i + r) % 4], 0.004)
	B.plate(d, "BALLAST", Vector3(-0.383, 0.115, 0.01), 0.013); B.plate(d, "LAMPS", Vector3(-0.4, -0.05, 0.01), 0.013)
	for i in 3: DevKit.knob(k, 0.017, Vector3(-0.46 + 0.07 * i, -0.105, 0.01), Vector3.ZERO, "black", -50.0 + 45.0 * i)
	k.xf = o; d.xf = o2
	# compass binnacle, yoke column
	k.lathe(PackedVector2Array([Vector2(0.11, 0.9), Vector2(0.11, 1.02), Vector2(0.1, 1.045), Vector2(0.088, 1.05), Vector2(0.086, 1.035), Vector2(0.0, 1.035)]), Vector3(0, 0, -0.055), "brass", Vector3.ZERO, 28)
	k.tube(PackedVector3Array([Vector3(0, 0.72, 0.12), Vector3(0, 0.88, 0.2), Vector3(0, 0.925, 0.36)]), 0.032, "steel_dark", 14, 0.07); k.lathe(PackedVector2Array([Vector2(0.075, 0.0), Vector2(0.06, 0.03), Vector2(0.045, 0.06)]), Vector3(0, 0.82, 0.165), "rubber", Vector3(30, 0, 0), 18)
	# knee side: kick plate, vents, footrest, cable
	DevKit.cover(k, Vector2(0.5, 0.32), Vector3(0, 0.3, 0.079), Vector3(5, 0, 0), "paint_white", 4, 3); for s in [-1.0, 1.0]: B.louvres(k, Vector2(0.18, 0.26), 6, Vector3(0.41 * s, 0.3, 0.083), "paint_white", Vector3(5, 0, 0))
	k.tube(PackedVector3Array([Vector3(-0.56, 0.1, 0.1), Vector3(-0.56, 0.1, 0.24), Vector3(0.56, 0.1, 0.24), Vector3(0.56, 0.1, 0.1)]), 0.016, "steel", 8, 0.05); k.box(Vector3(1.1, 0.05, 0.004), Vector3(0, 0.735, 0.302), "hazard", 0.0)
	B.ports(k, def, {"power": 0.0})
