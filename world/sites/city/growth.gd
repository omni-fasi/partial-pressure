extends RefCounted
## What moved in after the town was left. No light reaches this deep, so nothing green: tube sponges, cup corals, pale sea whips,
## crusts of worm tube, rusticles hanging off every ledge. Everything here feeds on the current, so it crowds the side the water
## comes from and the top edges, and leaves the lee and the undersides almost bare.
const Kit := preload("res://world/sites/city/kit.gd")
const Ground := preload("res://world/sites/city/ground.gd")
const Plan := preload("res://world/sites/city/plan.gd")
const SWAY := preload("res://world/sites/city/sway.gdshader")
const C := 2.5

static func build(s: Node, land: Ground) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("growth"); var flow := Vector3(plan.flow.x, 0, plan.flow.y)
	var clump: Array[Transform3D] = []; var whip: Array[Transform3D] = []; var rust: Array[Transform3D] = []; var rubble: Array[Transform3D] = []
	var seat := func(p: Vector3, n: Vector3, sc: float, tall := 1.0) -> Transform3D: return Transform3D(Basis(Quaternion(Vector3.UP, n.normalized())) * Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(sc, sc * tall, sc)), p)
	var boxes: Array = []
	for id: String in Plan.ORDER: boxes.append([plan.rect(id), plan.origin(id).y, plan.origin(id).y + float(plan.b[id].size.y) * C])
	boxes.append([plan.tube_rect(), 0.0, C])
	for e: Array in boxes:
		var q: Rect2 = e[0]; var lo: float = e[1]; var hi: float = e[2]
		for side in 4:
			var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][side]; var a := Vector3(q.end.x if side == 0 else q.position.x, 0, q.position.y if side != 2 else q.end.y)
			var b := Vector3(q.position.x if side == 1 else q.end.x, 0, q.end.y if side != 3 else q.position.y); var len := a.distance_to(b)
			var feed := clampf(0.5 - 0.5 * n.dot(flow), 0.0, 1.0); feed *= feed
			var patch := r.randf() * len                                       # it settles in colonies, not in rows
			for i in int(len * (0.5 + 4.2 * feed)):
				if r.randf() < 0.25: patch = r.randf() * len
				var u := clampf(patch + r.randfn(0.0, 0.8), 0.1, len - 0.1); var p := a.lerp(b, u / len); var top := r.randf()
				if e[1] == 0.0 and side >= 2 and q.size.y < 3.0 and p.x > plan.gap.x * C - 0.3 and p.x < (plan.gap.y + 1) * C + 0.3: continue
				if top < 0.62: p.y = hi + 0.07; clump.append(seat.call(p - n * r.randf_range(0.05, 0.5), Vector3.UP + n * 0.5, r.randf_range(0.6, 1.9), r.randf_range(0.7, 1.4)))
				else: p.y = lerpf(lo, hi, 1.0 - pow(r.randf(), 1.6) * 0.8); if p.y > land.at(p.x + n.x * 0.3, p.z + n.z * 0.3) + 0.1 and _bare(plan, p, n): clump.append(seat.call(p + n * 0.09, n + Vector3.UP * 0.3, r.randf_range(0.5, 1.2)))
				if r.randf() < 0.30 * feed + 0.03: whip.append(seat.call(Vector3(p.x, hi + 0.05, p.z) - n * 0.15, Vector3.UP + n * 0.25, r.randf_range(0.5, 1.5)))
			for i in int(len * 1.5):                                         # rusticles under the roof edge, the floor edge
				var p := a.lerp(b, r.randf()); var under := r.randf() < 0.55
				p.y = lo - 0.33 if under else hi - 0.02; if under and p.y - land.at(p.x, p.z) < 0.5: continue
				rust.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1.0, r.randf_range(0.5, 2.4), 1.0) * r.randf_range(0.6, 1.3)), p + n * (0.0 if under else 0.12)))
		for i in int(q.get_area() * 0.35):                                 # tops, thicker towards the upstream half
			var p := Vector3(lerpf(q.position.x, q.end.x, r.randf()), hi + 0.06, lerpf(q.position.y, q.end.y, r.randf())); var away := (Vector2(p.x, p.z) - q.get_center()).dot(plan.flow)
			if e[1] == 0.0 and q.size.y < 3.0 and p.x > plan.gap.x * C and p.x < (plan.gap.y + 1) * C: continue
			if r.randf() < 0.75 - away * 0.09: clump.append(seat.call(p, Vector3.UP, r.randf_range(0.5, 1.5), r.randf_range(0.5, 1.3)))
	for u: Dictionary in plan.hulks:
		for i in 7: var a := r.randf() * TAU; var d := r.randf_range(1.2, float(u.r)); var x: float = u.at.x + cos(a) * d; var z: float = u.at.y + sin(a) * d; rubble.append(seat.call(land.on(x, z, -0.03), land.normal(x, z), r.randf_range(0.5, 1.4)))
	# what the blowout threw: a fan of broken plate and stone away from the power house, thinning out
	var c := Vector2(65.0, 8.5)
	for i in 90:
		var far := 6.0 + 26.0 * pow(r.randf(), 1.5); var p := c + plan.blast.rotated(r.randfn(0.0, 0.42)) * far
		if boxes.any(func(e: Array) -> bool: return (e[0] as Rect2).grow(0.5).has_point(p)) or land.silt(p.x, p.y) > 0.5: continue
		rubble.append(seat.call(land.on(p.x, p.y, -0.06), land.normal(p.x, p.y) + Vector3(r.randf() - 0.5, 0, r.randf() - 0.5) * 0.8, r.randf_range(0.4, 1.7)))
	for i in 130:                                                          # life on the open seabed: it needs a stone to hold on to
		var p := Vector2(r.randf_range(-12.0, 86.0), r.randf_range(-12.0, 56.0))
		if boxes.any(func(e: Array) -> bool: return (e[0] as Rect2).grow(0.4).has_point(p)) or land.silt(p.x, p.y) > 0.15 or plan.basin().grow(1.5).has_point(p): continue
		rubble.append(seat.call(land.on(p.x, p.y, -0.1), land.normal(p.x, p.y), r.randf_range(0.3, 0.9)))
		if i % 2 == 0: clump.append(seat.call(land.on(p.x, p.y, 0.06), land.normal(p.x, p.y), r.randf_range(0.5, 1.1)))
		if i % 5 == 0: whip.append(seat.call(land.on(p.x + 0.2, p.y), Vector3.UP, r.randf_range(0.5, 1.1)))
	for p: Array in s.perches: (whip if r.randf() < 0.25 else clump).append(seat.call(p[0], p[1], r.randf_range(0.5, 1.2)))
	var sway := ShaderMaterial.new(); sway.shader = SWAY; sway.set_shader_parameter("flow", s.flow_world)
	multi(s, _clump(), clump, 75.0, "growth"); multi(s, _whip(sway), whip, 60.0, "whips"); multi(s, _rusticle(), rust, 42.0, "rusticles"); multi(s, _rubble(), rubble, 80.0, "rubble")

## Not on a door, a breaker or a window.
static func _bare(plan: Plan, p: Vector3, n: Vector3) -> bool:
	for id: String in Plan.ORDER:
		var d: Array = plan.door(id); if (d[0] as Vector3 + Vector3.UP).distance_to(p) < 1.5: return false
		var e: Array = plan.b[id].breaker; var at := (Vector3(e[0]) + Vector3.ONE * 0.5) * C + Vector3(e[1]) * C * 0.5; at.x += float(e[2]) * signf(e[1].z)
		if at.distance_to(p) < 0.6: return false
	for w: Dictionary in plan.panes: if Vector3(w.dir).dot(n) > 0.5 and ((Vector3(w.cell) + Vector3.ONE * 0.5) * C + n * C * 0.5).distance_to(p) < 1.0: return false
	for w: Array in plan.torn: if ((Vector3(w[0]) + Vector3.ONE * 0.5) * C + Vector3(w[1]) * C * 0.5).distance_to(p) < 1.1: return false
	return true

static func multi(s: Node, mesh: Mesh, xfs: Array[Transform3D], far: float, name_: String) -> void:
	if xfs.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = name_; mi.transform = s._grid()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = far; mi.visibility_range_end_margin = 8.0
	s.add_child(mi)

## A clump: a low lumpy crust with leaning tube sponges crowded at one side, a torn vase, cup corals. Dull: nothing down here is
## bright until a lamp finds it.
static func _clump() -> Mesh:
	var k := Kit.new(); var r := RandomNumberGenerator.new(); r.seed = 19
	for i in 6:                                                    # the crust, in lumps that run into each other
		var a := r.randf() * TAU; var d := r.randf_range(0.0, 0.20); var w := r.randf_range(0.09, 0.19)
		k.lathe(PackedVector2Array([Vector2(w, -0.06), Vector2(w * 0.92, 0.0), Vector2(w * 0.6, w * 0.34), Vector2(0.0, w * 0.42)]), Vector3(cos(a) * d, 0, sin(a) * d), ["#4f4838:2", "#5f3a2b:2", "#5b553f:2"][i % 3], Vector3(r.randf_range(-16, 16), 0, r.randf_range(-16, 16)), 7, true)
	for i in 9:
		var h := r.randf_range(0.05, 0.25) * (1.0 if i < 4 else 0.6); var w := r.randf_range(0.016, 0.034); var p := Vector3(0.07 + r.randf_range(-0.09, 0.09), 0.01, r.randf_range(-0.10, 0.10)); var lean := r.randf_range(10.0, 38.0); var a := r.randf_range(-1.2, 1.2)
		k.lathe(PackedVector2Array([Vector2(w * 1.3, 0.0), Vector2(w, h * 0.3), Vector2(w * 1.25, h * 0.7), Vector2(w * 0.95, h), Vector2(w * 0.4, h * 0.8)]), p, ["#6d5236:2", "#7b6f55:2", "#59402c:2"][i % 3], Vector3(sin(a) * lean, 0.0, -cos(a) * lean), 6, true)
	k.lathe(PackedVector2Array([Vector2(0.025, 0.0), Vector2(0.06, 0.05), Vector2(0.10, 0.14), Vector2(0.05, 0.07)]), Vector3(-0.15, 0.02, 0.08), "#77705a:2", Vector3(14, 0, 22), 7, true)
	for i in 5:
		var a := 2.0 + r.randf_range(0.0, 2.6); var d := r.randf_range(0.10, 0.24)
		k.lathe(PackedVector2Array([Vector2(0.014, 0.0), Vector2(0.018, 0.03), Vector2(0.032, 0.048), Vector2(0.012, 0.04)]), Vector3(cos(a) * d, 0.02, sin(a) * d), "#8e8671:2", Vector3(sin(a) * 26.0, 0, -cos(a) * 26.0), 6, true)
	return k.bake()

## Sea whips: a few thin pale stems from one foot, up to a metre.
static func _whip(mat: Material) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(mat); var r := RandomNumberGenerator.new(); r.seed = 5
	for b in 7:
		var a := b * 2.4; var out := Vector3(cos(a), 0, sin(a)); var tall := r.randf_range(0.45, 1.0); var side := Vector3.UP.cross(out)
		for turn in 2:
			var w := side if turn == 0 else out
			for i in 6:
				var y0 := i / 6.0; var y1 := (i + 1) / 6.0; var p0 := out * (0.02 + 0.22 * y0 * y0) + Vector3.UP * y0 * tall; var p1 := out * (0.02 + 0.22 * y1 * y1) + Vector3.UP * y1 * tall
				var w0 := 0.011 + 0.006 * sin(y0 * 9.0 + b); var w1 := 0.011 + 0.006 * sin(y1 * 9.0 + b) if i < 5 else 0.004
				var q := [p0 - w * w0, p0 + w * w0, p1 - w * w1, p1 + w * w1]
				for j: int in [0, 1, 2, 1, 3, 2]: st.set_color(Color("#8f8674").lerp(Color("#d3c8b2"), y0)); st.set_normal((out + Vector3.UP * 0.4).normalized()); st.add_vertex(q[j])
	return st.commit()

static func _rusticle() -> Mesh:
	var k := Kit.new(); var r := RandomNumberGenerator.new(); r.seed = 3
	for i in 4:
		var h := r.randf_range(0.10, 0.34); var w := r.randf_range(0.014, 0.034); var p := Vector3(r.randf_range(-0.12, 0.12), 0, r.randf_range(-0.03, 0.03))
		k.lathe(PackedVector2Array([Vector2(0.003, -h), Vector2(w * 0.55, -h * 0.6), Vector2(w, -h * 0.15), Vector2(w * 0.7, 0.0)]), p, "#6b3a1f:2" if i % 2 else "#4d2a19:2", Vector3(r.randf_range(-4, 4), 0, r.randf_range(-4, 4)), 6, true)
	return k.bake()

static func _rubble() -> Mesh:
	var k := Kit.new(); var r := RandomNumberGenerator.new(); r.seed = 8
	for e: Array in [[0.24, Vector3(0, 0.06, 0)], [0.13, Vector3(0.32, 0.03, 0.14)], [0.10, Vector3(-0.24, 0.02, 0.22)]]:
		var p := PackedVector2Array([Vector2(e[0] * 0.8, -0.1), Vector2(e[0], e[0] * 0.1), Vector2(e[0] * 0.72, e[0] * 0.6), Vector2(e[0] * 0.3, e[0] * 0.82), Vector2(0, e[0] * 0.85)])
		k.lathe(p, e[1], "#5d594f:2", Vector3(r.randf_range(-14, 14), r.randf() * 360, r.randf_range(-14, 14)), 6, false)
	k.sheet([PackedVector3Array([Vector3(-0.5, 0.05, -0.1), Vector3(-0.2, 0.26, -0.12), Vector3(0.1, 0.22, -0.2)]), PackedVector3Array([Vector3(-0.42, 0.02, 0.22), Vector3(-0.16, 0.18, 0.2), Vector3(0.12, 0.10, 0.12)])], "paint_orange", "rust")
	return k.bake()
