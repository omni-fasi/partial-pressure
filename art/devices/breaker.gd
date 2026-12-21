extends MachineVisual
## Cast switch box with a big red knife handle. Up is on; you can read it from across the room.
var lever: Node3D
var flag_on: MeshInstance3D
var flag_off: MeshInstance3D

func build() -> void:
	DevKit.add(self, "breaker", _model); lever = Node3D.new(); lever.position = Vector3(0, -0.02, 0.150); add_child(lever); DevKit.add(lever, "breaker_lever", _lever)
	flag_on = DevKit.add(self, "breaker_on", _flag.bind(true), Vector3(0, 0.155, 0.1452), Vector3.ZERO, false); flag_off = DevKit.add(self, "breaker_off", _flag.bind(false), Vector3(0, 0.155, 0.1452), Vector3.ZERO, false)
	lamp(0.012, Vector3(0.105, 0.155, 0.142)); settle(); lever.rotation.x = _angle()

func _model(k: MeshKit) -> void:
	for y in [-0.225, 0.225]: k.box(Vector3(0.20, 0.045, 0.012), Vector3(0, y, 0.006), "steel_dark", 0.003); for s in [-1.0, 1.0]: DevKit.bolt(k, 0.011, Vector3(s * 0.075, y, 0.012))
	k.box(Vector3(0.28, 0.42, 0.085), Vector3(0, 0, 0.0445), "paint_grey", 0.016); k.box(Vector3(0.292, 0.432, 0.012), Vector3(0, 0, 0.088), "rubber", 0.003); k.box(Vector3(0.288, 0.428, 0.050), Vector3(0, 0, 0.117), "paint_grey", 0.014)
	for sx in [-1.0, 1.0]:
		for y in [-0.17, 0.0, 0.17]: k.box(Vector3(0.022, 0.034, 0.055), Vector3(sx * 0.150, y, 0.105), "paint_grey", 0.004); k.cyl(0.008, 0.070, Vector3(sx * 0.153, y, 0.112), "steel", DevKit.UP, 6, 0.0)
	for s in [-1.0, 1.0]: k.box(Vector3(0.018, 0.15, 0.05), Vector3(s * 0.048, -0.02, 0.150), "steel_dark", 0.005)
	k.cyl(0.013, 0.125, Vector3(0, -0.02, 0.150), "steel", Vector3(0, 0, 90), 10, 0.002); DevKit.frame(k, Vector2(0.105, 0.060), Vector3(0, 0.155, 0.142), Vector3.ZERO, 0.010, 0.010, "steel")
	DevKit.text(k, "ON", Vector3(-0.098, 0.075, 0.142), Vector3.ZERO, 0.036, DevKit.CHALK); DevKit.text(k, "OFF", Vector3(-0.098, -0.115, 0.142), Vector3.ZERO, 0.036, DevKit.CHALK)
	DevKit.hazard(k, Vector2(0.25, 0.022), Vector3(0, -0.188, 0.142)); DevKit.ports(k, def, 0.05)
func _lever(k: MeshKit) -> void:                              # pointing out along +Z, tilted up or down
	for s in [-1.0, 1.0]: k.box(Vector3(0.010, 0.026, 0.085), Vector3(s * 0.024, 0, 0.032), "steel", 0.002)
	k.cyl(0.020, 0.062, Vector3.ZERO, "steel_dark", Vector3(0, 0, 90), 12, 0.003); k.box(Vector3(0.060, 0.030, 0.018), Vector3(0, 0, 0.072), "paint_red", 0.004)
	k.lathe(PackedVector2Array([Vector2(0.014, 0), Vector2(0.018, 0.02), Vector2(0.015, 0.055), Vector2(0.022, 0.085), Vector2(0.014, 0.105), Vector2(0, 0.108)]), Vector3(0, 0, 0.078), "paint_red", DevKit.UP, 14, true)
func _flag(k: MeshKit, on: bool) -> void:
	k.quad(Vector2(0.090, 0.046), Vector3.ZERO, Mats.tint("black", Color(0.55, 0.05, 0.03) if on else Color(0.05, 0.30, 0.10))); DevKit.text(k, "CLOSED" if on else "OPEN", Vector3(0, -0.002, 0), Vector3.ZERO, 0.036, Color(0.95, 0.93, 0.86))
func _closed() -> bool: return device == null or (device.on and device.hp > 0.0)
func _angle() -> float: return deg_to_rad(-52.0 if _closed() else 52.0)
func draw() -> void: flag_on.visible = _closed(); flag_off.visible = not flag_on.visible
func animate(dt: float) -> void:
	if dt > 0.0: lever.rotation.x = move_toward(lever.rotation.x, _angle(), dt * 9.0)
