class_name DevKit
extends RefCounted
## Shared vocabulary of offshore hardware for every machine model, on top of MeshKit.
## Parts take (kit, position, euler degrees) and are modelled facing +Z, sitting on z = 0, so a part on a machine's front needs no rotation;
## use rot (0, 90, 0) for the right side (+X), (0, -90, 0) for the left, (0, 180, 0) for the back, (-90, 0, 0) for the top.
##   func build():  DevKit.add(self, "pump", _model)          -> one mesh per type, shared by every copy
##   func _model(k: MeshKit): k.box(...); DevKit.ports(k, def); DevKit.text(k, "PUMP", Vector3(0, .3, .2), Vector3.ZERO, .04)

enum { OFF, GREEN, AMBER, RED, BLUE, WHITE }
const PORT_COLOR := {"power": Color(0.96, 0.70, 0.08), "gas": Color(0.12, 0.34, 0.74), "water": Color(0.03, 0.55, 0.50), "data": Color(0.52, 0.54, 0.56)}
const INK := Color(0.07, 0.08, 0.09)          ## engraved text on light paint
const CHALK := Color(0.90, 0.88, 0.80)        ## text on dark paint
const LAMP_COLOR := [Color(0.10, 0.10, 0.09), Color(0.06, 0.85, 0.16), Color(1.0, 0.42, 0.02), Color(1.0, 0.05, 0.02), Color(0.10, 0.35, 1.0), Color(1.0, 0.74, 0.42)]
static var _meshes := {}

# ---- meshes ------------------------------------------------------------------------------------------------------
## Mesh for `key`, built on first use by maker(k: MeshKit) and then shared.
static func mesh(key: String, maker: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new(); maker.call(k); _meshes[key] = k.mesh()
	return _meshes[key]
static func add(parent: Node3D, key: String, maker: Callable, pos := Vector3.ZERO, rot := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh(key, maker); n.position = pos; n.rotation_degrees = rot
	if not shadows: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

## Builds the models of `ids` (all machines when empty) once, so the first ghost or placement does not hitch. For a loading screen: a few ids per frame.
static func prewarm(ids: Array = []) -> void:
	for id: String in (ids if not ids.is_empty() else Registry.devices.keys()): Visuals.create(id).free()

# ---- state -------------------------------------------------------------------------------------------------------
## Statuses that mean the player has to fix something. Every other status text is a machine waiting or limited, so amber.
const FAULTS: Array[String] = ["No ", "Broken", "Holed", "Needs", "Under water", "Cartridge spent", "Too hot", "Core is", "Flooding", "Gas is escaping", "Over its rated",
	"Interlock", "Hydrogen is going", "The door is gone", "Inlet pressure is too low", "Boat is too heavy", "Not getting anywhere", "Pumps have no"]
## OFF switched off, GREEN working, AMBER waiting or limited, RED broken or blocked by a fault.
static func state_of(d: Device) -> int:
	if d == null: return GREEN
	if d.hp <= 0.0: return RED
	if not d.on or d.status == "Switched off": return OFF
	if d.status == "": return GREEN if d.active else AMBER
	if d.active: return AMBER
	for f: String in FAULTS:
		if d.status.begins_with(f): return RED
	return AMBER
## A live number from the machine: first matching readout key, then state, then settings.
static func read(d: Device, keys: Array, fallback := 0.0) -> float:
	if d == null: return fallback
	for r in d.readouts():
		if keys.has(r.get("key", "")) and (r.value is float or r.value is int or r.value is bool): return float(r.value)
	for k in keys:
		var v = d.state.get(k, d.settings.get(k))
		if v is float or v is int or v is bool: return float(v)
	return fallback
## Smoothing that does not depend on the frame rate.
static func ease_to(from: float, to: float, rate: float, dt: float) -> float: return lerpf(from, to, 1.0 - exp(-rate * dt))

# ---- placement ---------------------------------------------------------------------------------------------------
static func _enter(k: MeshKit, pos: Vector3, rot: Vector3) -> Transform3D:
	var old := k.xf; k.xf = old * Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
	return old
## Rotation that turns "facing +Z" into facing `dir`.
static func facing(dir: Vector3) -> Vector3:
	return Vector3(-rad_to_deg(asin(clampf(dir.normalized().y, -1.0, 1.0))), rad_to_deg(atan2(dir.x, dir.z)) if absf(dir.y) < 0.999 else 0.0, 0)
const UP := Vector3(90, 0, 0)                 ## lays a lathe / cylinder along +Z

# ---- text --------------------------------------------------------------------------------------------------------
static var _ink: StandardMaterial3D
static func _text_mat() -> StandardMaterial3D:
	if _ink == null:
		_ink = StandardMaterial3D.new(); _ink.albedo_texture = Glyphs.label().tex; _ink.vertex_color_use_as_albedo = true; _ink.vertex_color_is_srgb = true
		_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _ink.roughness = 0.7; _ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _ink
## Painted or engraved text, `height` = line height in metres (capitals are about 0.65 of it). align -1 left, 0 centre, 1 right.
static func text(k: MeshKit, s: String, pos: Vector3, rot := Vector3.ZERO, height := 0.04, color := INK, align := 0) -> void:
	var g := Glyphs.label(); var st := k._surf(_text_mat()); var old := _enter(k, pos + Basis.from_euler(rot * (PI / 180.0)).z * 0.0015, rot)
	var u := height / Glyphs.CELL.y; var x := -g.width(s, height) * (align + 1) * 0.5; var w := Glyphs.CELL.x * u; var h := height
	var n := (k.xf.basis * Vector3.BACK).normalized()
	for ch in s:
		var c := Glyphs.code(ch)
		if c != 32:
			var r := g.uv(c)
			for q in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				st.set_color(color); st.set_normal(n); st.set_uv(r.position + r.size * Vector2(q[0], 1.0 - q[1]))
				st.add_vertex(k.xf * Vector3(x + w * q[0], h * (q[1] - 0.5), 0))
		x += g.advance[c] * u
	k.xf = old
## Riveted data plate with text on it (one or two lines).
static func plate(k: MeshKit, s: String, pos: Vector3, rot := Vector3.ZERO, height := 0.035, mat: Variant = "paint_dark", color := CHALK) -> void:
	var lines := s.split("\n"); var w := 0.0
	for l in lines: w = maxf(w, Glyphs.label().width(l, height))
	var old := _enter(k, pos, rot); var size := Vector2(w + height * 1.3, height * (0.95 * lines.size() + 0.35))
	k.box(Vector3(size.x, size.y, 0.006), Vector3(0, 0, 0.003), mat, 0.002)
	for sx in [-1.0, 1.0]: bolt(k, 0.004, Vector3(sx * (size.x * 0.5 - 0.009), 0, 0.006), "steel", 0.003)
	for i in lines.size(): text(k, lines[i], Vector3(0, ((lines.size() - 1) * 0.5 - i) * height * 0.95, 0.006), Vector3.ZERO, height, color)
	k.xf = old

# ---- fasteners ---------------------------------------------------------------------------------------------------
static func bolt(k: MeshKit, r: float, pos: Vector3, mat: Variant = "steel_dark", h := -1.0) -> void:
	var t := h if h > 0.0 else r * 0.9
	k.lathe(PackedVector2Array([Vector2(r, 0), Vector2(r, t), Vector2(0, t)]), pos, mat, UP, 6)
static func bolt_circle(k: MeshKit, R: float, n: int, pos: Vector3, rot := Vector3.ZERO, r := 0.01, mat: Variant = "steel_dark") -> void:
	var old := _enter(k, pos, rot)
	for i in n: var a := TAU * (i + 0.5) / n; bolt(k, r, Vector3(cos(a) * R, sin(a) * R, 0), mat)
	k.xf = old
## Bolts along the edge of a rectangle, nx per horizontal side, ny per vertical side (corners shared).
static func bolt_frame(k: MeshKit, size: Vector2, nx: int, ny: int, pos: Vector3, rot := Vector3.ZERO, r := 0.009, mat: Variant = "steel_dark") -> void:
	var old := _enter(k, pos, rot); var h := size * 0.5
	for i in nx: for s in [-1.0, 1.0]: bolt(k, r, Vector3(lerpf(-h.x, h.x, i / maxf(nx - 1, 1)), h.y * s, 0), mat)
	for i in range(1, ny - 1): for s in [-1.0, 1.0]: bolt(k, r, Vector3(h.x * s, lerpf(-h.y, h.y, i / float(ny - 1)), 0), mat)
	k.xf = old

# ---- covers, panels, frames --------------------------------------------------------------------------------------
## Rectangular bolted cover plate with a gasket line under it.
static func cover(k: MeshKit, size: Vector2, pos: Vector3, rot := Vector3.ZERO, mat: Variant = "paint_white", nx := 3, ny := 3, thick := 0.014) -> void:
	var old := _enter(k, pos, rot)
	k.box(Vector3(size.x + 0.008, size.y + 0.008, 0.008), Vector3(0, 0, 0.002), "rubber", 0.0)
	k.box(Vector3(size.x, size.y, thick), Vector3(0, 0, 0.005 + thick * 0.5), mat, 0.004)
	bolt_frame(k, size - Vector2.ONE * 0.04, nx, ny, Vector3(0, 0, 0.005 + thick), Vector3.ZERO, 0.008)
	k.xf = old
## Round blind flange with a bolt circle.
static func round_cover(k: MeshKit, r: float, pos: Vector3, rot := Vector3.ZERO, mat: Variant = "paint_white", n := 8, thick := 0.025) -> void:
	var old := _enter(k, pos, rot)
	k.cyl(r, thick, Vector3(0, 0, thick * 0.5), mat, UP, 24, 0.005); k.cyl(r * 0.62, thick * 0.5, Vector3(0, 0, thick * 1.2), mat, UP, 20, 0.004)
	bolt_circle(k, r * 0.82, n, Vector3(0, 0, thick), Vector3.ZERO, maxf(r * 0.07, 0.007))
	k.xf = old
## Louvred vent: frame, black opening, slanted slats.
static func grille(k: MeshKit, size: Vector2, pos: Vector3, rot := Vector3.ZERO, slats := 6, mat: Variant = "steel_dark") -> void:
	var old := _enter(k, pos, rot); var f := minf(0.025, minf(size.x, size.y) * 0.12)
	k.quad(size - Vector2.ONE * f, Vector3(0, 0, 0.001), "black")
	frame(k, size, Vector3.ZERO, Vector3.ZERO, f, 0.018, mat)
	var ih := size.y - 2.0 * f
	for i in slats: k.box(Vector3(size.x - 2.0 * f, ih / slats * 0.72, 0.003), Vector3(0, -ih * 0.5 + ih * (i + 0.5) / slats, 0.010), mat, 0.0, Vector3(38, 0, 0))
	k.xf = old
## Rectangular raised frame (screen bezels, windows). `size` is the outer size.
static func frame(k: MeshKit, size: Vector2, pos: Vector3, rot := Vector3.ZERO, width := 0.02, depth := 0.02, mat: Variant = "steel_dark") -> void:
	var old := _enter(k, pos, rot)
	for s in [-1.0, 1.0]:
		k.box(Vector3(size.x, width, depth), Vector3(0, s * (size.y - width) * 0.5, depth * 0.5), mat, 0.005)
		k.box(Vector3(width, size.y - 2.0 * width, depth), Vector3(s * (size.x - width) * 0.5, 0, depth * 0.5), mat, 0.005)
	k.xf = old
## Hazard-striped strip.
static func hazard(k: MeshKit, size: Vector2, pos: Vector3, rot := Vector3.ZERO) -> void:
	var old := _enter(k, pos, rot); k.box(Vector3(size.x, size.y, 0.004), Vector3(0, 0, 0.002), "hazard", 0.0); k.xf = old

# ---- handles, wheels, structure ----------------------------------------------------------------------------------
static func handle(k: MeshKit, width: float, pos: Vector3, rot := Vector3.ZERO, mat: Variant = "steel", r := 0.009, out := 0.05) -> void:
	var old := _enter(k, pos, rot); var h := width * 0.5
	k.tube(PackedVector3Array([Vector3(-h, 0, 0), Vector3(-h, 0, out), Vector3(h, 0, out), Vector3(h, 0, 0)]), r, mat, 8, out * 0.5)
	for s in [-1.0, 1.0]: k.cyl(r * 2.0, 0.006, Vector3(s * h, 0, 0.003), mat, UP, 10, 0.0)
	k.xf = old
## Hand wheel on a spindle.
static func wheel(k: MeshKit, r: float, pos: Vector3, rot := Vector3.ZERO, mat: Variant = "paint_orange", spokes := 5, stem := 0.05) -> void:
	var old := _enter(k, pos, rot)
	k.cyl(r * 0.1, stem, Vector3(0, 0, stem * 0.5), "steel", UP, 10, 0.0); k.ring(r, r * 0.1, Vector3(0, 0, stem), mat, UP, 24, 7); k.cyl(r * 0.24, r * 0.26, Vector3(0, 0, stem), mat, UP, 12, 0.004)
	for i in spokes:
		var a := 360.0 * i / spokes; var d := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0)
		k.box(Vector3(r * 0.8, r * 0.13, r * 0.09), d * r * 0.58 + Vector3(0, 0, stem), mat, 0.0, Vector3(0, 0, a))
	k.xf = old
static func eye(k: MeshKit, pos: Vector3, rot := Vector3(-90, 0, 0), r := 0.03, mat: Variant = "steel") -> void:
	var old := _enter(k, pos, rot)
	k.cyl(r * 0.8, 0.012, Vector3(0, 0, 0.006), mat, UP, 10, 0.003); k.ring(r, r * 0.3, Vector3(0, 0, r * 1.25), mat, Vector3(0, 0, 90), 14, 6)
	k.xf = old
## Four anti-vibration feet under a machine with footprint w x d.
static func feet(k: MeshKit, w: float, d: float, h := 0.05, r := 0.035) -> void:
	for x in [-0.5, 0.5]: for z in [-0.5, 0.5]:
		var p := Vector3(x * (w - r * 2.6), 0, z * (d - r * 2.6))
		k.cyl(r, h * 0.55, p + Vector3(0, h * 0.275, 0), "rubber", Vector3.ZERO, 12, 0.006); k.cyl(r * 0.45, h, p + Vector3(0, h * 0.5, 0), "steel", Vector3.ZERO, 8, 0.0)
## Welded channel skid under a machine, two rails along X.
static func skid(k: MeshKit, w: float, d: float, h := 0.08, mat: Variant = "paint_dark") -> void:
	for s in [-1.0, 1.0]:
		var z: float = s * (d * 0.5 - 0.03)
		k.box(Vector3(w, 0.012, 0.06), Vector3(0, 0.006, z), mat, 0.0); k.box(Vector3(w, 0.012, 0.06), Vector3(0, h - 0.006, z), mat, 0.0); k.box(Vector3(w, h - 0.02, 0.012), Vector3(0, h * 0.5, z - s * 0.012), mat, 0.0)
		for x in [-0.5, 0.5]: k.box(Vector3(0.012, h - 0.02, 0.05), Vector3(x * (w - 0.1), h * 0.5, z), mat, 0.0)
## Cooling fins standing on z = 0, spread along X over size.x, each size.y tall and `depth` deep.
static func fins(k: MeshKit, size: Vector2, depth: float, n: int, pos: Vector3, rot := Vector3.ZERO, mat: Variant = "steel_dark", thick := 0.006) -> void:
	var old := _enter(k, pos, rot)
	for i in n: k.box(Vector3(thick, size.y, depth), Vector3(lerpf(-0.5, 0.5, i / maxf(n - 1, 1)) * (size.x - thick), 0, depth * 0.5), mat, 0.0)
	k.xf = old
## Toggle switch with its guard, for control panels.
static func toggle(k: MeshKit, pos: Vector3, rot := Vector3.ZERO, up := true) -> void:
	var old := _enter(k, pos, rot)
	k.cyl(0.011, 0.008, Vector3(0, 0, 0.004), "steel", UP, 6, 0.0); k.cyl(0.0035, 0.026, Vector3(0, 0.006 if up else -0.006, 0.018), "steel", Vector3(65 if up else 115, 0, 0), 6, 0.0, 0.005)
	k.xf = old
static func knob(k: MeshKit, r: float, pos: Vector3, rot := Vector3.ZERO, mat: Variant = "black", turn := 30.0) -> void:
	var old := _enter(k, pos, rot)
	k.cyl(r, r * 0.35, Vector3(0, 0, r * 0.175), mat, UP, 14, 0.002); k.cyl(r * 0.72, r * 0.8, Vector3(0, 0, r * 0.7), mat, UP, 10, 0.003)
	k.box(Vector3(r * 0.14, r * 0.7, 0.002), Vector3(sin(deg_to_rad(turn)), cos(deg_to_rad(turn)), 0) * r * 0.36 + Vector3(0, 0, r * 1.1 + 0.0005), "paint_white", 0.0, Vector3(0, 0, -turn))
	k.xf = old

## Skin through closed cross-sections (each the same number of points), smooth along and around. For blades, hoods, fairings.
static func loft(k: MeshKit, sections: Array, mat: Variant, caps := true) -> void:
	var s := k._surf(mat); var m := sections.size(); var n: int = sections[0].size(); var nor := []; var mid := []
	for i in m:
		var c := Vector3.ZERO
		for p in sections[i]: c += p
		mid.append(c / n)
	for i in m:
		var row := PackedVector3Array()
		for j in n:
			var along: Vector3 = sections[mini(i + 1, m - 1)][j] - sections[maxi(i - 1, 0)][j]
			var around: Vector3 = sections[i][(j + 1) % n] - sections[i][(j + n - 1) % n]
			var v := along.cross(around).normalized(); row.append(v if v.dot(sections[i][j] - mid[i]) >= 0.0 else -v)
		nor.append(row)
	for i in m - 1: for j in n:
		var q := (j + 1) % n
		k._tri(s, k.xf, sections[i][j], sections[i][q], sections[i + 1][q], nor[i][j], nor[i][q], nor[i + 1][q])
		k._tri(s, k.xf, sections[i][j], sections[i + 1][q], sections[i + 1][j], nor[i][j], nor[i + 1][q], nor[i + 1][j])
	if caps:
		for e in [0, m - 1]:
			var d: Vector3 = (mid[e] - mid[1 if e == 0 else m - 2]).normalized()
			for j in n: k._tri(s, k.xf, mid[e], sections[e][j], sections[e][(j + 1) % n], d, d, d)
## Rotor blade growing along +Y from r0 to r1, spinning about Z. chord and pitch (degrees) run root to tip; `tip` narrows the last section (1 = to be continued).
static func blade(k: MeshKit, r0: float, r1: float, chord0: float, chord1: float, pitch0: float, pitch1: float, mat: Variant, steps := 6, thick := 0.13, tip := 0.72) -> void:
	var sec := []
	for i in steps + 1:
		var t := i / float(steps); var c := lerpf(chord0, chord1, t) * (1.0 if t < 0.92 else tip); var b := Basis(Vector3.UP, deg_to_rad(lerpf(pitch0, pitch1, sqrt(t)))); var h := thick * lerpf(1.35, 0.7, t)
		var row := PackedVector3Array()
		for q in [[-0.30, 0.0], [-0.22, 0.42], [0.0, 0.5], [0.35, 0.28], [0.70, 0.0], [0.35, -0.18], [0.0, -0.36], [-0.22, -0.34]]:
			row.append(b * Vector3(q[0] * c, 0, q[1] * c * h) + Vector3(0, lerpf(r0, r1, t), 0))
		sec.append(row)
	loft(k, sec, mat)

## Screw flight around +Y: auger, feed screw. Radius may taper from r_low to r_high.
static func helix(k: MeshKit, core: float, r_low: float, r_high: float, y0: float, y1: float, turns: float, pos: Vector3, mat: Variant, thick := 0.012, seg := 18) -> void:
	var old := _enter(k, pos, Vector3.ZERO); var s := k._surf(mat); var n := int(seg * turns)
	for i in n:
		var t0 := i / float(n); var t1 := (i + 1) / float(n); var a0 := TAU * turns * t0; var a1 := TAU * turns * t1; var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		var h0 := Vector3.UP * lerpf(y0, y1, t0); var h1 := Vector3.UP * lerpf(y0, y1, t1); var r0 := lerpf(r_low, r_high, t0); var r1 := lerpf(r_low, r_high, t1); var up := Vector3.UP * thick * 0.5
		k._quad(s, k.xf, d0 * core + h0 + up, d0 * r0 + h0 + up, d1 * r1 + h1 + up, d1 * core + h1 + up, Vector3.UP)
		k._quad(s, k.xf, d0 * core + h0 - up, d0 * r0 + h0 - up, d1 * r1 + h1 - up, d1 * core + h1 - up, Vector3.DOWN)
		k._quad(s, k.xf, d0 * r0 + h0 - up, d0 * r0 + h0 + up, d1 * r1 + h1 + up, d1 * r1 + h1 - up, (d0 + d1).normalized())
	k.xf = old
## Radiation trefoil on a yellow disc.
static func trefoil(k: MeshKit, r: float, pos: Vector3, rot := Vector3.ZERO) -> void:
	var old := _enter(k, pos, rot); k.cyl(r, 0.006, Vector3(0, 0, 0.003), "paint_yellow", UP, 24, 0.0); k.cyl(r * 0.15, 0.002, Vector3(0, 0, 0.0070), "black", UP, 14, 0.0)
	var s := k._surf("black")
	for b in 3: for i in 5:
		var a0 := TAU * b / 3.0 + PI / 2 + deg_to_rad(-30 + i * 12); var a1 := a0 + deg_to_rad(12); var c0 := Vector3(cos(a0), sin(a0), 0) * r; var c1 := Vector3(cos(a1), sin(a1), 0) * r; var z := Vector3(0, 0, 0.0075)
		k._quad(s, k.xf, c0 * 0.24 + z, c0 * 0.82 + z, c1 * 0.82 + z, c1 * 0.24 + z, Vector3.BACK)
	k.xf = old

# ---- ports -------------------------------------------------------------------------------------------------------
## Connection flanges for every port in the definition. `stub` = how far the neck reaches back into the machine.
static func ports(k: MeshKit, def: Dictionary, stub := 0.08) -> void:
	for p in def.get("ports", []): port(k, p.type, p.pos, p.dir, stub)
## Power: yellow cable gland. Gas: blue bolted flange. Water: teal flange. Data: grey multi-pin socket.
static func port(k: MeshKit, type: String, pos: Vector3, dir: Vector3, stub := 0.08) -> void:
	var c := Mats.tint("paint_white", PORT_COLOR[type]); var old := _enter(k, pos, facing(dir))
	match type:
		"power":
			k.cyl(0.030, stub, Vector3(0, 0, -stub * 0.5 - 0.02), "steel_dark", UP, 12, 0.0)
			k.cyl(0.056, 0.016, Vector3(0, 0, -0.045), c, UP, 18, 0.004); k.cyl(0.042, 0.034, Vector3(0, 0, -0.02), c, UP, 6, 0.004)
			k.cyl(0.030, 0.012, Vector3(0, 0, -0.001), "brass", UP, 12, 0.003); k.cyl(0.021, 0.012, Vector3(0, 0, 0.004), "rubber", UP, 10, 0.003)
		"data":
			k.box(Vector3(0.06, 0.045, stub), Vector3(0, 0, -stub * 0.5 - 0.004), "steel_dark", 0.004)
			k.box(Vector3(0.076, 0.058, 0.014), Vector3(0, 0, -0.014), c, 0.004); k.cyl(0.021, 0.02, Vector3(0, 0, -0.004), c, UP, 14, 0.003); k.cyl(0.015, 0.004, Vector3(0, 0, 0.006), "black", UP, 10, 0.0)
			for s in [-1.0, 1.0]: bolt(k, 0.005, Vector3(s * 0.030, 0, -0.007), "steel")
		_:
			k.cyl(0.050, stub, Vector3(0, 0, -stub * 0.5 - 0.02), "steel", UP, 16, 0.0)
			k.cyl(0.088, 0.018, Vector3(0, 0, -0.031), c, UP, 22, 0.004); k.cyl(0.088, 0.018, Vector3(0, 0, -0.010), c, UP, 22, 0.004); k.cyl(0.080, 0.005, Vector3(0, 0, -0.0205), "rubber", UP, 18, 0.0)
			k.cyl(0.046, 0.002, Vector3(0, 0, 0.0), "black", UP, 16, 0.0); bolt_circle(k, 0.070, 6, Vector3(0, 0, -0.001), Vector3.ZERO, 0.009, "steel_dark")
	k.xf = old
## Cable gland anywhere on a box, for internal wiring.
static func gland(k: MeshKit, pos: Vector3, rot := Vector3.ZERO, r := 0.016, mat: Variant = "brass") -> void:
	var old := _enter(k, pos, rot)
	k.cyl(r * 1.25, r * 0.6, Vector3(0, 0, r * 0.3), mat, UP, 6, 0.0); k.cyl(r, r * 1.1, Vector3(0, 0, r * 1.0), mat, UP, 6, 0.002); k.cyl(r * 0.6, r * 0.8, Vector3(0, 0, r * 1.8), "rubber", UP, 8, 0.002)
	k.xf = old
