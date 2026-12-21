extends MachineVisual
## Cast gearbox on the wall with a long two-fisted crank. Turns while somebody is hauling on it.
var arm: Node3D
var speed := 0.0

func build() -> void:
	DevKit.add(self, "crank", _model); arm = Node3D.new(); arm.position = Vector3(0, 0.06, 0.185); add_child(arm)
	DevKit.add(arm, "crank_arm", _arm); dial(0.042, Vector3(-0.15, -0.135, 0.078), Vector3.ZERO, "W", 0.9).times(60); lamp(0.011, Vector3(0.15, -0.135, 0.078)); settle()

func _model(k: MeshKit) -> void:
	k.box(Vector3(0.46, 0.52, 0.022), Vector3(0, 0.01, 0.011), "steel_dark", 0.006); DevKit.bolt_frame(k, Vector2(0.41, 0.47), 3, 3, Vector3(0, 0.01, 0.022), Vector3.ZERO, 0.012)
	k.lathe(PackedVector2Array([Vector2(0.200, 0), Vector2(0.200, 0.035), Vector2(0.180, 0.055), Vector2(0.168, 0.085), Vector2(0.10, 0.115), Vector2(0.085, 0.145), Vector2(0.055, 0.150), Vector2(0, 0.150)]), Vector3(0, 0.06, 0.02), "paint_green", DevKit.UP, 28)
	DevKit.bolt_circle(k, 0.186, 10, Vector3(0, 0.06, 0.064), Vector3.ZERO, 0.011)
	for i in 6: k.box(Vector3(0.012, 0.085, 0.022), Vector3(0, 0.06, 0.118) + Vector3(sin(TAU * i / 6), cos(TAU * i / 6), 0) * 0.132, "paint_green", 0.003, Vector3(0, 0, -60.0 * i))
	k.box(Vector3(0.40, 0.13, 0.062), Vector3(0, -0.135, 0.045), "paint_green", 0.012)
	k.cyl(0.038, 0.12, Vector3(0, -0.21, 0.10), "steel_dark", Vector3.ZERO, 14, 0.006); k.box(Vector3(0.10, 0.05, 0.10), Vector3(0, -0.19, 0.06), "paint_green", 0.01)
	DevKit.plate(k, "EMERGENCY\nGENERATOR 250 W", Vector3(0.0, -0.135, 0.076), Vector3.ZERO, 0.022)
	k.cyl(0.013, 0.028, Vector3(0.13, 0.20, 0.06), "brass", Vector3(0, 0, -30), 8, 0.003); DevKit.port(k, "power", def.ports[0].pos if def.has("ports") else Vector3(0, -0.3, 0.1), Vector3.DOWN, 0.03)
func _arm(k: MeshKit) -> void:
	k.cyl(0.034, 0.05, Vector3(0, 0, 0), "steel", DevKit.UP, 14, 0.005); DevKit.bolt(k, 0.016, Vector3(0, 0, 0.025), "steel_dark")
	k.box(Vector3(0.036, 0.20, 0.016), Vector3(0, 0.10, 0.005), "steel", 0.005); k.box(Vector3(0.036, 0.07, 0.016), Vector3(0, -0.045, 0.005), "steel", 0.005)
	k.cyl(0.021, 0.024, Vector3(0, 0.195, 0.010), "steel", DevKit.UP, 12, 0.003); k.cyl(0.008, 0.11, Vector3(0, 0.195, 0.07), "steel", DevKit.UP, 8, 0.0)
	k.lathe(PackedVector2Array([Vector2(0.012, 0), Vector2(0.020, 0.008), Vector2(0.017, 0.035), Vector2(0.021, 0.07), Vector2(0.016, 0.092), Vector2(0, 0.094)]), Vector3(0, 0.195, 0.036), "paint_orange", DevKit.UP, 14, true)
	k.cyl(0.030, 0.034, Vector3(0, -0.075, 0.005), "steel_dark", DevKit.UP, 14, 0.005)

func draw() -> void: dials[0].value = num("output", 0.0) / 300.0
func animate(dt: float) -> void:
	speed = DevKit.ease_to(speed, 6.0 * float(device.state.spin) if device else 0.0, 8.0, dt)
	arm.rotation.z = fposmod(arm.rotation.z - speed * dt, TAU) if device else -0.7
