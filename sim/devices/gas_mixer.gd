extends "res://sim/devices/_machine.gd"
## Blends two pipes by mole ratio. The ratio is exact or nothing moves: a wrong breathing mix is worse than none.

const SWEPT := 0.12
const MOST := 15.0
const P_A := 1
const P_B := 2
const P_OUT := 3

func _setup() -> void: settings = {"ratio": 21.0, "target": 5000.0}

func tick(dt: float) -> void:
	var rested := idle
	idle = true
	if stopped(fault()): return
	var a := net(P_A); var b := net(P_B); var o := net(P_OUT); var xa: float = clampf(settings.ratio * 0.01, 0.0, 1.0); var why := ""
	if not connected(P_OUT): why = "No pipe on the outlet"
	elif xa > 0.0 and not connected(P_A): why = "No pipe on inlet A"
	elif xa < 1.0 and not connected(P_B): why = "No pipe on inlet B"
	elif o == a or o == b: why = "Outlet runs back to an inlet"
	elif a == b: why = "Both inlets are the same pipe"
	elif reached(o.pressure(), settings.target): why = "Holding outlet pressure"
	elif xa > 0.0 and a.pressure() < 5.0: why = "Inlet A is empty"
	elif xa < 1.0 and b.pressure() < 5.0: why = "Inlet B is empty"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	if rested: status = ""; return
	var watts: float = def.watts * powered * clampf(hp * 1.5, 0.0, 1.0)
	var each := xa * work(a.pressure(), o.pressure(), a.mix.temp) + (1.0 - xa) * work(b.pressure(), o.pressure(), b.mix.temp)
	var rate := minf(MOST, watts / each)
	if xa > 0.0: rate = minf(rate, SWEPT * a.mix.total() / maxf(a.volume, 1e-6) / xa)
	if xa < 1.0: rate = minf(rate, SWEPT * b.mix.total() / maxf(b.volume, 1e-6) / (1.0 - xa))
	var n := minf(rate * dt, (settings.target - o.pressure()) / kpa_per_mol(o))
	if xa > 0.0: n = minf(n, a.mix.total() * 0.9 / xa)
	if xa < 1.0: n = minf(n, b.mix.total() * 0.9 / (1.0 - xa))
	n = maxf(n, 0.0)
	put(o, a.mix.take(n * xa)); put(o, b.mix.take(n * (1.0 - xa)))
	flow = n / dt
	active = flow > 0.001
	add_waste_heat(def.watts * powered * dt)
	status = "" if powered > 0.95 else "Low power"
	Hazards.spark(self, dt, 0.15)

func readouts() -> Array:
	var out := [kpa_row("a", "Inlet A", net(P_A)), kpa_row("b", "Inlet B", net(P_B)), kpa_row("out", "Outlet", net(P_OUT)), row("flow", "Flow", flow, "mol/s")]
	if net(P_OUT): out.append_array(gas_rows(net(P_OUT).mix, "out_", " in the outlet"))
	return out
func controls() -> Array:
	return [slider("ratio", "Share of A", 0.0, 100.0, 0.1, "%"), slider("target", "Outlet pressure", 0.0, 20000.0, 50.0, "kPa")]
