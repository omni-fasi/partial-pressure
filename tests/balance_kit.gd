extends RefCounted
## Shared by tests/test_explorable.gd and tests/test_balance.gd: one world laid out from its seed with the game's own code (no
## scenes built), and a diver who swims a route in it with the real suit and the real body. Run alone this file does nothing.
const Layout := preload("res://world/pois/layout.gd")
const Ores := preload("res://world/resource_field.gd")
const Flora := preload("res://world/flora.gd")
const Starter := preload("res://main/starter_base.gd")
const SimWorld := preload("res://sim/sim_world.gd")
const PlayerS := preload("res://player/player.gd")
const HOME_Y := WorldGen.START_Y
const CRUISE := 0.45                      ## exertion of plain swimming (player.gd _tick_swim)

# ------------------------------------------------------------------------------------------------- a world
## {seed, sites: [{id, pos, radius}], caves, pois, caches, ores (the ResourceField node)}. Free ores and hold with drop().
static func world(seed_: int, host: Node) -> Dictionary:
	Game.seed_ = seed_; WorldGen.setup(seed_)
	var s: Node3D = load("res://world/sites.gd").new(); host.add_child(s)
	var avoid: Array = []; var sites: Array = []; var holes: Array = []
	for e: Dictionary in s.list(): avoid.append([e.pos, float(e.radius)]); sites.append({"id": e.id, "pos": e.pos, "radius": float(e.radius)})
	for c: Dictionary in WorldGen.caves(): avoid.append([c.pos, float(c.radius)]); holes.append([c.pos, float(c.radius), c.id])
	host.remove_child(s); s.free()
	var pois := Layout.plan(seed_, avoid, holes); var caches := Layout.caches(seed_, pois, avoid)
	pois.append_array(Layout.extras(seed_, pois, avoid))                    # as world/pois/pois.gd lays them
	var ores: Node = Ores.new(); ores._ready()
	return {"seed": seed_, "sites": sites, "caves": WorldGen.caves(), "pois": pois, "caches": caches, "ores": ores}
static func drop(w: Dictionary) -> void: (w.ores as Node).free()
static func site(w: Dictionary, id: String) -> Vector3:
	for e: Dictionary in w.sites: if e.id == id: return e.pos
	return Vector3.INF
static func poi_with(w: Dictionary, bp: String) -> Dictionary:
	for e: Dictionary in w.pois: if e.bp == bp: return e
	return {}
static func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

# ------------------------------------------------------------------------------------------------- a diver
static func sea(y: float) -> Medium:
	var m := Medium.new(); m.wet = true; m.pos = Vector3(0, y, 0); m.pressure = Ocean.pressure(y); m.temp = Ocean.temperature(y)
	return m
static func home_kpa() -> float: return Ocean.pressure(HOME_Y + 1.0 + Defs.CELL)
## A body that lives in the lander: saturated on its gas.
static func body() -> Physiology:
	var b := Physiology.new(); var kpa := home_kpa(); var mix := Starter.mix_for(kpa)
	b.saturate(kpa, mix[1], mix[3]); b.food = 80.0; b.water = 80.0
	return b
## Gear by stage. Every bottle here is one the player can have filled at that point: air as issued, the lander's own gas from its
## bottle station, oxygen from its tank, "deep" what loot.gd puts in deep bottles.
static func gear(kit: String) -> Suit:
	var s := Suit.new(); s.helmet = true; var room := Starter.mix_for(home_kpa())
	match kit:
		"issue": s.gear.tank2 = Suit.filled("bottle_small", room, 20000.0)
		"shelf": s.gear.tank = Suit.filled("bottle_small", room, 20000.0); s.gear.tank2 = Suit.filled("bottle_small", room, 20000.0); s.gear.feet = {"id": "fins", "count": 1}
		"loop":
			s.gear.tank = Suit.filled("bottle_small", room, 20000.0); s.gear.tank2 = Suit.filled("bottle_small", [1.0], 20000.0)
			s.gear.breather = {"id": "rebreather", "count": 1}; s.gear.feet = {"id": "fins", "count": 1}
		"deep", "warm":                                   # on what cave divers staged on the shelf
			s.gear.tank = Suit.filled("bottle_small", load("res://world/pois/loot.gd").mix_for(45.0, true), 10000.0); s.gear.tank2 = Suit.filled("bottle_small", [1.0], 20000.0)
			s.gear.breather = {"id": "rebreather", "count": 1}; s.gear.feet = {"id": "fins", "count": 1}
			if kit == "warm": s.gear.body = {"id": "suit_thermal", "count": 1}
	return s

## Points a diver passes going straight from a to b, 3 m over the ground, never above the line of a and b by choice.
static func path(a: Vector3, b: Vector3, step := 5.0) -> PackedVector3Array:
	var out := PackedVector3Array(); var n := maxi(1, ceili(flat(a, b) / step))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if i < n: p.y = minf(-3.0, maxf(p.y, WorldGen.height(p.x, p.z) + 3.0))
		out.append(p)
	return out

## Swims `way` out, works there, and swims back, climbing no faster than the body allows. The real Suit and Physiology breathe all of it.
## Returns {out_s, total_s, stop_s (waiting below a ceiling), left (minutes of gas left at the lander's depth), low (least minutes of gas
## at the depth of that moment), narc, cns, o2 (highest kPa), cold (lowest K), health, dead, cause}.
static func trip(kit: String, way: PackedVector3Array, work_s := 60.0, scooter := false) -> Dictionary:
	var b := body(); var s := gear(kit)
	var r := {"out_s": 0.0, "total_s": 0.0, "stop_s": 0.0, "left": 0.0, "low": INF, "narc": 0.0, "cns": 0.0, "o2": 0.0, "n2": 0.0, "hpns": 0.0, "cold": 400.0, "health": 100.0, "dead": false, "cause": ""}
	var effort := 0.14 if scooter else CRUISE
	var back := way.duplicate(); back.reverse()
	for leg in 3:
		if leg == 1: _breathe(b, s, way[way.size() - 1].y, work_s, 0.4, r); continue
		var pts := way if leg == 0 else back
		for i in range(1, pts.size()):
			var speed: float = PlayerS.SWIM * (2.0 if scooter else 1.0) * b.speed_factor() * s.speed_factor()
			var d := pts[i - 1].distance_to(pts[i]); var y := pts[i].y
			var ceil_y := -b.ceiling_depth() - 1.0
			if leg == 2 and y > ceil_y and ceil_y < HOME_Y: y = ceil_y              # stay under the ceiling while swimming home
			_breathe(b, s, y, d / maxf(speed, 0.2), effort, r)
			if b.dead: break
		if leg == 0: r.out_s = r.total_s
		if b.dead: break
	while not b.dead and b.ceiling_depth() > -HOME_Y - 3.0 and r.stop_s < 7200.0:
		_breathe(b, s, minf(HOME_Y, -b.ceiling_depth() - 1.0), 10.0, 0.05, r); r.stop_s += 10.0
	var home := sea(HOME_Y)
	r.left = s.minutes_at(home.pressure, 50.0) + (s.spare_minutes(home) if not s.has_rebreather() else 0.0)
	r.health = b.health; r.dead = b.dead; r.cause = b.cause
	return r

## Out of a boat's lock and back into it: the lock floods to sea pressure, the diver swims `way`, works, swims back, and the lock
## brings him up along his ceiling to the cabin's pressure, still in his wet suit. Then he sits in the warm cabin until 1 atm is safe.
## opts: scooter, slow (share of the normal speed), lost (s of extra swimming about the last cold stretch), cabin (kPa), cold (no warm
## water anywhere). r.wet_s: time in the water; r.lock_s: held in the lock; r.stop_s: the rest, spent aboard; r.cold covers it all.
static func from_boat(kit: String, way: PackedVector3Array, work_s: float, opts := {}) -> Dictionary:
	var b := body(); var s := gear(kit); var scooter: bool = opts.get("scooter", false); var cabin: float = opts.get("cabin", home_kpa()); var cold: bool = opts.get("cold", false)
	b.saturate(cabin, Starter.mix_for(cabin)[1], Starter.mix_for(cabin)[3])
	var r := {"out_s": 0.0, "total_s": 0.0, "stop_s": 0.0, "lock_s": 0.0, "left": 0.0, "low": INF, "narc": 0.0, "cns": 0.0, "o2": 0.0, "n2": 0.0, "hpns": 0.0, "cold": 400.0, "health": 100.0, "dead": false, "cause": ""}
	var back := way.duplicate(); back.reverse(); _breathe(b, s, way[0].y, 20.0, 0.1, r)
	for leg: PackedVector3Array in [way, back]:
		for i in range(1, leg.size()):
			var n := maxi(1, ceili(leg[i - 1].distance_to(leg[i]) / 3.0))
			for k in n:
				var p := leg[i - 1].lerp(leg[i], (k + 0.5) / n)
				_breathe(b, s, p.y, leg[i - 1].distance_to(leg[i]) / n / maxf(PlayerS.SWIM * (2.0 if scooter else 1.0) * float(opts.get("slow", 1.0)) * b.speed_factor() * s.speed_factor(), 0.2), 0.14 if scooter else CRUISE, r, 0.0 if cold else _warm(p))
		if leg == way:
			r.out_s = r.total_s; _breathe(b, s, way[0].y, float(opts.get("lost", 0.0)), CRUISE, r)
			_breathe(b, s, way[way.size() - 1].y, work_s, 0.4, r, 0.0 if cold else _warm(way[way.size() - 1]))
	r.wet_s = r.total_s; r.back = b.core_temp
	var kpa := Ocean.pressure(way[0].y)
	while not b.dead and b.ceiling_kpa() * Physiology.EASE > cabin and r.lock_s < 7200.0:
		kpa = minf(kpa, b.ceiling_kpa() * Physiology.EASE + 1.5); _breathe(b, s, -(kpa - Defs.ATM) / Defs.RHO_G, 2.0, 0.05, r, 0.0, Ocean.temperature(way[0].y), _lock_air(cabin, kpa, Ocean.temperature(way[0].y))); r.lock_s += 2.0
	s.gear.body = {"id": "suit_thermal", "count": 1}                          # a heated cabin: only the pressure still matters
	r.health = b.health; r.dead = b.dead; r.cause = b.cause
	r.stop_s = clear_time(b, cabin); r.left = s.minutes_at(home_kpa(), 50.0); r.bends = b.bends
	return r
## The air a diver's head is in while the lock drains, or null while the water still stands above it: gas from the cabin, squeezed.
static func _lock_air(cabin: float, kpa: float, temp: float) -> Compartment:
	if 1.0 - cabin / kpa > EYE / Defs.CELL: return null
	var c := Compartment.new(); c.volume = Defs.CELL_VOL; c.temp = temp; c.mix = GasMix.at_pressure(Starter.mix_for(cabin), kpa, c.volume, temp); return c
const EYE := 1.6
static func _warm(p: Vector3) -> float: return SimWorld.warmth(p)
## Seconds in a cabin on its own gas, its pressure let down as the blood allows, until one atmosphere is safe.
static func clear_time(b: Physiology, cabin: float) -> float:
	var mix := Starter.mix_for(cabin); var kpa := cabin; var t := 0.0; var m := Medium.new(); m.wet = false; m.temp = 293.0
	while not b.dead and b.ceiling_kpa() > Defs.ATM and t < 14400.0:
		kpa = maxf(Defs.ATM, minf(kpa, b.ceiling_kpa() * Physiology.EASE)); m.pressure = kpa; b.water = 80.0; b.food = 80.0
		b.step(2.0, {"source": "tank", "o2": maxf(kpa * mix[0], 21.0), "n2": kpa * mix[1], "he": kpa * mix[3], "co2": 0.0, "h2": 0.0, "pressure": kpa}, m, 0.1, 0.4); t += 2.0
	return t

static func _breathe(b: Physiology, s: Suit, y: float, seconds: float, effort: float, r: Dictionary, warm := 0.0, temp := 0.0, air: Compartment = null) -> void:
	var m := sea(y); var left := seconds
	if temp > 0.0: m.temp = temp
	if air: m.comp = air; m.wet = false
	m.temp = lerpf(m.temp, SimWorld.WARM, warm)
	while left > 0.0 and not b.dead:
		var dt := minf(left, 1.0); left -= dt
		if not s.has_rebreather() and s.bottle_kpa(s.active_tank) < m.pressure + 30.0: s.switch_tank()
		var br := s.breath(m)
		b.step(dt, br, m, effort, s.insulation()); s.consume(dt, b.breathing_lpm(), m)
		r.total_s += dt; r.narc = maxf(r.narc, b.narcosis); r.cns = maxf(r.cns, b.cns); r.o2 = maxf(r.o2, br.o2); r.n2 = maxf(r.n2, br.n2)
		r.hpns = maxf(r.hpns, b.hpns); r.cold = minf(r.cold, b.core_temp)
	b.water = maxf(b.water, 25.0); b.food = maxf(b.food, 25.0)                 # bottles and rations are carried
	var gas := s.minutes_at(m.pressure)
	if not s.has_rebreather(): gas += s.spare_minutes(m)
	r.low = minf(r.low, gas)

# ------------------------------------------------------------------------------------------------- caves
## Can a diver get from a cave's mouth to `goal`? Best first on a 0.4 m grid through water 0.45 m clear
## of rock (tests/test_caves.gd does the same at 0.6 m, which is too coarse for the squeezes of some worlds).
static func reaches(c: Dictionary, goal: Vector3) -> bool:
	const G := 0.4
	var o: Vector3 = c.pos; var want := Vector3i(((goal - o) / G).round()); var seen := {}; var heap := {}; var best := 1 << 30
	for x in range(-9, 10): for y in range(-9, 4): for z in range(-9, 10):
		var q := Vector3i(x, y, z)
		if WorldGen.cave_void(o + Vector3(q) * G) < -0.45: seen[q] = true; var d := int(Vector3(q - want).length()); (heap.get_or_add(d, []) as Array).append(q); best = mini(best, d)
	var n := 0
	while not heap.is_empty() and n < 200000:
		while not heap.has(best): best += 1
		var l: Array = heap[best]; var at: Vector3i = l.pop_back(); n += 1
		if l.is_empty(): heap.erase(best)
		if best <= 4: return true
		for e: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
			var q := at + e
			if seen.has(q): continue
			seen[q] = true; var p := o + Vector3(q) * G
			if WorldGen.cave_void(p) > -0.45:
				var y := p.y - WorldGen.height(p.x, p.z)
				if y < 0.45 or y > 6.0 or (p.distance_to(o) > 15.0 and p.distance_to(goal) > 15.0): continue
			var d := int(Vector3(q - want).length()); (heap.get_or_add(d, []) as Array).append(q); best = mini(best, d)
	return false

# ------------------------------------------------------------------------------------------------- numbers
static func pct(list: Array, q: float) -> float:
	if list.is_empty(): return 0.0
	var l := list.duplicate(); l.sort()
	return float(l[clampi(int(q * (l.size() - 1) + 0.5), 0, l.size() - 1)])
