extends StaticBody3D
## Collider lent by world/flora.gd to a plant within reach, so it can be cut, picked and scanned. Divers and submarines pass through it.
const Plants := preload("res://world/creatures/plant_models.gd")
const WORK := 0.4                              ## cutter seconds per unit of fibre
var flora: Node
var used := false
var slot := Vector4i.ZERO
var _patch := Vector3i.ZERO
var _id := ""
var _i := 0
var _work := 0.0
var _shape := CollisionShape3D.new()
var _capsule := CapsuleShape3D.new()

func _init() -> void:
	collision_layer = 0; collision_mask = 0; _shape.shape = _capsule; _shape.disabled = true; add_child(_shape)
func ignore(body: Node) -> void:
	if body is PhysicsBody3D: add_collision_exception_with(body)

func take(slot_: Vector4i, patch: Vector3i, id: String, i: int, pos: Vector3, h: float) -> void:
	used = true; slot = slot_; _patch = patch; _id = id; _i = i; _work = 0.0
	var tall := clampf(h, 0.5, 6.0); var kelp := id.begins_with("kelp")
	_capsule.radius = 0.24 if kelp else clampf(h * 0.34, 0.16, 0.5); _capsule.height = maxf(tall, _capsule.radius * 2.0 + 0.02)
	global_position = pos; _shape.position.y = tall * 0.5; _shape.disabled = false
	collision_layer = Defs.L_RESOURCE if kelp else Defs.L_CREATURE          # only what can be harvested counts as a resource
	if kelp:
		for s: Structure in Sim.structures.values():
			if s.kind == "sub" and is_instance_valid(s.body): ignore(s.body)
func drop() -> void:
	if used: used = false; collision_layer = 0; _shape.set_deferred("disabled", true)

func _left() -> int: return flora.units_left(_patch, _id, _i) if used else 0

## Cuts for `work` seconds at power 1. Returns what came loose in this call.
func mine(work: float) -> Dictionary:
	if work <= 0.0 or _left() <= 0: return {}
	_work += work / WORK; var n := int(_work); _work -= n
	return _take(n)
func _take(n: int) -> Dictionary:
	if n <= 0: return {}
	var h: Dictionary = Plants.INFO[_id].harvest; var got: int = flora.harvest(_patch, _id, _i, n)
	if _left() <= 0: drop()
	return {h.keys()[0]: got} if got > 0 else {}

func interact_info(_player: Node) -> Dictionary:
	if not used or _left() <= 0: return {}
	return {"title": Plants.INFO[_id].name, "lines": ["%d fronds worth taking" % _left()], "actions": [{"action": "interact", "text": "Tear off fronds"}], "hold": 0.8}
func interact(player: Node, action: String) -> void:
	if action != "interact": return
	var got := _take(2)
	for id: String in got: player.give(id, got[id]); Sfx.play("pickup", player.global_position)

func scan_info() -> Dictionary:
	if not used: return {}
	var d: Dictionary = Plants.INFO[_id]; var lines: Array[String] = [d.note]
	if d.has("harvest"): lines.append("%d of %d fronds left" % [_left(), flora.total_units(_id)])
	return {"id": _id, "kind": "plant", "title": d.name, "name": d.name, "desc": d.note, "text": "\n".join(PackedStringArray(lines)), "lines": lines}
