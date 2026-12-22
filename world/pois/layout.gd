extends RefCounted
## Where the finds lie and where caches are buried. Pure functions of the world seed and the places to keep clear of
## (the base, the sites, the caves); the same world always gives the same answer. WorldGen only: safe on any thread.
## Things sink where they make sense: the schooner and the survey camps on the shelf, the aircraft on the slope, the dive
## ship on the slope edge, the sonar lines on the plain, repeaters on the cable, debris at every depth.

## n: how many; r: clear radius, m; d: depth band, m; age: growth (0 years .. 3 a century); flat: how level the ground must be;
## big: reads as "Large metal echo" before it is found; v: model variants.
const KINDS := {
	"survey_camp": {"n": 3, "r": 9.0, "d": [22.0, 70.0], "age": 0, "flat": 1.4, "v": 2},
	"research_lander": {"n": 4, "r": 5.0, "d": [60.0, 325.0], "age": 0, "flat": 2.0, "v": 2},
	"salvage_barge": {"n": 2, "r": 16.0, "d": [36.0, 115.0], "age": 2, "flat": 1.6, "big": true, "v": 1},
	"sonar_array": {"n": 3, "r": 17.0, "d": [150.0, 325.0], "age": 1, "flat": 1.8, "v": 1},
	"dive_ship": {"n": 1, "r": 22.0, "d": [95.0, 160.0], "age": 2, "flat": 2.4, "big": true, "v": 1},
	"trawler": {"n": 4, "r": 14.0, "d": [35.0, 175.0], "age": 2, "flat": 2.2, "big": true, "v": 2},
	"aircraft": {"n": 3, "r": 10.0, "d": [65.0, 185.0], "age": 1, "flat": 2.4, "v": 2},
	"lifeboat": {"n": 5, "r": 6.0, "d": [20.0, 130.0], "age": 1, "flat": 2.0, "v": 2},
	"containers": {"n": 6, "r": 10.0, "d": [25.0, 325.0], "age": 1, "flat": 2.0, "big": true, "v": 2},
	"cable_repeater": {"n": 5, "r": 5.0, "d": [26.0, 860.0], "age": 1, "flat": 3.0, "v": 1},
	"mooring": {"n": 5, "r": 5.0, "d": [18.0, 110.0], "age": 1, "flat": 2.4, "v": 2},
	"diver_cache": {"n": 3, "r": 4.0, "d": [25.0, 95.0], "age": 0, "flat": 2.6, "v": 1},
	"schooner": {"n": 2, "r": 15.0, "d": [16.0, 52.0], "age": 3, "flat": 1.6, "v": 1},
	"car": {"n": 3, "r": 5.0, "d": [20.0, 120.0], "age": 1, "flat": 2.2, "v": 3},
	"debris": {"n": 11, "r": 11.0, "d": [30.0, 900.0], "age": 2, "flat": 3.0, "v": 3},
}
## Placement order: the ones that hold blueprints first (they get the best spots), the big ones before the small.
const ORDER := ["survey_camp", "research_lander", "salvage_barge", "sonar_array", "dive_ship", "schooner", "trawler", "aircraft",
	"containers", "lifeboat", "car", "mooring", "diver_cache", "cable_repeater", "debris"]
## The first of these kinds holds a blueprint, at a depth the player reaches when it is useful, not far from home.
const FIRST := {
	"survey_camp": {"bp": "bp_detector", "d": [26.0, 45.0], "ring": [120.0, 340.0]},
	"research_lander": {"bp": "bp_pinger", "d": [58.0, 95.0], "ring": [150.0, 700.0]},
	"salvage_barge": {"bp": "bp_lift_bag", "d": [40.0, 80.0], "ring": [150.0, 600.0]},
	"sonar_array": {"bp": "bp_sonar_mast", "d": [160.0, 240.0], "ring": [300.0, 950.0]},
	"dive_ship": {"bp": "bp_chamber", "d": [95.0, 115.0], "ring": [250.0, 850.0]},
}
## Later instances of some kinds keep to their own depths, so every depth has something.
const BANDS := {
	"containers": [[25.0, 70.0], [40.0, 120.0], [60.0, 200.0], [150.0, 325.0], [25.0, 90.0], [70.0, 185.0]],
	"research_lander": [[58.0, 95.0], [90.0, 200.0], [180.0, 325.0], [250.0, 330.0]],
	"debris": [[30.0, 120.0], [60.0, 200.0], [180.0, 330.0], [300.0, 560.0], [400.0, 760.0], [600.0, 920.0], [200.0, 500.0], [22.0, 60.0], [60.0, 185.0], [330.0, 480.0], [480.0, 700.0]],
	"trawler": [[40.0, 110.0], [60.0, 175.0], [35.0, 90.0], [90.0, 175.0]],
	"lifeboat": [[20.0, 60.0], [40.0, 130.0], [20.0, 80.0], [60.0, 130.0], [25.0, 90.0]],
}
const REPEATER_DEPTHS := [30.0, 95.0, 230.0, 460.0, 770.0]
const NAMES := {
	"trawler": ["Trawler Kittiwake", "Trawler Solan", "Trawler Arran Lass", "Trawler Brightwater", "Trawler Morven"],
	"aircraft": ["Survey aircraft G-AWNT", "Aircraft G-BCRX", "Aircraft N2291M"],
	"lifeboat": ["Lifeboat, MV Strathmore", "Lifeboat, Ross Tern", "Lifeboat, Northline Venturer", "Lifeboat, MV Corrie", "Lifeboat, Ellen Vane"],
	"containers": ["Lost containers", "Containers, Haldane stores", "Lost containers", "Containers, deep", "Lost containers", "Containers, Northline", "Containers, KESTREL stores"],
	"survey_camp": ["Survey camp 3", "Survey camp 5", "Survey camp 6"],
	"research_lander": ["Lander BENTHOS 2", "Lander BENTHOS 4", "Lander ORCA", "Lander BENTHOS 1", "Lander BENTHOS 5", "Lander ABYSS 1", "Lander ABYSS 3"],
	"sonar_array": ["Hydrophone line A", "Hydrophone line C", "Hydrophone line D", "Hydrophone line F"],
	"salvage_barge": ["Barge Brekke 7", "Barge Haldane 2"],
	"dive_ship": ["Dive ship Halcyon"],
	"cable_repeater": ["Cable repeater R2", "Cable repeater R4", "Cable repeater R7", "Cable repeater R11", "Cable repeater R15"],
	"mooring": ["Mooring M-3", "Mooring M-8", "Mooring M-11", "Mooring M-14", "Mooring M-20"],
	"diver_cache": ["Cave divers' cache", "Cave divers' cache", "Cave divers' cache"],
	"schooner": ["Schooner Mary Ellen", "Schooner Good Intent"],
	"car": ["Sunken car", "Sunken car", "Sunken car"],
	"debris": ["Debris field"],
}
## One more trawler and lander lie shallow and near home: the hosts of the salvage parts a diver fetches in his pockets. They are added
## after the plan is laid (extras), so no other find moves, and saves from before them get them too.
const SHALLOW := {"trawler": 4, "research_lander": 4}       ## kind -> its number
## And these lie deep, where the first plan left minutes of dark between one place and the next. Added the same way: [kind, number, depth band].
const DEEP := [["research_lander", 5, [340.0, 470.0]], ["containers", 6, [430.0, 640.0]], ["debris", 11, [340.0, 520.0]], ["sonar_array", 3, [400.0, 700.0]],
	["debris", 12, [600.0, 800.0]], ["containers", 7, [760.0, 940.0]], ["debris", 13, [840.0, 950.0]], ["research_lander", 6, [600.0, 900.0]]]
## The salvage parts, one of each in every world (docs/ROUND4.md 4C), and the kind of find that carries it.
const SALVAGE := {"part_gearbox_trawler": "trawler", "part_cells_lander": "research_lander", "part_pump_dive": "dive_ship",
	"part_propeller_brass": "trawler", "part_motor_winch": "salvage_barge", "part_rotor_aircraft": "aircraft"}
const HOME_CLEAR := 135.0                 ## m: nothing in the first base's back yard
const GAP := 34.0                         ## m between the edges of two finds
const SAME_GAP := 140.0                   ## m between two finds of one kind
const CHOICES := 12                       ## good spots looked at for a find without a ring; it takes the one furthest from everything else
## How finds were laid out before saves carried their own plan. Only for loading those saves: never change these.
const FIRST_PLAN := {"n": {"lifeboat": 4, "containers": 5, "debris": 7}, "dive_ship": [100.0, 150.0], "choices": 1, "reach": 1000.0}
const REACH := 900.0                      ## m either side of the lander where finds lie: beyond it nobody swims

## Every find: {id, kind, i, name, pos, yaw, r, depth, age, seed, variant, bp, big}. `avoid` = [[pos: Vector3, radius], ...];
## `caves` = [[pos, radius, id], ...] (diver caches go near them when there are any).
## `old`: as the first plan had it (FIRST_PLAN).
static func plan(seed_: int, avoid: Array, caves: Array = [], old := false) -> Array:
	var out: Array = []
	for kind: String in ORDER:
		var spec: Dictionary = KINDS[kind]
		for i in int(FIRST_PLAN.n.get(kind, spec.n) if old else spec.n):
			var rng := RandomNumberGenerator.new(); rng.seed = hash("%d/%s/%d" % [seed_, kind, i])
			var r: float = spec.r
			var band: Array = spec.d
			if BANDS.has(kind): band = BANDS[kind][i % (BANDS[kind] as Array).size()]
			var ring: Array = []
			var bp := ""
			if i == 0 and FIRST.has(kind): band = FIRST[kind].d; ring = FIRST[kind].ring; bp = FIRST[kind].bp
			if old and bp != "" and FIRST_PLAN.has(kind): band = FIRST_PLAN[kind]
			var p := Vector3.INF
			if kind == "cable_repeater": p = _on_cable(rng, REPEATER_DEPTHS[i % REPEATER_DEPTHS.size()], out, avoid)
			elif kind == "diver_cache" and i < caves.size(): p = _find(rng, kind, [10.0, 140.0], [float(caves[i][1]) + 10.0, float(caves[i][1]) + 45.0], r, float(spec.flat) * 1.4, out, avoid, caves[i][0], 1.0, old)
			if p == Vector3.INF: p = _find(rng, kind, band, ring, r, spec.flat, out, avoid, Vector3.ZERO, 1.0, old)
			if p == Vector3.INF: p = _find(rng, kind, [band[0] * 0.8, band[1] * 1.25], ring, r, float(spec.flat) * 2.0, out, avoid, Vector3.ZERO, 0.6, old)
			if p == Vector3.INF and bp != "" and not old: p = _find(rng, kind, [band[0] * 0.7, band[1] * 1.4], [ring[0], float(ring[1]) * 1.3], r, 99.0, out, avoid, Vector3.ZERO, 0.4)      # a plan is never far from where it is of use
			if p == Vector3.INF: p = _find(rng, kind, [10.0, 960.0], [], r, 99.0, out, avoid, Vector3.ZERO, 0.3, old)
			if p == Vector3.INF: continue
			var yaw := rng.randf() * TAU
			if kind == "cable_repeater": yaw = _cable_yaw(p.z)
			elif kind in ["dive_ship", "trawler", "aircraft"]:              # along the contour, as a wreck settles across a slope
				var n := WorldGen.normal(p.x, p.z)
				if Vector2(n.x, n.z).length() > 0.05: yaw = atan2(n.x, n.z) + PI * 0.5 + rng.randf_range(-0.35, 0.35)
			var names: Array = NAMES.get(kind, [kind.capitalize()])
			out.append({"id": "%s_%d" % [kind, i], "kind": kind, "i": i, "name": names[i % names.size()], "pos": p, "yaw": yaw, "r": r,
				"depth": -p.y, "age": int(spec.age), "seed": rng.randi(), "variant": rng.randi() % int(spec.get("v", 1)), "bp": bp, "big": bool(spec.get("big", false))})
	if not old: out.append_array(extras(seed_, out, avoid))
	return out

## The shallow finds that `pois` does not have yet (SHALLOW). Each pass gives up a little more: depth, distance, level ground.
static func extras(seed_: int, pois: Array, avoid: Array) -> Array:
	var out: Array = []
	var taken := pois.duplicate()
	for kind: String in SHALLOW:
		var i: int = SHALLOW[kind]; var id := "%s_%d" % [kind, i]
		if pois.any(func(e: Dictionary) -> bool: return e.id == id): continue
		var spec: Dictionary = KINDS[kind]; var r: float = spec.r; var flat: float = spec.flat
		var rng := RandomNumberGenerator.new(); rng.seed = hash("%d/%s/%d" % [seed_, kind, i])
		var p := Vector3.INF
		for pass_: Array in [[28.0, 48.0, 430.0, flat, 1.0], [24.0, 55.0, 500.0, flat * 1.6, 0.7], [18.0, 58.0, 580.0, flat * 3.0, 0.4], [12.0, 59.0, 590.0, 99.0, 0.2]]:
			var room := -1.0; var seen := 0
			for t in 1500:
				var a := rng.randf() * TAU; var d := sqrt(rng.randf_range(140.0 * 140.0, float(pass_[2]) * float(pass_[2])))
				var x := cos(a) * d; var z := sin(a) * d
				if z < WorldGen.Z_MIN + 30.0: continue
				var h := WorldGen.height(x, z)
				if -h < float(pass_[0]) or -h > float(pass_[1]) or not _clear(x, z, r, kind, taken, avoid, float(pass_[4])): continue
				if slope(x, z) > float(pass_[3]) or rough(x, z, h, maxf(r * 0.55, 3.0)) > float(pass_[3]) * 2.4: continue
				if r >= 10.0 and _spire(x, z, h, r) > maxf(4.0, r * 0.25): continue
				var free := _room(x, z, taken, avoid); seen += 1
				if free > room: room = free; p = Vector3(x, h, z)
				if seen >= CHOICES: break
			if p != Vector3.INF: break
		if p == Vector3.INF: continue
		var n := WorldGen.normal(p.x, p.z); var yaw := rng.randf() * TAU
		if kind == "trawler" and Vector2(n.x, n.z).length() > 0.05: yaw = atan2(n.x, n.z) + PI * 0.5 + rng.randf_range(-0.35, 0.35)
		var names: Array = NAMES[kind]
		var e := {"id": id, "kind": kind, "i": i, "name": names[i % names.size()], "pos": p, "yaw": yaw, "r": r, "depth": -p.y, "age": int(spec.age),
			"seed": rng.randi(), "variant": 0, "bp": "", "big": bool(spec.get("big", false)), "extra": true}
		out.append(e); taken.append(e)
	for l: Array in DEEP:
		var kind: String = l[0]; var i: int = l[1]; var id := "%s_%d" % [kind, i]
		if pois.any(func(e: Dictionary) -> bool: return e.id == id): continue
		var spec: Dictionary = KINDS[kind]
		var rng := RandomNumberGenerator.new(); rng.seed = hash("%d/%s/%d" % [seed_, kind, i])
		var p := Vector3.INF
		for pass_: Array in [[1.5, 1.0], [3.0, 0.7], [6.0, 0.4]]:
			p = _find(rng, kind, l[2], [], spec.r, float(spec.flat) * float(pass_[0]), taken, avoid, Vector3.ZERO, float(pass_[1]), false, 700.0)
			if p != Vector3.INF: break
		if p == Vector3.INF: continue
		var names: Array = NAMES[kind]
		var e := {"id": id, "kind": kind, "i": i, "name": names[i % names.size()], "pos": p, "yaw": rng.randf() * TAU, "r": spec.r, "depth": -p.y, "age": int(spec.age),
			"seed": rng.randi(), "variant": rng.randi() % int(spec.get("v", 1)), "bp": "", "big": bool(spec.get("big", false)), "extra": true}
		out.append(e); taken.append(e)
	return out

## Which find carries which salvage part: item -> find id. From the finds alone, so a saved world keeps its answer. The pocket
## parts take the nearest find of their kind a diver can reach on his first gear, the heavy ones the shallowest.
static func salvage(pois: Array) -> Dictionary:
	var out := {}
	for item: String in SALVAGE:
		var best := {}; var score := INF
		for e: Dictionary in pois:
			if e.kind != SALVAGE[item] or out.values().has(e.id): continue
			var p: Vector3 = e.pos; var s := float(e.depth)
			if item in ["part_gearbox_trawler", "part_cells_lander"]: s = Vector2(p.x, p.z).length() + (0.0 if float(e.depth) <= 60.0 else 10000.0 + float(e.depth) * 10.0)
			elif item == "part_motor_winch": s = 0.0 if str(e.bp) == "bp_lift_bag" else float(e.depth)
			if s < score: score = s; best = e
		if not best.is_empty(): out[item] = best.id
	return out

## The z range where the depth profile can reach `band` (the contours wander by WorldGen.WARP).
static func _zspan(band: Array) -> Vector2:
	var lo := INF; var hi := -INF; var z := WorldGen.Z_MIN + 40.0
	while z < WorldGen.Z_MAX - 40.0:
		var d := WorldGen.base_depth(z)
		if d > float(band[0]) - 30.0 and d < float(band[1]) + 30.0: lo = minf(lo, z); hi = maxf(hi, z)
		z += 10.0
	if lo == INF: return Vector2(WorldGen.Z_MIN + 40.0, WorldGen.Z_MAX - 40.0)
	return Vector2(maxf(WorldGen.Z_MIN + 40.0, lo - WorldGen.WARP - 30.0), minf(WorldGen.Z_MAX - 40.0, hi + WorldGen.WARP + 30.0))

static func slope(x: float, z: float, r := 3.0) -> float:
	return absf(WorldGen.height(x + r, z) - WorldGen.height(x - r, z)) + absf(WorldGen.height(x, z + r) - WorldGen.height(x, z - r))
static func rough(x: float, z: float, h: float, r: float) -> float:
	var worst := 0.0
	for i in 8: worst = maxf(worst, absf(WorldGen.height(x + cos(i * TAU / 8.0) * r, z + sin(i * TAU / 8.0) * r) - h))
	return worst

## A spot for one find: in the depth band, inside the ring round `centre` when given, level enough, clear of everything.
static func _find(rng: RandomNumberGenerator, kind: String, band: Array, ring: Array, r: float, flat: float, taken: Array, avoid: Array, centre := Vector3.ZERO, gap_k := 1.0, old := false, side := REACH) -> Vector3:
	var reach: float = FIRST_PLAN.reach if old else side; var choices: int = FIRST_PLAN.choices if old else CHOICES
	var zs := _zspan(band); var best := Vector3.INF; var room := -1.0; var seen := 0
	for t in 900:
		var x: float; var z: float
		if ring.is_empty(): x = rng.randf_range(-reach, reach); z = rng.randf_range(zs.x, zs.y)
		else:
			var a := rng.randf() * TAU; var d := sqrt(rng.randf_range(float(ring[0]) * float(ring[0]), float(ring[1]) * float(ring[1])))
			x = centre.x + cos(a) * d; z = centre.z + sin(a) * d
		if absf(x) > 1040.0 or z < WorldGen.Z_MIN + 30.0 or z > WorldGen.Z_MAX - 30.0: continue
		if x * x + z * z < HOME_CLEAR * HOME_CLEAR: continue
		var h := WorldGen.height(x, z)
		if -h < float(band[0]) or -h > float(band[1]): continue
		if not _clear(x, z, r, kind, taken, avoid, gap_k): continue
		if slope(x, z) > flat or rough(x, z, h, maxf(r * 0.55, 3.0)) > flat * 2.4: continue
		if not old and r >= 10.0 and _spire(x, z, h, r) > maxf(4.0, r * 0.25): continue      # no needle of rock through her deck
		if kind == "schooner" and WorldGen.reef(x, z) > 0.35: continue          # she settled in sand, not on the reef
		if kind == "dive_ship" and _drop(x, z, h) < 10.0: continue              # on the edge, the slope falling away beside her
		if not ring.is_empty(): return Vector3(x, h, z)
		var free := _room(x, z, taken, avoid); seen += 1
		if free > room: room = free; best = Vector3(x, h, z)
		if seen >= choices: break
	return best

## Metres to the nearest other place, home included: finds spread out, so no stretch of seabed is empty and none is a heap.
static func _room(x: float, z: float, taken: Array, avoid: Array) -> float:
	var d := sqrt(x * x + z * z)
	for a: Array in avoid: d = minf(d, Vector2((a[0] as Vector3).x - x, (a[0] as Vector3).z - z).length())
	for e: Dictionary in taken: d = minf(d, Vector2((e.pos as Vector3).x - x, (e.pos as Vector3).z - z).length())
	return d

static func _clear(x: float, z: float, r: float, kind: String, taken: Array, avoid: Array, gap_k: float) -> bool:
	for a: Array in avoid:
		var p: Vector3 = a[0]
		if Vector2(p.x - x, p.z - z).length() < float(a[1]) + r + 14.0: return false
	for e: Dictionary in taken:
		var p: Vector3 = e.pos; var d := Vector2(p.x - x, p.z - z).length()
		if d < (float(e.r) + r + GAP) * gap_k: return false
		if e.kind == kind and d < SAME_GAP * gap_k: return false
	if kind != "cable_repeater" and z > WorldGen.CABLE_Z.x and z < WorldGen.CABLE_Z.y and absf(x - WorldGen.cable_x(z)) < r + 7.0: return false
	if WorldGen.nearest_vent(Vector3(x, 0, z), r + 16.0) != Vector3.INF: return false
	return true

## The highest ground standing inside a find's plan, m over its middle. rough() looks at one ring only and lets needles between.
static func _spire(x: float, z: float, h: float, r: float) -> float:
	var most := 0.0
	for ring: float in [0.2, 0.4, 0.6, 0.8]:
		for i in 14: most = maxf(most, WorldGen.height(x + cos((i + ring) * TAU / 14.0) * r * ring, z + sin((i + ring) * TAU / 14.0) * r * ring) - h)
	return most

## How far the ground falls away within 35 m: a slope edge.
static func _drop(x: float, z: float, h: float) -> float:
	var most := 0.0
	for i in 8: most = maxf(most, h - WorldGen.height(x + cos(i * TAU / 8.0) * 35.0, z + sin(i * TAU / 8.0) * 35.0))
	return most

## A repeater on the KESTREL cable near `depth`, where the cable lies on the sand and not under it.
static func _on_cable(rng: RandomNumberGenerator, depth: float, taken: Array, avoid: Array) -> Vector3:
	var best := Vector3.INF; var score := INF
	var z := WorldGen.CABLE_Z.x + 60.0 + rng.randf() * 7.0
	while z < WorldGen.CABLE_Z.y - 40.0:
		var x := WorldGen.cable_x(z); var h := WorldGen.height(x, z)
		var s := absf(-h - depth)
		if s < score and s < maxf(25.0, depth * 0.2) and _lying(z) and x * x + z * z > HOME_CLEAR * HOME_CLEAR and slope(x, z, 2.0) < 3.5 and _clear(x, z, 5.0, "cable_repeater", taken, avoid, 1.0):
			score = s; best = Vector3(x, h, z)
		z += 9.0
	return best
## The terrain buries the cable in long stretches (terrain.gd _buried): a repeater sits where it lies on top.
static func _lying(z: float) -> bool: return sin(z * 0.0173 + 0.7) * sin(z * 0.0411 + 2.0) < 0.5
static func _cable_yaw(z: float) -> float:
	var dx := WorldGen.cable_x(z + 1.5) - WorldGen.cable_x(z - 1.5)
	return atan2(dx, 3.0)

# ---- buried caches ------------------------------------------------------------------------------------------------------
const CACHES_NEAR := 20                   ## round the finds
const CACHES_ROUTE := 12                  ## along the cable and the old survey lines
## Caches: [{pos, seed, near}] in sand or silt. Deterministic for a seed and a plan.
static func caches(seed_: int, pois: Array, avoid: Array) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = hash("%d/caches" % seed_)
	var hosts: Array = pois.filter(func(e: Dictionary) -> bool: return float(e.depth) < 420.0 and not e.get("extra", false))
	var tries := 0; var j := 0
	while out.size() < CACHES_NEAR and tries < 900 and not hosts.is_empty():
		tries += 1
		var e: Dictionary = hosts[j % hosts.size()]; j += 1
		var a := rng.randf() * TAU; var d := float(e.r) + rng.randf_range(5.0, 26.0)
		var p: Vector3 = e.pos + Vector3(cos(a) * d, 0.0, sin(a) * d)
		_try_cache(out, p, str(e.id), seed_, rng, pois, avoid)
	# the old routes: the cable on the shelf and slope, the survey line from the camp to the lander, the barge to the ship
	var lines: Array = [["cable", Vector3(WorldGen.cable_x(-380.0), 0, -380.0), Vector3(WorldGen.cable_x(560.0), 0, 560.0), 0.0]]
	var by := {}
	for e: Dictionary in pois: by[e.id] = e
	for pair: Array in [["survey_camp_0", "research_lander_0"], ["salvage_barge_0", "dive_ship_0"], ["survey_camp_1", "survey_camp_0"]]:
		if by.has(pair[0]) and by.has(pair[1]): lines.append(["line", (by[pair[0]] as Dictionary).pos, (by[pair[1]] as Dictionary).pos, 1.0])
	tries = 0; j = 0
	var goal := out.size() + CACHES_ROUTE
	while out.size() < goal and tries < 900:
		tries += 1
		var l: Array = lines[j % lines.size()]; j += 1
		var a: Vector3 = l[1]; var b: Vector3 = l[2]
		var p := a.lerp(b, rng.randf_range(0.08, 0.92))
		if str(l[0]) == "cable": p.x = WorldGen.cable_x(p.z) + rng.randf_range(4.0, 14.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		else: p += Vector3(rng.randf_range(-8.0, 8.0), 0, rng.randf_range(-8.0, 8.0))
		_try_cache(out, p, str(l[0]), seed_, rng, pois, avoid)
	return out

static func _try_cache(out: Array, p: Vector3, near: String, seed_: int, rng: RandomNumberGenerator, pois: Array, avoid: Array) -> void:
	var h := WorldGen.height(p.x, p.z); p.y = h
	if p.x * p.x + p.z * p.z < 70.0 * 70.0 or absf(p.x) > 1080.0 or -h > 700.0: return
	var n := WorldGen.normal(p.x, p.z)
	if n.y < 0.86: return                                                       # sand settles on the flat
	if WorldGen.surface(p.x, p.z, h, n.y).r > 0.45: return                      # not on bare rock or reef
	for c: Dictionary in out: if (c.pos as Vector3).distance_to(p) < 12.0: return
	for e: Dictionary in pois: if Vector2((e.pos as Vector3).x - p.x, (e.pos as Vector3).z - p.z).length() < float(e.r) + 1.5: return
	for a: Array in avoid: if Vector2((a[0] as Vector3).x - p.x, (a[0] as Vector3).z - p.z).length() < float(a[1]) + 4.0: return
	out.append({"pos": p, "seed": hash("%d/cache/%d" % [seed_, rng.randi()]), "near": near})
