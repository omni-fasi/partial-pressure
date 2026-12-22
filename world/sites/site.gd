extends Node3D
## One place on the map. The node sits at `pos`, turned by `yaw`; everything a site builds is a child in its own frame.
## Subclasses set id/title/radius in setup(), choose a spot in locate() (deterministic, before anything is built), build their
## look and props in build(), and real buildings in make_structure() (new game) or adopt() (after loading).
const Props := preload("res://world/sites/props.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const V := preload("res://build/structure_view.gd")
const Router := preload("res://build/line_router.gd")
const FAR := 240.0                       ## m: wreck meshes are not drawn further than this

var id := ""
var title := ""
var kind := "wreck"                      ## for the map: wreck, habitat, station, town, landmark...
var radius := 14.0
var pos := Vector3.ZERO
var yaw := 0.0
var found := false
var sites: Node
var structure: Structure
var loot := {}                           ## key -> Props.Loot
var scrap := {}                          ## key -> Props.Scrap
var _built := false
static var _shared := {}                 ## small meshes used at many sites

func setup() -> void: pass
func locate() -> void: pass
func build() -> void: pass
func make_structure() -> void: pass
func structure_name() -> String: return ""
func adopt(s: Structure) -> void: structure = s
func live(_dt: float) -> void: pass
func always_live() -> bool: return false
func describe() -> String: return ""
## What the map calls it before anyone has been there or heard its name.
func echo() -> String: return "Large metal echo" if kind in ["wreck", "habitat", "station", "town", "bell"] else "Unknown echo"
## Sites made of more than one Structure answer for the others here.
func owns_structure(_s: Structure) -> bool: return false
## Site-specific saved values beyond loot, scrap and found.
func save_extra() -> Dictionary: return {}
func load_extra(_d: Dictionary) -> void: pass

func build_once() -> void:
	if _built: return
	_built = true; position = pos; rotation = Vector3(0, yaw, 0); build()

func scan_info() -> Dictionary:
	found_by_hand()
	return {"id": "site:" + id, "title": title, "text": describe(), "lines": ["%d m down" % roundi(-pos.y)]}
func found_by_hand() -> void: if sites: sites.discover(id)

# ---- finding a spot ---------------------------------------------------------------------------------------------------
static func ground(x: float, z: float) -> Vector3: return Vector3(x, WorldGen.height(x, z), z)
static func slope(x: float, z: float, r := 3.0) -> float:
	return absf(WorldGen.height(x + r, z) - WorldGen.height(x - r, z)) + absf(WorldGen.height(x, z + r) - WorldGen.height(x, z - r))
## Largest rise or drop from `h` on a ring of radius r: a valley floor is level by slope() but not by this.
static func rough(x: float, z: float, h: float, r: float) -> float:
	var worst := 0.0
	for i in 8: worst = maxf(worst, absf(WorldGen.height(x + cos(i * TAU / 8.0) * r, z + sin(i * TAU / 8.0) * r) - h))
	return worst
## Best flat spot near (x, z) close to `depth` metres down. Same answer every time for the same world.
## Level ground over `wide` metres matters more than hitting the depth exactly.
static func seek(x: float, z: float, depth: float, span := 60.0, step := 6.0, away := 70.0, wide := 7.0, keep_off := Vector3.INF, keep_r := 0.0) -> Vector3:
	var best := Vector3(x, WorldGen.height(x, z), z); var score := INF
	var dz := -span * 0.5
	while dz <= span * 0.5:
		var dx := -span
		while dx <= span:
			var px := x + dx; var pz := z + dz; var h := WorldGen.height(px, pz)
			if Vector2(px, pz).length() > away and absf(px) < 1150.0 and (keep_r <= 0.0 or Vector2(px - keep_off.x, pz - keep_off.z).length() > keep_r):
				var s := absf(-h - depth) * 0.15 + slope(px, pz) + rough(px, pz, h, wide) * 1.6 + Vector2(dx, dz).length() * 0.015
				if s < score: score = s; best = Vector3(px, h, pz)
			dx += step
		dz += step
	return best
## Highest ground under a rectangle around `at`, turned by `yaw`.
static func top_under(at: Vector3, half: Vector2, yaw_: float) -> float:
	var top := -INF; var b := Basis(Vector3.UP, yaw_)
	for i in 5: for j in 5:
		var p := at + b * Vector3(lerpf(-half.x, half.x, i / 4.0), 0, lerpf(-half.y, half.y, j / 4.0))
		top = maxf(top, WorldGen.height(p.x, p.z))
	return top
## Ground height under a point given in this site's frame, as a local y.
func floor_y(local: Vector3) -> float:
	var w := pos + Basis(Vector3.UP, yaw) * local
	return WorldGen.height(w.x, w.z) - pos.y

# ---- making things ----------------------------------------------------------------------------------------------------
## Bakes a kit into one collidable mesh in this site's frame.
func add_kit(k: MeshKit, xf := Transform3D.IDENTITY, collide := true, shadows := true, far := FAR) -> StaticBody3D:
	var mesh := k.mesh()
	var b := Props.body(mesh, Defs.L_TERRAIN if collide else 0, null if collide else BoxShape3D.new(), far, shadows)
	if not collide: b.collision_layer = 0
	b.transform = xf; add_child(b)
	return b

func add_loot(key: String, what: String, xf: Transform3D, items: Dictionary, style := "crate") -> Props.Loot:
	var m: Array = _crate(style)
	var l := Props.Loot.new(key, what, self, m[0], m[1]); l.transform = xf; add_child(l); loot[key] = l
	for it: String in items:
		var v: Variant = items[it]
		if v is Dictionary: l.inv.add(it, 1, v)
		else: l.inv.add(it, int(v))
	return l

func add_note(log_id: String, what: String, xf: Transform3D, style := "papers") -> Props.Note:
	var m: Array = _paper(style)
	var n := Props.Note.new(log_id, what, self, m[0], m[1]); n.transform = xf; add_child(n)
	return n

func add_scrap(key: String, xf: Transform3D, n := 4, variant := 0) -> Props.Scrap:
	var m: Array = _scrap_mesh(variant)
	var s := Props.Scrap.new(key, n, self, m[0], m[1]); s.transform = xf; add_child(s); scrap[key] = s
	return s

## A lamp that marks this site in the dark, at `at` in the site's frame. opts: energy, reach, halo, power, lens, phase.
func add_beacon(at: Vector3, color: Color, pattern := "flash", period := 2.5, opts := {}) -> Props.Beacon:
	var b := Props.Beacon.new(); b.position = at; b.color = color; b.pattern = pattern; b.period = period
	for k: String in opts: b.set(k, opts[k])
	add_child(b)
	return b

## Painted letters on a hull: one quad per glyph, baked into the kit.
static func paint(k: MeshKit, text: String, at: Vector3, rot: Vector3, height: float, color := Color(0.92, 0.9, 0.84)) -> void:
	DevKit.text(k, text, at, rot, height, color)

static func _crate(style: String) -> Array:
	var key := "crate_" + style
	if _shared.has(key): return _shared[key]
	var k := MeshKit.new(); var size := Vector3(1.0, 0.62, 0.7)
	match style:
		"case":                                              # hard orange instrument case
			size = Vector3(0.8, 0.36, 0.5)
			k.box(size, Vector3(0, size.y * 0.5, 0), "rubber_orange", 0.05)
			for x in [-0.25, 0.25]: k.box(Vector3(0.09, 0.05, 0.06), Vector3(x, size.y * 0.55, size.z * 0.5 + 0.02), "paint_dark", 0.01)
			k.box(Vector3(0.3, 0.035, 0.05), Vector3(0, size.y + 0.03, 0), "rubber", 0.012)
		"bag":                                               # canvas mail bag, tied
			size = Vector3(0.7, 0.42, 0.45)
			k.capsule(0.22, 0.72, Vector3(0, 0.2, 0), Mats.tint("insulation", Color(0.48, 0.45, 0.36)), Vector3(0, 0, 90), 10)
			k.ring(0.1, 0.02, Vector3(0.36, 0.2, 0), "rubber", Vector3(0, 0, 90), 10, 6)
		_:                                                   # steel crate with a stencil band
			k.box(size, Vector3(0, size.y * 0.5, 0), "paint_teal", 0.02)
			k.box(Vector3(size.x + 0.02, 0.06, size.z + 0.02), Vector3(0, size.y - 0.08, 0), "paint_dark", 0.01)
			k.box(Vector3(size.x + 0.02, 0.06, size.z + 0.02), Vector3(0, 0.08, 0), "paint_dark", 0.01)
			k.box(Vector3(0.5, 0.12, 0.004), Vector3(0, size.y * 0.5, size.z * 0.5 + 0.004), "hazard", 0.0)
			for x in [-0.42, 0.42]: k.box(Vector3(0.05, 0.12, 0.05), Vector3(x, size.y * 0.6, size.z * 0.5 + 0.02), "steel", 0.01)
	var sh := BoxShape3D.new(); sh.size = size
	var mesh := k.mesh()
	# the shape sits on the floor like the mesh
	var holder := [mesh, _offset_shape(sh, Vector3(0, size.y * 0.5, 0))]
	_shared[key] = holder
	return holder

static func _paper(style: String) -> Array:
	var key := "paper_" + style
	if _shared.has(key): return _shared[key]
	var k := MeshKit.new(); var size := Vector3(0.32, 0.06, 0.4)
	match style:
		"clipboard":                                         # on a wall: board, clip, sheets
			size = Vector3(0.3, 0.4, 0.04)
			k.box(Vector3(0.26, 0.36, 0.012), Vector3(0, 0, 0.006), Mats.tint("paint_white", Color(0.42, 0.3, 0.2)), 0.004)
			k.box(Vector3(0.22, 0.3, 0.004), Vector3(0, -0.02, 0.014), "paint_white", 0.0)
			k.box(Vector3(0.1, 0.03, 0.02), Vector3(0, 0.17, 0.018), "steel", 0.004)
		"tag":                                               # tie-on plastic tag
			size = Vector3(0.18, 0.28, 0.03)
			k.box(Vector3(0.14, 0.22, 0.006), Vector3(0, 0, 0), "paint_yellow", 0.004)
			k.box(Vector3(0.1, 0.02, 0.008), Vector3(0, 0.05, 0.003), "paint_dark", 0.0)
			k.box(Vector3(0.1, 0.02, 0.008), Vector3(0, 0.0, 0.003), "paint_dark", 0.0)
			k.cyl(0.006, 0.12, Vector3(0, 0.16, 0), "rubber", Vector3.ZERO, 6, 0.0)
		"jar":                                               # sample jar with a rolled paper inside
			size = Vector3(0.16, 0.22, 0.16)
			k.cyl(0.07, 0.18, Vector3(0, 0.09, 0), "glass", Vector3.ZERO, 14, 0.01)
			k.cyl(0.074, 0.035, Vector3(0, 0.195, 0), "paint_white", Vector3.ZERO, 14, 0.006)
			k.cyl(0.035, 0.14, Vector3(0, 0.085, 0), "paint_white", Vector3.ZERO, 10, 0.004)
		"box":                                               # recorder box with a printout
			size = Vector3(0.36, 0.26, 0.26)
			k.box(Vector3(0.34, 0.22, 0.24), Vector3(0, 0.11, 0), "paint_orange", 0.02)
			k.box(Vector3(0.2, 0.004, 0.16), Vector3(0, 0.222, 0), "paint_white", 0.0)
			k.cyl(0.02, 0.05, Vector3(0.12, 0.24, 0.07), Mats.glow(Color(1.0, 0.3, 0.1), 2.0), Vector3.ZERO, 8, 0.004)
		_:                                                   # a sheaf of papers in a plastic sleeve
			k.box(Vector3(0.24, 0.012, 0.32), Vector3(0, 0.006, 0), "paint_white", 0.002)
			k.box(Vector3(0.23, 0.01, 0.31), Vector3(0.01, 0.017, 0.005), Mats.tint("paint_white", Color(0.92, 0.9, 0.78)), 0.002, Vector3(0, 6, 0))
			k.box(Vector3(0.26, 0.004, 0.34), Vector3(0, 0.026, 0), "glass", 0.0)
	var sh := BoxShape3D.new(); sh.size = size + Vector3.ONE * 0.08          # a little bigger: easy to aim at
	var center := Vector3(0, size.y * 0.5, 0) if style in ["jar", "box", "papers"] else Vector3.ZERO
	var holder := [k.mesh(), _offset_shape(sh, center)]
	_shared[key] = holder
	return holder

static func _scrap_mesh(variant: int) -> Array:
	var key := "scrap_%d" % variant
	if _shared.has(key): return _shared[key]
	var r := RandomNumberGenerator.new(); r.seed = 77 + variant; var k := MeshKit.new()
	for i in 5:
		var mat: String = ["rust", "rust", "paint_dark", "steel_dark", "paint_white"][(i + variant) % 5]
		k.box(Vector3(r.randf_range(0.6, 1.3), r.randf_range(0.04, 0.08), r.randf_range(0.3, 0.7)), Vector3(r.randf_range(-0.35, 0.35), 0.1 + i * 0.07, r.randf_range(-0.3, 0.3)), mat, 0.01, Vector3(r.randf_range(-25, 25), r.randf_range(0, 180), r.randf_range(-25, 25)))
	k.cyl(0.05, 1.1, Vector3(0.1, 0.25, 0.1), "rust", Vector3(r.randf_range(50, 80), r.randf_range(0, 180), 0), 8, 0.01)
	var sh := BoxShape3D.new(); sh.size = Vector3(1.3, 0.6, 1.1)
	var holder := [k.mesh(), _offset_shape(sh, Vector3(0, 0.3, 0))]
	_shared[key] = holder
	return holder

## Box shapes are centred; most props stand on their origin. A convex hull of the moved box does the same job in one shape.
static func _offset_shape(sh: BoxShape3D, at: Vector3) -> Shape3D:
	if at == Vector3.ZERO: return sh
	var h := sh.size * 0.5; var pts := PackedVector3Array()
	for x in [-1.0, 1.0]: for y in [-1.0, 1.0]: for z in [-1.0, 1.0]: pts.append(at + Vector3(h.x * x, h.y * y, h.z * z))
	var c := ConvexPolygonShape3D.new(); c.points = pts
	return c

# ---- real buildings ---------------------------------------------------------------------------------------------------
## Walls all round a set of cells, as plain hull of one type.
static func shell(s: Structure, cells: Array, type: String) -> void:
	for c: Vector3i in cells:
		for d in Structure.DIRS:
			if not cells.has(c + d): s.set_panel(Structure.face_key(c, d), type)
static func mount(s: Structure, id: String, key: Vector4i, side: int, u: float, v: float, turns := 0) -> Device:
	if Registry.device(id).is_empty(): return null
	return s.add_device(id, V.mount(key, side, u, v, turns))
static func link(s: Structure, type: String, a: Device, ap: int, b: Device, bp: int, tier := 0) -> void:
	if a == null or b == null: return
	var pts := Router.new().route(s, s.port_local(a, ap), s.port_dir(a, ap), s.port_local(b, bp), s.port_dir(b, bp), 0.04)
	if pts.size() < 2: pts = PackedVector3Array([s.port_local(a, ap), s.port_local(b, bp)])
	s.add_line(type, tier, {"dev": a.uid, "port": ap}, {"dev": b.uid, "port": bp}, pts)
## A dry room at a pressure with a mix (fractions O2, N2, CO2, He, H2), or a flooded one.
static func fill(c: Compartment, fractions: Array, kpa: float, temp := 280.0) -> void:
	if c == null: return
	c.temp = temp; c.water = 0.0; c.mix = GasMix.at_pressure(fractions, kpa, c.volume, temp)
static func flood(c: Compartment, kpa: float, temp := 280.0) -> void:
	if c == null: return
	c.temp = temp; c.water = c.volume; c.p_full = kpa; c.mix = GasMix.new(); c.mix.temp = temp
## Partial pressures (O2, N2, CO2, He, H2 in kPa) to fractions of their sum.
static func parts(pp: Array) -> Array:
	var t := 0.0
	for v: float in pp: t += v
	var out := []
	for v: float in pp: out.append(v / t)
	return out
