class_name ToolFlare
extends HeldTool
## Strike and throw. The burning flare is a FlareBurn.

var _throw := 0.0
var _model: MeshInstance3D

static func shell(k: MeshKit, m: Callable) -> void:
	k.cyl(0.0175, 0.200, Vector3(0, 0.020, 0), m.call("tint:paint_white:d8402c"), Vector3.ZERO, 16, 0.003).cyl(0.0190, 0.034, Vector3(0, 0.130, 0), m.call("paint_dark"), Vector3.ZERO, 16, 0.004).cyl(0.0180, 0.030, Vector3(0, 0.080, 0), m.call("paint_white"), Vector3.ZERO, 16, 0.0)
	k.ring(0.012, 0.0025, Vector3(0, 0.155, 0), m.call("brass"), Vector3(90, 0, 0), 14, 6).cyl(0.0185, 0.012, Vector3(0, -0.082, 0), m.call("steel_dark"), Vector3.ZERO, 16, 0.002)

func build() -> void:
	rest = Vector3(0.205, -0.225, -0.400); tilt = Vector3(-6, 0, -14)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m); ToolShapes.fist(k, Transform3D.IDENTITY, 1.0, m, sleeve, false, 0.018); _model = add_model(k)

func use(dt: float, _primary: bool, _secondary: bool, just: bool, _just2: bool) -> void:
	if _throw > 0.0:
		var before := _throw; _throw -= dt
		if before > 0.22 and _throw <= 0.22: _release()
		return
	if just: _throw = 0.5

func _release() -> void:
	if player.held().get("id", "") != "flare": return
	var s := player.held(); s.count -= 1
	if s.count <= 0: player.inventory.slots[player.held_slot] = {}
	var f := FlareBurn.new(); var home: Node = player.aboard.body if player.aboard else Game.world
	(home if home else player.get_parent()).add_child(f)
	f.global_position = player.eye_pos() + player.look_dir() * 0.7; f.linear_velocity = player.velocity + player.look_dir() * 9.0
	Sfx.play("flare", f.global_position); player.inventory.changed.emit()

func animate(_dt: float) -> void:
	if _throw <= 0.0: return
	var t := 1.0 - _throw / 0.5; var back := sin(clampf(t / 0.5, 0.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.5, 0.7, t)); var fwd := smoothstep(0.5, 0.65, t) * (1.0 - smoothstep(0.8, 1.0, t))
	position += Vector3(0.05 * back, 0.10 * back, 0.12 * back - 0.16 * fwd); rotation.x += 0.7 * back - 0.6 * fwd
func stow() -> void: _throw = 0.0
func info() -> Dictionary: return {"title": "", "lines": [], "actions": [act("primary", "Strike and throw")], "progress": 0.0}
