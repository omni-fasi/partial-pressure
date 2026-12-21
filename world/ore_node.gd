extends StaticBody3D
## One ore outcrop: a host rock with pieces in it that shrink away as they are cut out. Made and tracked by resource_field.gd.
## mine(work) takes seconds of a power 1 cutter; bare hands work too, slowly, so nobody is ever stuck without a tool.

signal mined(node: Node, count: int)
signal spent(node: Node)

const VARIANTS := 3
## hard: work per piece. n: pieces in a node. host: colour weights for the terrain skin (rock, basalt, crust), "" shape = none.
const DEF := {
	"ore_iron": {"hard": 2.0, "n": [3, 5], "host": Color(1, 0, 0, 1), "shape": "rock", "metal": 0.55, "rough": 0.55, "bump": 1.6, "note": "Smelts into steel."},
	"ore_copper": {"hard": 1.8, "n": [3, 5], "host": Color(1, 0, 0, 1), "shape": "rock", "metal": 1.0, "rough": 0.5, "bump": 2.0, "note": "Smelts into wire."},
	"quartz_sand": {"hard": 0.8, "n": [5, 8], "host": Color(0, 0, 0, 1), "shape": "mound", "metal": 0.0, "rough": 0.12, "bump": 0.25, "note": "Melts into glass."},
	"coral_lime": {"hard": 0.9, "n": [4, 7], "host": Color(1, 0, 1, 1), "shape": "rock", "metal": 0.0, "rough": 0.95, "note": "Bakes into soda lime."},
	"ore_titanium": {"hard": 3.4, "n": [4, 6], "host": Color(1, 0.6, 0, 1), "shape": "rock", "metal": 0.9, "rough": 0.28, "bump": 0.35, "tool": true, "note": "Smelts into titanium plate."},
	"lithium_clay": {"hard": 1.1, "n": [4, 7], "host": Color(0, 0, 0, 1), "shape": "mound", "metal": 0.0, "rough": 0.9, "note": "Feedstock for good batteries."},
	"sulfide_chunk": {"hard": 1.8, "n": [4, 7], "host": Color(1, 1, 1, 1), "shape": "rock", "metal": 0.95, "rough": 0.32, "bump": 0.3, "note": "Rich in copper."},
	"nodule": {"hard": 2.2, "n": [4, 7], "host": Color(0.15, 0.5, 0, 1), "shape": "mound", "metal": 0.25, "rough": 0.42, "bump": 1.8, "note": "Manganese, nickel, cobalt."},
	"ore_uranium": {"hard": 5.0, "n": [2, 4], "host": Color(1, 1, 0, 1), "shape": "rock", "metal": 0.0, "rough": 0.35, "glow": 0.5, "tool": true, "note": "Reactor fuel, once pressed. It is slightly warm."},
}
const SHADER := "shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// COLOR rgb: piece colour, a: metal. CUSTOM0: pivot of the piece, and its place in the queue (0..1).
uniform sampler2D tex_noise : repeat_enable, filter_linear_mipmap;
uniform float metal = 0.0;
uniform float rough = 0.6;
uniform float glow = 0.0;
uniform float bump = 1.0;
instance uniform float left = 1.0;      // pieces that remain, counting the one being cut as a fraction
instance uniform float total = 5.0;
varying vec3 lp;
void vertex() {
	float s = clamp(left - floor(CUSTOM0.w * total), 0.0, 1.0);
	s = s <= 0.001 ? 0.0 : mix(0.45, 1.0, s);
	VERTEX = mix(CUSTOM0.xyz, VERTEX, s);
	lp = VERTEX;
}
void fragment() {
	float n = texture(tex_noise, lp.xz * 0.9 + lp.y * vec2(0.5, 0.7)).b; float m = texture(tex_noise, lp.zy * 2.1 + lp.x * 0.8).a;
	vec3 c = pow(COLOR.rgb, vec3(1.4));
	ALBEDO = c * mix(0.32, 1.45, n) * mix(0.8, 1.15, m);
	METALLIC = metal * COLOR.a; ROUGHNESS = clamp(rough + (m - 0.5) * 0.5, 0.05, 1.0); SPECULAR = 0.55;
	EMISSION = c * glow * (0.4 + n);
	vec3 nn = FRONT_FACING ? NORMAL : -NORMAL;
	float h = (n * 0.03 + m * 0.014) * bump;                       // relief from the noise, no tangents needed
	vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec3 r1 = cross(py, nn); vec3 r2 = cross(nn, px); float det = dot(px, r1);
	NORMAL = normalize(abs(det) * nn - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}"

static var _meshes := {}                    ## "id:variant" -> [Mesh, Shape3D]
static var _mats := {}
static var _shader: Shader
static var _terrain: GDScript

var item := ""
var key := Vector3i.ZERO                    ## where it belongs in the field, for saving
var total := 5
var left := 5
var _work := 0.0
var _view: MeshInstance3D
var _shape: CollisionShape3D

## e: {item, pos, basis, scale, variant, n}
func setup(e: Dictionary, key_: Vector3i, left_: int) -> void:
	item = e.item; key = key_; total = e.n; left = left_
	collision_layer = Defs.L_RESOURCE; collision_mask = 0
	transform = Transform3D((e.basis as Basis).scaled(Vector3.ONE * float(e.scale)), e.pos)
	var m := mesh_for(item, e.variant)
	_shape = CollisionShape3D.new(); _shape.shape = m[1]; add_child(_shape)
	if m[0]:
		_view = MeshInstance3D.new(); _view.mesh = m[0]; _view.visibility_range_end = 82.0; add_child(_view)
		_view.set_instance_shader_parameter(&"total", float(total))
	_show()

func _show() -> void:
	if _view: _view.set_instance_shader_parameter(&"left", float(left) - _work)

## Cuts for `work` seconds at power 1. Returns what came loose in this call.
func mine(work: float) -> Dictionary:
	if left <= 0 or work <= 0.0: return {}
	_work += work / float(DEF[item].hard)
	var got := 0
	while _work >= 1.0 and left > 0: _work -= 1.0; left -= 1; got += 1
	if left <= 0: _work = 0.0
	_show()
	if got == 0: return {}
	mined.emit(self, got)
	if left <= 0: _crumble()
	return {item: got}

func _crumble() -> void:
	collision_layer = 0; spent.emit(self)
	if not is_inside_tree(): queue_free(); return
	var t := create_tween(); t.set_parallel()
	t.tween_property(self, "position:y", position.y - 0.7 * scale.x, 1.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(self, "scale", scale * 0.55, 1.2)
	t.chain().tween_callback(queue_free)

func interact_info(_player: Node) -> Dictionary:
	if left <= 0: return {}
	var d: Dictionary = DEF[item]; var lines: Array[String] = ["%d %s left" % [left, "piece" if left == 1 else "pieces"]]
	if d.has("tool"): lines.append("Too hard for bare hands. Use a cutter."); return {"title": Registry.item_name(item), "lines": lines, "actions": []}
	return {"title": Registry.item_name(item), "lines": lines, "actions": [{"action": "interact", "text": "Pry a piece loose"}], "hold": 0.9 + float(d.hard) * 1.3}

func interact(player: Node, action: String) -> void:
	if action != "interact" or DEF[item].has("tool"): return
	var got := mine(float(DEF[item].hard))
	for id: String in got:
		player.give(id, got[id]); Sfx.play("pickup", global_position)

func scan_info() -> Dictionary:
	var t := Registry.item_name(item)
	return {"id": item, "kind": "ore", "title": t, "text": "%s %d of %d pieces left." % [Registry.item(item).get("desc", ""), left, total], "lines": ["%d of %d pieces left" % [left, total], DEF[item].note]}

# ------------------------------------------------------------------------------------------------- models
static func _mat(id: String) -> ShaderMaterial:
	if _mats.has(id): return _mats[id]
	if _shader == null: _shader = Shader.new(); _shader.code = SHADER
	var m := ShaderMaterial.new(); m.shader = _shader; var d: Dictionary = DEF[id]
	m.set_shader_parameter("metal", d.metal); m.set_shader_parameter("rough", d.rough); m.set_shader_parameter("glow", d.get("glow", 0.0)); m.set_shader_parameter("bump", d.get("bump", 1.0))
	m.set_shader_parameter("tex_noise", _skin().get_shader_parameter("tex_noise"))
	_mats[id] = m
	return m
static func _skin_script() -> void:
	if _terrain == null: _terrain = load("res://world/terrain.gd")
static func _skin() -> ShaderMaterial: _skin_script(); return _terrain.material()

## Builds every model on all cores while the game loads, so no dive stutters on its first ilmenite. Returns the collision shapes.
static func prepare_all() -> Array:
	var todo: Array = []
	for id: String in DEF:
		for v in VARIANTS: if not _meshes.has("%s:%d" % [id, v]): todo.append([id, v, null, _noises(id, v)])
	_skin_script(); for i in 4: _terrain._sphere(i)
	if not todo.is_empty():
		var task := WorkerThreadPool.add_group_task(func(i: int) -> void: todo[i][2] = _arrays(todo[i][0], todo[i][1], todo[i][3]), todo.size())
		WorkerThreadPool.wait_for_group_task_completion(task)
	for t: Array in todo: _keep(t[0], t[1], t[2])
	return _meshes.values().map(func(m: Array) -> Shape3D: return m[1])

## [mesh (null when headless), collision shape], shared by every node of this kind.
static func mesh_for(id: String, variant: int) -> Array:
	var k := "%s:%d" % [id, variant]
	if not _meshes.has(k): _skin_script(); _keep(id, variant, _arrays(id, variant, _noises(id, variant)))
	return _meshes[k]

## Two noises for one model. A noise is a resource whose setters emit signals, so it is made on the main thread; workers only read it.
static func _noises(id: String, variant: int) -> Array:
	var out := []
	for i in 2: var ns := FastNoiseLite.new(); ns.seed = hash("%s:%d:%d" % [id, variant, i]) % 9999; ns.frequency = 1.0; out.append(ns)
	return out

## Plain data only: [host surface, piece surface, points of the collider]. May run on a worker.
static func _arrays(id: String, variant: int, noises: Array) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = hash("%s:%d" % [id, variant]); var d: Dictionary = DEF[id]
	var host := _host(rng, d.shape, d.host, noises[0]); var hv: PackedVector3Array = host[Mesh.ARRAY_VERTEX]; var pieces := _pieces(id, rng, hv, noises[1])
	var pts := PackedVector3Array()
	for i in range(0, hv.size(), 5): pts.append(hv[i])
	for i in range(0, pieces.v.size(), 17): pts.append(pieces.v[i] * 0.96)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = pieces.v; a[Mesh.ARRAY_NORMAL] = pieces.n; a[Mesh.ARRAY_COLOR] = pieces.c; a[Mesh.ARRAY_CUSTOM0] = pieces.k
	return [host, a, pts]

static func _keep(id: String, variant: int, r: Array) -> void:
	var shape := ConvexPolygonShape3D.new(); shape.points = r[2]
	var m: ArrayMesh = null
	if DisplayServer.get_name() != "headless":
		m = ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r[0]); m.surface_set_material(0, _skin())
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r[1], [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); m.surface_set_material(1, _mat(id))
	_meshes["%s:%d" % [id, variant]] = [m, shape]

static func _host(rng: RandomNumberGenerator, shape: String, col: Color, ns: FastNoiseLite) -> Array:
	var sph: Array = _terrain._sphere(3); var p: PackedVector3Array = sph[0].duplicate()
	var planes: Array[Plane] = []
	if shape == "rock": for i in 9: planes.append(Plane(Vector3(rng.randfn(), rng.randfn() * 0.7, rng.randfn()).normalized(), rng.randf_range(0.40, 0.58)))
	for i in p.size():
		var d := p[i]; var q: Vector3
		if shape == "rock":
			q = d * Vector3(0.68, 0.50, 0.62)
			for pl in planes: var o := pl.distance_to(q); if o > 0.0: q -= pl.normal * o * 0.9
			q += d * ns.get_noise_3dv(d * 1.8) * 0.12; q.y += 0.10
		else: q = Vector3(d.x * 0.95, (0.20 if d.y > 0.0 else 0.4) * d.y, d.z * 0.88) + d * ns.get_noise_3dv(d * 1.4) * 0.10
		p[i] = q
	var a: Array = _terrain._finish(p, sph[1], 0.0 if shape == "rock" else -0.3)
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in c.size(): c[i] = Color(col.r, col.g, col.b, c[i].a)
	a[Mesh.ARRAY_COLOR] = c
	return a

## Collects loose triangles for one piece after another.
class Pile:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var k := PackedFloat32Array()
	var pivot := Vector3.ZERO; var order := 0.0
	func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, col: Color) -> void:
		if (b - a).cross(d - a).dot(na + nb + nd) > 0.0: var t := b; b = d; d = t; t = nb; nb = nd; nd = t
		v.append_array([a, b, d]); n.append_array([na, nb, nd]); c.append_array([col, col, col])
		for i in 3: k.append_array([pivot.x, pivot.y, pivot.z, order])
	func flat(a: Vector3, b: Vector3, d: Vector3, away: Vector3, col: Color) -> void:
		var f := (b - a).cross(d - a).normalized()
		if f.dot((a + b + d) / 3.0 - away) < 0.0: f = -f
		tri(a, b, d, f, f, f, col)
	func blob(sph: Array, at: Vector3, size: Vector3, b: Basis, col: Color, bump: float, ns: FastNoiseLite) -> void:
		var p := PackedVector3Array(); var q := PackedVector3Array(); var idx: PackedInt32Array = sph[1]
		for d: Vector3 in sph[0]: p.append(at + b * (d * size * (1.0 + bump * ns.get_noise_3dv((d + at * 3.0) * 1.7)))); q.append((b * (d / size)).normalized())
		for i in range(0, idx.size(), 3): tri(p[idx[i]], p[idx[i + 1]], p[idx[i + 2]], q[idx[i]], q[idx[i + 1]], q[idx[i + 2]], col)
	## Prism along `up` with `sides` faces; tip > 0 adds a point.
	func prism(at: Vector3, up: Vector3, r: float, h: float, tip: float, sides: int, col: Color, turn := 0.0) -> void:
		var x := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized(); var z := x.cross(up); var top := at + up * h; var mid := at + up * h * 0.5
		for i in sides:
			var a := turn + TAU * i / sides; var b := turn + TAU * (i + 1) / sides
			var o0 := (x * cos(a) + z * sin(a)) * r; var o1 := (x * cos(b) + z * sin(b)) * r; var shade := col * (0.88 + 0.24 * float((i * 7) % 5) / 4.0); shade.a = col.a
			flat(at + o0, at + o1, top + o1 * 0.92, mid, shade); flat(at + o0, top + o1 * 0.92, top + o0 * 0.92, mid, shade)
			flat(top + o0 * 0.92, top + o1 * 0.92, top + up * tip, mid, shade)
			if at.y > -0.05: flat(at + o0, at + o1, at, mid, shade)

static func _pieces(id: String, rng: RandomNumberGenerator, host: PackedVector3Array, ns: FastNoiseLite) -> Pile:
	var pile := Pile.new()
	var s1: Array = _terrain._sphere(1); var s2: Array = _terrain._sphere(2); var count := 8
	var spots: Array[Vector3] = []
	for i in 400:                                                              # spread over the upper side of the host
		if spots.size() >= count: break
		var p := host[rng.randi() % host.size()]
		if p.y < 0.10 or (id in ["quartz_sand", "lithium_clay", "nodule"] and Vector2(p.x, p.z).length() > 0.68): continue
		if spots.all(func(o: Vector3) -> bool: return o.distance_to(p) > 0.30 - i * 0.0006): spots.append(p)
	for i in spots.size():
		var at := spots[i]; var out := (at * Vector3(1, 1.5, 1)).normalized(); pile.pivot = at - out * 0.05; pile.order = (i + 0.02) / spots.size()
		match id:
			"ore_iron":                                                                # kidney ore: rust-red bubbles with a dark metal shine
				for q in 5:
					var o := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * 0.09; var r := rng.randf_range(0.07, 0.135)
					pile.blob(s2, at + o, Vector3(r, r * 0.9, r), Basis(), Color(0.40, 0.105, 0.045, 0.1).lerp(Color(0.21, 0.085, 0.065, 1.0), rng.randf() * 0.8), 0.12, ns)
			"ore_copper":                                                              # green crust, bright native metal breaking through
				for q in 3: var r := rng.randf_range(0.09, 0.16); pile.blob(s2, at + Vector3(rng.randfn(), 0, rng.randfn()) * 0.07, Vector3(r, r * 0.55, r * 0.9), Basis(Quaternion(Vector3.UP, out)), Color(0.045, 0.34, 0.24, 0.0).lerp(Color(0.10, 0.46, 0.36, 0.0), rng.randf()), 0.45, ns)
				for q in 3: pile.prism(at + out * 0.03 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.05, (out + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.5).normalized(), rng.randf_range(0.022, 0.045), rng.randf_range(0.08, 0.17), 0.02, 5, Color(0.86, 0.36, 0.17, 0.95))
			"quartz_sand":                                                             # clear points standing in white sand
				for q in 5: pile.prism(at - Vector3(0, 0.08, 0), (out * 0.7 + Vector3(rng.randfn() * 0.4, 0.9, rng.randfn() * 0.4)).normalized(), rng.randf_range(0.022, 0.060), rng.randf_range(0.12, 0.36), 0.06, 6, Color(0.80, 0.86, 0.88, 0.0).lerp(Color(0.92, 0.88, 0.80, 0.0), rng.randf()))
			"coral_lime":                                                              # bleached branching coral
				for q in 6: _twig(pile, at - out * 0.04, (out + Vector3(rng.randfn() * 0.55, 0.45, rng.randfn() * 0.55)).normalized(), rng.randf_range(0.030, 0.045), 3, rng)
			"ore_titanium":                                                            # black tabular plates with a blue steel sheen
				for q in 5:
					var up := (out + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.75).normalized()
					pile.prism(at + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.05, up, rng.randf_range(0.10, 0.19), rng.randf_range(0.022, 0.045), 0.0, 6, Color(0.20, 0.215, 0.29, 1.0).lerp(Color(0.10, 0.10, 0.13, 1.0), rng.randf()), rng.randf() * TAU)
			"lithium_clay":                                                            # stacked, sagging sheets of lilac clay
				for q in 4: var r := 0.23 - q * 0.035 + rng.randf_range(-0.02, 0.02); pile.blob(s2, at + Vector3(rng.randfn() * 0.03, q * 0.055 - 0.02, rng.randfn() * 0.03), Vector3(r, 0.042, r * 0.85), Basis(Vector3.UP, rng.randf() * TAU), Color(0.62, 0.45, 0.62, 0.0).lerp(Color(0.78, 0.68, 0.76, 0.0), 0.3 * q), 0.35, ns)
			"sulfide_chunk":                                                           # intergrown brass cubes on dark sphalerite
				pile.blob(s1, at, Vector3.ONE * 0.12, Basis(), Color(0.12, 0.075, 0.045, 0.3), 0.4, ns)
				for q in 5: var up := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(); var r := rng.randf_range(0.05, 0.11); pile.prism(at + out * 0.04 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.05 - up * r * 0.7, up, r, r * 1.41, 0.0, 4, Color(0.80, 0.60, 0.23, 1.0).lerp(Color(0.62, 0.42, 0.14, 1.0), rng.randf()), rng.randf() * TAU)
			"nodule":                                                                  # heap of black potatoes
				for q in 3: var r := rng.randf_range(0.10, 0.17); pile.blob(s2, at + Vector3(rng.randfn() * 0.11, r * 0.45, rng.randfn() * 0.11), Vector3(r, r * 0.8, r * 0.92), Basis(Vector3.UP, rng.randf() * TAU), Color(0.060, 0.052, 0.048, 1.0).lerp(Color(0.125, 0.085, 0.06, 0.3), rng.randf()), 0.40, ns)
			"ore_uranium":                                                             # square yellow-green flakes that shine back at a lamp
				pile.blob(s1, at, Vector3(0.13, 0.08, 0.13), Basis(Quaternion(Vector3.UP, out)), Color(0.10, 0.11, 0.05, 0.0), 0.4, ns)
				for q in 9: var up := (out + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.8).normalized(); pile.prism(at + out * 0.05 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.055, up, rng.randf_range(0.035, 0.075), 0.010, 0.0, 4, Color(0.52, 0.74, 0.07, 0.0).lerp(Color(0.76, 0.82, 0.16, 0.0), rng.randf()), rng.randf() * TAU)
	return pile

static func _twig(pile: Pile, at: Vector3, dir: Vector3, r: float, depth: int, rng: RandomNumberGenerator) -> void:
	var len := rng.randf_range(0.10, 0.17); var x := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized(); var z := x.cross(dir); var end := at + dir * len; var r1 := r * (0.8 if depth > 1 else 0.45)
	var col := Color(0.74, 0.69, 0.60, 0.0).lerp(Color(0.90, 0.87, 0.80, 0.0), 1.0 - depth / 3.0)
	for i in 6:
		var a := TAU * i / 6.0; var b := TAU * (i + 1) / 6.0; var n0 := x * cos(a) + z * sin(a); var n1 := x * cos(b) + z * sin(b)
		pile.tri(at + n0 * r, at + n1 * r, end + n1 * r1, n0, n1, n1, col); pile.tri(at + n0 * r, end + n1 * r1, end + n0 * r1, n0, n1, n0, col)
		if depth == 1: pile.tri(end + n0 * r1, end + n1 * r1, end + dir * r1, n0, n1, dir, col)
	if depth <= 1: return
	for i in 2: _twig(pile, end, (dir + (x * rng.randfn() + z * rng.randfn()) * 0.55 + Vector3(0, 0.15, 0)).normalized(), r1, depth - 1, rng)
