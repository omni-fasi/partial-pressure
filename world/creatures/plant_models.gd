extends RefCounted
## Rooted things: kelp, grass, corals, sponges, worms, and the lights of the deep. get_plant(id) -> {mesh, far, mat, height}.
## Origin on the seabed, +Y up. UV2 = (height along the plant, blade weight), COLOR.a = glow. See art/shaders/sway.gdshader.
const Org := preload("res://world/creatures/organic.gd")
const Animals := preload("res://world/creatures/animal_models.gd")
## name, layer (tall = seen far, solid enough to scan; low = ground cover), field note, how far it is drawn
const INFO := {
	"kelp": {"name": "Rope kelp", "layer": "tall", "note": "Grows half a metre a day where the current feeds it. Leans with the tide, so it shows when slack water is coming. Fronds give fibre. A cut plant grows back in about two days.", "harvest": {"kelp_fiber": 6}},
	"kelp_low": {"name": "Young rope kelp", "layer": "tall", "note": "Same plant, first season. Softer fibre, same uses. A cut plant grows back in about two days.", "harvest": {"kelp_fiber": 3}},
	"grass": {"name": "Eelgrass", "layer": "low"},
	"weed": {"name": "Rust weed", "layer": "low"},
	"fan": {"name": "Sea fan", "layer": "tall", "note": "A colony, not a plant. Always stands across the current. Useful for siting a turbine."},
	"tubes": {"name": "Pipe sponge", "layer": "tall", "note": "Filters its own volume of water every few seconds. No moving parts anyone has found."},
	"barrel": {"name": "Barrel sponge", "layer": "tall", "note": "Older than the station. Possibly older than the company."},
	"stag": {"name": "Stag coral", "layer": "tall", "note": "Skeleton of lime. Breaks if you lean on it. Please do not lean on it."},
	"plate": {"name": "Shelf coral", "layer": "tall", "note": "Spreads flat to catch what light there is. Below sixty metres it gives up."},
	"whip": {"name": "Whip coral", "layer": "tall", "note": "One long strand of polyps. Marks the edge where the slope starts to fall away."},
	"anemone": {"name": "Slope anemone", "layer": "tall", "note": "Stings through thin gloves. Slow to anger, slower to move."},
	"lily": {"name": "Sea lily", "layer": "tall", "note": "An animal on a stalk. Can walk if it has to. Nobody has the patience to watch."},
	"pen": {"name": "Sea pen", "layer": "tall", "note": "Lights up when something swims past. If pens are flashing and it is not you, consider why."},
	"glass": {"name": "Glass sponge", "layer": "tall", "note": "A lattice of silica. Carries light down its fibres. Cuts like a broken bottle."},
	"worms": {"name": "Vent worms", "layer": "tall", "note": "No mouth, no gut. Bacteria inside turn sulphide into food. Pulls in when touched. Marks warm water."},
	"stalk": {"name": "Lamp stalk", "layer": "tall", "note": "The bulb is bait. What it catches is very small. What it attracts may not be."},
	"bone_fern": {"name": "Bone fern", "layer": "tall", "note": "Pale because colour is a waste down here. Grows a centimetre in ten years."},
	# placed by world/creatures/cave_life.gd and town_life.gd, or by flora round vents, seeps and on the wall (new ids go last: cut kelp is saved by index)
	"glow_worms": {"name": "Glow-worm curtain", "layer": "cave", "note": "Larvae on the roof, each letting down threads of sticky beads that glow. Small things swim up to the light and stay. A lamp left on them makes them dim."},
	"bacteria": {"name": "Bacteria mat", "layer": "tall", "note": "Bacteria living on what comes out of the rock. Orange where the water is warm and full of iron, white where gas seeps cold. Where it grows, the water is not ordinary."},
	"mussels": {"name": "Seep mussels", "layer": "tall", "note": "A bed of mussels round a cold seep. Bacteria in their gills live on the methane, and they live on the bacteria. Gas comes out of the mud where they are."},
	"glass_reef": {"name": "Glass sponge reef", "layer": "tall", "note": "Chimneys of silica grown into each other over thousands of years. The wall holds the only reefs known. Do not anchor on it: it does not grow back."},
	"plume": {"name": "Plumed anemone", "layer": "hull", "note": "Takes any hard surface that stands into a current. Haldane's walls have been white with them since about 1980."},
}
static var _cache := {}
static func get_plant(id: String) -> Dictionary:
	if not _cache.has(id):
		var seed_was := RandomNumberGenerator.new(); seed_was.seed = hash(id); _r = seed_was; _cache[id] = _build(id)
	return _cache[id]
static func clear() -> void: _cache.clear()
static var _r: RandomNumberGenerator

static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _mat(p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = Animals.shader("sway"); m.set_shader_parameter("noise_tex", Animals.noise())
	for k in p: m.set_shader_parameter(k, p[k])
	return m
static func _round(p: PackedVector2Array, n: int) -> PackedVector2Array:
	var q := PackedVector3Array(); for v in p: q.append(_v(v.x, v.y, 0))
	var out := PackedVector2Array(); for v in Org.smooth_path(q, n): out.append(Vector2(maxf(v.x, 0.0), v.y))
	return out
static func _pack(k: Org, height: float, mat: ShaderMaterial, far: Org = null) -> Dictionary:
	return {"mesh": k.mesh(), "far": far.mesh() if far else null, "mat": mat, "height": height, "tris": k.tris(), "far_tris": far.tris() if far else k.tris()}

static func _build(id: String) -> Dictionary:
	match id:
		"kelp": return _pack(_kelp(13.0, 3, 0.40, 4), 13.0, _kelp_mat(), _kelp(13.0, 2, 0.62, 2))
		"kelp_low": return _pack(_kelp(5.0, 3, 0.34, 4), 5.0, _kelp_mat(), _kelp(5.0, 2, 0.5, 2))
		"grass": return _grass()
		"weed": return _weed()
		"fan": return _pack(_fan(1.05, 0.0), 1.25, _mat({"lean": 0.05, "wave": 0.02, "stream": 0.0, "tint_a": Color(0.95, 0.42, 0.62), "tint_b": Color(1.0, 0.72, 0.32), "mottle": 0.4, "through": 0.25, "fade_from": 52.0, "fade_to": 66.0}))
		"bone_fern": return _pack(_fan(0.9, 0.45), 1.1, _mat({"lean": 0.04, "wave": 0.02, "stream": 0.0, "tint_a": Color(0.85, 0.86, 0.80), "tint_b": Color(0.70, 0.62, 0.60), "mottle": 0.3, "through": 0.3, "glow_energy": 1.9, "glow_color": Color(0.45, 0.65, 1.0), "fade_from": 44.0, "fade_to": 56.0}))
		"tubes": return _tubes()
		"barrel": return _barrel()
		"stag": return _stag()
		"plate": return _plate()
		"whip": return _whip()
		"anemone": return _anemone()
		"lily": return _lily()
		"pen": return _pen()
		"glass": return _glass()
		"worms": return _worms()
		"stalk": return _stalk()
		"glow_worms": return _glow_worms()
		"bacteria": return _bacteria()
		"mussels": return _mussels()
		"glass_reef": return _glass_reef()
		"plume": return _plume()
	push_error("no such plant: " + id); return {}

static func _kelp_mat() -> ShaderMaterial:
	return _mat({"lean": 0.24, "wave": 0.055, "wave_len": 0.5, "stream": 0.72, "tint_a": Color(1.0, 1.0, 0.9), "tint_b": Color(0.86, 0.98, 0.70), "veins": 46.0, "through": 0.85, "rough": 0.5, "mottle": 0.35, "up_light": 0.45, "fade_from": 78.0, "fade_to": 96.0})
## Stipes wind round each other loosely and wander off the straight.
static func _stipe(a0: float, t: float, top: float) -> Vector3:
	var a := a0 + t * 4.0; var r := 0.06 + 0.42 * sin(t * PI * 0.8); return _v(cos(a) * r + 0.13 * sin(t * top * 1.35 + a0 * 3.0), top * t, sin(a) * r + 0.13 * cos(t * top * 1.1 + a0 * 2.0) - 0.13 * (1.0 - t))
static func _kelp(height: float, stipes: int, step: float, seg: int) -> Org:
	var k := Org.new(); var stem := Color(0.24, 0.20, 0.07); var near := seg > 3
	for s in stipes:
		var a0 := TAU * s / stipes + 0.4; var top := height * (1.0 - 0.13 * s); var pts := PackedVector3Array(); var n := int(top / (1.05 if near else 2.2))
		for i in n + 1:
			pts.append(_stipe(a0, float(i) / n, top))
		k.tube(pts, 0.019, 0.008, stem, Color(0.40, 0.35, 0.11), {"seg": 5 if near else 3, "f1": top / height})
		var y := 0.55 + 0.2 * s; var i := 0
		while y < top:
			var t := y / top; var p := _stipe(a0, t, top)
			var b := i * 2.39996 + s; var d := _v(cos(b), 0.75 - 0.5 * t, sin(b)).normalized(); var side := _v(-sin(b), 0.25 * sin(i * 1.7), cos(b)).normalized()
			var ln := (1.05 + 0.55 * _r.randf()) * (0.62 + 0.55 * sin(t * PI * 0.85)) * (1.0 if near else 1.25); var h := y / height; var g := _r.randf()
			var c0 := Color(0.30, 0.24, 0.07).lerp(Color(0.40, 0.29, 0.07), g); var c1 := Color(0.52, 0.42, 0.12).lerp(Color(0.64, 0.46, 0.13), g)
			if near:                                                                        # gas float at the root of every blade
				k.tube(PackedVector3Array([p, p + d * 0.05, p + d * 0.10, p + d * 0.15]), 0.004, 0.004, stem, c0, {"seg": 3, "f0": h, "f1": h, "cap": false})
				for q in range(k.verts.size() - 9, k.verts.size() - 3): k.verts[q] += (k.verts[q] - (p + d * (0.05 if q < k.verts.size() - 6 else 0.10))) * 5.2
			k.leaf(p + d * (0.14 if near else 0.0), d, side, ln * 1.15, 0.22 if near else 0.34, c0, c1, {"seg": seg, "droop": 1.25, "strap": 0.85, "ruffle": 0.30 if near else 0.0, "h0": h, "h1": h})
			y += step * (1.25 - 0.75 * t * t) * (0.85 + 0.3 * _r.randf()); i += 1
	if near:                                                                              # holdfast
		for i in 9: var a := TAU * i / 9; k.tube(PackedVector3Array([_v(0, 0.22, 0), _v(cos(a) * 0.12, 0.13, sin(a) * 0.12), _v(cos(a) * 0.27, -0.08, sin(a) * 0.27)]), 0.030, 0.012, stem, stem.darkened(0.3), {"seg": 4, "n": 4})
	return k

static func _grass() -> Dictionary:
	var k := Org.new()
	for i in 20:
		var a := _r.randf() * TAU; var r := 0.24 * sqrt(_r.randf()); var p := _v(cos(a) * r, -0.03, sin(a) * r); var ln := _r.randf_range(0.34, 0.86); var b := _r.randf() * TAU
		var d := _v(cos(a) * 0.22, 1.0, sin(a) * 0.22).normalized(); var c := Color(0.22, 0.38, 0.13).lerp(Color(0.36, 0.44, 0.15), _r.randf())
		k.leaf(p, d, _v(cos(b), 0, sin(b)), ln, 0.034, c.darkened(0.45), c.lightened(0.18), {"seg": 4, "droop": 0.25, "h0": 0.0, "h1": ln / 0.86, "b1": 0.0, "wide": 0.3})
	return _pack(k, 0.8, _mat({"lean": 0.42, "wave": 0.16, "wave_len": 2.2, "stream": 0.0, "tint_a": Color(1.0, 1.0, 0.8), "tint_b": Color(0.7, 1.0, 0.85), "through": 0.7, "rough": 0.6, "up_light": 0.8, "fade_from": 24.0, "fade_to": 33.0}))
static func _weed() -> Dictionary:
	var k := Org.new()
	for i in 24:
		var a := i * 2.39996; var up := _r.randf_range(0.7, 2.6); var d := _v(cos(a), up, sin(a)).normalized(); var ln := _r.randf_range(0.16, 0.34); var c := Color(0.40, 0.11, 0.08).lerp(Color(0.52, 0.24, 0.10), _r.randf())
		k.leaf(_v(cos(a) * 0.03, -0.02, sin(a) * 0.03), d, _v(-sin(a), 0, cos(a)), ln, 0.046, c.darkened(0.45), c.lightened(0.05), {"seg": 4, "droop": 0.7, "ruffle": 0.25, "h1": ln / 0.34, "b1": 0.4, "wide": 0.6})
	return _pack(k, 0.3, _mat({"lean": 0.25, "wave": 0.12, "wave_len": 3.0, "stream": 0.06, "tint_a": Color(1.0, 0.9, 0.8), "tint_b": Color(0.75, 1.0, 0.65), "through": 0.6, "up_light": 0.55, "fade_from": 22.0, "fade_to": 30.0}))

## Flat branching colony. glow = how bright the twig ends are.
static func _fan(size: float, glow: float) -> Org:
	var k := Org.new(); _twig(k, _v(0, -0.05, 0), 0.0, 0.30 * size, 0.026 * size, 0, size, glow); return k
static func _twig(k: Org, p: Vector3, ang: float, ln: float, r: float, depth: int, size: float, glow: float) -> void:
	var d := _v(sin(ang), cos(ang), 0); var mid := p + d * ln * 0.5 + _v(_r.randf_range(-0.02, 0.02), 0, _r.randf_range(-0.035, 0.035)) * size; var q := p + d * ln
	if q.y < 0.03 and depth > 0: return
	var r1 := maxf(r * 0.70, 0.0042 * size); var g0 := glow * clampf(depth / 6.0, 0, 1); var g1 := glow * clampf((depth + 1) / 6.0, 0, 1); var c := Color(0.55, 0.50, 0.46).lerp(Color(0.86, 0.82, 0.78), depth / 7.0)
	k.tube(PackedVector3Array([p, mid, q]), r, r1, Color(c, g0), Color(c.lightened(0.1), g1), {"seg": 4 if depth < 3 else 3, "f0": clampf(p.y / (1.2 * size), 0, 1), "f1": clampf(q.y / (1.2 * size), 0, 1), "cap": depth > 5, "knob": 0.12})
	if depth >= 7: return
	var kids := 2 if depth < 1 or _r.randf() < 0.86 else 1
	for i in kids:
		var sp := (0.42 if kids == 2 else 0.05) * (1.0 if i == 0 else -1.0) + _r.randf_range(-0.16, 0.16) - ang * 0.10
		_twig(k, q, clampf(ang + sp, -1.9, 1.9), ln * _r.randf_range(0.74, 0.92), r1, depth + 1, size, glow)

static func _tubes() -> Dictionary:
	var k := Org.new()
	for i in 6:
		var a := TAU * i / 6.0 + 0.5 * _r.randf(); var r := 0.15 if i > 0 else 0.0; var h := _r.randf_range(0.42, 0.98) if i > 0 else 1.05; var w := 0.075 + 0.02 * _r.randf()
		var pr := PackedVector2Array([Vector2(w * 0.55, -0.06), Vector2(w * 0.72, h * 0.12), Vector2(w * 0.86, h * 0.35), Vector2(w * 0.94, h * 0.62), Vector2(w * 1.02, h * 0.86), Vector2(w * 1.12, h * 0.96), Vector2(w * 1.04, h), Vector2(w * 0.86, h * 0.97), Vector2(w * 0.74, h * 0.85), Vector2(w * 0.60, h * 0.5), Vector2(0.0, h * 0.42)])
		k.vase(pr, _v(cos(a) * r, 0, sin(a) * r), 13, func(t: float, u: float, _p: Vector3) -> Color: return (Color(0.62, 0.58, 0.50).lerp(Color(0.92, 0.88, 0.80), t * 1.4) if t < 0.62 else Color(0.80, 0.74, 0.62).lerp(Color(0.05, 0.03, 0.03), (t - 0.62) * 4.0)).darkened(0.10 * sin(u * 40.0)), {"ridges": 5.0, "amp": 0.06, "basis": Basis.from_euler(_v(sin(a) * 0.20, 0, -cos(a) * 0.20) * (1.0 if i > 0 else 0.2)), "f1": 1.0})
	return _pack(k, 1.0, _mat({"lean": 0.02, "wave": 0.008, "stream": 0.0, "tint_a": Color(0.72, 0.48, 0.88), "tint_b": Color(1.0, 0.74, 0.22), "mottle": 0.55, "rough": 0.85, "through": 0.15, "fade_from": 52.0, "fade_to": 66.0}))
static func _barrel() -> Dictionary:
	var k := Org.new(); var pr := PackedVector2Array([Vector2(0.24, -0.08), Vector2(0.33, 0.10), Vector2(0.42, 0.32), Vector2(0.47, 0.55), Vector2(0.45, 0.78), Vector2(0.38, 0.95), Vector2(0.34, 1.0), Vector2(0.29, 0.97), Vector2(0.27, 0.82), Vector2(0.22, 0.55), Vector2(0.0, 0.42)])
	k.vase(_round(pr, 22), Vector3.ZERO, 48, func(t: float, u: float, _p: Vector3) -> Color: return (Color(0.36, 0.20, 0.15).lerp(Color(0.62, 0.40, 0.30), t * 1.3 + 0.35 * sin(u * TAU * 12.0)) if t < 0.62 else Color(0.40, 0.24, 0.18).lerp(Color(0.03, 0.02, 0.02), (t - 0.62) * 4.0)), {"ridges": 12.0, "amp": 0.075})
	return _pack(k, 1.0, _mat({"lean": 0.0, "wave": 0.0, "stream": 0.0, "tint_a": Color(1.0, 0.9, 0.85), "tint_b": Color(0.85, 1.0, 0.85), "mottle": 0.6, "rough": 0.9, "through": 0.05, "fade_from": 52.0, "fade_to": 66.0}))
static func _stag() -> Dictionary:
	var k := Org.new()
	for i in 7: var a := TAU * i / 7.0; _horn(k, _v(cos(a) * 0.07, -0.05, sin(a) * 0.07), _v(cos(a) * 0.75, 1.0, sin(a) * 0.75).normalized(), 0.24, 0.036, 0)
	return _pack(k, 0.7, _mat({"lean": 0.0, "wave": 0.0, "stream": 0.0, "tint_a": Color(1.0, 0.84, 0.62), "tint_b": Color(0.70, 0.82, 1.0), "mottle": 0.4, "rough": 0.8, "through": 0.1, "fade_from": 48.0, "fade_to": 62.0}))
static func _horn(k: Org, p: Vector3, d: Vector3, ln: float, r: float, depth: int) -> void:
	var q := p + d * ln; var t0 := clampf(depth / 3.0, 0, 1); var c0 := Color(0.45, 0.34, 0.26).lerp(Color(0.80, 0.68, 0.55), t0)
	k.tube(PackedVector3Array([p, p.lerp(q, 0.5) + _v(0, 0.012, 0), q]), r, r * 0.72, c0, c0.lerp(Color(0.95, 0.92, 0.88), 0.5 if depth >= 2 else 0.15), {"seg": 6, "cap": true, "knob": 0.10})
	if depth >= 3: return
	for i in 2 if depth > 0 else 3:
		var ax := Vector3.UP.rotated(Vector3.RIGHT, _r.randf_range(-1.0, 1.0)).rotated(Vector3.FORWARD, _r.randf_range(-1.0, 1.0)); var e := (d + ax * 0.8 + _v(_r.randf_range(-0.6, 0.6), 0.15, _r.randf_range(-0.6, 0.6))).normalized()
		_horn(k, p.lerp(q, 0.62 + 0.36 * i), e, ln * _r.randf_range(0.62, 0.86), r * 0.74, depth + 1)
static func _plate() -> Dictionary:
	var k := Org.new()
	for i in 3:
		var y := 0.24 + i * 0.17; var w := 0.72 - i * 0.17; var o := _v(0.14 * sin(i * 2.6), 0, 0.14 * cos(i * 2.1))
		var pr := PackedVector2Array([Vector2(0.10, -0.08 if i == 0 else y - 0.16), Vector2(0.075, y - 0.09), Vector2(0.16, y - 0.04), Vector2(w * 0.6, y - 0.005), Vector2(w, y + 0.045), Vector2(w * 0.985, y + 0.062), Vector2(w * 0.6, y + 0.030), Vector2(w * 0.25, y + 0.022), Vector2(0.0, y + 0.03)])
		k.vase(pr, o, 34, func(t: float, u: float, p: Vector3) -> Color: return Color(0.34, 0.24, 0.17) if t < 0.45 else Color(0.62, 0.46, 0.28).lerp(Color(0.90, 0.84, 0.68), smoothstep(0.55, 0.72, Vector2(p.x, p.z).length() / 0.72) * 0.8).darkened(0.12 + 0.12 * sin(u * 120.0)), {"ridges": 3.0 + i, "amp": 0.13, "basis": Basis.from_euler(_v(0.06 * i, 0, 0.05))})
	return _pack(k, 0.7, _mat({"lean": 0.0, "wave": 0.0, "stream": 0.0, "tint_a": Color(1.0, 0.95, 0.8), "tint_b": Color(0.78, 1.0, 0.78), "mottle": 0.5, "rough": 0.85, "through": 0.05, "fade_from": 52.0, "fade_to": 66.0}))
static func _whip() -> Dictionary:
	var k := Org.new()
	for i in 8:
		var a := TAU * i / 8.0 + _r.randf(); var h := _r.randf_range(1.0, 2.3); var o := _v(cos(a), 0, sin(a)); var c := Color(0.62, 0.30, 0.16).lerp(Color(0.78, 0.58, 0.26), _r.randf()); var pts := PackedVector3Array()
		for j in 12: var t := j / 11.0; pts.append(o * (0.05 + 0.42 * t * t) + _v(sin(t * 7.0 + i) * 0.05, h * t - 0.04, cos(t * 6.0 + i) * 0.05))
		k.tube(pts, 0.017, 0.007, c.darkened(0.2), c, {"seg": 5, "f1": h / 2.3, "knob": 0.22})
	return _pack(k, 2.2, _mat({"lean": 0.22, "wave": 0.05, "wave_len": 1.1, "stream": 0.0, "tint_a": Color(1.0, 0.85, 0.75), "tint_b": Color(0.9, 1.0, 0.7), "mottle": 0.5, "through": 0.2, "fade_from": 50.0, "fade_to": 64.0}))
static func _anemone() -> Dictionary:
	var k := Org.new()
	k.vase(PackedVector2Array([Vector2(0.13, -0.05), Vector2(0.105, 0.04), Vector2(0.095, 0.16), Vector2(0.12, 0.25), Vector2(0.16, 0.29), Vector2(0.12, 0.30), Vector2(0.03, 0.27), Vector2(0.0, 0.25)]), Vector3.ZERO, 18, func(t: float, u: float, _p: Vector3) -> Color: return Color(0.42, 0.20, 0.17).lerp(Color(0.80, 0.52, 0.42), t).darkened(0.12 * sin(u * TAU * 9.0)), {"f1": 0.3})
	for i in 52:
		var ring := i % 3; var a := i * 2.39996; var r := 0.15 - ring * 0.033; var o := _v(cos(a), 0, sin(a)); var ln := 0.24 - ring * 0.035; var p := o * r + _v(0, 0.288, 0); var c := Color(0.86, 0.66, 0.55)
		k.tube(PackedVector3Array([p, p + o * ln * (0.45 - ring * 0.12) + _v(0, ln * 0.45, 0), p + o * ln * (0.85 - ring * 0.22) + _v(0, ln * (0.62 + ring * 0.15), 0)]), 0.0125, 0.0045, c.darkened(0.25), Color(0.98, 0.90, 0.80), {"seg": 4, "n": 3, "f0": 0.3, "f1": 1.0})
		for q in range(k.verts.size() - 17, k.verts.size()): k.uv2s[q].y = k.uv2s[q].x - 0.3
	return _pack(k, 0.5, _mat({"lean": 0.10, "wave": 0.10, "wave_len": 4.0, "stream": 0.10, "tint_a": Color(1.0, 0.82, 0.76), "tint_b": Color(0.72, 1.0, 0.72), "through": 0.5, "rough": 0.4, "shy": 0.12, "fade_from": 40.0, "fade_to": 52.0}))
static func _lily() -> Dictionary:
	var k := Org.new(); var c := Color(0.62, 0.48, 0.30); var top := 0.95; var pts := PackedVector3Array()
	for j in 9: var t := j / 8.0; pts.append(_v(0.07 * sin(t * 3.0), top * t - 0.04, 0.03 * t))
	k.tube(pts, 0.014, 0.012, c.darkened(0.35), c, {"seg": 5, "f1": 0.7, "knob": 0.2}); var hub := pts[8]
	for i in 14:
		var a := TAU * i / 14.0; var o := _v(cos(a), 0, sin(a)); var arm := PackedVector3Array()
		for j in 8: var t := j / 7.0; arm.append(hub + o * (0.02 + 0.27 * sin(t * 1.75) + 0.05 * t * t) + _v(0, 0.03 + 0.36 * t - 0.12 * t * t * t, 0))
		k.tube(arm, 0.009, 0.003, c, c.lightened(0.25), {"seg": 4, "f0": 0.7, "f1": 1.0})
		for j in range(1, 8): for s: float in [1.0, -1.0]:                                # pinnules make it feathery
			var d := (_v(-o.z, 0, o.x) * s + o * 0.4 + _v(0, 0.35, 0)).normalized(); var h := 0.7 + 0.3 * j / 7.0
			k.leaf(arm[j], d, (arm[mini(j + 1, 7)] - arm[j - 1]).normalized(), 0.115 * (1.1 - j / 9.0), 0.026, c.lightened(0.1), c.lightened(0.4), {"seg": 1, "h0": h, "h1": h, "b1": 0.6, "wide": 0.4, "droop": 0.0})
	return _pack(k, 1.4, _mat({"lean": 0.10, "wave": 0.03, "wave_len": 1.4, "stream": 0.08, "tint_a": Color(1.0, 0.86, 0.55), "tint_b": Color(0.95, 0.60, 0.60), "through": 0.4, "fade_from": 44.0, "fade_to": 56.0}))
static func _pen() -> Dictionary:
	var k := Org.new(); var c := Color(0.55, 0.30, 0.26); var pts := PackedVector3Array(); var top := 1.05
	for j in 10: var t := j / 9.0; pts.append(_v(0, top * t - 0.06, 0.16 * t * t))
	k.tube(pts, 0.024, 0.007, Color(0.80, 0.62, 0.48, 0.0), Color(0.85, 0.72, 0.6, 0.55), {"seg": 6, "f1": 1.0, "pow": 0.7})
	for j in 20: for s: float in [1.0, -1.0]:
		var t := 0.26 + 0.70 * j / 19.0; var p := _v(0, top * t - 0.06, 0.16 * t * t); var w := 0.30 * sin((t - 0.18) / 0.86 * PI) + 0.03
		k.fin(PackedVector3Array([p, p + _v(0, 0.030, 0.008)]), PackedVector3Array([p + _v(s * w, w * 0.62, 0.05), p + _v(s * w * 0.82, w * 0.62 + 0.055, 0.06)]), Color(c.lightened(0.05), 0.0), Color(c.lightened(0.30), 0.74), {"nu": 1, "nv": 4, "rays": 1.0, "bulge": _v(0, -0.028, 0), "part": t})
		for q in range(k.verts.size() - 10, k.verts.size()): var v := k.uv2s[q]; k.uv2s[q] = Vector2(t, v.x * 0.5)
	return _pack(k, 1.0, _mat({"lean": 0.12, "wave": 0.03, "wave_len": 1.5, "stream": 0.06, "tint_a": Color(1.0, 0.8, 0.85), "tint_b": Color(0.8, 0.85, 1.0), "through": 0.5, "glow_energy": 0.5, "glow_color": Color(0.25, 0.80, 1.0), "fade_from": 44.0, "fade_to": 56.0}))
static func _glass() -> Dictionary:
	var k := Org.new(); var c := Color(0.80, 0.84, 0.82)
	for q in 3:
		var a0 := TAU * q / 3.0; var o := _v(cos(a0), 0, sin(a0)) * 0.16; var h := 0.95 - q * 0.22; var tilt := _v(cos(a0), 0, sin(a0)) * 0.20; var n := 14; var rows := 9
		var at := func(i: float, j: float) -> Vector3: var t := j / rows; var r := 0.05 + 0.105 * sin(t * 2.25) ; var a := TAU * i / n; return o + _v(cos(a) * r, h * t - 0.03, sin(a) * r) + tilt * t
		for i in n:                                                                          # two sets of spirals: a woven basket
			for w: float in [1.0, -1.0]:
				var pts := PackedVector3Array(); for j in rows + 1: pts.append(at.call(i + w * j * 0.55, j))
				k.tube(pts, 0.0062, 0.0046, Color(c, 0.04), Color(c, 0.55), {"seg": 3, "f1": h / 0.95, "cap": false})
		for j in range(1, rows + 1, 2):
			var pts := PackedVector3Array(); for i in n + 1: pts.append(at.call(i, j))
			k.tube(pts, 0.005, 0.005, Color(c, 0.05 + 0.05 * j), Color(c, 0.05 + 0.05 * j), {"seg": 3, "f0": h * j / rows, "f1": h * j / rows, "cap": false})
	return _pack(k, 0.95, _mat({"lean": 0.02, "wave": 0.006, "stream": 0.0, "tint_a": Color(0.9, 1.0, 1.0), "tint_b": Color(1.0, 0.95, 0.85), "rough": 0.22, "through": 0.7, "mottle": 0.15, "glow_energy": 1.2, "glow_color": Color(0.35, 0.95, 0.75), "fade_from": 44.0, "fade_to": 56.0}))
static func _worms() -> Dictionary:
	var k := Org.new()
	for i in 19:
		var a := i * 2.39996; var r := 0.052 * sqrt(i) * 1.55; var lean := _v(cos(a), 0, sin(a)); var h := _r.randf_range(0.65, 1.45) * (1.12 - r); var b := lean * r; var pts := PackedVector3Array()
		for j in 7: var t := j / 6.0; pts.append(b + lean * r * 0.9 * t * t + _v(sin(t * 5.0 + i) * 0.03, h * t - 0.06, cos(t * 4.0 + i * 2.0) * 0.03))
		k.tube(pts, 0.022, 0.030, Color(0.50, 0.44, 0.34), Color(0.90, 0.88, 0.80), {"seg": 7, "f1": 0.5 * h / 1.45, "knob": 0.09, "cap": false}); var top := pts[6]; var up := (pts[6] - pts[5]).normalized(); var h0 := 0.5 * h / 1.45
		k.tube(PackedVector3Array([top - up * 0.05, top + up * 0.02, top + up * 0.075]), 0.024, 0.017, Color(0.80, 0.62, 0.52), Color(0.62, 0.05, 0.04), {"seg": 6, "f0": h0, "f1": h0}); var m := k.mark()
		for q in 11: var u := TAU * q / 11.0; var o := _v(cos(u), 0, sin(u)); k.leaf(top + up * 0.05 + o * 0.012, (up * 1.5 + o * 0.62).normalized(), _v(-sin(u), 0, cos(u)), 0.20 + 0.05 * sin(q * 5.0), 0.044, Color(0.42, 0.02, 0.02), Color(0.86, 0.10, 0.07), {"seg": 3, "droop": 0.9, "h0": h0, "h1": h0, "b1": 0.8, "wide": 0.55, "ruffle": 0.2})
		for q in range(m.x, k.uv2s.size()): k.uv2s[q].y = 0.35 + k.uv2s[q].y * 0.8
	return _pack(k, 1.5, _mat({"lean": 0.03, "wave": 0.012, "wave_len": 2.0, "stream": 0.07, "tint_a": Color(1.0, 1.0, 1.0), "tint_b": Color(1.0, 0.85, 0.80), "through": 0.5, "rough": 0.6, "shy": 0.34, "mottle": 0.4, "fade_from": 52.0, "fade_to": 66.0}))
static func _stalk() -> Dictionary:
	var k := Org.new()
	for i in 5:
		var a := TAU * i / 5.0 + 0.6 * i; var h := 2.4 - i * 0.34; var o := _v(cos(a), 0, sin(a)); var pts := PackedVector3Array()
		for j in 11: var t := j / 10.0; pts.append(o * (0.06 + 0.16 * t + 0.34 * smoothstep(0.72, 1.0, t)) + _v(sin(t * 5.0 + i) * 0.03, h * (sin(minf(t * 1.22, 1.0) * PI * 0.5) - 0.16 * smoothstep(0.80, 1.0, t)) - 0.05, 0))
		var hh := h / 2.4; k.tube(pts, 0.022, 0.006, Color(0.24, 0.20, 0.22, 0.0), Color(0.50, 0.46, 0.50, 0.12), {"seg": 5, "f1": hh, "pow": 0.6}); var tip := pts[10]
		k.ball(tip + _v(0, -0.045, 0), 0.040, Vector3.DOWN, Color(0.62, 0.80, 0.95, 0.90), 0.0, 9, 7, _v(1, 1.35, 1), hh)
		for q in 6: var u := TAU * q / 6.0; k.leaf(tip + _v(cos(u) * 0.022, -0.075, sin(u) * 0.022), _v(cos(u) * 0.35, -1, sin(u) * 0.35), _v(-sin(u), 0, cos(u)), 0.13, 0.007, Color(0.6, 0.8, 0.95, 0.5), Color(0.6, 0.8, 0.95, 0.05), {"seg": 3, "h0": hh, "h1": hh, "b1": 0.4, "droop": 0.2})
	return _pack(k, 2.3, _mat({"lean": 0.12, "wave": 0.03, "wave_len": 0.9, "stream": 0.10, "tint_a": Color(0.75, 0.95, 1.0), "tint_b": Color(0.85, 0.75, 1.0), "through": 0.3, "glow_energy": 2.6, "glow_color": Color(0.40, 0.72, 1.0), "fade_from": 52.0, "fade_to": 66.0}))

# ------------------------------------------------------------------------------------------------- caves, seeps, the wall, the town
static func _grow_mat(shader: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://world/creatures/%s.gdshader" % shader); m.set_shader_parameter("noise_tex", Animals.noise())
	for k in p: m.set_shader_parameter(k, p[k])
	return m

## Glow-worm curtain: larvae on a cave roof, each letting down threads of sticky beads. The threads run along +Y from the origin;
## cave_life.gd turns +Y straight down and lays X and Z along the roof, so that they hang. UV2.x = how far down, COLOR.a = glow.
static func _glow_worms() -> Dictionary:
	var k := Org.new(); var silk := Color(0.80, 0.86, 0.84)
	for i in 30:
		var t0 := k.verts.size()
		var a := _r.randf() * TAU; var r := 0.28 * sqrt(_r.randf()); var top := _v(cos(a) * r, 0.0, sin(a) * r); var ln := _r.randf_range(0.25, 1.7) * (1.0 if _r.randf() < 0.8 else 0.5)
		var at := func(t: float) -> Vector3: return top + _v(0.006 * sin(t * 7.0 + i), ln * t, 0.006 * cos(t * 6.0 + i))
		var pts := PackedVector3Array()
		for j in 8: pts.append(at.call(j / 7.0))
		k.tube(pts, 0.0011, 0.0007, Color(silk, 0.07), Color(silk, 0.12), {"seg": 3, "f0": 0.0, "f1": ln / 1.7, "cap": false})
		var beads := 3 + int(ln * 5.0)
		for j in beads:
			var t := (j + 0.5 + _r.randf() * 0.4) / beads; var b0 := k.verts.size()
			k.ball(at.call(t), _r.randf_range(0.0034, 0.0066) * (1.0 + 0.4 * t), Vector3.UP, Color(0.78, 0.98, 0.92, Org.GLOW * _r.randf_range(0.55, 1.0)), Org.SKIN, 4, 2, _v(1, 1.4, 1))
			for q in range(b0, k.verts.size()): k.uv2s[q] = Vector2(ln * t / 1.7, 0.0)
		if i % 3 == 0:                                                                     # the larva itself, lying in its silk on the roof
			var b0 := k.verts.size(); k.ball(top + _v(0, 0.005, 0), 0.0055, _v(cos(a), 0.1, sin(a)), Color(0.82, 1.0, 0.95, Org.GLOW), Org.SKIN, 6, 3, _v(1, 0.6, 2.8))
			for q in range(b0, k.verts.size()): k.uv2s[q] = Vector2.ZERO
		for q in range(t0, k.verts.size()): k.uvs[q] = Vector2((i + 0.5) / 30.0, 0.0)          # which thread: the shader keeps a different few per curtain
	return _pack(k, 1.7, _grow_mat("glow_threads", {"fade_from": 34.0, "fade_to": 46.0}))

## Bacteria mat: a fuzzy skin with a frayed edge (bacteria.gdshader frays it) and a few streamers. UV.y runs 0 at the centre to 1 at the rim.
static func _bacteria() -> Dictionary:
	var k := Org.new(); var rings := 6; var seg := 24; var rim := PackedFloat32Array()
	for j in seg: rim.append(0.55 * (0.78 + 0.22 * sin(j * 0.9 + 1.3) * sin(j * 0.37) + 0.1 * _r.randf()))
	k.verts.append(_v(0, 0.016, 0)); k.cols.append(Color(0.95, 0.62, 0.30, 0.85)); k.uvs.append(Vector2(0.5, 0.0)); k.uv2s.append(Vector2.ZERO)
	for i in range(1, rings + 1):
		var f := float(i) / rings
		for j in seg:
			var a := TAU * j / seg; var r := rim[j] * f; var y := 0.016 * (1.0 - f * f) + 0.006 * sin(a * 5.0 + f * 9.0) * (1.0 - f) - 0.004 * f
			k.verts.append(_v(cos(a) * r, y, sin(a) * r)); k.cols.append(Color(0.95, 0.62, 0.30, 0.85).lerp(Color(0.70, 0.40, 0.22, 0.25), f)); k.uvs.append(Vector2(float(j) / seg, f)); k.uv2s.append(Vector2.ZERO)
	for j in seg: k._tri(0, 1 + j, 1 + (j + 1) % seg)
	for i in rings - 1: for j in seg:
		var a := 1 + i * seg + j; var b := 1 + (i + 1) * seg + j; var b1 := 1 + (i + 1) * seg + (j + 1) % seg; var a1 := 1 + i * seg + (j + 1) % seg
		k._tri(a, b, b1); k._tri(a, b1, a1)
	for i in 14:                                                                           # streamers stand up and wave
		var a := _r.randf() * TAU; var r := 0.32 * sqrt(_r.randf()); var ln := _r.randf_range(0.05, 0.15); var p := _v(cos(a) * r, 0.008, sin(a) * r); var b := _r.randf() * TAU
		k.leaf(p, _v(cos(a) * 0.3, 1.0, sin(a) * 0.3), _v(cos(b), 0, sin(b)), ln, 0.014, Color(0.92, 0.66, 0.36, 0.5), Color(1.0, 0.86, 0.62, 0.9), {"seg": 3, "droop": 0.5, "h0": 0.05, "h1": 1.0, "b1": 1.0, "wide": 0.3})
	return _pack(k, 0.15, _grow_mat("bacteria", {"fade_from": 34.0, "fade_to": 46.0}))

## Seep mussels: long dark shells standing half in the mud round a cold seep, a clump half a metre across.
static func _mussels() -> Dictionary:
	var k := Org.new()
	for i in 26:
		var a := _r.randf() * TAU; var r := 0.30 * sqrt(_r.randf()); var at := _v(cos(a) * r, -0.035, sin(a) * r); var up := _v(_r.randf_range(-0.55, 0.55), 1.0, _r.randf_range(-0.55, 0.55)).normalized()
		var ln := _r.randf_range(0.10, 0.17); var yaw := _r.randf() * TAU; var g := _r.randf(); var m := k.mark()
		k.loft([[0.0, 0.0, 0.003, 0.004, 0.004, 1], [ln * 0.15, 0.0, ln * 0.13, ln * 0.16, ln * 0.12, 0.9], [ln * 0.5, 0.0, ln * 0.17, ln * 0.22, ln * 0.18, 0.85], [ln * 0.85, 0.0, ln * 0.14, ln * 0.20, ln * 0.15, 0.85], [ln, 0.0, ln * 0.02, ln * 0.03, ln * 0.03, 1]], 7, 8,
			func(t: float, _a: float, _p: Vector3) -> Color: return Color(0.30, 0.25, 0.14).lerp(Color(0.62, 0.52, 0.30), smoothstep(0.75, 0.1, t) * (0.4 + 0.4 * g) + 0.10 * sin(t * 40.0)))      # brown skin over the shell
		k.place(m, Transform3D(Basis(Quaternion(Vector3.BACK, up)) * Basis(Vector3.BACK, yaw), at))
	return _pack(k, 0.2, _mat({"lean": 0.0, "wave": 0.0, "stream": 0.0, "tint_a": Color(1.0, 1.0, 1.0), "tint_b": Color(0.85, 0.9, 1.0), "mottle": 0.3, "rough": 0.32, "through": 0.02, "fade_from": 40.0, "fade_to": 52.0}))

## Glass sponge reef: chimneys of fused silica up to two metres tall. glass_reef.gdshader draws the lattice and cuts the holes.
static func _glass_reef() -> Dictionary:
	var k := Org.new()
	for q in 7:
		var a := TAU * q / 7.0 + _r.randf() * 0.6; var d := 0.0 if q == 0 else _r.randf_range(0.35, 0.8); var o := _v(cos(a) * d, -0.05, sin(a) * d); var h := 2.3 if q == 0 else _r.randf_range(0.9, 2.0); var w := _r.randf_range(0.14, 0.24)
		var pr := PackedVector2Array([Vector2(w * 0.6, 0.0), Vector2(w * 0.8, h * 0.15), Vector2(w, h * 0.45), Vector2(w * 1.15, h * 0.8), Vector2(w * 1.25, h * 0.97), Vector2(w * 1.18, h), Vector2(w * 1.05, h * 0.96), Vector2(w * 0.9, h * 0.75), Vector2(w * 0.75, h * 0.4), Vector2(0.0, h * 0.3)])
		var tilt := Basis.from_euler(_v(sin(a) * 0.22, 0, -cos(a) * 0.22) * (0.0 if q == 0 else 1.0)); var v0 := k.verts.size()
		k.vase(_round(pr, 14), o, 18, func(t: float, _u: float, _p: Vector3) -> Color: return Color(0.80, 0.80, 0.74, 0.0).lerp(Color(0.95, 0.95, 0.90, 0.0), t), {"ridges": 3.0, "amp": 0.10, "basis": tilt, "f1": h / 2.3})
		var ph := _r.randf() * TAU
		for i in range(v0, k.verts.size()):                                                # no two chimneys alike: a slow lean and a wobble
			var y := (k.verts[i] - o).y; k.verts[i] += _v(sin(y * 2.3 + ph) * 0.05 * y, 0, cos(y * 1.9 + ph) * 0.04 * y)
		if q > 0 and _r.randf() < 0.7:                                                     # a bud grown out of the side and up
			var bh := h * _r.randf_range(0.35, 0.55); var bw := w * 0.55; var at := o + tilt * _v(cos(a) * w, h * _r.randf_range(0.25, 0.5), sin(a) * w)
			var bp := PackedVector2Array([Vector2(bw * 0.7, 0.0), Vector2(bw, bh * 0.5), Vector2(bw * 1.2, bh * 0.95), Vector2(bw * 1.1, bh), Vector2(bw * 0.9, bh * 0.9), Vector2(0.0, bh * 0.5)])
			k.vase(_round(bp, 8), at, 12, func(t: float, _u: float, _p: Vector3) -> Color: return Color(0.86, 0.86, 0.80, 0.0).lerp(Color(0.96, 0.96, 0.92, 0.0), t), {"ridges": 3.0, "amp": 0.08, "basis": Basis.from_euler(_v(sin(a) * 0.7, 0, -cos(a) * 0.7)), "f1": (at.y + bh) / 2.3})
	return _pack(k, 2.3, _grow_mat("glass_reef", {"fade_from": 56.0, "fade_to": 70.0}))

## Plumed anemone: a white column with a crown of fine feathery tentacles in lobes.
static func _plume() -> Dictionary:
	var k := Org.new(); var h := 0.26
	k.vase(PackedVector2Array([Vector2(0.115, -0.04), Vector2(0.088, 0.04), Vector2(0.068, h * 0.55), Vector2(0.072, h * 0.85), Vector2(0.092, h * 0.95), Vector2(0.050, h), Vector2(0.0, h * 0.97)]), Vector3.ZERO, 16,
		func(t: float, u: float, _p: Vector3) -> Color: return Color(0.90, 0.86, 0.78).lerp(Color(0.97, 0.94, 0.88), t).darkened(0.06 * sin(u * TAU * 12.0)), {"f1": 0.85})
	for i in 84:                                                               # a full round head: in lobes it looked like a hand on an arm
		var a := i * 2.39996; var f := sqrt((i + 0.5) / 84.0); var o := _v(cos(a), 0, sin(a)); var ln := 0.13 + 0.05 * _r.randf(); var p := o * 0.066 * f + _v(0, h * 0.97, 0); var b0 := k.verts.size()
		k.tube(PackedVector3Array([p, p + o * ln * 0.55 * f + _v(0, ln * 0.55, 0), p + o * ln * 1.1 * f + _v(0, ln * (1.0 - 0.8 * f * f), 0)]), 0.0052, 0.0026, Color(0.96, 0.93, 0.88), Color(1.0, 0.98, 0.94), {"seg": 3, "f0": 0.85, "f1": 1.0})
		for q in range(b0, k.verts.size()): k.uv2s[q].y = (k.uv2s[q].x - 0.85) * 2.0
	return _pack(k, h + 0.1, _mat({"lean": 0.06, "wave": 0.06, "wave_len": 3.0, "stream": 0.08, "tint_a": Color(1.0, 0.97, 0.92), "tint_b": Color(1.0, 0.88, 0.80), "through": 0.6, "rough": 0.5, "shy": 0.10, "mottle": 0.15, "fade_from": 40.0, "fade_to": 52.0}))
