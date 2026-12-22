class_name AssemblyView
extends Node3D
## An unfinished machine: its own bare chassis, the fitted parts sitting where they belong in it, empty seats as amber shapes of the part that
## goes in, a seam under the welder and the casing that slides shut while it is welded. At most seven meshes, no light.
## DeviceNode calls setup() once and refresh() on every change.
const GHOST := Color("e8a13a")
const TINT := {0: Color("58d07a"), 2: Color("e0503c")}         ## highlight states; anything else is the dim amber
const B := preload("res://art/devices/lib_b.gd")
## Seats per slot: [centre, euler degrees, longest edge in metres or a scale]. Positions match the finished models in art/devices.
const SEATS := {
	"turbine_small": [[Vector3(0, 2.0, 0.22), Vector3.ZERO, Vector3(3.55, 3.55, 2.2)], [Vector3(0, 2.0, -0.27), Vector3.ZERO, 0.6]],
	"turbine_large": [[Vector3(0, 3.82, 0.6), Vector3.ZERO, Vector3(8.6, 8.6, 3.2)], [Vector3(0, 3.82, -0.62), Vector3.ZERO, 0.8], [Vector3(0, 3.82, 0.05), Vector3.ZERO, 0.66]],
	"electrolyzer": [[Vector3(0, 1.25, 0.04), Vector3.ZERO, 0.42], [Vector3(0, 0.40, 0.12), Vector3.ZERO, 0.58]],
	"smelter": [[Vector3(0.58, 1.26, 0.45), Vector3.ZERO, 0.42], [Vector3(0.56, 0.32, 0.26), Vector3(0, 35, 0), 0.46]],
	"fabricator": [[Vector3(-0.45, 0.39, 0.1), Vector3(0, 90, 0), 0.6], [Vector3(-0.28, 1.45, 0.06), Vector3.ZERO, 0.46], [Vector3(0.66, 1.30, 0.34), Vector3.ZERO, 0.42]],
	"fabricator_mk2": [[Vector3(-0.36, 0.35, 0.14), Vector3(0, 90, 0), 0.6], [Vector3(-0.36, 1.12, 0.14), Vector3.ZERO, 0.62], [Vector3(0.66, 1.42, 0.34), Vector3.ZERO, 0.5], [Vector3(0.66, 0.90, 0.36), Vector3.ZERO, 0.52]],
	"battery_bank": [[Vector3(0, 0.425, 0.02), Vector3.ZERO, Vector3(2.65, 1.9, 1.9)], [Vector3(0, 1.065, 0.02), Vector3.ZERO, Vector3(2.65, 1.9, 1.9)], [Vector3(0, 1.585, 0.14), Vector3.ZERO, 0.44]],
	"reactor": [[Vector3(-0.66, 0.82, 0.62), Vector3(0, -35, 0), 0.62], [Vector3(0.66, 0.82, 0.62), Vector3(0, 35, 0), 0.62], [Vector3(0, 0.76, 0.98), Vector3(-20, 0, 0), 0.54], [Vector3(0, 1.20, 0.80), Vector3.ZERO, 0.6]],
	"thruster": [[Vector3(0, 0, 0.23), Vector3.ZERO, 0.36], [Vector3(0, 0, 0.55), Vector3.ZERO, 0.32], [Vector3(0, 0, 0.83), Vector3.ZERO, 0.66]],
	"thruster_large": [[Vector3(-0.25, 0, 0.42), Vector3.ZERO, 0.6], [Vector3(0.25, 0, 0.42), Vector3.ZERO, 0.6], [Vector3(0, 0, 0.95), Vector3.ZERO, 0.62], [Vector3(0, 0, 1.45), Vector3.ZERO, 1.35]],
	"ballast_tank": [[Vector3(0, -0.07, 0.72), Vector3(0, 90, 0), 0.62], [Vector3(0.1, 0.02, 1.55), Vector3(0, 90, 0), 0.64]],
	"helm": [[Vector3(0, 0.42, 0.1), Vector3.ZERO, 0.56], [Vector3(0, 1.14, -0.1), Vector3(-8, 0, 0), 0.62]],
}
## Where the casing waits before the welder pushes it shut.
const OPEN := {"turbine_small": Vector3(0, 0.55, 0), "turbine_large": Vector3(0, 1.0, 0), "electrolyzer": Vector3(0, 0.5, 0), "smelter": Vector3(0, 0.7, 0),
	"fabricator": Vector3(0, 0, 0.6), "fabricator_mk2": Vector3(0, 0, 0.8), "battery_bank": Vector3(0, 0, 0.5), "reactor": Vector3(0, 0.9, 0),
	"thruster": Vector3(0, 0, 0.7), "thruster_large": Vector3(0, 0, 1.1), "ballast_tank": Vector3(0, 0.8, 0), "helm": Vector3(0, 0.5, 0)}
var device: Device
var sockets: Array[MeshInstance3D] = []
var _seam: MeshInstance3D
var _casing: MeshInstance3D
var _shown: Array[String] = []                                  ## what each socket shows now, "" = ghost
var _lit := {}                                                  ## slot -> highlight state
static var _meshes := {}                                        ## "<def> <what>" -> mesh

func setup(d: Device) -> void:
	device = d; name = "Frame"
	_add(_mesh("frame"), true)
	_seam = _add(_mesh("seam"), false); _casing = _add(_mesh("casing"), true)
	var types := Assembly.slots(d.def_id)
	for i in types.size(): sockets.append(_add(null, true)); _shown.append("?")
	refresh()
func _add(mesh: Mesh, shadows: bool) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; add_child(m)
	if not shadows: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m
func _mesh(what: String) -> Mesh:
	var key := "%s %s" % [device.def_id, what]
	if not _meshes.has(key):
		var k := MeshKit.new()
		match what:
			"frame": call("_f_" + device.def_id, k)
			"casing": call("_c_" + device.def_id, k)
			"seam": _seams(k, device.def_id)
		_meshes[key] = k.mesh()
	return _meshes[key]

## Builds every chassis, part and big machine once, behind the loading cover: the first one placed would stop the game for a tenth of a second.
static func warm() -> void:
	if not _meshes.is_empty(): return
	_ghost(GHOST, false); for c: Color in TINT.values(): _ghost(c, true)
	for id: String in Registry.items: if Assembly.part_type(id) != "": PartArt.mesh(id)
	for id: String in Assembly.SPECS:
		var d := Device.new(); d.def_id = id; d.def = Registry.device(id); var v := AssemblyView.new(); v.device = d
		for what: String in ["frame", "seam", "casing"]: v._mesh(what)
		v.free(); Visuals.create(id).free()

## Cheap when nothing changed: the welder calls it every frame.
func refresh() -> void:
	var full := true
	for i in sockets.size():
		var id := device.fit[i]; full = full and id != ""
		if id == _shown[i]: continue
		_shown[i] = id; var m := sockets[i]; var show := id if id != "" else Assembly.standard(Assembly.slots(device.def_id)[i])
		m.mesh = PartArt.mesh(show); m.transform = seat(i, show); _paint(i)
	_seam.visible = full; _seam.transparency = 0.5 * (1.0 - device.weld)
	_casing.visible = full and device.weld > 0.0; _casing.position = (OPEN[device.def_id] as Vector3) * pow(1.0 - device.weld, 1.6)

## Where a part sits in a socket, in device space: its axle on the seat's, stretched or scaled to the room there is.
func seat(slot: int, show: String) -> Transform3D:
	var at: Array = SEATS[device.def_id][slot]; var scl: Vector3; var own := PartArt.size(show)
	if at[2] is Vector3:                                               # a fixed stretch of the standard part; a longer one is brought to the same reach
		var std := PartArt.size(Assembly.standard(Assembly.slots(device.def_id)[slot])); scl = (at[2] as Vector3) * (std[std.max_axis_index()] / own[own.max_axis_index()])
	else: scl = Vector3.ONE * (float(at[2]) / own[own.max_axis_index()] * (1.25 if Registry.item(show).get("heavy", false) else 1.0))
	var b := Basis.from_euler((at[1] as Vector3) * (PI / 180.0)) * Basis.from_scale(scl)
	return Transform3D(b, (at[0] as Vector3) - b * PartArt.hub(show))

## state: -1 none, 0 this part fits here, 2 wrong part. Shown on empty sockets only.
func highlight(slot: int, state: int) -> void:
	if slot < 0 or slot >= sockets.size() or int(_lit.get(slot, -1)) == state: return
	_lit[slot] = state; _paint(slot)
func _paint(slot: int) -> void:
	var m := sockets[slot]; var ghost := _shown[slot] == ""
	m.material_override = _ghost(TINT.get(int(_lit.get(slot, -1)), GHOST), _lit.get(slot, -1) in TINT) if ghost else null
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if ghost else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static var _mats := {}
static var _shader: Shader
static var _through: Shader
## A lamp-lit outline of the part: faint fill, bright edges, so the shape reads and the chassis shows through.
static func _ghost(c: Color, strong: bool) -> ShaderMaterial:
	var key := [c, strong]
	if not _mats.has(key):
		if _shader == null:
			_shader = Shader.new(); _shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
uniform vec3 tone : source_color;
uniform float fill;
uniform float rim;
void fragment() {
	float edge = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.6);
	ALBEDO = tone * (0.75 + edge * 0.7);
	ALPHA = clamp(fill + edge * rim, 0.0, 1.0);
}"""
		if _through == null:
			_through = Shader.new(); _through.code = _shader.code.replace("depth_draw_always", "depth_draw_never, depth_test_disabled")
		var x := ShaderMaterial.new(); x.shader = _through; x.render_priority = 1
		x.set_shader_parameter("tone", c); x.set_shader_parameter("fill", 0.07 if strong else 0.02); x.set_shader_parameter("rim", 0.3 if strong else 0.16)
		var m := ShaderMaterial.new(); m.shader = _shader; m.next_pass = x
		m.set_shader_parameter("tone", c); m.set_shader_parameter("fill", 0.34 if strong else 0.16); m.set_shader_parameter("rim", 0.7 if strong else 0.55)
		_mats[key] = m
	return _mats[key]

# ------------------------------------------------------------------------------------------------- shared steelwork
## Square bar from a to b.
static func _bar(k: MeshKit, a: Vector3, b: Vector3, w: float, mat: Variant = "steel") -> void:
	var d := b - a; var z := d.normalized(); var x := (Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).cross(z).normalized()
	var was := k.xf; k.xf = was * Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5)
	k.box(Vector3(w, w, d.length()), Vector3.ZERO, mat, w * 0.18); k.xf = was
## Open angle-iron box: twelve bars with a gusset bolt at every corner.
static func _cage(k: MeshKit, size: Vector3, at: Vector3, w: float, mat: Variant = "steel") -> void:
	var h := size * 0.5 - Vector3.ONE * w * 0.5
	for ax in 3:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for a: float in [-1.0, 1.0]: for b: float in [-1.0, 1.0]:
			var p := Vector3.ZERO; p[u] = h[u] * a; p[v] = h[v] * b; var q := p; p[ax] = -size[ax] * 0.5; q[ax] = size[ax] * 0.5
			_bar(k, at + p, at + q, w, mat)
	for a: float in [-1.0, 1.0]: for b: float in [-1.0, 1.0]:
		DevKit.bolt(k, w * 0.3, at + Vector3(h.x * a, h.y * b, size.z * 0.5), "brass")
## Circle of steel around Z.
static func _hoop(k: MeshKit, z: float, r: float, t: float, mat: Variant = "steel", x := 0.0, y := 0.0) -> void:
	k.ring(r, t, Vector3(x, y, z), mat, DevKit.UP, 40, 6)
## Hazard tape along the front of a base.
static func _tape(k: MeshKit, w: float, z: float, y := 0.03, h := 0.05) -> void: DevKit.hazard(k, Vector2(w, h), Vector3(0, y, z))
## The machine's connections, each on its own conduit so cables can be run before the casing exists.
static func _ports(k: MeshKit, id: String, stub: float) -> void:
	var def := Registry.device(id); DevKit.ports(k, def, stub)
	if def.mount != "floor": return
	for p: Dictionary in def.ports:
		var at: Vector3 = p.pos - (p.dir as Vector3) * (stub + 0.02)
		k.tube(PackedVector3Array([p.pos - (p.dir as Vector3) * 0.02, at, Vector3(at.x, 0.05, at.z)]), 0.016, "steel_dark", 8, 0.04)
## Little tag wired to the chassis: what is being built.
static func _tag(k: MeshKit, text: String, pos: Vector3, h := 0.04) -> void: DevKit.plate(k, text, pos, Vector3.ZERO, h, "paint_yellow", DevKit.INK)
## Drive shaft along Z with a coupling at each end.
static func _axle(k: MeshKit, x: float, y: float, z0: float, z1: float, r: float) -> void:
	k.cyl(r, z1 - z0, Vector3(x, y, (z0 + z1) * 0.5), "steel", DevKit.UP, 14, 0.0)
	for z: float in [z0 + r, z1 - r]: k.cyl(r * 1.9, r * 1.4, Vector3(x, y, z), "steel_dark", DevKit.UP, 18, r * 0.3)

# ------------------------------------------------------------------------------------------------- the seam
## Where the casing will be welded: ["c", centre, radius] a circle around Z, ["h", centre, radius] around Y, ["r", centre, size] a rectangle facing +Z.
const SEAMS := {
	"turbine_small": [["c", Vector3(0, 2.0, 0.30), 0.975]], "turbine_large": [["h", Vector3(0, 3.54, 0.0), 0.25], ["c", Vector3(0, 3.82, 0.36), 0.33]],
	"electrolyzer": [["r", Vector3(0, 0.88, -0.04), Vector2(0.94, 1.5)]], "smelter": [["h", Vector3(-0.15, 1.09, -0.02), 0.55]],
	"fabricator": [["r", Vector3(-0.0, 0.38, 0.37), Vector2(1.74, 0.62)]], "fabricator_mk2": [["c", Vector3(-0.36, 1.12, 0.41), 0.58], ["r", Vector3(0.66, 0.96, 0.40), Vector2(0.60, 1.72)]],
	"battery_bank": [["r", Vector3(0, 0.90, 0.31), Vector2(1.58, 1.66)]], "reactor": [["h", Vector3(0, 0.52, 0), 0.66], ["h", Vector3(0, 1.43, 0), 0.79]],
	"thruster": [["c", Vector3(0, 0, 0.54), 0.43]], "thruster_large": [["c", Vector3(0, 0, 1.04), 0.87]],
	"ballast_tank": [["c", Vector3(0, 0, 0.40), 0.43], ["c", Vector3(0, 0, 1.90), 0.43]], "helm": [["r", Vector3(0, 0.55, 0.11), Vector2(1.14, 0.9)]],
}
static func _seams(k: MeshKit, id: String) -> void:
	var glow := Mats.glow(GHOST, 2.0)
	for s: Array in SEAMS[id]:
		var c: Vector3 = s[1]
		match s[0]:
			"c": k.ring(s[2], 0.011, c, glow, DevKit.UP, 48, 5)
			"h": k.ring(s[2], 0.011, c, glow, Vector3.ZERO, 48, 5)
			"r":
				var h: Vector2 = s[2] * 0.5
				k.tube(PackedVector3Array([c + Vector3(-h.x, -h.y, 0), c + Vector3(h.x, -h.y, 0), c + Vector3(h.x, h.y, 0), c + Vector3(-h.x, h.y, 0), c + Vector3(-h.x, -h.y, 0)]), 0.009, glow, 6, 0.04)

# ------------------------------------------------------------------------------------------------- twelve chassis and casings
static func _f_turbine_small(k: MeshKit) -> void:
	var hub := Vector3(0, 2.0, 0.0)
	k.cyl(0.075, 0.66, Vector3(0, 0.68, 0), "steel_dark", Vector3.ZERO, 18, 0.0); k.cyl(0.125, 0.05, Vector3(0, 1.005, 0), "steel", Vector3.ZERO, 18, 0.008); k.cyl(0.12, 0.05, Vector3(0, 0.50, 0), "steel", Vector3.ZERO, 18, 0.008)
	for f: Vector3 in [Vector3(-0.74, 0, 0.40), Vector3(0.74, 0, 0.40), Vector3(-0.74, 0, -0.40), Vector3(0.74, 0, -0.40)]:
		k.tube(PackedVector3Array([Vector3(0, 0.90, 0) + f * 0.08, f * 0.92 + Vector3(0, 0.10, 0)]), 0.034, "paint_grey", 10, 0.0); k.tube(PackedVector3Array([Vector3(0, 0.46, 0) + f * 0.12, f * 0.60 + Vector3(0, 0.36, 0)]), 0.020, "steel", 8, 0.0)
		k.cyl(0.155, 0.045, f + Vector3(0, 0.022, 0), "concrete", Vector3.ZERO, 16, 0.012, 0.135); k.cyl(0.05, 0.08, f * 0.96 + Vector3(0, 0.08, 0), "steel", Vector3.ZERO, 12, 0.006)
		k.pipe_ring(0.14, 0.11, 0.008, f + Vector3(0, 0.049, 0), "hazard")
	# the head: a fork up to the motor seat
	k.box(Vector3(0.40, 0.10, 0.34), Vector3(0, 1.055, -0.08), "steel_dark", 0.02)
	for x: float in [-0.14, 0.14]: _bar(k, Vector3(x, 1.08, -0.08), Vector3(x * 0.8, 1.74, -0.27), 0.055, "paint_orange")
	_bar(k, Vector3(0, 1.08, 0.06), Vector3(0, 1.72, -0.16), 0.035)
	k.box(Vector3(0.30, 0.04, 0.34), Vector3(0, 1.755, -0.27), "steel_dark", 0.008)
	for x: float in [-0.12, 0.12]: for z: float in [-0.40, -0.14]: DevKit.bolt(k, 0.016, Vector3(x, 1.778, z), "brass")
	_axle(k, 0, 2.0, 0.02, 0.18, 0.035)
	# the duct as bare ribs, with the three stays that will carry the pod
	for z: float in [0.10, 0.36]: _hoop(k, z, 0.955, 0.016, "steel", 0, 2.0)
	for i in 12: var a := TAU * (i + 0.5) / 12.0; var d := Vector3(cos(a), sin(a), 0) * 0.955; _bar(k, hub + d + Vector3(0, 0, 0.10), hub + d + Vector3(0, 0, 0.36), 0.022)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2; var d := Vector3(cos(a), sin(a), 0)
		_bar(k, hub + d * 0.21 + Vector3(0, 0, -0.04), hub + d * 0.95 + Vector3(0, 0, 0.11), 0.04, "paint_grey")
	_hoop(k, -0.04, 0.215, 0.014, "steel", 0, 2.0)
	_tag(k, "TURBINE 1600 W", Vector3(0, 0.72, 0.085))
static func _c_turbine_small(k: MeshKit) -> void:
	var hub := Vector3(0, 2.0, 0.08); var o := 0.975
	k.lathe(PackedVector2Array([Vector2(o - 0.055, -0.20), Vector2(o - 0.012, -0.215), Vector2(o, -0.18), Vector2(o - 0.03, 0.0), Vector2(o - 0.008, 0.17), Vector2(o, 0.20), Vector2(o - 0.02, 0.225), Vector2(o - 0.055, 0.21), Vector2(o - 0.085, 0.0), Vector2(o - 0.055, -0.20)]), hub + Vector3(0, 0, 0.20), "paint_yellow", DevKit.UP, 40, true)
	k.lathe(PackedVector2Array([Vector2(0, -0.64), Vector2(0.09, -0.61), Vector2(0.165, -0.50), Vector2(0.21, -0.36), Vector2(0.215, -0.04), Vector2(0.17, -0.03)]), hub, "paint_white", DevKit.UP, 24, true)

static func _f_turbine_large(k: MeshKit) -> void:
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.16, 0.18, 1.70), Vector3(sx * 0.92, 0.17, 0), "paint_dark", 0.02)
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(sx * 0.92, 0, sz * 0.72)
			k.cyl(0.15, 0.40, p + Vector3(0, 0.20, 0), "steel_dark", Vector3.ZERO, 18, 0.012); k.cyl(0.20, 0.05, p + Vector3(0, 0.025, 0), "concrete", Vector3.ZERO, 18, 0.01)
			k.tube(PackedVector3Array([p + Vector3(-sx * 0.05, 0.28, 0), Vector3(sx * 0.14, 1.75, sz * 0.10)]), 0.055, "paint_grey", 12, 0.0)
	for sz: float in [-1.0, 1.0]: k.box(Vector3(1.70, 0.16, 0.14), Vector3(0, 0.17, sz * 0.72), "paint_dark", 0.02); DevKit.hazard(k, Vector2(1.6, 0.09), Vector3(0, 0.17, 0.793))
	k.lathe(PackedVector2Array([Vector2(0.30, 0.10), Vector2(0.30, 0.16), Vector2(0.235, 0.19), Vector2(0.225, 1.85), Vector2(0.27, 1.86), Vector2(0.27, 1.94), Vector2(0.205, 1.95), Vector2(0.18, 3.36), Vector2(0.25, 3.40), Vector2(0.25, 3.50), Vector2(0, 3.50)]), Vector3.ZERO, "paint_grey", Vector3.ZERO, 28)
	for y: float in [1.90, 3.44]: for i in 12: var a := TAU * i / 12.0; k.cyl(0.02, 0.13, Vector3(cos(a) * 0.248, y, sin(a) * 0.248), "brass", Vector3.ZERO, 6, 0.0)
	for s: float in [-1.0, 1.0]: k.tube(PackedVector3Array([Vector3(s * 0.13, 0.35, -0.38), Vector3(s * 0.13, 3.38, -0.34)]), 0.014, "steel", 7, 0.0)
	for i in 11: k.cyl(0.010, 0.26, Vector3(0, 0.55 + i * 0.27, -0.377 + i * 0.0036), "steel", Vector3(0, 0, 90), 6, 0.0)
	# nacelle floor and ribs, open to the sea
	k.cyl(0.235, 0.09, Vector3(0, 3.53, 0), "steel", Vector3.ZERO, 24, 0.012)
	k.box(Vector3(0.50, 0.06, 1.30), Vector3(0, 3.55, -0.27), "steel_dark", 0.012)
	for x: float in [-0.23, 0.23]: _bar(k, Vector3(x, 3.59, -0.90), Vector3(x, 3.59, 0.36), 0.05, "paint_orange")
	for z: float in [-0.95, -0.28, 0.36]:
		var arc := PackedVector3Array()
		for i in 13: var a := PI * i / 12.0; arc.append(Vector3(cos(a) * 0.33, 3.82 + sin(a) * 0.33, z))
		k.tube(arc, 0.018, "steel", 6, 0.0)
		for x: float in [-0.33, 0.33]: _bar(k, Vector3(x, 3.82, z), Vector3(x * 0.72, 3.56, z), 0.03)
	_bar(k, Vector3(0, 4.15, -0.95), Vector3(0, 4.15, 0.36), 0.03)
	_axle(k, 0, 3.82, -0.3, 0.5, 0.06)
	_tag(k, "TIDAL 7000 W", Vector3(0, 1.3, 0.25), 0.07)
static func _c_turbine_large(k: MeshKit) -> void:
	var hub := Vector3(0, 3.82, 0.42)
	k.lathe(PackedVector2Array([Vector2(0, -1.45), Vector2(0.12, -1.43), Vector2(0.27, -1.32), Vector2(0.36, -1.1), Vector2(0.38, -0.60), Vector2(0.38, -0.08), Vector2(0.30, -0.06)]), hub, "paint_white", DevKit.UP, 32, true)
	k.lathe(PackedVector2Array([Vector2(0.383, -0.60), Vector2(0.383, -0.44)]), hub, "paint_orange", DevKit.UP, 32)

static func _f_electrolyzer(k: MeshKit) -> void:
	DevKit.skid(k, 1.0, 0.7, 0.1, "steel_dark"); _tape(k, 0.9, 0.352, 0.05, 0.06)
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.31, -0.1]: _bar(k, Vector3(x, 0.09, z), Vector3(x, 1.66, z), 0.045)
		_bar(k, Vector3(x, 1.63, -0.31), Vector3(x, 1.63, -0.1), 0.045)
	for y: float in [0.72, 1.63]: _bar(k, Vector3(-0.45, y, -0.31), Vector3(0.45, y, -0.31), 0.045, "paint_orange" if y > 1.0 else "steel")
	_bar(k, Vector3(-0.45, 0.11, -0.31), Vector3(0.45, 1.6, -0.31), 0.025)
	for s: float in [-1.0, 1.0]:                                             # cell stack end plates and tie rods, waiting for their pump
		k.box(Vector3(0.05, 0.5, 0.46), Vector3(0.4 * s, 0.375, 0.1), "paint_teal", 0.012)
		for y: float in [0.18, 0.57]: DevKit.bolt_frame(k, Vector2(0.40, 0.42), 2, 2, Vector3(0.427 * s, 0.375, 0.1), Vector3(0, 90 * s, 0), 0.02, "brass")
		var c := Vector3(0.335 * s, 0, 0.16)
		for y: float in [0.73, 1.42]: k.cyl(0.1, 0.035, c + Vector3(0, y, 0), "steel", Vector3.ZERO, 20, 0.006)
		for i in 3: var a := TAU * i / 3.0 + 0.5; k.cyl(0.01, 0.69, c + Vector3(cos(a) * 0.082, 1.075, sin(a) * 0.082), "steel_dark", Vector3.ZERO, 6, 0.0)
		k.cyl(0.05, 0.12, c + Vector3(0, 0.66, 0), "steel", Vector3.ZERO, 12, 0.0)
		_bar(k, Vector3(0.335 * s, 0.71, 0.1), Vector3(0.45 * s, 0.71, -0.1), 0.03)
	for y: float in [0.16, 0.59]: k.cyl(0.013, 0.82, Vector3(0, y, -0.09), "steel", Vector3(0, 0, 90), 8, 0.0)
	k.box(Vector3(0.5, 0.025, 0.3), Vector3(0, 0.14, 0.1), "steel_dark", 0.004)
	for x: float in [-0.19, 0.19]: _bar(k, Vector3(x, 1.02, -0.31), Vector3(x, 1.02, 0.02), 0.03)
	k.box(Vector3(0.42, 0.03, 0.08), Vector3(0, 1.055, 0.02), "steel_dark", 0.004)
	_ports(k, "electrolyzer", 0.05)
	_tag(k, "ELECTROLYSER", Vector3(0, 1.60, -0.28), 0.045)
static func _c_electrolyzer(k: MeshKit) -> void:
	k.box(Vector3(0.96, 1.52, 0.12), Vector3(0, 0.88, -0.28), "paint_white", 0.025); k.box(Vector3(1.0, 0.05, 0.3), Vector3(0, 1.665, -0.19), "paint_orange", 0.012)
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.04, 1.5, 0.22), Vector3(0.47 * s, 0.88, -0.16), "paint_white", 0.012)

static func _f_smelter(k: MeshKit) -> void:
	var c := Vector3(-0.15, 0, -0.02)
	k.box(Vector3(1.56, 0.07, 1.14), Vector3(0, 0.035, 0), "steel_dark", 0.01); _tape(k, 1.52, 0.571, 0.037)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.07, 0.66, 0.34), c + Vector3(s * 0.585, 0.40, 0), "paint_orange", 0.012); k.cyl(0.11, 0.10, c + Vector3(s * 0.60, 0.74, 0), "steel", Vector3(0, 0, 90), 20, 0.010)
	k.lathe(PackedVector2Array([Vector2(0, 0.24), Vector2(0.30, 0.24), Vector2(0.44, 0.31), Vector2(0.515, 0.44), Vector2(0.53, 0.60), Vector2(0.53, 1.06), Vector2(0.50, 1.075), Vector2(0.45, 1.075), Vector2(0.43, 0.62), Vector2(0.28, 0.40), Vector2(0, 0.40)]), c, "paint_grey", Vector3.ZERO, 36)
	k.pipe_ring(0.47, 0.40, 0.04, c + Vector3(0, 0.90, 0), "insulation", Vector3.ZERO, 32)                  # half the brick lining
	for y: float in [0.62, 0.86]: k.pipe_ring(0.555, 0.52, 0.055, c + Vector3(0, y, 0), "rust", Vector3.ZERO, 36)
	k.box(Vector3(0.14, 1.88, 0.14), c + Vector3(-0.36, 1.0, -0.47), "paint_orange", 0.014); k.box(Vector3(0.20, 0.16, 0.20), c + Vector3(-0.36, 1.90, -0.47), "steel_dark", 0.012)
	_bar(k, c + Vector3(-0.36, 1.88, -0.47), c + Vector3(0.0, 1.88, -0.1), 0.07, "paint_orange")
	# control post and the pump shelf
	k.box(Vector3(0.07, 1.04, 0.07), Vector3(0.66, 0.56, 0.38), "steel_dark", 0.006)
	k.box(Vector3(0.40, 0.035, 0.12), Vector3(0.58, 1.09, 0.41), "steel", 0.006); for x: float in [0.39, 0.77]: _bar(k, Vector3(x, 1.09, 0.38), Vector3(x, 1.44, 0.38), 0.03)
	_bar(k, Vector3(0.39, 1.44, 0.38), Vector3(0.77, 1.44, 0.38), 0.03)
	k.box(Vector3(0.36, 0.05, 0.36), Vector3(0.56, 0.095, 0.26), "steel", 0.008, Vector3(0, 35, 0))
	k.tube(PackedVector3Array([Vector3(0.56, 0.44, 0.24), Vector3(0.52, 0.62, 0.2), Vector3(0.34, 0.66, 0.16)]), 0.026, "copper", 10, 0.08)
	_ports(k, "smelter", 0.05)
	_tag(k, "ARC SMELTER", c + Vector3(0, 0.74, 0.56), 0.05)
static func _c_smelter(k: MeshKit) -> void:
	var c := Vector3(-0.15, 0, -0.02)
	k.lathe(PackedVector2Array([Vector2(0.545, 1.09), Vector2(0.55, 1.15), Vector2(0.50, 1.22), Vector2(0.34, 1.29), Vector2(0, 1.32)]), c, "steel_dark", Vector3.ZERO, 36, true)
	for i in 3: var a := TAU * i / 3.0; var p := c + Vector3(sin(a) * 0.19, 0, cos(a) * 0.19); k.cyl(0.088, 0.085, p + Vector3(0, 1.315, 0), "ceramic", Vector3.ZERO, 18, 0.010); k.cyl(0.052, 0.42, p + Vector3(0, 1.55, 0), "graphite", Vector3.ZERO, 16, 0.006)

static func _f_fabricator(k: MeshKit) -> void:
	DevKit.feet(k, 1.72, 0.80, 0.07, 0.045)
	_cage(k, Vector3(1.74, 0.62, 0.76), Vector3(0, 0.38, -0.02), 0.05, "paint_grey"); _tape(k, 1.74, 0.362, 0.095, 0.045)
	k.box(Vector3(1.80, 0.06, 0.60), Vector3(0, 0.72, -0.12), "steel_dark", 0.012)
	k.box(Vector3(1.02, 0.07, 0.40), Vector3(-0.28, 0.785, -0.02), "steel", 0.006); for i in 4: k.box(Vector3(1.021, 0.012, 0.016), Vector3(-0.28, 0.8175, -0.16 + i * 0.09), "black", 0.0)
	for x: float in [-0.84, 0.28]: k.box(Vector3(0.11, 0.90, 0.20), Vector3(x, 1.20, -0.2), "paint_green", 0.018)
	for y: float in [1.64, 1.26]: _bar(k, Vector3(-0.90, y, -0.14), Vector3(0.34, y, -0.14), 0.06, "paint_orange" if y > 1.5 else "steel")
	for z: float in [-0.14, 0.10]: k.cyl(0.02, 1.12, Vector3(-0.28, 1.26, z), "steel", Vector3(0, 0, 90), 12, 0.0)
	for x: float in [-0.84, 0.28]: _bar(k, Vector3(x, 1.26, -0.2), Vector3(x, 1.26, 0.12), 0.045)
	k.box(Vector3(0.44, 0.025, 0.24), Vector3(-0.28, 1.295, 0.04), "steel_dark", 0.004)                     # the gearbox rides here
	k.box(Vector3(0.40, 0.30, 0.30), Vector3(0.66, 0.90, 0.02), "paint_green", 0.014); _cage(k, Vector3(0.40, 0.60, 0.42), Vector3(0.66, 1.30, 0.15), 0.03)
	k.box(Vector3(0.38, 0.55, 0.02), Vector3(0.66, 1.30, -0.04), "paint_dark", 0.004)
	k.box(Vector3(0.62, 0.035, 0.34), Vector3(-0.45, 0.155, 0.08), "steel_dark", 0.006)                     # motor bed
	k.tube(PackedVector3Array([Vector3(-0.18, 0.40, 0.14), Vector3(-0.05, 0.55, 0.0), Vector3(-0.04, 0.95, -0.24), Vector3(-0.1, 1.45, -0.18)]), 0.018, "rubber", 8, 0.12)
	_ports(k, "fabricator", 0.05)
	_tag(k, "FABRICATOR", Vector3(-0.56, 1.64, -0.1), 0.055)
static func _c_fabricator(k: MeshKit) -> void:
	for i in 3: k.box(Vector3(0.50, 0.155, 0.02), Vector3(-0.55, 0.19 + i * 0.175, 0.37), "paint_white", 0.006); DevKit.handle(k, 0.20, Vector3(-0.55, 0.20 + i * 0.175, 0.38), Vector3.ZERO, "steel", 0.007, 0.03)
	DevKit.cover(k, Vector2(0.56, 0.54), Vector3(0.02, 0.38, 0.362), Vector3.ZERO, "paint_green", 3, 4); DevKit.cover(k, Vector2(0.50, 0.54), Vector3(0.58, 0.38, 0.362), Vector3.ZERO, "paint_green", 3, 4)
	k.box(Vector3(1.30, 0.20, 0.10), Vector3(-0.28, 1.67, 0.22), "paint_white", 0.022); k.box(Vector3(1.24, 0.03, 0.012), Vector3(-0.28, 1.595, 0.272), "paint_orange", 0.0)

static func _f_fabricator_mk2(k: MeshKit) -> void:
	var c := Vector3(-0.36, 1.12, 0)
	k.box(Vector3(1.96, 0.10, 0.90), Vector3(0, 0.05, 0), "steel_dark", 0.012); _tape(k, 1.92, 0.451, 0.05)
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.10, 0.56, 0.60), c + Vector3(s * 0.46, -0.75, 0), "paint_teal", 0.014); _bar(k, c + Vector3(s * 0.46, -0.50, 0), c + Vector3(s * 0.52, -0.1, -0.1), 0.06, "paint_teal")
	k.lathe(PackedVector2Array([Vector2(0.0, -0.40), Vector2(0.30, -0.39), Vector2(0.44, -0.34), Vector2(0.515, -0.24), Vector2(0.52, -0.16)]), c, "paint_grey", DevKit.UP, 36, true)
	for z: float in [-0.16, 0.12, 0.40]: _hoop(k, z, 0.53, 0.018, "steel" if z < 0.3 else "paint_orange", c.x, c.y)
	for i in 6: var a := TAU * i / 6.0 + PI / 6; var d := Vector3(cos(a), sin(a), 0) * 0.53; _bar(k, c + d + Vector3(0, 0, -0.16), c + d + Vector3(0, 0, 0.40), 0.028)
	_bar(k, c + Vector3(-0.51, -0.14, 0.12), c + Vector3(0.51, -0.14, 0.12), 0.045, "steel_dark"); k.box(Vector3(0.34, 0.04, 0.36), c + Vector3(0, -0.21, 0.12), "steel_dark", 0.006)
	k.box(Vector3(0.62, 0.035, 0.34), Vector3(-0.36, 0.115, 0.14), "steel_dark", 0.006)
	_cage(k, Vector3(0.62, 1.76, 0.76), Vector3(0.66, 0.98, 0.0), 0.045)
	for y: float in [0.72, 1.22, 1.68]: _bar(k, Vector3(0.38, y, 0.26), Vector3(0.94, y, 0.26), 0.03, "steel_dark")
	k.box(Vector3(0.56, 1.66, 0.02), Vector3(0.66, 0.98, -0.34), "paint_dark", 0.004)
	for i in 2: k.capsule(0.065, 0.46, Vector3(-0.91, 0.40, -0.26 + i * 0.17), "paint_orange" if i else "paint_yellow", Vector3.ZERO, 16)
	_ports(k, "fabricator_mk2", 0.05)
	_tag(k, "PRECISION CELL", Vector3(0.66, 1.80, 0.39), 0.045)
static func _c_fabricator_mk2(k: MeshKit) -> void:
	var c := Vector3(-0.36, 1.12, 0)
	k.lathe(PackedVector2Array([Vector2(0.54, -0.14), Vector2(0.54, 0.36), Vector2(0.60, 0.36), Vector2(0.605, 0.41), Vector2(0.575, 0.45), Vector2(0.40, 0.47)]), c, "paint_white", DevKit.UP, 40)
	k.pipe_ring(0.575, 0.41, 0.05, c + Vector3(0, 0, 0.465), "paint_orange", DevKit.UP, 40); k.cyl(0.41, 0.02, c + Vector3(0, 0, 0.47), "glass_dark", DevKit.UP, 32, 0.0)
	DevKit.bolt_circle(k, 0.49, 16, c + Vector3(0, 0, 0.49), Vector3.ZERO, 0.014, "steel")
	k.box(Vector3(0.56, 0.62, 0.02), Vector3(0.66, 0.44, 0.40), "paint_green", 0.004); k.box(Vector3(0.62, 0.05, 0.80), Vector3(0.66, 1.86, 0.0), "paint_orange", 0.01)

static func _f_battery_bank(k: MeshKit) -> void:
	DevKit.skid(k, 1.60, 0.66, 0.09); _tape(k, 1.5, 0.335, 0.045, 0.045)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]: k.box(Vector3(0.055, 1.66, 0.055), Vector3(sx * 0.772, 0.90, sz * 0.27), "steel", 0.008)
		for y: float in [0.45, 1.09, 1.73]: _bar(k, Vector3(sx * 0.772, y, -0.27), Vector3(sx * 0.772, y, 0.27), 0.03)
		DevKit.eye(k, Vector3(sx * 0.70, 1.755, 0.0), Vector3(-90, 0, 0), 0.026)
	for y: float in [0.12, 0.76]:
		k.box(Vector3(1.54, 0.04, 0.60), Vector3(0, y, 0), "steel_dark", 0.006); k.box(Vector3(1.50, 0.05, 0.014), Vector3(0, y + 0.01, 0.306), "paint_white", 0.004)
		for x: float in [-0.71, 0.71]: k.cyl(0.02, 0.08, Vector3(x, y + 0.06, 0.18), "brass", Vector3.ZERO, 10, 0.004)
	for y: float in [1.40, 1.76]:
		for z: float in [-0.27, 0.27]: _bar(k, Vector3(-0.77, y, z), Vector3(0.77, y, z), 0.045, "paint_orange" if y > 1.5 else "steel")
	k.box(Vector3(0.56, 0.025, 0.24), Vector3(0, 1.41, 0.12), "steel_dark", 0.004)
	k.box(Vector3(0.032, 1.3, 0.012), Vector3(0.71, 0.80, -0.24), "copper", 0.0); k.box(Vector3(0.032, 1.3, 0.012), Vector3(-0.71, 0.80, -0.24), "copper", 0.0)
	_bar(k, Vector3(-0.75, 0.15, -0.27), Vector3(0.75, 1.36, -0.27), 0.025); _bar(k, Vector3(0.75, 0.15, -0.27), Vector3(-0.75, 1.36, -0.27), 0.025)
	_ports(k, "battery_bank", 0.06)
	_tag(k, "BATTERY BANK 8 kWh", Vector3(-0.46, 1.76, 0.30), 0.04)
static func _c_battery_bank(k: MeshKit) -> void:
	k.box(Vector3(1.60, 0.34, 0.02), Vector3(0, 1.58, 0.31), "paint_white", 0.008); k.box(Vector3(1.48, 0.25, 0.012), Vector3(0, 1.585, 0.325), "paint_green", 0.004)
	DevKit.bolt_frame(k, Vector2(1.46, 0.235), 5, 2, Vector3(0, 1.585, 0.33), Vector3.ZERO, 0.009)
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.09, 1.30, 0.02), Vector3(0.75 * s, 0.75, 0.31), "paint_white", 0.006)

static func _f_reactor(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(1.04, 0.0), Vector2(1.06, 0.02), Vector2(1.06, 0.10), Vector2(0.98, 0.13), Vector2(0.98, 0.46), Vector2(0.94, 0.50), Vector2(0.70, 0.50)]), Vector3.ZERO, "concrete", Vector3.ZERO, 40); k.lathe(PackedVector2Array([Vector2(0.984, 0.40), Vector2(0.984, 0.455)]), Vector3.ZERO, "hazard", Vector3.ZERO, 40)
	k.lathe(PackedVector2Array([Vector2(0.60, 0.42), Vector2(0.655, 0.52), Vector2(0.66, 0.62), Vector2(0.61, 0.62), Vector2(0.58, 0.50), Vector2(0, 0.46)]), Vector3.ZERO, "paint_grey", Vector3.ZERO, 40)
	for i in 6: var a := TAU * i / 6.0; var p := Vector3(sin(a), 0, cos(a)) * 0.62; _bar(k, p + Vector3(0, 0.6, 0), p + Vector3(0, 1.40, 0), 0.05)
	k.pipe_ring(0.78, 0.60, 0.085, Vector3(0, 1.43, 0), "steel_dark", Vector3.ZERO, 40)
	for i in 24: var a := TAU * i / 24.0; k.cyl(0.02, 0.12, Vector3(sin(a) * 0.71, 1.46, cos(a) * 0.71), "steel", Vector3.ZERO, 6, 0.0)
	k.cyl(0.30, 0.06, Vector3(0, 0.55, 0), "steel_dark", Vector3.ZERO, 24, 0.008); k.cyl(0.30, 0.04, Vector3(0, 1.22, 0), "steel_dark", Vector3.ZERO, 24, 0.008)
	for i in 7:                                                              # the core tubes, still dry
		var p := Vector3.ZERO if i == 0 else Vector3(sin(TAU * i / 6.0), 0, cos(TAU * i / 6.0)) * 0.19
		k.cyl(0.04, 0.66, p + Vector3(0, 0.89, 0), "copper", Vector3.ZERO, 12, 0.004)
	for s: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.45, 1.46, -0.45), Vector3(s * 0.80, 1.46, -0.55), Vector3(s * 0.80, 0.76, -0.55), Vector3(s * 0.55, 0.62, -0.36)]), 0.060, "insulation", 14, 0.16)
		k.box(Vector3(0.46, 0.04, 0.40), Vector3(s * 0.66, 0.515, 0.62), "steel", 0.008, Vector3(0, 35 * s, 0))
		for x: float in [-0.14, 0.14]: DevKit.bolt(k, 0.02, Vector3(s * 0.66 + x, 0.535, 0.74), "brass")
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.06, 0.62, 0.08), Vector3(s * 0.33, 0.31, 1.04), "steel_dark", 0.008)
	k.box(Vector3(0.74, 0.05, 0.10), Vector3(0, 0.56, 1.03), "paint_green", 0.01, Vector3(-20, 0, 0))
	for x: float in [-0.29, 0.29]: _bar(k, Vector3(x, 0.56, 0.98), Vector3(x, 1.42, 0.70), 0.035)
	_bar(k, Vector3(-0.29, 0.98, 0.84), Vector3(0.29, 0.98, 0.84), 0.035)
	_ports(k, "reactor", 0.05)
	DevKit.trefoil(k, 0.11, Vector3(sin(0.785) * 0.985, 0.255, cos(0.785) * 0.985), Vector3(0, 45, 0)); DevKit.trefoil(k, 0.11, Vector3(-sin(0.785) * 0.985, 0.255, cos(0.785) * 0.985), Vector3(0, -45, 0))
	_tag(k, "SEABED REACTOR 25 kW", Vector3(0, 0.30, 0.995), 0.05)
static func _c_reactor(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0.67, 0.62), Vector2(0.67, 1.34), Vector2(0.73, 1.36), Vector2(0.73, 1.50), Vector2(0.66, 1.53), Vector2(0.635, 1.62), Vector2(0.55, 1.74), Vector2(0.42, 1.82), Vector2(0.20, 1.86), Vector2(0, 1.87)]), Vector3.ZERO, "paint_white", Vector3.ZERO, 40)
	for y: float in [0.80, 1.20]: k.ring(0.672, 0.014, Vector3(0, y, 0), "steel", Vector3.ZERO, 36, 5)

static func _f_thruster(k: MeshKit) -> void:
	k.box(Vector3(0.5, 0.78, 0.035), Vector3(0, -0.01, 0.018), "steel_dark", 0.01); DevKit.bolt_frame(k, Vector2(0.43, 0.7), 3, 5, Vector3(0, -0.01, 0.036), Vector3.ZERO, 0.016, "brass")
	k.lathe(PackedVector2Array([Vector2(0.17, 0.0), Vector2(0.15, 0.04), Vector2(0.09, 0.07), Vector2(0, 0.07)]), Vector3(0, 0, 0.03), "paint_grey", DevKit.UP, 24, true)
	for x: float in [-0.1, 0.1]: _bar(k, Vector3(x, -0.13, 0.05), Vector3(x, -0.13, 0.68), 0.028, "paint_orange")
	for z: float in [0.16, 0.44, 0.66]: _bar(k, Vector3(-0.1, -0.13, z), Vector3(0.1, -0.13, z), 0.028)
	_bar(k, Vector3(0, -0.37, 0.04), Vector3(0, -0.14, 0.44), 0.035)
	_axle(k, 0, 0, 0.38, 0.79, 0.022)
	# the nozzle as two bare hoops on four vanes
	for z: float in [0.55, 0.98]: _hoop(k, z, 0.425, 0.014)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4; var d := Vector3(cos(a), sin(a), 0)
		_bar(k, d * 0.42 + Vector3(0, 0, 0.55), d * 0.42 + Vector3(0, 0, 0.98), 0.022)
		_bar(k, d * 0.17 + Vector3(0, 0, 0.05), d * 0.42 + Vector3(0, 0, 0.55), 0.028, "paint_grey")
	_ports(k, "thruster", 0.02)
static func _c_thruster(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0.4, 0.52), Vector2(0.43, 0.54), Vector2(0.45, 0.6), Vector2(0.445, 0.72), Vector2(0.42, 0.88), Vector2(0.395, 0.99), Vector2(0.385, 0.99), Vector2(0.365, 0.86), Vector2(0.355, 0.74), Vector2(0.362, 0.62), Vector2(0.385, 0.54), Vector2(0.4, 0.52)]), Vector3.ZERO, "paint_white", DevKit.UP, 40, true)
	k.pipe_ring(0.452, 0.44, 0.05, Vector3(0, 0, 0.64), "hazard", DevKit.UP, 40)
	k.lathe(PackedVector2Array([Vector2(0.115, 0.07), Vector2(0.17, 0.12), Vector2(0.19, 0.2), Vector2(0.19, 0.40), Vector2(0.17, 0.42)]), Vector3.ZERO, "paint_orange", DevKit.UP, 28, true)

static func _f_thruster_large(k: MeshKit) -> void:
	k.box(Vector3(1.0, 1.7, 0.05), Vector3(0, 0, 0.025), "steel_dark", 0.015); DevKit.bolt_frame(k, Vector2(0.9, 1.58), 4, 7, Vector3(0, 0, 0.05), Vector3.ZERO, 0.024, "brass")
	for s: float in [-1.0, 1.0]:
		B.prism(k, PackedVector2Array([Vector2(0.04, -0.62), Vector2(0.04, 0.62), Vector2(0.30, 0.48), Vector2(0.62, 0.30), Vector2(0.66, 0.22), Vector2(0.66, -0.22), Vector2(0.62, -0.30), Vector2(0.30, -0.48)]), 0.05, Vector3(0.45 * s, 0, 0), "paint_grey", Vector3(0, -90, 0), 0.015)
		_bar(k, Vector3(0.44 * s, -0.22, 0.2), Vector3(0.44 * s, -0.22, 1.2), 0.055, "paint_orange")
	for z: float in [0.34, 0.62, 1.12]: _bar(k, Vector3(-0.45, -0.22, z), Vector3(0.45, -0.22, z), 0.05)
	_axle(k, 0, 0, 1.1, 1.36, 0.05)
	for z: float in [1.06, 1.86]: _hoop(k, z, 0.84, 0.024)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0; var d := Vector3(cos(a), sin(a), 0)
		_bar(k, d * 0.84 + Vector3(0, 0, 1.06), d * 0.84 + Vector3(0, 0, 1.86), 0.034)
		_bar(k, d * 0.40 + Vector3(0, 0, 0.06), d * 0.84 + Vector3(0, 0, 1.06), 0.04, "paint_grey")
	_ports(k, "thruster_large", 0.03)
static func _c_thruster_large(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0.80, 1.0), Vector2(0.86, 1.03), Vector2(0.895, 1.12), Vector2(0.89, 1.35), Vector2(0.84, 1.66), Vector2(0.785, 1.9), Vector2(0.765, 1.9), Vector2(0.735, 1.62), Vector2(0.72, 1.4), Vector2(0.735, 1.16), Vector2(0.77, 1.04), Vector2(0.80, 1.0)]), Vector3.ZERO, "paint_orange", DevKit.UP, 48, true)
	k.pipe_ring(0.9, 0.87, 0.09, Vector3(0, 0, 1.18), "hazard", DevKit.UP, 48)
	k.lathe(PackedVector2Array([Vector2(0.20, 0.05), Vector2(0.40, 0.12), Vector2(0.48, 0.24), Vector2(0.50, 0.60), Vector2(0.46, 0.64)]), Vector3.ZERO, "paint_white", DevKit.UP, 36, true)

static func _f_ballast_tank(k: MeshKit) -> void:
	k.box(Vector3(0.86, 0.86, 0.03), Vector3(0, 0, 0.015), "steel_dark", 0.01); DevKit.bolt_frame(k, Vector2(0.78, 0.78), 4, 4, Vector3(0, 0, 0.03), Vector3.ZERO, 0.018, "brass")
	for z: float in [0.34, 0.94, 1.48, 1.95]: _hoop(k, z, 0.415, 0.016, "paint_grey")
	for a: float in [45.0, 135.0, 225.0, 315.0]:
		var d := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0) * 0.41; _bar(k, d + Vector3(0, 0, 0.03), d + Vector3(0, 0, 1.95), 0.035, "paint_orange" if d.y > 0.0 else "steel")
	_bar(k, Vector3(-0.29, -0.29, 1.95), Vector3(0.29, 0.29, 1.95), 0.035); _bar(k, Vector3(0.29, -0.29, 1.95), Vector3(-0.29, 0.29, 1.95), 0.035)
	for z: float in [0.72, 1.55]:                                             # a shelf across the keel for each part
		k.box(Vector3(0.42, 0.028, 0.50), Vector3(0.03, -0.30, z), "steel_dark", 0.005)
		for x: float in [-0.19, 0.25]: _bar(k, Vector3(x, -0.30, z), Vector3(signf(x) * 0.29, -0.29, z), 0.03)
	k.cyl(0.035, 0.26, Vector3(0.06, -0.19, 1.55), "brass", Vector3.ZERO, 10, 0.0)
	k.capsule(0.09, 0.9, Vector3(-0.3, -0.38, 1.05), "paint_white", DevKit.UP, 20)
	for i in 5: k.box(Vector3(0.24, 0.012, 0.1), Vector3(0, -0.414, 0.66 + 0.26 * i), "black", 0.0)
	_tape(k, 0.8, 0.032, -0.39, 0.06); _ports(k, "ballast_tank", 0.04)
static func _c_ballast_tank(k: MeshKit) -> void:
	var p := PackedVector2Array([Vector2(0.0, 0.13)])
	for i in range(1, 6): var a := -PI / 2 + PI / 2 * i / 5.0; p.append(Vector2(cos(a) * 0.43, 0.33 + sin(a) * 0.2))
	for i in 6: var a := PI / 2 * i / 5.0; p.append(Vector2(cos(a) * 0.43, 1.92 + sin(a) * 0.27))
	k.lathe(p, Vector3.ZERO, "paint_orange", DevKit.UP, 36, true)
	for z: float in [0.4, 0.94, 1.48, 1.9]: k.pipe_ring(0.445, 0.425, 0.035, Vector3(0, 0, z), "paint_white", DevKit.UP, 36)

static func _f_helm(k: MeshKit) -> void:
	var side := Vector3(0, -90, 0)
	for s: float in [-1.0, 1.0]: B.prism(k, PackedVector2Array([Vector2(-0.43, 0.0), Vector2(0.1, 0.0), Vector2(0.14, 0.5), Vector2(0.34, 0.69), Vector2(0.34, 0.8), Vector2(-0.08, 1.04), Vector2(-0.14, 1.3), Vector2(-0.38, 1.3), Vector2(-0.43, 1.24)]), 0.035, Vector3(0.58 * s, 0, 0), "paint_orange", side, 0.008)
	for y: float in [0.12, 0.72, 1.0, 1.27]: _bar(k, Vector3(-0.57, y, -0.30), Vector3(0.57, y, -0.30), 0.045, "steel")
	_bar(k, Vector3(-0.57, 0.12, -0.30), Vector3(0.57, 0.72, -0.30), 0.025)
	k.box(Vector3(1.14, 0.035, 0.34), Vector3(0, 0.215, -0.02), "steel_dark", 0.006)                       # board shelf
	k.box(Vector3(1.14, 0.03, 0.22), Vector3(0, 0.985, -0.18), "steel_dark", 0.006)                        # gauge shelf
	k.tube(PackedVector3Array([Vector3(0.36, 0.23, 0.14), Vector3(0.36, 0.88, 0.2), Vector3(0.36, 0.925, 0.34)]), 0.028, "steel_dark", 12, 0.07)
	k.ring(0.11, 0.016, Vector3(0.36, 0.95, 0.40), "rubber", Vector3(75, 0, 0), 24, 8)
	k.tube(PackedVector3Array([Vector3(-0.56, 0.1, 0.1), Vector3(-0.56, 0.1, 0.24), Vector3(0.56, 0.1, 0.24), Vector3(0.56, 0.1, 0.1)]), 0.016, "steel", 8, 0.05); _tape(k, 1.1, 0.262, 0.1, 0.035)
	k.tube(PackedVector3Array([Vector3(-0.2, 0.62, 0.0), Vector3(-0.42, 0.75, -0.1), Vector3(-0.40, 1.1, -0.2)]), 0.014, "rubber", 8, 0.1)
	_ports(k, "helm", 0.04)
	_tag(k, "HELM", Vector3(0, 1.30, -0.27), 0.045)
static func _c_helm(k: MeshKit) -> void:
	B.prism(k, PackedVector2Array([Vector2(-0.4, 0.06), Vector2(0.06, 0.06), Vector2(0.1, 0.5), Vector2(0.3, 0.7), Vector2(0.3, 0.77), Vector2(-0.1, 1.0), Vector2(-0.4, 1.0)]), 1.12, Vector3.ZERO, "paint_white", Vector3(0, -90, 0), 0.015)
	k.box(Vector3(1.12, 0.29, 0.2), Vector3(0, 1.145, -0.22), "paint_dark", 0.01, Vector3(-8, 0, 0))
