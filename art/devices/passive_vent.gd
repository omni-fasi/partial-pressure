extends DeviceVisual
## A hole with a louvred cap. Nothing moves in it but the air.
const B := preload("res://art/devices/lib_b.gd")
func build() -> void: B.parts(self, "passive_vent", _make)
func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.36, 0.38, 0.02), Vector3(-0.01, 0, 0.01), "paint_dark", 0.006)
	B.bolt_rect(d, Vector2(0.31, 0.33), 2, 2, Vector3(-0.01, 0, 0.02), 0.011)
	k.lathe(PackedVector2Array([Vector2(0.175, 0.0), Vector2(0.17, 0.07), Vector2(0.162, 0.115), Vector2(0.15, 0.13), Vector2(0.14, 0.122), Vector2(0.14, 0.06), Vector2(0.0, 0.06)]), Vector3(-0.01, 0, 0.018), "paint_white", Vector3(90, 0, 0), 32)
	k.cyl(0.138, 0.003, Vector3(-0.01, 0, 0.081), "black", Vector3(90, 0, 0), 24, 0.0)
	for i in 6:                                        # slats cut to the round opening
		var y := (i - 2.5) * 0.045; k.box(Vector3(2.0 * sqrt(0.0196 - y * y), 0.036, 0.004), Vector3(-0.01, y, 0.115), "steel", 0.0, Vector3(38, 0, 0))
	k.box(Vector3(0.014, 0.28, 0.01), Vector3(-0.01, 0, 0.136), "steel_dark", 0.002)
	k.ring(0.152, 0.006, Vector3(-0.01, 0, 0.146), "paint_orange", Vector3(90, 0, 0), 32, 6)
	B.plate(d, "VENT", Vector3(-0.01, -0.172, 0.022), 0.013)
	B.ports(k, def, {"gas": 0.02})
