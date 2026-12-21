extends Node
## The sea's moods: tides, storms on the surface, tremors and the odd belch of gas from a vent.
## Everything here comes from one schedule made from the world seed, so it is the same after loading and can be forecast.
## Nothing arrives unannounced: storms are read off the barometer minutes ahead, a tremor hums before it shakes, a vent
## grumbles before it vents. Difficulty changes how often and how hard, never whether there is a warning.
##   storm_level() -> 0..1    storm_eta() -> s    quake_eta() -> s    tide_text() -> String    tide_table(n) -> String
##   forecast() -> Array[{kind, at, text}]       quake_now(strength)  (tests and the debug console)
const SURGE_DEPTH := 45.0                 ## m: below this the swell is not felt
const STORM_RAMP := 90.0
const STORM_FADE := 120.0
const STORM_WARN := 180.0                 ## s of warning before a storm
const QUAKE_WARN := 25.0
const PLUME_WARN := 30.0
const PLUME_TIME := 45.0
const PLUME_REACH := 32.0                 ## m: rooms with an open floor this close to the vent take gas
const PLUME_RATE := 0.9                   ## mol/s of CO2 into such a room at standard difficulty
const HORIZON := 90                       ## days scheduled ahead

var storms: Array = []                    ## [start s, length s, peak 0..1]
var quakes: Array = []                    ## [at s, strength 0..1]
var plumes: Array = []                    ## [at s, vent index]
var _done := {}                           ## "s3:warn" -> true: what was already announced or done, saved
var _tick := 0.0
var _env_storm := -1.0
var _murk := 0.0
var _plume_on: Array = []                 ## [vent pos, seconds left]
var _surge_t := 0.0
var _heard := -1.0                       ## storm level last handed to the ambience

func _ready() -> void:
	Events.game_saving.connect(func(d: Dictionary) -> void: d["hazards"] = {"done": _done.duplicate()})
	Events.game_loading.connect(func(d: Dictionary) -> void: _done = (d.get("hazards", {}) as Dictionary).get("done", {}).duplicate())
	plan()

func start(is_new: bool) -> void:
	if is_new: _done.clear()
	plan(); _env_storm = -1.0

func _scale() -> Dictionary:
	match Game.difficulty:
		"relaxed": return {"often": 0.6, "hard": 0.6, "gas": 0.5}
		"hard": return {"often": 1.4, "hard": 1.25, "gas": 1.5}
	return {"often": 1.0, "hard": 1.0, "gas": 1.0}

## Lays out every storm, tremor and plume for the next three months of game days.
func plan() -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash([Game.seed_, "hazards"]); var k := _scale(); var day := Defs.DAY_LENGTH
	storms.clear(); quakes.clear(); plumes.clear()
	# The first storm is fixed: it is the weather that sends the tender home on the second afternoon.
	var t := day + (0.62 - 0.33) * day
	storms.append([t, 420.0, 0.85])
	while t < HORIZON * day:
		t += day * r.randf_range(1.1, 2.6) / k.often
		storms.append([t, r.randf_range(240.0, 560.0), clampf(r.randf_range(0.35, 1.0), 0.0, 1.0)])
	t = 2.0 * day + (0.45 - 0.33) * day                      # first tremor: third morning, mild
	quakes.append([t, 0.35 * k.hard])
	while t < HORIZON * day:
		t += day * r.randf_range(1.8, 4.2) / k.often
		quakes.append([t, clampf(r.randf_range(0.25, 0.9) * k.hard, 0.1, 1.0)])
	var nv := WorldGen.vents().size()
	t = 3.0 * day
	while nv > 0 and t < HORIZON * day:
		t += day * r.randf_range(1.4, 3.2) / k.gas
		plumes.append([t, r.randi() % nv])

# ---- questions --------------------------------------------------------------------------------------------------------
func storm_level() -> float: return storm_at(Sim.time)
func storm_at(t: float) -> float:
	var best := 0.0
	for s: Array in storms:
		var a: float = s[0]
		if a > t: break
		var e: float = a + s[1]
		if t > e: continue
		var up := smoothstep(0.0, STORM_RAMP, t - a); var down := smoothstep(0.0, STORM_FADE, e - t)
		best = maxf(best, float(s[2]) * minf(up, down))
	return best
## Seconds until the next storm begins, 0 while one blows, INF when none is planned.
func storm_eta() -> float:
	for s: Array in storms:
		if Sim.time < s[0]: return s[0] - Sim.time
		if Sim.time < s[0] + s[1]: return 0.0
	return INF
func quake_eta() -> float:
	for q: Array in quakes: if q[0] > Sim.time: return q[0] - Sim.time
	return INF

## Game clock text for a simulation time, "14:20".
static func clock(t: float) -> String:
	var m := int(fposmod(t / Defs.DAY_LENGTH + 0.33, 1.0) * 1440.0)
	return "%02d:%02d" % [m / 60, m % 60]

## The tide turns every 350 s (just under six hours of game clock): flood, slack, ebb, slack.
func tide_text() -> String:
	var ph := fposmod(Sim.time, 700.0); var s := sin(Sim.time * TAU / 700.0); var left := 350.0 - fposmod(Sim.time, 350.0)
	var way := "Flood" if ph < 350.0 else "Ebb"
	if absf(s) < 0.2: return "Slack water. The %s is beginning." % ("flood" if ph < 175.0 or ph > 525.0 else "ebb")
	return "%s tide, %s. Slack at %s." % [way, "strong" if absf(s) > 0.75 else ("running" if absf(s) > 0.4 else "easing"), clock(Sim.time + left)]
## The next n slack waters as clock times.
func tide_table(n := 4) -> String:
	var out := PackedStringArray(); var t := Sim.time + 350.0 - fposmod(Sim.time, 350.0)
	for i in n: out.append(clock(t + i * 350.0))
	return "Slack water at " + ", ".join(out) + "."

## What is coming in the next game day, soonest first.
func forecast() -> Array:
	var out: Array = []; var until := Sim.time + Defs.DAY_LENGTH
	for s: Array in storms:
		if s[0] + s[1] > Sim.time and s[0] < until: out.append({"kind": "storm", "at": s[0], "text": "%s storm from %s to %s" % [_size(s[2]), clock(s[0]), clock(s[0] + s[1])]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	return out
static func _size(p: float) -> String: return "Severe" if p > 0.8 else ("Strong" if p > 0.55 else "Moderate")

# ---- every frame ------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if Game.state != Game.State.PLAYING: return
	var lvl := storm_level()
	if absf(lvl - _env_storm) > 0.01 and Game.env and Game.env.has_method("set_storm"): _env_storm = lvl; Game.env.set_storm(lvl)
	_surge(lvl, dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.5
	_storm_news(); _quakes(); _plumes(0.5)
	if _murk > 0.0:
		_murk = maxf(0.0, _murk - 0.5 / 70.0)
		if Game.env and Game.env.has_method("set_murk"): Game.env.set_murk(_murk)
	_sound(lvl)

## Swell pushes a swimmer back and forth near the surface, harder the shallower.
func _surge(lvl: float, dt: float) -> void:
	var p := Game.player
	if lvl < 0.05 or p == null or not is_instance_valid(p) or not p.get("swimming") or p.get("dead"): return
	var y := (p as Node3D).global_position.y
	if -y > SURGE_DEPTH: return
	_surge_t += dt
	var f := lvl * pow(1.0 - (-y / SURGE_DEPTH), 2.0) * 2.2
	var dir := Vector3(cos(0.6), 0.0, sin(0.6))                # the swell comes from the open sea, the same way as the tide
	p.set("velocity", (p.get("velocity") as Vector3) + (dir * sin(_surge_t * TAU / 8.0) + Vector3.UP * 0.35 * cos(_surge_t * TAU / 8.0)) * f * dt)

func _storm_news() -> void:
	for i in storms.size():
		var s: Array = storms[i]; var a: float = s[0]
		if a - Sim.time > STORM_WARN + 5.0: break
		if Sim.time > a + s[1] + 5.0: continue
		var key := "s%d" % i
		if Sim.time >= a - STORM_WARN and Sim.time < a and not _done.has(key + ":warn"):
			_done[key + ":warn"] = true
			_say("Barometer on the lander buoy is falling. %s storm in about %d minutes. The swell reaches down to about %d m." % [_size(s[2]), maxi(1, roundi((a - Sim.time) / 60.0)), int(SURGE_DEPTH * s[2])], "warn")
		elif Sim.time >= a and Sim.time < a + s[1] and not _done.has(key + ":on"):
			_done[key + ":on"] = true                                                        # the ambience bed brings the sound in
		elif Sim.time >= a + s[1] and not _done.has(key + ":off"):
			_done[key + ":off"] = true
			if _done.has(key + ":on"): _say("The storm has blown over.", "info")

func _quakes() -> void:
	for i in quakes.size():
		var q: Array = quakes[i]; var at: float = q[0]
		if at - Sim.time > QUAKE_WARN + 5.0: break
		if Sim.time > at + 10.0: _done["q%d:warn" % i] = true; _done["q%d:hit" % i] = true; continue
		if Sim.time >= at - QUAKE_WARN and not _done.has("q%d:warn" % i):
			_done["q%d:warn" % i] = true; Sfx.play("quake", null, -16.0, 0.7); _shake(0.08)
			_say("A low hum comes through the floor. A tremor will follow in about half a minute.", "warn")
		if Sim.time >= at and not _done.has("q%d:hit" % i):
			_done["q%d:hit" % i] = true; quake_now(q[1])

## Shakes the ground now. Panels that already carry most of what they are rated for are hurt more; a sound panel will
## not tear open, but one that was weak or overloaded may.
func quake_now(strength: float) -> int:
	strength = clampf(strength, 0.0, 1.0)
	Sfx.play("quake", null, lerpf(-8.0, 2.0, strength)); _shake(0.35 + 0.65 * strength)
	_murk = maxf(_murk, 0.35 + 0.55 * strength)
	if Game.env and Game.env.has_method("set_murk"): Game.env.set_murk(_murk)
	var sites := Game.sys("sites"); var hurt := 0
	for s: Structure in Sim.structures.values():
		if s.kind == "sub" or (sites and sites.has_method("owns") and sites.owns(s)): continue
		for key: Vector4i in s.panels:
			var p: Panel3 = s.panels[key]
			if not p.seals() or p.ruptured or p.def.get("always_open", false): continue
			var r := p.stress_ratio()
			var dmg := strength * (0.02 + 0.9 * pow(maxf(0.0, r - 0.4), 1.5))
			if dmg < 0.01: continue
			var was := p.hp
			if was >= 0.6: dmg = minf(dmg, was - 0.36)            # a sound plate cracks, it does not burst
			s.damage_panel(key, dmg)
			if was >= 0.6 and p.hp < 0.6: hurt += 1
	_say("Tremor. %s" % ("The hull took it." if hurt == 0 else ("One panel has started to leak." if hurt == 1 else "%d panels have started to leak." % hurt)), "warn" if hurt > 0 else "info")
	return hurt

func _shake(v: float) -> void:
	var p := Game.player
	if p and is_instance_valid(p) and p.has_method("shake"): p.shake(v)

func _plumes(dt: float) -> void:
	var vents := WorldGen.vents()
	for i in plumes.size():
		var e: Array = plumes[i]; var at: float = e[0]
		if at - Sim.time > PLUME_WARN + 5.0: break
		if Sim.time > at + PLUME_TIME or _done.has("p%d:hit" % i) or int(e[1]) >= vents.size(): continue
		var v: Vector3 = vents[e[1]]
		if not _plume_matters(v): _done["p%d:hit" % i] = true; continue
		if not _done.has("p%d:warn" % i):
			_done["p%d:warn" % i] = true; Sfx.play("far_boom", v, -10.0, 0.6)
			_say("The vent field is grumbling. Gas will come up in about half a minute. Keep clear of the chimneys.", "warn")
		if Sim.time >= at: _done["p%d:hit" % i] = true; _plume_on.append([v, PLUME_TIME])
	for j in range(_plume_on.size() - 1, -1, -1):
		var e: Array = _plume_on[j]; e[1] = float(e[1]) - dt
		_vent_gas(e[0], dt)
		if e[1] <= 0.0: _plume_on.remove_at(j)

## A plume nobody is near is not worth a word: it happens unseen.
func _plume_matters(v: Vector3) -> bool:
	if Game.player and is_instance_valid(Game.player) and (Game.player as Node3D).global_position.distance_to(v) < 260.0: return true
	for s: Structure in Sim.structures.values(): if s.kind == "base" and s.xform.origin.distance_to(v) < 120.0: return true
	return false

func _vent_gas(v: Vector3, dt: float) -> void:
	var rate: float = PLUME_RATE * _scale().gas
	Events.gas_vented.emit(v + Vector3.UP * 2.0, rate * 20.0)
	var sites := Game.sys("sites")
	for s: Structure in Sim.structures.values():
		if s.xform.origin.distance_to(v) > 160.0 or (sites and sites.has_method("owns") and sites.owns(s)): continue
		for key: Vector4i in s.panels:
			var p: Panel3 = s.panels[key]
			if key.w != 1 or p.open_area() < 0.3: continue
			if s.to_world(Structure.face_center(key)).distance_to(v) > PLUME_REACH: continue
			var c: Compartment = s.cell_comp.get(Vector3i(key.x, key.y + 1, key.z))
			if c and not c.flooded(): c.mix.add(Defs.Gas.CO2, rate * dt)

## The storm bed of the ambience: Sfx fades it with depth and muffles it indoors.
func _sound(lvl: float) -> void:
	var v := snappedf(lvl, 0.02)
	if v == _heard: return
	_heard = v
	if Sfx.has_method("set_ambience"): Sfx.set_ambience({"storm": v})

func _say(text: String, kind: String) -> void:
	if Game.ui and Game.ui.has_method("toast"): Game.ui.toast(text, kind)
	else: Events.toast.emit(text, kind)
