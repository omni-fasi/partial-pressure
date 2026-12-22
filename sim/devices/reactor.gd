extends "res://sim/devices/_machine.gd"
## Small boiling-water pile. Rods set the heat, coolant carries it away, a third of it becomes power.
## Lose the coolant and it heats up; the interlock drops the rods if it still works. Ruined cores can be welded and refuelled.

const HEAT_PER_WATT := 3.0                ## thermal watts per rated electrical watt
const MASS := 1.0e5                       ## J/K of the core
const PELLET := 2.7e8                     ## J of heat in one pellet: an hour at full power
const COOL_UA := 560.0                    ## W/K the coolant loop carries off above boiling
const BOIL := 5.0e8                       ## J taken by each m3 of coolant boiled off
const T_HOLD := 480.0                     ## K, coolant starts to flow
const T_ALARM := 620.0
const T_SCRAM := 680.0
const T_DAMAGE := 850.0
const T_RESET := 560.0
const ITEM := "fuel_pellet"
const P_WATER := 1

var _pellets := Inventory.new(4, "Fuel pellets")
var _out := 0.0
var _used := 0.0
var _cooling := 0.0                       ## W carried off last step
var _dry := false
var _alarm := 0

func _setup() -> void:
	settings = {"throttle": 60.0, "follow": true, "auto_scram": true}
	state = {"level": 0.0, "decay": 0.0, "temp": 285.0, "fuel": 0.0, "scram": false, "made": 0.0}

func rated() -> float: return float(def.get("rated", 25000.0)) * mod("output")
func inventory() -> Inventory: return _pellets
func supply(_port: int) -> float: return _out
func on_supply_used(_port: int, f: float) -> void: _used = _out * f

func get_control(key: String) -> Variant: return state.scram if key == "scram" else settings.get(key)
func set_control(key: String, value: Variant) -> void:
	if key != "scram": settings[key] = value; return
	if bool(value): state.scram = true
	elif state.temp < T_RESET: state.scram = false
	else: Events.toast.emit("Core is too hot to pull the rods.", "warn")

func on_use(player: Node, action: String) -> bool:
	if action != "alt_interact" or not ("inventory" in player) or player.inventory == null: return false
	var inv: Inventory = player.inventory; var k := 0
	while inv.count(ITEM) > 0 and _pellets.count(ITEM) < 4 and _pellets.room_for(ITEM):
		inv.remove(ITEM, 1); _pellets.add(ITEM, 1); k += 1
	Events.toast.emit("Loaded %d fuel." % k if k > 0 else ("The fuel rack is full." if inv.count(ITEM) > 0 else "No fuel pellets on you."), "good" if k > 0 else "warn")
	return true
func use_text(action: String) -> String: return "Open" if action == "interact" else "Load fuel"

func tick(dt: float) -> void:
	var r := room(); var took := _used / _out if _out > 1.0 else 0.0
	state.made += _used * dt
	if on and hp > 0.0 and not state.scram and state.fuel <= 0.0 and settings.throttle > 0.0 and _pellets.remove(ITEM, 1): state.fuel = PELLET
	# rods
	var top: float = settings.throttle * 0.01
	var want := 0.0
	if on and hp > 0.0 and state.fuel > 0.0 and not state.scram:
		want = top
		if settings.follow and state.temp > T_HOLD - 5.0: want = clampf(state.level * took * 1.12 + 0.01, minf(0.06, top), top)
	state.level = move_toward(state.level, want, (0.5 if state.scram or hp <= 0.0 else 0.04) * dt)
	state.decay = lerpf(state.decay, state.level * 0.06, 1.0 - exp(-dt / 200.0))
	var thermal: float = rated() * HEAT_PER_WATT
	state.fuel = maxf(0.0, state.fuel - thermal * state.level * dt)
	# heat balance
	var heat: float = thermal * (state.level * 0.94 + state.decay) - _used
	var pipe := net(P_WATER)
	var q: float = COOL_UA * mod("rate") * maxf(0.0, state.temp - 373.0) * clampf((state.temp - T_HOLD) / 45.0, 0.0, 1.0)
	var water := pipe.water if connected(P_WATER) else 0.0
	_dry = water < 0.0005
	_cooling = minf(q, water * BOIL / dt)
	if _cooling > 0.0: pipe.water -= _cooling * dt / BOIL
	var shell := 2.0 if hp > 0.5 else 12.0             # W/K through the shield
	var around := r.temp if r else Ocean.temperature(world_pos().y)
	if r == null or drowned(r): shell += 60.0
	var lost: float = (state.temp - around) * shell
	if r: r.add_heat(lost * dt)
	state.temp = clampf(state.temp + (heat - _cooling - lost) * dt / MASS, 270.0, 1500.0)
	_protect(dt, r)
	_out = rated() * state.level * clampf((state.temp - 400.0) / 70.0, 0.0, 1.0) * clampf(hp * 1.5, 0.0, 1.0)
	active = state.level > 0.02
	flow = _cooling / BOIL * 1000.0
	if hp <= 0.0: status = "Core is ruined. Weld it"
	elif state.scram: status = "Scrammed. Cooling down" if state.temp > T_RESET else "Scrammed. Ready to reset"
	elif not on: status = "Switched off"
	elif state.fuel <= 0.0: status = "No fuel"
	elif _dry and state.temp > T_HOLD: status = "No coolant"
	elif state.temp > T_ALARM: status = "Core is overheating"
	elif settings.throttle <= 0.0: status = "Rods are in"
	elif not connected(0): status = "No power cable"
	elif state.temp < T_HOLD - 10.0 and _out < rated() * state.level * 0.95: status = "Heating up"
	else: status = ""

## Interlock, damage and alarms.
func _protect(dt: float, r: Compartment) -> void:
	var t: float = state.temp
	if t > T_SCRAM and not state.scram and settings.auto_scram and hp > 0.35:
		state.scram = true
		hp = maxf(0.05, hp - 0.06)                     # dropping rods into a hot core cracks things
		Events.toast.emit("Reactor scrammed: %s." % ("no coolant" if _dry else "too hot"), "bad")
	if t > T_DAMAGE and hp > 0.0:
		hp = maxf(0.0, hp - (0.002 + (t - T_DAMAGE) * 2.0e-5) * dt)
		if hp <= 0.0: _ruin(r)
	var level := 2 if t > T_SCRAM or (hp <= 0.0 and t > T_RESET) else (1 if t > T_ALARM or (_dry and t > T_HOLD + 20.0 and state.level > 0.1) else 0)
	if level != _alarm:
		_alarm = level
		Events.alarm.emit("reactor_%d" % uid, "Reactor core %s%s" % [Fmt.temp(t), ", no coolant" if _dry else ""] if level > 0 else "", level)

func _ruin(r: Compartment) -> void:
	state.fuel = 0.0; state.level = 0.0
	Events.explosion.emit(world_pos(), 3.0e5)
	Events.toast.emit("Reactor core ruined.", "bad")
	if r and not r.flooded():
		r.add_heat(minf(2.0e7, r.heat_capacity() * 60.0))
		Hazards.blast(structure, r, 160.0)
		hp = 0.0

func on_removed() -> void:
	if _alarm > 0: Events.alarm.emit("reactor_%d" % uid, "", 0)

func readouts() -> Array:
	var pipe := net(P_WATER); var burn: float = rated() * HEAT_PER_WATT * state.level
	return [
		row("temp", "Core", Defs.k_to_c(state.temp), "°C", "bar", {"min": 0.0, "max": 600.0, "warn": state.temp > T_ALARM}),
		row("level", "Reaction", state.level * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("output", "Output", _out, "W", "bar", {"min": 0.0, "max": rated()}),
		row("used", "Taken by the circuit", _used, "W"),
		row("coolant", "Coolant in the pipes", pipe.water * 1000.0 if pipe else 0.0, "L", "number", {"warn": _dry}),
		row("boil", "Coolant boiled off", flow * 60.0, "L/min"),
		row("fuel", "Fuel in the core", state.fuel / PELLET * 100.0, "%", "bar", {"min": 0.0, "max": 100.0, "warn": state.fuel < PELLET * 0.1 and _pellets.count(ITEM) == 0}),
		row("pellets", "Spare pellets", _pellets.count(ITEM)),
		row("eta", "Fuel lasts", Fmt.time((state.fuel + _pellets.count(ITEM) * PELLET) / burn) if burn > 100.0 else "Not burning", "", "text"),
		row("condition", "Core condition", hp * 100.0, "%", "bar", {"min": 0.0, "max": 100.0, "warn": hp < 0.6}),
	]
func controls() -> Array:
	return [slider("throttle", "Rod limit", 0.0, 100.0, 5.0, "%"), {"key": "follow", "label": "Follow the load", "type": "toggle"},
		{"key": "auto_scram", "label": "Overheat interlock", "type": "toggle"}, {"key": "scram", "label": "Scram", "type": "toggle"}]
