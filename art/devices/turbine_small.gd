extends MachineVisual
## Ducted rotor on a tripod. The ring keeps weed and divers out of the blades.
const HUB := Vector3(0, 2.0, 0.08)
var rotor: Node3D
var speed := 0.0
var way := 1.0
var wheel: MeshInstance3D
var _wheel := ""

func build() -> void:
	DevKit.add(self, "turbine_small", _model); rotor = Node3D.new(); rotor.position = HUB + Vector3(0, 0, 0.22); add_child(rotor); wheel = DevKit.add(rotor, "turbine_small_rotor", _rotor)
	lamp(0.028, Vector3(0, 0.62, 0.198)); settle(); rotor.rotation.z = randf() * TAU

func _model(k: MeshKit) -> void:
	# duct: a flared ring with stiffeners
	var o := 0.975
	k.lathe(PackedVector2Array([Vector2(o - 0.055, -0.20), Vector2(o - 0.012, -0.215), Vector2(o, -0.18), Vector2(o - 0.03, 0.0), Vector2(o - 0.008, 0.17), Vector2(o, 0.20), Vector2(o - 0.02, 0.225), Vector2(o - 0.055, 0.21), Vector2(o - 0.085, 0.0), Vector2(o - 0.055, -0.20)]), HUB + Vector3(0, 0, 0.20), "paint_yellow", DevKit.UP, 40, true)
	for z in [0.10, 0.30]: k.ring(o - 0.010, 0.012, HUB + Vector3(0, 0, z), "steel_dark", DevKit.UP, 40, 6)
	for i in 12:
		var a := TAU * (i + 0.5) / 12; DevKit.bolt(k, 0.017, HUB + Vector3(cos(a) * (o - 0.035), sin(a) * (o - 0.035), 0.412), "steel_dark", 0.012)
	# stator arms carry the generator pod
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2; var d := Vector3(cos(a), sin(a), 0)
		k.box(Vector3(0.78, 0.030, 0.15), HUB + d * 0.53 + Vector3(0, 0, -0.10), "paint_yellow", 0.010, Vector3(0, 0, rad_to_deg(a)))
	k.lathe(PackedVector2Array([Vector2(0, -0.62), Vector2(0.05, -0.61), Vector2(0.10, -0.55), Vector2(0.145, -0.40), Vector2(0.16, -0.22), Vector2(0.16, 0.08), Vector2(0.15, 0.10), Vector2(0, 0.10)]), HUB, "paint_white", DevKit.UP, 24, true)
	for z in [-0.24, 0.02]: k.ring(0.163, 0.010, HUB + Vector3(0, 0, z), "steel", DevKit.UP, 24, 6)
	DevKit.fins(k, Vector2(0.24, 0.24), 0.03, 7, HUB + Vector3(0, 0.15, -0.11), Vector3(-90, 0, 0), "paint_white", 0.008)
	# mast, collar, tripod
	k.cyl(0.075, 0.66, Vector3(0, 0.68, 0), "steel_dark", Vector3.ZERO, 18, 0.0); k.cyl(0.125, 0.05, Vector3(0, 1.005, 0), "steel", Vector3.ZERO, 18, 0.008)
	k.box(Vector3(0.40, 0.10, 0.30), Vector3(0, 1.055, 0.08), "steel_dark", 0.02); k.cyl(0.12, 0.05, Vector3(0, 0.50, 0), "steel", Vector3.ZERO, 18, 0.008)
	for i in 8: var a := TAU * i / 8.0; k.cyl(0.012, 0.03, Vector3(cos(a) * 0.10, 1.03, sin(a) * 0.10), "steel_dark", Vector3.ZERO, 6, 0.0)
	for f in [Vector3(-0.74, 0, 0.40), Vector3(0.74, 0, 0.40), Vector3(-0.74, 0, -0.40), Vector3(0.74, 0, -0.40)]:
		k.tube(PackedVector3Array([Vector3(0, 0.90, 0) + f * 0.08, f * 0.92 + Vector3(0, 0.10, 0)]), 0.034, "steel_dark", 10, 0.0); k.tube(PackedVector3Array([Vector3(0, 0.46, 0) + f * 0.12, f * 0.60 + Vector3(0, 0.36, 0)]), 0.020, "steel_dark", 8, 0.0)
		k.cyl(0.155, 0.045, f + Vector3(0, 0.022, 0), "concrete", Vector3.ZERO, 16, 0.012, 0.135); k.cyl(0.05, 0.08, f * 0.96 + Vector3(0, 0.08, 0), "steel", Vector3.ZERO, 12, 0.006)
		k.cyl(0.013, 0.20, f * 1.06 + Vector3(0, 0.08, 0.04), "steel", Vector3.ZERO, 6, 0.0)
	# junction box and its cable up the mast
	k.box(Vector3(0.24, 0.30, 0.15), Vector3(0, 0.55, 0.120), "paint_white", 0.015); DevKit.bolt_frame(k, Vector2(0.20, 0.26), 2, 3, Vector3(0, 0.55, 0.195), Vector3.ZERO, 0.008)
	DevKit.plate(k, "1600 W", Vector3(0, 0.50, 0.195), Vector3.ZERO, 0.036); DevKit.hazard(k, Vector2(0.19, 0.022), Vector3(0, 0.555, 0.195))
	k.tube(PackedVector3Array([Vector3(0.09, 0.70, 0.12), Vector3(0.09, 0.80, 0.12), Vector3(0.105, 1.15, 0.02), Vector3(0.06, 1.87, -0.02)]), 0.013, "rubber", 7, 0.05)
	k.tube(PackedVector3Array([Vector3(0, 0.45, 0.05), Vector3(0, 0.25, -0.05), Vector3(0, 0.25, -0.42)]), 0.026, "rubber", 8, 0.08); k.box(Vector3(0.05, 0.25, 0.05), Vector3(0, 0.125, -0.36), "steel_dark", 0.006); k.box(Vector3(0.18, 0.02, 0.14), Vector3(0, 0.01, -0.36), "steel_dark", 0.004)
	DevKit.ports(k, def, 0.05)
func _rotor(k: MeshKit) -> void:
	for i in 5:
		var old := k.xf; k.xf = Transform3D(Basis(Vector3.BACK, TAU * i / 5.0), Vector3.ZERO)
		DevKit.blade(k, 0.10, 0.72, 0.20, 0.17, 58.0, 20.0, "steel", 6, 0.16, 1.0); DevKit.blade(k, 0.72, 0.885, 0.17, 0.12, 20.0, 15.0, "paint_orange", 2, 0.11); k.xf = old
	k.lathe(PackedVector2Array([Vector2(0.14, -0.10), Vector2(0.145, 0.04), Vector2(0.125, 0.12), Vector2(0.075, 0.185), Vector2(0.03, 0.21), Vector2(0, 0.215)]), Vector3.ZERO, "paint_orange", DevKit.UP, 24, true)

func animate(dt: float) -> void:
	if device == null: return
	_wheel = screw(device, wheel, _wheel); var c := Ocean.current(device.world_pos(), Sim.time)
	way = -1.0 if c.x + c.z < 0.0 else 1.0
	speed = DevKit.ease_to(speed, way * 7.5 * float(device.state.spin), 2.0, dt); rotor.rotation.z = fposmod(rotor.rotation.z - speed * dt, TAU)
## The rotor that was fitted is the one that turns, a plain one or one from a wreck. Only looks again when it changed; `was` is what this returned last.
static func screw(d: Device, on: MeshInstance3D, was: String) -> String:
	var now: String = d.fit[0] if not d.fit.is_empty() else ""
	if now == was: return was
	if now != "":
		on.mesh = PartArt.mesh(now); var std := PartArt.size(Assembly.standard("rotor")); var own := PartArt.size(now); var b := Basis.from_scale((AssemblyView.SEATS[d.def_id][0][2] as Vector3) * std[std.max_axis_index()] / own[own.max_axis_index()]); on.transform = Transform3D(b, -(b * PartArt.hub(now)))
	return now
