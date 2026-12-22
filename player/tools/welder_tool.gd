class_name ToolWelder
extends HeldTool
## Repairs hull panels (torn ones too), machines and broken lines. Free, but it takes time you may not have.
## On a frame with every part in it, it closes the casing: the arc runs along the seam by itself, the hand only has to stay there.

const RANGE := 3.0
const PANEL_RATE := 0.13                      ## share of a panel per second
const DEVICE_RATE := 0.20
const LINE_TIME := 1.6
var _arc: OmniLight3D
var _sparks: GPUParticles3D
var _bead: MeshInstance3D
var _flame: StandardMaterial3D
var _end := Vector3.ZERO
var _normal := Vector3.UP
var _on := false
var _aim := {}
var _aim_in := 0.0
var _line := 0
var _line_t := 0.0
var _was_done := true
var _was_on: Variant = null                   ## what was welded last tick: "Sound again." only for the thing that was mended
var _loop: AudioStreamPlayer3D
var _t := 0.0
var _puff := 0.0                              ## seconds to the next world burst: ten a second is plenty of smoke at arm's length

static func shell(k: MeshKit, m: Callable) -> void:
	k.box(Vector3(0.036, 0.115, 0.046), Vector3(0, -0.004, 0.004), m.call("rubber"), 0.010, Vector3(-9, 0, 0))
	k.box(Vector3(0.060, 0.062, 0.130), Vector3(0, 0.084, -0.005), m.call("paint_yellow"), 0.014).box(Vector3(0.063, 0.014, 0.100), Vector3(0, 0.070, -0.005), m.call("paint_dark"), 0.003)
	k.cyl(0.018, 0.050, Vector3(0, 0.086, -0.090), m.call("brass"), Vector3(90, 0, 0), 6, 0.003)
	k.tube(PackedVector3Array([Vector3(0, 0.086, -0.110), Vector3(0, 0.092, -0.215), Vector3(0, 0.055, -0.300)]), 0.0095, m.call("copper"), 12, 0.06)
	k.cyl(0.0165, 0.052, Vector3(0, 0.066, -0.282), m.call("tint:paint_white:d9d2c2"), Vector3(66, 0, 0), 16, 0.003).cyl(0.0085, 0.022, Vector3(0, 0.050, -0.311), m.call("copper"), Vector3(66, 0, 0), 12, 0.002, 0.005)
	k.capsule(0.030, 0.150, Vector3(0.054, 0.070, 0.010), m.call("tint:paint_white:3f7a8c"), Vector3(90, 0, 0), 18).cyl(0.012, 0.024, Vector3(0.054, 0.070, -0.074), m.call("brass"), Vector3(90, 0, 0), 10, 0.003)
	k.box(Vector3(0.026, 0.012, 0.030), Vector3(0.034, 0.080, 0.010), m.call("steel_dark"), 0.002)
	k.cyl(0.0165, 0.012, Vector3(-0.036, 0.092, 0.020), m.call("brass"), Vector3(0, 0, 90), 16).cyl(0.013, 0.003, Vector3(-0.0425, 0.092, 0.020), m.call("paint_white"), Vector3(0, 0, 90), 16, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.080, 0.058), Vector3(0.010, 0.070, 0.110), Vector3(0.050, -0.060, 0.150), Vector3(0.090, -0.230, 0.180)]), 0.0095, m.call(ToolShapes.HOSE), 9, 0.05)
	k.tube(PackedVector3Array([Vector3(0, 0.054, -0.040), Vector3(0, 0.018, -0.052), Vector3(0, 0.002, -0.026), Vector3(0, 0.008, -0.012)]), 0.0045, m.call("steel_dark"), 8, 0.012)

func build() -> void:
	rest = Vector3(0.195, -0.215, -0.450); tilt = Vector3(4, 8, 0); muzzle = Vector3(0, 0.046, -0.322)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m); ToolShapes.fist(k, Transform3D.IDENTITY, 1.0, m, sleeve, true); add_model(k)
	_flame = ToolShapes.view("glow:bfe0ff:1.0").duplicate(); _flame.emission_energy_multiplier = 0.0; _flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _flame.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var g := MeshKit.new(); g.lathe(PackedVector2Array([Vector2(0.0055, 0), Vector2(0.0085, 0.014), Vector2(0.0, 0.060)]), Vector3(0, 0.048, -0.318), _flame, Vector3(-114, 0, 0), 10, true)
	_bead = add_model(g); _bead.visible = false
	_arc = glint(Color(0.72, 0.86, 1.0), 6.0); _sparks = particles(48, 0.55, spark_mesh(Color(1.0, 0.82, 0.5), 7.0, Vector3(0.004, 0.028, 0.004)), 4.2, -4.0, 70.0)

func use(dt: float, primary: bool, _secondary: bool, _just: bool, _just2: bool) -> void:
	_on = primary; eased(primary, dt); effort = 0.10 * working; loud = 0.45 * working
	if primary and _loop == null: _loop = Sfx.attach_loop("weld_loop", self)
	elif not primary and _loop: _loop.queue_free(); _loop = null
	var shut := _casing()
	_aim_in -= dt
	if primary or _aim_in <= 0.0: _aim_in = 0.12; _aim = ToolAim.find(player, RANGE)
	var h := player.interactor.hit
	if not _aim.is_empty():
		_end = _aim.point; _normal = -player.look_dir()
		if player.interactor.distance < float(_aim.distance) + 0.4 and not h.is_empty(): _end = h.position; _normal = h.normal
	elif not h.is_empty() and player.interactor.distance <= RANGE: _end = h.position; _normal = h.normal
	else: _end = player.eye_pos() + player.look_dir() * RANGE
	if shut:
		var at := seam_at(shut, player.eye_pos(), shut.weld); _end = at.origin; _normal = at.basis.z; _aim = {"kind": "device", "structure": shut.structure, "device": shut, "point": _end, "distance": 0.0}
	if not primary: _line_t = maxf(0.0, _line_t - dt); return
	_puff -= dt
	if _puff <= 0.0 and working > 0.3 and (not _aim.is_empty() or player.interactor.distance <= RANGE):     # the world sees the arc too: bubbles, haze, sparks
		_puff = 0.22 if shut else 0.1; var fx := Game.sys("fx")
		if fx and fx.has_method("burst"): fx.burst("weld", _end, _normal, 0.6 if shut else 1.0)
	if shut:
		_was_done = true; _was_on = null
		if not player.hands.done and Assembly.weld(shut, dt / (0.6 if Game.creative else Assembly.WELD_TIME)): _closed(shut)
		return
	var rate := dt * lerpf(0.5, 1.0, player.physio.speed_factor()) * (4.0 if Game.creative else 1.0)
	var done := true
	var on: Variant = _aim.get("device", _aim.get("line", _aim.get("key")))
	match _aim.get("kind", ""):
		"panel":
			var p: Panel3 = _aim.panel; done = p.hp >= 1.0
			if not done: (_aim.structure as Structure).repair_panel(_aim.key, PANEL_RATE * rate)
		"device":
			var d: Device = _aim.device; done = d.hp >= 1.0
			if not done: d.hp = minf(1.0, d.hp + DEVICE_RATE * rate)
		"line":
			var l: Line = _aim.line; done = false
			if _line != l.uid: _line = l.uid; _line_t = 0.0
			_line_t += rate
			if _line_t >= LINE_TIME: _line_t = 0.0; (_aim.structure as Structure).break_line(l.uid, false); _aim = {}; done = true; _was_done = false
	if done and not _was_done and on != null and is_same(on, _was_on): Sfx.play("ui_good"); Events.toast.emit("Sound again.", "good")
	_was_done = done; _was_on = on

## The frame at hand when all it lacks is the weld, else null.
func _casing() -> Device:
	var d := player.hands.bench
	if d == null or d.finished() or not Assembly.missing(d).is_empty(): return null
	var n := Hands.DeviceNode.of(d)
	return null if n and n.rising else d
## Point of the seam at `share` of the weld, left to right on the side the diver sees; z looks out of it.
var _seam_of: Device
var _seam := PackedVector3Array()             ## corners of the seam the frame shows, device space
func seam_at(d: Device, eye: Vector3, share: float) -> Transform3D:
	if _seam_of != d:
		_seam_of = d; _seam = PackedVector3Array(); var n := Hands.DeviceNode.of(d)
		if n and n.frame and n.frame._seam: _seam = (n.frame._seam.mesh as Mesh).get_faces()
	var xf := d.structure.xform * d.xform; var box := AABB(Assembly.middle(d.def), Vector3.ZERO).grow(0.0); var e := xf.affine_inverse() * eye
	if _seam.is_empty(): var size := d.def.get("size", Vector3.ONE) as Vector3; box = AABB(box.position - size * 0.5, size)
	else:
		box = AABB(_seam[0], Vector3.ZERO)
		for v in _seam: box = box.expand(v)
	var h := box.size * 0.5; var mid := box.get_center(); e -= mid
	var a := 0 if absf(e.x) - h.x > absf(e.z) - h.z else 2; var out := Vector3.ZERO; out[a] = 1.0 if e[a] >= 0.0 else -1.0
	var right := Vector3.UP.cross(out); var at := mid + out * h[a] + right * lerpf(-0.95, 0.95, share) * h[2 - a] + Vector3(0, h.y, 0)
	var best := INF; var want := at
	for v in _seam: var far := v.distance_squared_to(want); if far < best: best = far; at = v
	return xf * Transform3D(Basis(right, Vector3.UP, out), at)
func _closed(d: Device) -> void:
	player.hands.done = true; Sfx.play("casing_shut", d.world_pos()); player.shake(0.12)
	var fx := Game.sys("fx")
	if fx and fx.has_method("burst"): fx.burst("sparks", _end, _normal, 2.0)
	var bare := false                                          # say what comes next while the machine still stands alone
	for i in d.ports().size(): bare = bare or d.port_type(i) == Defs.NET_POWER and not d.structure.lines.values().any(func(l: Line) -> bool: return l.a.get("dev", 0) == d.uid and l.a.get("port", -1) == i or l.b.get("dev", 0) == d.uid and l.b.get("port", -1) == i)
	Events.toast.emit("%s is done.%s" % [d.display_name(), " Run a cable to it." if bare else ""], "good")
func share() -> float:
	var d := _casing()
	return d.weld if d else float(info().get("progress", 0.0))

func animate(dt: float) -> void:
	_t += dt; var near := _on and (not _aim.is_empty() or player.interactor.distance <= RANGE)
	var f := 0.55 + 0.45 * absf(sin(_t * 83.0) * sin(_t * 51.0 + 1.0)) + 0.3 * sin(_t * 133.0)
	_bead.visible = working > 0.02; _flame.emission_energy_multiplier = working * (3.0 + 2.5 * f)
	position += Vector3(sin(_t * 61.0), sin(_t * 47.0), 0.0) * 0.0006 * working
	_arc.visible = near and working > 0.1
	if _arc.visible: _arc.global_position = _end + _normal * 0.35; _arc.light_energy = 0.9 * f * working
	_sparks.emitting = near and working > 0.3
	if _sparks.emitting: _sparks.global_transform = Transform3D(ToolCutter._facing(_normal), _end + _normal * 0.02)

func stow() -> void:
	_on = false; working = 0.0; _arc.visible = false; _sparks.emitting = false; _bead.visible = false; _aim = {}
	if _loop: _loop.queue_free(); _loop = null

func info() -> Dictionary:
	var shut := _casing()                                     # the frame's own prompt says the rest
	if shut or player.hands.bench and not player.hands.bench.finished(): return {"title": "", "lines": [], "actions": [], "progress": shut.weld if shut else 0.0}
	var title := ""; var hp := 1.0; var lines: Array = []
	match _aim.get("kind", ""):
		"panel":
			var p: Panel3 = _aim.panel; title = p.def.get("name", p.type); hp = p.hp
			lines = ["Torn open" if p.ruptured else ("Leaking" if p.hp < 0.6 else ("Strained" if p.hp < 1.0 else "Sound"))]
		"device":
			var d: Device = _aim.device; title = d.display_name(); hp = d.hp
			lines = ["Broken" if d.hp <= 0.0 else ("Damaged" if d.hp < 1.0 else "Sound")]
		"line": title = Line.TIERS[_aim.line.type][_aim.line.tier].name; hp = _line_t / LINE_TIME; lines = ["Broken"]
		_: return {}
	var need: bool = hp < 1.0
	return {"title": title, "lines": lines, "actions": [act("primary", "Weld")] if need else [], "progress": hp if need else 0.0}
