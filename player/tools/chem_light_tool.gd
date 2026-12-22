class_name ToolChemLight
extends HeldTool
## Light sticks: snap one and throw it. It glows ten game minutes wherever it lands. The option key picks green or amber.

const NAMES := ["Green", "Amber"]
var colour := 0
var _throw := 0.0
var _glow: StandardMaterial3D

func build() -> void:
	rest = Vector3(0.165, -0.150, -0.360); tilt = Vector3(-12, 0, -30)
	var m := ToolShapes.view; var k := MeshKit.new()
	_glow = ToolShapes.view("glow:7fe08a:1.0").duplicate(); ChemLight.shell(k, m, _glow)
	ToolShapes.fist(k, Transform3D(Basis.IDENTITY, Vector3(0, -0.055, 0)), 1.0, m, sleeve, false, 0.016); add_model(k)
	_tint()

func _tint() -> void:
	var c := ChemLight.COLORS[colour]; _glow.emission = c; _glow.albedo_color = Color(c.r * 0.45, c.g * 0.45, c.b * 0.45)

func use(dt: float, _primary: bool, _secondary: bool, just: bool, just2: bool) -> void:
	if _throw > 0.0:
		var before := _throw; _throw -= dt
		if before > 0.22 and _throw <= 0.22: release()
		return
	if just2: colour = (colour + 1) % ChemLight.COLORS.size(); _tint(); Sfx.play("ui_click", null, -10.0)
	if just: _throw = 0.5; Sfx.play("relay", player.eye_pos(), -6.0, 1.4)

## Takes one off the stack and throws it lit.
func release() -> ChemLight:
	var s := player.held()
	if str(s.get("id", "")) != "chem_light": return null
	s.count -= 1
	if s.count <= 0: player.inventory.slots[player.held_slot] = {}
	var home: Node = player.aboard.body if player.aboard and player.aboard.body else null
	var at := player.eye_pos() + player.look_dir() * 0.6
	var c := ChemLight.throw(at, player.velocity + player.look_dir() * 8.0, colour, home)
	player.inventory.changed.emit()
	return c

func animate(_dt: float) -> void:
	_glow.emission_energy_multiplier = 3.0 if _throw > 0.0 and _throw < 0.4 else 0.6
	if _throw <= 0.0: return
	var t := 1.0 - _throw / 0.5; var back := sin(clampf(t / 0.5, 0.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.5, 0.7, t)); var fwd := smoothstep(0.5, 0.65, t) * (1.0 - smoothstep(0.8, 1.0, t))
	position += Vector3(0.05 * back, 0.10 * back, 0.12 * back - 0.16 * fwd); rotation.x += 0.7 * back - 0.6 * fwd
func stow() -> void: _throw = 0.0
func info() -> Dictionary: return {"title": "", "lines": [], "actions": [act("primary", "Snap and throw"), act("secondary", "%s. Change" % NAMES[colour])], "progress": 0.0}
