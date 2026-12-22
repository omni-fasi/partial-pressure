class_name PartArt
extends RefCounted
## Models of the machine parts, plain for now: centred on the origin, inside a 0.5 m cube, the heavy ones inside 0.9 m. Axles run along Z.
## mesh() is cached; build() draws the same shapes into any MeshKit (the hand and the icons scale it down through k.xf).
static var _c := {}

static func mesh(item_id: String) -> Mesh:
	if not _c.has(item_id): var k := MeshKit.new(); build(k, item_id); _c[item_id] = k.mesh()
	return _c[item_id]
static func size(item_id: String) -> Vector3: return mesh(item_id).get_aabb().size

## m turns a material name into a material: ItemModel passes its own for things in the hand.
static func build(k: MeshKit, item_id: String, m := Callable()) -> void:
	var f := func(n: String) -> Variant: return m.call(n) if m.is_valid() else n
	match Assembly.part_type(item_id):
		"motor":
			var g := 1.9 if item_id == "part_motor_winch" else 1.0
			var coat: Variant = f.call("paint_orange" if g > 1.0 else "paint_grey")
			k.cyl(0.15 * g, 0.30 * g, Vector3(0, 0, -0.03 * g), coat, Vector3(90, 0, 0), 20).cyl(0.03 * g, 0.44 * g, Vector3(0, 0, 0.01 * g), f.call("steel"), Vector3(90, 0, 0), 12)
			k.box(Vector3(0.28, 0.04, 0.24) * g, Vector3(0, -0.16, -0.03) * g, f.call("steel_dark")).box(Vector3(0.12, 0.07, 0.12) * g, Vector3(0, 0.165, -0.03) * g, coat)
		"gearbox":
			k.box(Vector3(0.34, 0.30, 0.22), Vector3.ZERO, f.call("rust" if item_id == "part_gearbox_trawler" else "paint_grey"), 0.03)
			k.cyl(0.04, 0.42, Vector3(-0.07, 0.04, 0), f.call("steel"), Vector3(90, 0, 0), 12).cyl(0.055, 0.34, Vector3(0.08, -0.05, 0), f.call("steel"), Vector3(90, 0, 0), 12)
			k.box(Vector3(0.40, 0.03, 0.28), Vector3(0, 0, 0), f.call("steel_dark"), 0.006)
		"propeller":
			var r := 0.42 if item_id == "part_propeller_brass" else 0.23
			_blades(k, 3, r, f.call("brass" if r > 0.3 else "steel"))
		"rotor":
			if item_id == "part_rotor_aircraft": _blades(k, 3, 0.43, f.call("steel_dark"))
			else: _blades(k, 5, 0.23, f.call("paint_white"))
		"pump":
			k.cyl(0.14, 0.14, Vector3(-0.04, 0, 0), f.call("paint_teal" if item_id == "part_pump_dive" else "paint_grey"), Vector3(90, 0, 0), 20).cyl(0.09, 0.22, Vector3(-0.04, 0, -0.12), f.call("steel_dark"), Vector3(90, 0, 0), 16)
			k.cyl(0.045, 0.24, Vector3(0.05, 0.12, 0), f.call("steel"), Vector3.ZERO, 14).cyl(0.065, 0.025, Vector3(0.05, 0.23, 0), f.call("steel"), Vector3.ZERO, 14).cyl(0.045, 0.12, Vector3(-0.04, 0, 0.12), f.call("steel"), Vector3(90, 0, 0), 14)
			k.box(Vector3(0.24, 0.03, 0.28), Vector3(-0.04, -0.155, -0.04), f.call("steel_dark"))
		"board":
			k.box(Vector3(0.44, 0.34, 0.03), Vector3(0, 0, -0.03), f.call("steel_dark"), 0.006)
			for i in 3: k.box(Vector3(0.10, 0.12, 0.07), Vector3(-0.14 + 0.14 * i, 0.07, 0.02), f.call("paint_dark"), 0.008)
			for i in 3: k.box(Vector3(0.38, 0.016, 0.02), Vector3(0, -0.05 - 0.04 * i, 0.0), f.call("copper"), 0.003)
		"cells":
			var lander := item_id == "part_cells_lander"
			k.box(Vector3(0.42, 0.05, 0.30), Vector3(0, -0.14, 0), f.call("steel_dark"), 0.01)
			for i in 4: k.box(Vector3(0.09, 0.24, 0.24), Vector3(-0.15 + 0.10 * i, 0, 0), f.call("paint_white" if lander else "paint_yellow"), 0.012).cyl(0.015, 0.03, Vector3(-0.15 + 0.10 * i, 0.13, 0.06), f.call("copper"), Vector3.ZERO, 8, 0.0)
			k.box(Vector3(0.42, 0.03, 0.26), Vector3(0, 0.04, 0), f.call("paint_orange" if lander else "steel"), 0.005)
		"gauges":
			k.box(Vector3(0.44, 0.22, 0.05), Vector3(0, 0, -0.03), f.call("paint_dark"), 0.01)
			for i in 3: k.cyl(0.062, 0.05, Vector3(-0.14 + 0.14 * i, 0, 0.015), f.call("brass"), Vector3(90, 0, 0), 18).cyl(0.05, 0.004, Vector3(-0.14 + 0.14 * i, 0, 0.042), f.call("paint_white"), Vector3(90, 0, 0), 18, 0.0).box(Vector3(0.006, 0.04, 0.003), Vector3(-0.14 + 0.14 * i, 0.012, 0.046), f.call("black"), 0.0, Vector3(0, 0, -30 + 25 * i))

static func _blades(k: MeshKit, n: int, r: float, mat: Variant) -> void:
	k.cyl(r * 0.22, r * 0.5, Vector3.ZERO, mat, Vector3(90, 0, 0), 16)
	var was := k.xf
	for i in n:
		k.xf = was * Transform3D(Basis(Vector3.BACK, TAU * i / n) * Basis(Vector3.UP, deg_to_rad(28.0)), Vector3.ZERO)
		k.box(Vector3(r * 0.34, r * 0.82, r * 0.06), Vector3(0, r * 0.57, 0), mat, r * 0.02)
	k.xf = was
