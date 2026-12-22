extends Node
## Autoload "Sfx". Missing sounds are ignored, so code may call any id from docs/CONTRACT.md at any time.
## Buses (Master > World, Machines, UI, Ambience, Voice) are created here. World and Machines get a low-pass that closes
## when the listener is submerged or helmeted. One-shots come from fixed pools; at most MAX_VOICES sound at once
## (one-shots + attached loops + ambience beds). Streams live in assets/audio, made by tools/make_audio.py.
const DIR := "res://assets/audio/"
const MAX_VOICES := 32
const POOL_3D := 24
const POOL_2D := 6
const MAX_LOOPS := 12
const FAR_LOW := 700.0       ## a muffled source keeps this much treble (Hz)
const OPEN_HZ := 20500.0
const MUFFLE_DB := 14.0      ## level a loop loses when fully muffled (sea <-> room)
## Level staging is done in the files (tools/make_audio.py: UI -20 LUFS, footsteps and tools -18, machines -26 at 1 m, beds -30, alarms -16),
## so the buses add nothing: what the loudness table says is what the player hears. Master keeps the limiter.
const BUS_VOLUME := {"Master": 0.0, "World": 0.0, "Machines": 0.0, "UI": 0.0, "Ambience": 0.0, "Voice": 0.0, "Music": 0.0}
const LOOP_IDS: Array[String] = ["cutter_loop", "weld_loop", "water_rush", "hum_power", "hum_pump", "hum_fan", "hum_turbine", "hum_reactor",
	"electrolysis", "smelter_loop", "bubbles", "thruster", "ambience_shallow", "ambience_deep", "ambience_trench", "ambience_room", "ambience_works", "storm",
	"unbolt", "scooter_loop", "rov_loop", "tape_loop", "mast_loop", "fab_loop", "lift_fill"]
const MACHINE_IDS: Array[String] = ["cutter_loop", "weld_loop", "electrolysis", "smelter_loop", "bubbles", "thruster", "valve", "relay", "water_rush",
	"unbolt", "scooter_loop", "rov_loop", "tape_loop", "mast_loop", "fab_loop", "lift_fill"]
const VOICE_IDS: Array[String] = ["breath_in", "breath_out", "breath_fast", "heartbeat", "hurt", "gasp", "radio_open", "sonar_ping"]
const BED_IDS := {"shallow": "ambience_shallow", "deep": "ambience_deep", "trench": "ambience_trench", "room": "ambience_room", "works": "ambience_works", "storm": "storm"}
## An empty hull is nearly silent. What fills it is what the player built: a hum at each running machine, and "works", the rumble
## of the whole base carried by its steel, which grows with everything that runs and dies with the power.
const BED_DB := {"shallow": 0.0, "deep": 0.0, "trench": 0.0, "room": -8.0, "works": -2.0, "storm": 0.0}
const BIG_IDS: Array[String] = ["whale", "far_boom", "explosion", "quake", "rupture", "creak_big"]
const SMALL_IDS: Array[String] = ["step_metal", "step_sand", "pickup", "drip", "ui_click", "relay", "valve", "swim", "splash", "build", "remove", "craft_done", "scan", "spear"]
## Running machines hum where they stand: device def id -> [loop id, dB, pitch]. A device sounds while it is on, whole and `active`.
const MACHINE_LOOPS := {
	"battery_small": ["hum_power", -4.0, 1.0], "battery_bank": ["hum_power", -2.0, 0.85], "transformer": ["hum_power", -2.0, 0.8],
	"light_wall": ["hum_power", -9.0, 1.6], "light_ceiling": ["hum_power", -9.0, 1.6], "light_flood": ["hum_power", -6.0, 1.4], "sub_lamp": ["hum_power", -9.0, 1.6],
	"console": ["hum_fan", -8.0, 1.0], "sonar_station": ["hum_fan", -7.0, 0.9], "sonar_mast": ["mast_loop", -4.0, 1.0], "research_bench": ["tape_loop", -3.0, 1.0], "wall_monitor": ["hum_fan", -12.0, 1.2],
	"turbine_small": ["hum_turbine", 0.0, 1.2], "turbine_large": ["hum_turbine", 0.0, 0.9], "thermo_vent": ["hum_turbine", -3.0, 1.0],
	"fuel_cell": ["hum_pump", -3.0, 1.2], "reactor": ["hum_reactor", 0.0, 1.0], "electrolyzer": ["electrolysis", 0.0, 1.0],
	"scrubber_lime": ["hum_fan", 0.0, 1.0], "scrubber_amine": ["hum_fan", 0.0, 0.9], "room_vent": ["hum_fan", -4.0, 1.15],
	"gas_pump": ["hum_pump", 0.0, 1.0], "bilge_pump": ["hum_pump", 0.0, 1.1], "desalinator": ["hum_pump", 0.0, 0.9], "bottle_filler": ["hum_pump", -3.0, 1.1],
	"gas_filter": ["hum_pump", -4.0, 1.3], "gas_mixer": ["hum_pump", -4.0, 1.2], "chiller": ["hum_pump", -2.0, 0.9], "heater": ["hum_power", -4.0, 0.7],
	"algae_tank": ["bubbles", -4.0, 1.0], "fabricator": ["fab_loop", 0.0, 1.0], "fabricator_mk2": ["fab_loop", 0.0, 1.15], "galley": ["hum_power", -3.0, 1.1],
	"chem_bench": ["hum_pump", -3.0, 1.35], "smelter": ["smelter_loop", 0.0, 1.0], "auto_miner": ["hum_turbine", 0.0, 1.5], "drill_arm": ["hum_turbine", 0.0, 1.7],
	"sub_keel": ["hum_pump", -2.0, 1.4], "rov_dock": ["hum_power", -5.0, 1.1], "recompression_chamber": ["hum_pump", -4.0, 0.85]}
const MACHINE_ON_M := 35.0        ## machines start to hum inside this distance from the listener ...
const MACHINE_OFF_M := 45.0       ## ... and stop beyond this one
const MACHINE_BUDGET := 8         ## of MAX_LOOPS; the rest is for tools and vehicles
const CREAKS: Array[String] = ["creak_1", "creak_2", "creak_3"]

## Attached loop: fades in on its own (max_db ramps), muffles when its room differs from the listener's.
class Loop extends AudioStreamPlayer3D:
	var fade := 0.0
	var muffle := 0.0
	var muffle_to := 0.0
	var base_unit := 5.0
	var duck_db := 0.0       ## level taken off while the sound has to cross a hull or the sea surface
	func _process(dt: float) -> void:
		if fade < 1.0:
			fade = minf(1.0, fade + dt * 5.0); max_db = lerpf(-50.0, 6.0, fade * fade)
		if not is_equal_approx(muffle, muffle_to): snap(move_toward(muffle, muffle_to, dt * 3.0))
	## Sets the muffling at once (used when the loop starts, and by the ramp above).
	func snap(m: float) -> void:
		muffle = m
		attenuation_filter_cutoff_hz = lerpf(9000.0, 700.0, m)
		unit_size = base_unit * lerpf(1.0, 0.45, m)
		var d := -MUFFLE_DB * m      # a wall takes level as well as treble
		volume_db += d - duck_db; duck_db = d

var _streams := {}              ## id -> Array[AudioStream] (variants)
var _once := {}                 ## id -> Array[AudioStream], non-looping copies of looped ids
var _last_pick := {}
var _pool3: Array[AudioStreamPlayer3D] = []
var _pool2: Array[AudioStreamPlayer] = []
var _t3 := PackedFloat64Array()
var _t2 := PackedFloat64Array()
var _loops: Array[Loop] = []
var _ending: Array[Dictionary] = []   ## {p, start, dur, db}: fade a player out then stop it
var _beds := {}                       ## name -> AudioStreamPlayer
var _bed_w := {}
var _works := 0.0                      ## 0 dead hull .. 1 a base full of running machines
var _amb := {}                        ## overrides from set_ambience()
var _cool := {}
var _alarms := {}
var _mach := {}                       ## Device -> Loop of a running machine
var _mach_tick := 0.0
var _lowpass: Array[AudioEffectLowPassFilter] = []
var _cutoff := OPEN_HZ
var _tick := 0.0
var _loop_tick := 0.0
var _far_in := 45.0
var _quiet_until := 0.0
var _lm: Medium                       ## listener medium (the player's), refreshed by the player each physics tick
var _listener := Vector3.ZERO
var _depth := 0.0
var _helmet := false
var _in_room := false
var _talk: AudioStreamPlayer          ## the radio voice, one line at a time
var _talk_queue: Array[AudioStream] = []
var _music: AudioStreamPlayer
var _music_id := ""
var _music_fade: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new(); p.max_polyphony = 1; add_child(p); _pool3.append(p)
	for i in POOL_2D:
		var q := AudioStreamPlayer.new(); add_child(q); _pool2.append(q)
	_t3.resize(POOL_3D); _t2.resize(POOL_2D)
	for b: String in BED_IDS:
		var bp := AudioStreamPlayer.new(); bp.bus = "Ambience"; bp.volume_db = -80.0; add_child(bp); _beds[b] = bp; _bed_w[b] = 0.0
	_far_in = randf_range(25.0, 60.0)
	_talk = AudioStreamPlayer.new(); _talk.bus = "Voice"; add_child(_talk); _talk.finished.connect(_next_line)
	_music = AudioStreamPlayer.new(); _music.bus = "Music"; add_child(_music); _music.finished.connect(func() -> void: _music_id = "")
	_connect_events()
	_warm()

## Loads every sound in the background, so the first whale or the first metre below 100 m does not stop the picture.
var _warming := PackedStringArray()
func _warm() -> void:
	for f in ResourceLoader.list_directory(DIR):
		if f.get_extension() in ["ogg", "wav"]: _warming.append(DIR + f); ResourceLoader.load_threaded_request(DIR + f)

## Once a frame: takes at most one finished sound in, and holds on to it.
func _warm_step() -> void:
	var path := _warming[_warming.size() - 1]
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
	_warming.remove_at(_warming.size() - 1)
	_held.append(ResourceLoader.load_threaded_get(path))
var _held: Array = []

# ---------------------------------------------------------------- buses and volumes
func _make_buses() -> void:
	for n: String in ["World", "Machines", "UI", "Ambience", "Voice", "Music"]:
		if AudioServer.get_bus_index(n) >= 0: continue
		AudioServer.add_bus(); var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, n); AudioServer.set_bus_send(i, "Master")
	for n: String in BUS_VOLUME: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(n), BUS_VOLUME[n])
	for n: String in ["World", "Machines"]:
		var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = OPEN_HZ; lp.resonance = 0.6
		AudioServer.add_bus_effect(AudioServer.get_bus_index(n), lp); _lowpass.append(lp)
	var m := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(m) == 0:
		var lim: AudioEffect = ClassDB.instantiate("AudioEffectHardLimiter") if ClassDB.can_instantiate("AudioEffectHardLimiter") else AudioEffectLimiter.new()
		if lim.get("ceiling_db") != null: lim.set("ceiling_db", -1.5)
		AudioServer.add_bus_effect(m, lim)

## Linear 0..1 (a settings slider). 0 mutes the bus.
func set_volume(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return
	var l := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(i, l <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(l, 0.001)) + float(BUS_VOLUME.get(bus, 0.0)))

func get_volume(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i < 0 or AudioServer.is_bus_mute(i): return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(i) - float(BUS_VOLUME.get(bus, 0.0))), 0.0, 1.0)

func volumes() -> Dictionary:
	var d := {}
	for n: String in BUS_VOLUME: d[n] = get_volume(n)
	return d

func apply_volumes(d: Dictionary) -> void:
	for n: String in d: set_volume(n, float(d[n]))

func bus_of(id: String) -> String:
	if id.begins_with("ui_"): return "UI"
	if id.begins_with("ambience_") or id == "storm": return "Ambience"
	if id.begins_with("hum_") or id in MACHINE_IDS: return "Machines"
	if id in VOICE_IDS or id.begins_with("alarm_"): return "Voice"
	return "World"

## Treble that survives on World and Machines for this listener (Hz). Under water everything is dull; a helmet closes it further.
func cutoff_for(wet: bool, helmet: bool) -> float:
	if wet: return 1700.0 if helmet else 2600.0
	return 7000.0 if helmet else OPEN_HZ

# ---------------------------------------------------------------- streams
func stream(id: String) -> AudioStream:
	var a := _variants(id)
	return a[0] if a.size() > 0 else null

func variants(id: String) -> int: return _variants(id).size()

func _variants(id: String) -> Array:
	if _streams.has(id): return _streams[id]
	var out: Array = []; var once: Array = []
	for i in 9:
		var nm := id if i == 0 else "%s_v%d" % [id, i + 1]
		var s: AudioStream = null
		for ext in [".ogg", ".wav"]:
			if ResourceLoader.exists(DIR + nm + ext): s = load(DIR + nm + ext); break
		if s == null:
			if i == 0 and out.is_empty(): continue
			break
		if s is AudioStreamOggVorbis:
			s.loop = id in LOOP_IDS
			if s.loop:
				var c := AudioStreamOggVorbis.new(); c.packet_sequence = s.packet_sequence; c.loop = false; once.append(c)   # shares the sound data: duplicate() copied it, 40 ms for a bed
		out.append(s)
	_streams[id] = out; _once[id] = once
	return out

func _pick(id: String, once: bool) -> AudioStream:
	var a: Array = _variants(id)
	if a.is_empty(): return null
	if once and not (_once[id] as Array).is_empty(): a = _once[id]
	var i := 0
	if a.size() > 1:
		i = randi() % a.size()
		if i == int(_last_pick.get(id, -1)): i = (i + 1) % a.size()   # never the same footstep twice
		_last_pick[id] = i
	return a[i]

# ---------------------------------------------------------------- listener
func _now() -> float: return Time.get_ticks_msec() * 0.001

func _refresh_listener() -> void:
	var p: Node3D = Game.player
	_lm = null
	if p == null or not is_instance_valid(p): return
	var cam: Variant = p.get("camera")
	_listener = (cam as Node3D).global_position if cam is Node3D else p.global_position
	var m: Variant = p.get("medium")
	if m is Medium: _lm = m
	var suit: Variant = p.get("suit")
	_helmet = suit != null and bool(suit.get("helmet"))
	_depth = maxf(0.0, -_listener.y)
	_in_room = _lm != null and _lm.structure != null and not _lm.wet

## 0 clear .. 1 fully muffled: sound that has to cross a hull, or the sea surface, is dull.
func muffle_between(src: Medium, lst: Medium) -> float:
	if src == null or lst == null or src.comp == lst.comp: return 0.0
	if src.comp != null and lst.comp != null: return 0.6      # two rooms
	return 1.0                                                # sea <-> room

func _muffle_at(pos: Vector3) -> float:
	if _lm == null or _listener.distance_squared_to(pos) < 1.0: return 0.0
	return muffle_between(Sim.sample(pos), _lm)

func _unit_max(id: String) -> Vector2:
	if id in BIG_IDS: return Vector2(40.0, 600.0)
	if id.begins_with("creak"): return Vector2(12.0, 140.0)
	if id.begins_with("alarm") or id == "sonar_ping": return Vector2(14.0, 160.0)
	if id.begins_with("creature") or id == "breach": return Vector2(9.0, 120.0)
	if id.begins_with("hum_") or id in MACHINE_IDS: return Vector2(2.5, 40.0)    # 1 m is the reference distance: a hum fades inside the room it is in
	if id in SMALL_IDS: return Vector2(3.0, 30.0)
	return Vector2(5.0, 60.0)

# ---------------------------------------------------------------- one-shots
func voices() -> int:
	var n := _loops.size()
	for p in _pool3: if p.playing: n += 1
	for q in _pool2: if q.playing: n += 1
	for b: AudioStreamPlayer in _beds.values(): if b.playing: n += 1
	return n

func _free_slot3() -> int:
	var oldest := -1; var t_old := INF
	for i in POOL_3D:
		if not _pool3[i].playing: return i if voices() < MAX_VOICES else _steal3(i)
		if _t3[i] < t_old: t_old = _t3[i]; oldest = i
	return oldest

func _steal3(free_i: int) -> int:
	# the cap is reached with an idle player available: reuse the oldest busy one instead
	var oldest := free_i; var t_old := INF
	for i in POOL_3D:
		if _pool3[i].playing and _t3[i] < t_old: t_old = _t3[i]; oldest = i
	return oldest

func _free_slot2() -> int:
	var oldest := 0; var t_old := INF
	for i in POOL_2D:
		if not _pool2[i].playing: return i if voices() < MAX_VOICES else oldest
		if _t2[i] < t_old: t_old = _t2[i]; oldest = i
	return oldest

func play(id: String, world_pos: Variant = null, volume_db := 0.0, pitch := 1.0) -> void:
	var s := _pick(id, true)
	if s == null: return
	var bus := bus_of(id)
	var pit := pitch * (1.0 if bus == "UI" or id.begins_with("alarm") else randf_range(0.97, 1.03))
	var is_loop := id in LOOP_IDS
	var p: Node
	var own := world_pos is Vector3 and _lm != null and (world_pos as Vector3).distance_squared_to(_listener) < 0.5   # your own breath: no panning
	if world_pos is Vector3 and bus != "UI" and not own:
		var i := _free_slot3(); var pl := _pool3[i]; _t3[i] = _now()
		pl.stop(); pl.stream = s; pl.bus = bus; pl.global_position = world_pos; pl.pitch_scale = pit
		var um := _unit_max(id); pl.unit_size = um.x; pl.max_distance = um.y; pl.max_db = 6.0
		var m := _muffle_at(world_pos)
		pl.volume_db = volume_db - 7.0 * m
		pl.attenuation_filter_cutoff_hz = lerpf(9000.0, FAR_LOW, m)
		pl.play(); p = pl
	else:
		var i2 := _free_slot2(); var q := _pool2[i2]; _t2[i2] = _now()
		q.stop(); q.stream = s; q.bus = bus; q.volume_db = volume_db; q.pitch_scale = pit; q.play(); p = q
	if is_loop:   # a looped bed asked for once: let it run its length, then fade out instead of clicking off
		var dur := s.get_length() / pit
		_ending.append({"p": p, "s": s, "start": _now() + maxf(0.0, dur - 0.3), "dur": 0.3, "db": volume_db})

## Looping sound that follows a node. Free the returned player (or the node) to stop it; the sound then fades out.
## The caller may drive volume_db and pitch_scale directly.
func attach_loop(id: String, node: Node3D, volume_db := 0.0) -> AudioStreamPlayer3D:
	var s := _pick(id, false)
	if s == null or node == null or not is_instance_valid(node) or _loops.size() >= MAX_LOOPS: return null
	var l := Loop.new(); var um := _unit_max(id)
	l.stream = s; l.bus = bus_of(id); l.volume_db = volume_db; l.unit_size = um.x; l.base_unit = um.x; l.max_distance = um.y
	l.max_db = -50.0; l.attenuation_filter_cutoff_hz = 9000.0; l.max_polyphony = 1
	node.add_child(l)
	l.play(randf() * maxf(0.0, s.get_length() - 0.1))     # never in phase with a neighbour of the same sound
	_loops.append(l)
	l.tree_exiting.connect(_loop_leaving.bind(l))
	l.muffle_to = _muffle_at(l.global_position); l.snap(l.muffle_to)
	return l

func _loop_leaving(l: Loop) -> void:
	_loops.erase(l)
	if not is_inside_tree() or not l.playing or l.volume_db < -45.0: return
	var i := _free_slot3(); var g := _pool3[i]; _t3[i] = _now()
	g.stop(); g.stream = l.stream; g.bus = l.bus; g.global_position = l.global_position; g.pitch_scale = l.pitch_scale
	g.unit_size = l.unit_size; g.max_distance = l.max_distance; g.volume_db = l.volume_db; g.max_db = 6.0
	g.attenuation_filter_cutoff_hz = l.attenuation_filter_cutoff_hz
	g.play(l.get_playback_position()); _ending.append({"p": g, "s": l.stream, "start": _now(), "dur": 0.25, "db": l.volume_db})

# ---------------------------------------------------------------- ambience beds
## Pure: how much of each bed plays. depth in metres, room = listener in a dry compartment.
func bed_weights(depth: float, room: bool, biome := "", storm := 0.0) -> Dictionary:
	var shallow := 1.0 - smoothstep(25.0, 110.0, depth)
	var deep := smoothstep(30.0, 140.0, depth) * (1.0 - smoothstep(300.0, 520.0, depth))
	var trench := smoothstep(300.0, 560.0, depth)
	if biome == "wall" or biome == "trench": trench = maxf(trench, 0.55); deep *= 0.6
	elif biome == "vents": deep = minf(1.0, deep + 0.2)
	var w := {"shallow": shallow, "deep": deep, "trench": trench, "room": 0.0, "works": 0.0,
		"storm": storm * (1.0 - smoothstep(0.0, 120.0, depth))}
	if room:
		for k in ["shallow", "deep", "trench"]: w[k] = w[k] * 0.3
		w["room"] = 1.0; w["storm"] = w["storm"] * 0.35
	return w

## Overrides for the automatic ambience: depth (m), room (bool), biome (String), storm (0..1). An empty dictionary returns to automatic.
func set_ambience(params: Dictionary) -> void:
	if params.is_empty(): _amb.clear()
	else: _amb.merge(params, true)

func _update_beds(dt: float) -> void:
	var depth: float = _amb.get("depth", _depth)
	var room: bool = _amb.get("room", _in_room)
	var w := bed_weights(depth, room, str(_amb.get("biome", "")), float(_amb.get("storm", 0.0)))
	if room: w["works"] = float(_amb.get("works", _works))
	for b: String in _beds:
		var cur: float = _bed_w[b]; var tgt: float = w[b]
		cur = move_toward(cur, tgt, dt * 0.35)                  # about three seconds to cross-fade
		_bed_w[b] = cur
		var p: AudioStreamPlayer = _beds[b]
		if cur < 0.003:
			if p.playing: p.stop()
			continue
		if not p.playing:
			var s := _pick(BED_IDS[b], false)
			if s == null: continue
			p.stream = s; p.play(randf() * maxf(0.0, s.get_length() - 0.1))
		p.volume_db = float(BED_DB[b]) + linear_to_db(cur)
		if b == "works": p.pitch_scale = lerpf(1.12, 0.9, cur)      # a big base sounds lower than one pump

# ---------------------------------------------------------------- frame
func _process(dt: float) -> void:
	var now := _now()
	if not _warming.is_empty(): _warm_step()
	_tick += dt
	if _tick >= 0.1:
		_tick = 0.0; _refresh_listener()
	var target := cutoff_for(_lm != null and _lm.wet, _helmet) if _lm != null else OPEN_HZ
	if absf(target - _cutoff) > 1.0:
		_cutoff = exp(lerpf(log(_cutoff), log(target), 1.0 - exp(-dt * 5.0)))
		for lp in _lowpass: lp.cutoff_hz = _cutoff
	_update_beds(dt)
	var i := _ending.size() - 1
	while i >= 0:
		var e: Dictionary = _ending[i]; var p: Object = e["p"]
		if not is_instance_valid(p) or not p.playing or p.stream != e["s"]: _ending.remove_at(i)   # finished, or the slot was reused
		elif now >= float(e["start"]):
			var k := (now - float(e["start"])) / float(e["dur"])
			if k >= 1.0: p.stop(); _ending.remove_at(i)
			else: p.volume_db = float(e["db"]) + linear_to_db(maxf(0.001, 1.0 - k))
		i -= 1
	_loop_tick += dt
	if _loop_tick >= 0.35:
		_loop_tick = 0.0
		for l in _loops: l.muffle_to = _muffle_at(l.global_position)
	_mach_tick += dt
	if _mach_tick >= 0.5: _mach_tick = 0.0; _update_machines()
	_far_in -= dt
	if _far_in <= 0.0: _far_sound()
	for id: String in _alarms:
		var a: Dictionary = _alarms[id]
		if now >= float(a["next"]) and int(a["reps"]) < 4:
			a["reps"] = int(a["reps"]) + 1; a["next"] = now + (4.0 if int(a["level"]) >= 2 else 6.5)
			play("alarm_danger" if int(a["level"]) >= 2 else "alarm_caution")

# ---------------------------------------------------------------- machine hum
## How much machinery is running in a structure, 0..1. Lamps hardly count, a smelter or a reactor counts a lot.
static func works_level(s: Structure) -> float:
	if s == null: return 0.0
	var load_ := 0.0
	for d: Device in s.devices.values():
		if not MACHINE_LOOPS.has(d.def_id) or not d.on or not d.active or d.hp <= 0.0 or d.def_id.begins_with("light"): continue
		load_ += 0.6 + minf(float(d.def.get("watts", 0.0)), 5000.0) / 1500.0
	return 1.0 - exp(-load_ / 9.0)

## Nearest running machines get an attached loop under their device node; it leaves with the node. Walls and the hull muffle it
## through the same path as every other loop (muffle_between), distance silences it (max_distance of the machine class).
func _update_machines() -> void:
	var want := {}
	_works = works_level(_lm.structure) if _in_room and _lm != null else 0.0
	if _lm != null:
		var near: Array = []
		for s: Structure in Sim.structures.values():
			for d: Device in s.devices.values():
				if not MACHINE_LOOPS.has(d.def_id) or not d.on or not d.active or d.hp <= 0.0: continue
				var dist := _listener.distance_to(s.to_world(d.xform.origin))
				if dist < (MACHINE_OFF_M if _mach.has(d) else MACHINE_ON_M): near.append([dist, d])
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for e: Array in near.slice(0, MACHINE_BUDGET): want[e[1]] = true
	for d: Device in _mach.keys():
		if not want.has(d) or not is_instance_valid(_mach[d]):
			if is_instance_valid(_mach[d]): (_mach[d] as Node).queue_free()
			_mach.erase(d)
	for d: Device in want:
		if _mach.has(d) or _loops.size() >= MAX_LOOPS: continue
		var body: Node3D = d.structure.body if d.structure != null else null
		var node: Node3D = body.call("device_node", d.uid) if body != null and body.has_method("device_node") else null
		if node == null or not node.is_inside_tree(): continue
		var spec: Array = MACHINE_LOOPS[d.def_id]
		var l := attach_loop(spec[0], node, spec[1])
		if l == null: continue
		l.pitch_scale = spec[2]; l.position = _device_centre(d.def)
		l.muffle_to = _muffle_at(l.global_position); l.snap(l.muffle_to)
		_mach[d] = l

## Middle of a device in its own space (the hum comes from the body, not from its floor mark).
func _device_centre(def: Dictionary) -> Vector3:
	var sz: Vector3 = def.get("size", Vector3.ONE)
	match def.get("mount", "floor"):
		"wall": return Vector3(0.0, 0.0, sz.z * 0.5)
		"ceiling": return Vector3(0.0, -sz.y * 0.5, 0.0)
	return Vector3(0.0, sz.y * 0.5, 0.0)

## Something large and far away, now and then, below the first few metres: the sea is not empty.
func _far_sound() -> void:
	_far_in = randf_range(35.0, 95.0) * (1.0 - 0.5 * smoothstep(60.0, 400.0, _depth))
	if _depth < 25.0 or _lm == null: return
	var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.2), randf_range(-1.0, 1.0)).normalized()
	var pos := _listener + dir * randf_range(60.0, 160.0)
	var r := randf()
	if r < 0.4 and _depth > 40.0: play("whale", pos, randf_range(-8.0, -2.0))
	elif r < 0.85: play("creak_big", pos, randf_range(-16.0, -8.0), randf_range(0.8, 1.1))
	elif _depth > 120.0: play("far_boom", pos, randf_range(-14.0, -8.0))

# ---------------------------------------------------------------- automatic hooks
func _cooled(key: String, secs: float) -> bool:
	var t := _now()
	if t < float(_cool.get(key, 0.0)): return false
	_cool[key] = t + secs
	return true

func _connect_events() -> void:
	Events.panel_creak.connect(_on_creak)
	Events.panel_breached.connect(_on_breach)
	Events.panel_ruptured.connect(_on_rupture)
	Events.line_burst.connect(_on_line_burst)
	Events.explosion.connect(_on_explosion)
	Events.alarm.connect(_on_alarm)
	Events.built.connect(_on_built)
	Events.removed.connect(_on_removed)
	Events.crafted.connect(_on_crafted)
	Events.docked.connect(_on_docked)
	Events.undocked.connect(_on_undocked)
	Events.radio.connect(_on_radio)
	Events.game_started.connect(_on_session)
	Events.game_loading.connect(_on_loading)

func _panel_pos(s: Structure, key: Vector4i) -> Vector3:
	return s.to_world(Structure.face_center(key)) if s != null else _listener

func _on_creak(s: Structure, key: Vector4i, ratio: float) -> void:
	if not _cooled("creak", 2.2): return
	var id := "creak_big" if ratio >= 1.0 else CREAKS[randi() % CREAKS.size()]
	play(id, _panel_pos(s, key), lerpf(-12.0, 0.0, clampf(ratio, 0.0, 1.0)), randf_range(0.9, 1.1))

func _on_breach(s: Structure, key: Vector4i) -> void:
	if _cooled("breach", 0.3): play("breach", _panel_pos(s, key))

func _on_rupture(s: Structure, key: Vector4i) -> void:
	if not _cooled("rupture", 0.5): return
	var pos := _panel_pos(s, key)
	play("rupture", pos); play("water_rush", pos, -3.0)

func _on_line_burst(s: Structure, line: Line) -> void:
	if not _cooled("burst", 0.5) or line == null: return
	var at := _listener
	if s != null and line.points.size() > 0: at = s.to_world(line.points[line.points.size() / 2])
	play("breach", at, -4.0)

func _on_explosion(pos: Vector3, energy: float) -> void:
	play("explosion", pos, clampf(-10.0 + 3.0 * log(maxf(energy, 1.0)) / log(10.0), -10.0, 3.0))

func _on_alarm(id: String, _text: String, level: int) -> void:
	if level <= 0: _alarms.erase(id); return
	if _alarms.has(id) and int(_alarms[id]["level"]) == level: return
	_alarms[id] = {"level": level, "next": _now() + (4.0 if level >= 2 else 6.5), "reps": 0}   # repeats while it stays raised
	if _cooled("alarm_" + str(level), 2.5): play("alarm_danger" if level >= 2 else "alarm_caution")

func _on_built(_kind: String, _id: String, _s: Structure) -> void:
	if _now() > _quiet_until and _cooled("build", 0.07): play("build", null, -3.0)

func _on_removed(_kind: String, _id: String, _s: Structure) -> void:
	if _now() > _quiet_until and _cooled("remove", 0.07): play("remove", null, -3.0)

func _on_crafted(_id: String, _n: int) -> void:
	if _cooled("craft", 0.3): play("craft_done", null, -4.0)

func _on_docked(sub: Node, _s: Structure) -> void:
	var at: Variant = (sub as Node3D).global_position if sub is Node3D else null
	play("hatch", at)
	get_tree().create_timer(0.9).timeout.connect(func() -> void: play("relay", at, -2.0))

func _on_undocked(sub: Node) -> void:
	play("hatch", (sub as Node3D).global_position if sub is Node3D else null, -3.0)

func _on_radio(speaker: String, text: String) -> void:
	if _cooled("radio", 1.0): play("radio_open", null, -3.0)
	var line := voice_path(speaker, text)
	if ResourceLoader.exists(line) and _talk_queue.size() < 4:
		_talk_queue.append(load(line))
		if not _talk.playing: _next_line()

## The recording of a radio line. It is named after the exact words, so a rewritten line falls back to text instead of saying the old one.
static func voice_path(speaker: String, text: String) -> String: return "res://assets/audio/voice/%s.ogg" % (speaker + ":" + text).md5_text().left(12)
func _next_line() -> void:
	if _talk_queue.is_empty(): return
	_talk.stream = _talk_queue.pop_front(); _talk.play()

## Music is rare: a handful of moments, never a constant bed. A missing piece is silent.
func music(id: String, fade := 2.0, loop := false) -> void:
	if id == _music_id: return
	var path := "res://assets/audio/music/%s.ogg" % id
	if not ResourceLoader.exists(path): return
	if _music_fade: _music_fade.kill()
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis: st.loop = loop
	_music_id = id; _music.stream = st; _music.volume_db = -40.0 if fade > 0.0 else 0.0; _music.play()
	if fade > 0.0: _music_fade = create_tween(); _music_fade.tween_property(_music, "volume_db", 0.0, fade).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
func stop_music(fade := 3.0) -> void:
	if _music_id == "": return
	_music_id = ""
	if _music_fade: _music_fade.kill()
	_music_fade = create_tween(); _music_fade.tween_property(_music, "volume_db", -60.0, fade); _music_fade.tween_callback(_music.stop)

func _on_session(_new: bool) -> void: stop_music(5.0); _talk_queue.clear(); _talk.stop(); _quiet_until = _now() + 2.0; _alarms.clear()
func _on_loading(_d: Dictionary) -> void: _quiet_until = _now() + 4.0; _alarms.clear()
