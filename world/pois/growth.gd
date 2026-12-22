extends RefCounted
## Marine growth on a find, by depth and by how long it has been down. Runs on worker threads: it only adds shapes to the kit.
## Shelf: pinkish coralline crust, olive weed, dull orange sponge, mauve soft coral. Slope: pale crust, ochre sponges, white and peach
## anemones. Deep: a grey drape of silt on everything flat, glass sponges, white anemones, and on old steel, rusticles.
## age 0 a year or two (a few spots), 1 under ten years, 2 a few decades, 3 a century (the wreck is half reef).
const Kit := preload("res://world/pois/kit.gd")
const DENSITY := [0.35, 0.9, 1.7, 3.0]         ## growths per square metre of upward face
const BUDGET := [70, 150, 240, 360]            ## most growths on one find
const SIZE := [0.75, 1.0, 1.25, 1.7]

## sRGB albedo. Kept close to the steel and wood they grow on: under the lamp a wreck should read as one furred shape, not confetti.
static func colours(band: int) -> Dictionary:
	match band:
		0: return {"crust": Color(0.36, 0.30, 0.29), "crust2": Color(0.31, 0.31, 0.26), "weed": Color(0.27, 0.28, 0.14), "sponge": Color(0.58, 0.39, 0.19), "soft": Color(0.40, 0.29, 0.36)}
		1: return {"crust": Color(0.33, 0.33, 0.30), "crust2": Color(0.29, 0.28, 0.24), "sponge": Color(0.62, 0.53, 0.27), "anemone": Color(0.74, 0.68, 0.61), "soft": Color(0.66, 0.46, 0.36)}
	return {"crust": Color(0.40, 0.39, 0.35), "crust2": Color(0.35, 0.33, 0.29), "sponge": Color(0.70, 0.70, 0.66), "anemone": Color(0.80, 0.78, 0.74), "rusticle": Color(0.40, 0.21, 0.10)}

## One growth's material: the band colour, a little lighter or darker and a little greyer each time (the colour rides on the
## vertices, so this costs no draw calls).
static func _vary(c: Color, r: RandomNumberGenerator) -> String:
	var g := c.get_luminance()
	var v := c.lerp(Color(g, g, g), r.randf_range(0.0, 0.35)) * r.randf_range(0.82, 1.1)
	return Kit.tint("insulation", Color(v.r, v.g, v.b))

static func band_of(depth: float) -> int: return 0 if depth < 60.0 else (1 if depth < 185.0 else 2)

static func apply(k: Kit) -> void:
	var band := band_of(k.depth); var age := clampi(k.age, 0, 3); var c := colours(band)
	var m := {}
	for key: String in c: m[key] = Kit.tint("insulation", c[key])
	var area := 0.0
	for p: Array in k.patches: area += (p[1] as Vector2).x * (p[1] as Vector2).y
	var want: float = area * DENSITY[age]
	var scale := minf(1.0, BUDGET[age] / maxf(want, 1.0))
	var sz: float = SIZE[age]
	var r := k.rng
	for p: Array in k.patches:
		var f: Transform3D = p[0]; var e: Vector2 = p[1]
		var n: int = int(e.x * e.y * DENSITY[age] * scale + r.randf())
		if band == 2 and age >= 1 and e.x > 0.6 and e.y > 0.6:              # a skin of silt over anything flat
			_at(k, f, Vector3(0, 0.012, 0), func(kk: MeshKit) -> void: kk.box(Vector3(e.x * 0.94, 0.024, e.y * 0.94), Vector3.ZERO, m.crust2, 0.008))
		for i in n:
			var at := Vector3(r.randf_range(-0.5, 0.5) * e.x * 0.92, 0.0, r.randf_range(-0.5, 0.5) * e.y * 0.92)
			var roll := r.randf()
			match band:
				0:
					if roll < 0.45: _crust(k, f, at, r, sz, m.crust if r.randf() < 0.6 else m.crust2)
					elif roll < 0.72: _weed(k, f, at, r, sz, m.weed)
					elif roll < 0.88: _lump(k, f, at, r, sz, m.sponge)
					else: _lump(k, f, at, r, sz * 0.8, m.soft)
				1:
					if roll < 0.5: _crust(k, f, at, r, sz, m.crust if r.randf() < 0.6 else m.crust2)
					elif roll < 0.72: _anemone(k, f, at, r, sz, m.anemone)
					elif roll < 0.9: _lump(k, f, at, r, sz, m.sponge)
					else: _anemone(k, f, at, r, sz * 0.8, m.soft)
				_:
					if roll < 0.45: _crust(k, f, at, r, sz * 0.8, m.crust)
					elif roll < 0.75: _anemone(k, f, at, r, sz, m.anemone)
					else: _vase(k, f, at, r, sz, m.sponge)
	if (band == 2 and age >= 1) or (band == 1 and age >= 2):
		var left := int(BUDGET[age] * 0.5)
		for h: Array in k.hangs:
			var f: Transform3D = h[0]; var e: Vector2 = h[1]
			var n := mini(left, int(e.x * e.y * (1.2 if band == 2 else 0.5) * (age + 1) * 0.5 + r.randf()))
			left -= n
			for i in n:
				var at := Vector3(r.randf_range(-0.5, 0.5) * e.x * 0.9, 0.0, r.randf_range(-0.5, 0.5) * e.y * 0.9)
				var l := r.randf_range(0.12, 0.45) * sz
				_at(k, f, at + Vector3(0, l * 0.5, 0), func(kk: MeshKit) -> void: kk.cyl(r.randf_range(0.03, 0.07) * sz, l, Vector3.ZERO, m.get("rusticle", m.crust2), Vector3.ZERO, 5, 0.0, 0.006))

## Runs `draw` with the kit's frame moved to a point on a patch.
static func _at(k: MeshKit, f: Transform3D, at: Vector3, draw: Callable, rot := Vector3.ZERO) -> void:
	var o := k.xf; k.xf = f * Transform3D(Basis.from_euler(rot * (PI / 180.0)), at)
	draw.call(k)
	k.xf = o

static func _crust(k: MeshKit, f: Transform3D, at: Vector3, r: RandomNumberGenerator, sz: float, mat: String) -> void:
	var rad := r.randf_range(0.06, 0.2) * sz; var h := r.randf_range(0.02, 0.06) * sz
	_at(k, f, at + Vector3(0, -0.01, 0), func(kk: MeshKit) -> void: kk.lathe(PackedVector2Array([Vector2(rad, 0), Vector2(rad * 0.85, h * 0.6), Vector2(rad * 0.45, h * 0.95), Vector2(0, h)]), Vector3.ZERO, mat, Vector3.ZERO, 9, true), Vector3(0, r.randf() * 60.0, 0))

## A sponge or soft coral: a rounded knob, sometimes two side by side.
static func _lump(k: MeshKit, f: Transform3D, at: Vector3, r: RandomNumberGenerator, sz: float, mat: String) -> void:
	for j in (2 if r.randf() < 0.35 else 1):
		var rad := r.randf_range(0.05, 0.13) * sz; var h := r.randf_range(0.07, 0.26) * sz; var w := r.randf_range(0.75, 1.15)
		var p := PackedVector2Array([Vector2(rad * 0.8, -0.01), Vector2(rad, h * 0.3), Vector2(rad * w, h * 0.7), Vector2(rad * w * 0.6, h * 0.95), Vector2(0, h)])
		_at(k, f, at + Vector3(j * rad * 1.6, 0, 0), func(kk: MeshKit) -> void: kk.lathe(p, Vector3.ZERO, mat, Vector3.ZERO, 7, true), Vector3(r.randf_range(-12, 12), r.randf() * 60.0, r.randf_range(-12, 12)))

static func _vase(k: MeshKit, f: Transform3D, at: Vector3, r: RandomNumberGenerator, sz: float, mat: String) -> void:
	var rad := r.randf_range(0.05, 0.1) * sz; var h := r.randf_range(0.25, 0.6) * sz
	_at(k, f, at + Vector3(0, h * 0.5, 0), func(kk: MeshKit) -> void: kk.cyl(rad * 0.6, h, Vector3.ZERO, mat, Vector3.ZERO, 7, 0.0, rad * 1.5), Vector3(r.randf_range(-10, 10), 0, r.randf_range(-10, 10)))

## Kelp-like blades, three or four from one holdfast, leaning with the current.
static func _weed(k: MeshKit, f: Transform3D, at: Vector3, r: RandomNumberGenerator, sz: float, mat: String) -> void:
	var lean := r.randf_range(10.0, 30.0)
	for j in r.randi_range(3, 4):
		var h := r.randf_range(0.25, 0.6) * sz
		_at(k, f, at + Vector3(r.randf_range(-0.04, 0.04), h * 0.5, r.randf_range(-0.04, 0.04)), func(kk: MeshKit) -> void: kk.box(Vector3(r.randf_range(0.035, 0.06) * sz, h, 0.01), Vector3.ZERO, mat, 0.0), Vector3(lean + r.randf_range(-12, 12), j * 47.0 + r.randf_range(-15, 15), r.randf_range(-8, 8)))

static func _anemone(k: MeshKit, f: Transform3D, at: Vector3, r: RandomNumberGenerator, sz: float, mat: String) -> void:
	var h := r.randf_range(0.06, 0.16) * sz; var rad := r.randf_range(0.03, 0.05) * sz
	var lean := Vector3(r.randf_range(-15, 15), 0, r.randf_range(-15, 15))
	_at(k, f, at, func(kk: MeshKit) -> void: kk.cyl(rad, h, Vector3(0, h * 0.5, 0), mat, Vector3.ZERO, 6, 0.0, rad * 0.8), lean)
	_at(k, f, at, func(kk: MeshKit) -> void: kk.cyl(rad * 2.1, rad * 0.9, Vector3(0, h + rad * 0.4, 0), mat, Vector3.ZERO, 7, 0.0, rad * 2.6), lean)
