extends Node3D
## What goes by between the places (docs/ROUND4.md 4F): a crate drifting on the tide, a night bloom, and the whale on its road
## along the slope edge. When and where comes from the seed and the day alone; the only thing kept is what has been caught and said.
##   list() -> Array[{id, kind, name, pos, found, radius}]     what is about now
const Drifter := preload("res://world/encounters/drifter.gd")
const Bloom := preload("res://world/encounters/bloom.gd")
const Loot := preload("res://world/pois/loot.gd")
const DAY := Defs.DAY_LENGTH
const DRIFT_LIFE := 480.0                  ## s a drifter is about
const NIGHT := Vector2(0.45, 0.89)         ## share of a day that is dark (Game.day_phase 0.78 to 0.22)
const WHALE_SPEED := 2.4
const WHALE_REACH := 260.0                 ## m either side of the lander's meridian that its road is followed
const CALLS := [120.0, 75.0, 35.0]         ## s before it sets out: heard before seen
const SEEN_BY_WHALE := 700.0               ## m: it only swims where somebody could meet it

var caught := {}                           ## day -> true: that day's crate is opened
var said := {}                             ## "whale", "bloom": noted once
var drifter: StaticBody3D
var bloom: Node3D
var whale: Node3D
var _calls := {}                           ## whale calls already made: "day/i"
var _t := 0.0
var _road := {}
var _cache := {}                           ## the day's plans: working one out walks the seabed, so once is enough

# ---- the schedule: nothing here but the seed and the day --------------------------------------------------------------------
static func _rng(seed_: int, what: String, day: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = hash("%d/%s/%d" % [seed_, what, day])
	return r

## One a game day: {t0, t1, c (closest to the lander), dir, speed, depth, tape}. {} when no line of water is clear.
static func drifter_plan(seed_: int, day: int) -> Dictionary:
	var r := _rng(seed_, "drifter", day)
	var t0 := (day - 1) * DAY + r.randf_range(0.2, 0.62) * DAY
	var tape := r.randf() < 0.5
	for i in 60:
		var a := r.randf() * TAU; var off := r.randf_range(35.0, 125.0); var depth := r.randf_range(8.0, 20.0); var speed := r.randf_range(0.2, 0.5)
		var c := Vector3(cos(a) * off, -depth, sin(a) * off)
		var dir := Vector3(-sin(a), 0, cos(a)) * (1.0 if r.randf() < 0.5 else -1.0)
		var clear := true
		for j in 121:                                              # every four seconds of its way: a rock is small
			var p := c + dir * speed * (j / 120.0 - 0.5) * DRIFT_LIFE
			if WorldGen.height(p.x, p.z) > p.y - 2.0: clear = false; break
		if clear: return {"t0": t0, "t1": t0 + DRIFT_LIFE, "c": c, "dir": dir, "speed": speed, "depth": depth, "tape": tape}
	return {}
static func drifter_at(plan: Dictionary, t: float) -> Vector3:
	return (plan.c as Vector3) + (plan.dir as Vector3) * float(plan.speed) * (t - float(plan.t0) - DRIFT_LIFE * 0.5) + Vector3(0, sin(t * 0.5) * 0.25, 0)

## Every second night: {t0, t1, center, yaw, length, seed}, else {}.
static func bloom_plan(seed_: int, day: int) -> Dictionary:
	if day < 1 or (day + absi(hash("%d/bloom" % seed_))) % 2 != 0: return {}
	var r := _rng(seed_, "bloom", day)
	var x := 0.0; var z := 0.0; var y := 0.0
	for i in 40:                                               # over water with room for it
		var a := r.randf() * TAU; var off := r.randf_range(30.0, 115.0)
		x = cos(a) * off; z = sin(a) * off
		var ground := WorldGen.height(x, z)
		y = clampf(ground + r.randf_range(5.0, 10.0), -40.0, -6.0)
		if ground < y - 3.0: break
	return {"t0": (day - 1 + NIGHT.x) * DAY, "t1": (day - 1 + NIGHT.y) * DAY, "center": Vector3(x, y, z), "yaw": r.randf() * TAU, "length": r.randf_range(80.0, 150.0), "seed": r.randi()}

## Days the whale passes: the first is day 1 or 2, then every second or third.
static func whale_day(seed_: int, day: int) -> bool:
	var r := _rng(seed_, "whale", 0); var d := r.randi_range(1, 2)
	while d < day: d += r.randi_range(2, 3)
	return d == day
## Its road, the same every time in one world: {from, dir, length, depth}. Along the contour, over water deep enough for it.
static func whale_road(seed_: int) -> Dictionary:
	var r := _rng(seed_, "road", 0); var depth := r.randf_range(45.0, 68.0); var way := 1.0 if r.randf() < 0.5 else -1.0
	var z := -450.0
	while z < WorldGen.Z_MAX - 100.0:
		var deep := true; var x := -WHALE_REACH
		while x <= WHALE_REACH:
			if WorldGen.height(x, z) > -(depth + 9.0): deep = false; break
			x += 20.0
		if deep: break
		z += 10.0
	return {"from": Vector3(-WHALE_REACH * way, -depth, z), "dir": Vector3(way, 0, 0), "length": WHALE_REACH * 2.0, "depth": depth}
## {t0, t1} of the pass on a whale day, else {}.
static func whale_pass(seed_: int, day: int) -> Dictionary:
	if day < 1 or not whale_day(seed_, day): return {}
	var t0 := (day - 1) * DAY + _rng(seed_, "pass", day).randf_range(0.15, 0.8) * DAY
	return {"t0": t0, "t1": t0 + WHALE_REACH * 2.0 / WHALE_SPEED}

# ---- running ----------------------------------------------------------------------------------------------------------------
func _ready() -> void:
	Events.scanned.connect(_on_scanned); Events.game_saving.connect(_save); Events.game_loading.connect(_load)

func start(_is_new: bool) -> void: tick()

func _plan(what: String, day: int) -> Dictionary:
	var key := "%d/%d/%s" % [Game.seed_, day, what]
	if not _cache.has(key): _cache[key] = drifter_plan(Game.seed_, day) if what == "drifter" else bloom_plan(Game.seed_, day)
	return _cache[key]

func _process(dt: float) -> void:
	if drifter: _move_drifter()
	_t -= dt
	if _t <= 0.0: _t = 1.0; tick()
	if bloom: _stir()

## Brings in and sends off whatever the hour calls for. Public for tests.
func tick() -> void:
	var now := Sim.time; var day := Game.day()
	_tick_drifter(now, day); _tick_bloom(now, day); _tick_whale(now, day)

func _tick_drifter(now: float, day: int) -> void:
	var plan := _plan("drifter", day)
	var on: bool = not plan.is_empty() and not caught.has(day) and now >= float(plan.t0) and now < float(plan.t1)
	if drifter and (not on or drifter.day != day): drifter.queue_free(); drifter = null
	if on and drifter == null:
		drifter = Drifter.new(); drifter.owner_sys = self; drifter.day = day; drifter.set_meta(&"plan", plan); add_child(drifter)
		_move_drifter()
func _move_drifter() -> void:
	var p := drifter_at(drifter.get_meta(&"plan"), Sim.time)
	var m := Sim.sample(p)
	drifter.global_position = p
	var dry: bool = not m.wet                                        # somebody built across its way: it goes round out of sight
	drifter.visible = not dry; drifter.collision_layer = 0 if dry else Defs.L_ITEM
	drifter.rotation = Vector3(sin(Sim.time * 0.7) * 0.06, Sim.time * 0.05, cos(Sim.time * 0.53) * 0.06)

## What is in the crate goes to whoever opens it. A survey crate, half the time with a data tape.
func catch_drifter(day: int, by: Node) -> void:
	if caught.has(day) or drifter == null: return
	caught[day] = true
	var plan := _plan("drifter", day)
	var items := Loot.roll("survey", float(plan.depth), hash("%d/crate/%d" % [Game.seed_, day]))
	items.erase("data_tape")
	if bool(plan.tape) and Registry.items.has("data_tape"): items["data_tape"] = 1
	var names := PackedStringArray()
	for id: String in items:
		var v: Variant = items[id]; var n := 1 if v is Dictionary else int(v)
		if by and by.has_method("give"): by.give(id, n, v if v is Dictionary else {})
		names.append("%d %s" % [n, Registry.item_name(id).to_lower()])
	Events.toast.emit("From the crate: %s." % ", ".join(names), "good")
	Sfx.play("pickup", drifter.global_position)
	drifter.queue_free(); drifter = null

func _tick_bloom(now: float, day: int) -> void:
	var plan := _plan("bloom", day)
	var on: bool = not plan.is_empty() and now >= float(plan.t0) and now < float(plan.t1)
	if bloom and not on: bloom.queue_free(); bloom = null
	if on and bloom == null:
		bloom = Bloom.new(); bloom.info = plan; add_child(bloom)
	if bloom: bloom.set_fade(clampf(minf(now - float(plan.t0), float(plan.t1) - now) / 30.0, 0.0, 1.0))
func _stir() -> void:
	var pl: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	if pl and pl.is_inside_tree() and pl.get("aboard") == null: bloom.stir("diver", pl.global_position + Vector3(0, 0.3, 0))
	for s: Structure in Sim.structures.values():
		if s.kind == "sub": bloom.stir(s.uid, s.xform.origin, 1.0)

## The whale is the drover of world/fauna.gd, taken off its random wandering and put on the road.
func _tick_whale(now: float, day: int) -> void:
	var fauna := Game.sys("fauna")
	if fauna == null or not fauna.has_method("spawn"): return
	fauna.rest_threat("drover", 1.0)                                  # no others: this world has one
	if whale and not is_instance_valid(whale): whale = null
	if _road.is_empty() or _road.seed != Game.seed_: _road = whale_road(Game.seed_); _road["seed"] = Game.seed_
	var from: Vector3 = _road.from; var dir: Vector3 = _road.dir
	var eye := _eye()
	for d: int in [day, day + 1]:                                     # tomorrow's can be heard tonight
		var p := whale_pass(Game.seed_, d)
		if p.is_empty(): continue
		for i in CALLS.size():
			var at: float = float(p.t0) - float(CALLS[i]); var key := "%d/%d" % [d, i]
			if now >= at and now < at + 8.0 and not _calls.has(key): _calls[key] = true; _call(from, eye, i)
	var pass_ := whale_pass(Game.seed_, day)
	var on: bool = not pass_.is_empty() and now >= float(pass_.t0) and now < float(pass_.t1)
	if not on:
		if whale: whale.set("leaving", true); whale = null
		return
	var here := from + dir * WHALE_SPEED * (now - float(pass_.t0))
	if whale == null:
		for c: Variant in fauna.get("creatures"):                     # back from a save
			if c.creature_id == "drover" and not c.leaving and (c.global_position as Vector3).distance_to(here) < 120.0: whale = c
		if whale == null and eye.distance_to(here) < SEEN_BY_WHALE: whale = fauna.spawn("drover", here)
		if whale == null: return
		whale.set("fwd", dir); whale.set("want_dir", dir)
	var at := whale.global_position + dir * 20.0
	var y := -float(_road.depth)
	for s: Structure in Sim.structures.values():                      # over a base on its road, not through it
		if s.cell_comp.is_empty(): continue
		var b: Vector4 = fauna.hull_ball(s)
		if Vector2(b.x - at.x, b.z - at.z).length() < b.w + 34.0 and b.y + b.w + 7.0 > y and b.y - b.w - 7.0 < y: y = minf(b.y + b.w + 7.0, -7.0)
	whale.set("_line", dir); whale.set("_height", y - WorldGen.height(at.x, at.z))
	whale.set("_age", minf(float(whale.get("_age")), 60.0))           # it does not tire of the road while on it
func _call(from: Vector3, eye: Vector3, i: int) -> void:
	var to := from - eye
	if to.length() < 1200.0: Sfx.play("whale", eye + to.limit_length(24.0), [-14.0, -10.0, -6.0][i])

func _eye() -> Vector3:
	var p: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	if p and p.is_inside_tree(): return p.global_position
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam else Vector3.ZERO

# ---- noted ------------------------------------------------------------------------------------------------------------------
func _on_scanned(id: String) -> void:
	var what: String = {"drover": "whale", "bloom": "bloom"}.get(id, "")
	if what == "" or said.has(what): return
	said[what] = true
	var sites := Game.sys("sites")
	if sites and sites.has_method("read"): sites.read("enc_" + what)
	if what != "whale": return
	var story := Game.sys("story")
	var line := "That is a whale. It takes the same road along the slope every few days. Leave it be and it will leave you be."
	if story and story.has_method("radio_up") and story.radio_up(): Events.radio.emit("Marigold", line)
	else: Events.toast.emit("A whale. It takes the same road along the slope every few days.", "good")

func list() -> Array:
	var out: Array = []
	if drifter: out.append({"id": "drifter", "kind": "drifter", "name": "Drifting crate", "pos": drifter.global_position, "found": true, "radius": 10.0})
	if bloom: out.append({"id": "bloom", "kind": "bloom", "name": "Night bloom", "pos": bloom.position, "found": true, "radius": float(bloom.info.length) * 0.5})
	if whale and is_instance_valid(whale): out.append({"id": "whale", "kind": "whale", "name": "Whale", "pos": whale.global_position, "found": true, "radius": 14.0})
	return out

func _save(data: Dictionary) -> void: data["encounters"] = {"caught": caught.keys(), "said": said.keys()}
func _load(data: Dictionary) -> void:
	var d: Dictionary = data.get("encounters", {})
	caught.clear(); said.clear(); _calls.clear()
	for k: int in d.get("caught", []): caught[k] = true
	for k: String in d.get("said", []): said[k] = true
	if drifter: drifter.queue_free(); drifter = null
	if bloom: bloom.queue_free(); bloom = null
	whale = null
