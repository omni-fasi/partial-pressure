extends StaticBody3D
## One machine in the world: its model, its collision box and what happens when the player uses it.
var device: Device
var visual: DeviceVisual
var near := false                               ## refresh the model every frame

func setup(d: Device) -> void:
	device = d; name = "Dev%d" % d.uid; transform = d.xform
	collision_layer = Defs.L_DEVICE; collision_mask = 0
	visual = Visuals.create(d.def_id, d); add_child(visual)
	for b: Array in boxes(d.def, visual):
		var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = b[0]; c.shape = s; c.position = b[1]; add_child(c)

## Collision boxes [size, centre]. A model may offer its own through colliders().
static func boxes(def: Dictionary, model: Node = null) -> Array:
	if model and model.has_method("colliders"): return model.call("colliders")
	var s: Vector3 = def.get("size", Vector3.ONE); var c := centre(def)
	if String(def.get("script", "")).ends_with("/dock.gd"):    # a collar is walked through
		var w := (s.x - 1.04) * 0.5; var top := 0.84           # the doorway behind it reaches from the floor to 84 cm above the middle
		return [[Vector3(w, s.y, s.z), Vector3(-(1.04 + w) * 0.5, 0, c.z)], [Vector3(w, s.y, s.z), Vector3((1.04 + w) * 0.5, 0, c.z)], [Vector3(1.04, s.y * 0.5 - top, s.z), Vector3(0, (s.y * 0.5 + top) * 0.5, c.z)]]
	return [[s, c]]
## Middle of the bounding box in device space.
static func centre(def: Dictionary) -> Vector3:
	var s: Vector3 = def.get("size", Vector3.ONE)
	match def.get("mount", "floor"):
		"wall": return Vector3(0, 0, s.z * 0.5)
		"ceiling": return Vector3(0, -s.y * 0.5, 0)
	return Vector3(0, s.y * 0.5, 0)

func interact_info(_player: Node) -> Dictionary:
	if device == null or device.structure == null: return {}
	var lines: Array[String] = []
	if device.hp <= 0.0: lines.append("Broken. Weld it.")
	elif device.hp < 0.6: lines.append("Damaged, %d%%" % int(device.hp * 100.0))
	if not device.on and device.def.get("watts", 0.0) > 0.0: lines.append("Switched off")
	elif device.status != "": lines.append(device.status)
	for r: Dictionary in device.readouts():
		if lines.size() >= 4: break
		if r.get("hidden", false) or r.get("kind", "number") == "text" and String(r.value) == device.status: continue
		var v := show_value(r)
		if v != "": lines.append("%s  %s" % [r.get("label", r.key), v])
	var acts: Array = []
	for a in ["interact", "alt_interact"]:
		var t := device.use_text(a)
		if t != "": acts.append({"action": a, "text": t})
	return {"title": device.display_name(), "lines": lines, "actions": acts, "device": device}

static func show_value(r: Dictionary) -> String:
	var v: Variant = r.get("value")
	if v is String: return v
	if v is bool: return "Yes" if v else "No"
	if not (v is float or v is int): return ""
	var f := float(v)
	match String(r.get("unit", "")):
		"kPa": return Fmt.bar(f) if r.get("kind", "") == "pressure" else Fmt.kpa(f)
		"W": return Fmt.watts(f)
		"J": return Fmt.energy(f)
		"K": return Fmt.temp(f)
		"s": return Fmt.time(f)
		"%": return "%d%%" % int(roundf(f))
	return ("%d %s" if absf(f) >= 100.0 or v is int else "%.1f %s") % [f, r.get("unit", "")]

func interact(player: Node, action: String) -> void:
	if device == null or device.structure == null: return
	if device.on_use(player, action): Events.device_used.emit(device); return
	if action == "interact" and Game.ui and Game.ui.has_method("open_device"): Game.ui.open_device(device); Events.device_used.emit(device)
