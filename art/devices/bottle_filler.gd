extends DeviceVisual
## Filling panel with a padded cradle. The diver's cylinder stands in it while it fills.
const B := preload("res://art/devices/lib_b.gd")
var _lamp: DevLamp
var _pipe: DevDial
var _bottle: DevDial
var _cyl: MeshInstance3D
var _whip: MeshInstance3D
var _idle: MeshInstance3D
var _wait := 0.0
var _fill := 0.0

func build() -> void:
	B.parts(self, "bottle_filler", _make)
	_bottle = B.dial(self, Vector3(-0.13, 1.33, 0.045), 0.105, "bar", 0.92, Vector3.ZERO, 0.55); _pipe = B.dial(self, Vector3(0.13, 1.36, 0.045), 0.068, "pipe", 1.0, Vector3.ZERO, 0.7)
	_lamp = B.lamp(self, Vector3(0.09, 1.235, 0.045), 0.02)
	_cyl = B.part(self, "bottle_filler_cyl", func(k: MeshKit) -> void: B.diving_bottle(k, 0.1, 0.72, Vector3.ZERO), Vector3(-0.14, 0.19, 0.17))
	_whip = B.part(self, "bottle_filler_whip", func(k: MeshKit) -> void: B.hose(k, PackedVector3Array([Vector3(-0.01, 1.15, 0.05), Vector3(-0.01, 1.08, 0.12), Vector3(0.05, 1.0, 0.2), Vector3(-0.05, 1.0, 0.19), Vector3(-0.09, 1.0, 0.17)]), 0.011), Vector3.ZERO, Vector3.ZERO, false)
	_idle = B.part(self, "bottle_filler_idle", func(k: MeshKit) -> void:
		B.hose(k, PackedVector3Array([Vector3(-0.01, 1.15, 0.05), Vector3(-0.01, 1.08, 0.12), Vector3(0.02, 0.62, 0.17), Vector3(0.19, 0.62, 0.14), Vector3(0.19, 0.95, 0.1)]), 0.011)
		k.box(Vector3(0.03, 0.06, 0.03), Vector3(0.19, 0.98, 0.1), "brass", 0.006).cyl(0.02, 0.03, Vector3(0.19, 0.985, 0.125), "paint_orange", Vector3(90, 0, 0), 10, 0.004), Vector3.ZERO, Vector3.ZERO, false)
	_hold(true)

func _hold(on: bool) -> void: _cyl.visible = on; _whip.visible = on; _idle.visible = not on

func refresh(dt: float) -> void:
	B.follow(_lamp, device, dt)
	if device == null: return
	B.aim(_pipe, B.press(device.net_named("gas"), 23000.0), dt)
	var b: Variant = device.get("bottle"); var got: bool = b is Dictionary and not b.is_empty()
	if got != _cyl.visible: _hold(got)
	_wait -= dt
	if _wait <= 0.0:                                  # reading the bottle builds a GasMix, four times a second is plenty
		_wait = 0.25; _fill = 0.0
		if got and b.get("meta", {}).get("mix") is Array:
			var it := Registry.item(b.id); _fill = GasMix.from_data(b.meta.mix).pressure(float(it.get("litres", 12.0)) / 1000.0) / float(it.get("max_kpa", 23000.0))
	B.aim(_bottle, _fill, dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	B.skid(k, 0.9, 0.6)
	k.box(Vector3(0.86, 1.46, 0.28), Vector3(0, 0.83, -0.14), "paint_white", 0.025); k.box(Vector3(0.88, 0.04, 0.32), Vector3(0, 1.575, -0.14), "paint_orange", 0.01)
	# gauge panel
	k.box(Vector3(0.52, 0.36, 0.05), Vector3(0, 1.32, 0.018), "paint_dark", 0.01); B.bolt_rect(d, Vector2(0.485, 0.325), 3, 3, Vector3(0, 1.32, 0.043), 0.008)
	B.plate(d, "BOTTLE STATION", Vector3(0.13, 1.185, 0.043), 0.015)
	k.box(Vector3(0.07, 0.05, 0.07), Vector3(-0.01, 1.165, 0.035), "brass", 0.006)
	# cradle: tray, two padded yokes, chain
	k.box(Vector3(0.34, 0.05, 0.3), Vector3(-0.14, 0.155, 0.14), "steel_dark", 0.008); k.cyl(0.118, 0.02, Vector3(-0.14, 0.185, 0.17), "rubber", Vector3.ZERO, 20, 0.004)
	for y in [0.42, 0.74]:
		var yoke := PackedVector2Array([Vector2(-0.16, -0.15), Vector2(0.16, -0.15), Vector2(0.16, 0.0)])
		for i in 9: var a := PI * i / 8.0; yoke.append(Vector2(cos(a) * 0.112, -sin(a) * 0.112))
		yoke.append(Vector2(-0.16, 0.0)); B.prism(k, yoke, 0.05, Vector3(-0.14, y, 0.17), "paint_orange", Vector3(90, 0, 0), 0.006)
	# right side: charging valve and moisture trap
	k.tube(PackedVector3Array([Vector3(0.4, 0.8, 0), Vector3(0.3, 0.8, 0.06), Vector3(0.3, 1.12, 0.06), Vector3(0.02, 1.165, 0.04)]), 0.018, "steel", 10, 0.05)
	k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.035, 0.01), Vector2(0.045, 0.03), Vector2(0.045, 0.22), Vector2(0.05, 0.225), Vector2(0.05, 0.25), Vector2(0.02, 0.26)]), Vector3(0.3, 0.5, 0.07), "brass", Vector3.ZERO, 18); k.cyl(0.018, 0.06, Vector3(0.3, 0.77, 0.065), "steel", Vector3.ZERO, 10, 0.0)
	k.box(Vector3(0.06, 0.06, 0.06), Vector3(0.3, 0.98, 0.06), "brass", 0.008); DevKit.wheel(k, 0.06, Vector3(0.3, 0.98, 0.09), Vector3.ZERO, "paint_orange", 5, 0.05)
	B.louvres(k, Vector2(0.22, 0.16), 5, Vector3(0.26, 0.27, 0.0), "paint_white"); B.text(d, "CHECK THE MIX", Vector3(0.24, 0.42, 0.001), 0.02, Vector3.ZERO, Color(0.75, 0.13, 0.05))
	B.ports(k, def, {"power": 0.0, "gas": 0.02})
