extends RefCounted
## The start of a boat, in play: board lamps one by one, gauges swinging over, the cabin lights, then every thruster coughs and catches.
## Runs once per frame while it lasts and moves nothing but thrusters, lamps and sound. The player stays free to look round or walk off.
const FIRST := 4.0                              ## s, the first start of a boat
const AGAIN := 1.0
const LAMPS := 6                                ## on the helm's top strip
const HOLD := 1.5                               ## s the start key is held
const COUGH := 0.55                             ## s one thruster takes to catch
const COUGHS := Vector2(0.46, 0.96)             ## share of the start in which the thrusters come in
const Light := preload("res://sim/devices/light.gd")

var t := -1.0                                   ## s into the start, below 0 = not starting
var length := FIRST
var first := true
var _b: SubBody
var _lit := 0
var _cabin := 0
var _caught := 0

func _init(b: SubBody) -> void: _b = b
func running() -> bool: return t >= 0.0
func share() -> float: return clampf(t / length, 0.0, 1.0) if running() else 0.0

## "" when it begins, else what is wrong. Nothing is asked of the player but the one hold.
func begin() -> String:
	var h := _b.helm
	if h == null or running() or bool(h.state.started): return ""
	var why := String(h.call("why_dead"))
	if why != "": return why
	first = not bool(h.state.get("ran", false)); length = FIRST if first else AGAIN; t = 0.0; _lit = 0; _cabin = 0; _caught = 0
	if first: Sfx.play("boat_start", h.world_pos())
	return ""
func stop() -> void: t = -1.0

## Lamps burning on the strip.
func lamps() -> int: return clampi(int((share() - 0.03) / 0.065), 0, LAMPS)
## Where every needle stands during the start: over to the stop and back.
func needle(real: float) -> float:
	var f := clampf((share() - 0.2) / 0.34, 0.0, 1.0)
	return smoothstep(0.0, 0.45, f) * lerpf(1.0, real, smoothstep(0.55, 1.0, f))

## Throttle of thruster `i` of `n`: a kick, a stumble, then it runs.
func kick(i: int, n: int) -> float:
	var s := t - _at(i, n); var c := COUGH * (1.0 if first else 0.6)
	if s <= 0.0: return 0.0
	var x := s / c
	if x < 0.4: return 0.34 * sin(x / 0.4 * PI)
	return 0.3 * sin(minf((x - 0.4) / 0.6, 1.0) * PI) + 0.07 * smoothstep(0.4, 1.0, x)
func _at(i: int, n: int) -> float: return length * lerpf(COUGHS.x, COUGHS.y, float(i) / maxi(n, 1))

func step(dt: float) -> void:
	if not running(): return
	var h := _b.helm; var s := _b.structure
	if h == null or String(h.call("why_dead")) != "": stop(); return       # somebody pulled the plug
	t += dt
	while _lit < lamps(): _lit += 1; Sfx.play("relay", h.world_pos(), -8.0, 0.92 + 0.05 * _lit)
	var dark: Array = h.state.get("dark", []); var want := int(ceilf(clampf((share() - 0.34) / 0.3, 0.0, 1.0) * dark.size()))
	while _cabin < want:
		var l: Device = s.devices.get(dark[_cabin]); _cabin += 1
		if l is Light and not l.on: l.on = true; Sfx.play("relay", l.world_pos(), -4.0, 0.8)
	var n := _b._engines.size()
	for i in n:
		var e := _b._engines[i]; e.dev.ask = kick(i, n) if e.dev.ready() else 0.0
		if i >= _caught and t >= _at(i, n):
			_caught = i + 1
			if not e.dev.ready(): continue
			Sfx.play("thruster_cough", s.xform * e.at, 0.0 if first else -5.0, lerpf(1.0, _b.voice(e.dev), 0.7))
			if first: _b.shiver(e.at)
	if t < length: return
	stop(); h.state.started = true; h.state.ran = true; h.state.erase("dark")
	_b.on_started(first)

## The state of a boat nobody has started yet: helm dead, lamps out. The yard leaves it like this when it cuts a new hull loose.
static func put_to_sleep(b: SubBody) -> void:
	var h := b.helm
	if h == null or bool(h.state.get("ran", false)) or not bool(h.state.started): return
	h.state.started = false; var dark := []
	for d: Device in b.structure.devices.values(): if d is Light and d.on: d.on = false; dark.append(d.uid)
	h.state.dark = dark
