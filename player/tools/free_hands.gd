class_name FreeHands
extends HeldTool
## Empty hands: out of sight on foot, a slow breaststroke in the water.

var _l: Node3D
var _r: Node3D
var _phase := 0.0
var _show := 0.0

func build() -> void:
	rest = Vector3.ZERO; tilt = Vector3.ZERO; var m := ToolShapes.view
	for side: float in [1.0, -1.0]:
		var n := Node3D.new(); add_child(n); var k := MeshKit.new(); ToolShapes.open_hand(k, side, m, sleeve); add_model(k, n)
		if side > 0.0: _r = n
		else: _l = n

func animate(dt: float) -> void:
	var v := (player.velocity - player._water_v).length(); var swim := player.swimming and player._move_in != Vector2.ZERO
	_show = move_toward(_show, 1.0 if player.swimming else 0.0, dt * 1.6); visible = _show > 0.01
	if not visible: return
	_phase += dt * (3.6 if swim and player.pressed("sprint") else (2.6 if swim else 0.9)); var amp := clampf(v / 2.0, 0.15, 1.0) if swim else 0.12
	var reach := sin(_phase); var pull := maxf(0.0, -cos(_phase))
	for side: float in [1.0, -1.0]:
		var n := _r if side > 0.0 else _l
		n.position = Vector3((0.17 + 0.17 * pull * amp) * side, -0.21 - 0.05 * pull * amp - 0.30 * (1.0 - smoothstep(0.0, 1.0, _show)), -0.40 - 0.13 * reach * amp)
		n.rotation = Vector3(0.16 - 0.35 * pull * amp, (0.22 - 0.75 * pull * amp) * side, (-0.25 - 0.55 * pull * amp) * side)
