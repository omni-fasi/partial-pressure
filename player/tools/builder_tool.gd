class_name ToolBuilder
extends HeldTool
## The builder: a rivet frame with a parts readout. All placing logic is in build/builder.gd; this is the hand side of it.

var _screen: ToolScreen
var _kick := 0.0
var _jaw: Node3D

static func shell(k: MeshKit, m: Callable) -> void:
	k.box(Vector3(0.036, 0.115, 0.046), Vector3(0, -0.004, 0.004), m.call("rubber"), 0.010, Vector3(-9, 0, 0))
	k.box(Vector3(0.100, 0.076, 0.200), Vector3(0, 0.094, -0.035), m.call("paint_white"), 0.014).box(Vector3(0.104, 0.018, 0.150), Vector3(0, 0.068, -0.045), m.call("paint_orange"), 0.005)
	k.box(Vector3(0.086, 0.060, 0.030), Vector3(0, 0.094, -0.148), m.call("steel_dark"), 0.006).cyl(0.021, 0.090, Vector3(0, 0.094, -0.185), m.call("steel"), Vector3(90, 0, 0), 16).cyl(0.014, 0.030, Vector3(0, 0.094, -0.240), m.call("brass"), Vector3(90, 0, 0), 6, 0.004)
	k.box(Vector3(0.108, 0.010, 0.060), Vector3(0, 0.128, -0.100), m.call("hazard"), 0.003).bolts(Vector2(0.082, 0.052), Vector3(0, 0.094, 0.066), m.call("steel_dark"), 0.005)
	k.tube(PackedVector3Array([Vector3(0, 0.050, -0.055), Vector3(0, 0.018, -0.060), Vector3(0, 0.004, -0.030), Vector3(0, 0.010, -0.012)]), 0.0045, m.call("steel_dark"), 8, 0.012)
	k.tube(PackedVector3Array([Vector3(0.040, 0.085, 0.060), Vector3(0.060, 0.070, 0.110), Vector3(0.080, -0.050, 0.150), Vector3(0.100, -0.200, 0.200)]), 0.010, m.call(ToolShapes.HOSE), 9, 0.05)

func build() -> void:
	rest = Vector3(0.200, -0.235, -0.455); tilt = Vector3(2, 6, 0); muzzle = Vector3(0, 0.094, -0.26)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m)
	k.box(Vector3(0.096, 0.012, 0.074), Vector3(0, 0.146, 0.020), m.call("paint_dark"), 0.004, Vector3(38, 0, 0))
	ToolShapes.fist(k, Transform3D.IDENTITY, 1.0, m, sleeve, true)
	add_model(k)
	_screen = ToolScreen.make(Vector2i(256, 168), Color(1.0, 0.72, 0.32)); add_child(_screen)
	add_child(ToolShapes.screen(Vector2(0.086, 0.0565), Vector3(0, 0.1510, 0.0240), Vector3(-52, 0, 0), _screen.material()))
	_jaw = Node3D.new(); _jaw.position = Vector3(0, 0.094, -0.165); add_child(_jaw)
	var j := MeshKit.new()
	for x: float in [-0.058, 0.058]:
		j.box(Vector3(0.014, 0.034, 0.120), Vector3(x, 0, -0.045), m.call("paint_orange"), 0.004).box(Vector3(0.026, 0.044, 0.018), Vector3(x * 0.86, 0, -0.110), m.call("steel"), 0.004)
	add_model(j, _jaw)

func _sys() -> Node: return Game.sys("builder")
func _active() -> bool:
	var b := _sys()
	return b != null and "active" in b and b.active

func equip() -> void:
	var b := _sys()
	if b and b.has_method("equip"): b.equip(player)
func stow() -> void:
	var b := _sys()
	if b and b.has_method("cancel"): b.cancel()
	elif b and b.has_method("stow"): b.stow()

## With nothing selected the trigger opens the parts list; with a part selected build/builder.gd handles the click itself.
func use(dt: float, primary: bool, _secondary: bool, just: bool, _just2: bool) -> void:
	eased(primary and _active(), dt)
	if just and not _active():
		if Game.ui and Game.ui.has_method("open"): Game.ui.open("build_menu")
	elif just: _kick = 1.0
	loud = 0.35 * working

func animate(dt: float) -> void:
	_kick = maxf(0.0, _kick - dt * 5.0); position.z += _kick * 0.012
	_jaw.position.z = -0.165 - 0.018 * sin(_kick * PI)
	var b := _sys(); var hint: Dictionary = b.hint if b and "hint" in b and b.hint is Dictionary else {}
	if hint.is_empty(): _screen.write("BUILDER", "No part selected\n\n%s  parts list" % InputActions.key_name("build_menu"))
	else: _screen.write(str(hint.get("title", "")).to_upper(), str(hint.get("cost", "")) if hint.get("valid", true) else str(hint.get("reason", "")), 1.0 if hint.get("valid", false) else 0.0)

func info() -> Dictionary:
	return {} if _active() else {"title": "Builder", "lines": [], "actions": [act("build_menu", "Choose a part")], "progress": 0.0}
