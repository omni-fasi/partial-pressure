extends Device
const Hazards := preload("res://sim/devices/_hazards.gd")
## Watches its room against thresholds you set and tells everybody through Events.alarm(id, text, level): 1 caution, 2 danger, 0 over.
## Each kind of trouble has its own id, so several can be up at once. Needs power like everything else.
const KINDS := ["o2", "o2_high", "co2", "water", "pressure", "h2", "remote"]
const CLEAR_AFTER := 3.0                       ## s a value must stay good before the alarm drops
const DRIFT_TIME := 40.0                       ## s: the pressure it compares against follows this slowly
const REPEAT := 4.0                            ## s between sounds
const SILENCE := 60.0

var _up := {}                                  ## kind -> level now raised
var _good := {}                                ## kind -> s since the value was last bad
var _texts := {}
var _ref := -1.0                               ## slow average of room pressure, kPa
var _beep := 0.0

func _setup() -> void:
	priority = 0
	settings = {"o2_min": 17.0, "o2_max": 50.0, "co2_max": 1.0, "water": true, "pressure_change": 10.0, "sound": true}
	state = {"silent": 0.0, "trip": 0}

func level() -> int:
	var m := 0
	for k in _up: m = maxi(m, _up[k])
	return m
func cause() -> String:
	var best := ""; var m := 0
	for k in _up:
		if _up[k] > m: m = _up[k]; best = _texts[k]
	return best

func tick(dt: float) -> void:
	state.silent = maxf(0.0, state.silent - dt)
	if not is_running():
		clear(); active = false; status = "Switched off" if not on else "No power"
		return
	status = ""
	for k: String in KINDS: _raise(k, _judge(k, dt), dt)
	active = level() > 0
	if active and settings.sound and state.silent <= 0.0 and Sim.running:
		_beep -= dt
		if _beep <= 0.0: _beep = REPEAT; Sfx.play("alarm_danger" if level() == 2 else "alarm_caution", world_pos())
	elif not active: _beep = 0.0

## Level this kind deserves now. Once raised it holds until the value is a little better than the threshold.
func _judge(kind: String, dt: float) -> int:
	var r := room(); var held: bool = _up.has(kind); var where := r.name if r else "here"
	if kind == "remote":
		if state.trip > 0: _texts[kind] = "%s: signal from a controller" % display_name()
		return state.trip
	if r == null: return 0
	if r.flooded():
		if kind == "water" and settings.water: _texts[kind] = "%s is flooded" % where; return 2
		return 0
	match kind:
		"o2":
			var v := r.partial(Defs.Gas.O2); var lim: float = settings.o2_min
			_texts[kind] = "Low oxygen in %s" % where
			return 0 if v >= lim + (0.5 if held else 0.0) else (2 if v < minf(12.0, lim * 0.8) else 1)
		"o2_high":
			var v := r.partial(Defs.Gas.O2); var lim: float = settings.o2_max
			_texts[kind] = "Too much oxygen in %s" % where
			return 0 if v <= lim * (0.97 if held else 1.0) else (2 if v > 140.0 else 1)
		"co2":
			var v := r.partial(Defs.Gas.CO2); var lim: float = settings.co2_max
			_texts[kind] = "High CO2 in %s" % where
			return 0 if v <= lim * (0.9 if held else 1.0) else (2 if v > maxf(4.0, lim) else 1)
		"h2":
			var f := r.mix.fraction(Defs.Gas.H2)
			_texts[kind] = "Hydrogen in %s" % where
			return 0 if f < (0.015 if held else 0.02) else (2 if f > 0.04 else 1)
		"water":
			var d := r.water_depth()
			_texts[kind] = "Water on the floor in %s" % where
			return 0 if not settings.water or d < (0.02 if held else 0.04) else (2 if d > 0.5 else 1)
		"pressure":
			var p := r.pressure()
			if _ref < 0.0: _ref = p
			_ref = lerpf(_ref, p, clampf(dt / DRIFT_TIME, 0.0, 1.0))
			var off := p - _ref; var lim: float = settings.pressure_change
			_texts[kind] = "Pressure %s in %s" % ["rising" if off > 0.0 else "falling", where]
			return 0 if lim <= 0.0 or absf(off) < lim * (0.6 if held else 1.0) else (2 if absf(off) > lim * 4.0 else 1)
	return 0

func _raise(kind: String, lvl: int, dt: float) -> void:
	var now: int = _up.get(kind, 0)
	if kind == "h2":                                   # one hydrogen alarm per room, shared with the machines that can spark
		if lvl > 0: _up[kind] = lvl
		else: _up.erase(kind)
		if (lvl > 0 or now > 0) and room(): Hazards.watch(structure, room(), room().mix.fraction(Defs.Gas.H2))
		return
	if lvl > 0:
		_good[kind] = 0.0
		if lvl > now:                                  # announces new trouble and worse trouble, not every wobble
			_up[kind] = lvl; state.silent = 0.0 if lvl == 2 else state.silent
			Events.alarm.emit(_id(kind), _texts[kind], lvl)
	elif now > 0:
		_good[kind] += dt
		if _good[kind] >= CLEAR_AFTER: _up.erase(kind); Events.alarm.emit(_id(kind), "", 0)

func _id(kind: String) -> String: return "alarm_%d_%s" % [uid, kind]
func clear() -> void:
	for k in _up:
		if k != "h2": Events.alarm.emit(_id(k), "", 0)
	_up.clear(); _good.clear(); _ref = -1.0
func on_removed() -> void: clear()

func readouts() -> Array:
	return [{"key": "cause", "label": "State", "value": cause() if level() > 0 else ("All quiet" if status == "" else status), "unit": "", "kind": "text", "warn": level() > 0},
		{"key": "danger", "label": "Alarm level", "value": level(), "unit": "", "warn": level() > 0, "hidden": true}]
func controls() -> Array:
	return [
		{"key": "silence", "label": "Silence for a minute", "type": "action"},
		{"key": "o2_min", "label": "Low oxygen", "type": "slider", "min": 10.0, "max": 25.0, "step": 0.5, "unit": "kPa"},
		{"key": "o2_max", "label": "High oxygen", "type": "slider", "min": 25.0, "max": 160.0, "step": 1.0, "unit": "kPa"},
		{"key": "co2_max", "label": "High CO2", "type": "slider", "min": 0.3, "max": 4.0, "step": 0.1, "unit": "kPa"},
		{"key": "pressure_change", "label": "Pressure change, 0 is off", "type": "slider", "min": 0.0, "max": 100.0, "step": 1.0, "unit": "kPa"},
		{"key": "water", "label": "Water on the floor", "type": "toggle"},
		{"key": "sound", "label": "Sound", "type": "toggle"},
		{"key": "trip", "label": "Raise from a controller", "type": "number", "min": 0, "max": 2, "step": 1, "unit": ""},
	]
func set_control(key: String, value: Variant) -> void:
	match key:
		"silence": state.silent = SILENCE
		"trip": state.trip = clampi(int(value), 0, 2)
		_: super.set_control(key, value)
func get_control(key: String) -> Variant: return state.trip if key == "trip" else super.get_control(key)
