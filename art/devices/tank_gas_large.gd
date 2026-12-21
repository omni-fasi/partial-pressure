extends DeviceVisual
## Horizontal pressure vessel on two saddles, manway at the front end, gas-coloured bands.
const B := preload("res://art/devices/lib_b.gd")
const Y := 1.2
var _needle: DevDial
var _band: MeshInstance3D
var _gas := -2

func build() -> void:
	B.parts(self, "tank_gas_large", _make)
	_needle = B.dial(self, Vector3(0.0, 0.62, 1.93), 0.085, "bar", 0.86, Vector3.ZERO, 0.6)
	_band = B.part(self, "tank_gas_large_band", func(k: MeshKit) -> void:
		for z in [-1.0, 1.0]: k.lathe(PackedVector2Array([Vector2(0.905, -0.09), Vector2(0.905, 0.09)]), Vector3(0, Y, z * 0.62), "paint_white", Vector3(90, 0, 0), 44), Vector3.ZERO, Vector3.ZERO, false)
	_show(-1)
func _show(gas: int) -> void:
	if gas != _gas: _gas = gas; _band.material_override = B.gas_mat(gas) if gas >= 0 else B.grey()
func refresh(dt: float) -> void:
	if device == null: return
	var n := device.net(0); B.aim(_needle, B.press(n, 20000.0), dt); _show(B.main_gas(n))

func _make(k: MeshKit, d: MeshKit) -> void:
	var c := Vector3(0, Y, 0); var along_z := Vector3(90, 0, 0)
	var p := PackedVector2Array([Vector2(0.0, -2.08)])
	for i in range(1, 7): var a := -PI / 2 + PI / 2 * i / 6.0; p.append(Vector2(cos(a) * 0.9, -1.62 + sin(a) * 0.46))
	for i in 7: var a := PI / 2 * i / 6.0; p.append(Vector2(cos(a) * 0.9, 1.62 + sin(a) * 0.46))
	k.lathe(p, c, "paint_white", along_z, 44, true)
	for z in [-1.62, 0.0, 1.62]: k.ring(0.901, 0.012, c + Vector3(0, 0, z), "paint_white", along_z, 44, 6)
	# saddles, straps, runners
	for z in [-1.15, 1.15]:
		var arc := PackedVector2Array([Vector2(-0.82, 0.06), Vector2(0.82, 0.06), Vector2(0.86, 0.95)])
		for i in 13: var a := deg_to_rad(lerpf(-18.0, -162.0, i / 12.0)); arc.append(Vector2(cos(a) * 0.905, Y + sin(a) * 0.905))
		arc.append(Vector2(-0.86, 0.95))
		B.prism(k, arc, 0.16, Vector3(0, 0, z), "paint_dark", Vector3.ZERO, 0.012)
		k.box(Vector3(1.8, 0.05, 0.3), Vector3(0, 0.045, z), "paint_dark", 0.01)
		for x in [-0.8, 0.8]: d.cyl(0.03, 0.03, Vector3(x, 0.08, z + 0.11), "steel", Vector3.ZERO, 6, 0.004).cyl(0.03, 0.03, Vector3(x, 0.08, z - 0.11), "steel", Vector3.ZERO, 6, 0.004)
		k.pipe_ring(0.922, 0.9, 0.09, c + Vector3(0, 0, z), "steel_dark", along_z, 44)
	for x in [-0.72, 0.72]: k.box(Vector3(0.1, 0.09, 3.0), Vector3(x, 0.045, 0), "paint_dark", 0.01)
	# manway with davit on the front dome
	k.cyl(0.3, 0.16, c + Vector3(0, 0.12, 2.04), "paint_white", along_z, 32, 0.01).cyl(0.36, 0.035, c + Vector3(0, 0.12, 2.12), "paint_white", along_z, 32, 0.006)
	k.cyl(0.36, 0.04, c + Vector3(0, 0.12, 2.162), "paint_orange", along_z, 32, 0.008)
	B.bolt_ring(d, B.along(c + Vector3(0, 0.12, 2.18), Vector3.BACK), 0.32, 14, 0.018)
	DevKit.handle(k, 0.2, c + Vector3(0, 0.12, 2.18), Vector3.ZERO, "steel", 0.011, 0.02)
	k.tube(PackedVector3Array([c + Vector3(0.42, -0.05, 2.02), c + Vector3(0.42, 0.42, 2.1), c + Vector3(0.0, 0.42, 2.14), c + Vector3(0, 0.3, 2.15)]), 0.02, "steel_dark", 8, 0.12)
	# gauge board and valve, front low
	k.box(Vector3(0.32, 0.4, 0.05), Vector3(0, 0.6, 1.9), "paint_dark", 0.01); k.box(Vector3(0.08, 0.42, 0.06), Vector3(0, 0.25, 1.87), "paint_dark", 0.006)
	B.plate(d, "12 m³  200 BAR", Vector3(0, 0.47, 1.926), 0.024)
	k.tube(PackedVector3Array([Vector3(0.0, 0.7, 1.86), Vector3(0, 0.78, 1.8), Vector3(0, 0.72, 1.72)]), 0.014, "copper", 8, 0.04)
	# top: relief valves, lifting lugs, walkway strip
	for z in [-0.35, 0.35]:
		k.cyl(0.07, 0.08, c + Vector3(0, 0.92, z), "steel", Vector3.ZERO, 16, 0.008).cyl(0.04, 0.12, c + Vector3(0, 0.96, z), "brass", Vector3.ZERO, 8, 0.006)
	for z in [-1.4, 1.4]:
		B.prism(k, PackedVector2Array([Vector2(-0.1, -0.05), Vector2(0.1, -0.05), Vector2(0.05, 0.1), Vector2(-0.05, 0.1)]), 0.03, c + Vector3(0, 0.88, z), "paint_orange", Vector3(0, 90, 0), 0.004)
	for s in [-1.0, 1.0]:
		var side := Vector3(0, 90.0 * s, 0); B.text(d, "HP GAS", c + Vector3(0.9065 * s, 0.05, 0), 0.17, side, Color(0.85, 0.3, 0.06)); B.text(d, "200 BAR", c + Vector3(0.9 * s, -0.17, 0), 0.07, side)
	# line to the back port
	k.tube(PackedVector3Array([c + Vector3(0, -0.88, -1.3), Vector3(0, 0.2, -1.3), Vector3(0, 0.2, -1.9), Vector3(0, 0.4, -2.0), Vector3(0, 0.4, -2.16)]), 0.045, "steel", 12, 0.12)
	B.ports(k, def, {"gas": 0.04})
