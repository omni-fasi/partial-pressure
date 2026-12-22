extends DeviceVisual
## Ducted propeller on a short pylon. Turns the way the helm asks. The pod wears the colour of the boat, the screw the metal it is made of.
const B := preload("res://art/devices/lib_b.gd")
var _prop: B.Rotor
var _lamp: DevLamp
var _pod: MeshInstance3D
var _look := ""

func build() -> void:
	B.parts(self, "thruster", _make)
	_pod = B.part(self, "thruster_pod", func(k: MeshKit) -> void:
		k.lathe(PackedVector2Array([Vector2(0.115, 0.15), Vector2(0.15, 0.2), Vector2(0.16, 0.26), Vector2(0.16, 0.5), Vector2(0.145, 0.58), Vector2(0.11, 0.66), Vector2(0.1, 0.7)]), Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 28, true))
	_prop = B.rotor(self, "thruster_prop", func(k: MeshKit) -> void:
		B.blades_on(k, 4, 0.085, 0.345, 0.15, 0.2, 52.0, 24.0, 0.012, "brass", 0.5)
		k.lathe(PackedVector2Array([Vector2(0.1, -0.07), Vector2(0.1, 0.05), Vector2(0.075, 0.12), Vector2(0.03, 0.17), Vector2(0, 0.175)]), Vector3.ZERO, "brass", Vector3(90, 0, 0), 20), Vector3(0, 0, 0.79), Vector3.ZERO, true)
	_lamp = B.lamp(self, Vector3(0.0, 0.17, 0.2), 0.018, Vector3(-90, 0, 0))

func refresh(dt: float) -> void:
	B.follow(_lamp, device, dt)
	if device == null: return
	_look = dress(device, _look, _pod, _prop)
	var t := B.value(device, ["throttle", "level", "output"], 0.0)
	_prop.spin(34.0 * (t if absf(t) > 0.01 else 0.0) * (1.0 if device.powered > 0.05 else 0.0), dt, 0.6)

## Paints the cowl like the boat and gives the screw its metal: cast steel from the fabricator, brass from a wreck. Only when it changed.
static func dress(d: Device, was: String, cowl: MeshInstance3D, screw: MeshInstance3D) -> String:
	var b := SubBody.of(d.structure); var paint := String(b.setting("paint", "orange")) if b else "orange"; var brass := d.fit.has("part_propeller_brass"); var now := "%s %s" % [paint, brass]
	if now == was: return was
	cowl.material_override = null if paint == "orange" else Mats.tint("paint_white", b.helm.call("paint"))
	screw.material_override = Mats.get_mat("brass" if brass else "steel")
	return now

func _make(k: MeshKit, d: MeshKit) -> void:
	# hull plate and pylon
	k.box(Vector3(0.5, 0.78, 0.035), Vector3(0, -0.01, 0.018), "steel_dark", 0.01)
	B.bolt_rect(d, Vector2(0.43, 0.7), 3, 5, Vector3(0, -0.01, 0.035), 0.014)
	k.lathe(PackedVector2Array([Vector2(0.17, 0.0), Vector2(0.15, 0.04), Vector2(0.115, 0.09), Vector2(0.115, 0.14)]), Vector3(0, 0, 0.03), "paint_white", Vector3(90, 0, 0), 24, true)
	# motor pod
	for z in [0.27, 0.49]: k.ring(0.161, 0.008, Vector3(0, 0, z), "steel_dark", Vector3(90, 0, 0), 28, 6)
	B.bolt_ring(d, B.along(Vector3(0, 0, 0.17), Vector3.BACK), 0.135, 8, 0.01)
	# nozzle: aerofoil section swept round
	k.lathe(PackedVector2Array([Vector2(0.4, 0.52), Vector2(0.43, 0.54), Vector2(0.45, 0.6), Vector2(0.445, 0.72), Vector2(0.42, 0.88), Vector2(0.395, 0.99), Vector2(0.385, 0.99), Vector2(0.365, 0.86), Vector2(0.355, 0.74), Vector2(0.362, 0.62), Vector2(0.385, 0.54), Vector2(0.4, 0.52)]), Vector3.ZERO, "paint_white", Vector3(90, 0, 0), 40, true)
	k.pipe_ring(0.452, 0.44, 0.05, Vector3(0, 0, 0.64), "hazard", Vector3(90, 0, 0), 40)
	# stator vanes hold the nozzle on the pod
	for i in 4:
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, TAU * (i + 0.5) / 4.0), Vector3(0, 0, 0.5))
		B.prism(k, PackedVector2Array([Vector2(0.13, -0.09), Vector2(0.4, 0.05), Vector2(0.4, 0.13), Vector2(0.13, 0.08)]), 0.018, Vector3.ZERO, "paint_white", Vector3(90, 0, 0), 0.005)
		k.xf = o
	B.guard(k, Vector3(0, 0, 1.03), 0.37, "steel_dark", Vector3.ZERO, 3, 0.006)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0 + PI / 4; k.cyl(0.008, 0.08, Vector3(cos(a) * 0.372, sin(a) * 0.372, 1.0), "steel_dark", Vector3(90, 0, 0), 6, 0.0)
	# zinc anodes and cable
	for s in [-1.0, 1.0]: k.box(Vector3(0.03, 0.05, 0.16), Vector3(0.165 * s, 0, 0.39), "steel", 0.01)
	B.hose(k, PackedVector3Array([Vector3(0, -0.3, 0.06), Vector3(0, -0.26, 0.14), Vector3(0, -0.22, 0.3), Vector3(0, -0.15, 0.34)]), 0.018)
	B.plate(d, "KEEP CLEAR", Vector3(0, 0.166, 0.38), 0.024, Vector3(-90, 0, 0), B.red())
	B.ports(k, def, {"power": 0.02})
