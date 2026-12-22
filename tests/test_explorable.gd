extends Node
## Is the map worth swimming, in every world? Many seeds.
var T
const Kit := preload("res://tests/balance_kit.gd")
const SEEDS := [1337, 7, 4242, 90210, 555001, 31, 88, 2026, 31415, 777777, 12, 640]
const TRIPS := 3                   ## worlds whose trips are swum in full: the slow part
const BANDS := {"shelf": [0.0, 60.0], "slope": [60.0, 185.0], "plain": [185.0, 330.0], "deep": [330.0, 1000.0]}

func run() -> void:
	Game.creative = false; Game.difficulty = "standard"; Game.known = {}
	var all := {}; var dead: Array = []; var t0 := Time.get_ticks_msec()
	for i in SEEDS.size():
		var w := Kit.world(SEEDS[i], self)
		_reach(w); _ore(w); _density(w, all); dead.append(_dead(w))
		if i < TRIPS: _trips(w)
		if i == 2: print("  first three worlds only:"); _table(all)
		Kit.drop(w)
	print("  all worlds:"); _table(all)
	print("  share of seabed (x within 900 m, 330 m deep at most) further than 90 s of swimming from every find and site, per world: %s" % str(dead.map(func(x: float) -> String: return "%.0f%%" % (x * 100.0))))
	T.check(Kit.pct(dead, 1.0) < 0.04, "no world is mostly empty: at worst %.0f%% of the seabed is over 90 s from a named place" % (Kit.pct(dead, 1.0) * 100.0))
	for band: String in ["shelf", "slope", "plain", "deep"]:
		var l: Array = all.any[band]
		T.check(Kit.pct(l, 0.9) <= (45.0 if band == "shelf" else 60.0), "%s: something to see or cut every %.0f s, nine times in ten" % [band, Kit.pct(l, 0.9)])
		T.check(Kit.pct(l, 1.0) <= 120.0, "%s: never more than %.0f s of nothing" % [band, Kit.pct(l, 1.0)])
	T.check(Kit.pct(all.find.shelf, 0.5) <= 90.0 and Kit.pct(all.find.slope, 0.5) <= 90.0 and Kit.pct(all.find.plain, 0.5) <= 90.0, "a named place, vent, seep or cave every 90 s in the middle of the range, down to 330 m")
	print("  %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))

func _table(all: Dictionary) -> void:
	for k: String in all:
		for band: String in BANDS:
			var l: Array = all[k].get(band, [])
			print("    %-6s %-6s median %.0f, p90 %.0f, worst %.0f s, %d stretches, %.0f%% of the time in stretches over 90 s" % [k, band, Kit.pct(l, 0.5), Kit.pct(l, 0.9), Kit.pct(l, 1.0), l.size(), _over(l, 90.0) * 100.0])
func _dead(w: Dictionary) -> float:
	var things := _things(w); var n := 0; var far := 0
	for x in range(-900, 901, 60):
		for z in range(-440, 1000, 60):
			if WorldGen.height(x, z) < -330.0: continue
			n += 1; var ok := false
			for t: Vector3 in things: if Vector2(t.x - x, t.y - z).length() < 225.0 + t.z: ok = true; break
			if not ok: far += 1
	return float(far) / n

func _over(l: Array, lim: float) -> float:
	var a := 0.0; var b := 0.0
	for x: float in l: b += x; a += x if x > lim else 0.0
	return a / maxf(b, 1.0)

func _reach(w: Dictionary) -> void:
	for c: Dictionary in w.caves:
		for spot: String in ["remains", "cache", "case", "dome", "bell"]:
			if (c.spots as Dictionary).has(spot): T.check(Kit.reaches(c, c.spots[spot]), "seed %d: %s, a diver fits to the %s" % [w.seed, c.id, spot])
	var n := {}
	for e: Dictionary in w.pois: n[e.kind] = int(n.get(e.kind, 0)) + 1
	var heaped := 0
	for a: Dictionary in w.pois: for b: Dictionary in w.pois: if a.id != b.id and Kit.flat(a.pos, b.pos) < 90.0: heaped += 1; break
	T.check(heaped <= 9, "seed %d: finds are spread, %d of %d lie within 90 m of another" % [w.seed, heaped, w.pois.size()])
	var short := []
	for k: String in Kit.Layout.KINDS: if int(n.get(k, 0)) < int(Kit.Layout.KINDS[k].n): short.append(k)
	T.check(short.is_empty(), "seed %d: all finds placed, short of %s" % [w.seed, short])
	for bp: String in ["bp_detector", "bp_pinger", "bp_lift_bag", "bp_sonar_mast", "bp_chamber"]:
		var e := Kit.poi_with(w, bp)
		if e.is_empty(): T.check(false, "seed %d: %s placed" % [w.seed, bp]); continue
		var f: Dictionary = Kit.Layout.FIRST[e.kind]; var d: float = Kit.flat(e.pos, Vector3.ZERO)
		T.check(e.depth >= f.d[0] * 0.7 and e.depth <= f.d[1] * 1.4 and d <= f.ring[1] * 1.3, "seed %d: %s at its depth and within reach (%.0f m deep, %.0f m out)" % [w.seed, bp, e.depth, d])

## Every place the first chapters send a diver to, with what they own by then. Home again alive, warm enough, with gas to spare.
func _trips(w: Dictionary) -> void:
	var home := Vector3(0, Kit.HOME_Y, 0); var sink := WorldGen.cave("sink"); var tubes := WorldGen.cave("tubes")
	for l: Array in [["container", "issue", Kit.site(w, "container")], ["supply boat", "issue", Kit.site(w, "supply_boat")], ["the Sink, rim", "issue", sink.spots.remains],
		["detector plan", "shelf", Kit.poi_with(w, "bp_detector").pos], ["pinger plan", "shelf", Kit.poi_with(w, "bp_pinger").pos], ["lift bag plan", "shelf", Kit.poi_with(w, "bp_lift_bag").pos],
		["titanium", "shelf", _titanium(w)], ["chamber plan", "loop", Kit.poi_with(w, "bp_chamber").pos], ["junction", "warm", Kit.site(w, "junction")]]:
		_say(w, l[0], l[1], Kit.path(home, (l[2] as Vector3) + Vector3(0, 1.5, 0)))
	var way := Kit.path(home, (sink.pos as Vector3) + Vector3(0, 2, 0)); way.append_array(sink.route); _say(w, "the Sink, end", "shelf", way)
	var v := _vent(w); var r := Kit.trip("deep", Kit.path(home, v + Vector3(0, 2, 0)), 60.0)
	print("  %7d vents from the lander in a plain suit: %s" % [w.seed, "dead of " + str(r.cause) if r.dead else "core %.1f" % (r.cold - 273.15)])
	T.check(r.dead or r.cold < 306.15, "seed %d: swimming to the vents in a plain suit ends in hypothermia, so the story sends a boat (%.1f C)" % [w.seed, r.cold - 273.15])
	var out_: Vector3 = (tubes.pos as Vector3) - (tubes.spots.into as Vector3) * 14.0 + Vector3(0, 2, 0); var way3 := PackedVector3Array([out_, tubes.pos]); way3.append_array(tubes.route)
	for scoot: bool in [false, true]:
		r = Kit.from_boat("deep", way3, 120.0, {"scooter": scoot})
		print("  %7d boat to the tubes' drawings%s: %3.0f m deep, wet %3.0f s, then %.0f min decompressing aboard, gas low %.0f min, narcosis %.2f, core %.1f C, health %.0f %s" % [w.seed, " by scooter" if scoot else "", -out_.y, r.wet_s, r.stop_s / 60.0, r.low, r.narc, r.cold - 273.15, r.health, r.cause])
		T.check(not r.dead and r.health > 99.0 and r.narc < 0.6 and r.cold > (307.15 if scoot else 306.15) and r.low > 15.0, "seed %d: from a boat a plain suit reaches the heated suit's drawings and gets back unhurt" % w.seed)
func _say(w: Dictionary, what: String, kit: String, way: PackedVector3Array) -> void:
	var r := Kit.trip(kit, way, 90.0)
	print("  %7d %-13s %-6s %4.0f m deep, out %3.0f s, total %4.0f s (stops %.0f), gas low %4.1f min, home with %4.1f, o2 %3.0f n2 %3.0f narcosis %.2f core %.1f health %.0f %s" % [w.seed, what, kit, -way[way.size() - 1].y, r.out_s, r.total_s, r.stop_s, r.low, r.left, r.o2, r.n2, r.narc, r.cold - 273.15, r.health, r.cause])
	T.check(not r.dead and r.health > 95.0 and r.low > 4.0 and r.left > 5.0 and r.out_s < 360.0, "seed %d: %s and back, unhurt, gas to spare, %.0f s out" % [w.seed, what, r.out_s])
func _vent(_w: Dictionary) -> Vector3:
	var best := Vector3.INF
	for v: Vector3 in WorldGen.vents(): if best == Vector3.INF or v.length() < best.length(): best = v
	return best
func _titanium(w: Dictionary) -> Vector3:
	var best := {}
	for r: float in [150.0, 220.0, 300.0, 400.0]:
		best = w.ores.nearest(Vector3(0, -24, 0), r, "ore_titanium")
		if not best.is_empty(): return best.pos
	return Vector3(0, -300, 600)

## The first hour's ore close to home, in every world: what the first hour uses (tests/test_e2e_first_hour.gd) with half as much again.
func _ore(w: Dictionary) -> void:
	for l: Array in [["ore_iron", 57], ["ore_copper", 18], ["quartz_sand", 12], ["coral_lime", 6]]:
		var n := 0; var near := INF
		for e: Dictionary in w.ores.outcrops(Vector3(0, Kit.HOME_Y, 0), 100.0, l[0]): n += int(e.left); near = minf(near, Kit.flat(e.pos, Vector3.ZERO))
		T.check(n >= int(l[1]) and near < 60.0, "seed %d: %d %s within 100 m, first at %.0f m" % [w.seed, n, l[0], near])
	T.check(_titanium(w).z != 600.0, "seed %d: ilmenite within a dive (%.0f m)" % [w.seed, Kit.flat(_titanium(w), Vector3.ZERO)])

# ------------------------------------------------------------------------------------------------- density
## [x, z, notice radius] of everything worth a look, by class.
func _things(w: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in w.pois: out.append(Vector3((e.pos as Vector3).x, (e.pos as Vector3).z, float(e.r) + 25.0))
	for e: Dictionary in w.sites: out.append(Vector3((e.pos as Vector3).x, (e.pos as Vector3).z, float(e.radius) + 25.0))
	for c: Dictionary in w.caves: for m: Vector3 in c.mouths: out.append(Vector3(m.x, m.z, 38.0))
	for v: Vector3 in WorldGen.vents(): out.append(Vector3(v.x, v.z, 38.0))
	for c: Vector2 in Kit.Flora.seeps_near(Rect2(-1200, -500, 2400, 2400), w.seed): out.append(Vector3(c.x, c.y, 22.0))
	return out
func _density(w: Dictionary, all: Dictionary) -> void:
	var things := _things(w); var rng := RandomNumberGenerator.new(); rng.seed = 5
	var lines: Array = []
	for i in 12: var a := TAU * i / 12.0; lines.append([Vector2.ZERO, Vector2(cos(a), sin(a)) * 420.0])
	for i in 14:
		var z: float = [-300.0, -100.0, 120.0, 250.0, 350.0, 450.0, 550.0, 650.0, 750.0, 850.0, 1000.0, 1200.0, 1400.0, 1650.0][i]
		var x := rng.randf_range(-700.0, 300.0); var a := rng.randf_range(-0.4, 0.4); lines.append([Vector2(x, z), Vector2(x, z) + Vector2(cos(a), sin(a)) * 600.0])
	for l: Array in lines:
		var a: Vector2 = l[0]; var b: Vector2 = l[1]; var len_ := a.distance_to(b); var dir := (b - a) / len_
		var near: Array = things.filter(func(t: Vector3) -> bool: return _off(Vector2(t.x, t.y), a, b) < t.z)
		var arches: Array = []
		var ore: Array = []
		var tiles := {}
		var d := 0.0
		while d <= len_:
			var p := a + dir * d
			for dx: float in [-30.0, 0.0, 30.0]: for dz: float in [-30.0, 0.0, 30.0]: tiles[Vector2i(floori((p.x + dx) / 64.0), floori((p.y + dz) / 64.0))] = true
			for e: Dictionary in w.ores.outcrops(Vector3(p.x, WorldGen.height(p.x, p.y), p.y), 15.0): ore.append(Vector3(e.pos.x, e.pos.z, 13.0))
			d += 15.0
		for t: Vector2i in tiles:
			for f: Dictionary in WorldGen.formations(t.x, t.y): if f.kind == WorldGen.Form.ARCH: arches.append(Vector3(f.xf.origin.x, f.xf.origin.z, 28.0))
		_gaps(all, "find", near, a, dir, len_); _gaps(all, "sight", near + arches, a, dir, len_); _gaps(all, "any", near + arches + ore, a, dir, len_)
func _off(p: Vector2, a: Vector2, b: Vector2) -> float: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
## Stretches of the line with nothing in notice range, in seconds of swimming, filed under the depth of their middle.
func _gaps(all: Dictionary, key: String, things: Array, a: Vector2, dir: Vector2, len_: float) -> void:
	if not all.has(key): all[key] = {}
	var start := 0.0; var d := 0.0
	while d <= len_:
		var p := a + dir * d; var seen := d >= len_ - 3.0
		for t: Vector3 in things: if (p.x - t.x) * (p.x - t.x) + (p.y - t.y) * (p.y - t.y) < t.z * t.z: seen = true; break
		if seen:
			if d - start > 6.0:
				var m := a + dir * (start + d) * 0.5; var depth := -WorldGen.height(m.x, m.y)
				for band: String in BANDS:
					if depth >= BANDS[band][0] and depth < BANDS[band][1]:
						if not all[key].has(band): all[key][band] = []
						all[key][band].append((d - start) / Kit.PlayerS.SWIM)
			start = d
		d += 3.0
