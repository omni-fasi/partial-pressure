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
