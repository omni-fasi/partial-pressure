extends "res://sim/devices/_machine.gd"
## Spring regulator: lets gas through until the outlet reaches the set pressure. Never lets it back.

const AREA := 0.003

func _setup() -> void: settings = {"target": 300.0}

func tick(dt: float) -> void:
	if stopped(fault()): return
	if not connected(0) or not connected(1): stopped("No pipe on the inlet" if not connected(0) else "No pipe on the outlet"); return
	if net(0) == net(1): stopped("Same pipe on both sides"); return
	var a := net(0); var b := net(1); var full: bool = b.pressure() >= settings.target - 0.01
	flow = lerpf(flow, 0.0 if full else equalise(a, b, AREA, dt, true, settings.target) / dt, 0.3)
	active = flow > 0.01
	if active: status = ""
	elif full: status = "Holding outlet pressure"
	else: status = "Inlet pressure is too low"

func readouts() -> Array:
	return [kpa_row("in", "Inlet", net(0)), kpa_row("out", "Outlet", net(1)), row("flow", "Flow", flow, "mol/s")]
func controls() -> Array: return [slider("target", "Outlet pressure", 0.0, 20000.0, 5.0, "kPa")]
