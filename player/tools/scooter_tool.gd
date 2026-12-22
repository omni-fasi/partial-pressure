class_name SeaScooter
extends HeldTool
## A ducted propeller to hang on to. player.gd asks `running` for the speed (twice a swimmer's); the mk2's rare-earth motor pushes
## on top of that. Runs on its own battery (slot meta "charge" in joules, none = full), which charges from the base batteries while
## the diver is inside (Hands.charge_scooters). The option key switches its lamp: longer than the helmet lamp, and no shadows to pay for.

const CAPACITY := {"scooter": 400000.0, "scooter_mk2": 900000.0}      ## J: about 6 and 10 minutes of running
const DRAW := {"scooter": 1100.0, "scooter_mk2": 1400.0}              ## W while the prop turns
const LAMP_W := 40.0
const BOOST := {"scooter": 0.0, "scooter_mk2": 3.0}                   ## extra push, m/s per second: the mk2 cruises about 1.3 m/s faster

var running := false
var mk2 := false
var lamp: SpotLight3D
var _prop: Node3D
var _spin := 0.0
var _loop: AudioStreamPlayer3D
var _wash: Node3D                             ## where the prop wash starts, in the world; fx streams bubbles back from it
var _washing := false
var _lens: StandardMaterial3D
var _flat_said := false
var _silt_in := 0.0
var _was_v := 0.0

static func shell(k: MeshKit, m: Callable, at: Vector3, mark2 := false) -> void:
	var body := "tint:paint_white:d8602a" if mark2 else "paint_yellow"
	k.lathe(PackedVector2Array([Vector2(0, -0.36), Vector2(0.034, -0.352), Vector2(0.066, -0.325), Vector2(0.090, -0.27), Vector2(0.100, -0.19), Vector2(0.100, 0.02), Vector2(0.088, 0.09), Vector2(0.052, 0.17), Vector2(0.030, 0.20), Vector2(0, 0.20)]), at, m.call(body), Vector3(90, 0, 0), 26, true)
	k.cyl(0.1015, 0.030, at + Vector3(0, 0, -0.165), m.call("paint_dark"), Vector3(90, 0, 0), 26, 0.0).cyl(0.1012, 0.012, at + Vector3(0, 0, -0.130), m.call("paint_white"), Vector3(90, 0, 0), 26, 0.0)
	k.pipe_ring(0.142, 0.130, 0.105, at + Vector3(0, 0, 0.215), m.call("paint_dark"), Vector3(90, 0, 0), 30)
	for i in 4: var a := i * PI / 2 + PI / 4; k.box(Vector3(0.110, 0.008, 0.050), at + Vector3(cos(a) * 0.085, sin(a) * 0.085, 0.185), m.call("steel_dark"), 0.002, Vector3(0, 0, rad_to_deg(a)))
	for x: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([at + Vector3(0.088 * x, 0.020, -0.10), at + Vector3(0.175 * x, 0.040, -0.06), at + Vector3(0.190 * x, 0.030, 0.06), at + Vector3(0.100 * x, 0.010, 0.10)]), 0.012, m.call("rubber"), 10, 0.05)
	k.cyl(0.026, 0.014, at + Vector3(0, 0.098, 0.030), m.call("brass"), Vector3(24, 0, 0), 18, 0.003).cyl(0.021, 0.004, at + Vector3(0, 0.106, 0.033), m.call("paint_white"), Vector3(24, 0, 0), 18, 0.0).box(Vector3(0.002, 0.003, 0.018), at + Vector3(0.004, 0.110, 0.033), m.call("paint_orange"), 0.0, Vector3(24, 35, 0))
	# the lamp under the nose: a brass bezel round a lens
	k.cyl(0.030, 0.050, at + Vector3(0, -0.072, -0.255), m.call("paint_dark"), Vector3(90, 0, 0), 16, 0.006).cyl(0.033, 0.012, at + Vector3(0, -0.072, -0.284), m.call("brass"), Vector3(90, 0, 0), 16, 0.003)
	if mark2:
		for i in 5: k.cyl(0.1025, 0.008, at + Vector3(0, 0, -0.04 + i * 0.022), m.call("steel_dark"), Vector3(90, 0, 0), 26, 0.0)      # cooling ribs on the motor can
		k.box(Vector3(0.050, 0.012, 0.004), at + Vector3(0.0, 0.0, -0.33), m.call("paint_white"), 0.001, Vector3(-62, 0, 0))

## The lens of the lamp, for the view and for loose models.
static func lens(k: MeshKit, at: Vector3, mat: Material) -> void: k.cyl(0.025, 0.004, at + Vector3(0, -0.072, -0.291), mat, Vector3(90, 0, 0), 16, 0.0)

# ---- battery (slot meta, so it travels with the item) ---------------------------------------------------------------
static func capacity(id: String) -> float: return float(CAPACITY.get(id, CAPACITY.scooter))
static func charge_of(slot: Dictionary) -> float:
	var meta: Dictionary = slot.get("meta", {})
	return clampf(float(meta.get("charge", capacity(str(slot.get("id", ""))))), 0.0, capacity(str(slot.get("id", ""))))
static func set_charge(slot: Dictionary, joules: float) -> void:
	if not slot.has("meta"): slot["meta"] = {}
	(slot.meta as Dictionary)["charge"] = clampf(joules, 0.0, capacity(str(slot.get("id", ""))))
static func fraction(slot: Dictionary) -> float: return charge_of(slot) / capacity(str(slot.get("id", "")))
static func lamp_wanted(slot: Dictionary) -> bool: return bool((slot.get("meta", {}) as Dictionary).get("lamp", true))

func build() -> void:
	mk2 = item_id == "scooter_mk2"
	two_handed = true; rest = Vector3(0.0, -0.265, -0.420); tilt = Vector3(2, 0, 0); muzzle = Vector3(0, 0, 0.225)      # the prop
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m, Vector3.ZERO, mk2)
	for side: float in [1.0, -1.0]: ToolShapes.fist(k, Transform3D(Basis.from_euler(Vector3(PI / 2.0 - 0.1, 0.0, -0.20 * side)), Vector3(0.186 * side, 0.036, 0.005)), side, m, sleeve, false, 0.015, Vector3(0.25, 0.85, 0.42))
	add_model(k); _prop = Node3D.new(); _prop.position = Vector3(0, 0, 0.225); add_child(_prop)
	var p := MeshKit.new(); p.cyl(0.022, 0.050, Vector3.ZERO, m.call("brass"), Vector3(90, 0, 0), 14)
	for i in 3: var a := i * TAU / 3.0; p.box(Vector3(0.100, 0.034, 0.006), Vector3(cos(a) * 0.070, sin(a) * 0.070, 0), m.call("black"), 0.002, Vector3(28, 0, rad_to_deg(a)))
	add_model(p, _prop)
	_lens = ToolShapes.view("glow:ffe2b0:0.2").duplicate(); var l := MeshKit.new(); lens(l, Vector3.ZERO, _lens); add_model(l)
	_wash = Node3D.new(); _wash.name = "Wash"; _wash.top_level = true; add_child(_wash)
	lamp = SpotLight3D.new(); lamp.name = "ScooterLamp"; lamp.position = Vector3(0, -0.07, -0.30); lamp.spot_range = 34.0; lamp.spot_angle = 22.0; lamp.spot_angle_attenuation = 0.9
	lamp.spot_attenuation = 0.9; lamp.light_energy = 7.0; lamp.light_color = Color(1.0, 0.92, 0.78); lamp.shadow_enabled = false; lamp.light_volumetric_fog_energy = 1.2
	lamp.light_cull_mask = 0xFFFFF & ~Hands.LAYER; lamp.visible = false; add_child(lamp)

func use(dt: float, primary: bool, _secondary: bool, _just: bool, just2: bool) -> void:
	var slot := player.held(); var have := charge_of(slot)
	var want := player.swimming and (primary or player.pressed("move_forward")) and player.medium.wet
	running = want and have > 0.0
	if want and have <= 0.0 and not _flat_said: _flat_said = true; Events.toast.emit("Scooter battery flat. It charges inside the base.", "warn")
	if have > 0.0: _flat_said = false
	if just2: set_lamp(not lamp_wanted(slot))
	var lit := lamp_wanted(slot) and have > 0.0
	lamp.visible = lit; _lens.emission_energy_multiplier = 6.0 if lit else 0.2
	set_charge(slot, have - (float(DRAW.get(item_id, 1100.0)) if running else 0.0) * dt - (LAMP_W if lit else 0.0) * dt)
	eased(running, dt, 2.5, 2.0); loud = 0.6 * working
	if running and _loop == null: _loop = Sfx.attach_loop("scooter_loop", self, -4.0); Sfx.play("relay", player.eye_pos(), -6.0)
	elif not running and _loop and working <= 0.05: _loop.queue_free(); _loop = null
	if _loop: _loop.pitch_scale = lerpf(0.75, 1.0, working) * (1.14 if mk2 else 1.0) * lerpf(0.82, 1.0, clampf(fraction(slot) * 5.0, 0.0, 1.0))
	if running and mk2: _boost(dt)
	_stream(working if player.medium.wet else 0.0)
	_cave(dt)

## The mk2 motor: a push along the way the diver is already going. Equilibrium is about BOOST / 2.2 m/s over the plain scooter.
func _boost(dt: float) -> void:
	var v := player.velocity - player._water_v
	if v.length() > 0.5: player.velocity += v.normalized() * float(BOOST.scooter_mk2) * dt

## Close to the bottom the wash lifts silt; running into rock at speed stalls the motor with a thump.
func _cave(dt: float) -> void:
	var v := player.velocity.length()
	if running and _was_v > 3.2 and v < _was_v - 2.2 and player.is_on_wall(): player.shake(0.3); Sfx.play("step_metal", player.global_position, -2.0, 0.6); working = 0.2
	_was_v = v
	_silt_in -= dt
	if not running or _silt_in > 0.0: return
	_silt_in = 0.35
	var from := player.global_position; var h := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 1.4, 0), Defs.L_TERRAIN, [player.get_rid()]))
	var fx := Game.sys("fx")
	if not h.is_empty() and fx and fx.has_method("burst"): fx.burst("silt", h.position, Vector3.UP, 0.5)

func set_lamp(on: bool) -> void:
	var slot := player.held()
	if not slot.has("meta"): slot["meta"] = {}
	(slot.meta as Dictionary)["lamp"] = on; Sfx.play("relay", player.eye_pos(), -4.0)

## Bubbles off the prop, running back along the diver's body: below the view, but there for anyone watching and when you push against rock.
## fx starts them a little behind the node, so the node sits ahead of the prop.
func _stream(rate: float) -> void:
	var fx := Game.sys("fx")
	if fx == null or not fx.has_method("attach"): return
	if rate <= 0.02:
		if _washing and fx.has_method("detach"): fx.detach(_wash)
		_washing = false; return
	_washing = true
	var cam := player.camera.global_basis.orthonormalized()
	var back := (cam * Basis(Vector3.RIGHT, 0.32)).z.normalized()        # tipped down: the wash goes under the body
	var prop := muzzle_world()
	_wash.global_transform = Transform3D(Basis.looking_at(-back, cam.y), prop - back * 0.32)
	fx.attach("thruster", _wash, rate)

func animate(dt: float) -> void:
	_spin += working * dt * (46.0 if mk2 else 38.0); _prop.rotation.z = _spin; position += Vector3(sin(_spin * 1.3), cos(_spin * 1.7), 0) * 0.0008 * working
func stow() -> void:
	running = false; working = 0.0; loud = 0.0; _stream(0.0)
	if lamp: lamp.visible = false
	if _loop: _loop.queue_free(); _loop = null
func info() -> Dictionary:
	var slot := player.held(); var acts: Array = []
	if player.swimming and not running: acts.append(act("primary", "Run"))
	acts.append(act("secondary", "Lamp off" if lamp_wanted(slot) else "Lamp on"))
	return {"title": "", "lines": ["Battery %d%%" % roundi(fraction(slot) * 100.0)], "actions": acts, "progress": 0.0}
