class_name Items3D
extends RefCounted
## A small model of any item, centred on the origin, about 0.2 m across: Items3D.create("steel_plate") -> Node3D.
## Loose items and inventory icons show the same mesh, built once per id. Most come from the shared ItemModel; the ones below need a shape of their own.
const B := preload("res://art/devices/lib_b.gd")
static var _meshes := {}

static func create(item_id: String) -> Node3D:
	var n := Node3D.new(); n.name = "Item"; var m := MeshInstance3D.new(); m.mesh = mesh(item_id); n.add_child(m)
	return n
static func mesh(item_id: String) -> ArrayMesh:
	if not _meshes.has(item_id):
		var k := MeshKit.new()
		if not _own(k, item_id):
			if not Registry.item(item_id).has("part"): k = Loose.new()              # parts keep their own pipes and cables
			ItemModel.build(k, item_id, ToolShapes.world)
		_meshes[item_id] = k.mesh()
	return _meshes[item_id]

static func _rov(k: MeshKit) -> void:
	var rov := ItemModel.ROV; k.xf = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3.ZERO); rov._make(k, k)
	for s: float in [-1.0, 1.0]: k.xf = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3(0.024 * s, -0.165, -0.46) * 0.5); rov._jaw(k, s)
	k.xf = Transform3D.IDENTITY
	for x: float in [-0.2, 0.2]: k.cyl(0.018, 0.004, Vector3(x, 0.02, -0.327) * 0.5, Mats.glow(Color("ffe2b0"), 0.6), Vector3(90, 0, 0), 16, 0.0)

## Hand tools are drawn with the long hose that runs to the diver's belt. A loose tool has none.
class Loose extends MeshKit:
	func tube(points: PackedVector3Array, r: float, mat: Variant, seg := 10, fillet := 0.08) -> MeshKit:
		var low := 0.0
		for p in points: low = minf(low, p.y)
		return self if low < -0.17 else super(points, r, mat, seg, fillet)

static func _own(k: MeshKit, id: String) -> bool:
	match id:
		"quartz_sand": _sack(k)
		"kelp_fiber": _kelp(k)
		"titanium_plate": _titanium(k)
		"glass": _panes(k)
		"acrylic": _slab(k)
		"sapphire_glass": _boule(k)
		"raw_fish": _fish(k, false)
		"cooked_fish": _fish(k, true)
		"fins": _fins(k)
		"suit_thermal": _suit(k)
		"suit_hard": _hard_suit(k)
		"rov": _rov(k)
		_: return false
	return true

static func _egg(k: MeshKit, radii: Vector3, pos: Vector3, mat: Variant, rot := Vector3.ZERO, seg := 14) -> void: ToolShapes.ellipsoid(k, radii, pos, mat, rot, seg, 9)

static func _sack(k: MeshKit) -> void:
	var canvas := B.cloth(Color(0.52, 0.40, 0.24)); var sand := B.cloth(Color(0.86, 0.77, 0.56))
	k.lathe(PackedVector2Array([Vector2(0.0, -0.08), Vector2(0.075, -0.08), Vector2(0.098, -0.055), Vector2(0.1, -0.01), Vector2(0.09, 0.03), Vector2(0.098, 0.052), Vector2(0.092, 0.064), Vector2(0.08, 0.05)]), Vector3.ZERO, canvas, Vector3.ZERO, 18, true)
	k.ring(0.095, 0.011, Vector3(0, 0.054, 0), canvas, Vector3.ZERO, 18, 6)
	k.lathe(PackedVector2Array([Vector2(0.086, 0.045), Vector2(0.06, 0.07), Vector2(0.025, 0.094), Vector2(0.0, 0.1)]), Vector3.ZERO, sand, Vector3.ZERO, 16, true)
	_egg(k, Vector3(0.045, 0.012, 0.035), Vector3(0.09, -0.076, 0.07), sand); _egg(k, Vector3(0.024, 0.008, 0.02), Vector3(0.13, -0.077, 0.045), sand)
	k.box(Vector3(0.075, 0.05, 0.004), Vector3(0.0, -0.015, 0.1), "paint_white", 0.001)

static func _kelp(k: MeshKit) -> void:
	var greens := [B.rubber(Color(0.30, 0.38, 0.07)), B.rubber(Color(0.42, 0.44, 0.10)), B.rubber(Color(0.22, 0.30, 0.06))]
	for i in 9:
		var a := (i - 4) * 0.15; var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.UP, i * 0.55) * Basis(Vector3.BACK, a), Vector3(0, -0.12, 0))
		var len_ := 0.26 + 0.03 * ((i * 7) % 3); var w := 0.017 + 0.004 * (i % 3)
		B.prism(k, PackedVector2Array([Vector2(-0.005, 0.0), Vector2(0.005, 0.0), Vector2(w, len_ * 0.3), Vector2(w * 0.7, len_ * 0.45), Vector2(w * 1.05, len_ * 0.62), Vector2(w * 0.5, len_ * 0.85), Vector2(0.0, len_), Vector2(-w * 0.6, len_ * 0.8), Vector2(-w, len_ * 0.58), Vector2(-w * 0.75, len_ * 0.42), Vector2(-w, len_ * 0.25)]), 0.004, Vector3.ZERO, greens[i % 3], Vector3(0, 0, 0), 0.0015)
		if i % 2 == 0: _egg(k, Vector3(0.009, 0.014, 0.009), Vector3(0.004, len_ * 0.2, 0.004), greens[1], Vector3.ZERO, 8)
		k.xf = o
	k.ring(0.028, 0.008, Vector3(0, -0.075, 0), B.cloth(Color(0.75, 0.62, 0.38)), Vector3.ZERO, 14, 6); k.ring(0.029, 0.008, Vector3(0, -0.06, 0), B.cloth(Color(0.75, 0.62, 0.38)), Vector3(5, 0, 4), 14, 6)

static func _titanium(k: MeshKit) -> void:
	var ti := Mats.tint("steel", Color(0.92, 0.84, 1.02)); var heat := Mats.tint("steel", Color(1.35, 0.95, 0.60))
	for i in 2:
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.UP, deg_to_rad(9.0 * i)), Vector3(0.006 * i, -0.014 + 0.034 * i, 0))
		k.box(Vector3(0.24, 0.012, 0.17), Vector3.ZERO, ti, 0.004)
		for j in 5: k.box(Vector3(0.012, 0.012, 0.17), Vector3(-0.09 + 0.045 * j, 0.011, 0), ti, 0.004)
		for s in [-1.0, 1.0]: k.box(Vector3(0.24, 0.0125, 0.007), Vector3(0, 0, 0.0818 * s), heat, 0.002)
		k.xf = o

static func _panes(k: MeshKit) -> void:
	var pane := Mats.tint("glass", Color(0.66, 0.92, 0.90, 0.42)); var edge := B.flat(Color(0.20, 0.62, 0.56)); var wood := B.paint(Color(0.50, 0.32, 0.16))
	for i in 3:
		var z := -0.036 + 0.036 * i
		k.box(Vector3(0.2, 0.17, 0.006), Vector3(0, 0.02, z), pane, 0.0)
		for s in [-1.0, 1.0]: k.box(Vector3(0.003, 0.17, 0.007), Vector3(0.1 * s, 0.02, z), edge, 0.0)
		k.box(Vector3(0.2, 0.003, 0.007), Vector3(0, 0.105, z), edge, 0.0)
	for x in [-0.065, 0.065]: k.box(Vector3(0.03, 0.03, 0.13), Vector3(x, -0.072, 0), wood, 0.004); for z in [-0.056, 0.056]: k.box(Vector3(0.03, 0.05, 0.014), Vector3(x, -0.045, z), wood, 0.003)

static func _slab(k: MeshKit) -> void:
	var body := Mats.tint("glass", Color(0.62, 0.80, 1.0, 0.50)); var edge := Mats.tint("glass", Color(0.45, 0.70, 1.0, 0.75))
	k.box(Vector3(0.23, 0.05, 0.17), Vector3.ZERO, body, 0.007)
	for s in [-1.0, 1.0]: k.box(Vector3(0.216, 0.036, 0.002), Vector3(0, 0, 0.0855 * s), edge, 0.0); k.box(Vector3(0.002, 0.036, 0.156), Vector3(0.1155 * s, 0, 0), edge, 0.0)
	k.box(Vector3(0.11, 0.002, 0.075), Vector3(0.045, 0.026, 0.03), "paint_white", 0.0); k.box(Vector3(0.08, 0.002, 0.012), Vector3(0.045, 0.0275, 0.018), "paint_orange", 0.0); k.box(Vector3(0.08, 0.002, 0.005), Vector3(0.045, 0.0275, 0.04), "paint_dark", 0.0)

static func _boule(k: MeshKit) -> void:
	var gem := Mats.tint("glass", Color(0.30, 0.48, 1.0, 0.62)); var core := Mats.tint("glass", Color(0.55, 0.72, 1.0, 0.45))
	k.lathe(PackedVector2Array([Vector2(0.0, -0.035), Vector2(0.075, -0.035), Vector2(0.08, -0.03), Vector2(0.105, 0.03), Vector2(0.1, 0.036), Vector2(0.0, 0.036)]), Vector3.ZERO, gem, Vector3.ZERO, 32)
	k.lathe(PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.05, -0.02), Vector2(0.075, 0.025), Vector2(0.0, 0.025)]), Vector3.ZERO, core, Vector3.ZERO, 24)
	k.ring(0.103, 0.0045, Vector3(0, 0.036, 0), B.flat(Color(0.62, 0.78, 1.0)), Vector3.ZERO, 32, 6)
	for i in 3: var a := TAU * i / 3.0; k.box(Vector3(0.022, 0.085, 0.012), Vector3(cos(a) * 0.107, -0.004, sin(a) * 0.107), "rubber", 0.003, Vector3(0, -rad_to_deg(a) + 90, 0))
	k.pipe_ring(0.112, 0.1, 0.012, Vector3(0, -0.045, 0), "rubber", Vector3.ZERO, 24)

static func _fish(k: MeshKit, cooked: bool) -> void:
	var back := B.rubber(Color(0.52, 0.27, 0.10) if cooked else Color(0.16, 0.27, 0.34)); var belly := B.rubber(Color(0.80, 0.52, 0.24) if cooked else Color(0.70, 0.77, 0.78)); var fin := B.rubber(Color(0.36, 0.17, 0.06) if cooked else Color(0.24, 0.36, 0.42))
	_egg(k, Vector3(0.125, 0.046, 0.026), Vector3.ZERO, belly, Vector3.ZERO, 18); _egg(k, Vector3(0.121, 0.038, 0.0272), Vector3(-0.002, 0.012, 0), back, Vector3.ZERO, 18)
	var tail := PackedVector2Array([Vector2(-0.105, 0.012), Vector2(-0.135, 0.022), Vector2(-0.182, 0.062), Vector2(-0.165, 0.0), Vector2(-0.182, -0.055), Vector2(-0.135, -0.018), Vector2(-0.105, -0.01)])
	B.prism(k, tail, 0.007, Vector3.ZERO, fin, Vector3.ZERO, 0.002)
	B.prism(k, PackedVector2Array([Vector2(0.045, 0.042), Vector2(0.012, 0.08), Vector2(-0.055, 0.066), Vector2(-0.068, 0.036)]), 0.005, Vector3.ZERO, fin, Vector3.ZERO, 0.0015); B.prism(k, PackedVector2Array([Vector2(-0.02, -0.04), Vector2(-0.055, -0.07), Vector2(-0.075, -0.03)]), 0.005, Vector3.ZERO, fin, Vector3.ZERO, 0.0015)
	for s in [-1.0, 1.0]:
		B.prism(k, PackedVector2Array([Vector2(0.05, -0.004), Vector2(0.0, 0.004), Vector2(-0.012, -0.022), Vector2(0.035, -0.02)]), 0.004, Vector3(0, -0.004, 0.027 * s), fin, Vector3(0, 14.0 * s, 0), 0.001)
		k.cyl(0.0105, 0.004, Vector3(0.09, 0.012, 0.0175 * s), "paint_white", Vector3(90, 28.0 * s, 0), 12, 0.001); k.cyl(0.006, 0.006, Vector3(0.091, 0.012, 0.0185 * s), "black", Vector3(90, 28.0 * s, 0), 10, 0.001)
		k.tube(PackedVector3Array([Vector3(0.066, 0.036, 0.0165 * s), Vector3(0.057, 0.005, 0.0245 * s), Vector3(0.066, -0.028, 0.0175 * s)]), 0.0018, fin, 5, 0.02)
	if cooked:                                                # on a tin plate, with grill marks
		for i in 4: for s in [-1.0, 1.0]: k.box(Vector3(0.007, 0.052, 0.004), Vector3(-0.055 + 0.03 * i, 0.004, 0.0262 * s), "black", 0.0, Vector3(0, 0, -18))
		var o := k.xf; k.xf = o * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0, -0.03)); k.lathe(PackedVector2Array([Vector2(0.0, -0.004), Vector2(0.095, -0.004), Vector2(0.14, 0.012), Vector2(0.142, 0.016), Vector2(0.095, 0.002), Vector2(0.0, 0.002)]), Vector3.ZERO, "steel", Vector3(90, 0, 0), 30); k.xf = o

static func _fins(k: MeshKit) -> void:
	for s in [-1.0, 1.0]:
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, deg_to_rad(-9.0 * s)), Vector3(0.068 * s, 0, 0.012 * s))
		var blade := PackedVector2Array([Vector2(-0.034, -0.1), Vector2(-0.046, 0.0), Vector2(-0.06, 0.17), Vector2(-0.034, 0.182), Vector2(0.0, 0.17), Vector2(0.034, 0.182), Vector2(0.06, 0.17), Vector2(0.046, 0.0), Vector2(0.034, -0.1)])
		B.prism(k, blade, 0.009, Vector3.ZERO, "paint_orange", Vector3.ZERO, 0.002)
		for x in [-1.0, 0.0, 1.0]: k.tube(PackedVector3Array([Vector3(0.034 * x, -0.1, 0.004), Vector3(0.044 * x, 0.0, 0.004), Vector3(0.054 * x, 0.155, 0.002)]), 0.006, B.rubber(Color(0.05, 0.055, 0.06)), 6, 0.0)
		_egg(k, Vector3(0.042, 0.075, 0.034), Vector3(0, -0.125, 0.012), B.rubber(Color(0.05, 0.055, 0.06))); _egg(k, Vector3(0.03, 0.02, 0.026), Vector3(0, -0.188, 0.014), "black")
		k.tube(PackedVector3Array([Vector3(-0.04, -0.15, 0.01), Vector3(-0.036, -0.215, 0.012), Vector3(0.036, -0.215, 0.012), Vector3(0.04, -0.15, 0.01)]), 0.006, B.rubber(Color(0.16, 0.17, 0.18)), 6, 0.03); k.box(Vector3(0.012, 0.022, 0.012), Vector3(0.041, -0.165, 0.012), "steel", 0.002)
		k.xf = o

## Quilted suit on an invisible hanger: heating lines, zip, neck ring, folded at the thigh.
static func _suit(k: MeshKit) -> void:
	var cloth := B.rubber(Color(0.66, 0.19, 0.08)); var dark := B.rubber(Color(0.06, 0.065, 0.075)); var line := "paint_yellow"
	_egg(k, Vector3(0.078, 0.095, 0.05), Vector3(0, 0.035, 0), cloth, Vector3.ZERO, 18); _egg(k, Vector3(0.068, 0.07, 0.048), Vector3(0, -0.055, 0), cloth, Vector3.ZERO, 18); k.cyl(0.066, 0.02, Vector3(0, -0.03, 0), dark, Vector3.ZERO, 18, 0.004)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(0.05 * s, 0.09, 0), Vector3(0.105 * s, 0.06, 0.005), Vector3(0.118 * s, -0.055, 0.03)]), 0.029, cloth, 12, 0.06); _egg(k, Vector3(0.027, 0.02, 0.027), Vector3(0.1185 * s, -0.057, 0.031), dark); k.ring(0.028, 0.006, Vector3(0.1165 * s, -0.045, 0.028), dark, Vector3(-14, 0, 6.0 * s), 14, 6)
		k.tube(PackedVector3Array([Vector3(0.034 * s, -0.08, 0), Vector3(0.042 * s, -0.19, 0.004)]), 0.036, cloth, 12, 0.0); k.cyl(0.037, 0.024, Vector3(0.0425 * s, -0.19, 0.004), dark, Vector3.ZERO, 14, 0.006); _egg(k, Vector3(0.022, 0.026, 0.008), Vector3(0.041 * s, -0.135, 0.036), dark)
		k.tube(PackedVector3Array([Vector3(0.03 * s, 0.105, 0.036), Vector3(0.05 * s, 0.05, 0.043), Vector3(0.026 * s, 0.02, 0.05), Vector3(0.05 * s, -0.01, 0.042), Vector3(0.03 * s, -0.06, 0.048)]), 0.0032, line, 5, 0.02)
	k.box(Vector3(0.007, 0.13, 0.006), Vector3(0, 0.035, 0.05), dark, 0.002); k.lathe(PackedVector2Array([Vector2(0.045, 0.0), Vector2(0.045, 0.02), Vector2(0.038, 0.026), Vector2(0.032, 0.02), Vector2(0.032, 0.0)]), Vector3(0, 0.112, 0), "steel", Vector3.ZERO, 20)
	k.box(Vector3(0.03, 0.024, 0.012), Vector3(0.0, -0.03, 0.066), "paint_dark", 0.003); k.cyl(0.004, 0.004, Vector3(0.006, -0.03, 0.073), Mats.glow(Color(1.0, 0.56, 0.1), 1.6), Vector3(90, 0, 0), 8, 0.0)

## One-atmosphere walking suit: cast barrel, ball joints, four-port dome, claws.
static func _hard_suit(k: MeshKit) -> void:
	var y := "paint_yellow"
	k.lathe(PackedVector2Array([Vector2(0.0, -0.07), Vector2(0.05, -0.07), Vector2(0.068, -0.05), Vector2(0.078, 0.0), Vector2(0.076, 0.045), Vector2(0.06, 0.07), Vector2(0.056, 0.07)]), Vector3.ZERO, y, Vector3.ZERO, 24, true)
	k.cyl(0.062, 0.012, Vector3(0, 0.074, 0), "steel", Vector3.ZERO, 24, 0.003); k.lathe(PackedVector2Array([Vector2(0.056, 0.08), Vector2(0.06, 0.1), Vector2(0.054, 0.128), Vector2(0.034, 0.148), Vector2(0.0, 0.154)]), Vector3.ZERO, y, Vector3.ZERO, 24, true)
	for a in [-62.0, 0.0, 62.0]:
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.UP, deg_to_rad(a)), Vector3(0, 0.107, 0)); k.cyl(0.0245, 0.012, Vector3(0, 0, 0.056), "steel", Vector3(82, 0, 0), 18, 0.003); k.cyl(0.018, 0.014, Vector3(0, 0, 0.0575), "black", Vector3(82, 0, 0), 16, 0.003); k.xf = o
	for s in [-1.0, 1.0]:
		k.sphere(0.033, Vector3(0.088 * s, 0.03, 0.0), "steel", 14); k.cyl(0.032, 0.05, Vector3(0.112 * s, -0.005, 0.012), y, Vector3(-24, 0, 26.0 * s), 16, 0.008); k.sphere(0.027, Vector3(0.126 * s, -0.036, 0.028), "steel", 12); k.cyl(0.028, 0.055, Vector3(0.128 * s, -0.058, 0.058), y, Vector3(-60, 0, 0), 16, 0.008, 0.022)
		for t in [-1.0, 1.0]: k.tube(PackedVector3Array([Vector3(0.128 * s, -0.073, 0.083), Vector3((0.128 + 0.013 * t) * s, -0.078, 0.1), Vector3((0.128 + 0.003 * t) * s, -0.09, 0.118)]), 0.0045, "steel_dark", 6, 0.01)
		k.sphere(0.034, Vector3(0.036 * s, -0.082, 0), "steel", 14); k.cyl(0.036, 0.05, Vector3(0.042 * s, -0.118, 0.002), y, Vector3(0, 0, 4.0 * s), 16, 0.008); k.cyl(0.033, 0.01, Vector3(0.044 * s, -0.148, 0.003), "steel", Vector3.ZERO, 16, 0.002); k.cyl(0.038, 0.045, Vector3(0.045 * s, -0.175, 0.004), y, Vector3.ZERO, 16, 0.008, 0.034)
		k.box(Vector3(0.075, 0.02, 0.105), Vector3(0.047 * s, -0.203, 0.016), "paint_dark", 0.006); k.capsule(0.013, 0.09, Vector3(0.028 * s, 0.01, -0.082), "paint_white", Vector3.ZERO, 12)
	k.box(Vector3(0.09, 0.09, 0.035), Vector3(0, 0.0, -0.075), "paint_dark", 0.008); k.box(Vector3(0.05, 0.02, 0.008), Vector3(0, 0.005, 0.079), "paint_dark", 0.002); k.box(Vector3(0.06, 0.008, 0.006), Vector3(0, -0.02, 0.079), "hazard", 0.0)
