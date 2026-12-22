extends "res://world/sites/site.gd"
## A whale fall on the plain, two years down, and the time-lapse camera Hollis Brandt kept on it. The camera stopped on 11 Feb
## at 02:14, the moment the ground moved: the same minute KESTREL's hull began to tick.

func setup() -> void: id = "bones"; title = "Whale fall"; radius = 13.0

func locate() -> void:
	var c := WorldGen.canyon(900.0)
	pos = seek(float(c.x) + 40.0, 880.0, 250.0, 190.0, 10.0, 400.0, 9.0); yaw = -0.3
## In some worlds the best spot is in the middle of Haldane: then the next best one clear of the town.
func clear_of(at: Vector3, r: float) -> void:
	if Vector2(pos.x - at.x, pos.z - at.z).length() > r: return
	var c := WorldGen.canyon(900.0)
	pos = seek(float(c.x) + 40.0, 880.0, 250.0, 190.0, 10.0, 400.0, 9.0, at, r)

func describe() -> String: return "Skeleton of a large whale, picked clean. Bone worms and mats of bacteria. A camera tripod stands at the head."

func build() -> void:
	var k := MeshKit.new(); var bone := Mats.tint("paint_white", Color(0.8, 0.76, 0.64)); var dark := Mats.tint("paint_white", Color(0.55, 0.5, 0.42))
	var r := RandomNumberGenerator.new(); r.seed = 25071
	var g := func(x: float, z: float) -> float: return floor_y(Vector3(x, 0, z))
	# skull and jaws
	var sk := Vector3(-6.5, 0.0, 0.3); sk.y = g.call(sk.x, sk.z) + 0.35
	k.xf = Transform3D(Basis.from_euler(Vector3(0, 0.15, 0.06)).scaled(Vector3(1.0, 0.5, 0.75)), sk)
	k.capsule(0.8, 3.6, Vector3.ZERO, bone, Vector3(0, 0, 90), 16)
	k.xf = Transform3D(Basis.from_euler(Vector3(0, 0.15, 0.0)).scaled(Vector3(1.0, 0.45, 0.6)), sk + Vector3(-2.4, -0.05, 0.1))
	k.capsule(0.45, 2.6, Vector3.ZERO, bone, Vector3(0, 0, 90), 14)
	k.xf = Transform3D.IDENTITY
	for s in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for i in 6:
			var x := -5.5 - i * 0.9; var z: float = 0.3 + s * (0.9 + i * 0.25 + i * i * 0.05)
			pts.append(Vector3(x, g.call(x, z) + 0.14, z))
		k.tube(pts, 0.14, bone, 10, 0.5)
	# spine, curving away from the head
	var n := 30
	for i in n:
		var t := float(i) / (n - 1); var x := -4.6 + t * 12.5; var z := 0.3 + sin(t * 2.4) * 1.3
		var rr := lerpf(0.32, 0.1, t); var p := Vector3(x, g.call(x, z) + rr * 0.9, z)
		var yawd := rad_to_deg(atan2(cos(t * 2.4) * 1.3 * 2.4 / 12.5, 1.0))
		k.cyl(rr, rr * 0.95, p, bone, Vector3(0, -yawd, 90 + r.randf_range(-8, 8)), 12, rr * 0.2)
		if i < n - 6:
			k.box(Vector3(rr * 0.4, rr * 1.8, rr * 0.5), p + Vector3(0, rr * 1.2, 0), dark, 0.01, Vector3(r.randf_range(-20, 20), -yawd, r.randf_range(-15, 15)))
			k.box(Vector3(rr * 0.4, rr * 0.3, rr * 3.6), p, dark, 0.01, Vector3(0, -yawd, 0))
	# ribs: some fallen flat, a few still arching
	for i in 11:
		var x := -3.8 + i * 0.75; var z := 0.3 + sin((x + 4.6) / 12.5 * 2.4) * 1.3
		for s in [-1.0, 1.0]:
			if r.randf() < 0.18: continue
			var up := r.randf() < 0.3; var pts := PackedVector3Array()
			var span := lerpf(3.0, 1.6, float(i) / 10.0)
			for j in 5:
				var f := j / 4.0; var px := x + f * 0.4 + r.randf_range(-0.05, 0.05); var pz: float = z + s * f * span
				var h := (sin(f * PI) * 1.1 * (1.0 - f * 0.3)) if up else 0.0
				pts.append(Vector3(px, g.call(px, pz) + 0.07 + h, pz))
			k.tube(pts, 0.07, bone, 8, 0.4)
	# bacterial mats and bone worms
	for i in 9:
		var p := Vector3(r.randf_range(-6.0, 7.0), 0.0, r.randf_range(-2.0, 3.5)); p.y = g.call(p.x, p.z) + 0.01
		k.cyl(r.randf_range(0.6, 1.6), 0.02, p, Mats.tint("paint_white", Color(0.92, 0.9, 0.82) if i % 3 else Color(0.85, 0.55, 0.3)), Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)), 18, 0.0)
	add_kit(k, Transform3D.IDENTITY, true, true, 200.0)
	# the camera on its tripod, looking at the skull
	var c := MeshKit.new(); var cp := Vector3(-9.6, 0.0, 2.6); cp.y = g.call(cp.x, cp.z)
	for a in 3:
		var d := Vector3(cos(a * TAU / 3.0), 0, sin(a * TAU / 3.0))
		c.tube(PackedVector3Array([cp + Vector3(0, 1.4, 0), cp + d * 0.8 + Vector3(0, 0.02, 0)]), 0.025, "steel_dark", 6, 0.0)
	c.xf = Transform3D(Basis.from_euler(Vector3(0, 0.5, -0.35)), cp + Vector3(0, 1.55, 0))
	c.cyl(0.14, 0.6, Vector3.ZERO, "paint_orange", Vector3(0, 0, 90), 16, 0.02)
	c.cyl(0.11, 0.05, Vector3(0.31, 0, 0), "glass_dark", Vector3(0, 0, 90), 16, 0.01)
	c.box(Vector3(0.06, 0.2, 0.06), Vector3(0.34, 0.1, 0.0), "steel", 0.01, Vector3(0, 0, 70))
	c.cyl(0.03, 0.4, Vector3(0.2, 0.3, 0.15), "steel", Vector3(30, 0, 0), 8, 0.005)
	c.xf = Transform3D.IDENTITY
	c.box(Vector3(0.45, 0.3, 0.3), cp + Vector3(0.3, 0.17, -0.55), "paint_orange", 0.03)
	add_kit(c)
	add_note("bones_camera", "Camera card", Transform3D(Basis(Vector3.UP, 0.2), cp + Vector3(0.3, 0.33, -0.55)))
