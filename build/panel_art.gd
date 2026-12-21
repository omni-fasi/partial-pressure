extends RefCounted
## Every panel face as a cached mesh, in the panel's own frame (x right, y up, z towards the viewer, z = 0 on the grid plane).
## Ids: "<type>/<in|out>/<wall|floor|ceil>/<variant>", single pieces: "deck", "ladder", "frame", "moonpool", "torn/<tier>", "beam/in|out", "node", "leg", "foot".
const Kit := preload("res://build/panel_kit.gd")
const H := 0.07                       ## half thickness: walkable and mountable surfaces sit this far from the grid plane
const S := 1.25                       ## half a cell
const DOOR_W := 1.0
const DOOR_H := 2.0
const DOOR_Y := -S + H + DOOR_H * 0.5 ## centre of the doorway
const HATCH_R := 0.56
const POOL := 1.9
const LADDER_HOLE := Rect2(-0.5, -0.5, 1.0, 1.0)   ## centred: the player climbs through the middle
const WALL_VARIANTS := 4
## Inside: base enamel, low wainscot, ribs, padding, floor. Outside: skin, the bolted flange round each plate, stiffeners, belly.
## Trim: door and hatch frames inside / outside, door leaves and lids, window rings outside, the box the door wheel sits on.
const LOOK := {
	"hull":     {"base": "cream2", "low": "sage", "rib": "cream", "pad": "pad", "skin": "orange", "roof": "enamel", "flange": "enamel", "stiff": "orange2", "belly": "redlead", "floor": "tread",
		"trim_in": "ochre", "trim_out": "gunmetal", "leaf": "orange", "ring": "gunmetal", "box": "white2"},
	"hull_ti":  {"base": "bluegrey", "low": "dark", "rib": "white2", "pad": "pad3", "skin": "ti", "roof": "ti", "flange": "ti2", "stiff": "ti2", "belly": "ti2", "floor": "tread2",
		"trim_in": "ti2", "trim_out": "ti2", "leaf": "ti", "ring": "ti2", "box": "gunmetal"},
	"hull_syn": {"base": "dark", "low": "sage2", "rib": "ti2", "pad": "pad2", "skin": "ti2", "roof": "ti2", "flange": "ti", "stiff": "ti", "belly": "ti2", "floor": "tread2",
		"trim_in": "ti2", "trim_out": "ti", "leaf": "orange", "ring": "ti2", "box": "gunmetal"},
}
static var _meshes := {}
static var _shapes := {}

static func look(type: String) -> Dictionary:
	if type in ["window_ti", "door_ti", "hatch_ti"]: return LOOK.hull_ti
	return LOOK.get(type, LOOK.hull)
## The shape a plate type is built as: the titanium door and hatch open and close like the steel ones.
static func form(type: String) -> String:
	match type:
		"door_ti": return "door"
		"hatch_ti": return "hatch"
	return type
## Model ids of the moving parts of a door or hatch of this type.
static func leaf_id(type: String, side: int) -> String: return "door_leaf/%d%s" % [side, "/ti" if type == "door_ti" else ""]
static func lid_id(type: String) -> String: return "hatch_lid/ti" if type == "hatch_ti" else "hatch_lid"

static func has(id: String) -> bool: return _meshes.has(id)
## Ids a usual base needs, most common first, so they can be made ahead of time a few per frame.
static func usual() -> PackedStringArray:
	var out := PackedStringArray(["beam/in", "beam/out", "node", "leg", "foot", "deck", "ladder", "rungs", "frame", "moonpool", "torn/hull", "door_leaf/-1", "door_leaf/1", "hatch_lid", "wheel",
		"torn/hull_ti", "door_leaf/-1/ti", "door_leaf/1/ti", "hatch_lid/ti"])
	for t: String in ["hull", "window", "door", "hatch", "hull_ti", "window_ti", "hull_syn", "door_ti", "hatch_ti"]:
		for io: String in ["in", "out"]:
			for at: String in ["wall", "floor", "ceil"]:
				if (form(t) == "door" and at != "wall") or (form(t) == "hatch" and at == "wall"): continue
				var n: int = {"wall": 4, "floor": 3, "ceil": 2}[at] if t == "hull" or (io == "in" and t.begins_with("hull")) else 1
				if io == "out" and t == "hull": n = {"wall": 4, "floor": 2, "ceil": 1}[at]
				for v in n: out.append("%s/%s/%s/%d" % [t, io, at, v])
		if t.begins_with("window"): out.append_array(["glass/%s/wall" % t, "glass/%s/floor" % t])
	return out

static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id): return _meshes[id]
	var k := Kit.new(); var p := id.split("/")
	match p[0]:
		"deck": _deck(k, false)
		"ladder": _deck(k, true); _ladder(k, -0.5, -2.5 + H, 1.0)
		"rungs": _ladder(k, -0.5, -2.5 + H, -0.12)
		"frame": _frame(k)
		"moonpool": _moonpool(k)
		"torn": _torn(k, look(p[1]))
		"beam": _beam(k, "cream" if p[1] == "in" else "orange")
		"node": k.sphere(0.165, Vector3.ZERO, "orange", 12)
		"leg": k.cyl(0.075, 1.0, Vector3(0, 0.5, 0), "white2", Vector3.ZERO, 12, 0.0)
		"foot": k.cyl(0.34, 0.09, Vector3(0, 0.03, 0), "white2", Vector3.ZERO, 16, 0.02); k.cyl(0.13, 0.22, Vector3(0, 0.15, 0), "orange", Vector3.ZERO, 12, 0.02, 0.085)
		"glass": k.fan(_window_outline(p[1], p[2]), 0.0, load("res://build/window_glass.gd").material())
		"door_leaf": _door_leaf(k, float(p[1]), look("door_ti" if p.size() > 2 else "door"))
		"hatch_lid": _hatch_lid(k, look("hatch_ti" if p.size() > 1 else "hatch"))
		"wheel": _wheel(k)
		"ghost": _ghost(k, p[1], p[2])
		_: _side(k, p[0], p[1] == "in", p[2], int(p[3]) if p.size() > 3 else 0)
	_meshes[id] = k.mesh()
	return _meshes[id]

## Both sides in one mesh for the placement preview and the weld glow.
static func _ghost(k: Kit, type: String, at: String) -> void:
	if type in ["deck", "ladder", "frame", "moonpool"]:
		match type:
			"deck": _deck(k, false)
			"ladder": _deck(k, true); _ladder(k, -0.5, -2.5 + H, 1.0)
			"frame": _frame(k)
			"moonpool": _moonpool(k)
		return
	_side(k, type, false, at, 0)
	k.xf = Transform3D(Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD), Vector3.ZERO) if at == "floor" else Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3.ZERO)
	_side(k, type, false, "ceil" if at == "floor" else at, 0); k.xf = Transform3D.IDENTITY
	if form(type) == "door":
		for s: float in [-1.0, 1.0]: _door_leaf(k, s, look(type))
	elif form(type) == "hatch": _hatch_lid(k, look(type))

static func _side(k: Kit, type: String, inside: bool, at: String, v: int) -> void:
	var c := look(type)
	if at == "floor" and inside: _floor_in(k, type, c, v)
	elif at == "wall" and inside: _wall_in(k, type, c, v)
	elif inside: _ceil_in(k, type, c, v)
	else: _outside(k, type, c, at, v)

# ------------------------------------------------------------------------------------------------- inside
static func _ribs(k: Kit, mat: String, all_round := false) -> void:
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.065, 2.5, 0.07), Vector3(s * (S - 0.0325), 0, 0.07), mat, 0.012)
		k.studs(Kit.row(Vector2(s * (S - 0.03), -0.95), Vector2(s * (S - 0.03), 0.95), 5), 0.105, 0.012, "steel2")
		if all_round: k.box(Vector3(2.5, 0.065, 0.06), Vector3(0, s * (S - 0.0325), 0.065), mat, 0.012)

static func _wall_in(k: Kit, type: String, c: Dictionary, v: int) -> void:
	var opening := PackedVector2Array()
	match form(type):
		"window", "window_ti": opening = _window_outline(type, "wall")
		"door": opening = _door_outline()
	if opening.is_empty(): k.bx(-S, S, -S, S, 0.0, 0.05, c.base, 0.0)
	else: k.plate_hole(Vector2(-S, -S), Vector2(S, S), opening, 0.05, c.base)
	_ribs(k, c.rib)
	# services along the top: they line up from plate to plate
	k.cyl(0.021, 2.5, Vector3(0, 1.095, 0.095), "copper", Vector3(0, 0, 90), 8, 0.0); k.cyl(0.013, 2.5, Vector3(0, 1.145, 0.085), "cable", Vector3(0, 0, 90), 6, 0.0)
	for x: float in [-0.62, 0.62]: k.bx(x - 0.02, x + 0.02, 1.05, 1.17, 0.05, 0.122, "steel2", 0.008)
	if form(type) == "door": _door_dress(k, c, true); return
	k.bx(-1.185, 1.185, -1.18, -1.03, 0.05, 0.078, "rubber", 0.012)
	var low_top := -0.26 if opening.is_empty() else -0.72
	for x: float in [-1.17, 0.015]:
		k.bx(x, x + 1.155, -1.0, low_top, 0.05, 0.07, c.low, 0.01)
		k.studs(PackedVector2Array([Vector2(x + 0.05, -0.95), Vector2(x + 1.105, -0.95), Vector2(x + 0.05, low_top - 0.05), Vector2(x + 1.105, low_top - 0.05)]), 0.07, 0.011, "steel")
	if not opening.is_empty(): _window_frame(k, type, opening, true); return
	k.bx(-1.185, 1.185, -0.235, -0.185, 0.05, 0.08, "orange", 0.01)
	var cols := [-0.785, 0.0, 0.785]
	if v == 1: cols.erase(0.785)
	elif v == 2: cols = [0.785]
	elif v == 3: cols = [-0.785]
	for x: float in cols:
		for y: float in [0.115, 0.715]: k.slab(Kit.round_rect(0.755, 0.575, 0.06, Vector2(x, y), 3), 0.05, 0.088, c.pad, 0.022)
	match v:
		1: _notice_board(k)
		2: _service_panel(k)
		3: _stowage(k)

static func _notice_board(k: Kit) -> void:
	k.bx(0.41, 1.16, 0.10, 0.99, 0.05, 0.07, "pad2", 0.004)
	for e in [[0.41, 1.16, 0.10, 0.13], [0.41, 1.16, 0.96, 0.99], [0.41, 0.44, 0.10, 0.99], [1.13, 1.16, 0.10, 0.99]]: k.bx(e[0], e[1], e[2], e[3], 0.05, 0.082, "dark", 0.006)
	for e in [[0.60, 0.74, 0.22, 0.30, "paper", 3], [0.92, 0.78, 0.19, 0.25, "white", -4], [0.62, 0.36, 0.26, 0.18, "blue", -2], [0.95, 0.44, 0.24, 0.33, "paper", 2]]:
		k.box(Vector3(e[2], e[3], 0.003), Vector3(e[0], e[1], 0.0725), e[4], 0.0, Vector3(0, 0, e[5]))
		k.studs(PackedVector2Array([Vector2(e[0], e[1] + e[3] * 0.42)]), 0.074, 0.009, "red")
		for i in 3: k.box(Vector3(e[2] * 0.7, 0.008, 0.002), Vector3(e[0], e[1] + e[3] * (0.12 - i * 0.16), 0.0746), "dark", 0.0, Vector3(0, 0, e[5]))
	# first aid tin on the rail
	k.bx(0.50, 0.86, -0.17, 0.06, 0.05, 0.125, "white", 0.015); k.bx(0.665, 0.695, -0.125, 0.015, 0.12, 0.128, "red", 0.0); k.bx(0.61, 0.75, -0.07, -0.04, 0.12, 0.128, "red", 0.0)
	k.bx(0.92, 1.12, -0.17, 0.02, 0.05, 0.09, "orange", 0.01); k.text("DO NOT", Vector3(1.02, -0.045, 0.0915), 0.032, "white"); k.text("PROP OPEN", Vector3(1.02, -0.10, 0.0915), 0.032, "white")

static func _gauge(k: Kit, x: float, y: float, r: float, needle: float) -> void:
	k.cyl(r, 0.045, Vector3(x, y, 0.09), "black", Vector3(90, 0, 0), 18, 0.008); k.fan(Kit.circle(r * 0.86, 18, Vector2(x, y)), 0.1135, "paper")
	k.box(Vector3(r * 0.09, r * 0.95, 0.003), Vector3(x, y, 0.1155) + Vector3(-sin(needle), cos(needle), 0) * r * 0.28, "black", 0.0, Vector3(0, 0, rad_to_deg(needle)))
	for i in 7: var a := lerpf(-2.2, 2.2, i / 6.0); k.box(Vector3(0.004, r * 0.16, 0.002), Vector3(x - sin(a) * r * 0.70, y + cos(a) * r * 0.70, 0.1145), "red" if i == 6 else "black", 0.0, Vector3(0, 0, rad_to_deg(a)))

static func _service_panel(k: Kit) -> void:
	k.slab(Kit.round_rect(1.54, 1.15, 0.03, Vector2(-0.39, 0.42), 2), 0.05, 0.072, "white2", 0.008)
	k.studs(Kit.row(Vector2(-1.12, 0.96), Vector2(0.34, 0.96), 5), 0.072, 0.011, "steel2"); k.studs(Kit.row(Vector2(-1.12, -0.12), Vector2(0.34, -0.12), 5), 0.072, 0.011, "steel2")
	for i in 9: k.box(Vector3(0.52, 0.036, 0.008), Vector3(-0.80, 0.02 + i * 0.05, 0.079), "dark", 0.0, Vector3(-34, 0, 0))
	_gauge(k, -0.95, 0.72, 0.105, 0.7); _gauge(k, -0.69, 0.72, 0.105, -0.5); _gauge(k, -0.40, 0.72, 0.105, -1.4)
	for x: float in [-0.95, -0.69, -0.40]: k.bx(x - 0.07, x + 0.07, 0.555, 0.59, 0.07, 0.077, "black", 0.0)
	k.bx(-0.42, 0.28, 0.02, 0.44, 0.07, 0.078, "sage", 0.004)
	for i in 4:
		var x := -0.33 + i * 0.17
		k.cyl(0.024, 0.022, Vector3(x, 0.35, 0.088), "steel", Vector3(90, 0, 0), 10, 0.004); k.cyl(0.0165, 0.012, Vector3(x, 0.35, 0.101), "lamp_g" if i < 2 else ("lamp_a" if i == 2 else "lamp_off"), Vector3(90, 0, 0), 10, 0.004)
		k.box(Vector3(0.018, 0.06, 0.04), Vector3(x, 0.22, 0.095), "black", 0.004, Vector3(18 if i % 2 else -18, 0, 0)); k.bx(x - 0.05, x + 0.05, 0.10, 0.135, 0.077, 0.081, "paper", 0.0)
	k.ring(0.085, 0.013, Vector3(0.12, 0.72, 0.125), "red", Vector3(90, 0, 0), 18, 6); k.cyl(0.017, 0.07, Vector3(0.12, 0.72, 0.105), "brass", Vector3(90, 0, 0), 8, 0.003)
	for a: float in [0.0, 60.0, 120.0]: k.box(Vector3(0.165, 0.012, 0.008), Vector3(0.12, 0.72, 0.125), "red", 0.003, Vector3(0, 0, a))

static func _stowage(k: Kit) -> void:
	k.bx(-0.385, 1.175, -0.17, 1.02, 0.05, 0.06, c_dark(), 0.0)
	for y: float in [-0.165, 0.42]:
		k.bx(-0.385, 1.175, y, y + 0.022, 0.05, 0.175, "steel2", 0.005); k.cyl(0.009, 1.56, Vector3(0.395, y + 0.13, 0.168), "steel", Vector3(0, 0, 90), 6, 0.0)
		for x: float in [-0.375, 0.395, 1.165]: k.bx(x - 0.01, x + 0.01, y, y + 0.14, 0.05, 0.175, "steel2", 0.003)
	for e in [[-0.13, -0.045, 0.45, "canvas"], [0.18, 0.06, 0.40, "pad3"], [0.20, 0.545, 0.55, "orange"], [-0.17, 0.56, 0.16, "canvas"]]:
		k.capsule(0.062, e[2], Vector3(e[0], e[1] + (0.0 if e[1] > 0.4 else 0.0), 0.115), e[3], Vector3(0, 0, 90), 10)
		k.ring(0.062, 0.006, Vector3(e[0] - e[2] * 0.2, e[1], 0.115), "rubber", Vector3(0, 0, 90), 12, 5)
	k.bx(0.55, 0.80, -0.14, 0.12, 0.06, 0.165, "ochre", 0.014); k.bx(0.84, 1.12, -0.14, 0.05, 0.06, 0.16, "bluegrey", 0.014); k.bx(0.66, 1.10, 0.445, 0.66, 0.06, 0.165, "sage2", 0.014); k.bx(0.74, 1.02, 0.52, 0.60, 0.163, 0.168, "paper", 0.0)
static func c_dark() -> String: return "dark"

static func _floor_in(k: Kit, type: String, c: Dictionary, v: int) -> void:
	var opening := PackedVector2Array()
	match form(type):
		"window", "window_ti": opening = _window_outline(type, "floor")
		"hatch": opening = Kit.circle(HATCH_R, 32)
	for s: float in [-1.0, 1.0]:                               # angle-iron border, flush with the plates
		k.box(Vector3(0.045, 2.5, 0.07), Vector3(s * (S - 0.0225), 0, 0.035), "steel2", 0.005); k.box(Vector3(2.41, 0.045, 0.07), Vector3(0, s * (S - 0.0225), 0.035), "steel2", 0.005)
	if not opening.is_empty():
		k.plate_hole(Vector2(-1.2, -1.2), Vector2(1.2, 1.2), opening, H, c.floor)
		if form(type) == "hatch": k.sweep(opening, PackedVector2Array([Vector2(0, -0.0), Vector2(0, 0.088), Vector2(0.012, 0.1), Vector2(0.075, 0.1), Vector2(0.1, 0.07)]), "hazard")
		else: k.sweep(opening, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.07), Vector2(0.012, 0.078), Vector2(0.09, 0.078), Vector2(0.1, 0.07)]), "steel2")
		k.studs(PackedVector2Array([Vector2(-1.1, -1.1), Vector2(1.1, -1.1), Vector2(1.1, 1.1), Vector2(-1.1, 1.1)]), H, 0.012, "steel")
		return
	k.bx(-1.2, 1.2, -1.2, 1.2, 0.0, 0.035, "black", 0.0)
	if v == 1:                                                 # bilge grating down the middle
		k.bx(-0.36, 0.36, -1.2, 1.2, 0.035, 0.066, "grid", 0.0)
		for s: float in [-1.0, 1.0]:
			k.bx(minf(s * 0.40, s * 1.195), maxf(s * 0.40, s * 1.195), -1.195, 1.195, 0.035, H, c.floor, 0.006); k.bx(minf(s * 0.36, s * 0.395), maxf(s * 0.36, s * 0.395), -1.195, 1.195, 0.035, H, "ochre", 0.004)
		return
	for x: float in [-1.195, 0.006]:
		for y: float in [-1.195, 0.006]:
			k.bx(x, x + 1.189, y, y + 1.189, 0.035, H, c.floor, 0.007)
			k.studs(PackedVector2Array([Vector2(x + 0.06, y + 0.06), Vector2(x + 1.129, y + 0.06), Vector2(x + 1.129, y + 1.129), Vector2(x + 0.06, y + 1.129)]), H - 0.002, 0.012, "steel")
	if v == 2:
		k.slab(Kit.round_rect(1.55, 0.95, 0.07, Vector2(0.1, 0.05), 3), H - 0.01, H + 0.011, "mat", 0.006)
		for i in 9: k.bx(-0.60, 0.80, -0.345 + i * 0.098, -0.33 + i * 0.098, H + 0.01, H + 0.015, "rubber", 0.0)

static func _ceil_in(k: Kit, type: String, c: Dictionary, v: int) -> void:
	var opening := PackedVector2Array()
	match form(type):
		"window", "window_ti": opening = _window_outline(type, "floor")
		"hatch": opening = Kit.circle(HATCH_R, 32)
	if not opening.is_empty():
		k.plate_hole(Vector2(-S, -S), Vector2(S, S), opening, 0.05, c.base); _ribs(k, c.rib, true)
		if form(type) == "hatch": k.sweep(opening, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.10), Vector2(0.015, 0.115), Vector2(0.09, 0.115), Vector2(0.12, 0.05)]), "sage" if type == "hatch" else c.trim_in); k.studs(Kit.circle(HATCH_R + 0.055, 12), 0.115, 0.016, "steel")
		else: _window_frame(k, type, opening, true)
		return
	k.bx(-S, S, -S, S, 0.0, 0.05, c.base, 0.0); _ribs(k, c.rib, true)
	for s: float in [-1.0, 1.0]:
		for y: float in [-0.59, 0.59]: k.slab(Kit.round_rect(0.93, 1.13, 0.07, Vector2(s * 0.69, y), 3), 0.05, 0.086, c.pad, 0.022)
	k.bx(-0.175, 0.175, -S, S, 0.05, 0.062, "steel2", 0.0)     # cable tray
	for e in [[-0.17, 0.095], [0.155, 0.095]]: k.bx(e[0], e[0] + 0.015, -S, S, 0.05, e[1], "steel2", 0.0)
	for e in [[-0.11, 0.026, "copper"], [-0.045, 0.017, "cable"], [0.0, 0.017, "l_power"], [0.045, 0.014, "l_data"], [0.105, 0.03, "white2"]]: k.cyl(e[1], 2.5, Vector3(e[0], 0, 0.064 + e[1]), e[2], Vector3.ZERO, 7, 0.0)
	for y: float in [-0.625, 0.625]: k.bx(-0.175, 0.175, y - 0.018, y + 0.018, 0.09, 0.128, "steel2", 0.004)
	if v == 1:                                                 # round air duct with a grille
		k.cyl(0.13, 2.5, Vector3(-0.69, 0, 0.10), "white2", Vector3.ZERO, 14, 0.0)
		for y: float in [-0.9, 0.0, 0.9]: k.pipe_ring(0.142, 0.12, 0.05, Vector3(-0.69, y, 0.10), "steel2", Vector3.ZERO, 14)
		k.bx(-0.80, -0.58, 0.28, 0.60, 0.20, 0.24, "dark", 0.008)
		for i in 5: k.bx(-0.79, -0.59, 0.31 + i * 0.055, 0.335 + i * 0.055, 0.238, 0.246, "white2", 0.0)

# ------------------------------------------------------------------------------------------------- windows
static func _window_outline(type: String, at: String) -> PackedVector2Array:
	var c := Vector2(0, 0.10) if at == "wall" else Vector2.ZERO
	return Kit.circle(0.66, 36, c) if type == "window_ti" else Kit.round_rect(1.86, 1.36, 0.30, c, 7)

static func _window_frame(k: Kit, type: String, o: PackedVector2Array, inside: bool) -> void:
	var z := 0.05
	if type == "window_ti":
		k.sweep(o, PackedVector2Array([Vector2(-0.07, 0.0), Vector2(0.0, 0.13), Vector2(0.02, 0.145), Vector2(0.15, 0.145), Vector2(0.18, 0.12), Vector2(0.18, z)]), "ti2" if inside else "ti")
		var pts := PackedVector2Array(); var ring := Kit.grow(o, 0.085)
		for i in range(0, ring.size(), 3): pts.append(ring[i])
		k.studs(pts, 0.145, 0.026, "steel2")
		return
	k.sweep(o, PackedVector2Array([Vector2(-0.03, 0.0), Vector2(-0.03, 0.04), Vector2(0.0, 0.055)]), "rubber")
	if inside:
		k.sweep(o, PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.0, 0.095), Vector2(0.015, 0.11), Vector2(0.10, 0.11), Vector2(0.125, 0.09), Vector2(0.125, z)]), "sage")
	else:                                                      # outside: a heavy dark clamping ring that frames the lit room
		k.sweep(o, PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.0, 0.135), Vector2(0.02, 0.155), Vector2(0.15, 0.155), Vector2(0.185, 0.12), Vector2(0.185, z)]), "gunmetal")
		k.sweep(Kit.grow(o, 0.185), PackedVector2Array([Vector2(0.0, 0.07), Vector2(0.045, 0.07)]), "rubber")
	var pts2 := PackedVector2Array(); var r2 := Kit.grow(o, 0.058 if inside else 0.09)
	for i in r2.size():
		if i % 8 in [0, 4, 7]: pts2.append(r2[i])
	for i in 4: pts2.append(Vector2(lerpf(-0.45, 0.45, i / 3.0), r2[10].y)); pts2.append(Vector2(lerpf(-0.45, 0.45, i / 3.0), r2[26].y))
	k.studs(pts2, 0.11 if inside else 0.155, 0.017 if inside else 0.021, "steel2")

# ------------------------------------------------------------------------------------------------- doors and hatches
static func _door_outline() -> PackedVector2Array: return Kit.round_rect(DOOR_W, DOOR_H, 0.2, Vector2(0, DOOR_Y), 6)

static func _door_dress(k: Kit, c: Dictionary, inside: bool) -> void:
	var o := _door_outline(); var ti: bool = c.leaf == "ti"
	var deep := 0.11 if not ti else 0.135                      # titanium frames stand prouder, with more and bigger bolts
	k.sweep(o, PackedVector2Array([Vector2(0, 0.0), Vector2(0, deep - 0.015), Vector2(0.015, deep), Vector2(0.095, deep), Vector2(0.12, deep - 0.025), Vector2(0.12, 0.05)]), c.trim_in if inside else c.trim_out)
	var ring := Kit.grow(o, 0.055); var pts := PackedVector2Array()
	for i in ring.size():
		if i % 7 in [0, 3, 6] or (ti and i % 7 == 5): pts.append(ring[i])
	for i in 5: pts.append(Vector2(ring[0].x, lerpf(-0.85, 0.45, i / 4.0))); pts.append(Vector2(-ring[0].x, lerpf(-0.85, 0.45, i / 4.0)))
	k.studs(pts, deep, 0.015 if not ti else 0.019, "steel2")
	if ti: k.sweep(Kit.grow(o, 0.12), PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.0, 0.075), Vector2(0.03, 0.075)]), "orange")
	for s: float in [-1.0, 1.0]:
		var x := s * 0.915
		if inside:
			k.slab(Kit.round_rect(0.50, 1.10, 0.05, Vector2(x, 0.42), 3), 0.05, 0.088, c.pad, 0.022); k.bx(x - 0.25, x + 0.25, -1.0, -0.26, 0.05, 0.07, c.low, 0.01)
			k.bx(x - 0.255, x + 0.255, -1.18, -1.03, 0.05, 0.078, "rubber", 0.012); k.bx(x - 0.255, x + 0.255, -0.235, -0.185, 0.05, 0.08, "orange", 0.01)
		else:                                                  # posts either side carry the door's load into the flange; the wheel box breaks one
			for r: Vector2 in ([Vector2(-1.12, 1.12)] if s < 0.0 else [Vector2(-1.12, -0.42), Vector2(0.12, 1.12)]):
				k.bx(x - 0.026, x + 0.026, r.x, r.y, 0.05, 0.18, c.stiff, 0.008); k.bx(x - 0.075, x + 0.075, r.x, r.y, 0.18, 0.21, c.stiff, 0.012)
	# the control box the wheel sits on
	k.bx(0.69, 1.0, -0.36, 0.06, 0.05, 0.135, "sage2" if inside and not ti else c.box, 0.014)
	k.box(Vector3(0.9, 0.09, 0.03), Vector3(0, 0.985, 0.075), "black", 0.008); k.text("CLOSE BEHIND YOU" if inside else "CHECK PRESSURE FIRST", Vector3(0, 0.985, 0.0915), 0.052, "paper")

static func _door_leaf(k: Kit, side: float, c: Dictionary) -> void:       ## side -1 left, 1 right; both faces, 6 cm thick, slides into the wall
	var o := PackedVector2Array(); var full := Kit.grow(_door_outline(), 0.03)
	for p in full:
		if p.x * side >= 0.0: o.append(p)
	# keep counter-clockwise order starting at the seam
	var seam_lo := Vector2(0, DOOR_Y - DOOR_H * 0.5 - 0.03); var seam_hi := Vector2(0, DOOR_Y + DOOR_H * 0.5 + 0.03)
	if side > 0.0:
		var a := PackedVector2Array(); var b := PackedVector2Array()
		for p in o: (a if p.y > DOOR_Y else b).append(p)
		o = b; o.append_array(a); o.append(seam_hi); o.insert(0, seam_lo)
	else: o.append(seam_lo); o.insert(0, seam_hi)
	var port := Kit.circle(0.115, 20, Vector2(side * 0.26, 0.38))
	for f: float in [1.0, -1.0]:
		k.xf = Transform3D(Basis(Vector3(f, 0, 0), Vector3.UP, Vector3(0, 0, f)), Vector3.ZERO)
		var oo := o; var pp := port
		if f < 0.0: oo = _mirror(o); pp = _mirror(port)
		k.sweep(oo, PackedVector2Array([Vector2(-0.01, 0.03), Vector2(0, 0.02), Vector2(0, 0.0)]), c.leaf)
		# face: a sheet around the port, then the parts above and below it
		var x0 := minf(0.0, side * f * 0.53); var x1 := maxf(0.0, side * f * 0.53)
		_leaf_face(k, Kit.grow(oo, -0.01), pp, 0.03, x0, x1, c.leaf)
		k.sweep(pp, PackedVector2Array([Vector2(0, 0.0), Vector2(0, 0.036), Vector2(0.008, 0.041), Vector2(0.032, 0.041), Vector2(0.036, 0.03)]), "steel2")
		var cx := side * f * 0.26
		k.bx(cx - 0.19, cx + 0.19, -0.98, -0.60, 0.03, 0.036, "white2" if c.leaf != "ti" else "orange", 0.003); k.bx(cx - 0.21, cx + 0.21, -0.12, -0.04, 0.03, 0.038, "steel2", 0.005)
		if c.leaf == "ti":                                     # titanium leaves are machined: two raised bands and a row of bolts
			for y: float in [-0.36, 0.86]: k.bx(cx - 0.2, cx + 0.2, y - 0.035, y + 0.035, 0.03, 0.046, "ti2", 0.006)
			k.studs(Kit.row(Vector2(cx - 0.16, -0.36), Vector2(cx + 0.16, -0.36), 4), 0.046, 0.011, "steel2")
		k.bx(minf(0.0, side * f * 0.035), maxf(0.0, side * f * 0.035), DOOR_Y - 0.98, DOOR_Y + 0.98, 0.03, 0.035, "hazard", 0.0)
	k.xf = Transform3D.IDENTITY
	k.fan(port, 0.0, load("res://build/window_glass.gd").material())

static func _mirror(o: PackedVector2Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in range(o.size() - 1, -1, -1): r.append(Vector2(-o[i].x, o[i].y))
	return r
static func _leaf_face(k: Kit, o: PackedVector2Array, port: PackedVector2Array, z: float, x0: float, x1: float, mat: String) -> void:
	var y0 := 0.18; var y1 := 0.58; var up := PackedVector2Array(); var low := PackedVector2Array()
	for part in Geometry2D.intersect_polygons(o, PackedVector2Array([Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, 2), Vector2(x0, 2)])): up = part
	for part in Geometry2D.intersect_polygons(o, PackedVector2Array([Vector2(x0, -2), Vector2(x1, -2), Vector2(x1, y0), Vector2(x0, y0)])): low = part
	for part in [up, low]:
		if part.size() > 2: k.fan(part, z, mat)
	var a := x0; var b := x1                                    # the straight middle piece, trimmed to the bevel
	for p in o: a = maxf(a, -9.0 if p.x > x0 + 0.02 else p.x); b = minf(b, 9.0 if p.x < x1 - 0.02 else p.x)
	k.plate_hole(Vector2(a, y0), Vector2(b, y1), port, z, mat)

static func _hatch_lid(k: Kit, c: Dictionary) -> void:          ## closed position, centred on the hatch, z up
	var ti: bool = c.leaf == "ti"; var dogs := 8 if ti else 6
	k.lathe(PackedVector2Array([Vector2(0, -0.055), Vector2(0.40, -0.055), Vector2(0.47, -0.02), Vector2(0.545, -0.015), Vector2(0.555, 0.0), Vector2(0.60, 0.102), Vector2(0.60, 0.125), Vector2(0.585, 0.135), Vector2(0.44, 0.135), Vector2(0.38, 0.155), Vector2(0, 0.175)]), Vector3.ZERO, c.leaf, Vector3(90, 0, 0), 28)
	k.ring(0.50, 0.018, Vector3(0, 0, -0.012), "rubber", Vector3(90, 0, 0), 28, 6)
	if ti: k.ring(0.30, 0.03, Vector3(0, 0, 0.15), "orange", Vector3(90, 0, 0), 24, 6)
	for i in dogs: k.box(Vector3(0.09, 0.05, 0.045), Vector3(cos(TAU * i / dogs), sin(TAU * i / dogs), 0) * 0.52 + Vector3(0, 0, 0.145), "steel2", 0.008, Vector3(0, 0, 360.0 / dogs * i))
	for x: float in [-0.12, 0.12]: k.box(Vector3(0.06, 0.24, 0.035), Vector3(x, 0.60, 0.13), "steel2", 0.008)
	k.cyl(0.028, 0.42, Vector3(0, 0.70, 0.12), "steel", Vector3(0, 0, 90), 10, 0.005)
static func _wheel(k: Kit) -> void:
	k.ring(0.115, 0.013, Vector3(0, 0, 0.055), "red", Vector3(90, 0, 0), 22, 7); k.cyl(0.022, 0.07, Vector3(0, 0, 0.03), "steel", Vector3(90, 0, 0), 10, 0.004)
	for a: float in [0.0, 60.0, 120.0]: k.box(Vector3(0.225, 0.016, 0.011), Vector3(0, 0, 0.055), "red", 0.004, Vector3(0, 0, a))

# ------------------------------------------------------------------------------------------------- outside
static func _outside(k: Kit, type: String, c: Dictionary, at: String, v: int) -> void:
	var f := form(type); var opening := PackedVector2Array(); var skin: String = {"wall": c.skin, "floor": c.roof, "ceil": c.belly}[at]       # "ceil" outside = the belly seen from below
	match f:
		"window", "window_ti": opening = _window_outline(type, "wall" if at == "wall" else "floor")
		"door": opening = _door_outline()
		"hatch": opening = Kit.circle(HATCH_R, 32)
	if opening.is_empty(): k.bx(-S, S, -S, S, 0.0, 0.05, skin, 0.0)
	else: k.plate_hole(Vector2(-S, -S), Vector2(S, S), opening, 0.05, skin)
	var fl: String = c.belly if at == "ceil" else c.flange
	for s: float in [-1.0, 1.0]:                               # bolted flange all round: where two plates meet it makes one heavy seam
		k.box(Vector3(0.12, 2.5, 0.07), Vector3(s * (S - 0.06), 0, 0.085), fl, 0.016); k.box(Vector3(2.26, 0.12, 0.07), Vector3(0, s * (S - 0.06), 0.085), fl, 0.016)
		k.studs(Kit.row(Vector2(s * (S - 0.06), -1.06), Vector2(s * (S - 0.06), 1.06), 7), 0.12, 0.021, "steel2"); k.studs(Kit.row(Vector2(-0.88, s * (S - 0.06)), Vector2(0.88, s * (S - 0.06)), 6), 0.12, 0.021, "steel2")
	match f:
		"window", "window_ti": _window_frame(k, type, opening, false); return
		"door": _door_dress(k, c, false); return
		"hatch":
			k.sweep(opening, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.10), Vector2(0.015, 0.115), Vector2(0.09, 0.115), Vector2(0.12, 0.05)]), c.trim_out); k.studs(Kit.circle(HATCH_R + 0.055, 12), 0.115, 0.016, "steel")
			return
		"hull_ti":                                             # isogrid
			for i in 3: k.box(Vector3(2.3, 0.035, 0.05), Vector3(0, -0.6 + i * 0.6, 0.075), c.flange, 0.006)
			for i in 4:
				var y := -0.9 + i * 0.6
				for j in 4: k.box(Vector3(0.035, 0.83, 0.046), Vector3(-0.8625 + j * 0.575, y, 0.073), c.flange, 0.006, Vector3(0, 0, 43.5 if (i + j) % 2 else -43.5))
			return
		"hull_syn":                                            # syntactic foam blocks under titanium straps
			for i in 3: for j in 3: k.slab(Kit.round_rect(0.735, 0.735, 0.06, Vector2(-0.765 + i * 0.765, -0.765 + j * 0.765), 3), 0.05, 0.135, "foam", 0.025)
			for s: float in [-0.3825, 0.3825]: k.box(Vector3(2.3, 0.07, 0.03), Vector3(0, s, 0.140), c.flange, 0.006); k.studs(Kit.row(Vector2(-0.765, s), Vector2(0.765, s), 3), 0.155, 0.022, "steel2")
			return
	if at == "wall":
		# the sheet is two plates riveted along a lap seam; v 0 stays flat so a machine can sit on it
		k.bx(-1.13, 1.13, 0.30, 0.36, 0.05, 0.062, skin, 0.004); k.studs(Kit.row(Vector2(-1.06, 0.33), Vector2(1.06, 0.33), 18), 0.062, 0.0125, skin, 5)
		if v == 0: return
		for x: float in [-0.625, 0.625]:                       # T-bar stiffeners at a steady 1.25 m from plate to plate
			k.bx(x - 0.027, x + 0.027, -1.13, 1.13, 0.05, 0.185, c.stiff, 0.008); k.bx(x - 0.08, x + 0.08, -1.13, 1.13, 0.185, 0.22, c.stiff, 0.013)
			for y: float in [-1.075, 1.075]: k.box(Vector3(0.05, 0.11, 0.12), Vector3(x, y, 0.115), c.stiff, 0.01, Vector3(-40.0 * signf(y), 0, 0))
		match v:
			2:                                                 # sacrificial anodes and the diver's grab rail
				for x: float in [-0.25, 0.25]: k.box(Vector3(0.38, 0.11, 0.07), Vector3(x, -0.84, 0.105), "zinc", 0.022); k.box(Vector3(0.48, 0.03, 0.02), Vector3(x, -0.84, 0.065), "steel2", 0.004)
				k.tube(PackedVector3Array([Vector3(-0.42, -0.1, 0.05), Vector3(-0.42, -0.1, 0.17), Vector3(0.42, -0.1, 0.17), Vector3(0.42, -0.1, 0.05)]), 0.021, "ochre", 8, 0.06)
			3:
				k.bx(-0.5, 0.5, -0.28, 0.06, 0.05, 0.058, c.flange, 0.0); k.text("HAB 4", Vector3(0, -0.11, 0.0605), 0.2, "black")
				k.text("DIVER CALL", Vector3(0, -0.47, 0.0525), 0.075, "black"); k.cyl(0.07, 0.03, Vector3(0, -0.66, 0.065), "brass", Vector3(90, 0, 0), 14, 0.01)
	elif at == "floor":                                        # roof: tread strips and a lifting eye
		for x: float in [-0.55, 0.55]: k.bx(x - 0.33, x + 0.33, -1.1, 1.1, 0.05, 0.072, "tread2", 0.008)
		if v == 1: k.box(Vector3(0.24, 0.24, 0.03), Vector3(0, 0, 0.065), "steel2", 0.008); k.ring(0.075, 0.02, Vector3(0, 0, 0.145), "orange", Vector3(0, 0, 90), 16, 6)
	else:                                                      # belly: beams
		for x: float in [-0.42, 0.42]: k.box(Vector3(0.09, 2.3, 0.10), Vector3(x, 0, 0.10), skin, 0.012); k.box(Vector3(0.17, 2.3, 0.02), Vector3(x, 0, 0.155), skin, 0.006)

# ------------------------------------------------------------------------------------------------- open pieces, drawn once for both sides
static func _both(k: Kit, f: Callable) -> void:
	f.call(1.0); k.xf = Transform3D(Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD), Vector3.ZERO); f.call(-1.0); k.xf = Transform3D.IDENTITY

static func _frame(k: Kit) -> void:
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.11, 2.5, 0.15), Vector3(s * (S - 0.055), 0, 0), "ochre", 0.014); k.box(Vector3(2.28, 0.11, 0.15), Vector3(0, s * (S - 0.055), 0), "ochre", 0.014)
	for q in 4: k.box(Vector3(0.36, 0.07, 0.10), Vector3(1.02 * (1 if q < 2 else -1), 1.02 * (1 if q % 2 else -1), 0), "ochre", 0.01, Vector3(0, 0, -45 if (q < 2) == (q % 2 == 1) else 45))

static func _deck(k: Kit, hole: bool) -> void:
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.06, 2.5, 0.14), Vector3(s * (S - 0.03), 0, 0), "steel2", 0.008); k.box(Vector3(2.38, 0.06, 0.14), Vector3(0, s * (S - 0.03), 0), "steel2", 0.008)
	for y: float in [-0.62, 0.62]: k.box(Vector3(2.38, 0.05, 0.12), Vector3(0, y, -0.008), "steel2", 0.006)
	var r := LADDER_HOLE; var d := 1.19
	var parts: Array = [Rect2(-d, -d, d * 2, d * 2)]
	if hole: parts = [Rect2(-d, r.end.y, d * 2, d - r.end.y), Rect2(-d, -d, d * 2, r.position.y + d), Rect2(-d, r.position.y, r.position.x + d, r.size.y), Rect2(r.end.x, r.position.y, d - r.end.x, r.size.y)]
	for p: Rect2 in parts: k.bx(p.position.x, p.end.x, p.position.y, p.end.y, 0.035, 0.068, "grid", 0.0)
	if hole: k.sweep(Kit.round_rect(r.size.x, r.size.y, 0.05, r.get_center(), 2), PackedVector2Array([Vector2(0, -0.07), Vector2(0, 0.075), Vector2(0.05, 0.075), Vector2(0.05, -0.07), Vector2(0, -0.07)]), "hazard")

## Ladder on the -y edge of an opening. y = edge, z from `bottom` up to a grab hoop of height `hoop`.
static func _ladder(k: Kit, y: float, bottom: float, hoop: float) -> void:
	y += 0.09
	for x: float in [-0.22, 0.22]:
		if hoop > 0.0: k.tube(PackedVector3Array([Vector3(x, y, bottom), Vector3(x, y, hoop), Vector3(x, y - 0.32, hoop), Vector3(x, y - 0.32, 0.06)]), 0.021, "ochre", 8, 0.12)
		else: k.tube(PackedVector3Array([Vector3(x, y, bottom), Vector3(x, y, hoop)]), 0.021, "ochre", 8, 0.0)
	var z := -0.2
	while z > bottom + 0.1: k.cyl(0.016, 0.44, Vector3(0, y, z), "steel", Vector3(0, 0, 90), 7, 0.0); z -= 0.28

static func _moonpool(k: Kit) -> void:
	var o := Kit.round_rect(POOL, POOL, 0.32, Vector2.ZERO, 6)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.045, 2.5, 0.07), Vector3(s * (S - 0.0225), 0, 0.035), "steel2", 0.005); k.box(Vector3(2.41, 0.045, 0.07), Vector3(0, s * (S - 0.0225), 0.035), "steel2", 0.005)
	k.plate_hole(Vector2(-1.2, -1.2), Vector2(1.2, 1.2), o, H, "tread")
	k.sweep(o, PackedVector2Array([Vector2(0.0, 0.05), Vector2(-0.02, 0.075), Vector2(-0.005, 0.105), Vector2(0.03, 0.11), Vector2(0.05, 0.095), Vector2(0.055, 0.07)]), "rubber")
	k.sweep(Kit.grow(o, 0.055), PackedVector2Array([Vector2(0, 0.0735), Vector2(0.09, 0.0735)]), "hazard")
	k.sweep(o, PackedVector2Array([Vector2(0.0, -0.36), Vector2(0.0, 0.05)]), "cream")
	k.sweep(Kit.grow(o, -0.004), PackedVector2Array([Vector2(0, -0.16), Vector2(0, -0.10)]), "orange")
	_ladder(k, -POOL * 0.5, -1.55, 0.95)
	k.xf = Transform3D(Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD), Vector3.ZERO)                # underside
	k.plate_hole(Vector2(-S, -S), Vector2(S, S), o, 0.05, "redlead"); k.sweep(o, PackedVector2Array([Vector2(0.0, 0.34), Vector2(0.02, 0.37), Vector2(0.06, 0.37), Vector2(0.08, 0.34), Vector2(0.08, 0.05)]), "orange")
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.10, 2.5, 0.055), Vector3(s * (S - 0.05), 0, 0.075), "redlead", 0.012); k.box(Vector3(2.3, 0.10, 0.055), Vector3(0, s * (S - 0.05), 0.075), "redlead", 0.012)
	k.xf = Transform3D.IDENTITY

static func _torn(k: Kit, c: Dictionary) -> void:              ## petals bend towards +z, the way the sea went
	var rng := RandomNumberGenerator.new(); rng.seed = 11; var o := PackedVector2Array(); var n := 16
	for i in n: o.append(Vector2(cos(TAU * i / n), sin(TAU * i / n)) * rng.randf_range(0.78, 1.04))
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.10, 2.5, 0.16), Vector3(s * (S - 0.05), 0, 0), c.flange, 0.012); k.box(Vector3(2.3, 0.10, 0.16), Vector3(0, s * (S - 0.05), 0), c.flange, 0.012)
	k.plate_hole(Vector2(-S, -S), Vector2(S, S), o, 0.04, c.base); k.plate_hole(Vector2(-S, -S), Vector2(S, S), o, -0.04, c.skin, -1.0)
	var st := k._surf("steel2")
	for i in n:
		var a := o[i]; var b := o[(i + 1) % n]; var m := (a + b) * 0.5; var len := rng.randf_range(0.18, 0.46)
		var tip := Vector3(m.x, m.y, 0) * rng.randf_range(0.80, 1.0) + Vector3(0, 0, len)
		var va := Vector3(a.x, a.y, 0.03); var vb := Vector3(b.x, b.y, 0.03); var nn := (vb - va).cross(tip - va).normalized()
		k._tri(st, k.xf, va, vb, tip, nn, nn, nn)
		var off := nn * -0.012; k._tri(st, k.xf, va + off, vb + off, tip + off, -nn, -nn, -nn)
	k.sweep(o, PackedVector2Array([Vector2(0, -0.04), Vector2(0, 0.04)]), "steel2")

static func _beam(k: Kit, mat: String) -> void:               ## quarter round along z, filling the +x +y quadrant around a grid edge
	var s := k._surf(mat); var r := 0.135; var n := 5
	for i in n:
		var a0 := PI * 0.5 * i / n; var a1 := PI * 0.5 * (i + 1) / n
		var c0 := Vector3(cos(a0), sin(a0), 0); var c1 := Vector3(cos(a1), sin(a1), 0); var z := Vector3(0, 0, S)
		k._tri(s, k.xf, c0 * r - z, c1 * r - z, c1 * r + z, c0, c1, c1); k._tri(s, k.xf, c0 * r - z, c1 * r + z, c0 * r + z, c0, c1, c0)

# ------------------------------------------------------------------------------------------------- collision
static func shape(size: Vector3) -> BoxShape3D:
	if not _shapes.has(size): var b := BoxShape3D.new(); b.size = size; _shapes[size] = b
	return _shapes[size]
static func _around(r: Rect2) -> Array:                      ## boxes around a rectangular hole
	var t := H * 2.0; var out := []
	for q: Rect2 in [Rect2(-S, -S, S * 2, r.position.y + S), Rect2(-S, r.end.y, S * 2, S - r.end.y), Rect2(-S, r.position.y, r.position.x + S, r.size.y), Rect2(r.end.x, r.position.y, S - r.end.x, r.size.y)]:
		if q.size.x > 0.02 and q.size.y > 0.02: out.append([Vector3(q.size.x, q.size.y, t), Vector3(q.get_center().x, q.get_center().y, 0)])
	return out
## Collision boxes [size, centre] of the fixed part of a panel, in panel space.
static func boxes(type: String, torn: bool) -> Array:
	if torn: return _around(Rect2(-0.8, -0.8, 1.6, 1.6))
	match form(type):
		"door": return _around(Rect2(-DOOR_W * 0.5, DOOR_Y - DOOR_H * 0.5, DOOR_W, DOOR_H))
		"hatch": return _around(Rect2(-0.5, -0.5, 1.0, 1.0))
		"moonpool": return _around(Rect2(-POOL * 0.5, -POOL * 0.5, POOL, POOL))
		"ladder": return _around(LADDER_HOLE)
		"frame": return _around(Rect2(-S + 0.11, -S + H, 2.28, 2.32))
	return [[Vector3(S * 2, S * 2, H * 2.0), Vector3.ZERO]]
