extends Node3D
## One find on the seabed, made on the main thread from what a worker thread modelled (build.gd). The wreck is one mesh and
## one body of boxes; crates, papers and scrap are the sites' own props (world/sites/props.gd). What the player changes
## (crates emptied, scrap cut, drawings taken) lives in `st`, which the pois system owns, so this node can be freed when the
## diver swims off and made again when they come back.
const Props := preload("res://world/sites/props.gd")
const Kit := preload("res://world/pois/kit.gd")
const Loot := preload("res://world/pois/loot.gd")
const FAR := 210.0                         ## m: the wreck is not drawn further out (the water hides it long before)
const PROP_FAR := 90.0

var id := ""
var kind := ""
var title := ""
var e: Dictionary                          ## plan entry (layout.gd)
var st: Dictionary                         ## state, owned by the pois system: loot, scrap, bp_taken
var sites: Node                            ## the pois system: Props.Note reads its logs through `sites`
var body: StaticBody3D
var mesh: ArrayMesh
var scraps := {}                           ## key -> Props.Scrap
var loots := {}                            ## key -> Props.Loot
var tris := 0
static var _props := {}                    ## style -> [mesh, shape], shared by every find

func found_by_hand() -> void:
	if sites: sites.discover(id)

func scan_info() -> Dictionary:
	found_by_hand()
	return {"id": "poi:" + id, "title": title, "text": sites.describe(e) if sites and sites.has_method("describe") else "", "lines": ["%d m down" % roundi(float(e.depth))]}

## Makes the nodes from a build result (build.gd).
func make(m: Dictionary) -> void:
	position = e.pos; rotation = Vector3(0, float(e.yaw), 0)
	mesh = ArrayMesh.new()
	var arrays: Dictionary = m.arrays
	for key: String in arrays:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays[key])
		mesh.surface_set_material(mesh.get_surface_count() - 1, Kit.resolve(key))
		var ix: Variant = (arrays[key] as Array)[Mesh.ARRAY_INDEX]
		tris += (ix as PackedInt32Array).size() / 3 if ix != null else 0
	_texts(m.texts)
	body = StaticBody3D.new(); body.collision_layer = Defs.L_TERRAIN; body.collision_mask = 0; body.name = "Wreck"
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.visibility_range_end = FAR; mi.visibility_range_end_margin = 14.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	body.add_child(mi)
	var boxes: Array = m.boxes
	if boxes.is_empty(): boxes = [[Vector3(1, 1, 1), Transform3D.IDENTITY]]
	for b: Array in boxes:
		var c := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = (b[0] as Vector3).max(Vector3.ONE * 0.05)
		c.shape = sh; c.transform = b[1]; body.add_child(c)
	add_child(body)
	for p: Dictionary in m.props: _prop(p)

## Painted names are made here: the glyph atlas and its material belong to the main thread. They join the wreck's mesh.
func _texts(list: Array) -> void:
	if list.is_empty(): return
	var k := MeshKit.new()
	for t: Array in list:
		k.xf = t[1]
		DevKit.text(k, str(t[0]), Vector3.ZERO, Vector3.ZERO, float(t[2]), t[3])
	var tm := k.mesh()
	for i in tm.get_surface_count():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tm.surface_get_arrays(i))
		mesh.surface_set_material(mesh.get_surface_count() - 1, tm.surface_get_material(i))

func _prop(p: Dictionary) -> void:
	var xf: Transform3D = p.xf
	match str(p.type):
		"loot":
			var key := str(p.key); var mm: Array = prop_mesh(str(p.style))
			var l := Props.Loot.new(key, str(p.title), self, mm[0], mm[1]); l.transform = xf
			var inv: Inventory = (st.loot as Dictionary).get(key)
			if inv == null:
				inv = Inventory.new(12, str(p.title))
				Loot.fill(inv, Loot.roll(str(p.table), float(e.depth), hash("%s/%s/%d" % [id, key, int(e.seed)])))
				if id == "survey_camp_0" and (st.loot as Dictionary).is_empty() and inv.count("data_tape") == 0: inv.add("data_tape")      # the first tape the story sends the diver for is always there
				st.loot[key] = inv
			l.inv = inv; add_child(l); loots[key] = l
			_near(l)
		"note":
			var log_id := str(p.log)
			if sites == null or not sites.has_method("log_entry") or (sites.log_entry(log_id) as Dictionary).is_empty(): return
			var mm: Array = prop_mesh(str(p.style))
			var n := Props.Note.new(log_id, str(p.what), self, mm[0], mm[1]); n.transform = xf; add_child(n)
			_near(n)
		"scrap":
			var key := str(p.key); var mm: Array = scrap_mesh(int(p.variant))
			var s := Props.Scrap.new(key, int(p.n), self, mm[0], mm[1]); s.transform = xf; add_child(s)
			if (st.scrap as Dictionary).has(key): s.set_left(int(st.scrap[key]))
			scraps[key] = s
			_near(s)
		"beacon":
			var b := Props.Beacon.new(); b.position = xf.origin; b.color = p.color; b.pattern = str(p.pattern); b.period = float(p.period)
			var opts: Dictionary = p.opts
			for o: String in opts: b.set(o, opts[o])
			add_child(b)
		"drawings":
			if str(e.bp) == "": return
			var mm: Array = prop_mesh(str(p.style))
			var d := Drawings.new(); d.poi = self; d.title = str(p.title); d.transform = xf
			d.collision_layer = Defs.L_DEVICE; d.collision_mask = 0
			var mi := MeshInstance3D.new(); mi.mesh = mm[0]; mi.visibility_range_end = PROP_FAR; d.add_child(mi)
			var c := CollisionShape3D.new(); c.shape = mm[1]; d.add_child(c)
			add_child(d)
		"heavy":                                         # a crate for the lift bag: the pois system places it when the diver is near
			if sites and sites.has_method("want_crate"): sites.want_crate(id, str(p.key), Transform3D(Basis(Vector3.UP, float(e.yaw)), e.pos) * xf.origin)

## Small props stop drawing well before the wreck does.
func _near(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D: (c as MeshInstance3D).visibility_range_end = PROP_FAR

## Writes what the player changed back into the state before the node goes.
func stash() -> void:
	for key: String in scraps:
		var s: Props.Scrap = scraps[key]
		if is_instance_valid(s): st.scrap[key] = s.left

func take_drawings() -> void:
	if bool(st.get("bp_taken", false)) or str(e.bp) == "": return
	st.bp_taken = true
	found_by_hand()
	Sfx.play("pickup", global_position)
	if sites and sites.has_method("drawings_taken"): sites.drawings_taken(id)

## The case that holds a placed blueprint (bp_detector at the survey camp and so on).
class Drawings extends StaticBody3D:
	var poi: Node
	var title := ""
	func interact_info(_player: Node) -> Dictionary:
		if bool(poi.st.get("bp_taken", false)): return {"title": title, "lines": ["Empty"], "actions": []}
		return {"title": title, "lines": ["Drawings inside, rolled and dry"], "actions": [{"action": "interact", "text": "Take the drawings"}]}
	func interact(_player: Node, _action: String) -> void: poi.take_drawings()
	func scan_info() -> Dictionary:
		var taken := bool(poi.st.get("bp_taken", false))
		return {"id": "poi_drawings", "title": title, "text": "Empty." if taken else "Construction drawings in a sealed tube. Take them to learn how to make it."}

# ---- prop meshes (main thread, shared) --------------------------------------------------------------------------------------
static func prop_mesh(style: String) -> Array:
	if _props.has(style): return _props[style]
	var k := MeshKit.new(); var size := Vector3(0.9, 0.6, 0.65); var centre := true
	match style:
		"case":                                              # hard orange instrument case
			size = Vector3(0.8, 0.36, 0.5)
			k.box(size, Vector3(0, size.y * 0.5, 0), "rubber_orange", 0.05)
			for x: float in [-0.25, 0.25]: k.box(Vector3(0.09, 0.05, 0.06), Vector3(x, size.y * 0.55, size.z * 0.5 + 0.02), "paint_dark", 0.01)
			k.box(Vector3(0.3, 0.035, 0.05), Vector3(0, size.y + 0.03, 0), "rubber", 0.012)
		"bag":                                               # canvas bag, tied
			size = Vector3(0.7, 0.42, 0.45)
			k.capsule(0.22, 0.72, Vector3(0, 0.2, 0), Mats.tint("insulation", Color(0.48, 0.45, 0.36)), Vector3(0, 0, 90), 10)
			k.ring(0.1, 0.02, Vector3(0.36, 0.2, 0), "rubber", Vector3(0, 0, 90), 10, 6)
		"suitcase":                                          # leather suitcase, two clasps
			size = Vector3(0.7, 0.2, 0.46)
			k.box(size, Vector3(0, size.y * 0.5, 0), Mats.tint("insulation", Color(0.34, 0.22, 0.14)), 0.03)
			for x: float in [-0.2, 0.2]: k.box(Vector3(0.05, 0.05, 0.02), Vector3(x, 0.12, size.z * 0.5 + 0.01), "brass", 0.005)
			k.box(Vector3(0.18, 0.03, 0.04), Vector3(0, size.y + 0.02, 0.14), "black", 0.01)
		"locker":                                            # grey steel locker
			size = Vector3(0.6, 1.2, 0.45)
			k.box(size, Vector3(0, size.y * 0.5, 0), "paint_grey", 0.02)
			k.box(Vector3(0.52, 1.1, 0.02), Vector3(0, size.y * 0.5, size.z * 0.5 + 0.005), "paint_grey", 0.01)
			for i in 3: k.box(Vector3(0.3, 0.02, 0.012), Vector3(0, 0.95 + i * 0.05, size.z * 0.5 + 0.018), "black", 0.0)
			k.box(Vector3(0.03, 0.12, 0.03), Vector3(0.2, 0.6, size.z * 0.5 + 0.025), "steel", 0.005)
		"drum":                                              # oil drum on its end, lid rusted on
			size = Vector3(0.6, 0.88, 0.6)
			k.cyl(0.29, 0.88, Vector3(0, 0.44, 0), "paint_dark", Vector3.ZERO, 14, 0.03)
			for y: float in [0.29, 0.59]: k.ring(0.295, 0.02, Vector3(0, y, 0), "rust", Vector3.ZERO, 14, 4)
			k.cyl(0.27, 0.02, Vector3(0, 0.885, 0), "rust", Vector3.ZERO, 14, 0.0)
		"chest":                                             # sea chest, rope handles
			size = Vector3(0.95, 0.5, 0.55)
			k.box(size, Vector3(0, size.y * 0.5, 0), Mats.tint("insulation", Color(0.30, 0.22, 0.15)), 0.03)
			k.box(Vector3(size.x + 0.02, 0.06, size.z + 0.02), Vector3(0, size.y - 0.1, 0), "rust", 0.01)
			for x: float in [-0.5, 0.5]: k.ring(0.08, 0.018, Vector3(x * 1.02, 0.3, 0), "rubber", Vector3(0, 0, 90), 10, 4)
		"tube":                                              # drawing tube, orange, capped
			size = Vector3(0.9, 0.2, 0.2); centre = true
			k.cyl(0.08, 0.86, Vector3(0, 0.09, 0), "rubber_orange", Vector3(0, 0, 90), 12, 0.02)
			for x: float in [-0.44, 0.44]: k.cyl(0.088, 0.06, Vector3(x, 0.09, 0), "paint_dark", Vector3(0, 0, 90), 12, 0.01)
			k.box(Vector3(0.3, 0.06, 0.004), Vector3(0.1, 0.09, 0.083), "paint_white", 0.0)
		"papers":
			size = Vector3(0.32, 0.06, 0.4)
			k.box(Vector3(0.24, 0.012, 0.32), Vector3(0, 0.006, 0), "paint_white", 0.002)
			k.box(Vector3(0.23, 0.01, 0.31), Vector3(0.01, 0.017, 0.005), Mats.tint("paint_white", Color(0.92, 0.9, 0.78)), 0.002, Vector3(0, 6, 0))
			k.box(Vector3(0.26, 0.004, 0.34), Vector3(0, 0.026, 0), "glass", 0.0)
		"clipboard":
			size = Vector3(0.3, 0.4, 0.06); centre = false
			k.box(Vector3(0.26, 0.36, 0.012), Vector3(0, 0, 0.006), Mats.tint("paint_white", Color(0.42, 0.3, 0.2)), 0.004)
			k.box(Vector3(0.22, 0.3, 0.004), Vector3(0, -0.02, 0.014), "paint_white", 0.0)
			k.box(Vector3(0.1, 0.03, 0.02), Vector3(0, 0.17, 0.018), "steel", 0.004)
		"tag":
			size = Vector3(0.18, 0.28, 0.04); centre = false
			k.box(Vector3(0.14, 0.22, 0.006), Vector3.ZERO, "paint_yellow", 0.004)
			k.box(Vector3(0.1, 0.02, 0.008), Vector3(0, 0.05, 0.003), "paint_dark", 0.0)
			k.box(Vector3(0.1, 0.02, 0.008), Vector3(0, 0.0, 0.003), "paint_dark", 0.0)
			k.cyl(0.006, 0.12, Vector3(0, 0.16, 0), "rubber", Vector3.ZERO, 6, 0.0)
		"plate":                                             # brass plate, engraved
			size = Vector3(0.34, 0.24, 0.04); centre = false
			k.box(Vector3(0.3, 0.2, 0.012), Vector3.ZERO, "brass", 0.004)
			for x: float in [-0.12, 0.12]: k.cyl(0.012, 0.012, Vector3(x, 0.07, 0.008), "brass", Vector3(90, 0, 0), 6, 0.002)
		"jar":
			size = Vector3(0.16, 0.22, 0.16)
			k.cyl(0.07, 0.18, Vector3(0, 0.09, 0), "glass", Vector3.ZERO, 14, 0.01)
			k.cyl(0.074, 0.035, Vector3(0, 0.195, 0), "paint_white", Vector3.ZERO, 14, 0.006)
		"box":                                               # recorder box with a printout
			size = Vector3(0.36, 0.26, 0.26)
			k.box(Vector3(0.34, 0.22, 0.24), Vector3(0, 0.11, 0), "paint_orange", 0.02)
			k.box(Vector3(0.2, 0.004, 0.16), Vector3(0, 0.222, 0), "paint_white", 0.0)
		_:                                                   # steel stores crate with a hazard band
			size = Vector3(1.0, 0.62, 0.7)
			k.box(size, Vector3(0, size.y * 0.5, 0), "paint_teal", 0.02)
			for y: float in [size.y - 0.08, 0.08]: k.box(Vector3(size.x + 0.02, 0.06, size.z + 0.02), Vector3(0, y, 0), "paint_dark", 0.01)
			k.box(Vector3(0.5, 0.12, 0.004), Vector3(0, size.y * 0.5, size.z * 0.5 + 0.004), "hazard", 0.0)
	var sh := BoxShape3D.new(); sh.size = size + Vector3.ONE * 0.08
	var holder := [k.mesh(), _offset_shape(sh, Vector3(0, size.y * 0.5, 0) if centre else Vector3.ZERO)]
	_props[style] = holder
	return holder

static func scrap_mesh(variant: int) -> Array:
	var key := "scrap%d" % (variant % 4)
	if _props.has(key): return _props[key]
	var r := RandomNumberGenerator.new(); r.seed = 177 + variant % 4; var k := MeshKit.new()
	for i in 5:
		var mat: String = ["rust", "rust", "paint_dark", "steel_dark", "paint_white"][(i + variant) % 5]
		k.box(Vector3(r.randf_range(0.6, 1.3), r.randf_range(0.04, 0.08), r.randf_range(0.3, 0.7)), Vector3(r.randf_range(-0.35, 0.35), 0.1 + i * 0.07, r.randf_range(-0.3, 0.3)), mat, 0.01, Vector3(r.randf_range(-25, 25), r.randf_range(0, 180), r.randf_range(-25, 25)))
	k.cyl(0.05, 1.1, Vector3(0.1, 0.25, 0.1), "rust", Vector3(r.randf_range(50, 80), r.randf_range(0, 180), 0), 8, 0.01)
	var sh := BoxShape3D.new(); sh.size = Vector3(1.3, 0.6, 1.1)
	var holder := [k.mesh(), _offset_shape(sh, Vector3(0, 0.3, 0))]
	_props[key] = holder
	return holder

static func _offset_shape(sh: BoxShape3D, at: Vector3) -> Shape3D:
	if at == Vector3.ZERO: return sh
	var h := sh.size * 0.5; var pts := PackedVector3Array()
	for x: float in [-1.0, 1.0]: for y: float in [-1.0, 1.0]: for z: float in [-1.0, 1.0]: pts.append(at + Vector3(h.x * x, h.y * y, h.z * z))
	var c := ConvexPolygonShape3D.new(); c.points = pts
	return c
