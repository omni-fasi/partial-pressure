extends DeviceVisual
## Docking ring you walk through: bolted tunnel, orange face seal, guide petals, four hooks that swing in when mated.
const B := preload("res://art/devices/lib_b.gd")
const CASTING := 3                       ## last phase in sim/devices/dock.gd
const HOLE := 1.03                     ## clear radius of the tunnel
var _hooks: Array[Node3D] = []
var _lamps: Array[DevLamp] = []
var _grip := 0.0

func build() -> void:
	B.parts(self, "dock_collar", _make)
	for i in 4:
		var h := Node3D.new(); h.rotation.z = TAU * (i + 0.5) / 4.0; add_child(h)
		_hooks.append(B.part(h, "dock_hook", func(k: MeshKit) -> void:
			B.prism(k, PackedVector2Array([Vector2(-0.03, -0.03), Vector2(0.03, -0.03), Vector2(0.035, 0.18), Vector2(-0.02, 0.24), Vector2(-0.075, 0.23), Vector2(-0.07, 0.19), Vector2(-0.03, 0.17)]), 0.09, Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 0.008); k.cyl(0.022, 0.13, Vector3.ZERO, "steel", Vector3.ZERO, 12, 0.003), Vector3(1.1, 0, 0.33)))
	for s in [-1.0, 1.0]: _lamps.append(B.lamp(self, Vector3(0.2 * s, 1.105, 0.255), 0.022))

func refresh(dt: float) -> void:
	for l in _lamps: B.follow(l, device, dt)
	var mated := device != null and bool(device.state.get("docked", false)) and int(device.state.get("phase", 0)) != CASTING     # hooks let go before the boat leaves
	_grip = lerpf(_grip, 1.0 if mated else 0.0, 1.0 - exp(-3.0 * dt))
	for h in _hooks: h.rotation.y = lerpf(0.75, 0.0, _grip)

## Walk-through: side blocks, lintel and a threshold level with the plate you see.
func colliders() -> Array:
	var s := Vector3(2.3, 2.3, 0.6); var w := 0.52
	return [[Vector3(w, s.y, 0.5), Vector3(-(s.x - w) * 0.5, 0, 0.25)], [Vector3(w, s.y, 0.5), Vector3((s.x - w) * 0.5, 0, 0.25)], [Vector3(s.x - 2.0 * w, 0.17, 0.5), Vector3(0, 1.065, 0.25)], [Vector3(s.x - 2.0 * w, 0.21, 0.5), Vector3(0, -1.035, 0.25)]]

func _make(k: MeshKit, d: MeshKit) -> void:
	var z_ := Vector3(90, 0, 0)
	# hull ring and tunnel
	k.lathe(PackedVector2Array([Vector2(HOLE, 0.0), Vector2(1.14, 0.0), Vector2(1.14, 0.05), Vector2(1.13, 0.06), Vector2(1.07, 0.065), Vector2(1.07, 0.24), Vector2(1.11, 0.25), Vector2(1.11, 0.29), Vector2(1.075, 0.3), Vector2(1.07, 0.42), Vector2(1.09, 0.44), Vector2(1.09, 0.5), Vector2(1.045, 0.5), Vector2(HOLE, 0.48), Vector2(HOLE, 0.0)]), Vector3.ZERO, "paint_white", z_, 56)
	B.bolt_ring(d, B.along(Vector3(0, 0, 0.062), Vector3.BACK), 1.104, 28, 0.016)
	k.ring(1.066, 0.03, Vector3(0, 0, 0.508), B.rubber(Color(0.85, 0.30, 0.07)), z_, 56, 8); k.ring(1.034, 0.01, Vector3(0, 0, 0.5), "rubber", z_, 48, 6)
	k.pipe_ring(1.074, 1.068, 0.08, Vector3(0, 0, 0.145), "hazard", z_, 56)
	# gussets between hull ring and mid ring
	for i in 16:
		if i % 4 == 0: continue
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, TAU * i / 16.0), Vector3.ZERO); k.box(Vector3(0.045, 0.022, 0.19), Vector3(1.09, 0, 0.155), "paint_white", 0.0); k.xf = o
	# guide petals: flared plates that catch the other ring
	for i in 4:
		var a := TAU * i / 4.0; var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO)
		B.prism(k, PackedVector2Array([Vector2(1.075, 0.3), Vector2(1.115, 0.3), Vector2(1.115, 0.5), Vector2(1.15, 0.595), Vector2(1.13, 0.6), Vector2(1.093, 0.51)]), 0.3, Vector3.ZERO, "paint_yellow", z_, 0.004); k.xf = o
	# hook brackets with their rams
	for i in 4:
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, TAU * (i + 0.5) / 4.0), Vector3.ZERO)
		for y in [-0.062, 0.062]: k.box(Vector3(0.1, 0.016, 0.12), Vector3(1.08, y, 0.32), "steel_dark", 0.004)
		k.cyl(0.03, 0.2, Vector3(1.09, 0.0, 0.17), "steel_dark", z_, 12, 0.004).cyl(0.014, 0.1, Vector3(1.09, 0, 0.27), "steel", z_, 8, 0.0); k.xf = o
	k.tube(_arc(1.082, 0.215, 20.0, 160.0), 0.011, "rubber", 6, 0.0); k.tube(_arc(1.082, 0.215, 200.0, 340.0), 0.011, "rubber", 6, 0.0)
	# threshold plate and grab rails inside
	k.box(Vector3(0.76, 0.02, 0.48), Vector3(0, -0.95, 0.25), "steel_dark", 0.0)
	for i in 7: k.box(Vector3(0.7, 0.012, 0.018), Vector3(0, -0.936, 0.05 + 0.066 * i), "paint_yellow" if i in [0, 6] else "steel", 0.003)
	for s in [-1.0, 1.0]: DevKit.handle(k, 0.4, Vector3((HOLE - 0.008) * s, 0.0, 0.25), Vector3(0, -90.0 * s, 90), "paint_yellow", 0.012, 0.045)
	# junction box on top
	k.box(Vector3(0.6, 0.075, 0.17), Vector3(0, 1.105, 0.17), "paint_dark", 0.012); B.plate(d, "DOCK", Vector3(0, 1.105, 0.255), 0.03)
	B.ports(k, def, {"power": 0.0})

func _arc(r: float, z: float, from: float, to: float) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in 25: var a := deg_to_rad(lerpf(from, to, i / 24.0)); p.append(Vector3(cos(a) * r, sin(a) * r, z))
	return p
