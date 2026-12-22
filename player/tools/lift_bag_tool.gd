class_name ToolLiftBag
extends HeldTool
## Lift bag: aim at something too heavy to carry (group "liftable", lift(player) -> bool) and hold the trigger. The bag fills from
## the active bottle, so the readout says what it will cost at this depth before you commit.

const REACH := 4.0
const FILL := 1.4

var target: Node3D
var _fill := 0.0
var _hiss: AudioStreamPlayer3D
var _bundle: Node3D

static func shell(k: MeshKit, m: Callable) -> void:
	k.capsule(0.055, 0.20, Vector3(0, 0.04, 0), m.call("tint:paint_white:f0b22a"), Vector3(0, 0, 90), 14)
	for x: float in [-0.06, 0.0, 0.06]: k.ring(0.057, 0.006, Vector3(x, 0.04, 0), m.call("rubber_orange"), Vector3(0, 0, 90), 16, 5)
	k.cyl(0.016, 0.05, Vector3(0.10, 0.08, 0), m.call("brass"), Vector3(0, 0, -50), 12, 0.004).cyl(0.012, 0.02, Vector3(0.125, 0.105, 0), m.call("black"), Vector3(0, 0, -50), 10, 0.003)
	k.ring(0.03, 0.006, Vector3(-0.12, 0.04, 0), m.call("steel"), Vector3(0, 0, 90), 12, 5)

func build() -> void:
	rest = Vector3(0.190, -0.230, -0.390); tilt = Vector3(-4, -10, -8)
	var m := ToolShapes.view; var k := MeshKit.new()
	ToolShapes.fist(k, Transform3D(Basis.from_euler(Vector3(0.1, 0.25, 0.0)), Vector3(0.0, -0.030, 0.012)), 1.0, m, sleeve, false, 0.022, Vector3(0.20, -0.52, 0.82)); add_model(k)
	_bundle = Node3D.new(); _bundle.position = Vector3(-0.01, 0.02, -0.03); _bundle.rotation_degrees = Vector3(10, 30, 0); add_child(_bundle)
	var b := MeshKit.new(); shell(b, m); add_model(b, _bundle)

## The liftable thing under the crosshair within reach, or null.
func find() -> Node3D:
	var h := player.interactor.hit
	if h.is_empty() or player.interactor.distance > REACH: return null
	var n := h.collider as Node
	while n:
		if n.is_in_group("liftable") and n.has_method("lift"): return n as Node3D if not n.has_method("can_lift") or bool(n.call("can_lift")) else null
		n = n.get_parent()
	return null

## {mol, bar, bottle} the fill would take from the active bottle, or {} when the target cannot say.
func cost() -> Dictionary:
	if target == null or not target.has_method("gas_needed"): return {}
	var mol := float(target.call("gas_needed")); var s := player.suit; var slot := s.active_tank
	var a: Array = (s.gear[slot] as Dictionary).get("meta", {}).get("mix", []); var v := s.bottle_volume(slot)
	var t: float = float(a[5]) if not a.is_empty() else 288.0
	return {"mol": mol, "bar": mol * Defs.R * t / maxf(v, 1e-4) / 100.0, "bottle": Suit.SLOT_NAMES.get(slot, "bottle"), "left": s.bottle_kpa(slot) / 100.0}

func use(dt: float, primary: bool, _secondary: bool, _just: bool, _just2: bool) -> void:
	target = find()
	if primary and target:
		_fill += dt; working = 1.0
		if _hiss == null: _hiss = Sfx.attach_loop("lift_fill", self, -4.0)
		if _fill >= FILL:
			_fill = 0.0; _stop()
			target.call("lift", player)
	else:
		_fill = maxf(0.0, _fill - dt * 3.0); working = 0.0
		if not primary: _stop()

func _stop() -> void:
	if _hiss: _hiss.queue_free(); _hiss = null

func animate(_dt: float) -> void:
	var t := clampf(_fill / FILL, 0.0, 1.0); _bundle.scale = Vector3(1.0 + 0.5 * t, 1.0 + 0.9 * t, 1.0 + 0.5 * t)
	position += Vector3(-0.04, 0.05, -0.02) * t
func stow() -> void: _fill = 0.0; working = 0.0; _stop()

func info() -> Dictionary:
	if target == null: return {"title": "", "lines": ["Aim at something too heavy to carry."], "actions": [], "progress": 0.0}
	var c := cost(); var lines: Array = []
	if not c.is_empty():
		lines.append("Costs about %d bar of %s (%d bar left)" % [maxi(1, roundi(c.bar)), c.bottle, roundi(c.left)])
	return {"title": "", "lines": lines, "actions": [act("primary", "Hold to fill the bag")], "progress": clampf(_fill / FILL, 0.0, 1.0)}
