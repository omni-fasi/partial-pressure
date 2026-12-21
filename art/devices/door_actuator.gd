extends MachineVisual
## Hydraulic ram, valve block and a crank arm that swings with the door.
var ram: Node3D
var arm: Node3D
var _open := 0.0
var _want := 0.0

func build() -> void:
	DevKit.add(self, "door_actuator", _model); ram = Node3D.new(); add_child(ram); DevKit.add(ram, "door_ram", _ram); arm = Node3D.new(); arm.position = Vector3(0.045, 0.165, 0.115); add_child(arm); DevKit.add(arm, "door_arm", _arm)
	lamp(0.012, Vector3(-0.113, -0.045, 0.112)); settle(); _open = _want

func _model(k: MeshKit) -> void:
	k.box(Vector3(0.33, 0.42, 0.016), Vector3(0, 0, 0.008), "steel_dark", 0.004); for s in [-1.0, 1.0]: for y in [-0.185, 0.185]: DevKit.bolt(k, 0.010, Vector3(s * 0.142, y, 0.016), "steel")
	k.cyl(0.044, 0.22, Vector3(0.045, -0.070, 0.085), "paint_yellow", Vector3.ZERO, 20, 0.006); for y in [-0.175, 0.040]: k.cyl(0.052, 0.024, Vector3(0.045, y, 0.085), "steel_dark", Vector3.ZERO, 20, 0.004)
	for i in 4: var a := TAU * (i + 0.5) / 4.0; k.cyl(0.005, 0.23, Vector3(0.045 + cos(a) * 0.047, -0.068, 0.085 + sin(a) * 0.047), "steel", Vector3.ZERO, 6, 0.0)
	k.box(Vector3(0.13, 0.05, 0.05), Vector3(0.045, -0.178, 0.045), "steel_dark", 0.005); k.box(Vector3(0.11, 0.22, 0.095), Vector3(-0.100, -0.065, 0.064), "paint_green", 0.010); DevKit.bolt_frame(k, Vector2(0.088, 0.195), 2, 3, Vector3(-0.100, -0.065, 0.1115), Vector3.ZERO, 0.006)
	k.cyl(0.036, 0.11, Vector3(-0.100, 0.112, 0.062), "glass_dark", Vector3.ZERO, 16, 0.0); k.cyl(0.030, 0.06, Vector3(-0.100, 0.088, 0.062), Mats.tint("black", Color(0.45, 0.10, 0.03)), Vector3.ZERO, 14, 0.0); k.cyl(0.040, 0.014, Vector3(-0.100, 0.172, 0.062), "steel", Vector3.ZERO, 16, 0.003); k.cyl(0.040, 0.014, Vector3(-0.100, 0.053, 0.062), "steel", Vector3.ZERO, 16, 0.003); k.cyl(0.014, 0.016, Vector3(-0.100, 0.186, 0.062), "brass", Vector3.ZERO, 6, 0.0)
	k.tube(PackedVector3Array([Vector3(-0.048, -0.005, 0.075), Vector3(-0.022, -0.005, 0.075), Vector3(-0.022, 0.030, 0.085), Vector3(0.0, 0.030, 0.085)]), 0.007, "copper", 7, 0.012); k.tube(PackedVector3Array([Vector3(-0.048, -0.140, 0.075), Vector3(-0.022, -0.140, 0.075), Vector3(-0.022, -0.165, 0.085), Vector3(0.0, -0.165, 0.085)]), 0.007, "copper", 7, 0.012)
	DevKit.text(k, "DOOR", Vector3(-0.100, -0.100, 0.1115), Vector3.ZERO, 0.036, DevKit.CHALK); DevKit.hazard(k, Vector2(0.088, 0.014), Vector3(-0.100, -0.130, 0.1115)); k.box(Vector3(0.05, 0.05, 0.045), Vector3(0.045, 0.165, 0.036), "steel_dark", 0.005); DevKit.ports(k, def, 0.03)
func _ram(k: MeshKit) -> void: k.cyl(0.013, 0.17, Vector3(0.045, 0.055, 0.085), "steel", Vector3.ZERO, 12, 0.0); k.box(Vector3(0.034, 0.030, 0.030), Vector3(0.045, 0.145, 0.085), "steel_dark", 0.005); k.cyl(0.008, 0.05, Vector3(0.045, 0.148, 0.098), "steel", DevKit.UP, 8, 0.0)
func _arm(k: MeshKit) -> void: k.cyl(0.024, 0.030, Vector3.ZERO, "steel_dark", DevKit.UP, 14, 0.003); k.box(Vector3(0.105, 0.028, 0.014), Vector3(0.052, 0, 0.006), "paint_orange", 0.005); k.cyl(0.018, 0.024, Vector3(0.104, 0, 0.006), "steel", DevKit.UP, 12, 0.003)

func draw() -> void: _want = 1.0 if device == null or num("is_open", 0.0) > 0.5 else 0.0
func animate(dt: float) -> void: _open = _want if dt == 0.0 else move_toward(_open, _want, dt * 0.9); ram.position.y = -0.055 + 0.055 * _open; arm.rotation.z = lerpf(-0.95, 0.35, _open)
