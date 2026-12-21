extends "res://sim/devices/_machine.gd"
## Compressor between two pipes. The steeper the climb in pressure, the more power each mole costs.

const SWEPT := 0.15                       ## m3/s
const MOST := 20.0                        ## mol/s
const BASE_WATTS := 25.0

var _want := 0.0                          ## W

func _setup() -> void: settings = {"target": PIPE_SAFE, "speed": 100.0, "floor": 0.0}

func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	return standby_watts() if idle else clampf(_want, BASE_WATTS, def.watts)

func tick(dt: float) -> void:
	var rested := idle
	idle = true
	if stopped(fault()): return
	var a := net(1); var b := net(2); var why := ""
	if not connected(1): why = "No pipe on the inlet"
	elif not connected(2): why = "No pipe on the outlet"
	elif a == b: why = "Same pipe on both sides"
	elif reached(b.pressure(), settings.target): why = "Holding outlet pressure"
	elif a.pressure() <= maxf(settings.floor, 0.5): why = "Waiting for gas at the inlet" if settings.floor < 1.0 else "Holding the inlet minimum"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	var most: float = MOST * settings.speed * 0.01 * clampf(hp * 1.5, 0.0, 1.0)
	var swept: float = SWEPT * settings.speed * 0.01
	var paid := clampf(_want, BASE_WATTS, def.watts) if not rested else 0.0
	var each := work(a.pressure(), b.pressure(), a.mix.temp)
	_want = BASE_WATTS + minf(most, swept * a.mix.total() / maxf(a.volume, 1e-6)) * each
	if rested: status = ""; return
	flow = pump(a, b, maxf(0.0, paid * powered - BASE_WATTS * 0.5), swept, most, dt, settings.target, settings.floor) / dt
	active = flow > 0.001
	add_waste_heat(paid * powered * dt)
	status = "" if powered > 0.95 else "Low power"
	Hazards.spark(self, dt, 0.2)

func readouts() -> Array:
	return [kpa_row("in", "Inlet", net(1)), kpa_row("out", "Outlet", net(2)), row("flow", "Flow", flow, "mol/s"),
		row("draw", "Power drawn", demand(0) * powered, "W", "bar", {"min": 0.0, "max": def.watts})]
func controls() -> Array:
	return [slider("target", "Outlet pressure", 0.0, 20000.0, 50.0, "kPa"), slider("speed", "Speed", 5.0, 100.0, 5.0, "%"), slider("floor", "Leave in the inlet", 0.0, 5000.0, 10.0, "kPa")]
