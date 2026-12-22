extends GuideLine
## The ROV's tether: a guide line in yellow, without the arrows, that also wraps round rock whose collider is not loaded (the seabed
## far from the diver, the caves), by asking the world generator.
const Water := preload("res://vehicles/rov_water.gd")
static var _yellow: ShaderMaterial

func _ready() -> void:
	laying = true
	super()
	if _yellow == null: _yellow = GuideLine.line_material().duplicate(); _yellow.set_shader_parameter("colour", Color(0.95, 0.62, 0.08)); _yellow.set_shader_parameter("sheen", 0.07)
	_tube.material_override = _yellow; _live.material_override = _yellow
	_arrows.visible = false; _knot.visible = false; _tag.visible = false
func rebuild() -> void:
	super()
	if _knot: _knot.visible = false
func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID]) -> Dictionary:
	var h := super(space, a, b, exclude)
	var to: Vector3 = h.position if not h.is_empty() else b
	var d := Water.ray(a, to)
	if d < 0.0: return h
	var at := a + (to - a).normalized() * d
	return {"position": at, "normal": Water.away(at)}
## As in GuideLine, with fewer looks: here every one of them walks through the cave field.
func _corner(space: PhysicsDirectSpaceState3D, a: Vector3, h: Dictionary, exclude: Array[RID]) -> Dictionary:
	var hit_p: Vector3 = h.position; var hit_n: Vector3 = h.normal
	if _seen == Vector3.INF or _seen.distance_to(end) < 0.01: return {"at": hit_p + hit_n * 0.07, "rest": hit_p}
	var clear := _seen; var blocked := end
	for i in 4:
		var mid := clear.lerp(blocked, 0.5); var m := _ray(space, a, mid, exclude)
		if m.is_empty(): clear = mid
		else: blocked = mid; hit_p = m.position; hit_n = m.normal
	return {"at": hit_p + hit_n * 0.10, "rest": hit_p}
## The dock moved (it stands in a boat): the fixed first points go with it.
func shift_start(start: PackedVector3Array) -> void:
	for i in mini(start.size(), points.size()): points[i] = start[i]
	_fixed_len = 0.0
	for i in range(1, points.size()): _fixed_len += points[i].distance_to(points[i - 1])
	rebuild()
