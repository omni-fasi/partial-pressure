extends RefCounted
## What lies in the caves besides rock: the Sink team's diver at the rim, the cases they and the Haldane survey left, painted
## marks, crystals to pry loose and the old fixed guide line. Every thing reports back to the caves system (`caves`), which
## saves what was taken: caves.took(key), caves.read_log(id), caves.is_taken(key), caves.ore_left(key, n), caves.ore_taken(key, left).

## Shared helpers for the classes below.
class Kit:
	static var _crystal := {}
	static func shape_box(size: Vector3, at := Vector3.ZERO) -> CollisionShape3D:
		var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = size; c.shape = b; c.position = at
		return c
	static func mesh(kit: MeshKit, parent: Node3D, far := 90.0, shadows := true) -> MeshInstance3D:
		var m := kit.node(shadows); m.visibility_range_end = far; m.visibility_range_end_margin = 6.0
		parent.add_child(m)
		return m
	static func mat(albedo: Color, rough: float, metal := 0.0, spec := 0.5) -> StandardMaterial3D:
		var m := StandardMaterial3D.new(); m.albedo_color = albedo; m.roughness = rough; m.metallic = metal; m.metallic_specular = spec
		return m
	## Calcite: water-clear and pale, it throws the lamp back. Rare earth: near black, a dull metal sheen.
	static func crystal_mat(calcite: bool) -> StandardMaterial3D:
		if _crystal.has(calcite): return _crystal[calcite]
		var m: StandardMaterial3D
		if calcite:
			m = mat(Color(0.86, 0.83, 0.74), 0.08, 0.0, 0.9); m.clearcoat_enabled = true; m.clearcoat = 0.6; m.clearcoat_roughness = 0.05
			m.rim_enabled = true; m.rim = 0.35; m.rim_tint = 0.6
		else:
			m = mat(Color(0.16, 0.13, 0.115), 0.42, 0.55, 0.5)
		_crystal[calcite] = m
		return m

# ------------------------------------------------------------------------------------------------- the diver at the rim
## A Sink team diver who made it back to the rim and no further: black suit, twin bottles, a flat scooter beside him.
class Remains extends StaticBody3D:
	var caves: Node
	var key := "sink_remains"
	func _init(caves_: Node) -> void:
		caves = caves_; name = "remains"; collision_layer = Defs.L_DEVICE; collision_mask = 0
		var k := MeshKit.new()
		k.capsule(0.17, 0.72, Vector3(0, 0.17, 0), "rubber", Vector3(0, 0, 90), 12)                     # body, lying on its side
		k.sphere(0.115, Vector3(-0.5, 0.2, 0.02), "rubber", 12)                                            # hood
		k.box(Vector3(0.05, 0.11, 0.15), Vector3(-0.6, 0.2, 0.05), "glass_dark", 0.02)                     # mask
		k.box(Vector3(0.03, 0.13, 0.18), Vector3(-0.585, 0.2, 0.05), "rubber", 0.01)
		for s in [-1.0, 1.0]:
			k.capsule(0.075, 0.86, Vector3(0.66, 0.1 + s * 0.035, s * 0.09), "rubber", Vector3(0, s * 6.0, 90), 10)   # legs
			k.box(Vector3(0.48, 0.025, 0.17), Vector3(1.24, 0.05 + s * 0.03, s * 0.11), "rubber", 0.01, Vector3(0, 0, 12))   # fins
			k.capsule(0.06, 0.58, Vector3(-0.12, 0.1, s * 0.25), "rubber", Vector3(0, s * 25.0, 90), 10)    # arms
			k.cyl(0.092, 0.66, Vector3(0.04, 0.33, s * 0.1 + 0.0), "paint_yellow", Vector3(0, 0, 90), 14)   # twin bottles
		k.cyl(0.03, 0.22, Vector3(-0.33, 0.33, 0), "brass", Vector3(90, 0, 0), 8)                         # manifold
		k.cyl(0.035, 0.05, Vector3(-0.35, 0.33, -0.12), "brass", Vector3(0, 0, 90), 8)
		k.cyl(0.035, 0.05, Vector3(-0.35, 0.33, 0.12), "brass", Vector3(0, 0, 90), 8)
		k.box(Vector3(0.06, 0.36, 0.44), Vector3(0.12, 0.17, 0), "black", 0.01)                            # harness band
		k.box(Vector3(0.2, 0.13, 0.08), Vector3(0.24, 0.12, 0.22), "paint_orange", 0.015)                  # the case on the belt
		k.box(Vector3(0.12, 0.012, 0.09), Vector3(-0.02, 0.1, 0.27), "paint_white", 0.004, Vector3(0, 0, 20))     # wrist slate
		# the scooter, flat, nose in the sand
		k.cyl(0.14, 0.72, Vector3(0.3, 0.13, -0.62), "paint_orange", Vector3(0, 70, 86), 16)
		k.cyl(0.165, 0.16, Vector3(0.43, 0.15, -0.26), "black", Vector3(0, 70, 86), 16, 0.01)
		k.box(Vector3(0.05, 0.24, 0.05), Vector3(0.2, 0.3, -0.84), "steel_dark", 0.01, Vector3(0, 70, 0))
		Kit.mesh(k, self, 140.0)
		add_child(Kit.shape_box(Vector3(1.9, 0.5, 1.1), Vector3(0.25, 0.22, -0.15)))
	func taken() -> bool: return caves.is_taken(key)
	func interact_info(_player: Node) -> Dictionary:
		if not taken():
			return {"title": "Diver's remains", "lines": ["An old dive suit on the sand. Twin bottles, both empty.", "A slate on the wrist, a case on the belt."],
				"actions": [{"action": "interact", "text": "Search", "hold": 1.0}]}
		return {"title": "Diver's remains", "lines": ["You have the slate and the drawings."], "actions": [{"action": "interact", "text": "Read the slate"}]}
	func interact(player: Node, _action: String) -> void:
		if taken(): caves.read_log("sink_slate"); return
		caves.took(key)
		Sfx.play("pickup", global_position)
		caves.read_log("sink_slate")
		var fresh := Game.learn("bp_scooter", "The Sink") if Game.has_method("learn") else false
		if not fresh: Events.toast.emit("Drawings of a scooter. You know these already.", "info")
		if player and player.has_method("give"):
			for id: String in {"flare": 2, "battery_cell": 1}:
				if Registry.items.has(id): player.give(id, {"flare": 2, "battery_cell": 1}[id])
	func scan_info() -> Dictionary:
		return {"id": "cave:remains", "title": "Diver's remains", "text": "A cave diver of the Sink team, 1975. The bottles read empty. The scooter on the sand is flat."}

# ------------------------------------------------------------------------------------------------- cases and marks
## A sealed case with drawings in it (a blueprint), maybe a few things, and a tag (a log).
class Case extends StaticBody3D:
	var caves: Node
	var key := ""
	var bp := ""
	var where := ""
	var what := ""
	var title := "Case"
	var log_id := ""
	var items := {}
	func _init(caves_: Node, key_: String, title_: String, what_: String, bp_: String, where_: String, log_: String, items_: Dictionary, look := "yellow") -> void:
		caves = caves_; key = key_; title = title_; what = what_; bp = bp_; where = where_; log_id = log_; items = items_; name = key_
		collision_layer = Defs.L_DEVICE; collision_mask = 0
		var k := MeshKit.new()
		var shell: Variant = "paint_yellow" if look == "yellow" else ("paint_grey" if look == "grey" else "steel_dark")
		k.box(Vector3(0.62, 0.26, 0.42), Vector3(0, 0.13, 0), shell, 0.035)
		k.box(Vector3(0.64, 0.025, 0.44), Vector3(0, 0.2, 0), "black", 0.008)                             # lid seal
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.07, 0.09, 0.03), Vector3(s * 0.16, 0.19, 0.225), "black", 0.01)                 # latches
		k.tube(PackedVector3Array([Vector3(-0.12, 0.26, 0), Vector3(-0.1, 0.31, 0), Vector3(0.1, 0.31, 0), Vector3(0.12, 0.26, 0)]), 0.015, "black", 6, 0.02)
		k.box(Vector3(0.12, 0.07, 0.004), Vector3(0.2, 0.09, 0.212), "paint_white", 0.002)                 # tag
		Kit.mesh(k, self, 70.0)
		add_child(Kit.shape_box(Vector3(0.66, 0.34, 0.46), Vector3(0, 0.16, 0)))
	func taken() -> bool: return caves.is_taken(key)
	func interact_info(_player: Node) -> Dictionary:
		if not taken(): return {"title": title, "lines": [what], "actions": [{"action": "interact", "text": "Open the case", "hold": 0.9}]}
		return {"title": title, "lines": ["Empty."], "actions": [{"action": "interact", "text": "Read the tag"}] if log_id != "" else []}
	func interact(player: Node, _action: String) -> void:
		if taken():
			if log_id != "": caves.read_log(log_id)
			return
		caves.took(key)
		Sfx.play("pickup", global_position)
		if player and player.has_method("give"):
			for id: String in items: if Registry.items.has(id): player.give(id, int(items[id]))
		if bp != "":
			var fresh := Game.learn(bp, where) if Game.has_method("learn") else false
			if not fresh: Events.toast.emit("The drawings in it you know already.", "info")
		if log_id != "": caves.read_log(log_id)
	func scan_info() -> Dictionary:
		return {"id": "cave:" + key, "title": title, "text": what if not taken() else "Empty."}

## Paint or a brass plate on the rock: something written (a log).
class Mark extends StaticBody3D:
	var caves: Node
	var log_id := ""
	var what := "Paint on the wall"
	func _init(caves_: Node, log_: String, what_: String) -> void:
		caves = caves_; log_id = log_; what = what_; name = "mark_" + log_
		collision_layer = Defs.L_DEVICE; collision_mask = 0
		var k := MeshKit.new()
		k.box(Vector3(0.42, 0.28, 0.012), Vector3(0, 0, 0.006), "brass", 0.004)
		k.bolts(Vector2(0.36, 0.22), Vector3(0, 0, 0.014), "steel_dark", 0.01)
		k.box(Vector3(0.9, 0.09, 0.006), Vector3(0, -0.3, 0.003), "paint_orange", 0.002)                 # a painted arrow, pointing out
		k.box(Vector3(0.16, 0.16, 0.006), Vector3(0.48, -0.3, 0.003), "paint_orange", 0.002, Vector3(0, 0, 45))
		Kit.mesh(k, self, 60.0, false)
		add_child(Kit.shape_box(Vector3(0.5, 0.5, 0.08), Vector3(0, -0.1, 0.04)))
	func interact_info(_player: Node) -> Dictionary:
		return {"title": what, "lines": ["Stamped letters, still clear."], "actions": [{"action": "interact", "text": "Read"}]}
	func interact(_player: Node, _action: String) -> void: caves.read_log(log_id)
	func scan_info() -> Dictionary: return {"id": "log:" + log_id, "title": what, "text": "Writing on it. Read it with %s." % InputActions.key_name("interact")}

# ------------------------------------------------------------------------------------------------- crystals
## A cluster of calcite spar or a seam of rare earth ore on the wall. Pry pieces loose by hand or with a tool (mine()).
class Crystal extends StaticBody3D:
	const HARD := {"calcite_spar": 1.4, "rare_earth": 2.4}
	var caves: Node
	var key := ""
	var item := "calcite_spar"
	var left := 3
	var total := 3
	var _work := 0.0
	var _parts: Array[Node3D] = []
	func _init(caves_: Node, key_: String, item_: String, n: int, seed_: int) -> void:
		caves = caves_; key = key_; item = item_; total = n; left = n; name = key_
		collision_layer = Defs.L_RESOURCE; collision_mask = 0
		var rng := RandomNumberGenerator.new(); rng.seed = seed_
		var calc := item == "calcite_spar"
		var body := Kit.crystal_mat(calc)
		for i in n:
			var part := Node3D.new(); add_child(part); _parts.append(part)
			var k := MeshKit.new()
			for j in (3 if calc else 2):
				var at := Vector3(rng.randf_range(-0.22, 0.22), 0.0, rng.randf_range(-0.22, 0.22)) + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.16
				if calc:                                                     # rhombs leaning out of the rock
					var s := rng.randf_range(0.09, 0.17)
					k.box(Vector3(s, s * rng.randf_range(1.6, 2.6), s * 0.8), at + Vector3(0, s * 0.8, 0), body, 0.012, Vector3(rng.randf_range(-35, 35), rng.randf_range(0, 90), rng.randf_range(-35, 35)))
				else:                                                        # heavy dark lumps with a rusty skin
					var r := rng.randf_range(0.08, 0.15)
					k.capsule(r, r * rng.randf_range(2.0, 3.0), at + Vector3(0, r * 0.6, 0), body, Vector3(rng.randf_range(60, 120), rng.randf_range(0, 180), 0), 9)
			Kit.mesh(k, part, 55.0)
		add_child(Kit.shape_box(Vector3(0.7, 0.45, 0.7), Vector3(0, 0.18, 0)))
		set_left(caves.ore_left(key, n))
	func mine(work: float) -> Dictionary:
		if left <= 0 or work <= 0.0: return {}
		_work += work / float(HARD.get(item, 2.0))
		var got := 0
		while _work >= 1.0 and left > 0: _work -= 1.0; left -= 1; got += 1
		if got > 0: set_left(left); caves.ore_taken(key, left)
		return {item: got} if got > 0 else {}
	func set_left(n: int) -> void:
		left = clampi(n, 0, total)
		for i in _parts.size(): _parts[i].visible = i < left
		collision_layer = Defs.L_RESOURCE if left > 0 else 0
	func interact_info(_player: Node) -> Dictionary:
		if left <= 0: return {}
		return {"title": Registry.item_name(item), "lines": ["%d %s left" % [left, "piece" if left == 1 else "pieces"]],
			"actions": [{"action": "interact", "text": "Pry a piece loose"}], "hold": 0.9 + float(HARD.get(item, 2.0)) * 0.9}
	func interact(player: Node, action: String) -> void:
		if action != "interact": return
		var got := mine(float(HARD.get(item, 2.0)))
		for id: String in got:
			if player and player.has_method("give"): player.give(id, got[id])
			Sfx.play("pickup", global_position)
	func scan_info() -> Dictionary:
		var d: Dictionary = Registry.item(item)
		return {"id": item, "kind": "ore", "title": Registry.item_name(item), "text": "%s %d of %d pieces left." % [d.get("desc", ""), left, total],
			"lines": ["%d of %d pieces left" % [left, total]]}

# ------------------------------------------------------------------------------------------------- the old line
## A fixed guide line through `points` (tie-off to tie-off, sagging a little), tied to rock knobs, with an orange arrow every
## `every` metres that points back the way out (towards points[0]). Returns one node; no collision.
static func guide_line(points: PackedVector3Array, every := 14.0, stake := true) -> Node3D:
	var root := Node3D.new(); root.name = "guide_line"
	if points.size() < 2: return root
	var line := Kit.mat(Color(0.78, 0.74, 0.62), 0.85)
	var arrow := Kit.mat(Color(0.93, 0.38, 0.1), 0.6)
	var pts := PackedVector3Array()
	for i in points.size() - 1:
		var a := points[i]; var b := points[i + 1]; var n := maxi(2, int(a.distance_to(b) / 1.5))
		var sag := minf(0.35, a.distance_to(b) * 0.012)
		for j in n:
			var t := float(j) / n
			pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	pts.append(points[points.size() - 1])
	var k := MeshKit.new()
	k.tube(pts, 0.011, line, 5, 0.0)
	for i in range(1, points.size()):                                       # tie-offs: a wrap round a knob of rock
		k.sphere(0.07, points[i] + Vector3(0, -0.06, 0), "rust", 6)
		k.ring(0.06, 0.012, points[i], line, Vector3(90, 0, 0), 10, 5)
	var run := 0.0; var next := every * 0.5
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		while run + seg >= next:
			var t := (next - run) / seg; var at := pts[i].lerp(pts[i + 1], t)
			var back := (pts[i] - pts[i + 1]).normalized()
			_arrow(k, at, back, arrow)
			next += every
		run += seg
	if stake:                                                               # the first point is a steel stake in the sand
		var s := points[0]
		k.cyl(0.022, 1.1, s + Vector3(0, 0.2, 0), "steel_dark", Vector3(8, 0, 0), 8)
		k.ring(0.04, 0.01, s + Vector3(0, 0.62, 0), "brass", Vector3.ZERO, 10, 5)
		k.box(Vector3(0.2, 0.12, 0.01), s + Vector3(0.0, 0.5, 0.04), "paint_orange", 0.004)
	var m := Kit.mesh(k, root, 150.0, false)
	m.name = "line"
	return root

## A line arrow: a flat orange triangle clipped on the line, its point towards the way out.
static func _arrow(k: MeshKit, at: Vector3, back: Vector3, mat: Material) -> void:
	var side := back.cross(Vector3.UP)
	if side.length() < 0.1: side = back.cross(Vector3.RIGHT)
	var yaw := Basis.looking_at(back, Vector3.UP if absf(back.y) < 0.95 else Vector3.RIGHT)
	var rot := yaw.get_euler() * (180.0 / PI)
	k.box(Vector3(0.05, 0.004, 0.1), at, mat, 0.002, rot)
	k.box(Vector3(0.035, 0.004, 0.035), at + back * 0.06, mat, 0.002, rot + Vector3(0, 45, 0))
