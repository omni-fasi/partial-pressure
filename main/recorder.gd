extends Node
## Remembers what the big windows show but nobody else keeps: where you have been (chart), your own markers, the last twenty minutes of
## every power circuit and a few numbers about the run. Saved with the game under "recorder". Started by Settings.apply().
const N := 240                            ## explored mask: N x N cells
const CELL := 10.0                        ## m
const REACH := 46.0                       ## m a diver sees and hears around him
const REACH_SUB := 110.0
const SAMPLE := 3.0                       ## s between two power samples
const KEEP := 400                         ## samples, 20 minutes

static var it: Node

signal explored_changed()
var explored := PackedByteArray()
var markers: Array[Dictionary] = []       ## {name, x, z, kind 0..3}
var power := {}                           ## structure uid -> PackedFloat32Array, three per sample: made W, wanted W, charge 0..1 (-1 = no battery)
var log: Array = []                       ## [Sim.time, text, level] of the last warnings, oldest first
var deaths := 0
var deepest := 0
var built := 0
var _t := 0.0
var _st := 0.0
var _said := {}                           ## warning id -> level, those showing now
var _swept := {}                          ## sonar uid -> range already revealed

func _init() -> void: explored.resize(N * N)
func _enter_tree() -> void: it = self
func _exit_tree() -> void: if it == self: it = null
func _ready() -> void:
	Events.game_started.connect(_on_started)
	Events.game_saving.connect(func(d: Dictionary) -> void: d["recorder"] = to_data())
	Events.game_loading.connect(func(d: Dictionary) -> void: from_data(d.get("recorder", {})))
	Events.player_died.connect(func(_c: String) -> void: deaths += 1)
	Events.depth_record.connect(func(m: int) -> void: deepest = maxi(deepest, m))
	Events.built.connect(func(_k: String, _i: String, _s: Structure) -> void: built += 1)
	Sim.stepped.connect(_on_step)

func _on_started(is_new: bool) -> void:
	if is_new: from_data({})
func reset() -> void: from_data({})

func to_data() -> Dictionary:
	return {"explored": explored.duplicate(), "markers": markers.duplicate(true), "power": power.duplicate(true), "deaths": deaths, "deepest": deepest, "built": built, "log": log.duplicate(true)}
func from_data(d: Dictionary) -> void:
	var e: Variant = d.get("explored")
	if e is PackedByteArray and e.size() == N * N: explored = e.duplicate()
	else: explored.resize(N * N); explored.fill(0)
	markers.assign((d.get("markers", []) as Array).duplicate(true)); power = (d.get("power", {}) as Dictionary).duplicate(true)
	deaths = d.get("deaths", 0); deepest = d.get("deepest", 0); built = d.get("built", 0); log = (d.get("log", []) as Array).duplicate(true); _said.clear(); _swept.clear(); _t = 0.0; _st = 0.0
	explored_changed.emit()

func _on_step(dt: float) -> void:
	if Game.state == Game.State.MENU: return
	_t -= dt; _st -= dt
	if _t <= 0.0: _t = 1.0; _look_around(); _listen()
	if _st <= 0.0: _st = SAMPLE; _sample_power()

# ------------------------------------------------------------------------------------------------- where you have been
func _look_around() -> void:
	var p := Game.player
	if p and is_instance_valid(p) and p.is_inside_tree(): reveal(p.global_position, REACH_SUB if p.get("aboard") != null else REACH)
	for s: Structure in Sim.structures.values():
		for d: Device in s.devices.values():
			if not d.def_id in ["sonar_station", "sonar_mast"] or not d.active: continue
			var r := float(d.call("range_m")) if d.has_method("range_m") else 0.0
			if s.kind == "base" and float(_swept.get(d.uid, 0.0)) >= r: continue
			_swept[d.uid] = r; reveal(d.world_pos(), r)

func reveal(at: Vector3, radius: float) -> void:
	var cx := (at.x - WorldGen.X_MIN) / CELL; var cz := (at.z - WorldGen.Z_MIN) / CELL; var r := radius / CELL
	var any := false
	for z in range(maxi(0, floori(cz - r)), mini(N - 1, ceili(cz + r)) + 1):
		var dz := z + 0.5 - cz; var w := r * r - dz * dz
		if w <= 0.0: continue
		w = sqrt(w)
		for x in range(maxi(0, ceili(cx - w - 0.5)), mini(N - 1, floori(cx + w - 0.5)) + 1):
			if explored[z * N + x] == 0: explored[z * N + x] = 255; any = true
	if any: explored_changed.emit()

## Keeps the warnings the diver was given, so the death screen can show how it came to that.
func _listen() -> void:
	var p := Game.player
	var body: Physiology = p.get("physio") as Physiology if p and is_instance_valid(p) else null
	if body == null or p.get("dead") == true: return
	var now := {}
	for w: Dictionary in body.warnings():
		now[w.id] = maxi(int(w.level), int(now.get(w.id, 0)))
		if int(w.level) > int(_said.get(w.id, 0)): log.append([Sim.time, w.text, w.level])
	_said = now
	if log.size() > 40: log = log.slice(log.size() - 40)

func is_explored(x: float, z: float) -> bool:
	var i := Vector2i(floori((x - WorldGen.X_MIN) / CELL), floori((z - WorldGen.Z_MIN) / CELL))
	return i.x >= 0 and i.y >= 0 and i.x < N and i.y < N and explored[i.y * N + i.x] > 0
func explored_share() -> float: return 1.0 - explored.count(0) / float(N * N)

# ------------------------------------------------------------------------------------------------- power history
func _sample_power() -> void:
	for s: Structure in Sim.structures.values():
		var made := 0.0; var wanted := 0.0; var stored := 0.0; var cap := 0.0; var any := false
		for n in s.nets:
			if n.type != Defs.NET_POWER or n.ports.size() < 2: continue
			made += n.supply; wanted += n.demand; stored += n.stored; cap += n.stored_max; any = true
		if not any: continue
		var h: PackedFloat32Array = power.get(s.uid, PackedFloat32Array())
		h.append(made); h.append(wanted); h.append(stored / cap if cap > 0.0 else -1.0)
		if h.size() > KEEP * 3: h = h.slice(h.size() - KEEP * 3)
		power[s.uid] = h
	for uid: int in power.keys():
		if not Sim.structures.has(uid): power.erase(uid)
