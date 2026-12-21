extends RefCounted
## What the gas, water, living and submarine machines need on top of DevKit: turning things, liquid behind glass, castings, blades, hoses.
## Every mesh is built once per key and shared. A machine is `parts()` (still geometry) plus a few small moving nodes.
##   const B := preload("res://art/devices/lib_b.gd")
##   func build(): B.parts(self, "my_machine", _make)      func _make(k: MeshKit, d: MeshKit): k = body, d = small detail (hidden far away)
const DETAIL_RANGE := 15.0
const GLASS := preload("res://art/devices/lib_b_glass.gdshader")
const INK := DevKit.INK
const CHALK := DevKit.CHALK
static var _meshes := {}
static var _mats := {}


# ---- materials -------------------------------------------------------------------------------------------------
static func paint(c: Color) -> Material: return Mats.tint("paint_white", c)
static func red() -> Material: return paint(Color(0.70, 0.12, 0.06))
static func blue() -> Material: return paint(DevKit.PORT_COLOR.gas)
static func teal() -> Material: return paint(Color(0.05, 0.42, 0.42))
static func grey() -> Material: return paint(Color(0.42, 0.45, 0.46))
static func flat(c: Color) -> Material: return Mats.tint("black", c)            ## no texture: ink, plastic, cloth edges
static func gas_mat(gas: int) -> Material: return Mats.tint("paint_white", Defs.GAS_COLORS[gas].darkened(0.18))
## Woven cloth in any colour.
static func cloth(c: Color) -> Material:
	var key := "cloth" + c.to_html()
	if not _mats.has(key): var m: StandardMaterial3D = Mats.get_mat("insulation").duplicate(); m.albedo_texture = null; m.albedo_color = c; m.uv1_scale = Vector3.ONE * 2.5; _mats[key] = m
	return _mats[key]
## Moulded rubber or plastic in any colour.
static func rubber(c: Color) -> Material:
	var key := "rubber" + c.to_html()
	if not _mats.has(key): var m: StandardMaterial3D = Mats.get_mat("rubber").duplicate(); m.albedo_texture = null; m.albedo_color = c; _mats[key] = m
	return _mats[key]
## Lens colour for one machine that has to fade (heater rods, work lights). Not shared.
static func own_glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = color * 0.3; m.emission_enabled = true; m.emission = color; m.emission_energy_multiplier = 0.0; m.roughness = 0.4
	return m

# ---- nodes -----------------------------------------------------------------------------------------------------
static func parts(v: Node3D, key: String, make: Callable) -> void:
	if not _meshes.has(key):
		var k := MeshKit.new(); var d := MeshKit.new(); make.call(k, d)
		_meshes[key] = [k.mesh(), d.mesh()]
	var a := MeshInstance3D.new(); a.mesh = _meshes[key][0]; v.add_child(a)
	var dm: ArrayMesh = _meshes[key][1]
	if dm.get_surface_count() == 0: return
	var b := MeshInstance3D.new(); b.mesh = dm; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.visibility_range_end = DETAIL_RANGE; b.visibility_range_end_margin = 1.0; v.add_child(b)
static func mesh(key: String, make: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new(); make.call(k); _meshes[key] = k.mesh()
	return _meshes[key]
static func _put(v: Node3D, n: MeshInstance3D, pos: Vector3, rot: Vector3) -> void:
	var h := Node3D.new(); h.position = pos; h.rotation_degrees = rot; v.add_child(h); h.add_child(n)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## A still or hand-moved part with its own node.
static func part(v: Node3D, key: String, make: Callable, pos := Vector3.ZERO, rot := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh(key, make); n.position = pos; n.rotation_degrees = rot
	if not shadows: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.add_child(n)
	return n

static func dial(v: Node3D, pos: Vector3, r: float, unit := "bar", red_from := 0.85, rot := Vector3.ZERO, rest := 0.4, dark := false) -> DevDial:
	var n := DevDial.make(v, r, pos, rot, unit, red_from, dark); n.value = rest; n.step(10.0); n.visibility_range_end = DETAIL_RANGE
	return n
static func aim(n: DevDial, value_: float, dt: float) -> void: n.value = value_; n.step(dt)
## Lamp follows the machine: amber while it waits, red (blinking) only for faults.
static func follow(l: DevLamp, d: Device, dt: float) -> void:
	var s := DevKit.state_of(d)
	l.set_state(s, s == DevKit.RED); l.step(dt)
static func lamp(v: Node3D, pos: Vector3, r := 0.016, rot := Vector3.ZERO) -> DevLamp: return DevLamp.make(v, r, pos, rot, DevKit.GREEN)

## Anything that turns about its own Z axis: fans, impellers, propellers, flywheels. Speeds up and runs down.
class Rotor extends MeshInstance3D:
	var w := 0.0                       ## rad/s now
	func spin(want: float, dt: float, inertia := 1.2) -> void:
		w = lerpf(w, want, 1.0 - exp(-dt / inertia))
		if absf(w) > 0.02: rotation.z = fposmod(rotation.z + w * dt, TAU)
static func rotor(v: Node3D, key: String, make: Callable, pos: Vector3, rot := Vector3.ZERO, shadows := false) -> Rotor:
	var n := Rotor.new(); n.mesh = mesh(key, make); _put(v, n, pos, rot)
	if shadows: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n
static func fan(v: Node3D, pos: Vector3, r: float, rot := Vector3.ZERO, blades := 6) -> Rotor:
	var n := rotor(v, "fan%d" % blades, func(k: MeshKit) -> void:
		blades_on(k, blades, 0.22, 0.97, 0.42, 0.62, 38.0, 24.0, 0.03, "steel")
		k.lathe(PackedVector2Array([Vector2(0.27, -0.16), Vector2(0.27, 0.1), Vector2(0.2, 0.2), Vector2(0, 0.24)]), Vector3.ZERO, "paint_dark", Vector3(90, 0, 0), 14), pos, rot)
	n.scale = Vector3.ONE * r
	return n

## Liquid behind glass, with bubbles. Shown as an opaque tube so it never fights with other transparent things.
class Glass extends MeshInstance3D:
	var level := -1.0; var fizz := -1.0; var thick := 1.0
	func thicken(x: float) -> void:                      ## how dense the algae are
		if absf(x - thick) > 0.004: thick = x; set_instance_shader_parameter("dense", x)
	func put(level_: float, fizz_: float, dt := 1.0) -> void:
		var l := lerpf(level, clampf(level_, 0.0, 1.0), 1.0 - exp(-3.0 * dt)) if level >= 0.0 else level_
		var f := lerpf(fizz, clampf(fizz_, 0.0, 1.0), 1.0 - exp(-2.0 * dt)) if fizz >= 0.0 else fizz_
		if absf(l - level) > 0.0005: level = l; set_instance_shader_parameter("level", l)
		if absf(f - fizz) > 0.002: fizz = f; set_instance_shader_parameter("fizz", f)
## opts: cell (bubble grid, m), empty (Color), grain (0..1 granules), murk (0..1 cloudy), glow (emission share)
static func glass_mat(color: Color, height: float, opts := {}) -> ShaderMaterial:
	var key := "%s %.3f %s" % [color.to_html(), height, opts]
	if not _mats.has(key):
		var m := ShaderMaterial.new(); m.shader = GLASS
		m.set_shader_parameter("liquid", color); m.set_shader_parameter("height", height); m.set_shader_parameter("empty", opts.get("empty", Color(0.05, 0.075, 0.08)))
		for o in ["cell", "grain", "murk", "glow"]:
			if opts.has(o): m.set_shader_parameter(o, opts[o])
		_mats[key] = m
	return _mats[key]
static func glass(v: Node3D, pos: Vector3, r: float, height: float, color: Color, opts := {}, rot := Vector3.ZERO) -> Glass:
	var n := Glass.new()
	n.mesh = mesh("glass%.3f %.3f" % [r, height], func(k: MeshKit) -> void:
		k.lathe(PackedVector2Array([Vector2(r, -height * 0.5), Vector2(r, height * 0.5)]), Vector3.ZERO, "black", Vector3.ZERO, 16))
	n.material_override = glass_mat(color, height, opts); n.position = pos; n.rotation_degrees = rot; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.add_child(n); n.put(0.8, 1.0)
	return n
static func glass_pane(v: Node3D, pos: Vector3, size: Vector2, color: Color, opts := {}, rot := Vector3.ZERO) -> Glass:
	var n := Glass.new()
	n.mesh = mesh("pane%s" % size, func(k: MeshKit) -> void: k.quad(size, Vector3.ZERO, "black"))
	var o := opts.duplicate(); o["flat"] = true
	n.material_override = glass_mat(color, size.y, o); n.position = pos; n.rotation_degrees = rot; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(n.material_override as ShaderMaterial).set_shader_parameter("flat_pane", 1.0)
	v.add_child(n); n.put(0.9, 1.0)
	return n
## End blocks and guard rods for a glass() at the same place.
static func glass_ends(k: MeshKit, pos: Vector3, r: float, height: float, mat: Variant = "brass", rods := 3) -> void:
	for s in [-1.0, 1.0]: k.cyl(r * 1.5, r * 0.9, pos + Vector3(0, s * (height * 0.5 + r * 0.4), 0), mat, Vector3.ZERO, 8, r * 0.15)
	for i in rods:
		var a := TAU * (i + 0.5) / rods
		k.cyl(r * 0.13, height + r, pos + Vector3(sin(a), 0, cos(a)) * r * 1.3, "steel_dark", Vector3.ZERO, 6, 0.0)

# ---- geometry --------------------------------------------------------------------------------------------------
## Transform with +Y along dir, for flanges and pipes.
static func along(pos: Vector3, dir: Vector3) -> Transform3D:
	var x := Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD
	var z := x.cross(dir).normalized(); x = dir.cross(z).normalized()
	return Transform3D(Basis(x, dir.normalized(), z), pos)
## Hex bolt heads in a circle around +Y of t.
static func bolt_ring(k: MeshKit, t: Transform3D, radius: float, n: int, r := 0.011, mat: Variant = "steel", phase := 0.5) -> void:
	var o := k.xf; k.xf = o * t
	for i in n:
		var a := TAU * (i + phase) / n
		k.lathe(PackedVector2Array([Vector2(r, 0), Vector2(r * 0.94, r * 0.9), Vector2(0, r * 1.05)]), Vector3(cos(a) * radius, 0, sin(a) * radius), mat, Vector3.ZERO, 6)
	k.xf = o
## Bolt heads along the edge of a rectangle facing +Z before rot; nx, ny = bolts per side.
static func bolt_rect(k: MeshKit, size: Vector2, nx: int, ny: int, pos: Vector3, r := 0.009, mat: Variant = "steel", rot := Vector3.ZERO) -> void:
	var o := k.xf; k.xf = o * MeshKit._place(pos, rot)
	var p := PackedVector2Array([Vector2(r, 0), Vector2(r * 0.94, r * 0.9), Vector2(0, r * 1.05)])
	for i in nx:
		var x := (float(i) / maxi(nx - 1, 1) - 0.5) * size.x
		for s in [-0.5, 0.5]: k.lathe(p, Vector3(x, size.y * s, 0), mat, Vector3(90, 0, 0), 6)
	for i in range(1, ny - 1):
		var y := (float(i) / (ny - 1) - 0.5) * size.y
		for s in [-0.5, 0.5]: k.lathe(p, Vector3(size.x * s, y, 0), mat, Vector3(90, 0, 0), 6)
	k.xf = o
## Every connection point of a machine. necks: port name -> how far the stub reaches in.
static func ports(k: MeshKit, def: Dictionary, necks := {}) -> void:
	for p in def.get("ports", []): DevKit.port(k, p.type, p.pos, p.dir, necks.get(p.name, 0.06))
## Extruded outline (XY, any winding), centred on z = pos.z, with a small bevel. For castings, brackets and hoods.
static func prism(k: MeshKit, poly: PackedVector2Array, depth: float, pos: Vector3, mat: Variant, rot := Vector3.ZERO, bevel := 0.0) -> void:
	if Geometry2D.is_polygon_clockwise(poly): poly = poly.duplicate(); poly.reverse()
	var s := k._surf(mat); var t := k.xf * MeshKit._place(pos, rot); var n := poly.size(); var h := depth * 0.5
	var inner := PackedVector2Array()
	for i in n:
		var e0 := (poly[i] - poly[(i + n - 1) % n]).normalized(); var e1 := (poly[(i + 1) % n] - poly[i]).normalized()
		var m := (Vector2(e0.y, -e0.x) + Vector2(e1.y, -e1.x)); m /= maxf(m.length_squared() * 0.5, 0.35)
		inner.append(poly[i] - m * bevel)
	var tri := Geometry2D.triangulate_polygon(inner)
	for i in range(0, tri.size(), 3):
		var a := inner[tri[i]]; var b := inner[tri[i + 1]]; var c := inner[tri[i + 2]]
		for z in [1.0, -1.0]:
			var nz := Vector3(0, 0, z); k._tri(s, t, Vector3(a.x, a.y, h * z), Vector3(b.x, b.y, h * z), Vector3(c.x, c.y, h * z), nz, nz, nz)
	for i in n:
		var a := poly[i]; var b := poly[(i + 1) % n]; var ia := inner[i]; var ib := inner[(i + 1) % n]
		var e := (b - a).normalized(); var o := Vector3(e.y, -e.x, 0); var w := h - bevel
		k._quad(s, t, Vector3(a.x, a.y, -w), Vector3(b.x, b.y, -w), Vector3(b.x, b.y, w), Vector3(a.x, a.y, w), o)
		if bevel > 0.0:
			for z in [1.0, -1.0]: k._quad(s, t, Vector3(a.x, a.y, w * z), Vector3(b.x, b.y, w * z), Vector3(ib.x, ib.y, h * z), Vector3(ia.x, ia.y, h * z), (o + Vector3(0, 0, z)).normalized())
## Twisted blades around +Z. chord and pitch go from root to tip; sweep skews the tip back (radians).
static func blades_on(k: MeshKit, count: int, r0: float, r1: float, chord0: float, chord1: float, pitch0: float, pitch1: float, thick: float, mat: Variant, sweep := 0.35, round_tip := 0.75) -> void:
	var s := k._surf(mat); const RS := 5; const CS := 4
	for b in count:
		var top := []; var bot := []; var nor := []
		for i in RS + 1:
			var u := float(i) / RS; var r := lerpf(r0, r1, u)
			var c := lerpf(chord0, chord1, u) * (sqrt(maxf(0.0, 1.0 - pow(u, 6.0) * round_tip)))
			var pitch := deg_to_rad(lerpf(pitch0, pitch1, u)); var row_t := []; var row_b := []; var row_n := []
			for j in CS + 1:
				var v := float(j) / CS - 0.5; var th := thick * (1.0 - 3.6 * v * v) * (1.0 - 0.6 * u)
				var a := TAU * b / count + (v * c * cos(pitch)) / r - sweep * u * u
				var rad := Vector3(cos(a), sin(a), 0); var tan_ := Vector3(-sin(a), cos(a), 0)
				var p := rad * r + Vector3(0, 0, v * c * sin(pitch)); var nn := (Vector3(0, 0, cos(pitch)) - tan_ * sin(pitch)).normalized()
				row_t.append(p + nn * th); row_b.append(p - nn * th); row_n.append(nn)
			top.append(row_t); bot.append(row_b); nor.append(row_n)
		for i in RS: for j in CS:
			for side in [[top, 1.0], [bot, -1.0]]:
				var g: Array = side[0]; var f: float = side[1]
				k._tri(s, k.xf, g[i][j], g[i][j + 1], g[i + 1][j + 1], nor[i][j] * f, nor[i][j + 1] * f, nor[i + 1][j + 1] * f)
				k._tri(s, k.xf, g[i][j], g[i + 1][j + 1], g[i + 1][j], nor[i][j] * f, nor[i + 1][j + 1] * f, nor[i + 1][j] * f)

## Fan guard facing +Z before rot: rings and spokes.
static func guard(k: MeshKit, pos: Vector3, r: float, mat: Variant = "steel", rot := Vector3.ZERO, rings := 4, wire := 0.004) -> void:
	var o := k.xf; k.xf = o * MeshKit._place(pos, rot)
	for i in rings: k.ring(r * (i + 1) / rings, wire, Vector3.ZERO, mat, Vector3(90, 0, 0), 24, 4)
	for i in 4: k.box(Vector3(r * 2.0, wire * 2.4, wire * 1.6), Vector3(0, 0, -wire), mat, 0.0, Vector3(0, 0, 45.0 * i))
	k.cyl(r * 0.16, wire * 3.0, Vector3.ZERO, mat, Vector3(90, 0, 0), 12, wire)
	k.xf = o
static func louvres(k: MeshKit, size: Vector2, n: int, pos: Vector3, mat: Variant = "steel_dark", rot := Vector3.ZERO) -> void: DevKit.grille(k, size, pos, rot, n, mat)
## Riveted data plate; h = height of the capitals.
static func plate(d: MeshKit, s: String, pos: Vector3, h := 0.022, rot := Vector3.ZERO, mat: Variant = "paint_dark", color := DevKit.CHALK) -> void: DevKit.plate(d, s, pos, rot, h * 1.5, mat, color)
static func text(d: MeshKit, s: String, pos: Vector3, h := 0.03, rot := Vector3.ZERO, color := DevKit.INK) -> void: DevKit.text(d, s, pos, rot, h * 1.5, color)

## Hose with crimped hex ends.
static func hose(k: MeshKit, pts: PackedVector3Array, r := 0.014, mat: Variant = "rubber", fillet := 0.09) -> void:
	k.tube(pts, r, mat, 8, fillet)
	var n := pts.size()
	for e in [[pts[0], pts[1]], [pts[n - 1], pts[n - 2]]]:
		var dir: Vector3 = (e[1] - e[0]).normalized(); var o := k.xf; k.xf = o * along(e[0], dir)
		k.cyl(r * 1.5, r * 1.6, Vector3(0, r * 0.8, 0), "brass", Vector3.ZERO, 6, r * 0.15).cyl(r * 1.25, r * 2.4, Vector3(0, r * 2.8, 0), "steel", Vector3.ZERO, 10, r * 0.2)
		k.xf = o
## Grab handle between two points, standing off along out.
static func grab(k: MeshKit, a: Vector3, b: Vector3, out: Vector3, r := 0.009, mat: Variant = "steel") -> void:
	k.tube(PackedVector3Array([a, a + out, b + out, b]), r, mat, 8, 0.03)
## Finned electric motor along +Y of t, base at the origin.
static func motor(k: MeshKit, d: MeshKit, t: Transform3D, r: float, len: float, mat: Variant = "paint_teal", fins := 14) -> void:
	var o := k.xf; k.xf = o * t
	k.lathe(PackedVector2Array([Vector2(r * 0.95, 0), Vector2(r * 1.05, 0.0), Vector2(r * 1.05, len * 0.1), Vector2(r * 0.86, len * 0.12), Vector2(r * 0.86, len * 0.78), Vector2(r, len * 0.8), Vector2(r, len * 0.92), Vector2(r * 0.86, len), Vector2(0, len)]), Vector3.ZERO, mat, Vector3.ZERO, 20)
	for i in fins:
		var a := 360.0 * i / fins; k.box(Vector3(r * 0.16, len * 0.66, 0.006), Basis(Vector3.UP, deg_to_rad(a)) * Vector3(r * 0.92, len * 0.45, 0), mat, 0.0, Vector3(0, a, 0))
	k.box(Vector3(r * 0.7, len * 0.3, r * 0.5), Vector3(0, len * 0.42, r * 1.05), mat, 0.006)
	k.xf = o
	bolt_ring(d, t.translated_local(Vector3(0, len * 0.1, 0)), r * 0.97, 4, r * 0.07)
## Low skid with rubber feet and a hazard edge at the front. Top is at y = h.
static func skid(k: MeshKit, w: float, depth: float, h := 0.1, hazard := true) -> void:
	for s in [-0.5, 0.5]: k.box(Vector3(0.07, h, depth), Vector3((w - 0.07) * s, h * 0.5, 0), "paint_dark", 0.008)
	k.box(Vector3(w - 0.02, h * 0.45, depth - 0.02), Vector3(0, h * 0.74, 0), "paint_dark", 0.006)
	if hazard: k.box(Vector3(w - 0.15, h * 0.5, 0.012), Vector3(0, h * 0.72, depth * 0.5 - 0.006), "hazard", 0.0)
	for sx in [-0.5, 0.5]: for sz in [-0.5, 0.5]: k.cyl(0.045, 0.014, Vector3((w - 0.1) * sx, 0.007, (depth - 0.1) * sz), "rubber", Vector3.ZERO, 10, 0.0)
## Over-centre latch, facing +Z before rot.
static func latch(k: MeshKit, pos: Vector3, h := 0.07, rot := Vector3.ZERO) -> void:
	var o := k.xf; k.xf = o * MeshKit._place(pos, rot)
	k.box(Vector3(h * 0.4, h * 0.35, h * 0.16), Vector3(0, -h * 0.35, h * 0.08), "steel_dark", 0.003).box(Vector3(h * 0.3, h * 0.75, h * 0.08), Vector3(0, 0.02 * h, h * 0.2), "steel", 0.003, Vector3(-6, 0, 0))
	k.box(Vector3(h * 0.42, h * 0.16, h * 0.2), Vector3(0, h * 0.45, h * 0.1), "steel_dark", 0.003)
	k.xf = o

## A diving cylinder standing on pos. h = shoulder height. Also used for items in the hand and on the floor.
static func diving_bottle(k: MeshKit, r: float, h: float, pos: Vector3, body: Variant = "paint_white", band: Variant = "paint_yellow") -> void:
	k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(r * 0.8, 0.0), Vector2(r, r * 0.25), Vector2(r, h - r * 0.95), Vector2(r * 0.93, h - r * 0.55), Vector2(r * 0.7, h - r * 0.2), Vector2(r * 0.34, h)]), pos, body, Vector3.ZERO, 24, true)
	k.lathe(PackedVector2Array([Vector2(r * 1.012, h - r * 2.3), Vector2(r * 1.012, h - r * 1.4)]), pos, band, Vector3.ZERO, 24)
	k.lathe(PackedVector2Array([Vector2(0.0, -0.002), Vector2(r * 1.05, -0.002), Vector2(r * 1.05, r * 0.7), Vector2(r, r * 0.7)]), pos, "rubber", Vector3.ZERO, 24)
	k.cyl(r * 0.3, r * 0.35, pos + Vector3(0, h + r * 0.12, 0), "brass", Vector3.ZERO, 8, r * 0.04).box(Vector3(r * 0.6, r * 0.7, r * 0.5), pos + Vector3(0, h + r * 0.55, 0), "brass", r * 0.08)
	k.cyl(r * 0.16, r * 0.7, pos + Vector3(r * 0.55, h + r * 0.55, 0), "steel", Vector3(0, 0, 90), 8, 0.0).cyl(r * 0.32, r * 0.42, pos + Vector3(r * 1.0, h + r * 0.55, 0), "rubber", Vector3(0, 0, 90), 10, r * 0.06)

# ---- live values -----------------------------------------------------------------------------------------------
## Share of a gauge for a pipe pressure. Square-rooted so low pressures still move the needle.
static func press(net: Net, full_kpa: float) -> float: return sqrt(clampf(net.pressure() / full_kpa, 0.0, 1.0)) if net else 0.0
static func effort(d: Device) -> float:                ## 0..1 how hard it runs, for fans and bubbles
	return 0.7 if d == null else (maxf(d.powered, 0.25) if d.active else 0.0)
## A control or state value whatever the machine calls it; first key that exists wins.
static func value(d: Device, keys: Array, fallback: float) -> float:
	if d == null: return fallback
	for k in keys:
		var x: Variant = d.settings.get(k, d.state.get(k))
		if x is float or x is int or x is bool: return float(x)
	return fallback
static func main_gas(net: Net) -> int:                 ## gas with the largest share, -1 when nearly empty
	if net == null or net.mix.total() < 0.5: return -1
	var best := 0
	for i in range(1, Defs.GAS_COUNT):
		if net.mix.n[i] > net.mix.n[best]: best = i
	return best
