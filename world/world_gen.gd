class_name WorldGen
extends RefCounted
## The seabed as pure functions of (x, z). Safe to call from anywhere, any thread. The map runs from the shelf (north, -Z)
## down to the trench (south, +Z). x: -1200..1200, z: -500..1900. The player starts near (0, 0) at 24 m.
## Shape: dunes and reefs on the shelf, a terraced drop-off, a dark plain with a vent field, the wall, the trench floor.
## One main canyon starts about 130 m from the start and leads all the way down (`canyon(z)`).
const X_MIN := -1200.0
const X_MAX := 1200.0
const Z_MIN := -500.0
const Z_MAX := 1900.0
const START_Y := -24.0
## [z, depth] profile before noise. Past the map edge the far wall of the trench climbs again.
const PROFILE := [[-900.0, 9.0], [-500.0, 14.0], [-120.0, 20.0], [90.0, 27.0], [230.0, 48.0], [420.0, 130.0], [620.0, 205.0], [900.0, 250.0], [1040.0, 420.0],
	[1240.0, 640.0], [1400.0, 860.0], [1900.0, 960.0], [1960.0, 940.0], [2250.0, 430.0]]
const LUT_OFF := 900.0                    ## LUT index = z + LUT_OFF, one entry per metre
const LUT_N := 3152
const LUT_MAX := 3150.0
const WARP := 110.0                       ## how far the depth contours wander, m
const VENT_FLAT := 5.5                    ## level shoulder round a vent, m (a 2.4 m generator plus walking room)
const PAD_CELL := 32.0
const CANYON_WALL := 1.75                 ## rise over run of the canyon sides

static var _n1: FastNoiseLite             ## broad hills
static var _n2: FastNoiseLite             ## 30 m lumps
static var _n3: FastNoiseLite             ## contour warp and vent field mask
static var _reefn: FastNoiseLite
static var _ridge: FastNoiseLite          ## near zero along lines: gullies, spurs, fissures
static var _micro: FastNoiseLite
static var _seed := -1
static var _ready := false
static var _lock := Mutex.new()
static var _base := PackedFloat32Array()  ## depth profile
static var _cx := PackedFloat32Array()    ## canyon centre line x
static var _cd := PackedFloat32Array()    ## canyon floor depth, 0 = no canyon
static var _cw := PackedFloat32Array()    ## canyon half width
static var _cc := PackedFloat32Array()    ## cosine of the centre line's heading, turns dx into a true distance
static var _home := Vector2(-50, -40)     ## the reef you can see from the first base
static var _vents: Array[Vector3] = []
static var _pads := {}                    ## Vector2i(PAD_CELL grid) -> Array[Vector3] of vents near that cell
static var _forms := {}                   ## Vector2i(FORM_TILE grid) -> formation list

static func _noise(sd: int, freq: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new(); n.seed = sd; n.frequency = freq; n.fractal_octaves = oct
	return n

static func setup(seed_value: int) -> void:
	if _ready and _seed == seed_value: return
	_lock.lock()
	if not _ready or _seed != seed_value:
		_ready = false; _seed = seed_value; _forms = {}; _pads = {}; _vents = []
		_n1 = _noise(seed_value, 0.0045, 4); _n2 = _noise(seed_value + 7, 0.03, 3); _n3 = _noise(seed_value + 13, 0.0022, 2)
		_reefn = _noise(seed_value + 29, 0.011, 2); _ridge = _noise(seed_value + 41, 0.022, 2); _micro = _noise(seed_value + 53, 0.13, 2)
		var rng := RandomNumberGenerator.new(); rng.seed = seed_value * 17 + 3
		var a := rng.randf_range(PI * 0.95, PI * 1.55)                        # west to north: away from the canyon
		_home = Vector2(cos(a), sin(a)) * 60.0
		_build_luts(rng); _build_vents()
		_ready = true
		_build_caves()
	_lock.unlock()

## Called before reading the tables. When a setup runs on another thread, wait for it instead of starting a second one
## with the wrong seed; only a world that was never set up falls back to the default seed.
static func _wait() -> void:
	_lock.lock(); var never := _seed < 0; _lock.unlock()
	if never: setup(1337)

static func _profile(z: float) -> float:
	for i in range(1, PROFILE.size()):
		if z <= PROFILE[i][0]:
			var t: float = clampf((z - PROFILE[i - 1][0]) / (PROFILE[i][0] - PROFILE[i - 1][0]), 0.0, 1.0)
			return lerpf(PROFILE[i - 1][1], PROFILE[i][1], t * t * (3.0 - 2.0 * t))
	return PROFILE[PROFILE.size() - 1][1]

static func _build_luts(rng: RandomNumberGenerator) -> void:
	_base.resize(LUT_N); _cx.resize(LUT_N); _cd.resize(LUT_N); _cw.resize(LUT_N); _cc.resize(LUT_N)
	for i in LUT_N: _base[i] = _profile(i - LUT_OFF)
	# centre line: a meander that starts east of the first base
	var p1 := rng.randf() * TAU; var p2 := rng.randf() * TAU
	var m := func(z: float) -> float: return 85.0 * sin(z * 0.006 + p1) + 42.0 * sin(z * 0.0135 + p2)
	var m0: float = m.call(130.0)
	for i in LUT_N: _cx[i] = 78.0 + float(m.call(i - LUT_OFF)) - m0
	for i in LUT_N:
		var s := _cx[mini(i + 1, LUT_N - 1)] - _cx[maxi(i - 1, 0)]
		_cc[i] = 1.0 / sqrt(1.0 + s * s * 0.25)
		_cw[i] = lerpf(11.0, 27.0, smoothstep(120.0, 900.0, i - LUT_OFF))
	# floor: a little below the ground around it, and never steeper than 0.9 so a submarine can follow it down
	var warp := PackedFloat32Array(); warp.resize(LUT_N)
	for i in LUT_N: warp[i] = _n3.get_noise_2d(_cx[i], i - LUT_OFF) * WARP
	var run := 0.0
	for i in 50: run += warp[i]
	for i in LUT_N:
		run += warp[mini(i + 50, LUT_N - 1)] - (warp[i - 51] if i > 50 else 0.0)
		_cd[i] = run / 101.0                                                   # smoothed warp, only for now
	for i in range(LUT_N - 1, -1, -1):
		var z := i - LUT_OFF
		var ground := _base[clampi(i + int(_cd[i]), 0, LUT_N - 1)]
		var want := ground + lerpf(0.0, 26.0, smoothstep(140.0, 420.0, z)) + 24.0 * smoothstep(600.0, 900.0, z) * (1.0 - smoothstep(780.0, 860.0, ground))
		var d := maxf(want, (_cd[i + 1] if i + 1 < LUT_N else 0.0) - 0.9)
		_cd[i] = 0.0 if z < 105.0 or ground > 890.0 else minf(d, ground + (z - 118.0) * 0.4)

static func base_depth(z: float) -> float:
	if not _ready: _wait()
	var f := clampf(z + LUT_OFF, 0.0, LUT_MAX); var i := int(f)
	return lerpf(_base[i], _base[i + 1], f - i)

## The canyon at this z: centre x, floor depth (0 = none here), half width. Follow it from z 130 to 1400 to reach the trench.
static func canyon(z: float) -> Dictionary:
	if not _ready: _wait()
	var i := int(clampf(z + LUT_OFF, 0.0, LUT_MAX))
	return {"x": _cx[i], "depth": _cd[i], "half": _cw[i]}

## The KESTREL cable: in from the shore at the north edge, straight down the shelf to the canyon head, then along the canyon
## floor to the station. Rocks keep out of its lane; the terrain draws it and its marker lamps. x of the cable at z.
const CABLE_Z := Vector2(-490.0, 1400.0)
const CABLE_HEAD := 118.0
static func cable_x(z: float) -> float:
	if not _ready: _wait()
	var i := int(clampf(maxf(z, CABLE_HEAD) + LUT_OFF, 0.0, LUT_MAX))
	return _cx[i] + 2.2 * sin(z * 0.031) + 1.1 * sin(z * 0.087 + 1.3)

## 0..1: how much living and dead coral rock stands here. Only means something on the shelf.
static func reef(x: float, z: float) -> float:
	var v := _reefn.get_noise_2d(x, z) + 0.45 * _n1.get_noise_2d(x * 0.7 + 700.0, z * 0.7)      # reef country and open flats
	var r2 := x * x + z * z
	if r2 < 25000.0:
		var hx := x - _home.x; var hz := z - _home.y
		v += 0.95 * exp(-(hx * hx + hz * hz) / 560.0) - 0.7 * exp(-r2 / 900.0)
	return smoothstep(0.13, 0.36, v)

static func vent_mask(x: float, z: float) -> float:
	return smoothstep(0.06, 0.17, _n3.get_noise_2d(x * 1.7 + 900.0, z * 1.7))

## Natural depth (positive down) before the start area and vent pads are levelled.
static func _depth(x: float, z: float) -> float:
	var f := clampf(z + _n3.get_noise_2d(x, z) * WARP + LUT_OFF, 0.0, LUT_MAX)
	var i := int(f)
	var d := lerpf(_base[i], _base[i + 1], f - i)
	var big := _n1.get_noise_2d(x, z); var mid := _n2.get_noise_2d(x, z)
	var out := 0.0; var rough := 0.12
	if d < 64.0:                                                               # shelf: dunes with reefs standing on them
		var w := 1.0 - smoothstep(36.0, 64.0, d)
		var s := d - big * 5.0 - mid * 0.7 - 1.5 * smoothstep(0.26, 0.40, mid)      # low rock pavements in the sand
		var r := reef(x, z)
		if r > 0.0:
			s -= r * (1.6 + 4.6 * maxf(0.0, 1.0 - 2.6 * absf(_ridge.get_noise_2d(x * 1.6, z * 1.6))) + mid * 3.0)
			rough += r * 1.2
		out += w * maxf(s, 9.0)
	var c := smoothstep(36.0, 64.0, d) * (1.0 - smoothstep(180.0, 212.0, d)) + smoothstep(258.0, 320.0, d) * (1.0 - smoothstep(800.0, 885.0, d))
	if c > 0.0:                                                                # drop-off and wall: gullies, then ledges
		var deep := d > 235.0
		var g := 1.0 - smoothstep(0.0, 0.3, absf(_ridge.get_noise_2d(x * 0.6, z * 0.16)))
		var step := 36.0 if deep else 17.0
		var chip := -absf(_ridge.get_noise_2d(x * 5.0, z * 5.0)) * 6.0 + _micro.get_noise_2d(x * 1.7, z * 1.7) * 1.7      # flutes and buttresses, seen as sideways relief on a face
		var q := d + g * (26.0 if deep else 10.0) - big * (24.0 if deep else 11.0) - mid * 3.2 + chip
		var wander := big * 0.9 + mid * 0.22
		var t := q / step + wander; var k := floorf(t); var u := t - k
		var ledges := (k + 0.22 * u + 0.78 * smoothstep(0.60, 0.90, u) - wander) * step
		out += c * lerpf(q, ledges, clampf(0.8 + mid * 0.9, 0.35, 1.0))
		rough = maxf(rough, c * 0.9)
	if d > 180.0 and d < 320.0:                                                # twilight plain
		var w := smoothstep(180.0, 212.0, d) * (1.0 - smoothstep(258.0, 320.0, d))
		var s := d - big * 11.0 - mid * 1.2
		var v := vent_mask(x, z); var r := absf(_ridge.get_noise_2d(x, z))
		s -= v * (5.5 * maxf(0.0, 1.0 - r * 3.0) - 3.5 * (1.0 - smoothstep(0.0, 0.035, r)))      # pillow ridges split by fissures
		s += (1.0 - v) * 4.0 * smoothstep(0.36, 0.56, _reefn.get_noise_2d(x * 1.5, z * 1.5))   # pockmarks: old cold seeps
		out += w * s; rough = maxf(rough, w * v * 0.7)
	if d > 800.0:                                                              # trench floor with low scarps
		var w := smoothstep(800.0, 885.0, d)
		out += w * (d - big * 9.0 - mid * 1.0 - 7.0 * smoothstep(-0.02, 0.05, _ridge.get_noise_2d(x * 0.35, z * 0.35)) * smoothstep(0.0, 0.25, big))
	# main canyon
	var cf := clampf(z + LUT_OFF, 0.0, LUT_MAX); i = int(cf)
	if _cd[i] > 0.0:
		var side := maxf(0.0, absf(x - lerpf(_cx[i], _cx[i + 1], cf - i)) * _cc[i] + mid * 9.0 - _cw[i])
		var cut := lerpf(_cd[i], _cd[i + 1], cf - i) - side * CANYON_WALL
		if cut > out - 5.0:
			var t := cut / 22.0 + mid * 0.5; var k := floorf(t); var u := t - k
			if side > 0.0: cut = lerpf(cut, (k + 0.3 * u + 0.7 * smoothstep(0.5, 0.85, u) - mid * 0.5) * 22.0, minf(1.0, side * 0.12))
			cut -= mid * 1.4
			var h := clampf(0.5 + 0.5 * (cut - out) / 3.5, 0.0, 1.0)               # smooth maximum: a worn rim, not a knife edge
			out = lerpf(out, cut, h) + 3.5 * h * (1.0 - h)
			rough = maxf(rough, h * 0.8)
	var ax := absf(x)
	if ax > 1090.0: out = lerpf(out, out * 0.3, smoothstep(1090.0, 1260.0, ax))      # the map ends in cliffs, not in nothing
	return out - _micro.get_noise_2d(x, z) * rough

## World y of the seabed.
static func height(x: float, z: float) -> float:
	if not _ready: _wait()
	var d := _depth(x, z)
	var r2 := x * x + z * z
	if r2 < 2304.0:                                                            # level ground for the first base
		d = lerpf(d, -START_Y, smoothstep(0.0, 0.68, 1.0 - sqrt(r2) / 48.0))
	elif d > 170.0 and d < 345.0:
		var near = _pads.get(Vector2i(floori(x / PAD_CELL), floori(z / PAD_CELL)))
		if near != null:
			for v: Vector3 in near:
				var q := Vector2(x - v.x, z - v.z).length()
				if q < 14.0: d = lerpf(-v.y, d, smoothstep(VENT_FLAT, 14.0, q))
	return minf(-d, -8.0)

static func normal(x: float, z: float) -> Vector3:
	var e := 0.75
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()

## shelf | slope | plain | vents | wall | trench
static func biome(x: float, z: float) -> StringName:
	return _biome_at(-height(x, z), x, z)
static func _biome_at(d: float, x: float, z: float) -> StringName:
	if d < 60.0: return &"shelf"
	if d < 185.0: return &"slope"
	if d < 330.0: return &"vents" if _n3.get_noise_2d(x * 1.7 + 900.0, z * 1.7) > 0.12 else &"plain"
	if d < 760.0: return &"wall"
	return &"trench"

static func _build_vents() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = _seed * 31 + 5
	for i in 6000:
		if _vents.size() >= 26: break
		var x := rng.randf_range(X_MIN + 130, X_MAX - 130); var z := rng.randf_range(540.0, 1010.0)
		var d := _depth(x, z)
		if _biome_at(d, x, z) != &"vents" or d < 190.0 or d > 322.0: continue
		var p := Vector3(x, -d + 0.8, z)
		if not _vents.all(func(v): return v.distance_to(p) > 45.0): continue
		var flat := true
		for a in 6: flat = flat and absf(_depth(x + cos(a * TAU / 6.0) * 9.0, z + sin(a * TAU / 6.0) * 9.0) - d) < 6.5
		if flat: _vents.append(p)
	for v in _vents:
		for cx in range(floori((v.x - 14.0) / PAD_CELL), floori((v.x + 14.0) / PAD_CELL) + 1):
			for cz in range(floori((v.z - 14.0) / PAD_CELL), floori((v.z + 14.0) / PAD_CELL) + 1):
				var k := Vector2i(cx, cz)
				if not _pads.has(k): _pads[k] = []
				_pads[k].append(v)
## World positions of hydrothermal vents (deterministic). The ground is level for VENT_FLAT metres around each.
static func vents() -> Array[Vector3]:
	if not _ready: _wait()
	return _vents
static func nearest_vent(pos: Vector3, radius := 6.0) -> Vector3:
	var best := Vector3.INF; var bd := radius
	for v in vents():
		var d := Vector2(v.x - pos.x, v.z - pos.z).length()
		if d < bd: bd = d; best = v
	return best

## What the seabed holds here: item id -> weight. Used by ore placement and by the auto miner.
## The table follows the ground: lime on reefs, sand on the flats, metal where rock shows.
static func ore_table(x: float, z: float) -> Dictionary:
	match biome(x, z):
		&"shelf":
			var r := reef(x, z)
			return {"ore_iron": 5.0, "ore_copper": 2.6, "quartz_sand": 3.2 * (1.0 - 0.85 * r), "coral_lime": 1.0 + 5.0 * r}
		&"slope": return {"ore_iron": 3.0, "ore_copper": 3.0, "ore_titanium": 3.0, "quartz_sand": 1.5, "lithium_clay": 1.5}
		&"plain": return {"ore_titanium": 3.0, "lithium_clay": 3.0, "nodule": 2.5, "quartz_sand": 1.0}
		&"vents": return {"sulfide_chunk": 5.0, "ore_titanium": 2.0, "lithium_clay": 1.0}
		&"wall": return {"nodule": 3.0, "ore_titanium": 3.0, "ore_uranium": 0.8}
	return {"nodule": 5.0, "ore_uranium": 2.0, "ore_titanium": 2.0}

## What the ground is made of, for the terrain shader, scatter and footsteps: r bare rock, g basalt share of it,
## b coral crust (shallow) or sulfide crust (deep), a 1. `ny` is the up component of the ground normal.
static func surface(x: float, z: float, y: float, ny: float) -> Color:
	var d := -y; var mid := _n2.get_noise_2d(x + 311.0, z - 97.0)
	var rock := 1.0 - smoothstep(0.62, 0.84, ny + mid * 0.12)
	var basalt := smoothstep(250.0, 340.0, d); var crust := 0.0
	if d < 75.0:
		crust = reef(x, z) * (1.0 - smoothstep(55.0, 75.0, d)); rock = maxf(maxf(rock, crust * clampf(0.75 + mid, 0.0, 1.0)), smoothstep(0.24, 0.34, _n2.get_noise_2d(x, z)))
	elif d < 200.0:
		rock = maxf(rock, smoothstep(0.08, 0.4, mid) * 0.9)
	if d > 170.0 and d < 345.0:
		var v := vent_mask(x, z); basalt = maxf(basalt, v); rock = maxf(rock, v * smoothstep(-0.35, 0.1, mid))
		var near = _pads.get(Vector2i(floori(x / PAD_CELL), floori(z / PAD_CELL)))
		if near != null:
			for p: Vector3 in near: crust = maxf(crust, 1.0 - smoothstep(1.5, 13.0, Vector2(x - p.x, z - p.z).length() + mid * 7.0))
	elif d > 345.0: rock = maxf(rock, smoothstep(0.12, 0.45, mid) * 0.8)
	return Color(rock, basalt, crust, 1.0)

# ------------------------------------------------------------------------------------------------- formations
## Big rocks as data. A tile is FORM_TILE metres; each entry is {kind, xf: Transform3D (uniform scale), r: radius, col: Color as surface()}.
const FORM_TILE := 64.0
enum Form { BOULDER, BLOCK, ROUND, SLAB, LEDGE, SPIRE, BOMMIE, HEAD, TABLE, COLUMNS, PILLOW, CHIMNEY, CHIMNEY_THIN, ARCH }

static func formations(tx: int, tz: int) -> Array:
	if not _ready: _wait()
	var key := Vector2i(tx, tz)
	_lock.lock(); var hit = _forms.get(key); _lock.unlock()
	if hit != null: return hit
	var out := _make_formations(tx, tz)
	_lock.lock()
	if _forms.size() > 900: _forms = {}
	_forms[key] = out; _lock.unlock()
	return out

static func _make_formations(tx: int, tz: int) -> Array:
	var out := []; var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector3i(tx, tz, _seed * 5 + 1))
	var ox := tx * FORM_TILE; var oz := tz * FORM_TILE
	for i in 58:
		var x := ox + rng.randf() * FORM_TILE; var z := oz + rng.randf() * FORM_TILE
		var roll := rng.randf(); var pick := rng.randf(); var big := rng.randf(); var yaw := rng.randf() * TAU   # always the same draws per slot
		if i >= 30 and (oz > 420.0 or reef(x, z) < 0.3): continue                 # the last tries only make reefs denser
		var y := height(x, z); var n := normal(x, z); var d := -y
		var kind := -1; var s := 1.0; var sink := 0.3; var lean := 0.35
		if n.y < 0.70 and d > 34.0:                                            # cliffs: slabs jut out of the face and shade it
			if roll < 0.95:
				kind = Form.LEDGE if pick < 0.62 else Form.SLAB
				s = lerpf(2.2, 9.0 if d > 330.0 else 5.5, big * big); sink = 0.0; lean = 0.0
				yaw = atan2(n.x, n.z) + (yaw - PI) * 0.12; x -= n.x * s * 0.45; z -= n.z * s * 0.45      # rooted in the face
		elif d < 62.0:
			var r := reef(x, z)
			if r > 0.25:
				if roll < 0.85:
					kind = Form.BOMMIE if pick < 0.36 else (Form.HEAD if pick < 0.68 else (Form.TABLE if pick < 0.86 else Form.ROUND))
					s = lerpf(0.9, 3.6, big * big); lean = 0.15
			elif roll < 0.17: kind = [Form.BOULDER, Form.ROUND, Form.BLOCK][int(pick * 2.99)]; s = lerpf(0.7, 2.8, big * big)
		elif d < 190.0:
			if roll < 0.42:
				kind = Form.SPIRE if pick < 0.14 else [Form.BOULDER, Form.BLOCK, Form.SLAB, Form.ROUND][int(pick * 3.99)]
				s = lerpf(0.8, 4.2, big * big)
		elif d < 335.0:
			var v := vent_mask(x, z)
			if v > 0.4:
				if roll < 0.62: kind = Form.PILLOW if pick < 0.6 else (Form.COLUMNS if pick < 0.85 else Form.BLOCK); s = lerpf(0.9, 3.8, big * big); lean = 0.6
			elif roll < 0.07: kind = Form.ROUND if pick < 0.5 else Form.BOULDER; s = lerpf(0.6, 2.6, big * big); sink = 0.45
		elif d < 780.0:
			if roll < 0.5: kind = [Form.BLOCK, Form.SPIRE, Form.SLAB, Form.COLUMNS, Form.BOULDER][int(pick * 4.99)]; s = lerpf(1.0, 6.0, big * big)
		elif roll < 0.12: kind = [Form.BOULDER, Form.SPIRE, Form.BLOCK][int(pick * 2.99)]; s = lerpf(0.8, 5.5, big * big * big); sink = 0.4
		if kind < 0 or not _clear_for(x, z, s, 2.0 if kind == Form.LEDGE or kind == Form.SLAB else 1.2): continue     # ledges jut out a long way
		_add_form(out, kind, Vector3(x, y - s * sink, z), n, lean, yaw, s)
		if d < 62.0 and kind >= Form.BOMMIE and kind <= Form.TABLE:               # corals crowd round each other
			for j in 3:
				var a := yaw + j * 2.1; var r := s * (0.9 + 0.5 * pick) + 0.7; var cx := x + cos(a) * r; var cz := z + sin(a) * r; var cs := s * lerpf(0.3, 0.62, fposmod(big * 7.0 + j * 0.37, 1.0))
				if _clear_for(cx, cz, cs): _add_form(out, [Form.HEAD, Form.BOMMIE, Form.ROUND][(j + i) % 3], Vector3(cx, height(cx, cz) - cs * 0.25, cz), n, 0.2, a, cs)
	# a stone arch now and then, and always one on the edge of the home reef
	var ax := ox + rng.randf_range(14.0, 50.0); var az := oz + rng.randf_range(14.0, 50.0)
	var arch := rng.randf() < 0.055; var asize := rng.randf_range(5.5, 9.0); var ayaw := rng.randf() * TAU
	var h := _home * 0.74
	if tx == floori(h.x / FORM_TILE) and tz == floori(h.y / FORM_TILE): arch = true; ax = h.x; az = h.y; asize = 6.2; ayaw = atan2(h.x, h.y)
	if arch:
		var y := height(ax, az); var side := Vector2(cos(ayaw), -sin(ayaw)) * asize * 0.85
		var low := minf(height(ax + side.x, az + side.y), height(ax - side.x, az - side.y))
		if y < -16.0 and -y < 340.0 and absf(y - low) < asize * 0.5 and _clear_for(ax, az, asize * 0.6): _add_form(out, Form.ARCH, Vector3(ax, low - 0.12 * asize, az), Vector3.UP, 0.0, ayaw, asize)
	for vi in _vents.size():
		var v := _vents[vi]
		if floori(v.x / FORM_TILE) != tx or floori(v.z / FORM_TILE) != tz: continue
		var c := chimneys(vi)
		for q: Transform3D in c:
			out.append({"kind": Form.CHIMNEY if q.basis.get_scale().x > 1.6 else Form.CHIMNEY_THIN, "xf": q, "r": 0.6 * q.basis.get_scale().x, "col": Color(1.0, 0.85, 0.8, 1.0)})
	return out

static func _clear_for(x: float, z: float, s: float, reach := 1.2) -> bool:
	if x * x + z * z < (27.0 + s) * (27.0 + s): return false
	if z > CABLE_Z.x and z < CABLE_Z.y and absf(x - cable_x(z)) < 1.6 + s * reach: return false      # the cable's lane
	var near = _pads.get(Vector2i(floori(x / PAD_CELL), floori(z / PAD_CELL)))
	if near != null:
		for v: Vector3 in near:
			if Vector2(x - v.x, z - v.z).length() < VENT_FLAT + 2.0 + s: return false
	return true

static func _add_form(out: Array, kind: int, p: Vector3, n: Vector3, lean: float, yaw: float, s: float) -> void:
	var up := Vector3.UP.slerp(n, lean).normalized() if lean > 0.0 else Vector3.UP
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	var col := surface(p.x, p.z, p.y, 1.0)
	col.r = 1.0
	if kind == Form.BOMMIE or kind == Form.HEAD or kind == Form.TABLE: col.b = 1.0
	elif p.y > -75.0: col.b *= 0.6
	out.append({"kind": kind, "xf": Transform3D(b.scaled(Vector3.ONE * s), p), "r": s, "col": col})

## Smokers standing round vent `index`: they ring the level shoulder and leave the middle free for a generator.
static func chimneys(index: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []; var v := vents()[index]
	var rng := RandomNumberGenerator.new(); rng.seed = hash(Vector2i(index, _seed))
	var n := rng.randi_range(4, 7); var a0 := rng.randf() * TAU
	for i in n:
		if i == 0: continue                                                    # one gap: a way in for a diver or a small sub
		var a := a0 + TAU * i / n + rng.randf_range(-0.25, 0.25); var r := rng.randf_range(VENT_FLAT + 1.8, 10.5)
		var s := lerpf(1.0, 3.0, pow(rng.randf(), 1.6))
		var p := Vector3(v.x + cos(a) * r, 0.0, v.z + sin(a) * r); p.y = height(p.x, p.z) - 0.25 * s
		var tilt := Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), rng.randf_range(-0.06, 0.12))
		out.append(Transform3D((tilt * Basis(Vector3.UP, rng.randf() * TAU)).scaled(Vector3.ONE * s), p))
	return out

# ------------------------------------------------------------------------------------------------- caves
## Three flooded cave systems, made from the seed like everything else: the Sink (a karst blue hole on the shelf), the lava
## tubes under the vent field and the Fissure (a crack system in the wall). A cave is a union of voids cut out of the rock
## below the seabed: segments with an elliptic section (galleries, tubes, cracks), chambers (a segment of no length) and shafts.
## Plain data built in setup(); any thread may read it.
##   caves() -> Array of systems (see _cave_system)   cave(id)   cave_void(p): signed distance to the nearest void, < 0 inside
##   cave_info(p)   cave_floor(p)   cave_touches(rect)   cave_clearings()   cave_ground_tint(x, z, colour)   cave_voids_in(box)
const CAVE_IDS: Array[String] = ["sink", "tubes", "fissure"]
enum CaveKind { KARST, LAVA, FISSURE }
const CAVE_CELL := 16.0                   ## lookup grid, m
const CAVE_FAR := 12.0                    ## what cave_void() answers far from every void
const CAVE_CUT := 1.2                     ## the seabed mesh and collider open where a void comes this close to the ground
const CAVE_REACH := 5.0                   ## beyond its own surface a void is still looked up this far
const CP := 32                            ## floats per void, laid out in _cave_seg()
const CF_CHAMBER := 1
const CF_DOME := 2                        ## the roof stays smooth: gas collects under it
const CF_SQUEEZE := 4
const CF_SHAFT := 8
const CF_MOUTH := 16                      ## opens to the sea
static var _cave_v := PackedFloat32Array()        ## voids
static var _cave_s := PackedFloat32Array()        ## rock left standing inside a void (chockstones): x y z r
static var _cave_grid := {}                       ## Vector3i -> PackedInt32Array of void offsets
static var _cave_sgrid := {}                      ## Vector3i -> PackedInt32Array of solid offsets
static var _cave_sys: Array = []
static var _cave_box: Array[AABB] = []            ## per system, grown by CAVE_REACH
static var _cave_holes: Array[Rect2] = []         ## where a void may come up through the seabed
static var _cave_rings: Array[Vector4] = []       ## pale sand round a shaft: x, z, inner, outer radius
static var _cave_noise: FastNoiseLite
static var _cave_warp: FastNoiseLite
static var _cave_now := 0                         ## system being built

static func caves() -> Array:
	if not _ready: _wait()
	return _cave_sys
static func cave(id: String) -> Dictionary:
	for s: Dictionary in caves(): if s.id == id: return s
	return {}

## Signed distance to the nearest cave void, metres, negative inside one. CAVE_FAR where no cave is near.
static func cave_void(p: Vector3) -> float:
	var key := Vector3i(floori(p.x / CAVE_CELL), floori(p.y / CAVE_CELL), floori(p.z / CAVE_CELL))
	var list: Variant = _cave_grid.get(key)
	if list == null: return CAVE_FAR
	return cave_eval(p, list as PackedInt32Array, _cave_sgrid.get(key, _NONE) as PackedInt32Array)
static var _NONE := PackedInt32Array()

## The same without wall relief or chockstones: cheap, smooth, good to about a metre.
static func cave_void_rough(p: Vector3) -> float:
	var list: Variant = _cave_grid.get(Vector3i(floori(p.x / CAVE_CELL), floori(p.y / CAVE_CELL), floori(p.z / CAVE_CELL)))
	if list == null: return CAVE_FAR
	var d := CAVE_FAR
	for o: int in list: d = minf(d, _cave_prim(o, p).x)
	return d

## In one pass: x the distance to the nearest void (as cave_void), y the daylight that reaches that point (0..1, 1 outside).
static func cave_probe(p: Vector3) -> Vector2:
	var key := Vector3i(floori(p.x / CAVE_CELL), floori(p.y / CAVE_CELL), floori(p.z / CAVE_CELL))
	var list: Variant = _cave_grid.get(key)
	if list == null: return Vector2(CAVE_FAR, 1.0)
	var d := cave_eval(p, list as PackedInt32Array, _cave_sgrid.get(key, _NONE) as PackedInt32Array)
	if d >= 0.0: return Vector2(d, 1.0)
	var v := _cave_v; var best := INF; var sky := 1.0
	for o: int in list:
		var r := _cave_prim(o, p)
		if r.x < best: best = r.x; sky = exp(-maxf(lerpf(v[o + 15], v[o + 16], r.y), 0.0) / v[o + 17])
	return Vector2(d, sky)

## What the nearest void says about a point: {d, sys (index), id, kind, void (offset), t, sky 0..1 (daylight that reaches in),
## flow: Vector3 (current, m/s), heat 0..1, flags}. Empty when no cave is near.
static func cave_info(p: Vector3) -> Dictionary:
	var key := Vector3i(floori(p.x / CAVE_CELL), floori(p.y / CAVE_CELL), floori(p.z / CAVE_CELL))
	var list: Variant = _cave_grid.get(key)
	if list == null: return {}
	var v := _cave_v; var best := INF; var bo := -1; var bt := 0.0; var wv := INF
	for o: int in list:
		var q := p
		if v[o + 19] > 0.0:
			if wv == INF: wv = _cave_warp.get_noise_3d(p.x, p.y * 0.6, p.z)
			q += Vector3(v[o + 24], 0.0, v[o + 26]) * (wv * v[o + 19])
		var r := _cave_prim(o, q)
		if r.x < best: best = r.x; bo = o; bt = r.y
	var sys := int(v[bo + 14]); var dist := lerpf(v[bo + 15], v[bo + 16], bt)
	var dn := Vector3(v[bo + 20], v[bo + 21], v[bo + 22])
	var heat := 0.0
	for h: Vector4 in (_cave_sys[sys] as Dictionary).heat:
		heat = maxf(heat, 1.0 - Vector3(h.x, h.y, h.z).distance_to(p) / h.w)
	return {"d": cave_eval(p, list as PackedInt32Array, _cave_sgrid.get(key, _NONE) as PackedInt32Array), "sys": sys, "id": CAVE_IDS[sys], "kind": int(v[bo + 12]), "void": bo, "t": bt,
		"sky": exp(-maxf(dist, 0.0) / v[bo + 17]), "flow": -dn * v[bo + 30], "heat": heat * heat, "flags": int(v[bo + 18])}

## World y of the cave floor under a point inside a void (marching down), or NAN when the point is in rock.
static func cave_floor(p: Vector3, reach := 30.0) -> float:
	if cave_void(p) >= 0.0: return NAN
	var y := p.y; var step := 0.5
	while y > p.y - reach:
		var d := cave_void(Vector3(p.x, y - step, p.z))
		if d >= 0.0:
			var lo := y - step; var hi := y
			for i in 6:
				var m := (lo + hi) * 0.5
				if cave_void(Vector3(p.x, m, p.z)) >= 0.0: lo = m
				else: hi = m
			return (lo + hi) * 0.5
		y -= step if d > -1.5 else step
		step = clampf(-d * 0.7, 0.25, 2.0)
	return NAN
## World y of the roof over a point inside a void, or NAN.
static func cave_roof(p: Vector3, reach := 30.0) -> float:
	if cave_void(p) >= 0.0: return NAN
	var y := p.y
	while y < p.y + reach:
		var d := cave_void(Vector3(p.x, y, p.z))
		if d >= 0.0:
			var lo := y - 0.25; var hi := y
			for i in 6:
				var m := (lo + hi) * 0.5
				if cave_void(Vector3(p.x, m, p.z)) >= 0.0: hi = m
				else: lo = m
			return (lo + hi) * 0.5
		y += clampf(-d * 0.7, 0.25, 2.0)
	return NAN

## Might a void open the seabed inside this ground rectangle?
static func cave_touches(r: Rect2) -> bool:
	for h in _cave_holes: if h.intersects(r): return true
	return false
## Spheres kept free of rocks and stones round every way in: x, y, z, radius.
static func cave_clearings() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for s: Dictionary in caves(): for c: Vector4 in s.clear: out.append(c)
	return out
## Does a ground rectangle reach a ring of pale sand?
static func cave_ring_touches(r: Rect2) -> bool:
	for g in _cave_rings: if r.grow(g.w + 3.0).has_point(Vector2(g.x, g.y)): return true
	return false
## Ground colour (as surface()) near a shaft: a ring of pale sand that the current keeps swept.
static func cave_ground_tint(x: float, z: float, c: Color) -> Color:
	for g in _cave_rings:
		var r := Vector2(x - g.x, z - g.y).length()
		if r > g.w + 3.0: continue
		var k := 1.0 - smoothstep(g.w - 6.0 + _n2.get_noise_2d(x * 3.0, z * 3.0) * 4.0, g.w + 2.0, r)
		c.r = lerpf(c.r, 0.0, k); c.b = lerpf(c.b, 0.0, k); c.a = lerpf(c.a, 1.0, k * 0.8)
	return c
## Offsets of every void (or with solids = true, every chockstone) whose reach touches a box: what one chunk has to look at.
static func cave_voids_in(box: AABB, solids := false) -> PackedInt32Array:
	var out := PackedInt32Array(); var grid := _cave_sgrid if solids else _cave_grid
	for x in range(floori(box.position.x / CAVE_CELL), floori(box.end.x / CAVE_CELL) + 1):
		for y in range(floori(box.position.y / CAVE_CELL), floori(box.end.y / CAVE_CELL) + 1):
			for z in range(floori(box.position.z / CAVE_CELL), floori(box.end.z / CAVE_CELL) + 1):
				var l: Variant = grid.get(Vector3i(x, y, z))
				if l == null: continue
				for o: int in l: if not o in out: out.append(o)
	out.sort()
	return out
## The raw numbers of one void (offset from cave_info or cave_voids_in): {a, b, w, h, kind, flags, sys}.
static func cave_void_data(o: int) -> Dictionary:
	var v := _cave_v
	return {"a": Vector3(v[o], v[o + 1], v[o + 2]), "b": Vector3(v[o + 3], v[o + 4], v[o + 5]), "w": Vector2(v[o + 6], v[o + 7]), "h": Vector2(v[o + 8], v[o + 9]),
		"kind": int(v[o + 12]), "flags": int(v[o + 18]), "sys": int(v[o + 14]), "floor": v[o + 10]}
static func cave_void_count() -> int: return _cave_v.size() / CP

# ---- evaluation
const CAVE_AMP_REACH := 3.0       ## a void's wall relief reaches this far from it, and no further
const _AMP_W0 := 1.0 / (1.0 + 2.0 * CAVE_AMP_REACH * CAVE_AMP_REACH)
## The void field from a given list of voids and chockstones (offsets in order, as the grid holds them). Voids that cannot
## matter at p may be left out of `list` without changing the answer: see cave_voids_in and the cave mesher.
static func cave_eval(p: Vector3, list: PackedInt32Array, sl: PackedInt32Array) -> float:
	var v := _cave_v; var d := CAVE_FAR; var asum := 0.0; var wsum := _AMP_W0; var wv := INF
	for o: int in list:
		var q := p
		if v[o + 19] > 0.0:                                                # a crack meanders: both walls move together
			if wv == INF: wv = _cave_warp.get_noise_3d(p.x, p.y * 0.6, p.z)
			q += Vector3(v[o + 24], 0.0, v[o + 26]) * (wv * v[o + 19])
		var r := _cave_prim(o, q)
		d = _cave_smin(d, r.x, v[o + 13])
		var amp := v[o + 11]
		if r.z == 1.0: amp *= 0.3                                            # level floors: silt settles flat
		elif r.z == 2.0 and int(v[o + 18]) & CF_DOME: amp *= 0.12
		var w := 1.0 / (1.0 + maxf(r.x, 0.0) * maxf(r.x, 0.0) * 2.0) - _AMP_W0
		if w > 0.0: asum += amp * w; wsum += w
	if asum > 0.0: d += _cave_noise.get_noise_3dv(p) * asum / wsum
	var s := _cave_s
	for o: int in sl: d = maxf(d, s[o + 3] - p.distance_to(Vector3(s[o], s[o + 1], s[o + 2])))
	return d

## One void: x distance (approximate, negative inside), y position along it 0..1, z 1 where its level floor is the nearest
## surface, 2 above its middle (the roof half).
static func _cave_prim(o: int, p: Vector3) -> Vector3:
	var v := _cave_v
	var a := Vector3(v[o], v[o + 1], v[o + 2]); var dn := Vector3(v[o + 20], v[o + 21], v[o + 22]); var ln := v[o + 23]
	var rel := p - a
	var t := clampf(rel.dot(dn) / ln, 0.0, 1.0) if ln > 0.001 else 0.0
	var q := rel - dn * (t * ln)
	var w := lerpf(v[o + 6], v[o + 7], t); var h := lerpf(v[o + 8], v[o + 9], t)
	var qs := q.dot(Vector3(v[o + 24], v[o + 25], v[o + 26])); var qu := q.dot(Vector3(v[o + 27], v[o + 28], v[o + 29])); var qd := q.dot(dn)
	var k := Vector3(qs / w, qu / h, qd / w).length()
	var d: float
	if k < 0.5: d = (k - 1.0) * minf(w, h)
	else: d = (k - 1.0) * k / maxf(Vector3(qs / (w * w), qu / (h * h), qd / (w * w)).length(), 1e-5)
	var flag := 2.0 if qu > 0.0 else 0.0
	var fl := v[o + 10]
	if fl < 1.0:
		var f := (a.y + dn.y * t * ln - h * fl) - p.y
		if f > d: d = f; flag = 1.0
	return Vector3(d, t, flag)

static func _cave_smin(a: float, b: float, k: float) -> float:
	if k <= 0.0: return minf(a, b)
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

# ---- building
## One void from a to b. w, h: half width and half height at each end. fl: the level floor lies fl * h below the middle (1 = none).
## da, db: metres from the nearest way in at each end (daylight and the guide line). light: metres in which daylight fades.
static func _cave_seg(kind: int, a: Vector3, b: Vector3, w: Vector2, h: Vector2, fl := 1.0, amp := 0.7, k := 2.0, flags := 0, da := 0.0, db := -1.0, light := 7.0, warp := 0.0, flow := 0.0) -> int:
	var d := b - a; var ln := d.length()
	var dn := d / ln if ln > 0.001 else Vector3(0, 0, 1)
	var s := Vector3(1, 0, 0); var u := Vector3(0, 1, 0)
	if ln > 0.001:
		if absf(dn.y) > 0.97: u = Vector3(0, 0, 1)                           # a shaft: round, w == h
		else: s = dn.cross(Vector3.UP).normalized(); u = s.cross(dn).normalized(); if u.y < 0.0: u = -u
	var o := _cave_v.size(); _cave_v.resize(o + CP)
	var f: Array[float] = [a.x, a.y, a.z, b.x, b.y, b.z, w.x, w.y, h.x, h.y, fl, amp, float(kind), k, float(_cave_now), da, (da + ln) if db < 0.0 else db, light, float(flags), warp,
		dn.x, dn.y, dn.z, ln, s.x, s.y, s.z, u.x, u.y, u.z, flow, 0.0]
	for i in CP: _cave_v[o + i] = f[i]
	return o

static func _cave_rock(c: Vector3, r: float) -> void:
	_cave_s.append_array(PackedFloat32Array([c.x, c.y, c.z, r]))

## Pushes a point along `push` until the seabed is `cover` metres above its top (p.y + top).
static func _cave_bury(p: Vector3, top: float, cover: float, push := Vector3.DOWN) -> Vector3:
	for i in 60:
		if height(p.x, p.z) - (p.y + top) >= cover: return p
		p += push
	return p

static func _cave_canyon_gap(x: float, z: float) -> float:
	var c := canyon(z)
	return absf(x - float(c.x)) - float(c.half) if float(c.depth) > 0.0 else INF

static func _ground(p: Vector3) -> Vector3: return Vector3(p.x, height(p.x, p.z), p.z)

static func _build_caves() -> void:
	_cave_v = PackedFloat32Array(); _cave_s = PackedFloat32Array(); _cave_grid = {}; _cave_sgrid = {}; _cave_sys = []; _cave_box = []; _cave_holes = []; _cave_rings = []
	_cave_noise = _noise(_seed + 71, 0.085, 2); _cave_noise.fractal_lacunarity = 2.6; _cave_noise.fractal_gain = 0.42
	_cave_warp = _noise(_seed + 73, 0.045, 2)
	var rng := RandomNumberGenerator.new(); rng.seed = _seed * 43 + 9
	for i in CAVE_IDS.size():
		_cave_now = i
		var first := _cave_v.size(); var sub := rng.randi()
		var r := RandomNumberGenerator.new(); r.seed = sub
		match i:
			0: _cave_sink(r)
			1: _cave_tubes(r)
			2: _cave_fissure(r)
		var box := AABB(); var any := false
		for o in range(first, _cave_v.size(), CP):
			var g := maxf(_cave_v[o + 6], _cave_v[o + 7]) + maxf(_cave_v[o + 8], _cave_v[o + 9]) + _cave_v[o + 11] + _cave_v[o + 19]
			var b := AABB(Vector3(_cave_v[o], _cave_v[o + 1], _cave_v[o + 2]), Vector3.ZERO).expand(Vector3(_cave_v[o + 3], _cave_v[o + 4], _cave_v[o + 5])).grow(g)
			box = box.merge(b) if any else b; any = true
		_cave_box.append(box.grow(CAVE_REACH))
		(_cave_sys[i] as Dictionary).box = box
	_cave_index()

## Fills the lookup grids, and notes where a void may break the seabed.
static func _cave_index() -> void:
	for o in range(0, _cave_v.size(), CP):
		var v := _cave_v
		var a := Vector3(v[o], v[o + 1], v[o + 2]); var b := Vector3(v[o + 3], v[o + 4], v[o + 5])
		var wide := maxf(v[o + 6], v[o + 7]); var tall := maxf(v[o + 8], v[o + 9]); var g := maxf(wide, tall) + v[o + 11] + v[o + 13] + v[o + 19]
		var box := AABB(a, Vector3.ZERO).expand(b).grow(g + CAVE_REACH)
		for x in range(floori(box.position.x / CAVE_CELL), floori(box.end.x / CAVE_CELL) + 1):
			for y in range(floori(box.position.y / CAVE_CELL), floori(box.end.y / CAVE_CELL) + 1):
				for z in range(floori(box.position.z / CAVE_CELL), floori(box.end.z / CAVE_CELL) + 1):
					var key := Vector3i(x, y, z)
					if not _cave_grid.has(key): _cave_grid[key] = PackedInt32Array()
					var l: PackedInt32Array = _cave_grid[key]; l.append(o); _cave_grid[key] = l
		var top := maxf(a.y, b.y) + tall + v[o + 11] + 2.0
		var low := minf(minf(height(a.x, a.z), height(b.x, b.z)), height((a.x + b.x) * 0.5, (a.z + b.z) * 0.5))
		if top > low - 3.0:
			var r := Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z)).grow(wide + tall + v[o + 11] + v[o + 19] + CAVE_CUT + 2.0)
			_cave_holes.append(r)
	for o in range(0, _cave_s.size(), 4):
		var c := Vector3(_cave_s[o], _cave_s[o + 1], _cave_s[o + 2]); var box := AABB(c, Vector3.ZERO).grow(_cave_s[o + 3] + CAVE_REACH)
		for x in range(floori(box.position.x / CAVE_CELL), floori(box.end.x / CAVE_CELL) + 1):
			for y in range(floori(box.position.y / CAVE_CELL), floori(box.end.y / CAVE_CELL) + 1):
				for z in range(floori(box.position.z / CAVE_CELL), floori(box.end.z / CAVE_CELL) + 1):
					var key := Vector3i(x, y, z)
					if not _cave_sgrid.has(key): _cave_sgrid[key] = PackedInt32Array()
					var l: PackedInt32Array = _cave_sgrid[key]; l.append(o); _cave_sgrid[key] = l

## A system as plain data. pos: the way in that names it (on the seabed). mouths: every way in. clear: rock-free spheres.
## chambers: [{pos, radius, kind, floor_y, roof_y, name}]. pockets: [{name, centre, radius, roof_y, lip, mix, fill}].
## spots: named places (Vector3) for the things in it. route: the old guide line from the way in to the end, centre points.
## ore: [Vector3] where crystals grow. heat: [Vector4 x y z radius] warm places that glow.
static func _cave_system(id: String, title: String, kind: int, pos: Vector3, radius: float) -> Dictionary:
	var s := {"id": id, "name": title, "kind": kind, "pos": pos, "radius": radius, "mouths": [pos], "clear": [], "chambers": [], "pockets": [],
		"spots": {}, "route": PackedVector3Array(), "ore": [], "heat": [], "box": AABB()}
	_cave_sys.append(s)
	return s

static func _chamber(s: Dictionary, name: String, c: Vector3, r: float, h: float, fl: float) -> void:
	(s.chambers as Array).append({"name": name, "pos": c, "radius": r, "kind": ["karst", "lava", "fissure"][int(s.kind)], "floor_y": c.y - h * fl, "roof_y": c.y + h})

# ---- the Sink: a blue hole on the shelf
static func _sink_spot() -> Vector3:
	var best := Vector3(-180.0, 0.0, 40.0); var score := INF
	for ix in 34:
		for iz in 32:
			var x := -450.0 + ix * 15.0; var z := -230.0 + iz * 15.0
			var r := Vector2(x, z).length()
			if r < 150.0 or r > 330.0 or _cave_canyon_gap(x, z) < 90.0 or absf(x - cable_x(z)) < 70.0: continue
			if Vector2(x - _home.x, z - _home.y).length() < 60.0: continue
			var y := height(x, z)
			if y > -31.0 or y < -40.0: continue
			var sl := absf(height(x + 14.0, z) - height(x - 14.0, z)) + absf(height(x, z + 14.0) - height(x, z - 14.0))
			var sc := absf(-y - 35.0) * 0.6 + sl * 1.5 + reef(x, z) * 8.0 + absf(r - 220.0) * 0.015
			if sc < score: score = sc; best = Vector3(x, y, z)
	best.y = height(best.x, best.z)
	return best

static func _cave_sink(rng: RandomNumberGenerator) -> void:
	var C := _sink_spot(); var y0 := C.y; var K := CaveKind.KARST
	var s := _cave_system("sink", "The Sink", K, C, 30.0)
	var out := Vector3(C.x, 0.0, C.z).normalized() if Vector2(C.x, C.z).length() > 1.0 else Vector3(-1, 0, 0)
	var dm := out.rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))                  # the main gallery heads away from home
	var du := dm.rotated(Vector3.UP, rng.randf_range(1.9, 2.5) * (1.0 if rng.randf() < 0.5 else -1.0))
	var dd := dm.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35))
	var top := C + Vector3(0, 7, 0); var bot := C + Vector3(rng.randf_range(-2.5, 2.5), -45.0, rng.randf_range(-2.5, 2.5))
	var axis := func(y: float) -> Vector3: return top.lerp(bot, (top.y - y) / (top.y - bot.y))
	var wide := func(y: float) -> float: return lerpf(8.5, 12.0, (top.y - y) / (top.y - bot.y))
	# the shaft: narrow at the rim, wider below, a level floor of fallen rock at about 90 m
	_cave_seg(K, top, bot, Vector2(8.5, 12.0), Vector2(8.5, 12.0), 0.6, 1.25, 0.0, CF_SHAFT | CF_MOUTH, -7.0, 45.0, 30.0)
	_chamber(s, "shaft", axis.call(y0 - 26.0), 10.0, 26.0, 1.0)
	# upper gallery to the air bell at about 40 m
	var j: Vector3 = axis.call(y0 - 11.0)
	var u0: Vector3 = j + du * 5.0
	var u1 := _cave_bury(j + du * 17.0 + Vector3(0, -0.5, 0), 2.6, 3.5)
	var u2 := _cave_bury(u1 + du.rotated(Vector3.UP, 0.45) * 14.0 + Vector3(0, 0.4, 0), 2.6, 3.5)
	var u3 := _cave_bury(u2 + du.rotated(Vector3.UP, -0.3) * 11.0 + Vector3(0, 0.3, 0), 2.6, 3.5)
	var bell := _cave_bury(u3 + du * 2.5 + Vector3(0, 1.5, 0), 3.4, 3.5)
	var g := Vector2(2.4, 2.4); var gh := Vector2(1.7, 1.7); var dist := 11.0 + 5.0
	for pair: Array in [[u0, u1], [u1, u2], [u2, u3], [u3, bell]]:
		_cave_seg(K, pair[0], pair[1], g, gh, 0.55, 0.45, 1.5, 0, dist); dist += (pair[0] as Vector3).distance_to(pair[1])
	_cave_seg(K, bell, bell, Vector2(3.6, 3.6), Vector2(3.0, 3.0), 0.7, 0.35, 1.5, CF_CHAMBER | CF_DOME, dist, dist)
	_chamber(s, "bell", bell, 3.6, 3.0, 0.7)
	(s.pockets as Array).append({"name": "Upper bell", "id": "bell", "centre": bell, "radius": 2.7, "roof_y": bell.y + 3.0 - 0.3, "lip": 1.5, "fill": 0.9, "mix": [0.205, 0.7935, 0.0015, 0.0, 0.0]})
	# main gallery to the great dome at about 55 m
	var j2: Vector3 = axis.call(y0 - 21.0)
	var m0: Vector3 = j2 + dm * 7.0
	var m1 := _cave_bury(j2 + dm * 24.0 + Vector3(0, -1, 0), 4.0, 6.0)
	var m2 := _cave_bury(m1 + dm.rotated(Vector3.UP, 0.3) * 20.0 + Vector3(0, -1.5, 0), 4.0, 6.0)
	var m3 := _cave_bury(m2 + dm.rotated(Vector3.UP, -0.25) * 18.0 + Vector3(0, -1, 0), 4.0, 6.0)
	var dome := _cave_bury(m3 + dm.rotated(Vector3.UP, -0.1) * 14.0 + Vector3(0, -1.5, 0), 9.5, 8.0)
	dist = 21.0 + 7.0
	var mw := [Vector2(4.6, 5.0), Vector2(5.0, 5.4), Vector2(5.4, 5.0), Vector2(5.0, 6.0)]; var i := 0
	for pair: Array in [[m0, m1], [m1, m2], [m2, m3], [m3, dome]]:
		_cave_seg(K, pair[0], pair[1], mw[i], Vector2(3.0, 3.0), 0.55, 0.9, 2.5, 0, dist); dist += (pair[0] as Vector3).distance_to(pair[1]); i += 1
		_chamber(s, "gallery", (pair[0] as Vector3).lerp(pair[1], 0.5), 5.0, 3.0, 0.55)
	var dome_end := dome + dm * 4.0
	_cave_seg(K, dome, dome_end, Vector2(13.0, 13.0), Vector2(8.5, 8.5), 0.72, 0.9, 3.0, CF_CHAMBER | CF_DOME, dist, dist)
	var dc := dome.lerp(dome_end, 0.5)
	_chamber(s, "dome", dc, 13.0, 8.5, 0.72)
	(s.pockets as Array).append({"name": "Great dome", "id": "dome", "centre": dc, "radius": 7.5, "roof_y": dc.y + 8.5 - 0.35, "lip": 2.2, "fill": 0.8, "mix": [0.15, 0.81, 0.04, 0.0, 0.0]})
	# side passages: a dead end and a squeeze, crystals at the end of both
	var e1 := dm.rotated(Vector3.UP, 1.35); var e2 := dm.rotated(Vector3.UP, -1.4)
	var s1a := m2 + e1 * 4.0; var s1b := _cave_bury(s1a + e1 * 12.0 + Vector3(0, -1, 0), 2.0, 4.0); var s1c := _cave_bury(s1b + e1.rotated(Vector3.UP, 0.5) * 9.0 + Vector3(0, 0.5, 0), 2.0, 4.0)
	_cave_seg(K, s1a, s1b, Vector2(2.0, 1.8), Vector2(1.6, 1.5), 0.6, 0.5, 1.2, 0, 60.0)
	_cave_seg(K, s1b, s1c, Vector2(1.8, 1.4), Vector2(1.5, 1.2), 0.6, 0.5, 1.2, 0, 72.0)
	var s2a := m3 + e2 * 5.0; var s2b := _cave_bury(s2a + e2 * 6.0, 1.5, 4.0); var s2c := _cave_bury(s2b + e2 * 5.0 + Vector3(0, 0.6, 0), 3.0, 4.0)
	_cave_seg(K, m3, s2a, Vector2(2.2, 1.6), Vector2(1.8, 1.2), 0.6, 0.4, 1.0, 0, 75.0)
	_cave_seg(K, s2a, s2b, Vector2(1.0, 0.95), Vector2(0.85, 0.85), 0.75, 0.2, 0.6, CF_SQUEEZE, 80.0)
	_cave_seg(K, s2c, s2c + e2 * 2.0, Vector2(3.2, 3.2), Vector2(2.4, 2.4), 0.65, 0.5, 1.4, CF_CHAMBER, 88.0, 90.0)
	_cave_seg(K, s2b, s2c, Vector2(0.95, 2.4), Vector2(0.85, 2.0), 0.7, 0.3, 1.2, 0, 86.0)
	_chamber(s, "crystal room", s2c, 3.2, 2.4, 0.65)
	# the deep gallery from the foot of the shaft, a squeeze, and the deep room at about 90 m
	var g0: Vector3 = axis.call(y0 - 47.0) + dd * 8.0
	var g1 := _cave_bury(axis.call(y0 - 48.0) + dd * 26.0, 3.0, 8.0)
	var g2 := _cave_bury(g1 + dd.rotated(Vector3.UP, 0.35) * 20.0 + Vector3(0, -1, 0), 3.0, 8.0)
	var g3 := g2 + dd.rotated(Vector3.UP, 0.35) * 5.0
	var g4 := _cave_bury(g3 + dd.rotated(Vector3.UP, 0.15) * 12.0 + Vector3(0, -1.5, 0), 3.0, 8.0)
	var room := _cave_bury(g4 + dd * 7.0 + Vector3(0, -0.5, 0), 3.5, 8.0)
	dist = 47.0 + 8.0
	_cave_seg(K, g0, g1, Vector2(3.6, 3.2), Vector2(2.2, 2.2), 0.55, 0.7, 2.0, 0, dist); dist += g0.distance_to(g1)
	_cave_seg(K, g1, g2, Vector2(3.2, 2.4), Vector2(2.2, 1.6), 0.55, 0.7, 2.0, 0, dist); dist += g1.distance_to(g2)
	_cave_seg(K, g2, g3, Vector2(1.1, 1.0), Vector2(0.9, 0.85), 0.8, 0.2, 0.8, CF_SQUEEZE, dist); dist += g2.distance_to(g3)
	_cave_seg(K, g3, g4, Vector2(2.0, 2.6), Vector2(1.5, 2.0), 0.55, 0.6, 1.6, 0, dist); dist += g3.distance_to(g4)
	_cave_seg(K, g4, room, Vector2(2.6, 3.4), Vector2(2.0, 2.4), 0.55, 0.6, 2.0, 0, dist); dist += g4.distance_to(room)
	_cave_seg(K, room, room + dd * 3.0, Vector2(6.0, 6.0), Vector2(3.2, 3.2), 0.6, 0.6, 2.5, CF_CHAMBER, dist, dist)
	_chamber(s, "deep room", room, 6.0, 3.2, 0.6)
	# a chute from the floor of the dome down to the deep gallery, past the squeeze
	var ch0 := dome + dm.rotated(Vector3.UP, 0.85) * 7.0 + Vector3(0, -4.5, 0)
	var ch2 := g3 + dd * 3.0 + Vector3(0, 1.2, 0)
	var ch1 := _cave_bury(ch0.lerp(ch2, 0.5) + dm.cross(Vector3.UP) * rng.randf_range(-3.0, 3.0), 2.0, 8.0)
	_cave_seg(K, ch0, ch1, Vector2(2.2, 1.9), Vector2(2.0, 1.8), 0.7, 0.6, 1.5, 0, 100.0)
	_cave_seg(K, ch1, ch2, Vector2(1.9, 2.2), Vector2(1.8, 2.0), 0.7, 0.6, 1.5, 0, 115.0)
	# what is in it
	var stake := _ground(C + dm * 12.0); var remains := _ground(C + dm.rotated(Vector3.UP, 0.42) * 14.0)
	s.spots = {"stake": stake, "remains": remains, "cache": room, "bell": bell, "dome": dc, "rim": C, "line_dir": dm}
	s.route = PackedVector3Array([stake, C + dm * 8.4 + Vector3(0, -1.2, 0), axis.call(y0 - 7.0) + dm * 7.0, axis.call(y0 - 14.0) + dm * 7.5, axis.call(y0 - 19.5) + dm * 8.0,
		m0, m1, m2, m3, dome + dm.rotated(Vector3.UP, 0.6) * 6.0 + Vector3(0, -4.0, 0), ch0, ch1, ch2, g4, room])
	s.ore = [s1c, s1b.lerp(s1c, 0.5), s2c, m2 + e1 * 3.5, dome + dm.rotated(Vector3.UP, -1.3) * 8.0 + Vector3(0, -3.0, 0), dome + dm.rotated(Vector3.UP, 1.9) * 8.0 + Vector3(0, -3.0, 0), room + dd.cross(Vector3.UP) * 3.0, m1 + e2 * 2.5]
	s.clear = [Vector4(C.x, y0, C.z, 21.0)]
	_cave_rings.append(Vector4(C.x, C.z, 9.0, 21.0))

# ---- the lava tubes under the vent field
static func _tubes_spot() -> Array:
	var best: Array = []; var score := INF
	for pass_ in 2:
		for ix in 91:
			for iz in 23:
				var x := -900.0 + ix * 20.0; var z := 560.0 + iz * 20.0
				if vent_mask(x, z) < 0.35 or _cave_canyon_gap(x, z) < 80.0: continue
				var y := height(x, z)
				if y > -205.0 or y < -262.0: continue
				if _vents.any(func(v: Vector3) -> bool: return Vector2(v.x - x, v.z - z).length() < 50.0): continue
				var n := normal(x, z)
				var into := -Vector3(n.x, 0.0, n.z).normalized() if Vector2(n.x, n.z).length() > 0.05 else Vector3(0, 0, -1)
				if pass_ == 0 and (n.y > 0.93 or n.y < 0.5 or height(x + into.x * 25.0, z + into.z * 25.0) < y + 1.0): continue
				var sc := pow(n.y - 0.72, 2.0) * 30.0 + absf(-y - 232.0) * 0.05 + absf(x) * 0.001
				if sc < score: score = sc; best = [Vector3(x, y, z), into]
		if not best.is_empty(): break
	if best.is_empty():
		var v: Vector3 = _vents[0] if not _vents.is_empty() else Vector3(0, -240, 760)
		best = [_ground(v + Vector3(60, 0, 0)), Vector3(0, 0, -1)]
	return best

static func _cave_tubes(rng: RandomNumberGenerator) -> void:
	var spot := _tubes_spot(); var M: Vector3 = spot[0]; var into: Vector3 = spot[1]; var L := CaveKind.LAVA
	var s := _cave_system("tubes", "The lava tubes", L, M, 25.0)
	var side := into.cross(Vector3.UP).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
	var tw := Vector2(4.2, 4.2); var th := Vector2(2.6, 2.6)
	var cov := 4.5; var tt := th.x + 0.6
	var t0 := M - into * 3.0 + Vector3(0, -1.0, 0)
	var t1 := _cave_bury(M + into * 14.0 + Vector3(0, -4, 0), tt, cov)
	var t2 := _cave_bury(t1 + into.rotated(Vector3.UP, 0.35) * 28.0 + Vector3(0, -5, 0), tt, cov)
	var t3 := _cave_bury(t2 + into.rotated(Vector3.UP, -0.3) * 26.0 + Vector3(0, -3, 0), 8.6, cov)
	var t4 := _cave_bury(t3 + into.rotated(Vector3.UP, 0.2) * 26.0 + Vector3(0, -2, 0), tt, cov)
	var t5 := _cave_bury(t4 + into.rotated(Vector3.UP, -0.25) * 28.0 + Vector3(0, 1, 0), tt, cov)
	var t6 := _cave_bury(t5 + into.rotated(Vector3.UP, 0.1) * 22.0 + Vector3(0, 3, 0), tt, cov)
	var sky := Vector3(t6.x, height(t6.x, t6.z) + 5.0, t6.z)
	var chain: Array[Vector3] = [t0, t1, t2, t3, t4, t5, t6]
	var total := 0.0
	for q in range(1, chain.size()): total += chain[q - 1].distance_to(chain[q])
	var up_len := sky.y - t6.y; var along := 0.0
	for q in range(1, chain.size()):
		var a := chain[q - 1]; var b := chain[q]; var l := a.distance_to(b)
		var da := minf(along, total - along + up_len); var db := minf(along + l, total - along - l + up_len)
		var w := tw if q != 5 else Vector2(4.2, 3.4); var h := th if q != 5 else Vector2(2.6, 1.6)      # a low crawl before the skylight
		_cave_seg(L, a, b, w, h, 0.5, 0.5, 2.5, CF_MOUTH if q == 1 else 0, da, db)
		along += l
	_cave_seg(L, sky, t6 + Vector3(0, 1.0, 0), Vector2(3.4, 3.4), Vector2(3.4, 3.4), 1.0, 0.8, 2.0, CF_SHAFT | CF_MOUTH, 0.0, up_len, 9.0)
	# the blister in the roof where vent gas collects
	var bl := t3 + Vector3(0, 3.2, 0)
	_cave_seg(L, bl, bl, Vector2(6.5, 6.5), Vector2(5.0, 5.0), 0.9, 0.3, 2.0, CF_CHAMBER | CF_DOME, 60.0, 60.0)
	_chamber(s, "gas chamber", bl, 6.5, 5.0, 0.9)
	(s.pockets as Array).append({"name": "Vent gas", "id": "gas", "centre": bl, "radius": 4.3, "roof_y": bl.y + 5.0 - 0.3, "lip": 2.0, "fill": 0.85, "mix": [0.0, 0.5, 0.3, 0.0, 0.2]})
	# the warm room off the tube, where the bacteria grow
	var w0 := t4 + side * 5.0; var w1 := _cave_bury(w0 + side * 8.0 + Vector3(0, -0.5, 0), 3.4, cov)
	_cave_seg(L, t4, w0, Vector2(2.6, 2.6), Vector2(1.9, 1.9), 0.55, 0.45, 1.6, 0, 90.0)
	_cave_seg(L, w0, w1, Vector2(2.4, 2.8), Vector2(1.8, 2.0), 0.55, 0.45, 1.6, 0, 95.0)
	_cave_seg(L, w1, w1 + side * 2.0, Vector2(5.0, 5.0), Vector2(2.8, 2.8), 0.55, 0.4, 2.0, CF_CHAMBER, 104.0, 104.0)
	_chamber(s, "warm room", w1, 5.0, 2.8, 0.55)
	for q in [[t1, t2], [t2, t3], [t4, t5], [t5, t6]]: _chamber(s, "tube", (q[0] as Vector3).lerp(q[1], 0.5), 4.2, 2.6, 0.5)
	s.mouths = [M, _ground(sky)]
	s.heat = [Vector4(t3.x, t3.y - 1.3, t3.z, 7.5), Vector4(w1.x, w1.y - 1.5, w1.z, 6.5), Vector4(t2.x, t2.y - 1.3, t2.z, 3.5)]
	s.spots = {"mouth": M, "skylight": _ground(sky), "case": w1, "gas": bl, "seep": t3, "into": into}
	s.route = PackedVector3Array([M + into * 2.0, t1, t2, t3, t4, w0, w1])
	s.ore = [t2 + side * 3.0, t2.lerp(t3, 0.6) - side * 3.2, t4 - side * 3.0, t4.lerp(t5, 0.5) + side * 3.0, t5, w1 + side * 2.5, w1 - into * 2.5, t1.lerp(t2, 0.5) - side * 3.0]
	s.clear = [Vector4(M.x, M.y, M.z, 10.0), Vector4(sky.x, sky.y - 5.0, sky.z, 8.0)]

# ---- the Fissure, a crack system in the wall
static func _fissure_spot() -> Array:
	var best: Array = []; var score := INF
	for pass_ in 2:
		for ix in 91:
			for iz in 31:
				var x := -900.0 + ix * 20.0; var z := 1000.0 + iz * 10.0
				if _cave_canyon_gap(x, z) < 100.0: continue
				var y := height(x, z)
				if y > -425.0 or y < -470.0: continue
				var n := normal(x, z); var out := Vector3(n.x, 0.0, n.z)
				if out.length() < 0.05: continue
				out = out.normalized()
				if pass_ == 0 and (n.y > 0.62 or out.z < 0.2): continue
				var sc := n.y * 10.0 + absf(-y - 445.0) * 0.05 + absf(x) * 0.001
				if sc < score: score = sc; best = [Vector3(x, y, z), out]
		if not best.is_empty(): break
	if best.is_empty(): best = [_ground(Vector3(-300, 0, 1100)), Vector3(0, 0, 1)]
	return best

## The point of the seabed `depth` metres down, walking from `from` along `out`.
static func _face(from: Vector3, out: Vector3, depth: float) -> Vector3:
	var p := from
	for i in 260:
		if height(p.x, p.z) <= -depth: break
		p += out * 2.0
	p.y = -depth
	return p

static func _cave_fissure(rng: RandomNumberGenerator) -> void:
	var spot := _fissure_spot(); var M: Vector3 = spot[0]; var out: Vector3 = spot[1]; var F := CaveKind.FISSURE
	var into := -out; var side := Vector3.UP.cross(out).normalized() * (1.0 if rng.randf() < 0.5 else -1.0); var d0 := -M.y
	var s := _cave_system("fissure", "The Fissure", F, M, 20.0)
	var dig := func(p: Vector3, h: float) -> Vector3: return _cave_bury(p, h, 8.0, into)
	var f0 := M + out * 3.0 + Vector3(0, -1.5, 0)
	var f1: Vector3 = dig.call(M + into * 14.0 + Vector3(0, -3, 0), 4.0)
	var f2: Vector3 = dig.call(_face(M, out, d0 + 28.0) + into * 20.0 + side * 10.0, 5.0)
	var f3: Vector3 = dig.call(_face(M, out, d0 + 62.0) + into * 22.0 + side * 3.0, 5.0)
	var c1: Vector3 = dig.call(_face(M, out, d0 + 80.0) + into * 24.0 - side * 6.0, 6.0)
	var f4: Vector3 = dig.call(_face(M, out, d0 + 104.0) + into * 22.0, 6.0)
	var f5: Vector3 = dig.call(f4 + out * 7.0 + Vector3(0, -3, 0), 2.0)
	var c2: Vector3 = dig.call(_face(M, out, d0 + 125.0) + into * 24.0 + side * 5.0, 7.0)
	var f6: Vector3 = dig.call(_face(M, out, d0 + 160.0) + into * 20.0 - side * 4.0, 6.0)
	var f7: Vector3 = dig.call(_face(M, out, d0 + 188.0) + into * 12.0, 4.0)
	var ex := _face(f7, out, d0 + 194.0) + out * 4.0 + Vector3(0, -1, 0)
	# [from, to, half width, half height, flags, flow]
	var legs: Array = [[f0, f1, Vector2(1.7, 1.4), Vector2(4.0, 5.0), CF_MOUTH, 0.2], [f1, f2, Vector2(1.4, 1.2), Vector2(5.0, 6.0), 0, 0.25], [f2, f3, Vector2(1.2, 1.3), Vector2(6.0, 5.0), 0, 0.3],
		[f3, c1, Vector2(1.3, 1.6), Vector2(5.0, 5.0), 0, 0.25], [c1, f4, Vector2(1.4, 1.2), Vector2(5.0, 4.0), 0, 0.3], [f4, f5, Vector2(0.95, 0.9), Vector2(1.2, 1.1), CF_SQUEEZE, 0.85],
		[f5, c2, Vector2(1.2, 1.4), Vector2(3.0, 5.0), 0, 0.3], [c2, f6, Vector2(1.4, 1.3), Vector2(6.0, 6.0), 0, 0.25], [f6, f7, Vector2(1.3, 1.4), Vector2(6.0, 4.5), 0, 0.3], [f7, ex, Vector2(1.4, 1.8), Vector2(4.5, 4.0), CF_MOUTH, 0.2]]
	var total := 0.0
	for l: Array in legs: total += (l[0] as Vector3).distance_to(l[1])
	var along := 0.0
	for l: Array in legs:
		var a: Vector3 = l[0]; var b: Vector3 = l[1]; var ln := a.distance_to(b)
		_cave_seg(F, a, b, l[2], l[3], 0.85, 0.3, 1.2, l[4], minf(along, total - along), minf(along + ln, total - along - ln), 7.0, 2.2, l[5])
		along += ln
	_cave_seg(F, c1, c1 + side * 4.0, Vector2(5.0, 5.0), Vector2(6.0, 6.0), 0.6, 0.6, 2.5, CF_CHAMBER, 95.0, 95.0, 7.0, 0.0, 0.05)
	_cave_seg(F, c2, c2 + side * 4.0, Vector2(6.0, 6.0), Vector2(7.0, 7.0), 0.6, 0.6, 2.5, CF_CHAMBER, 150.0, 150.0, 7.0, 0.0, 0.05)
	_chamber(s, "first chamber", c1 + side * 2.0, 5.0, 6.0, 0.6); _chamber(s, "second chamber", c2 + side * 2.0, 6.0, 7.0, 0.6)
	for l: Array in legs: _chamber(s, "crack", (l[0] as Vector3).lerp(l[1], 0.5), 1.4, (l[3] as Vector2).x, 0.85)
	for q: Array in [[f1, f2, 0.4, 1.6], [f2, f3, 0.6, 1.5], [f6, f7, 0.5, 1.5]]:      # chockstones jammed high in the crack
		_cave_rock((q[0] as Vector3).lerp(q[1], q[2]) + Vector3(0, 3.0, 0), q[3])
	s.mouths = [M, _ground(ex)]
	s.spots = {"mouth": M, "exit": _ground(ex), "cache": c2 + side * 2.0, "marker": f1, "into": into, "first": c1 + side * 2.0}
	s.route = PackedVector3Array([M + into * 3.0, f1, f2, f3, c1, f4, f5, c2])
	s.ore = []
	s.clear = [Vector4(M.x, M.y, M.z, 9.0), Vector4(ex.x, ex.y, ex.z, 9.0)]
