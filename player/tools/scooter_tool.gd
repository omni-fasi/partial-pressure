class_name SeaScooter
extends HeldTool
## A ducted propeller to hang on to. player.gd asks `running` for the speed.

var running := false
var _prop: Node3D
var _spin := 0.0
var _speed := 0.0
var _loop: AudioStreamPlayer3D
var _wash: Node3D                             ## where the prop wash starts, in the world; fx streams bubbles back from it
var _washing := false

static func shell(k: MeshKit, m: Callable, at: Vector3) -> void:
	k.lathe(PackedVector2Array([Vector2(0, -0.36), Vector2(0.034, -0.352), Vector2(0.066, -0.325), Vector2(0.090, -0.27), Vector2(0.100, -0.19), Vector2(0.100, 0.02), Vector2(0.088, 0.09), Vector2(0.052, 0.17), Vector2(0.030, 0.20), Vector2(0, 0.20)]), at, m.call("paint_yellow"), Vector3(90, 0, 0), 26, true)
	k.cyl(0.1015, 0.030, at + Vector3(0, 0, -0.165), m.call("paint_dark"), Vector3(90, 0, 0), 26, 0.0).cyl(0.1012, 0.012, at + Vector3(0, 0, -0.130), m.call("paint_white"), Vector3(90, 0, 0), 26, 0.0)
	k.pipe_ring(0.142, 0.130, 0.105, at + Vector3(0, 0, 0.215), m.call("paint_dark"), Vector3(90, 0, 0), 30)
	for i in 4: var a := i * PI / 2 + PI / 4; k.box(Vector3(0.110, 0.008, 0.050), at + Vector3(cos(a) * 0.085, sin(a) * 0.085, 0.185), m.call("steel_dark"), 0.002, Vector3(0, 0, rad_to_deg(a)))
	for x: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([at + Vector3(0.088 * x, 0.020, -0.10), at + Vector3(0.175 * x, 0.040, -0.06), at + Vector3(0.190 * x, 0.030, 0.06), at + Vector3(0.100 * x, 0.010, 0.10)]), 0.012, m.call("rubber"), 10, 0.05)
	k.cyl(0.026, 0.014, at + Vector3(0, 0.098, 0.030), m.call("brass"), Vector3(24, 0, 0), 18, 0.003).cyl(0.021, 0.004, at + Vector3(0, 0.106, 0.033), m.call("paint_white"), Vector3(24, 0, 0), 18, 0.0).box(Vector3(0.002, 0.003, 0.018), at + Vector3(0.004, 0.110, 0.033), m.call("paint_orange"), 0.0, Vector3(24, 35, 0))

func build() -> void:
	two_handed = true; rest = Vector3(0.0, -0.265, -0.420); tilt = Vector3(2, 0, 0); muzzle = Vector3(0, 0, 0.225)      # the prop
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m, Vector3.ZERO)
	for side: float in [1.0, -1.0]: ToolShapes.fist(k, Transform3D(Basis.from_euler(Vector3(PI / 2.0 - 0.1, 0.0, -0.20 * side)), Vector3(0.186 * side, 0.036, 0.005)), side, m, sleeve, false, 0.015, Vector3(0.25, 0.85, 0.42))
	add_model(k); _prop = Node3D.new(); _prop.position = Vector3(0, 0, 0.225); add_child(_prop)
	var p := MeshKit.new(); p.cyl(0.022, 0.050, Vector3.ZERO, m.call("brass"), Vector3(90, 0, 0), 14)
	for i in 3: var a := i * TAU / 3.0; p.box(Vector3(0.100, 0.034, 0.006), Vector3(cos(a) * 0.070, sin(a) * 0.070, 0), m.call("black"), 0.002, Vector3(28, 0, rad_to_deg(a)))
	add_model(p, _prop)
	_wash = Node3D.new(); _wash.name = "Wash"; _wash.top_level = true; add_child(_wash)

func use(dt: float, primary: bool, _secondary: bool, _just: bool, _just2: bool) -> void:
	running = player.swimming and (primary or player.pressed("move_forward")) and player.medium.wet
	eased(running, dt, 2.5, 2.0); loud = 0.6 * working
	if running and _loop == null: _loop = Sfx.attach_loop("thruster", self, -8.0)
	elif not running and _loop and working <= 0.05: _loop.queue_free(); _loop = null
	_stream(working if player.medium.wet else 0.0)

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
	_spin += working * dt * 38.0; _prop.rotation.z = _spin; position += Vector3(sin(_spin * 1.3), cos(_spin * 1.7), 0) * 0.0008 * working
func stow() -> void:
	running = false; working = 0.0; loud = 0.0; _stream(0.0)
	if _loop: _loop.queue_free(); _loop = null
func info() -> Dictionary: return {"title": "", "lines": [], "actions": [act("primary", "Run")], "progress": 0.0} if player.swimming and not running else {}
