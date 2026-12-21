extends "res://world/sites/site.gd"
## A twenty-foot box that went over the side of the Corrie and drifted onto the shelf. Doors sprung, cargo half out.

func setup() -> void: id = "container"; title = "Lost container"; radius = 8.0

func locate() -> void:
	pos = seek(46.0, 74.0, 27.0, 40.0, 5.0, 45.0); yaw = 0.7

func describe() -> String: return "Northline shipping container, twenty foot. Consigned to KESTREL, sent back, never arrived anywhere."

func build() -> void:
	var tilt := Vector3(4.0, 0.0, -7.0)                    # it lies askew, one corner dug in
	var k := MeshKit.new(); var L := 6.06; var W := 2.44; var H := 2.59; var t := 0.06
	var box_xf := Transform3D(Basis.from_euler(tilt * PI / 180.0), Vector3(0, H * 0.5 - 0.12, 0)); k.xf = box_xf
	k.box(Vector3(L, t, W), Vector3(0, -H * 0.5 + t * 0.5, 0), "rust", 0.01)                     # floor
	k.box(Vector3(L, t, W), Vector3(0, H * 0.5 - t * 0.5, 0), "paint_orange", 0.01)              # roof
	for s in [-1.0, 1.0]:
		k.box(Vector3(L, H, t), Vector3(0, 0, s * (W * 0.5 - t * 0.5)), "paint_orange", 0.01)    # sides
		for i in 28:                                                                          # corrugation
			var x := -L * 0.5 + 0.18 + i * (L - 0.36) / 27.0
			k.box(Vector3(0.09, H - 0.24, 0.05), Vector3(x, 0, s * (W * 0.5 + 0.015)), "paint_orange" if i % 7 != 3 else "rust", 0.012)
	k.box(Vector3(t, H, W), Vector3(L * 0.5 - t * 0.5, 0, 0), "paint_orange", 0.01)                 # front wall
	for c in [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(1, 1, -1), Vector3(1, 1, 1)]:
		k.box(Vector3(0.18, 0.12, 0.18), Vector3(c.x * (L * 0.5 - 0.09), c.y * (H * 0.5 - 0.06), c.z * (W * 0.5 - 0.09)), "steel_dark", 0.01)
	for c in [Vector3(-1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(1, 0, 1)]:
		k.box(Vector3(0.14, H, 0.14), Vector3(c.x * (L * 0.5 - 0.07), 0, c.z * (W * 0.5 - 0.07)), "paint_dark", 0.01)
	# doors: one shut, one hanging open off its bottom hinge
	k.box(Vector3(0.05, H - 0.2, W * 0.5 - 0.05), Vector3(-L * 0.5 - 0.02, 0, W * 0.25), "paint_orange", 0.01)
	for y in [-0.7, 0.0, 0.7]: k.cyl(0.025, 0.04, Vector3(-L * 0.5 - 0.06, y, W * 0.47), "steel", Vector3(0, 0, 90), 8, 0.004)
	k.box(Vector3(0.05, H - 0.2, W * 0.5 - 0.05), Vector3(-L * 0.5 - 0.65, -0.4, -W * 0.5 - 0.42), "paint_orange", 0.01, Vector3(0, -62, 18))
	for y in [-0.9, 0.9]: k.cyl(0.024, H * 0.9, Vector3(-L * 0.5 - 0.1 - absf(y) * 0.0, 0, W * 0.12 + y * 0.12), "steel", Vector3.ZERO, 8, 0.004)
	paint(k, "NORTHLINE", Vector3(0.4, 0.55, W * 0.5 + 0.045), Vector3.ZERO, 0.42)
	paint(k, "NLMU 041 7", Vector3(1.9, 0.0, W * 0.5 + 0.045), Vector3.ZERO, 0.2)
	paint(k, "NORTHLINE", Vector3(-0.4, 0.55, -W * 0.5 - 0.045), Vector3(0, 180, 0), 0.42)
	add_kit(k)
	# what spilled: lime canisters and a pallet
	var s := MeshKit.new(); var r := RandomNumberGenerator.new(); r.seed = 4170
	for i in 7:
		var a := r.randf_range(-1.2, 1.2); var d := r.randf_range(4.0, 7.5)
		var p := Vector3(-cos(a) * d, 0.0, sin(a) * d); p.y = floor_y(p) + 0.16
		s.cyl(0.16, 0.56, p, "paint_white" if i % 3 else "paint_yellow", Vector3(90 + r.randf_range(-10, 10), r.randf_range(0, 180), 0), 14, 0.02)
		s.cyl(0.165, 0.05, p, "paint_dark", Vector3(90, 0, 0), 14, 0.01)
	var pal := Vector3(-4.4, 0.0, 1.6); pal.y = floor_y(pal) + 0.07
	for i in 5: s.box(Vector3(1.2, 0.03, 0.1), pal + Vector3(0, 0.1, -0.45 + i * 0.22), Mats.tint("insulation", Color(0.5, 0.42, 0.3)), 0.005, Vector3(0, 0, 4))
	for i in 3: s.box(Vector3(0.1, 0.1, 1.0), pal + Vector3(-0.5 + i * 0.5, 0.04, 0), Mats.tint("insulation", Color(0.42, 0.35, 0.25)), 0.005)
	add_kit(s, Transform3D.IDENTITY, true, false)
	var inside := box_xf * Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.4, -H * 0.5 + t, 0.3))
	add_loot("box", "Crate, KESTREL stores", inside, {"soda_lime": 4, "ration": 4, "water_bottle": 3, "medkit": 1, "o2_ampoule": 2})
	add_note("container_manifest", "Manifest in a sleeve", Transform3D(Basis(Vector3.UP, -0.4), pal + Vector3(0.0, 0.16, 0.0)))
