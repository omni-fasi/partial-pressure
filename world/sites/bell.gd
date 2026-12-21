extends "res://world/sites/site.gd"
## A diving bell, lowered to 160 m so that the office could say a bell had gone down, then lost when its wire parted.
## Rated to 300 m. Its emergency case lies beside it with a bottle of heliox, which is worth having on the slope.

func setup() -> void: id = "bell"; title = "Lost diving bell"; radius = 7.0

func locate() -> void:
	var c := WorldGen.canyon(505.0)
	pos = seek(float(c.x) - 14.0, 505.0, 160.0, 70.0, 6.0, 300.0); yaw = 1.1

func describe() -> String: return "Closed diving bell, rated to 300 m. Lift wire parted. The trunk at the bottom is open."

func build() -> void:
	var k := MeshKit.new(); var lean := Transform3D(Basis.from_euler(Vector3(deg_to_rad(9.0), 0, deg_to_rad(-14.0))), Vector3(0, floor_y(Vector3.ZERO) + 1.25, 0))
	k.xf = lean
	var yel := "paint_yellow"
	# the sphere-ended body, open at the bottom trunk
	var prof := PackedVector2Array([Vector2(0.5, -0.62), Vector2(0.9, -0.66), Vector2(1.05, -0.5)])
	for i in 11:
		var a := i / 10.0 * PI * 0.5
		prof.append(Vector2(1.05 * cos(a), 0.35 + 0.95 * sin(a)) if i > 0 else Vector2(1.05, 0.35))
	prof[prof.size() - 1] = Vector2(0.01, 1.3)
	k.lathe(prof, Vector3.ZERO, yel, Vector3.ZERO, 28, true)
	k.pipe_ring(0.62, 0.48, 0.5, Vector3(0, -0.85, 0), "steel_dark", Vector3.ZERO, 24)              # bottom trunk
	k.ring(1.06, 0.06, Vector3(0, 0.35, 0), "paint_dark", Vector3.ZERO, 32, 6)
	for a in 3:                                                                                      # viewports
		var d := Vector3(cos(a * TAU / 3.0 + 0.4), 0, sin(a * TAU / 3.0 + 0.4))
		k.cyl(0.16, 0.12, d * 1.0 + Vector3(0, 0.7, 0), "steel", Vector3(0, -rad_to_deg(atan2(d.z, d.x)), 90), 18, 0.02)
		k.cyl(0.11, 0.13, d * 1.01 + Vector3(0, 0.7, 0), "glass_dark", Vector3(0, -rad_to_deg(atan2(d.z, d.x)), 90), 18, 0.005)
	# ballast skirt and gas quads strapped outside
	for a in 4:
		var d := Vector3(cos(a * TAU / 4.0), 0, sin(a * TAU / 4.0))
		k.box(Vector3(0.5, 0.35, 0.3), d * 1.02 + Vector3(0, -0.45, 0), "paint_dark", 0.03, Vector3(0, -rad_to_deg(atan2(d.z, d.x)), 0))
	for a in 2:
		var d := Vector3(cos(a * PI + 1.6), 0, sin(a * PI + 1.6))
		k.cyl(0.18, 1.3, d * 1.25 + Vector3(0, 0.2, 0), Mats.tint("paint_white", Color(0.62, 0.62, 0.6)), Vector3.ZERO, 14, 0.04)
		k.cyl(0.19, 0.05, d * 1.25 + Vector3(0, 0.5, 0), "paint_dark", Vector3.ZERO, 14, 0.01)
	# lift eye and the stub of wire
	k.ring(0.16, 0.035, Vector3(0, 1.42, 0), "steel", Vector3(90, 0, 0), 16, 6)
	k.cyl(0.12, 0.2, Vector3(0, 1.32, 0), "steel_dark", Vector3.ZERO, 12, 0.02)
	paint(k, "ARDENT  BELL 2", Vector3(0.0, 0.85, 1.07), Vector3(-6, 0, 0), 0.13, Color(0.08, 0.08, 0.08))
	paint(k, "300 M", Vector3(0.0, 0.62, 1.07), Vector3(-6, 0, 0), 0.1, Color(0.08, 0.08, 0.08))
	k.cyl(0.07, 0.14, Vector3(0.3, 1.3, 0), "paint_dark", Vector3.ZERO, 10, 0.01)         # locator lamp beside the lift eye
	k.xf = Transform3D.IDENTITY
	add_beacon(lean * Vector3(0.3, 1.43, 0), Color(1.0, 0.66, 0.2), "flash", 3.6, {"energy": 3.0, "reach": 10.0, "halo": 3.2, "power": 22.0, "lens": 0.06})
	# the parted wire snakes away uphill
	var pts := PackedVector3Array([lean * Vector3(0, 1.45, 0)])
	for i in 12:
		var p := Vector3(-1.0 - i * 2.2, 0.0, 0.6 + sin(i * 0.8) * 1.2 + i * 0.3); p.y = floor_y(p) + 0.04
		pts.append(p)
	k.tube(pts, 0.03, "steel_dark", 6, 0.6)
	add_kit(k)
	add_note("bell_sheet", "Dive sheet in a sleeve", Transform3D(Basis(Vector3.UP, 0.8), Vector3(1.6, floor_y(Vector3(1.6, 0, 0.9)) + 0.02, 0.9)))
	# the emergency case tore loose when the bell hit and lies beside it
	var beside := Transform3D(Basis(Vector3.UP, 0.5), Vector3(-1.7, floor_y(Vector3(-1.7, 0, -0.9)) + 0.02, -0.9))
	add_loot("rack", "Bell emergency case", beside, {
		"bottle_small": Suit.filled("bottle_small", [0.05, 0.05, 0.0, 0.9, 0.0], 19000.0).meta,
		"o2_ampoule": 3, "medkit": 1}, "case")
	var r := RandomNumberGenerator.new(); r.seed = 160
	for i in 2:
		var p := Vector3(r.randf_range(-6.0, 6.0), 0.0, r.randf_range(3.5, 6.0)); p.y = floor_y(p) - 0.05
		add_scrap("scrap%d" % i, Transform3D(Basis(Vector3.UP, r.randf_range(0, TAU)), p), 3, i + 2)
