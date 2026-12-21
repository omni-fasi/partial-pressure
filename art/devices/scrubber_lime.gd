extends DeviceVisual
## Lime canister with a window: white granules turn violet as the cartridge fills with CO2.
const B := preload("res://art/devices/lib_b.gd")
const CAN := Vector3(-0.13, -0.03, 0.2)
var _lime: B.Glass
var _fan: B.Rotor
var _lamp: DevLamp
var _co2: DevDial

func build() -> void:
	B.parts(self, "scrubber_lime", _make)
	_lime = B.glass_pane(self, CAN + Vector3(0, 0, 0.158), Vector2(0.07, 0.34), Color(0.93, 0.91, 0.86), {"grain": 1.0, "glow": 0.06, "empty": Color(0.36, 0.17, 0.55)})
	_lime.put(0.8, 0.0)
	_fan = B.fan(self, Vector3(0.2, 0.17, 0.27), 0.105)
	_co2 = B.dial(self, Vector3(0.2, -0.05, 0.21), 0.052, "CO2", 0.4, Vector3.ZERO, 0.2)
	_lamp = B.lamp(self, Vector3(0.29, -0.15, 0.215), 0.017)

func refresh(dt: float) -> void:
	_fan.spin(-26.0 * B.effort(device), dt); B.follow(_lamp, device, dt)
	if device == null: return
	_lime.visible = B.value(device, ["loaded"], 1.0) > 0.5
	_lime.put(1.0 - B.value(device, ["used"], 0.0) / 90.0, 0.0, dt)         # a cartridge holds 90 mol
	var r := device.room()
	B.aim(_co2, r.partial(Defs.Gas.CO2) / 5.0 if r else 0.0, dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.7, 0.86, 0.04), Vector3(0, 0, 0.02), "paint_dark", 0.01)
	B.bolt_rect(d, Vector2(0.65, 0.81), 3, 3, Vector3(0, 0, 0.04), 0.011)
	# canister
	k.lathe(PackedVector2Array([Vector2(0.0, -0.29), Vector2(0.11, -0.29), Vector2(0.15, -0.26), Vector2(0.15, 0.24), Vector2(0.165, 0.245), Vector2(0.165, 0.275), Vector2(0.15, 0.28)]), CAN, "paint_orange", Vector3.ZERO, 28)
	k.lathe(PackedVector2Array([Vector2(0.165, 0.28), Vector2(0.165, 0.31), Vector2(0.13, 0.335), Vector2(0.06, 0.35), Vector2(0.0, 0.35)]), CAN, "paint_white", Vector3.ZERO, 28)
	k.box(Vector3(0.105, 0.4, 0.03), CAN + Vector3(0, 0, 0.142), "steel_dark", 0.008)
	B.bolt_rect(d, Vector2(0.088, 0.375), 2, 5, CAN + Vector3(0, 0, 0.157), 0.005, "brass")
	for a in [-60.0, 60.0]:
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.UP, deg_to_rad(a)), CAN); B.latch(k, Vector3(0, 0.27, 0.16), 0.11); k.xf = o
	B.grab(k, CAN + Vector3(-0.07, 0.345, 0.0), CAN + Vector3(0.07, 0.345, 0.0), Vector3(0, 0.06, 0), 0.011, "rubber")
	for y in [-0.2, 0.15]:
		k.pipe_ring(0.158, 0.148, 0.03, CAN + Vector3(0, y, 0), "steel", Vector3.ZERO, 28)
		k.box(Vector3(0.12, 0.05, 0.1), Vector3(CAN.x, CAN.y + y, 0.07), "steel_dark", 0.006)
	# blower housing and duct into the canister
	k.box(Vector3(0.27, 0.58, 0.17), Vector3(0.2, 0.06, 0.125), "paint_white", 0.025)
	k.lathe(PackedVector2Array([Vector2(0.128, 0.0), Vector2(0.128, 0.07), Vector2(0.12, 0.085), Vector2(0.11, 0.08), Vector2(0.108, 0.0), Vector2(0.0, 0.0)]), Vector3(0.2, 0.17, 0.21), "paint_dark", Vector3(90, 0, 0), 28)
	B.guard(k, Vector3(0.2, 0.17, 0.296), 0.112, "steel", Vector3.ZERO, 4, 0.003)
	k.tube(PackedVector3Array([Vector3(0.12, 0.41, 0.13), Vector3(0.0, 0.41, 0.13), Vector3(-0.13, 0.41, 0.2), Vector3(-0.13, 0.31, 0.2)]), 0.045, "rubber", 14, 0.12)
	k.box(Vector3(0.16, 0.12, 0.13), Vector3(0.18, 0.385, 0.125), "paint_white", 0.02)
	# clean air outlet
	k.box(Vector3(0.27, 0.12, 0.13), Vector3(0.2, -0.32, 0.105), "paint_white", 0.015)
	B.louvres(k, Vector2(0.22, 0.09), 4, Vector3(0.2, -0.32, 0.172), "paint_white")
	k.cyl(0.05, 0.16, Vector3(0.06, -0.34, 0.12), "paint_white", Vector3(0, 0, 90), 16, 0.0)
	k.cyl(0.045, 0.08, CAN + Vector3(0.04, -0.31, -0.05), "steel", Vector3.ZERO, 14, 0.0)
	B.plate(d, "LIME SCRUBBER", Vector3(0.18, -0.2, 0.212), 0.018)
	B.plate(d, "CHANGE WHEN VIOLET", CAN + Vector3(0, -0.245, 0.156), 0.0095, Vector3.ZERO, "paint_white", B.INK)
	k.tube(PackedVector3Array([Vector3(0, -0.4, 0.15), Vector3(0, -0.34, 0.15), Vector3(0, -0.2, 0.1), Vector3(0.09, -0.15, 0.1)]), 0.012, "rubber", 8, 0.05)
	B.ports(k, def)
