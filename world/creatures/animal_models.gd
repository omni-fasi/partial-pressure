extends RefCounted
## Every animal in the sea, built once and shared. get_model(id) -> {mesh, mat, len, ...}. Metres; animals face -Z.
const Org := preload("res://world/creatures/organic.gd")
static var _cache := {}
static var _noise: ImageTexture

## Tileable value noise used by every life shader.
static func noise() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new(); n.seed = 4; n.frequency = 0.02; n.fractal_octaves = 4
		var img := n.get_seamless_image(256, 256); img.convert(Image.FORMAT_R8); img.generate_mipmaps(); _noise = ImageTexture.create_from_image(img)
	return _noise
static func shader(name: String) -> Shader: return load("res://art/shaders/%s.gdshader" % name)
static func _mat(sh: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = shader(sh); m.set_shader_parameter("noise_tex", noise())
	for k in p: m.set_shader_parameter(k, p[k])
	return m

static func get_model(id: String) -> Dictionary:
	if not _cache.has(id): _cache[id] = _build(id)
	return _cache[id]
static func clear() -> void: _cache.clear(); _noise = null

static func _v(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
static func _line(a: Vector3, b: Vector3, bow := Vector3.ZERO) -> PackedVector3Array: return PackedVector3Array([a, (a + b) * 0.5 + bow, b])
## Dark back, pale belly, soft edge between them.
static func _counter(back: Color, belly: Color, a: float, lo := 0.42, hi := 0.7) -> Color:
	var c := back.lerp(belly, smoothstep(lo, hi, a)); c.a = 0.0; return c

static func _build(id: String) -> Dictionary:
	match id:
		"shiner": return _school_fish(0.17, 0.026, 0.013, Color(0.16, 0.30, 0.34), Color(0.80, 0.86, 0.86), 0.55, {"shine": 0.85, "skin_rough": 0.35, "mottle": 0.1, "scales": 26.0})
		"chromis": return _school_fish(0.15, 0.043, 0.014, Color(0.10, 0.17, 0.42), Color(0.88, 0.60, 0.16), 0.35, {"shine": 0.15, "skin_rough": 0.45, "mottle": 0.12, "scales": 20.0}, true)
		"lampfish": return _school_fish(0.12, 0.022, 0.012, Color(0.05, 0.07, 0.10), Color(0.20, 0.24, 0.28), 0.5, {"shine": 0.4, "mottle": 0.1, "glow_color": Color(0.35, 0.85, 1.0), "glow_energy": 5.0}, false, true)
		"bass": return _bony({"len": 0.62, "h": 0.105, "w": 0.062, "back": Color(0.23, 0.25, 0.15), "belly": Color(0.72, 0.68, 0.52), "bars": 6.0, "bar": Color(0.10, 0.11, 0.07), "fin": Color(0.42, 0.33, 0.16), "eye": 0.0165, "iris": Color(0.85, 0.55, 0.15), "fork": 0.25, "spiny": true, "gape": 1.25})
		"perch": return _bony({"len": 0.36, "h": 0.078, "w": 0.036, "back": Color(0.62, 0.22, 0.08), "belly": Color(0.90, 0.72, 0.48), "bars": 4.0, "bar": Color(0.93, 0.86, 0.72), "fin": Color(0.85, 0.42, 0.10), "eye": 0.0125, "iris": Color(0.9, 0.8, 0.3), "fork": 0.75, "spiny": true, "gape": 0.8})
		"rattail": return _rattail()
		"ray": return _ray()
		"crab": return _crab(Color(0.34, 0.16, 0.09), Color(0.72, 0.52, 0.34), 0.35)
		"vent_crab": return _crab(Color(0.80, 0.78, 0.72), Color(0.90, 0.88, 0.84), 0.12)
		"bell_jelly": return _jelly(false)
		"crown_jelly": return _jelly(true)
		"sitter": return _sitter()
		"drover": return _drover()
		"courser": return _courser()
		"harker": return _harker()
		"tenant": return _tenant()
		"cave_shrimp": return _shrimp()
		"cave_fish": return _cave_fish()
		"cave_eel": return _eel()
		"grouper": return _grouper()
		"octopus": return _octopus()
		"siphonophore": return _siphonophore()
		"isopod": return _isopod()
		"angler": return _angler()
	push_error("no such animal: " + id); return {}

# ------------------------------------------------------------------------------------------------- fish
## Small fish for schools: few triangles, right silhouette.
static func _school_fish(l: float, h: float, w: float, back: Color, belly: Color, edge: float, mp: Dictionary, deep := false, lamps := false) -> Dictionary:
	var k := Org.new(); var z := -l * 0.5; var b := l * 0.80
	var paint := func(t: float, a: float, _p: Vector3) -> Color:
		var c := _counter(back, belly, a if not deep else t, edge - 0.12, edge + 0.14)
		if lamps and a > 0.72 and fmod(t * 11.0, 1.0) > 0.45: c.a = Org.GLOW
		return c
	k.loft([[z, 0.0, w * 0.1, h * 0.08, h * 0.08, 1], [z + b * 0.05, 0.0, w * 0.45, h * 0.36, h * 0.34, 1], [z + b * 0.22, 0, w * 0.95, h * 0.82, h * 0.8, 1], [z + b * 0.42, 0, w, h, h, 1],
		[z + b * 0.72, 0, w * 0.6, h * 0.62, h * 0.6, 1], [z + b, 0, w * 0.15, h * 0.24, h * 0.24, 1]], 9, 8, paint)
	var e := z + b * 0.97; var fc := belly.lerp(back, 0.35) if not deep else belly
	k.fin(_line(_v(0, h * 0.2, e), _v(0, 0, e + 0.004)), _line(_v(0, h * 1.15, e + l * 0.24), _v(0, h * 0.1, e + l * 0.12)), fc, fc.darkened(0.2), {"nu": 3, "nv": 2, "rays": 5.0})
	k.fin(_line(_v(0, 0, e + 0.004), _v(0, -h * 0.2, e)), _line(_v(0, -h * 0.1, e + l * 0.12), _v(0, -h * 1.15, e + l * 0.24)), fc, fc.darkened(0.2), {"nu": 3, "nv": 2, "rays": 5.0})
	k.fin(_line(_v(0, h * 0.95, z + b * 0.36), _v(0, h * 0.66, z + b * 0.72)), _line(_v(0, h * 1.75, z + b * 0.52), _v(0, h * 0.95, z + b * 0.80)), fc, fc.darkened(0.15), {"nu": 3, "nv": 2, "rays": 6.0})
	k.fin(_line(_v(0, -h * 0.8, z + b * 0.55), _v(0, -h * 0.5, z + b * 0.82)), _line(_v(0, -h * 1.4, z + b * 0.66), _v(0, -h * 0.8, z + b * 0.9)), fc, fc.darkened(0.15), {"nu": 3, "nv": 2, "rays": 5.0})
	var m := k.mark()
	k.fin(_line(_v(w * 0.85, -h * 0.15, z + b * 0.27), _v(w * 0.85, -h * 0.4, z + b * 0.29)), _line(_v(w * 2.1, -h * 0.35, z + b * 0.47), _v(w * 1.7, -h * 0.75, z + b * 0.43)), fc, fc.lightened(0.1), {"nu": 2, "nv": 2, "rays": 4.0})
	k.ball(_v(w * 0.55, h * 0.14, z + b * 0.12), h * (0.24 if not lamps else 0.32), _v(1, 0.1, -0.2), Color(0.6, 0.6, 0.55), Org.EYE, 6, 4)
	k.mirror(m)
	mp.merge({"body_len": l, "head_z": z, "iris": Color(0.75, 0.72, 0.6), "mottle_scale": 6.0, "bump": 0.15, "cover_z": z + b * 0.24, "cover_h": h * 0.7})
	return {"mesh": k.mesh(), "mat": _mat("fish_school", mp), "len": l, "tris": k.tris()}

## A proper bony fish: head with a working jaw, gill cover, rayed fins, scales.
static func _bony(p: Dictionary) -> Dictionary:
	var k := Org.new(); var l: float = p.len; var h: float = p.h; var w: float = p.w; var z := -l * 0.42; var b := l * 0.80; var g: float = p.gape
	var back: Color = p.back; var belly: Color = p.belly; var bar: Color = p.bar; var bars: float = p.bars; var fc: Color = p.fin
	var paint := func(t: float, a: float, q: Vector3) -> Color:
		var c := _counter(back, belly, a, 0.38, 0.78)
		var s := sin(t * bars * TAU + sin(a * 6.0) * 0.5); c = c.lerp(bar, smoothstep(0.35, 0.8, s) * smoothstep(0.85, 0.45, a) * smoothstep(0.2, 0.3, t) * 0.75)
		if t < 0.13 and a > 0.55 and q.y < 0.0: c = Color(0.42, 0.14, 0.12)               # roof of the mouth
		c.a = 0.0; return c
	k.loft([[z, h * 0.02, w * 0.12, h * 0.05, h * 0.02, 1], [z + b * 0.03, h * 0.02, w * 0.42, h * 0.22, h * 0.03, 1], [z + b * 0.10, h * 0.03, w * 0.68, h * 0.50, h * 0.06, 0.95], [z + b * 0.155, h * 0.02, w * 0.82, h * 0.68, h * 0.40, 1],
		[z + b * 0.26, 0, w * 0.98, h * 0.92, h * 0.86, 1], [z + b * 0.40, 0, w, h, h, 1], [z + b * 0.62, 0, w * 0.80, h * 0.83, h * 0.80, 1], [z + b * 0.84, 0, w * 0.40, h * 0.44, h * 0.40, 1], [z + b, 0, w * 0.13, h * 0.31, h * 0.30, 1]], 30, 18, paint)
	var jp := func(t: float, a: float, _q: Vector3) -> Color:
		var c := belly.darkened(0.12).lerp(back, smoothstep(0.75, 0.35, a) * 0.5) if a > 0.3 else Color(0.45, 0.16, 0.13); c = c.lerp(belly, t * 0.2); c.a = 0.0; return c
	var jl := b * 0.18 * g
	k.loft([[z - 0.004 * g, -h * 0.03, w * 0.10, h * 0.02, h * 0.05, 1], [z + jl * 0.15, -h * 0.05, w * 0.40, h * 0.02, h * 0.16, 1], [z + jl * 0.55, -h * 0.07, w * 0.64, h * 0.03, h * 0.34, 1], [z + jl, -h * 0.08, w * 0.74, h * 0.05, h * 0.55, 1], [z + jl * 1.3, -h * 0.08, w * 0.6, h * 0.05, h * 0.6, 1]], 9, 14, jp, Org.SKIN + Org.JAW)
	var e := z + b * 0.975; var th := h * 1.12; var fk: float = p.fork
	for s: float in [1.0, -1.0]:                                                          # tail in two lobes with rays
		k.fin(_line(_v(0, s * h * 0.29, e), _v(0, 0, e + l * 0.012)), _line(_v(0, s * th, e + l * 0.20), _v(0, 0, e + l * (0.20 - 0.12 * fk)), _v(0, s * th * 0.04, l * 0.02 * (1.0 - fk))), fc.darkened(0.15), fc, {"nu": 9, "nv": 6, "rays": 9.0, "scallop": 0.035})
	if p.spiny:
		k.fin(_line(_v(0, h * 0.90, z + b * 0.27), _v(0, h * 0.86, z + b * 0.60), _v(0, h * 0.10, 0)), _line(_v(0, h * 1.32, z + b * 0.33), _v(0, h * 1.22, z + b * 0.66), _v(0, h * 0.42, 0)), fc.darkened(0.3), fc, {"nu": 27, "nv": 4, "rays": 9.0, "scallop": 0.26, "flex": 0.3})
	k.fin(_line(_v(0, h * 0.84, z + b * 0.61), _v(0, h * 0.45, z + b * 0.86), _v(0, h * 0.03, 0)), _line(_v(0, h * 1.52, z + b * 0.72), _v(0, h * 0.86, z + b * 0.99), _v(0, h * 0.16, 0)), fc.darkened(0.2), fc.lightened(0.1), {"nu": 16, "nv": 4, "rays": 11.0, "scallop": 0.04, "flex": 0.5})
	k.fin(_line(_v(0, -h * 0.80, z + b * 0.62), _v(0, -h * 0.42, z + b * 0.85), _v(0, -h * 0.03, 0)), _line(_v(0, -h * 1.36, z + b * 0.74), _v(0, -h * 0.80, z + b * 0.98), _v(0, -h * 0.10, 0)), fc.darkened(0.2), fc.lightened(0.1), {"nu": 13, "nv": 4, "rays": 8.0, "scallop": 0.04, "flex": 0.5})
	var m := k.mark()
	k.fin(_line(_v(w * 0.95, -h * 0.20, z + b * 0.285), _v(w * 0.90, -h * 0.40, z + b * 0.295)), _line(_v(w * 2.0, -h * 0.06, z + b * 0.44), _v(w * 1.5, -h * 0.84, z + b * 0.41), _v(w * 0.15, 0, b * 0.05)), fc, fc.lightened(0.18), {"nu": 12, "nv": 5, "rays": 11.0, "scallop": 0.04, "round": 0.3, "bulge": _v(w * 0.18, 0, 0), "flex": 0.7})
	k.fin(_line(_v(w * 0.35, -h * 0.88, z + b * 0.31), _v(w * 0.22, -h * 0.93, z + b * 0.38)), _line(_v(w * 0.85, -h * 1.45, z + b * 0.44), _v(w * 0.35, -h * 1.16, z + b * 0.50)), fc, fc.lightened(0.1), {"nu": 7, "nv": 4, "rays": 6.0, "scallop": 0.06, "flex": 0.4})
	var er: float = p.eye; k.ball(_v(w * 0.62, h * 0.29, z + b * 0.125), er, _v(1, 0.12, -0.25), back.lightened(0.1), Org.EYE, 14, 8)
	k.mirror(m)
	return {"mesh": k.mesh(), "len": l, "tris": k.tris(), "mat": _mat("fish", {"body_len": l, "head_z": z, "waves": 0.75, "stiffness": 2.2, "head_sway": 0.10, "jaw_pivot": _v(0, -h * 0.05, z + b * 0.17), "scales": 46.0, "shine": 0.12, "skin_rough": 0.45,
		"mottle": 0.3, "mottle_scale": 4.0, "bump": 0.35, "iris": p.iris, "cover_z": z + b * 0.265, "cover_h": h * 0.78, "translucent": 0.45, "fin_flex": 0.05})}

## Deep grenadier: big head, huge eyes, body that runs out into a whip.
static func _rattail() -> Dictionary:
	var k := Org.new(); var back := Color(0.26, 0.24, 0.27); var belly := Color(0.45, 0.42, 0.46); var fc := Color(0.20, 0.18, 0.22)
	var paint := func(t: float, a: float, q: Vector3) -> Color: return Color(0.30, 0.12, 0.14, 0) if q.z < -0.25 and a > 0.6 and q.y < 0.0 else _counter(back, belly.lerp(back, t), a)
	k.loft([[-0.36, 0.0, 0.006, 0.006, 0.004, 1], [-0.345, 0.0, 0.022, 0.018, 0.012, 1], [-0.30, 0.005, 0.042, 0.042, 0.010, 1], [-0.25, 0.0, 0.052, 0.062, 0.040, 1], [-0.17, 0, 0.055, 0.080, 0.070, 1], [-0.08, 0, 0.050, 0.082, 0.075, 1], [0.08, 0, 0.030, 0.050, 0.045, 1], [0.28, 0, 0.012, 0.024, 0.022, 1], [0.52, 0, 0.003, 0.005, 0.005, 1]], 30, 16, paint)
	k.loft([[-0.31, -0.012, 0.004, 0.003, 0.004, 1], [-0.29, -0.014, 0.026, 0.004, 0.012, 1], [-0.24, -0.016, 0.042, 0.004, 0.030, 1], [-0.19, -0.016, 0.042, 0.004, 0.046, 1]], 7, 12, func(_t: float, a: float, _p: Vector3) -> Color: return Color(0.32, 0.12, 0.13, 0) if a < 0.3 else Color(0.36, 0.33, 0.37, 0), Org.SKIN + Org.JAW)
	k.fin(_line(_v(0, 0.078, -0.13), _v(0, 0.074, -0.05)), _line(_v(0, 0.19, -0.05), _v(0, 0.10, 0.0)), fc, fc.lightened(0.15), {"nu": 9, "nv": 4, "rays": 8.0, "scallop": 0.1})
	k.fin(_line(_v(0, -0.070, -0.05), _v(0, -0.006, 0.50)), _line(_v(0, -0.125, 0.0), _v(0, -0.012, 0.53)), fc, fc.lightened(0.2), {"nu": 30, "nv": 3, "rays": 30.0, "scallop": 0.05})
	k.fin(_line(_v(0, 0.050, 0.06), _v(0, 0.005, 0.50)), _line(_v(0, 0.070, 0.10), _v(0, 0.010, 0.53)), fc, fc.lightened(0.2), {"nu": 24, "nv": 2, "rays": 24.0, "scallop": 0.05})
	var m := k.mark()
	k.fin(_line(_v(0.050, 0.01, -0.14), _v(0.048, -0.02, -0.13)), _line(_v(0.13, 0.0, 0.02), _v(0.10, -0.045, 0.01)), fc, fc.lightened(0.2), {"nu": 8, "nv": 4, "rays": 7.0, "scallop": 0.06})
	k.tube(PackedVector3Array([_v(0.012, -0.045, -0.27), _v(0.014, -0.075, -0.255), _v(0.012, -0.10, -0.23)]), 0.0022, 0.0008, belly, belly, {"seg": 4, "part": Org.FIN, "f1": 0.3})
	k.ball(_v(0.036, 0.027, -0.285), 0.021, _v(1, 0.15, -0.25), back, Org.EYE, 14, 8)
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 0.88, "tris": k.tris(), "mat": _mat("fish", {"body_len": 0.88, "head_z": -0.36, "waves": 1.15, "stiffness": 1.6, "head_sway": 0.06, "jaw_pivot": _v(0, -0.012, -0.21), "scales": 60.0, "shine": 0.2, "skin_rough": 0.5, "mottle": 0.35, "mottle_scale": 4.0, "bump": 0.3, "iris": Color(0.15, 0.35, 0.38), "cover_z": -0.165, "cover_h": 0.055})}

static func _ray() -> Dictionary:
	var k := Org.new(); var back := Color(0.10, 0.12, 0.15); var belly := Color(0.82, 0.82, 0.78)
	k.loft([[-0.66, 0.0, 0.10, 0.02, 0.02, 1.3], [-0.60, 0.0, 0.21, 0.055, 0.040, 1.5], [-0.42, 0.0, 0.46, 0.11, 0.07, 2.1], [-0.18, 0.0, 0.92, 0.145, 0.085, 2.5], [0.02, 0.0, 1.28, 0.140, 0.080, 2.6], [0.12, 0.0, 1.33, 0.130, 0.075, 2.6], [0.30, 0.0, 1.02, 0.110, 0.065, 2.4], [0.50, 0.0, 0.52, 0.080, 0.050, 2.1], [0.66, 0.0, 0.17, 0.050, 0.035, 1.5], [0.76, 0.0, 0.035, 0.028, 0.025, 1.0]], 34, 36,
		func(_t: float, a: float, p: Vector3) -> Color: var c := _counter(back, belly, a, 0.49, 0.53); return c.darkened(0.35 * smoothstep(0.9, 1.3, absf(p.x))))
	for i in k.verts.size(): var v := k.verts[i]; var x := absf(v.x); k.verts[i] = _v(v.x, v.y + 0.03 * x, v.z + 0.20 * pow(x, 1.8))      # sweep the tips back
	var tail := PackedVector3Array([_v(0, 0.0, 0.72), _v(0, 0.01, 1.2), _v(0, 0.03, 1.8), _v(0, 0.0, 2.5)])
	k.tube(tail, 0.026, 0.003, back, back.lightened(0.1), {"seg": 6, "n": 14, "part": Org.FIN, "f1": 0.8, "pow": 0.6})
	k.fin(_line(_v(0, 0.045, 0.62), _v(0, 0.025, 0.78)), _line(_v(0, 0.13, 0.76), _v(0, 0.10, 0.83)), back, back, {"thick": 0.01, "nu": 6, "nv": 3, "flex": 0.1})
	var m := k.mark()
	k.fin(_line(_v(0.055, 0.0, -0.655), _v(0.225, 0.0, -0.585)), _line(_v(0.13, -0.022, -0.80), _v(0.205, -0.03, -0.755)), back, back.lightened(0.06), {"thick": 0.022, "nu": 8, "nv": 5, "bulge": _v(0.035, 0.012, 0), "flex": 0.03, "round": 0.2})
	k.ball(_v(0.215, 0.018, -0.565), 0.034, _v(1, 0.15, -0.35), back.lightened(0.15), Org.EYE, 12, 8)
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 1.5, "tris": k.tris(), "mat": _mat("fish", {"body_len": 1.4, "head_z": -0.66, "waves": 0.3, "stiffness": 2.0, "head_sway": 0.0, "wing_span": 1.15, "wing_root": 0.16, "mottle": 0.2, "mottle_scale": 1.6, "spots": 9.0, "skin_rough": 0.42, "bump": 0.2, "iris": Color(0.5, 0.45, 0.3), "fin_flex": 0.05, "vertical": 1.0, "slits": Vector4(-0.36, 0.05, 0, 0.1)})}

static func _crab(shell: Color, under: Color, mot: float) -> Dictionary:
	var k := Org.new(); var y := 0.085
	var paint := func(_t: float, a: float, p: Vector3) -> Color: var c := shell.lerp(under, smoothstep(0.5, 0.75, a)); c = c.darkened(0.25 * smoothstep(0.02, 0.0, absf(absf(p.x) - 0.045 - p.z * 0.2)) * (1.0 - a)); c.a = 0.0; return c
	k.loft([[-0.088, y + 0.006, 0.040, 0.010, 0.012, 0.8], [-0.080, y + 0.008, 0.075, 0.026, 0.024, 0.8], [-0.052, y + 0.006, 0.122, 0.044, 0.036, 0.82], [-0.01, y, 0.138, 0.054, 0.042, 0.85], [0.04, y, 0.108, 0.047, 0.040, 0.9], [0.075, y, 0.066, 0.030, 0.030, 0.95], [0.092, y, 0.030, 0.012, 0.016, 1]], 18, 22, paint)
	var m := k.mark(); var dark := shell.darkened(0.3); var tip := under.lerp(shell, 0.35)
	for i in 6:                                                                           # teeth on the front rim
		var a := 0.35 + i * 0.17; k.tooth(_v(0.050 + 0.082 * sin(a) + i * 0.002, y + 0.006, -0.082 + 0.052 * (1.0 - cos(a)) * 1.6), _v(sin(a), 0.1, -cos(a)), 0.021, 0.009, false, shell.darkened(0.1))
	for i in 7: k.ball(_v(0.012 + 0.075 * fposmod(i * 0.618, 1.0), y + 0.043 - i * 0.0012, -0.045 + i * 0.014), 0.007, Vector3.UP, shell.lightened(0.08), Org.SKIN, 6, 4)
	k.tube(PackedVector3Array([_v(0.022, y + 0.018, -0.084), _v(0.026, y + 0.042, -0.094)]), 0.006, 0.006, dark, dark, {"seg": 6})
	k.ball(_v(0.027, y + 0.046, -0.095), 0.0105, _v(0.2, 0.4, -1), Color(0.02, 0.02, 0.02), Org.EYE, 8, 6)
	k.tube(PackedVector3Array([_v(0.012, y + 0.012, -0.088), _v(0.03, y + 0.03, -0.13), _v(0.055, y + 0.05, -0.16)]), 0.0025, 0.0006, tip, tip, {"seg": 4, "n": 4})
	for i in 4:                                                                           # walking legs: hip, knee, ankle, claw-foot
		var z := -0.030 + i * 0.030; var out := 1.0 + (0.14 if i in [1, 2] else 0.0); var back_ := (i - 1.2) * 0.055
		var hip := _v(0.105 - i * 0.008, y - 0.012, z); var knee := _v(0.215 * out, y + 0.092, z + back_ * 0.6); var ank := _v(0.325 * out, y + 0.012, z + back_ * 1.3); var foot := _v(0.385 * out, 0.0, z + back_ * 1.7)
		var o := {"seg": 7, "part": 1.0, "u0": float(i * 2), "cap": false, "n": 5}
		var f := o.duplicate(); f.merge({"f0": 0.0, "f1": 0.45}, true); k.tube(PackedVector3Array([hip, hip.lerp(knee, 0.5) + _v(0, 0.006, 0), knee]), 0.0165, 0.0125, shell, shell, f)
		f = o.duplicate(); f.merge({"f0": 0.45, "f1": 0.8}, true); k.tube(PackedVector3Array([knee, knee.lerp(ank, 0.5) + _v(0.008, 0.006, 0), ank]), 0.0135, 0.0085, shell.lightened(0.05), tip, f)
		f = o.duplicate(); f.merge({"f0": 0.8, "f1": 1.0, "cap": true}, true); k.tube(PackedVector3Array([ank, ank.lerp(foot, 0.5) + _v(0.006, 0.0, 0), foot]), 0.0085, 0.0016, tip, dark, f)
		k.ball(knee, 0.0148, Vector3.UP, shell, 1.0, 7, 5, Vector3.ONE, 0.45); k.ball(ank, 0.0098, Vector3.UP, tip, 1.0, 6, 4, Vector3.ONE, 0.8)
		for q in range(k.uvs.size() - 72, k.uvs.size()): k.uvs[q].x = i * 2.0 + 0.5             # knees step with their leg
	var c0 := _v(0.098, y - 0.004, -0.055); var c1 := _v(0.185, y + 0.032, -0.105); var c2 := _v(0.150, y + 0.012, -0.185)      # claw arm
	k.tube(PackedVector3Array([c0, c0.lerp(c1, 0.5) + _v(0, 0.012, 0), c1]), 0.018, 0.021, shell, shell, {"seg": 8, "n": 5, "part": 5.0, "f0": 0.0, "f1": 0.4, "cap": false})
	k.ball(c1, 0.0225, Vector3.UP, shell, 5.0, 8, 5, Vector3.ONE, 0.4)
	k.tube(PackedVector3Array([c1, c1.lerp(c2, 0.35) + _v(0.010, 0.004, 0), c1.lerp(c2, 0.75) + _v(0.004, 0, 0), c2]), 0.020, 0.024, shell, shell.lightened(0.05), {"seg": 9, "n": 6, "part": 5.0, "f0": 0.4, "f1": 0.8, "knob": 0.1})
	k.ball(c1.lerp(c2, 0.72), 0.034, _v(0, 1, 0), shell, 5.0, 10, 7, _v(0.8, 0.95, 1.25), 0.7)
	k.tube(PackedVector3Array([c2 + _v(0.010, 0.006, 0.010), c2 + _v(0.016, 0.010, -0.030), c2 + _v(-0.004, 0.004, -0.066)]), 0.0165, 0.003, shell, tip, {"seg": 7, "n": 6, "part": 5.0, "f0": 0.8, "f1": 1.0})
	k.tube(PackedVector3Array([c2 + _v(-0.014, -0.004, 0.006), c2 + _v(-0.026, -0.004, -0.026), c2 + _v(-0.012, -0.002, -0.060)]), 0.0115, 0.003, tip, dark, {"seg": 7, "n": 6, "part": 5.0, "f0": 0.8, "f1": 0.95})
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 0.3, "tris": k.tris(), "mat": _mat("fish_crab", {"mottle": mot, "mottle_scale": 5.0, "bump": 0.9, "skin_rough": 0.5, "iris": Color(0.03, 0.03, 0.03)})}

static func _jelly(deep: bool) -> Dictionary:
	var k := Org.new(); var r := 0.30 if not deep else 0.24; var c0 := Color(0.62, 0.70, 0.80) if not deep else Color(0.50, 0.07, 0.10); var c1 := Color(0.86, 0.80, 0.90) if not deep else Color(0.80, 0.20, 0.16)
	var tall := 0.78 if not deep else 1.25; var lobes := 8.0 if not deep else 14.0; var pr := PackedVector2Array()
	for i in 13: var a := PI * 0.5 * (1.0 - i / 12.0); pr.append(Vector2(cos(a) * r, sin(a) * r * tall))
	pr.append(Vector2(r * 0.985, -r * 0.16)); pr.append(Vector2(r * 0.93, -r * 0.13)); pr.append(Vector2(r * 0.86, r * 0.18 * tall)); pr.append(Vector2(r * 0.62, r * 0.46 * tall)); pr.append(Vector2(0.001, r * 0.62 * tall))
	k.vase(pr, Vector3.ZERO, 40, func(t: float, a: float, _p: Vector3) -> Color:
		var stripe := smoothstep(0.55, 0.95, absf(sin(a * PI * lobes))); var c := c0.lerp(c1, stripe * smoothstep(0.05, 0.5, t)); c = c.lerp(c1, smoothstep(0.55, 0.72, t) * (1.0 - smoothstep(0.8, 0.85, t)))
		c.a = (smoothstep(0.62, 0.72, t) * (1.0 - smoothstep(0.76, 0.84, t)) * (0.4 + 0.6 * stripe) + 0.12 * stripe) if deep else 0.0; return c, {"ridges": lobes * 2.0, "amp": 0.018 if not deep else 0.05})
	var trail := 1.15 if not deep else 1.9
	var n := 26 if not deep else 14
	for i in n:
		var a := TAU * i / n; var d := _v(cos(a), 0, sin(a)); var ln := trail * (0.55 + 0.45 * fposmod(sin(i * 7.7) * 9.1, 1.0)); var pts := PackedVector3Array(); var at0 := k.verts.size()
		for j in 20: var t := j / 19.0; pts.append(d * r * lerpf(0.95, 0.72, t) + _v(0, -r * 0.13 - ln * t, 0))
		var b0 := c1; var b1 := c1; b0.a = 0.5 if deep else 0.0; b1.a = 0.9 if deep and i % 2 == 0 else 0.0
		k.tube(pts, 0.0042 if not deep else 0.0065, 0.0012, b0, b1, {"seg": 3, "f1": ln / trail, "part": 1.0})
		for q in range(at0, k.uvs.size()): k.uvs[q].x = i * 0.37                                # one phase per tentacle
	for i in 4 if not deep else 0:                                                         # frilled mouth arms
		var a := TAU * (i + 0.5) / 4; var d := _v(cos(a), 0, sin(a)); var s := _v(-d.z, 0, d.x); var e0 := PackedVector3Array(); var e1 := PackedVector3Array()
		for j in 40: var t := j / 39.0; var q := d * 0.045 + _v(0, 0.10 - 0.80 * t, 0); var ru := 0.055 * (1.0 - t * 0.8); e0.append(q - s * ru * 0.35); e1.append(q + s * ru + d * sin(j * 1.15) * ru * 0.7 + s * cos(j * 0.7) * ru * 0.35)
		var base := k.verts.size(); k.fin(e0, e1, c1, c0, {"nu": 78, "nv": 3, "part": 1.0})
		for q in range(base, k.verts.size()): k.uvs[q].x = i * 1.7; k.uv2s[q] = Vector2(clampf((0.1 - k.verts[q].y) / trail, 0.0, 1.0), 1.0)
	for i in 4 if not deep else 1:                                                         # organs seen through the bell
		var a := TAU * i / 4; var pts := PackedVector3Array(); var c := Color(0.90, 0.62, 0.74, 0.0)
		if deep: k.ball(_v(0, r * 0.42, 0), r * 0.34, Vector3.UP, Color(0.75, 0.10, 0.08, 0.25), 2.0, 14, 8, _v(1, 1.25, 1)); break
		for j in 9: var b := a - 1.1 + j * 0.275; pts.append(_v(cos(a), 0, sin(a)) * r * 0.36 + _v(cos(b), 0, sin(b)) * r * 0.20 + _v(0, r * 0.42, 0))
		k.tube(pts, 0.013, 0.013, c, c, {"seg": 6, "part": 2.0})
	return {"mesh": k.mesh(), "len": r * 2.0, "tris": k.tris(), "mat": _mat("fish_jelly", {"bell": r, "trail": trail, "alpha": 0.40 if not deep else 0.62, "glow_color": Color(0.30, 0.62, 1.0) if deep else Color(0.4, 0.8, 1.0), "glow_energy": 3.2})}

# ------------------------------------------------------------------------------------------------- the ones worth a name
## Ambush fish with a light on a stalk.
static func _sitter() -> Dictionary:
	var k := Org.new(); var skin := Color(0.17, 0.125, 0.10); var pale := Color(0.34, 0.26, 0.20); var gum := Color(0.40, 0.13, 0.12)
	var paint := func(t: float, a: float, p: Vector3) -> Color: return Color(gum, 0.0) if p.z < -0.02 and a > 0.62 and p.y < 0.03 else Color(skin.lerp(pale, smoothstep(0.55, 1.0, a) * 0.8 + 0.25 * sin(t * 23.0) * sin(a * 17.0)), 0.0)
	k.loft([[-0.33, 0.055, 0.055, 0.020, 0.010, 0.9], [-0.31, 0.055, 0.135, 0.050, 0.016, 0.9], [-0.23, 0.045, 0.205, 0.120, 0.020, 0.92], [-0.10, 0.020, 0.245, 0.200, 0.030, 0.95], [-0.01, 0.0, 0.250, 0.225, 0.120, 1], [0.08, 0.0, 0.235, 0.215, 0.195, 1], [0.22, 0.0, 0.160, 0.150, 0.150, 1], [0.34, 0.0, 0.080, 0.090, 0.085, 1], [0.44, 0.0, 0.036, 0.060, 0.055, 1]], 26, 24, paint)
	var jc := func(_t: float, a: float, p: Vector3) -> Color: return Color(gum.darkened(0.2), 0.0) if a < 0.32 else Color(skin.lerp(pale, 0.25 + 0.2 * sin(p.x * 50.0)), 0.0)
	k.loft([[-0.385, 0.012, 0.05, 0.010, 0.020, 0.9], [-0.365, 0.004, 0.130, 0.012, 0.050, 0.9], [-0.27, -0.020, 0.200, 0.010, 0.095, 0.92], [-0.13, -0.035, 0.235, 0.010, 0.140, 0.95], [0.01, -0.035, 0.235, 0.020, 0.165, 1], [0.09, -0.02, 0.18, 0.02, 0.17, 1]], 14, 22, jc, Org.SKIN + Org.JAW)
	for i in 15:                                                                          # needles: long and short, never even
		var a := lerpf(-1.25, 1.25, i / 14.0); var ln := 0.045 + 0.055 * fposmod(sin(i * 12.99) * 437.5, 1.0) + (0.035 if i in [4, 10] else 0.0)
		k.tooth(_v(sin(a) * 0.185, 0.010, -0.175 - cos(a) * 0.185), _v(sin(a) * 0.25, 1.0, 0.22 * cos(a)), ln, 0.0075, true, Color(0.80, 0.82, 0.74))
		if i % 2 == 0: k.tooth(_v(sin(a) * 0.170, 0.044, -0.150 - cos(a) * 0.165), _v(sin(a) * 0.12, -1.0, 0.15), ln * 0.62, 0.006, false, Color(0.80, 0.82, 0.74))
	var rod := PackedVector3Array([_v(0, 0.205, -0.155), _v(0, 0.36, -0.20), _v(0, 0.43, -0.36), _v(0, 0.36, -0.50), _v(0, 0.29, -0.53)])
	k.tube(rod, 0.0095, 0.004, skin, pale, {"seg": 6, "n": 16, "part": Org.FIN, "f1": 0.12})
	k.ball(_v(0, 0.268, -0.533), 0.024, Vector3.UP, Color(0.75, 0.95, 0.85, Org.GLOW), Org.SKIN, 10, 8, _v(1, 1.25, 1), 0.12)
	for i in 5: var a := TAU * i / 5; k.tube(PackedVector3Array([_v(0, 0.250, -0.533), _v(cos(a) * 0.02, 0.215, -0.533 + sin(a) * 0.02), _v(cos(a) * 0.035, 0.175, -0.533 + sin(a) * 0.035)]), 0.003, 0.0006, Color(0.6, 0.9, 0.8, 0.8), Color(0.6, 0.9, 0.8, 0.2), {"seg": 4, "part": Org.FIN, "f1": 0.3})
	k.fin(_line(_v(0, 0.055, 0.425), _v(0, -0.050, 0.425)), _line(_v(0, 0.16, 0.60), _v(0, -0.15, 0.60), _v(0, 0, 0.05)), skin, pale, {"nu": 16, "nv": 5, "rays": 8.0, "scallop": 0.2})
	k.fin(_line(_v(0, 0.185, 0.13), _v(0, 0.085, 0.35)), _line(_v(0, 0.29, 0.24), _v(0, 0.17, 0.43)), skin, pale, {"nu": 12, "nv": 4, "rays": 6.0, "scallop": 0.25})
	var m := k.mark()
	k.fin(_line(_v(0.215, -0.02, 0.10), _v(0.19, -0.09, 0.14)), _line(_v(0.36, -0.12, 0.22), _v(0.28, -0.20, 0.20), _v(0.03, 0, 0.03)), skin, pale, {"nu": 12, "nv": 5, "rays": 7.0, "scallop": 0.22, "flex": 0.5})
	k.ball(_v(0.128, 0.150, -0.205), 0.018, _v(0.7, 0.5, -0.7), skin, Org.EYE, 10, 7)
	for i in 26:                                                                          # warts and skin flaps
		var a := sin(i * 5.1) * 1.2; var z := -0.18 + 0.021 * i; var w := 0.235 - absf(z) * 0.32
		var p := _v(cos(a) * w * 0.97, sin(a) * w * 0.86, z)
		if i % 3 == 0: k.tooth(p, _v(cos(a), sin(a) - 0.4, 0.6), 0.045, 0.010, false, pale.darkened(0.1))
		else: k.ball(p, 0.010 + 0.006 * fposmod(i * 0.37, 1.0), p, skin.lightened(0.05), Org.SKIN, 6, 4)
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 0.95, "lure": _v(0, 0.265, -0.533), "tris": k.tris(), "mat": _mat("fish", {"body_len": 0.95, "head_z": -0.38, "waves": 0.6, "stiffness": 2.4, "head_sway": 0.02, "jaw_pivot": _v(0, -0.02, 0.03), "mottle": 0.6, "mottle_scale": 2.6, "bump": 1.4, "skin_rough": 0.6, "iris": Color(0.55, 0.65, 0.5), "glow_color": Color(0.45, 1.0, 0.72), "glow_energy": 7.0, "fin_flex": 0.12})}

## Shelf predator, 3.6 m. Long upper tail lobe, pale slash behind the gills.
static func _courser() -> Dictionary:
	var k := Org.new(); var back := Color(0.20, 0.235, 0.25); var belly := Color(0.74, 0.74, 0.69); var gum := Color(0.46, 0.17, 0.16)
	var paint := func(_t: float, a: float, p: Vector3) -> Color:
		var c := _counter(back, belly, a + 0.03 * sin(p.z * 9.0) + 0.02 * sin(p.z * 23.0), 0.53, 0.60)
		c = c.lerp(belly, 0.8 * smoothstep(0.05, 0.0, absf(p.z + 0.40 + (p.y - 0.05) * 0.9)) * smoothstep(0.62, 0.5, a) * smoothstep(0.30, 0.38, a))      # the slash
		if p.z > -1.34 and p.z < -0.90 and a > 0.70: c = c.lerp(gum, smoothstep(-0.90, -0.98, p.z) * smoothstep(-1.34, -1.31, p.z) * smoothstep(0.70, 0.76, a))
		return Color(c.darkened(0.3 * smoothstep(0.35, 0.0, a)), 0.0)
	k.loft([[-1.62, 0.030, 0.012, 0.010, 0.010, 1], [-1.58, 0.030, 0.060, 0.036, 0.034, 1], [-1.46, 0.025, 0.125, 0.078, 0.062, 1], [-1.33, 0.020, 0.172, 0.118, 0.066, 1], [-1.15, 0.015, 0.212, 0.165, 0.058, 1], [-1.00, 0.010, 0.236, 0.200, 0.110, 1], [-0.86, 0.005, 0.250, 0.226, 0.225, 1],
		[-0.45, 0, 0.268, 0.272, 0.272, 1], [0.0, 0, 0.246, 0.250, 0.250, 1], [0.5, 0.012, 0.165, 0.170, 0.165, 1], [0.9, 0.030, 0.092, 0.100, 0.094, 1], [1.18, 0.050, 0.060, 0.062, 0.054, 1], [1.34, 0.075, 0.022, 0.040, 0.034, 1]], 46, 26, paint)
	k.loft([[-1.365, -0.040, 0.020, 0.008, 0.012, 1], [-1.33, -0.044, 0.102, 0.010, 0.030, 0.95], [-1.20, -0.050, 0.166, 0.012, 0.066, 0.95], [-1.05, -0.060, 0.208, 0.014, 0.110, 1], [-0.90, -0.070, 0.222, 0.020, 0.145, 1], [-0.78, -0.07, 0.18, 0.02, 0.15, 1]], 14, 20,
		func(_t: float, a: float, _p: Vector3) -> Color: return Color(gum, 0.0) if a < 0.34 else Color(belly.darkened(0.08), 0.0), Org.SKIN + Org.JAW)
	for i in 19:
		var a := lerpf(-1.38, 1.38, i / 18.0); var q := _v(sin(a) * 0.158, 0.012, -1.10 - cos(a) * 0.205); var ln := 0.030 + 0.012 * cos(a)
		k.tooth(q + _v(0, -0.058, 0.01), _v(sin(a) * 0.2, 1.0, 0.35), ln, 0.0095, true, Color(0.93, 0.92, 0.86)); k.tooth(q + _v(sin(a) * 0.012, -0.034, -0.012), _v(sin(a) * 0.15, -1.0, 0.30), ln, 0.0105, false, Color(0.93, 0.92, 0.86))
	k.fin(_line(_v(0, 0.225, -0.42), _v(0, 0.235, 0.06)), _line(_v(0, 0.665, 0.09), _v(0, 0.645, 0.145)), back, back.darkened(0.25), {"thick": 0.024, "nu": 14, "nv": 8, "bulge": _v(0, 0.01, -0.075), "flex": 0.10})
	k.fin(_line(_v(0, 0.125, 0.70), _v(0, 0.095, 0.86)), _line(_v(0, 0.215, 0.86), _v(0, 0.185, 0.96)), back, back.darkened(0.2), {"thick": 0.010, "nu": 8, "nv": 4, "bulge": _v(0, 0, -0.02), "flex": 0.1})
	k.fin(_line(_v(0, -0.105, 0.70), _v(0, -0.070, 0.86)), _line(_v(0, -0.20, 0.87), _v(0, -0.17, 0.96)), back.lerp(belly, 0.4), back, {"thick": 0.010, "nu": 8, "nv": 4, "bulge": _v(0, 0, -0.02), "flex": 0.1})
	k.fin(_line(_v(0, 0.115, 1.12), _v(0, 0.040, 1.36)), _line(_v(0, 1.04, 2.13), _v(0, 1.00, 2.15)), back, back.darkened(0.2), {"thick": 0.020, "nu": 14, "nv": 12, "bulge": _v(0, 0.085, -0.10), "flex": 0.35})       # tall sickle lobe
	k.fin(_line(_v(0, 0.075, 1.17), _v(0, 0.030, 1.37)), _line(_v(0, -0.42, 1.57), _v(0, -0.405, 1.61)), back, back.darkened(0.2), {"thick": 0.017, "nu": 10, "nv": 7, "bulge": _v(0, -0.02, -0.05), "flex": 0.22})
	var m := k.mark()
	k.fin(_line(_v(0.215, -0.105, -0.76), _v(0.190, -0.130, -0.36)), _line(_v(1.00, -0.36, -0.06), _v(0.965, -0.355, -0.01)), back, back.darkened(0.3), {"thick": 0.024, "nu": 14, "nv": 10, "bulge": _v(0.0, 0.05, -0.10), "flex": 0.08})
	k.fin(_line(_v(0.115, -0.195, 0.30), _v(0.080, -0.165, 0.50)), _line(_v(0.27, -0.33, 0.50), _v(0.20, -0.30, 0.60)), back.lerp(belly, 0.3), back, {"thick": 0.011, "nu": 8, "nv": 5, "bulge": _v(0, 0, -0.03), "flex": 0.08})
	k.ball(_v(0.172, 0.058, -1.255), 0.027, _v(1, 0.12, -0.30), Color(0.08, 0.09, 0.09), Org.EYE, 14, 9)
	k.ball(_v(0.066, -0.004, -1.535), 0.012, _v(1, -0.8, -0.5), Color(0.03, 0.03, 0.03), Org.MOUTH, 7, 4, _v(1, 0.7, 1.2))                          # nostril
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 3.7, "tris": k.tris(), "mat": _mat("fish", {"body_len": 3.1, "head_z": -1.62, "waves": 0.72, "stiffness": 1.9, "head_sway": 0.10, "jaw_pivot": _v(0, -0.07, -0.88), "mottle": 0.22, "mottle_scale": 1.0, "bump": 0.22, "skin_rough": 0.46, "slits": Vector4(-0.82, 0.062, 5.0, 0.15), "iris": Color(0.80, 0.78, 0.55), "slit_pupil": 1.0, "fin_flex": 0.05, "translucent": 0.05})}

## Whale-sized filter feeder, 26 m, four flippers. Harmless.
static func _drover() -> Dictionary:
	var k := Org.new(); var back := Color(0.19, 0.24, 0.28); var belly := Color(0.63, 0.66, 0.64)
	var paint := func(t: float, a: float, p: Vector3) -> Color:
		var c := _counter(back, belly, a + 0.035 * sin(p.z * 1.3) + 0.02 * sin(p.z * 3.7 + 1.0), 0.50, 0.66); c = c.lerp(belly, 0.35 * smoothstep(0.1, 0.0, absf(t - 0.52 - a * 0.06)) * (1.0 - a))
		if p.z < -8.0 and a > 0.66: c = Color(0.24, 0.16, 0.17)
		return Color(c, 0.0)
	k.loft([[-13.0, 0.75, 0.15, 0.08, 0.05, 1], [-12.7, 0.75, 0.55, 0.26, 0.12, 0.95], [-11.4, 0.72, 1.15, 0.62, 0.20, 0.95], [-9.4, 0.60, 1.62, 1.05, 0.28, 0.95], [-7.9, 0.45, 1.92, 1.42, 0.60, 1], [-6.4, 0.25, 2.12, 1.70, 1.85, 1], [-3.5, 0.0, 2.32, 1.92, 2.18, 1], [0.0, 0.0, 2.12, 1.86, 1.92, 1],
		[3.0, 0.10, 1.60, 1.55, 1.42, 1], [6.0, 0.22, 0.98, 1.10, 0.95, 1], [8.5, 0.32, 0.52, 0.72, 0.60, 1], [10.4, 0.36, 0.26, 0.42, 0.36, 1], [11.6, 0.36, 0.10, 0.16, 0.14, 1]], 56, 40, paint)
	k.loft([[-13.25, 0.52, 0.15, 0.05, 0.08, 1], [-12.9, 0.46, 0.62, 0.06, 0.25, 0.95], [-11.4, 0.34, 1.28, 0.08, 0.75, 0.95], [-9.2, 0.22, 1.80, 0.08, 1.30, 0.97], [-7.2, 0.12, 2.06, 0.10, 1.72, 1], [-5.4, 0.05, 2.10, 0.10, 1.95, 1], [-4.2, 0.05, 1.7, 0.10, 1.95, 1]], 26, 34,
		func(_t: float, a: float, p: Vector3) -> Color: return Color(0.28, 0.17, 0.18, 0) if a < 0.30 else Color(back.lerp(belly, smoothstep(0.42, 0.62, a + 0.03 * sin(p.z * 2.0))), 0.0), Org.SKIN + Org.JAW)
	for s: float in [1.0, -1.0]:                                                           # the comb it strains water with
		k.fin(PackedVector3Array([_v(0.35 * s, 0.68, -12.75), _v(1.05 * s, 0.62, -11.4), _v(1.48 * s, 0.50, -9.4), _v(1.68 * s, 0.35, -8.0)]), PackedVector3Array([_v(0.30 * s, 0.42, -12.6), _v(0.95 * s, 0.10, -11.3), _v(1.36 * s, -0.12, -9.3), _v(1.6 * s, -0.05, -8.0)]), Color(0.35, 0.31, 0.24), Color(0.20, 0.18, 0.15), {"nu": 40, "nv": 2, "rays": 70.0, "flex": 0.0})
	for i in 8: var z := 1.6 + i * 1.05; var hh := 0.42 * (1.0 - i * 0.09); var y := 1.78 - pow(i / 7.0, 1.3) * 1.02; k.fin(_line(_v(0, y, z - 0.42), _v(0, y - 0.10, z + 0.42)), _line(_v(0, y + hh, z + 0.22), _v(0, y + hh * 0.8, z + 0.42)), back, back.darkened(0.2), {"thick": 0.13, "nu": 8, "nv": 4, "flex": 0.0})
	var m := k.mark()
	k.fin(_line(_v(1.95, -0.85, -5.0), _v(1.85, -1.05, -2.9)), _line(_v(7.0, -2.7, -0.5), _v(6.75, -2.7, 0.05)), back, belly.lerp(back, 0.4), {"thick": 0.24, "nu": 14, "nv": 18, "bulge": _v(0, 0.35, -0.75), "flex": 0.10, "round": 0.10})
	for i in 9: var t := (i + 0.6) / 9.5; var q := _v(1.95, -0.85, -5.0).lerp(_v(7.0, -2.7, -0.6), t) + _v(0, 0.35, -0.75) * sin(PI * t); k.ball(q, 0.15 * (1.0 - t * 0.55), Vector3.UP, back.lightened(0.06), Org.FIN, 8, 5, Vector3.ONE, 0.1 * t)          # knuckles on the leading edge
	k.fin(_line(_v(1.12, -0.35, 4.3), _v(0.92, -0.38, 5.6)), _line(_v(3.1, -1.35, 6.5), _v(2.9, -1.35, 6.95)), back, belly.lerp(back, 0.5), {"thick": 0.14, "nu": 12, "nv": 9, "bulge": _v(0, 0.1, -0.35), "flex": 0.08})
	k.fin(_line(_v(0.05, 0.36, 10.2), _v(0.0, 0.36, 11.8)), _line(_v(3.8, 0.36, 12.95), _v(3.7, 0.36, 13.2)), back, back.darkened(0.15), {"thick": 0.17, "nu": 14, "nv": 14, "bulge": _v(0.0, 0, -0.55), "flex": 0.18})
	k.ball(_v(1.90, 0.52, -7.55), 0.115, _v(1, -0.1, -0.25), back.darkened(0.3), Org.EYE, 14, 9); k.ball(_v(1.80, 0.54, -7.55), 0.21, _v(1, 0, -0.1), back.lightened(0.04), Org.SKIN, 14, 8, _v(0.75, 0.9, 1.35))
	for i in 34:                                                                          # barnacles, in crowds
		var c := i % 4; var a: float = [1.05, 0.55, 0.9, 1.3][c] + sin(i * 9.7) * 0.16; var z: float = [-11.3, -8.2, -5.2, -9.9][c] + cos(i * 7.3) * 0.65; var w := 1.0
		var rw := Org._profile([[-13.0, 0.15], [-11.4, 1.15], [-9.4, 1.62], [-7.9, 1.92], [-6.4, 2.12], [-3.5, 2.32]], 1, z); var ru := Org._profile([[-13.0, 0.08], [-11.4, 0.62], [-9.4, 1.05], [-7.9, 1.42], [-6.4, 1.70], [-3.5, 1.92]], 1, z); var cy := Org._profile([[-13.0, 0.75], [-9.4, 0.60], [-6.4, 0.25], [-3.5, 0.0]], 1, z)
		var p := _v(cos(a) * rw * w, cy + sin(a) * ru, z); k.ball(p, 0.05 + 0.05 * fposmod(i * 0.61, 1.0), p, Color(0.66, 0.66, 0.60), Org.TOOTH, 7, 4)
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 26.0, "tris": k.tris(), "mat": _mat("fish", {"body_len": 26.0, "head_z": -13.0, "waves": 0.55, "stiffness": 2.1, "head_sway": 0.05, "vertical": 1.0, "jaw_pivot": _v(0, 0.1, -5.6), "mottle": 0.32, "mottle_scale": 0.16, "bump": 0.5, "skin_rough": 0.5, "pleats": 46.0, "spots": 1.6, "iris": Color(0.32, 0.22, 0.12), "fin_flex": 0.03, "translucent": 0.03})}

## Deep hunter, 8 m. No eyes: it listens through two pale drums behind the jaw.
static func _harker() -> Dictionary:
	var k := Org.new(); var skin := Color(0.105, 0.085, 0.105); var pale := Color(0.36, 0.27, 0.28); var gum := Color(0.50, 0.16, 0.17)
	var paint := func(_t: float, a: float, p: Vector3) -> Color:
		if p.z < 0.98 and a > 0.62: return Color(gum.darkened(0.25), 0.0)
		var c := skin.lerp(pale, smoothstep(0.62, 0.95, a) * 0.75); c = c.lerp(pale, 0.5 * smoothstep(0.03, 0.0, absf(fposmod(p.z * 0.9 + a * 1.2, 1.0) - 0.5)) * smoothstep(0.2, 0.45, a) * smoothstep(1.2, 2.0, p.z)); return Color(c, 0.0)
	k.loft([[-0.02, 0.055, 0.025, 0.012, 0.010, 1], [0.04, 0.055, 0.105, 0.045, 0.020, 0.95], [0.25, 0.055, 0.155, 0.100, 0.026, 0.95], [0.60, 0.050, 0.200, 0.165, 0.030, 0.95], [0.92, 0.025, 0.236, 0.215, 0.060, 1], [1.12, 0.0, 0.242, 0.245, 0.200, 1], [1.45, 0.0, 0.212, 0.268, 0.270, 1], [2.1, 0, 0.180, 0.270, 0.262, 1], [3.2, 0, 0.142, 0.230, 0.212, 1], [5.0, 0, 0.086, 0.150, 0.136, 1], [6.8, 0, 0.034, 0.066, 0.060, 1], [8.0, 0, 0.007, 0.012, 0.012, 1]], 84, 22, paint)
	k.loft([[-0.16, 0.030, 0.020, 0.008, 0.016, 0.95], [-0.11, 0.012, 0.100, 0.010, 0.046, 0.95], [0.10, -0.022, 0.152, 0.010, 0.080, 0.95], [0.45, -0.050, 0.190, 0.010, 0.110, 0.95], [0.80, -0.062, 0.215, 0.010, 0.150, 1], [1.05, -0.062, 0.215, 0.016, 0.180, 1], [1.30, -0.04, 0.16, 0.02, 0.20, 1]], 22, 20,
		func(_t: float, a: float, p: Vector3) -> Color: return Color(gum.darkened(0.35), 0.0) if a < 0.33 else Color(skin.lerp(pale, 0.35 + 0.15 * sin(p.z * 31.0)), 0.0), Org.SKIN + Org.JAW)
	var bone := Color(0.84, 0.84, 0.74); var m := k.mark()
	for i in 13:
		var t := i / 12.0; var big := 1.0 if i in [1, 3, 6] else 0.42; var x := lerpf(0.085, 0.195, pow(t, 0.7)); var z := lerpf(-0.10, 0.80, t)
		k.tooth(_v(x * 0.94, lerpf(0.024, -0.050, t), z), _v(0.22, 1.0, 0.16), 0.19 * big * (1.0 - t * 0.35) + 0.018, 0.012 * (0.5 + big * 0.7), true, bone)
		k.tooth(_v(x * 0.90, 0.036 - t * 0.012, z + 0.06), _v(0.16, -1.0, 0.24), 0.125 * (1.0 if i in [0, 2, 5] else 0.45) * (1.0 - t * 0.3) + 0.014, 0.010, false, bone)
	k.ball(_v(0.222, 0.062, 1.13), 0.115, _v(1, 0.18, -0.12), Color(0.58, 0.49, 0.46), Org.SKIN, 18, 8, _v(0.28, 1.0, 1.1))                                     # hearing drum
	for i in 12: var a := TAU * i / 12; k.ball(_v(0.232 - 0.012 * sin(a), 0.062 + sin(a) * 0.115, 1.13 + cos(a) * 0.127), 0.0165, Vector3.RIGHT, skin.lightened(0.10), Org.SKIN, 6, 4)
	for i in 3:                                                                          # gill frills
		var z := 1.32 + i * 0.17; k.fin(_line(_v(0.150 - i * 0.006, 0.20, z + 0.06), _v(0.140 - i * 0.006, -0.20, z + 0.07), _v(0.062, 0, -0.07)), _line(_v(0.215, 0.215, z + 0.16), _v(0.20, -0.24, z + 0.18), _v(0.105, 0, 0.03)), Color(0.16, 0.03, 0.05), Color(0.62, 0.15, 0.14), {"nu": 33, "nv": 5, "rays": 11.0, "scallop": 0.35, "flex": 0.6, "round": 0.55})
	for i in 9: k.ball(_v(lerpf(0.095, 0.185, i / 8.0), 0.085 + 0.008 * i, lerpf(0.06, 0.62, i / 8.0)), 0.009, _v(1, 0.4, 0), Color(0.02, 0.02, 0.02), Org.MOUTH, 6, 4)       # pits along the lip
	for i in 30:                                                                         # dim lights on the flank
		var z := 1.75 + i * 0.185; var w := Org._profile([[1.45, 0.212], [2.1, 0.18], [3.2, 0.142], [5.0, 0.086], [6.8, 0.034], [8.0, 0.007]], 1, z); var h := Org._profile([[1.45, 0.27], [2.1, 0.262], [3.2, 0.212], [5.0, 0.136], [6.8, 0.06], [8.0, 0.012]], 1, z)
		k.ball(_v(w * 0.90, -h * 0.40, z), 0.013 * (1.0 - i * 0.018), Vector3.RIGHT, Color(0.9, 0.25, 0.2, Org.GLOW), Org.SKIN, 6, 4)
	k.fin(_line(_v(0.17, -0.12, 1.75), _v(0.165, -0.17, 1.90)), _line(_v(0.42, -0.30, 2.15), _v(0.34, -0.36, 2.16)), skin, pale.darkened(0.3), {"nu": 14, "nv": 6, "rays": 8.0, "scallop": 0.12, "flex": 0.5})
	k.mirror(m)
	k.fin(PackedVector3Array([_v(0, 0.255, 1.7), _v(0, 0.21, 3.6), _v(0, 0.13, 5.4), _v(0, 0.018, 7.9)]), PackedVector3Array([_v(0, 0.40, 2.0), _v(0, 0.47, 3.9), _v(0, 0.36, 5.8), _v(0, 0.06, 8.12)]), skin, pale.darkened(0.2), {"nu": 90, "nv": 3, "rays": 45.0, "scallop": 0.22, "flex": 1.0})
	k.fin(PackedVector3Array([_v(0, -0.19, 3.6), _v(0, -0.12, 5.4), _v(0, -0.016, 7.9)]), PackedVector3Array([_v(0, -0.32, 3.9), _v(0, -0.30, 5.7), _v(0, -0.05, 8.1)]), skin, pale.darkened(0.2), {"nu": 60, "nv": 3, "rays": 30.0, "scallop": 0.22, "flex": 1.0})
	return {"mesh": k.mesh(), "len": 8.0, "tris": k.tris(), "mat": _mat("fish_spine", {"body_len": 8.0, "head_z": 0.0, "waves": 1.5, "stiffness": 1.1, "head_sway": 0.02, "jaw_pivot": _v(0, -0.03, 1.0), "mottle": 0.45, "mottle_scale": 0.9, "bump": 0.7, "skin_rough": 0.40, "glow_color": Color(1.0, 0.16, 0.10), "glow_energy": 2.2, "fin_flex": 0.012, "translucent": 0.25})}

## The thing in the trench, 58 m. The lights along its side go out before it strikes.
static func _tenant() -> Dictionary:
	var k := Org.new(); var skin := Color(0.50, 0.49, 0.46); var back := Color(0.27, 0.28, 0.29); var gum := Color(0.44, 0.15, 0.16); var prof := [[-0.1, 0.30, 0.25, 0.10, 0.06, 0.95], [0.25, 0.30, 0.85, 0.32, 0.12, 0.92], [1.4, 0.32, 1.45, 0.66, 0.16, 0.92], [3.2, 0.32, 1.90, 1.08, 0.18, 0.95], [4.9, 0.22, 2.10, 1.46, 0.42, 1], [6.0, 0.05, 2.08, 1.68, 1.45, 1], [7.6, 0.0, 1.88, 1.92, 1.95, 1], [11.0, 0, 1.70, 2.12, 2.02, 1], [18.0, 0, 1.46, 2.02, 1.82, 1], [30.0, 0, 0.98, 1.48, 1.30, 1], [43.0, 0, 0.48, 0.84, 0.74, 1], [52.0, 0, 0.17, 0.34, 0.30, 1], [58.0, 0, 0.03, 0.06, 0.06, 1]]
	var paint := func(_t: float, a: float, p: Vector3) -> Color:
		if p.z < 5.2 and a > 0.62: return Color(gum.darkened(0.35), 0.0)
		var c := back.lerp(skin, smoothstep(0.12, 0.55, a + 0.05 * sin(p.z * 0.8) + 0.03 * sin(p.z * 2.3)))
		var ring := absf(fposmod(p.z * 0.42 + sin(a * 5.0) * 0.12, 1.0) - 0.5); c = c.darkened(0.28 * smoothstep(0.10, 0.0, ring) * smoothstep(7.0, 9.0, p.z)); return Color(c, 0.0)
	k.loft(prof, 130, 34, paint)
	k.loft([[-0.75, 0.10, 0.20, 0.05, 0.12, 0.95], [-0.45, 0.05, 0.80, 0.06, 0.32, 0.92], [0.8, -0.08, 1.38, 0.06, 0.55, 0.92], [2.8, -0.18, 1.82, 0.06, 0.80, 0.95], [4.6, -0.22, 2.02, 0.06, 1.10, 1], [5.8, -0.20, 1.95, 0.08, 1.35, 1], [7.0, -0.1, 1.5, 0.1, 1.5, 1]], 30, 30,
		func(_t: float, a: float, p: Vector3) -> Color: return Color(gum.darkened(0.45), 0.0) if a < 0.33 else Color(back.lerp(skin, 0.45 + 0.25 * sin(p.z * 5.0 + p.x * 3.0)), 0.0), Org.SKIN + Org.JAW)
	var bone := Color(0.80, 0.78, 0.68); var m := k.mark()
	for i in 24:
		var t := i / 23.0; var j := fposmod(sin(i * 12.9898) * 43758.5, 1.0); var z := lerpf(-0.42, 4.7, t); var x := Org._profile([[-0.75, 0.25], [-0.45, 0.74], [0.8, 1.30], [2.8, 1.72], [4.8, 1.92]], 1, z); var y := lerpf(0.06, -0.18, t)
		k.tooth(_v(x, y, z), _v(0.28 + 0.2 * j, 1.0, 0.10 + 0.3 * (j - 0.5)), (0.34 + 0.75 * j * j) * (1.0 - 0.45 * t), 0.075 * (0.7 + 0.5 * j), true, bone.darkened(0.2 * j))
		var x2 := Org._profile([[-0.1, 0.25], [0.25, 0.78], [1.4, 1.36], [3.2, 1.78], [5.0, 1.95]], 1, z + 0.5); k.tooth(_v(x2, 0.20, z + 0.5), _v(0.18, -1.0, 0.25), (0.26 + 0.55 * (1.0 - j) * (1.0 - j)) * (1.0 - 0.4 * t), 0.062, false, bone.darkened(0.15))
	k.ball(_v(1.36, 0.93, 2.35), 0.115, _v(0.95, 0.25, -0.35), Color(0.40, 0.38, 0.35), Org.EYE, 16, 9); k.ball(_v(1.16, 0.93, 2.45), 0.30, _v(0.9, 0.4, -0.2), back, Org.SKIN, 16, 8, _v(0.78, 0.62, 1.7))
	for i in 5:                                                                          # torn gill frills
		var z := 6.7 + i * 0.86; k.fin(_line(_v(1.36 - i * 0.03, 1.35, z + 0.3), _v(1.16 - i * 0.03, -1.50, z + 0.45), _v(0.52, 0, -0.42)), _line(_v(1.80, 1.55, z + 1.05), _v(1.55, -1.85, z + 1.15), _v(0.88, 0, 0.12)), Color(0.13, 0.05, 0.06), Color(0.58, 0.34, 0.31), {"nu": 48, "nv": 6, "rays": 16.0, "scallop": 0.45, "flex": 0.5, "round": 0.5})
	for i in 58:                                                                         # two rows of lamps down the flank
		var z := 12.4 + i * 0.70; var w := Org._profile(prof, 2, z); var hd := Org._profile(prof, 4, z); var sc := 1.0 - i * 0.012
		k.ball(_v(w * 0.94, -hd * 0.33, z), 0.085 * sc, _v(1, -0.2, 0), Color(0.75, 1.0, 0.92, Org.GLOW), Org.SKIN, 8, 5, _v(0.6, 1, 1))
		if i % 2 == 0: k.ball(_v(w * 0.62, -hd * 0.78, z + 0.3), 0.055 * sc, _v(0.7, -1, 0), Color(0.75, 1.0, 0.92, 0.8), Org.SKIN, 7, 4)
	for i in 3: var x := 0.35 + i * 0.42; k.tube(PackedVector3Array([_v(x, -1.70 + i * 0.16, 6.6 + i * 0.5), _v(x + 0.35, -2.5, 8.2 + i), _v(x + 0.7, -3.0, 11.0 + i * 1.5), _v(x + 0.9, -3.2, 15.0 + i * 2.0), _v(x + 0.7, -3.1, 19.5 + i * 2.6)]), 0.075, 0.012, skin.darkened(0.15), skin, {"seg": 6, "n": 22, "part": Org.FIN, "f1": 1.0})       # throat feelers
	k.fin(_line(_v(1.72, -0.75, 10.2), _v(1.66, -1.10, 11.8)), _line(_v(4.7, -2.2, 14.4), _v(3.9, -2.7, 14.6), _v(0.2, 0, 0.3)), back, skin.darkened(0.1), {"nu": 30, "nv": 9, "rays": 12.0, "scallop": 0.22, "bulge": _v(0.2, 0.3, 0), "flex": 0.7})
	k.mirror(m)
	k.fin(PackedVector3Array([_v(0, 2.02, 9.5), _v(0, 1.95, 18), _v(0, 1.45, 30), _v(0, 0.80, 43), _v(0, 0.06, 57.5)]), PackedVector3Array([_v(0, 2.9, 11.5), _v(0, 3.7, 20), _v(0, 3.3, 32), _v(0, 2.3, 45), _v(0, 0.4, 59.5)]), back, skin.darkened(0.25), {"nu": 180, "nv": 4, "rays": 90.0, "scallop": 0.24, "flex": 1.0})
	k.fin(PackedVector3Array([_v(0, -1.42, 27), _v(0, -0.72, 43), _v(0, -0.05, 57.5)]), PackedVector3Array([_v(0, -2.3, 29), _v(0, -1.9, 45), _v(0, -0.3, 59.2)]), back, skin.darkened(0.25), {"nu": 100, "nv": 3, "rays": 50.0, "scallop": 0.24, "flex": 1.0})
	return {"mesh": k.mesh(), "len": 58.0, "tris": k.tris(), "mat": _mat("fish_spine", {"body_len": 58.0, "head_z": 0.0, "waves": 1.25, "stiffness": 1.1, "head_sway": 0.02, "jaw_pivot": _v(0, -0.05, 5.4), "mottle": 0.5, "mottle_scale": 0.22, "bump": 0.8, "skin_rough": 0.46, "glow_color": Color(0.55, 1.0, 0.88), "glow_energy": 5.0, "glow_run": 1.0, "fin_flex": 0.012, "iris": Color(0.70, 0.70, 0.64), "blind": 1.0, "translucent": 0.2})}

# ------------------------------------------------------------------------------------------------- caves, the town, the deep
## Blind cave shrimp, 9 cm without its feelers. No eyes and no colour: the gut shows through the back. Drawn in swarms (fish_swarm).
static func _shrimp() -> Dictionary:
	var k := Org.new(); var shell := Color(0.88, 0.86, 0.82); var gut := Color(0.70, 0.46, 0.34)
	var paint := func(t: float, a: float, p: Vector3) -> Color:
		var c := shell.lerp(Color(0.96, 0.94, 0.90), a * 0.6)
		c = c.darkened(0.16 * smoothstep(0.7, 1.0, absf(sin((t - 0.45) * 5.5 * PI))) * (1.0 if t > 0.45 else 0.0))                    # joints of the tail
		if absf(p.x) < 0.0035 and a < 0.3 and t > 0.25 and t < 0.85: c = c.lerp(gut, 0.55)                                 # the gut, seen through the back
		c.a = 0.0; return c
	k.loft([[-0.046, 0.006, 0.0007, 0.0007, 0.0007, 1], [-0.034, 0.004, 0.0022, 0.0020, 0.0016, 1], [-0.022, 0.002, 0.0068, 0.0072, 0.0056, 1], [-0.008, 0.0, 0.0090, 0.0094, 0.0084, 1],
		[0.006, 0.0, 0.0086, 0.0090, 0.0078, 1], [0.019, -0.001, 0.0072, 0.0075, 0.0066, 1], [0.031, -0.003, 0.0054, 0.0056, 0.0050, 1], [0.040, -0.005, 0.0034, 0.0035, 0.0032, 1], [0.046, -0.006, 0.0016, 0.0014, 0.0014, 1]], 18, 10, paint)
	var pale := Color(0.92, 0.90, 0.86); var m := k.mark()
	k.tube(PackedVector3Array([_v(0.002, 0.004, -0.024), _v(0.010, 0.010, -0.050), _v(0.030, 0.008, -0.062), _v(0.055, 0.002, -0.044), _v(0.072, -0.004, -0.004)]), 0.0008, 0.0002, pale, pale, {"seg": 3, "n": 10})      # feelers sweep back along the sides
	k.tube(PackedVector3Array([_v(0.002, 0.005, -0.030), _v(0.006, 0.010, -0.048), _v(0.010, 0.012, -0.062)]), 0.0006, 0.0002, pale, pale, {"seg": 3, "n": 4})
	for i in 5:                                                                           # walking legs under the head
		var z := -0.020 + i * 0.006; k.tube(PackedVector3Array([_v(0.004, -0.006, z), _v(0.011, -0.010, z + 0.002), _v(0.013, -0.019, z + 0.004)]), 0.0008, 0.0004, pale, pale, {"seg": 3, "n": 3})
	for i in 5:                                                                           # swimmerets under the tail: they paddle
		var z := 0.008 + i * 0.007; k.fin(_line(_v(0.003, -0.007 - i * 0.0004, z), _v(0.003, -0.007, z + 0.004)), _line(_v(0.005, -0.015, z + 0.002), _v(0.005, -0.014, z + 0.006)), pale, pale, {"nu": 2, "nv": 2, "rays": 2.0})
	k.fin(_line(_v(0.001, -0.004, 0.042), _v(0.002, -0.006, 0.045)), _line(_v(0.009, -0.004, 0.058), _v(0.003, -0.007, 0.061)), pale, pale.darkened(0.1), {"nu": 3, "nv": 2, "rays": 5.0, "flex": 0.0})     # tail fan
	k.ball(_v(0.004, 0.006, -0.020), 0.0022, _v(1, 0.4, -0.5), shell, Org.SKIN, 5, 3)                                       # where the eyes would be
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 0.09, "tris": k.tris(), "mat": _mat("fish_swarm", {"body_len": 0.09, "head_z": -0.046, "hover": 1.0, "sheen": 0.75, "mottle": 0.08, "mottle_scale": 30.0, "bump": 0.0, "skin_rough": 0.3, "translucent": 0.8})}

## Pale cavefish, 15 cm. Born blind: skin grows over the eyes. Pink where the blood shows through. Drawn in loose groups (fish_swarm).
static func _cave_fish() -> Dictionary:
	var k := Org.new(); var l := 0.15; var h := 0.030; var w := 0.014; var z := -l * 0.5; var b := l * 0.80
	var skin := Color(0.90, 0.82, 0.80); var belly := Color(0.97, 0.92, 0.88); var gill := Color(0.86, 0.46, 0.44)
	var paint := func(t: float, a: float, _p: Vector3) -> Color:
		var c := skin.lerp(belly, smoothstep(0.42, 0.7, a))
		c = c.lerp(gill, 0.55 * smoothstep(0.15, 0.19, t) * smoothstep(0.26, 0.22, t) * smoothstep(0.2, 0.4, a) * smoothstep(0.85, 0.6, a))        # gills show through
		c.a = 0.0; return c
	k.loft([[z, 0.0, w * 0.15, h * 0.10, h * 0.08, 1], [z + b * 0.05, 0.0, w * 0.5, h * 0.40, h * 0.34, 1], [z + b * 0.22, 0, w * 0.95, h * 0.84, h * 0.80, 1], [z + b * 0.42, 0, w, h, h, 1],
		[z + b * 0.72, 0, w * 0.6, h * 0.60, h * 0.58, 1], [z + b, 0, w * 0.18, h * 0.24, h * 0.24, 1]], 14, 10, paint)
	var e := z + b * 0.97; var fc := Color(0.94, 0.88, 0.86)
	k.fin(_line(_v(0, h * 0.2, e), _v(0, 0, e + 0.004)), _line(_v(0, h * 1.1, e + l * 0.22), _v(0, h * 0.1, e + l * 0.12)), fc, fc.darkened(0.1), {"nu": 4, "nv": 2, "rays": 6.0})
	k.fin(_line(_v(0, 0, e + 0.004), _v(0, -h * 0.2, e)), _line(_v(0, -h * 0.1, e + l * 0.12), _v(0, -h * 1.1, e + l * 0.22)), fc, fc.darkened(0.1), {"nu": 4, "nv": 2, "rays": 6.0})
	k.fin(_line(_v(0, h * 0.95, z + b * 0.40), _v(0, h * 0.6, z + b * 0.70)), _line(_v(0, h * 1.6, z + b * 0.55), _v(0, h * 0.9, z + b * 0.78)), fc, fc, {"nu": 4, "nv": 2, "rays": 6.0})
	k.fin(_line(_v(0, -h * 0.8, z + b * 0.55), _v(0, -h * 0.5, z + b * 0.82)), _line(_v(0, -h * 1.4, z + b * 0.66), _v(0, -h * 0.8, z + b * 0.9)), fc, fc, {"nu": 3, "nv": 2, "rays": 5.0})
	var m := k.mark()
	k.fin(_line(_v(w * 0.85, -h * 0.15, z + b * 0.27), _v(w * 0.85, -h * 0.4, z + b * 0.29)), _line(_v(w * 2.4, -h * 0.35, z + b * 0.50), _v(w * 1.9, -h * 0.8, z + b * 0.46)), fc, fc, {"nu": 2, "nv": 2, "rays": 4.0})
	k.ball(_v(w * 0.55, h * 0.18, z + b * 0.12), h * 0.18, _v(1, 0.1, -0.2), skin.darkened(0.06), Org.SKIN, 6, 4)                # the eye, grown over
	k.mirror(m)
	return {"mesh": k.mesh(), "len": l, "tris": k.tris(), "mat": _mat("fish_swarm", {"body_len": l, "head_z": z, "hover": 0.0, "sheen": 0.35, "mottle": 0.06, "mottle_scale": 8.0, "bump": 0.1, "skin_rough": 0.35, "translucent": 0.7})}

## Crevice eel, 2.1 m: nose at z = 0, the body runs back along +z (fish_spine). Only the head ever leaves the crack.
## Its eyes carry a mirror behind them and throw a lamp's light straight back: COLOR.a marks them, `show.y` says how lit they are.
static func _eel() -> Dictionary:
	var k := Org.new(); var skin := Color(0.25, 0.23, 0.14); var pale := Color(0.64, 0.60, 0.40); var gum := Color(0.80, 0.74, 0.52)
	var paint := func(_t: float, a: float, p: Vector3) -> Color:
		if p.z < 0.15 and a > 0.62: return Color(gum, 0.0)                                                                   # a pale mouth, like any moray
		var net := absf(sin(p.z * 38.0 + sin(a * 9.0) * 1.7) * sin(a * 21.0 + p.z * 11.0))
		return Color(skin.lerp(pale, smoothstep(0.75, 0.95, net) * 0.55 + smoothstep(0.6, 1.0, a) * 0.25), 0.0)
	k.loft([[-0.005, 0.012, 0.010, 0.008, 0.006, 1], [0.02, 0.012, 0.030, 0.022, 0.010, 0.95], [0.07, 0.010, 0.048, 0.042, 0.014, 0.95], [0.13, 0.006, 0.060, 0.060, 0.020, 1], [0.19, 0.0, 0.066, 0.072, 0.060, 1],
		[0.30, 0, 0.068, 0.082, 0.078, 1], [0.8, 0, 0.066, 0.084, 0.080, 1], [1.4, 0, 0.056, 0.074, 0.070, 1], [1.85, 0, 0.034, 0.050, 0.046, 1], [2.10, 0, 0.006, 0.020, 0.018, 1]], 64, 16, paint)
	k.loft([[-0.008, -0.004, 0.008, 0.003, 0.005, 0.95], [0.02, -0.008, 0.028, 0.004, 0.012, 0.95], [0.08, -0.012, 0.044, 0.004, 0.022, 0.95], [0.14, -0.012, 0.054, 0.006, 0.030, 1], [0.19, -0.008, 0.050, 0.008, 0.036, 1]], 12, 12,
		func(_t: float, a: float, p: Vector3) -> Color: return Color(gum.darkened(0.1), 0.0) if a < 0.33 else Color(skin.lerp(pale, 0.3 + 0.2 * sin(p.z * 60.0)), 0.0), Org.SKIN + Org.JAW)
	var bone := Color(0.90, 0.88, 0.78); var m := k.mark()
	for i in 8:
		var t := i / 7.0; var z := lerpf(0.012, 0.13, t); var x := lerpf(0.010, 0.040, t)
		k.tooth(_v(x, 0.004, z), _v(0.1, -1.0, 0.25), 0.014 * (1.0 - t * 0.4) + 0.004, 0.0028, false, bone)
		k.tooth(_v(x * 0.95, -0.009, z + 0.005), _v(0.1, 1.0, 0.25), 0.010 * (1.0 - t * 0.4) + 0.003, 0.0024, true, bone)
	k.ball(_v(0.024, 0.031, 0.050), 0.0115, _v(0.7, 0.55, -0.45), Color(0.30, 0.34, 0.12, Org.GLOW), Org.EYE, 12, 8)
	k.tube(PackedVector3Array([_v(0.006, 0.010, 0.006), _v(0.009, 0.019, -0.004)]), 0.0035, 0.002, skin, skin.darkened(0.3), {"seg": 5})       # nostril tubes
	k.ball(_v(0.062, 0.004, 0.24), 0.008, _v(1, 0, 0.2), Color(0.03, 0.03, 0.02), Org.MOUTH, 6, 4)                                     # gill hole
	k.mirror(m)
	k.fin(PackedVector3Array([_v(0, 0.078, 0.26), _v(0, 0.084, 0.9), _v(0, 0.06, 1.6), _v(0, 0.012, 2.08)]), PackedVector3Array([_v(0, 0.108, 0.30), _v(0, 0.128, 0.95), _v(0, 0.10, 1.65), _v(0, 0.03, 2.12)]), skin, skin.darkened(0.25), {"nu": 40, "nv": 2, "rays": 0.0, "flex": 0.6})
	k.fin(PackedVector3Array([_v(0, -0.078, 1.0), _v(0, -0.06, 1.6), _v(0, -0.012, 2.08)]), PackedVector3Array([_v(0, -0.10, 1.05), _v(0, -0.09, 1.65), _v(0, -0.03, 2.12)]), skin, skin.darkened(0.25), {"nu": 24, "nv": 2, "rays": 0.0, "flex": 0.6})
	return {"mesh": k.mesh(), "len": 2.1, "tris": k.tris(), "eye": _v(0.024, 0.031, 0.050), "mat": _mat("fish_spine", {"body_len": 2.1, "head_z": 0.0, "waves": 1.2, "stiffness": 1.0, "head_sway": 0.02, "jaw_pivot": _v(0, -0.006, 0.17),
		"mottle": 0.4, "mottle_scale": 3.0, "bump": 0.6, "skin_rough": 0.42, "glow_color": Color(0.72, 1.0, 0.42), "glow_energy": 9.0, "iris": Color(0.55, 0.62, 0.22), "fin_flex": 0.02, "translucent": 0.15})}

## Stone grouper, 1.2 m. Heavy, blotched like the concrete it lives in. Keeps one room and the doorway of it.
static func _grouper() -> Dictionary:
	var d := _bony({"len": 1.2, "h": 0.25, "w": 0.15, "back": Color(0.33, 0.29, 0.22), "belly": Color(0.66, 0.60, 0.48), "bars": 5.0, "bar": Color(0.17, 0.14, 0.11), "fin": Color(0.32, 0.27, 0.19), "eye": 0.024, "iris": Color(0.72, 0.52, 0.22), "fork": 0.0, "spiny": true, "gape": 1.55})
	var m: ShaderMaterial = d.mat
	for p: Array in [["mottle", 0.75], ["mottle_scale", 2.2], ["scales", 38.0], ["spots", 7.0], ["waves", 0.6], ["stiffness", 2.6]]: m.set_shader_parameter(p[0], p[1])
	return d

## Den octopus, arms half a metre. Faces -Z; arm i leaves the body at angle TAU * (i + 0.5) / 8 and lies straight out: fish_octopus curls
## the arms, lets the mantle breathe and paints its moods. UV.x = arm number + distance along it, UV2 = (distance along, 1) on the arms.
const OCTO_ROOT := Vector3(0.0, 0.030, -0.010)
const OCTO_R := 0.045
static func _octopus() -> Dictionary:
	var k := Org.new(); var skin := Color(0.56, 0.25, 0.16); var pale := Color(0.86, 0.74, 0.64); var cream := Color(0.94, 0.86, 0.76)
	var paint := func(_t: float, a: float, p: Vector3) -> Color:
		var c := skin.lerp(pale, smoothstep(0.55, 0.95, a) * 0.6); c = c.darkened(0.22 * smoothstep(0.3, 0.9, sin(p.x * 90.0) * sin(p.z * 70.0 + p.y * 40.0))); return Color(c, 0.0)
	k.loft([[-0.075, 0.060, 0.020, 0.018, 0.016, 1], [-0.06, 0.066, 0.042, 0.036, 0.030, 1], [-0.03, 0.074, 0.058, 0.050, 0.040, 1], [0.0, 0.080, 0.056, 0.046, 0.042, 1], [0.03, 0.094, 0.064, 0.060, 0.050, 1],
		[0.08, 0.114, 0.074, 0.070, 0.058, 1], [0.13, 0.126, 0.066, 0.062, 0.052, 1], [0.17, 0.130, 0.042, 0.040, 0.036, 1], [0.195, 0.130, 0.010, 0.010, 0.010, 1]], 22, 18, paint)
	k.vase(PackedVector2Array([Vector2(0.060, 0.012), Vector2(0.056, 0.034), Vector2(0.044, 0.050), Vector2(0.024, 0.060), Vector2(0.0, 0.062)]), _v(0, 0, -0.012), 20,
		func(_t: float, _u: float, _p: Vector3) -> Color: return Color(skin.darkened(0.1), 0.0))                              # the web between the arms
	var m := k.mark()
	k.ball(_v(0.036, 0.098, -0.030), 0.017, _v(1, 0.5, -0.1), skin.darkened(0.05), Org.SKIN, 10, 6)                        # eye bump
	k.ball(_v(0.048, 0.104, -0.031), 0.0105, _v(1, 0.55, -0.25), Color(0.75, 0.62, 0.30), Org.EYE, 12, 7)
	k.tooth(_v(0.044, 0.118, -0.030), _v(0.2, 1, 0.1), 0.012, 0.004, false, skin)                                       # horn over the eye
	k.tube(PackedVector3Array([_v(0.052, 0.062, 0.000), _v(0.066, 0.052, -0.004), _v(0.074, 0.046, -0.010)]), 0.008, 0.006, skin, skin.lightened(0.1), {"seg": 6})     # siphon
	k.mirror(m)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0; var d := _v(cos(a), 0, sin(a)); var s := _v(-sin(a), 0, cos(a)); var r0 := OCTO_ROOT + d * OCTO_R; var ln := 0.50; var pts := PackedVector3Array()
		for j in 12: pts.append(r0 + d * ln * j / 11.0)
		k.tube(pts, 0.021, 0.0025, skin, pale, {"seg": 7, "u0": float(i), "f0": 0.0, "f1": 1.0, "part": Org.FIN})
		for j in 13:                                                                      # two rows of suckers underneath
			var t := (j + 0.7) / 14.0; var r := lerpf(0.021, 0.0025, t)
			for side: float in [1.0, -1.0]:
				var base := k.verts.size()
				k.ball(r0 + d * ln * t + s * r * 0.42 * side + Vector3.DOWN * r * 0.78, 0.0058 * (1.0 - t * 0.7), Vector3.DOWN, cream, Org.SKIN, 6, 3)
				for q in range(base, k.verts.size()): k.uvs[q] = Vector2(i + t * 0.98, 0.5); k.uv2s[q] = Vector2(t, Org.FIN)
	return {"mesh": k.mesh(), "len": 0.6, "tris": k.tris(), "mat": _mat("fish_octopus", {"root_r": OCTO_R, "arm_root": OCTO_ROOT, "mottle": 0.55, "mottle_scale": 9.0, "bump": 1.2, "skin_rough": 0.55, "iris": Color(0.80, 0.66, 0.30), "slit_pupil": 1.0, "translucent": 0.2})}

## Chain siphonophore, 12 m of colony. Float and swimming bells at the front (z = 0), then a stem with a stomach, a shield and a
## lit fishing line every quarter metre. fish_spine bends it along the path the bells swam and runs its lights.
static func _siphonophore() -> Dictionary:
	var k := Org.new(); var glass := Color(0.80, 0.86, 0.92); var stem := Color(0.88, 0.82, 0.72); var red := Color(0.82, 0.28, 0.14); var ln := 12.0
	k.ball(_v(0, 0.025, -0.02), 0.032, _v(0, 0, -1), Color(0.95, 0.58, 0.28, 0.5), Org.SKIN, 10, 7, _v(1, 1, 1.6))                # the gas float
	for i in 10:                                                                          # swimming bells in two rows
		var s := 1.0 if i % 2 == 0 else -1.0; var z := 0.07 + i * 0.052
		k.ball(_v(s * 0.030, -0.008, z), 0.040, _v(s, -0.3, 0.4), Color(glass, 0.22), Org.SKIN, 10, 6, _v(0.85, 0.75, 1.15))
	var spine := PackedVector3Array()
	for j in 26: var t := j / 25.0; spine.append(_v(0.0, 0.004 * sin(t * 40.0), lerpf(0.05, ln, t)))
	k.tube(spine, 0.007, 0.003, Color(stem, 0.12), Color(stem, 0.12), {"seg": 5, "n": 60})
	for i in 44:                                                                          # a shield, a stomach, a lit line with knots
		var z := 0.72 + i * 0.255; var j0 := fposmod(sin(i * 4.7) * 13.3, 1.0); var tl := 0.30 + 0.50 * j0
		k.ball(_v(0, 0.012, z), 0.020, _v(0, 1, 0), Color(glass, 0.30), Org.SKIN, 8, 5, _v(1.1, 0.6, 1.3))
		k.ball(_v(0, -0.020, z + 0.03), 0.010, _v(0, -1, 0), Color(red, 0.15), Org.SKIN, 6, 4, _v(1, 1.8, 1))
		var pts := PackedVector3Array()
		for j in 6: var t := j / 5.0; pts.append(_v(0.02 * sin(t * 5.0 + i), -0.03 - tl * t, z + 0.06 + tl * 0.35 * t * t))
		k.tube(pts, 0.0025, 0.0008, Color(stem, 0.3), Color(0.8, 0.9, 1.0, Org.GLOW), {"seg": 3, "part": Org.FIN, "f0": 0.0, "f1": 1.0})
		for j in 3: k.ball(pts[2 + j] + _v(0.006, 0, 0), 0.0055, Vector3.UP, Color(0.72, 0.88, 1.0, Org.GLOW), Org.SKIN, 5, 3)
	return {"mesh": k.mesh(), "len": ln, "tris": k.tris(), "mat": _mat("fish_spine", {"body_len": ln, "head_z": 0.0, "waves": 1.0, "stiffness": 1.0, "head_sway": 0.3, "mottle": 0.1, "bump": 0.0, "skin_rough": 0.3,
		"glow_color": Color(0.38, 0.66, 1.0), "glow_energy": 3.4, "glow_run": 1.0, "fin_flex": 0.004, "translucent": 0.8, "shine": 0.3})}

## Giant isopod, 40 cm of armour plates on fourteen legs. Walks forward, not sideways (fish_crab with the step along z).
static func _isopod() -> Dictionary:
	var k := Org.new(); var shell := Color(0.70, 0.64, 0.68); var under := Color(0.88, 0.82, 0.78); var y := 0.055
	var paint := func(_t: float, a: float, p: Vector3) -> Color:
		var c := shell.lerp(under, smoothstep(0.5, 0.7, a)); var seg := fposmod((p.z + 0.13) / 0.034, 1.0)
		if p.z > -0.13 and p.z < 0.13: c = c.darkened(0.32 * smoothstep(0.72, 0.95, seg) * (1.0 - a))                     # plates overlap front over back
		c.a = 0.0; return c
	k.loft([[-0.188, y - 0.006, 0.045, 0.012, 0.010, 0.7], [-0.172, y + 0.0, 0.085, 0.028, 0.018, 0.62], [-0.13, y + 0.004, 0.106, 0.044, 0.024, 0.58], [-0.04, y + 0.006, 0.118, 0.054, 0.028, 0.58],
		[0.06, y + 0.006, 0.112, 0.052, 0.026, 0.58], [0.13, y + 0.004, 0.090, 0.042, 0.022, 0.62], [0.17, y + 0.002, 0.068, 0.030, 0.020, 0.7], [0.205, y - 0.004, 0.036, 0.012, 0.012, 0.9]], 34, 26, paint)
	var dark := shell.darkened(0.35); var tip := under.lerp(shell, 0.4); var m := k.mark()
	k.ball(_v(0.072, y + 0.026, -0.160), 0.020, _v(1, 0.6, -0.5), Color(0.06, 0.05, 0.06), Org.EYE, 10, 6, _v(0.7, 0.5, 1.3))      # compound eyes, wide set
	k.tube(PackedVector3Array([_v(0.030, y + 0.004, -0.182), _v(0.070, y + 0.012, -0.235), _v(0.140, y + 0.004, -0.220), _v(0.185, y - 0.012, -0.120), _v(0.200, y - 0.024, -0.020)]), 0.0040, 0.0012, shell, tip, {"seg": 5, "n": 14, "part": 5.0, "f0": 0.0, "f1": 1.0})    # feelers, raised when alarmed
	k.tube(PackedVector3Array([_v(0.014, y + 0.010, -0.186), _v(0.026, y + 0.028, -0.214), _v(0.040, y + 0.036, -0.236)]), 0.0030, 0.0012, shell, tip, {"seg": 4, "n": 4, "part": 5.0, "f0": 0.0, "f1": 1.0})
	for i in 7:                                                                           # seven pairs of legs: hip, knee, foot
		var z := -0.115 + i * 0.038; var back := (i - 3.0) * 0.012
		var hip := _v(0.080, y - 0.018, z); var knee := _v(0.150, y + 0.006, z + back); var foot := _v(0.178, 0.0, z + back * 2.0)
		k.tube(PackedVector3Array([hip, hip.lerp(knee, 0.5) + _v(0, 0.008, 0), knee]), 0.0085, 0.0065, shell, shell, {"seg": 6, "part": 1.0, "u0": float(i * 2), "f0": 0.0, "f1": 0.5, "cap": false})
		k.tube(PackedVector3Array([knee, knee.lerp(foot, 0.5) + _v(0.004, 0.002, 0), foot]), 0.0065, 0.0018, shell, dark, {"seg": 6, "part": 1.0, "u0": float(i * 2), "f0": 0.5, "f1": 1.0})
		var kb := k.verts.size(); k.ball(knee, 0.0075, Vector3.UP, shell, 1.0, 6, 4, Vector3.ONE, 0.5)
		for q in range(kb, k.uvs.size()): k.uvs[q].x = i * 2.0 + 0.5                       # the knee steps with its leg
	k.fin(_line(_v(0.020, y - 0.004, 0.198), _v(0.032, y - 0.004, 0.180)), _line(_v(0.060, y - 0.010, 0.255), _v(0.075, y - 0.010, 0.225)), shell, dark, {"thick": 0.004, "nu": 5, "nv": 4, "part": 0.0, "flex": 0.0})     # tail fan
	k.mirror(m)
	return {"mesh": k.mesh(), "len": 0.42, "tris": k.tris(), "mat": _mat("fish_crab", {"mottle": 0.18, "mottle_scale": 6.0, "bump": 0.8, "skin_rough": 0.42, "iris": Color(0.05, 0.05, 0.06), "step_dir": Vector3(0, 0, -1), "leg_lag": 0.9, "side_lag": PI})}

## Black angler, 30 cm. All mouth, a fishing rod over it, and a pale light at the end. A male the size of a thumb hangs on its belly for life.
static func _angler() -> Dictionary:
	var k := Org.new(); var skin := Color(0.125, 0.092, 0.080); var gum := Color(0.32, 0.12, 0.11); var bone := Color(0.84, 0.86, 0.84)
	var paint := func(_t: float, a: float, p: Vector3) -> Color: return Color(gum, 0.0) if p.z < -0.07 and a > 0.62 and p.y < 0.01 else Color(skin.lerp(Color(0.24, 0.19, 0.17), smoothstep(0.6, 1.0, a)), 0.0)
	k.loft([[-0.165, 0.025, 0.030, 0.020, 0.010, 0.9], [-0.152, 0.025, 0.072, 0.046, 0.014, 0.9], [-0.11, 0.018, 0.102, 0.088, 0.020, 0.92], [-0.05, 0.006, 0.116, 0.112, 0.062, 1], [0.02, 0, 0.110, 0.116, 0.102, 1],
		[0.08, 0, 0.080, 0.090, 0.082, 1], [0.13, 0, 0.034, 0.046, 0.040, 1], [0.165, 0, 0.012, 0.022, 0.020, 1]], 28, 22, paint)
	k.loft([[-0.188, -0.004, 0.030, 0.006, 0.012, 0.9], [-0.162, -0.022, 0.086, 0.008, 0.030, 0.9], [-0.10, -0.044, 0.104, 0.010, 0.062, 0.95], [-0.04, -0.054, 0.104, 0.016, 0.084, 1], [0.0, -0.044, 0.092, 0.020, 0.084, 1]], 14, 18,
		func(_t: float, a: float, _p: Vector3) -> Color: return Color(gum.darkened(0.2), 0.0) if a < 0.33 else Color(skin, 0.0), Org.SKIN + Org.JAW)
	var m := k.mark()
	for i in 6:                                                                           # needles that fold inwards
		var t := i / 5.0; var x := lerpf(0.022, 0.085, t); var z := lerpf(-0.160, -0.095, t)
		k.tooth(_v(x, 0.012, z), _v(-0.25, -1.0, 0.35), 0.032 * (1.0 - t * 0.5) + 0.010, 0.0030, false, bone)
		k.tooth(_v(x * 1.05, -0.018, z - 0.012), _v(-0.2, 1.0, 0.25), 0.042 * (1.0 - t * 0.55) + 0.010, 0.0034, true, bone)
	k.ball(_v(0.060, 0.062, -0.090), 0.0065, _v(1, 0.5, -0.4), Color(0.2, 0.2, 0.2), Org.EYE, 8, 5)
	for w: Vector3 in [_v(0.088, 0.066, -0.055), _v(0.104, 0.050, -0.015), _v(0.108, 0.034, 0.025), _v(0.092, 0.024, 0.062), _v(0.066, 0.016, 0.092), _v(0.040, 0.010, 0.122), _v(0.076, 0.088, -0.020), _v(0.062, 0.090, 0.030)]:
		k.ball(w, 0.0055, w.normalized(), Color(0.42, 0.36, 0.32, 0.0), Org.SKIN, 6, 4)             # the pale pits it feels movement with
	k.fin(_line(_v(0.105, -0.010, -0.010), _v(0.100, -0.030, 0.010)), _line(_v(0.150, -0.020, 0.050), _v(0.130, -0.060, 0.060)), skin, skin.lightened(0.05), {"nu": 6, "nv": 3, "rays": 6.0, "scallop": 0.2, "flex": 0.5})
	k.mirror(m)
	k.fin(_line(_v(0, 0.0, 0.160), _v(0, 0.0, 0.165)), _line(_v(0, 0.070, 0.250), _v(0, -0.070, 0.250), _v(0, 0, 0.02)), skin, skin.lightened(0.06), {"nu": 8, "nv": 4, "rays": 7.0, "scallop": 0.25})
	k.fin(_line(_v(0, 0.080, 0.080), _v(0, 0.040, 0.140)), _line(_v(0, 0.125, 0.115), _v(0, 0.065, 0.165)), skin, skin, {"nu": 6, "nv": 3, "rays": 5.0, "scallop": 0.2})
	k.fin(_line(_v(0, -0.075, 0.080), _v(0, -0.036, 0.140)), _line(_v(0, -0.120, 0.115), _v(0, -0.062, 0.165)), skin, skin, {"nu": 6, "nv": 3, "rays": 5.0, "scallop": 0.2})
	k.tube(PackedVector3Array([_v(0, 0.108, -0.085), _v(0, 0.168, -0.120), _v(0, 0.200, -0.190), _v(0, 0.188, -0.262), _v(0, 0.172, -0.282)]), 0.0038, 0.0020, skin, Color(0.30, 0.30, 0.30), {"seg": 5, "n": 14, "part": Org.FIN, "f0": 0.1, "f1": 0.6})     # the rod
	k.ball(_v(0, 0.160, -0.286), 0.0135, Vector3.DOWN, Color(0.82, 1.0, 0.92, Org.GLOW), Org.FIN, 10, 7, _v(1, 1.2, 1), 0.6)     # the lure sways with the rod
	for i in 3: var a := TAU * i / 3.0; k.tube(PackedVector3Array([_v(0, 0.150, -0.286), _v(cos(a) * 0.010, 0.135, -0.286 + sin(a) * 0.010), _v(cos(a) * 0.016, 0.112, -0.286 + sin(a) * 0.016)]), 0.0015, 0.0004, Color(0.7, 0.9, 0.85, 0.7), Color(0.7, 0.9, 0.85, 0.15), {"seg": 3, "part": Org.FIN, "f0": 0.6, "f1": 0.8})
	k.loft([[0.000, -0.112, 0.004, 0.004, 0.004, 1], [0.012, -0.118, 0.010, 0.010, 0.009, 1], [0.035, -0.124, 0.008, 0.008, 0.008, 1], [0.050, -0.126, 0.002, 0.003, 0.003, 1]], 8, 8,
		func(_t: float, _a: float, _p: Vector3) -> Color: return Color(0.30, 0.27, 0.26, 0.0))                                # the male
	return {"mesh": k.mesh(), "len": 0.42, "lure": _v(0, 0.160, -0.286), "tris": k.tris(), "mat": _mat("fish", {"body_len": 0.33, "head_z": -0.165, "waves": 0.6, "stiffness": 2.2, "head_sway": 0.02, "jaw_pivot": _v(0, -0.01, -0.02),
		"mottle": 0.45, "mottle_scale": 9.0, "bump": 1.0, "skin_rough": 0.62, "iris": Color(0.3, 0.3, 0.3), "glow_color": Color(0.55, 1.0, 0.85), "glow_energy": 9.0, "fin_flex": 0.15, "translucent": 0.2})}
