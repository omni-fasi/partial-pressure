extends RefCounted
## Floor furnishings. Origin at floor centre, front +Z.
const K := preload("res://art/devices/decor/kit.gd")
const B := preload("res://art/devices/lib_b.gd")

static func build(id: String, k: MeshKit) -> bool:
	match id:
		"mess_table": mess_table(k)
		"bench": bench(k)
		"stool": stool(k)
		"desk": desk(k)
		"chair": chair(k)
		"chart_table": chart_table(k)
		"workbench": workbench(k)
		"shelf_unit": shelf_unit(k)
		"filing_cabinet": filing_cabinet(k)
		"crate_stack": crate_stack(k)
		"gas_rack": gas_rack(k)
		"rug": rug(k)
		"curtain": curtain(k)
		"potted_kelp": potted_kelp(k)
		"fish_tank": fish_tank(k)
		"helmet_stand": helmet_stand(k)
		_: return false
	return true

static func _legs(k: MeshKit, w: float, d: float, h: float, r: float, m: Material) -> void:
	for x in [-0.5, 0.5]: for z in [-0.5, 0.5]:
		var p := Vector3(x * w, 0, z * d)
		k.cyl(r, h, p + Vector3(0, h * 0.5, 0), m, Vector3.ZERO, 10, 0.003)
		k.cyl(r * 1.9, 0.012, p + Vector3(0, 0.006, 0), "steel_dark", Vector3.ZERO, 10, 0.002)
static func mug(k: MeshKit, p: Vector3, c: Color, turn := 0.0) -> void:
	k.cyl(0.038, 0.085, p + Vector3(0, 0.043, 0), K.gloss(c), Vector3.ZERO, 14, 0.004)
	k.pipe_ring(0.04, 0.033, 0.008, p + Vector3(0, 0.088, 0), K.gloss(K.NAVY), Vector3.ZERO, 14)
	k.cyl(0.031, 0.002, p + Vector3(0, 0.087, 0), K.gloss(Color(0.16, 0.08, 0.03)), Vector3.ZERO, 14, 0.0)
	var d := Vector3(cos(turn), 0, -sin(turn))
	k.ring(0.022, 0.006, p + d * 0.047 + Vector3(0, 0.045, 0), K.gloss(c), Vector3(90, rad_to_deg(turn), 0), 12, 6)

static func mess_table(k: MeshKit) -> void:
	k.box(Vector3(1.52, 0.045, 0.82), Vector3(0, 0.755, 0), K.paint(K.WHITE), 0.012)
	k.box(Vector3(1.46, 0.006, 0.76), Vector3(0, 0.781, 0), K.gloss(Color(0.74, 0.72, 0.62)), 0.002)
	var rail := K.wood(K.WOOD_C)
	for z in [-0.425, 0.425]: k.box(Vector3(1.6, 0.05, 0.035), Vector3(0, 0.79, z), rail, 0.012)
	for x in [-0.782, 0.782]: k.box(Vector3(0.035, 0.05, 0.82), Vector3(x, 0.79, 0), rail, 0.012)
	for x in [-0.55, 0.55]:
		k.cyl(0.05, 0.72, Vector3(x, 0.37, 0), K.paint(K.TEAL), Vector3.ZERO, 14, 0.004)
		k.cyl(0.19, 0.018, Vector3(x, 0.009, 0), "steel_dark", Vector3.ZERO, 20, 0.004); k.cyl(0.11, 0.03, Vector3(x, 0.72, 0), "steel_dark", Vector3.ZERO, 16, 0.004)
		DevKit.bolt_circle(k, 0.14, 4, Vector3(x, 0.018, 0), Vector3(-90, 0, 0), 0.014)
	k.tube(PackedVector3Array([Vector3(-0.55, 0.22, 0), Vector3(0.55, 0.22, 0)]), 0.022, "steel", 8, 0.0)
	mug(k, Vector3(-0.42, 0.784, 0.18), K.WHITE, 0.6); mug(k, Vector3(0.36, 0.784, -0.2), K.WHITE, 2.6)
	k.cyl(0.13, 0.012, Vector3(0.3, 0.79, 0.14), K.gloss(K.WHITE), Vector3.ZERO, 24, 0.004); k.ring(0.11, 0.006, Vector3(0.3, 0.795, 0.14), K.gloss(K.NAVY), Vector3.ZERO, 24, 6)
	k.box(Vector3(0.18, 0.01, 0.022), Vector3(0.5, 0.79, 0.14), "steel", 0.003, Vector3(0, 80, 0))
	k.cyl(0.075, 0.11, Vector3(-0.08, 0.84, -0.04), K.paint(K.ORANGE), Vector3.ZERO, 18, 0.012); k.cyl(0.08, 0.016, Vector3(-0.08, 0.9, -0.04), K.paint(K.WHITE), Vector3.ZERO, 18, 0.006)

static func bench(k: MeshKit) -> void:
	for i in 3: k.box(Vector3(1.5, 0.04, 0.115), Vector3(0, 0.45, -0.13 + 0.13 * i), K.wood(K.WOOD_C), 0.012)
	for x in [-0.6, 0.6]:
		k.tube(PackedVector3Array([Vector3(x, 0.0, -0.17), Vector3(x, 0.42, -0.12), Vector3(x, 0.42, 0.12), Vector3(x, 0.0, 0.17)]), 0.022, K.paint(K.ORANGE), 10, 0.06)
		k.box(Vector3(0.07, 0.014, 0.39), Vector3(x, 0.423, 0), "steel_dark", 0.003)
	k.tube(PackedVector3Array([Vector3(-0.6, 0.17, 0), Vector3(0.6, 0.17, 0)]), 0.015, "steel", 8, 0.0)

static func stool(k: MeshKit) -> void:
	k.cyl(0.175, 0.05, Vector3(0, 0.44, 0), "rubber", Vector3.ZERO, 24, 0.008)
	k.cyl(0.16, 0.035, Vector3(0, 0.478, 0), K.cloth(K.ORANGE), Vector3.ZERO, 24, 0.016)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0; var d := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([d * 0.11 + Vector3(0, 0.42, 0), d * 0.19 + Vector3(0, 0.0, 0)]), 0.017, "steel", 8, 0.0)
		k.cyl(0.028, 0.012, d * 0.187 + Vector3(0, 0.006, 0), "rubber", Vector3.ZERO, 10, 0.002)
	k.ring(0.158, 0.011, Vector3(0, 0.14, 0), "steel", Vector3.ZERO, 24, 7)

static func desk(k: MeshKit) -> void:
	k.box(Vector3(1.3, 0.04, 0.68), Vector3(0, 0.74, 0), K.wood(K.WOOD_C), 0.01)
	k.box(Vector3(0.42, 0.7, 0.62), Vector3(0.41, 0.37, -0.01), K.paint(K.GREEN), 0.012)
	for i in 3:
		var y := 0.17 + i * 0.22
		k.box(Vector3(0.37, 0.2, 0.014), Vector3(0.41, y, 0.305), K.paint(K.WHITE), 0.005); DevKit.handle(k, 0.1, Vector3(0.41, y + 0.04, 0.312), Vector3.ZERO, "steel", 0.006, 0.02)
	for z in [-0.27, 0.27]: k.box(Vector3(0.045, 0.72, 0.045), Vector3(-0.6, 0.36, z), K.paint(K.GREEN), 0.006)
	k.box(Vector3(0.04, 0.3, 0.54), Vector3(-0.6, 0.55, 0), K.paint(K.GREEN), 0.004)
	k.box(Vector3(0.84, 0.3, 0.02), Vector3(-0.2, 0.55, -0.29), K.paint(K.GREEN), 0.004)
	# the log book, open, and a pencil
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.17, 0.016, 0.24), Vector3(-0.2 + 0.087 * s, 0.768, 0.08), K.matte(K.PAPER), 0.004, Vector3(0, 0, -3.0 * s))
		for i in 6: k.box(Vector3(0.12, 0.002, 0.004), Vector3(-0.2 + 0.087 * s, 0.778, -0.0 + i * 0.032), K.matte(K.NAVY), 0.0, Vector3(0, 0, -3.0 * s))
	k.box(Vector3(0.355, 0.006, 0.255), Vector3(-0.2, 0.763, 0.08), K.gloss(K.NAVY), 0.002)
	k.tube(PackedVector3Array([Vector3(0.02, 0.768, 0.2), Vector3(0.14, 0.768, 0.1)]), 0.006, K.paint(K.YELLOW), 8, 0.0)
	mug(k, Vector3(0.38, 0.76, 0.12), K.ORANGE, -0.4)
	for i in 3: k.box(Vector3(0.24, 0.028, 0.3), Vector3(0.34, 0.775 + i * 0.03, -0.14), K.matte([K.CANVAS, K.PAPER, K.GREEN][i]), 0.004, Vector3(0, [4.0, -6.0, 9.0][i], 0))
	k.box(Vector3(0.14, 0.12, 0.09), Vector3(-0.47, 0.822, -0.22), K.paint(K.DARK), 0.012)
	for i in 4: k.tube(PackedVector3Array([Vector3(-0.51 + i * 0.026, 0.88, -0.22), Vector3(-0.53 + i * 0.038, 0.91, -0.215)]), 0.005, K.paint([K.RED, K.YELLOW, K.WHITE, K.TEAL][i]), 6, 0.0)

static func chair(k: MeshKit) -> void:
	k.box(Vector3(0.46, 0.04, 0.46), Vector3(0, 0.44, 0.02), K.paint(K.TEAL), 0.012)
	k.box(Vector3(0.42, 0.045, 0.42), Vector3(0, 0.476, 0.025), K.cloth(K.ORANGE), 0.02)
	for x in [-0.21, 0.21]:
		k.tube(PackedVector3Array([Vector3(x, 0.0, -0.24), Vector3(x, 0.44, -0.2), Vector3(x, 0.93, -0.25)]), 0.019, "steel", 8, 0.05)
		k.tube(PackedVector3Array([Vector3(x, 0.0, 0.25), Vector3(x, 0.43, 0.21)]), 0.019, "steel", 8, 0.0)
		k.tube(PackedVector3Array([Vector3(x, 0.14, -0.23), Vector3(x, 0.14, 0.235)]), 0.011, "steel", 6, 0.0)
	k.box(Vector3(0.44, 0.2, 0.035), Vector3(0, 0.8, -0.232), K.paint(K.TEAL), 0.015, Vector3(-4, 0, 0))
	k.box(Vector3(0.36, 0.13, 0.03), Vector3(0, 0.8, -0.212), K.cloth(K.ORANGE), 0.012, Vector3(-4, 0, 0))

static func chart_table(k: MeshKit) -> void:
	k.box(Vector3(1.52, 0.07, 0.94), Vector3(0, 0.845, 0), K.paint(K.DARK), 0.014)
	for z in [-0.485, 0.485]: k.box(Vector3(1.6, 0.05, 0.03), Vector3(0, 0.89, z), "brass", 0.01)
	for x in [-0.785, 0.785]: k.box(Vector3(0.03, 0.05, 0.94), Vector3(x, 0.89, 0), "brass", 0.01)
	for x in [-0.66, 0.66]: for z in [-0.38, 0.38]: k.box(Vector3(0.07, 0.82, 0.07), Vector3(x, 0.41, z), K.paint(K.DARK), 0.01)
	# chart drawers
	k.box(Vector3(1.26, 0.2, 0.74), Vector3(0, 0.68, 0), K.paint(K.TEAL), 0.008)
	for y in [0.635, 0.725]:
		k.box(Vector3(1.2, 0.075, 0.012), Vector3(0, y, 0.372), K.paint(K.WHITE), 0.004); DevKit.handle(k, 0.16, Vector3(0, y, 0.378), Vector3.ZERO, "brass", 0.006, 0.022)
	k.box(Vector3(1.3, 0.02, 0.76), Vector3(0, 0.18, 0), K.wood(K.WOOD_D), 0.004)
	for i in 4: k.cyl(0.033, 0.9, Vector3(-0.1 + 0.05 * i, 0.225, -0.2 + i * 0.13), K.matte(K.PAPER), Vector3(0, i * 7.0 - 10, 90), 10, 0.003)
	# the chart itself: deep water, shelf, shallows, coast, soundings and a course
	var y := 0.882
	k.box(Vector3(1.4, 0.004, 0.84), Vector3(0, y, 0), K.matte(K.PAPER), 0.0)
	_blob(k, Vector2(0.14, 0.02), Vector2(0.5, 0.34), y + 0.003, K.matte(Color(0.60, 0.74, 0.76)), 1.0)
	_blob(k, Vector2(0.24, 0.04), Vector2(0.33, 0.24), y + 0.004, K.matte(Color(0.40, 0.60, 0.68)), 2.0)
	_blob(k, Vector2(0.34, 0.08), Vector2(0.16, 0.13), y + 0.005, K.matte(Color(0.22, 0.42, 0.56)), 3.0)
	_blob(k, Vector2(-0.5, -0.2), Vector2(0.17, 0.2), y + 0.006, K.matte(Color(0.80, 0.66, 0.38)), 4.0)
	for i in 9: k.box(Vector3(0.002, 0.001, 0.84), Vector3(-0.6 + i * 0.15, y + 0.0062, 0), K.matte(Color(0.45, 0.42, 0.34)), 0.0)
	for i in 5: k.box(Vector3(1.4, 0.001, 0.002), Vector3(0, y + 0.0062, -0.3 + i * 0.15), K.matte(Color(0.45, 0.42, 0.34)), 0.0)
	var route := [Vector2(-0.38, -0.16), Vector2(-0.14, 0.06), Vector2(0.08, -0.02), Vector2(0.33, 0.08)]
	for i in route.size() - 1:
		var a: Vector2 = route[i]; var d: Vector2 = route[i + 1] - a
		for j in 4: k.box(Vector3(d.length() * 0.15, 0.002, 0.008), Vector3(a.x + d.x * (j + 0.5) / 4.0, y + 0.008, a.y + d.y * (j + 0.5) / 4.0), K.matte(K.RED), 0.0, Vector3(0, -rad_to_deg(d.angle()), 0))
	for a in [45.0, -45.0]: k.box(Vector3(0.075, 0.003, 0.012), Vector3(0.33, y + 0.009, 0.08), K.matte(K.RED), 0.0, Vector3(0, a, 0))
	for p: Array in [["12", -0.22, 0.2], ["31", 0.02, 0.2], ["90", 0.3, 0.24], ["220", 0.52, 0.12], ["47", 0.05, -0.24], ["18", -0.34, 0.02]]:
		DevKit.text(k, p[0], Vector3(p[1], y + 0.006, p[2]), Vector3(-90, 0, 0), 0.05, K.INK)
	DevKit.text(k, "SHEET 7  THE SHELF", Vector3(-0.3, y + 0.006, 0.35), Vector3(-90, 0, 0), 0.055, K.INK)
	# dividers, rule, a brass weight
	for s in [-1.0, 1.0]: k.tube(PackedVector3Array([Vector3(0.52, y + 0.015, -0.3), Vector3(0.52 + 0.04 * s, y + 0.012, -0.12)]), 0.005, "brass", 6, 0.0)
	k.box(Vector3(0.4, 0.008, 0.045), Vector3(-0.1, y + 0.01, -0.33), K.gloss(Color(0.75, 0.68, 0.4)), 0.002, Vector3(0, 8, 0))
	k.cyl(0.035, 0.04, Vector3(0.62, y + 0.022, 0.3), "brass", Vector3.ZERO, 16, 0.006); k.sphere(0.014, Vector3(0.62, y + 0.05, 0.3), "brass", 10)

## A round-edged patch of colour lying flat, its edge wobbled so it reads as a coastline or a depth band.
static func _blob(k: MeshKit, c: Vector2, r: Vector2, y: float, m: Material, seed_: float) -> void:
	var s := k._surf(m); var n := 24; var mid := Vector3(c.x, y, c.y); var pts := PackedVector3Array()
	for i in n:
		var a := TAU * i / n; var f := 1.0 + 0.16 * sin(a * 3.0 + seed_) + 0.09 * sin(a * 7.0 + seed_ * 2.0)
		pts.append(Vector3(clampf(c.x + cos(a) * r.x * f, -0.69, 0.69), y, clampf(c.y + sin(a) * r.y * f, -0.41, 0.41)))
	for i in n: k._tri(s, k.xf, mid, pts[i], pts[(i + 1) % n], Vector3.UP, Vector3.UP, Vector3.UP)

static func workbench(k: MeshKit) -> void:
	k.box(Vector3(1.6, 0.075, 0.68), Vector3(0, 0.86, 0), K.wood(K.WOOD_D), 0.012)
	k.box(Vector3(0.6, 0.008, 0.42), Vector3(0.14, 0.902, 0.06), K.matte(Color(0.16, 0.34, 0.30)), 0.002)
	for x in [-0.72, 0.72]: for z in [-0.27, 0.27]: k.box(Vector3(0.07, 0.83, 0.07), Vector3(x, 0.415, z), K.paint(K.ORANGE), 0.008)
	k.box(Vector3(1.44, 0.025, 0.56), Vector3(0, 0.25, 0), "steel_dark", 0.004)
	k.box(Vector3(1.44, 0.14, 0.03), Vector3(0, 0.75, 0.27), K.paint(K.ORANGE), 0.006)
	k.box(Vector3(0.5, 0.1, 0.02), Vector3(-0.36, 0.75, 0.29), K.paint(K.WHITE), 0.005); DevKit.handle(k, 0.18, Vector3(-0.36, 0.75, 0.3), Vector3.ZERO, "steel", 0.007, 0.025)
	# vice
	k.box(Vector3(0.14, 0.05, 0.14), Vector3(-0.56, 0.925, 0.18), K.paint(K.TEAL), 0.01)
	for z in [0.16, 0.27]: k.box(Vector3(0.18, 0.085, 0.035), Vector3(-0.56, 0.985, z), K.paint(K.TEAL), 0.008)
	k.cyl(0.016, 0.12, Vector3(-0.56, 0.955, 0.33), "steel", Vector3(90, 0, 0), 10, 0.003); k.tube(PackedVector3Array([Vector3(-0.63, 0.955, 0.34), Vector3(-0.49, 0.955, 0.34)]), 0.007, "steel", 6, 0.0)
	# part on the mat, spanner, tool box, jar
	k.pipe_ring(0.07, 0.035, 0.05, Vector3(0.05, 0.93, 0.05), "steel", Vector3.ZERO, 20); k.cyl(0.03, 0.09, Vector3(0.22, 0.937, 0.02), "brass", Vector3(0, 30, 90), 12, 0.004)
	k.box(Vector3(0.24, 0.012, 0.026), Vector3(0.24, 0.912, 0.2), "steel", 0.004, Vector3(0, -20, 0)); k.ring(0.028, 0.009, Vector3(0.12, 0.914, 0.155), "steel", Vector3.ZERO, 12, 6)
	k.box(Vector3(0.38, 0.14, 0.18), Vector3(0.55, 0.97, -0.17), K.paint(K.RED), 0.015); k.tube(PackedVector3Array([Vector3(0.44, 1.04, -0.17), Vector3(0.44, 1.085, -0.17), Vector3(0.66, 1.085, -0.17), Vector3(0.66, 1.04, -0.17)]), 0.008, "steel", 6, 0.02)
	DevKit.text(k, "NOT YOURS", Vector3(0.55, 0.97, -0.08), Vector3.ZERO, 0.045, K.PAPER)
	k.box(Vector3(0.4, 0.2, 0.4), Vector3(0.45, 0.365, 0), K.paint(K.GREEN), 0.015); k.box(Vector3(0.34, 0.13, 0.34), Vector3(-0.2, 0.33, 0.02), K.matte(K.CANVAS), 0.04, Vector3(0, 14, 0))

static func shelf_unit(k: MeshKit) -> void:
	for x in [-0.575, 0.575]: for z in [-0.2, 0.2]: k.box(Vector3(0.04, 1.8, 0.04), Vector3(x, 0.9, z), K.paint(K.ORANGE), 0.006)
	for y in [0.12, 0.58, 1.04, 1.5]:
		k.box(Vector3(1.19, 0.025, 0.44), Vector3(0, y, 0), "steel_dark", 0.004); k.box(Vector3(1.15, 0.045, 0.012), Vector3(0, y + 0.03, 0.215), K.paint(K.WHITE), 0.003)
	for x in [-0.575, 0.575]: k.box(Vector3(0.012, 0.03, 0.4), Vector3(x, 1.76, 0), K.paint(K.ORANGE), 0.003)
	# tins
	for i in 6:
		var p := Vector3(-0.47 + i * 0.105, 1.512, 0.02 + (i % 2) * 0.05)
		k.cyl(0.046, 0.15, p + Vector3(0, 0.075, 0), "steel", Vector3.ZERO, 14, 0.004); k.cyl(0.048, 0.085, p + Vector3(0, 0.075, 0), K.paint([K.RED, K.TEAL, K.YELLOW][i % 3]), Vector3.ZERO, 14, 0.0)
	k.box(Vector3(0.3, 0.18, 0.3), Vector3(0.33, 1.605, 0), K.matte(K.CANVAS), 0.02)
	DevKit.text(k, "SPARES", Vector3(0.33, 1.61, 0.151), Vector3.ZERO, 0.055, K.INK)
	# coil of hose, boxes, a boot
	for i in 3: k.ring(0.15 - i * 0.012, 0.026, Vector3(-0.3, 1.08 + i * 0.045, 0), K.matte(K.RUBBER), Vector3.ZERO, 24, 8)
	k.box(Vector3(0.24, 0.26, 0.3), Vector3(0.14, 1.19, -0.02), K.paint(K.GREEN), 0.015); k.box(Vector3(0.22, 0.2, 0.32), Vector3(0.41, 1.155, 0), K.paint(K.WHITE), 0.015)
	k.box(Vector3(0.12, 0.05, 0.002), Vector3(0.41, 1.17, 0.162), K.matte(K.YELLOW), 0.0)
	k.box(Vector3(0.12, 0.2, 0.13), Vector3(-0.38, 0.69, -0.02), K.matte(K.RUBBER), 0.04); k.box(Vector3(0.12, 0.09, 0.26), Vector3(-0.38, 0.64, 0.05), K.matte(K.RUBBER), 0.035)
	for i in 4: k.box(Vector3(0.06, 0.29 - (i % 2) * 0.04, 0.24), Vector3(-0.08 + i * 0.075, 0.74 - (i % 2) * 0.02, 0), K.matte([K.NAVY, K.RED, K.CANVAS, K.TEAL][i]), 0.004)
	k.box(Vector3(0.24, 0.2, 0.3), Vector3(0.39, 0.695, 0), K.paint(K.DARK), 0.02)
	k.box(Vector3(0.5, 0.3, 0.36), Vector3(-0.25, 0.285, 0), K.paint(K.TEAL), 0.02); k.box(Vector3(0.4, 0.22, 0.34), Vector3(0.28, 0.245, 0), K.matte(K.CANVAS), 0.05)

static func filing_cabinet(k: MeshKit) -> void:
	k.box(Vector3(0.53, 1.3, 0.56), Vector3(0, 0.65, -0.02), K.paint(K.GREEN), 0.012)
	for i in 4:
		var y := 0.18 + i * 0.315
		k.box(Vector3(0.48, 0.295, 0.016), Vector3(0, y, 0.265), K.paint(K.GREEN.lightened(0.12)), 0.006)
		DevKit.handle(k, 0.13, Vector3(0, y - 0.01, 0.273), Vector3.ZERO, "steel", 0.007, 0.022)
		k.box(Vector3(0.14, 0.055, 0.006), Vector3(0, y + 0.07, 0.275), "brass", 0.002); k.box(Vector3(0.118, 0.038, 0.002), Vector3(0, y + 0.07, 0.279), K.matte(K.PAPER), 0.0)
		DevKit.text(k, ["T - Z", "M - S", "D - L", "A - C"][i], Vector3(0, y + 0.07, 0.28), Vector3.ZERO, 0.035, K.INK)
	k.box(Vector3(0.3, 0.025, 0.36), Vector3(-0.04, 1.314, 0.0), K.matte(K.CANVAS), 0.004, Vector3(0, 12, 0)); k.box(Vector3(0.28, 0.01, 0.34), Vector3(-0.03, 1.332, 0.01), K.matte(K.PAPER), 0.002, Vector3(0, 6, 0))

static func crate_stack(k: MeshKit) -> void:
	_crate(k, Vector3(-0.28, 0, 0), Vector3(0.62, 0.5, 0.68), K.ORANGE, 0.0, "DIVE STORES")
	_crate(k, Vector3(0.34, 0, 0.02), Vector3(0.5, 0.42, 0.6), K.TEAL, -3.0, "KELP CO. 7")
	_crate(k, Vector3(-0.22, 0.5, -0.02), Vector3(0.56, 0.4, 0.56), K.WHITE, 7.0, "FRAGILE")
	_crate(k, Vector3(0.33, 0.42, 0.0), Vector3(0.4, 0.3, 0.42), K.GREEN, -10.0, "NO. 31")
	_crate(k, Vector3(-0.2, 0.9, 0), Vector3(0.36, 0.3, 0.36), K.YELLOW, -12.0, "THIS WAY UP")
static func _crate(k: MeshKit, at: Vector3, s: Vector3, c: Color, turn: float, label: String) -> void:
	var old := k.xf; k.xf = old * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	k.box(s - Vector3(0.03, 0.02, 0.03), Vector3(0, s.y * 0.5, 0), K.paint(c), 0.012)
	for y in [0.025, s.y - 0.025]: k.box(Vector3(s.x, 0.045, s.z), Vector3(0, y, 0), K.paint(c.darkened(0.3)), 0.008)
	for x in [-0.5, 0.5]: for z in [-0.5, 0.5]: k.box(Vector3(0.05, s.y - 0.03, 0.05), Vector3(x * (s.x - 0.05), s.y * 0.5, z * (s.z - 0.05)), "steel_dark", 0.008)
	k.box(Vector3(s.x * 0.62, 0.085, 0.004), Vector3(0, s.y * 0.54, s.z * 0.5 - 0.013), K.matte(K.PAPER), 0.0)
	DevKit.text(k, label, Vector3(0, s.y * 0.54, s.z * 0.5 - 0.011), Vector3.ZERO, 0.055, K.INK)
	k.xf = old

static func gas_rack(k: MeshKit) -> void:
	k.box(Vector3(1.2, 0.07, 0.4), Vector3(0, 0.035, 0), K.paint(K.DARK), 0.008)
	for x in [-0.57, 0.57]: k.box(Vector3(0.05, 1.3, 0.05), Vector3(x, 0.7, -0.17), K.paint(K.DARK), 0.006)
	for y in [0.55, 1.08]:
		k.box(Vector3(1.2, 0.06, 0.03), Vector3(0, y, -0.17), K.paint(K.DARK), 0.006)
		k.tube(PackedVector3Array([Vector3(-0.57, y, -0.16), Vector3(-0.57, y, 0.13), Vector3(0.57, y, 0.13), Vector3(0.57, y, -0.16)]), 0.012, "steel", 8, 0.04)
	var bands := [K.WHITE, K.DARK, Color(0.55, 0.30, 0.08), K.WHITE, K.GREEN]
	for i in 5:
		var x := -0.44 + i * 0.22; var h := 1.2 if i != 2 else 1.05
		k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.085, 0.0), Vector2(0.096, 0.03), Vector2(0.096, h), Vector2(0.075, h + 0.07), Vector2(0.03, h + 0.11), Vector2(0.028, h + 0.14)]), Vector3(x, 0.07, -0.02), K.paint([K.TEAL, K.WHITE, K.ORANGE, K.TEAL, K.DARK][i]), Vector3.ZERO, 18, true)
		k.cyl(0.098, 0.12, Vector3(x, h - 0.1, -0.02), K.paint(bands[i]), Vector3.ZERO, 18, 0.0)
		k.cyl(0.024, 0.05, Vector3(x, h + 0.23, -0.02), "brass", Vector3.ZERO, 10, 0.003); DevKit.wheel(k, 0.035, Vector3(x, h + 0.235, -0.02), Vector3(0, 0, 0), "black", 3, 0.04)

static func rug(k: MeshKit) -> void:
	k.box(Vector3(1.8, 0.012, 1.2), Vector3(0, 0.006, 0), K.cloth(Color(0.55, 0.17, 0.07)), 0.003)
	k.box(Vector3(1.6, 0.004, 1.0), Vector3(0, 0.013, 0), K.cloth(K.CANVAS), 0.001)
	k.box(Vector3(1.5, 0.004, 0.9), Vector3(0, 0.0155, 0), K.cloth(K.NAVY), 0.001)
	for z in [-0.3, 0.3]: k.box(Vector3(1.5, 0.003, 0.05), Vector3(0, 0.018, z), K.cloth(Color(0.82, 0.55, 0.14)), 0.0)
	for x in [-0.45, 0.0, 0.45]:
		var s := 0.26 if x == 0.0 else 0.18
		k.box(Vector3(s, 0.003, s), Vector3(x, 0.019, 0), K.cloth(Color(0.82, 0.55, 0.14)), 0.0, Vector3(0, 45, 0))
		k.box(Vector3(s * 0.55, 0.003, s * 0.55), Vector3(x, 0.021, 0), K.cloth(Color(0.55, 0.17, 0.07)), 0.0, Vector3(0, 45, 0))
	for x in [-0.89, 0.89]: for i in 24: k.box(Vector3(0.02, 0.006, 0.018), Vector3(x, 0.004, -0.57 + i * 0.0496), K.cloth(K.CANVAS), 0.0)

static func curtain(k: MeshKit) -> void:
	for x in [-0.66, 0.66]:
		k.cyl(0.02, 1.86, Vector3(x, 0.93, 0), "steel", Vector3.ZERO, 10, 0.003); k.cyl(0.08, 0.02, Vector3(x, 0.01, 0), "steel_dark", Vector3.ZERO, 16, 0.004); k.sphere(0.03, Vector3(x, 1.865, 0), "brass", 10)
	k.tube(PackedVector3Array([Vector3(-0.66, 1.84, 0), Vector3(0.66, 1.84, 0)]), 0.014, "brass", 8, 0.0)
	# pleated canvas: a run of panels weaving in and out, gathered a little towards one side
	var n := 30
	var mat := K.cloth(Color(0.76, 0.29, 0.06)); var band := K.cloth(K.CANVAS)
	var s := k._surf(mat); var sb := k._surf(band)
	for i in n:
		var p := []; var q := []
		for j in 2:
			var t := (i + j) / float(n); var x := lerpf(-0.62, 0.5, t); var z := sin(t * PI * 13.0) * 0.055
			p.append(Vector3(x, 1.8, z * 0.8)); q.append(Vector3(x + sin(t * 9.0) * 0.015, 0.14, z))
		var nrm: Vector3 = (p[1] - p[0]).cross(q[0] - p[0]).normalized()
		if nrm.z < 0.0: nrm = -nrm
		for side in [1.0, -1.0]:
			var off: Vector3 = nrm * 0.003 * side
			k._quad(s, k.xf, p[0] + off, p[1] + off, q[1] + off, q[0] + off, nrm * side)
			var a: Vector3 = p[0].lerp(q[0], 0.82) + off * 1.6; var b: Vector3 = p[1].lerp(q[1], 0.82) + off * 1.6
			var c: Vector3 = p[1].lerp(q[1], 0.9) + off * 1.6; var d: Vector3 = p[0].lerp(q[0], 0.9) + off * 1.6
			k._quad(sb, k.xf, a, b, c, d, nrm * side)
	for i in 8: k.ring(0.022, 0.005, Vector3(-0.6 + i * 0.155, 1.825, 0), "steel", Vector3(0, 0, 90), 12, 5)

static func potted_kelp(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.17, 0.27), Vector2(0.19, 0.29), Vector2(0.19, 0.33), Vector2(0.165, 0.33), Vector2(0.16, 0.30)]), Vector3.ZERO, K.paint(K.WHITE), Vector3.ZERO, 24)
	k.cyl(0.175, 0.05, Vector3(0, 0.2, 0), K.paint(K.ORANGE), Vector3.ZERO, 24, 0.004)
	k.cyl(0.162, 0.01, Vector3(0, 0.3, 0), K.matte(Color(0.13, 0.09, 0.06)), Vector3.ZERO, 24, 0.0)
	var stems := [[0.02, 0.0, 0.93, 0.4], [-0.07, 0.05, 0.72, 2.3], [0.07, -0.05, 0.62, 4.1], [-0.02, -0.08, 0.5, 5.2], [0.06, 0.07, 0.4, 1.4]]
	for st: Array in stems:
		var base := Vector3(st[0], 0.3, st[1]); var h: float = st[2]; var ph: float = st[3]
		var pts := PackedVector3Array()
		for i in 7:
			var t := i / 6.0; pts.append(base + Vector3(sin(t * 3.0 + ph) * 0.04 * t, h * t, cos(t * 2.3 + ph) * 0.04 * t))
		k.tube(pts, 0.008, K.matte(Color(0.22, 0.27, 0.07), 4.0), 6, 0.0)
		for i in range(1, 7):
			var a := ph + i * 2.4; var d := Vector3(cos(a), 0, sin(a))
			_leaf(k, pts[i], d, 0.19 - i * 0.012, 0.052, K.gloss(K.KELP.lightened(0.12 * (i % 3)), 4.0))
static func _leaf(k: MeshKit, at: Vector3, dir: Vector3, length: float, width: float, m: Material) -> void:
	var s := k._surf(m); var side := dir.cross(Vector3.UP).normalized() * width
	var mid := at + dir * length * 0.5 + Vector3(0, length * 0.35, 0); var tip := at + dir * length + Vector3(0, length * 0.45, 0)
	var n := Vector3(-dir.x * 0.5, 0.8, -dir.z * 0.5).normalized()
	for pair in [[at, mid + side, mid - side], [mid + side, tip, mid - side]]:
		k._tri(s, k.xf, pair[0], pair[1], pair[2], n, n, n)
		k._tri(s, k.xf, pair[0] - n * 0.002, pair[1] - n * 0.002, pair[2] - n * 0.002, -n, -n, -n)

static func fish_tank(k: MeshKit) -> void:
	# stand
	k.box(Vector3(0.86, 0.62, 0.42), Vector3(0, 0.32, 0), K.wood(K.WOOD_D), 0.014)
	for x in [-0.2, 0.2]:
		k.box(Vector3(0.37, 0.5, 0.012), Vector3(x, 0.32, 0.212), K.wood(K.WOOD_C), 0.008); k.sphere(0.014, Vector3(x - 0.14 * signf(x), 0.34, 0.228), "brass", 10)
	# frame, gravel, water backing, weed, fish
	k.box(Vector3(0.9, 0.05, 0.45), Vector3(0, 0.655, 0), K.paint(K.DARK), 0.01); k.box(Vector3(0.9, 0.09, 0.45), Vector3(0, 1.19, 0), K.paint(K.DARK), 0.015)
	for x in [-0.435, 0.435]: for z in [-0.21, 0.21]: k.box(Vector3(0.03, 0.47, 0.03), Vector3(x, 0.91, z), K.paint(K.DARK), 0.006)
	k.box(Vector3(0.84, 0.46, 0.008), Vector3(0, 0.91, -0.2), K.glow(Color(0.10, 0.42, 0.52), 0.55), 0.0)
	k.box(Vector3(0.84, 0.06, 0.39), Vector3(0, 0.71, 0), K.matte(Color(0.55, 0.46, 0.30)), 0.015)
	k.box(Vector3(0.6, 0.012, 0.1), Vector3(0, 1.14, 0), K.glow(Color(0.75, 0.92, 1.0), 2.0), 0.0)
	for i in 26: k.sphere(0.013 + (i % 3) * 0.004, Vector3(-0.39 + fmod(i * 0.173, 0.78), 0.742, -0.14 + fmod(i * 0.097, 0.3)), K.matte([Color(0.6, 0.55, 0.4), Color(0.35, 0.3, 0.25), Color(0.7, 0.4, 0.25)][i % 3]), 8)
	for p: Array in [[-0.3, 0.3], [-0.25, 0.22], [0.31, 0.26], [0.27, 0.16], [0.35, 0.2]]:
		var pts := PackedVector3Array()
		for i in 5: pts.append(Vector3(p[0] + sin(i * 1.7) * 0.012, 0.73 + p[1] * i / 4.0, -0.12))
		k.tube(pts, 0.007, K.glow(Color(0.16, 0.45, 0.14), 0.35, 4.0), 5, 0.0)
	k.sphere(0.06, Vector3(0.16, 0.75, -0.1), K.matte(Color(0.38, 0.34, 0.30)), 10)
	var i := 0
	for p: Array in [[0.99, Color(0.95, 0.42, 0.06), 0.16, 0.08], [0.92, Color(0.95, 0.75, 0.15), 0.27, 0.02], [0.99, Color(0.9, 0.9, 0.85), 0.21, -0.03]]:
		var y: float = 0.79 + p[2]; var part := 3.0 + 0.15 + i * 0.3; var z: float = p[3]; var m := K.glow(p[1], 0.45, part)
		var old := k.xf; k.xf = old * Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.62, 0.34)), Vector3(0, y, z * 0.3))
		k.sphere(0.05, Vector3.ZERO, m, 10)
		k.xf = old
		var s := k._surf(m)
		var tail := [Vector3(-0.04, y, z * 0.3), Vector3(-0.09, y + 0.032, z * 0.3), Vector3(-0.09, y - 0.032, z * 0.3)]
		k._tri(s, k.xf, tail[0], tail[1], tail[2], Vector3.BACK, Vector3.BACK, Vector3.BACK)
		k._tri(s, k.xf, tail[0], tail[2], tail[1], Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
		for q in [-1.0, 1.0]: k.sphere(0.006, Vector3(0.03, y + 0.008, z * 0.3 + q * 0.016), K.gloss(K.INK, part), 6)
		i += 1
	# glass front and sides
	k.quad(Vector2(0.84, 0.47), Vector3(0, 0.91, 0.215), "glass")
	for x in [-1.0, 1.0]: k.quad(Vector2(0.4, 0.47), Vector3(x * 0.438, 0.91, 0), "glass", Vector3(0, 90.0 * x, 0))
	k.box(Vector3(0.2, 0.05, 0.004), Vector3(0, 1.19, 0.226), "brass", 0.0); DevKit.text(k, "DO NOT TAP", Vector3(0, 1.19, 0.229), Vector3.ZERO, 0.04, K.INK)

static func helmet_stand(k: MeshKit) -> void:
	k.cyl(0.25, 0.04, Vector3(0, 0.02, 0), K.wood(K.WOOD_D), Vector3.ZERO, 28, 0.012)
	k.lathe(PackedVector2Array([Vector2(0.07, 0.04), Vector2(0.045, 0.14), Vector2(0.04, 0.7), Vector2(0.075, 0.8), Vector2(0.09, 0.84)]), Vector3.ZERO, K.wood(K.WOOD_C), Vector3.ZERO, 18, true)
	k.cyl(0.2, 0.03, Vector3(0, 0.855, 0), K.wood(K.WOOD_D), Vector3.ZERO, 28, 0.008)
	# breastplate and neck ring
	k.lathe(PackedVector2Array([Vector2(0, 0.87), Vector2(0.24, 0.875), Vector2(0.235, 0.9), Vector2(0.19, 0.96), Vector2(0.125, 1.01), Vector2(0.12, 1.05), Vector2(0, 1.05)]), Vector3.ZERO, "copper", Vector3.ZERO, 28, false)
	for i in 12: k.sphere(0.012, Vector3(cos(TAU * i / 12.0) * 0.217, 0.9, sin(TAU * i / 12.0) * 0.217), "brass", 8)
	k.ring(0.128, 0.018, Vector3(0, 1.055, 0), "brass", Vector3.ZERO, 28, 8)
	# bonnet
	var p := PackedVector2Array([Vector2(0.12, 1.05)])
	for i in 9:
		var a := -0.7 + (PI * 0.5 + 0.7) * i / 8.0; p.append(Vector2(cos(a) * 0.178, 1.2 + sin(a) * 0.178))
	k.lathe(p, Vector3.ZERO, "copper", Vector3.ZERO, 28, true)
	# faceplate and side ports: brass ring, dark glass, guard bars
	for v: Array in [[0.0, 0.085], [72.0, 0.052], [-72.0, 0.052]]:
		var old := k.xf; k.xf = old * Transform3D(Basis(Vector3.UP, deg_to_rad(v[0])), Vector3(0, 1.21, 0))
		var r: float = v[1]
		k.cyl(r * 1.08, 0.05, Vector3(0, 0, 0.165), "brass", Vector3(90, 0, 0), 24, 0.008); k.cyl(r * 0.82, 0.006, Vector3(0, 0, 0.19), K.gloss(Color(0.04, 0.11, 0.13)), Vector3(90, 0, 0), 24, 0.0)
		k.ring(r * 0.9, r * 0.11, Vector3(0, 0, 0.192), "brass", Vector3(90, 0, 0), 24, 8)
		for x in [-0.34, 0.34]: k.tube(PackedVector3Array([Vector3(x * r, -r * 0.82, 0.203), Vector3(x * r, r * 0.82, 0.203)]), r * 0.055, "brass", 6, 0.0)
		k.tube(PackedVector3Array([Vector3(-r * 0.82, 0, 0.206), Vector3(r * 0.82, 0, 0.206)]), r * 0.055, "brass", 6, 0.0)
		k.xf = old
	k.cyl(0.03, 0.06, Vector3(0, 1.39, 0), "brass", Vector3.ZERO, 14, 0.006); k.cyl(0.042, 0.015, Vector3(0, 1.425, 0), "brass", Vector3.ZERO, 14, 0.004)
	k.tube(PackedVector3Array([Vector3(0.05, 1.3, -0.15), Vector3(0.12, 1.25, -0.24), Vector3(0.2, 0.9, -0.2), Vector3(0.18, 0.05, -0.16)]), 0.017, K.matte(K.RUBBER), 8, 0.12)
	k.box(Vector3(0.15, 0.05, 0.004), Vector3(0, 0.76, 0.076), "brass", 0.001); DevKit.text(k, "No. 12", Vector3(0, 0.76, 0.08), Vector3.ZERO, 0.04, K.INK)
