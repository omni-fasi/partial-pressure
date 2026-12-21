extends "res://sim/devices/_machine.gd"
## Membrane stack: one chosen gas leaves by the filtered port, everything else by the other.

const SWEPT := 0.12
const MOST := 14.0
const P_IN := 1
const P_PURE := 2
const P_REST := 3

func _setup() -> void: settings = {"gas": Defs.GAS_NAMES[Defs.Gas.O2], "limit": PIPE_SAFE}
func set_control(key: String, value: Variant) -> void:
	settings[key] = pick(Defs.GAS_NAMES, value, settings.gas) if key == "gas" else value

func tick(dt: float) -> void:
	var rested := idle
	idle = true
	if stopped(fault()): return
	var i := net(P_IN); var pure := net(P_PURE); var rest := net(P_REST); var why := ""
	var g := Defs.GAS_NAMES.find(settings.gas)
	var x := i.mix.fraction(g) if i else 0.0
	if not connected(P_IN): why = "No pipe on the inlet"
	elif i.pressure() < 1.0: why = "Waiting for gas at the inlet"
	elif pure == i or rest == i: why = "Outlet runs back to the inlet"
	elif x > 1e-6 and not connected(P_PURE): why = "No pipe on the filtered outlet"
	elif x < 1.0 - 1e-6 and not connected(P_REST): why = "No pipe on the rest outlet"
	else:
		var pp := pure.pressure() if x > 1e-6 else 0.0; var pr := rest.pressure() if x < 1.0 - 1e-6 else 0.0
		if reached(maxf(pp, pr), settings.limit): why = "Filtered pipe is full" if pp >= pr else "Rest pipe is full"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	if rested: status = ""; return
	var watts: float = def.watts * powered * clampf(hp * 1.5, 0.0, 1.0)
	var each := 12.0                                   # pressure drop across the membranes
	if x > 1e-6: each += x * work(i.pressure(), pure.pressure(), i.mix.temp)
	if x < 1.0 - 1e-6: each += (1.0 - x) * work(i.pressure(), rest.pressure(), i.mix.temp)
	var rate := minf(minf(MOST, watts / each), SWEPT * i.mix.total() / maxf(i.volume, 1e-6))
	var m := i.mix.take(minf(rate * dt, i.mix.total() * 0.9))
	var moved := m.total()
	var p := GasMix.new(); p.temp = m.temp; p.n[g] = m.n[g]; m.n[g] = 0.0
	if p.n[g] > 0.0: put(pure, p)
	if m.total() > 0.0: put(rest, m)
	flow = moved / dt
	active = flow > 0.001
	add_waste_heat(def.watts * powered * dt)
	if x <= 1e-6: status = "No %s in the mix" % settings.gas
	else: status = "" if powered > 0.95 else "Low power"
	Hazards.spark(self, dt, 0.15)

func readouts() -> Array:
	var out := [kpa_row("in", "Inlet", net(P_IN)), kpa_row("filtered", "Filtered", net(P_PURE)), kpa_row("rest", "Rest", net(P_REST)), row("flow", "Flow", flow, "mol/s")]
	if net(P_IN): out.append_array(gas_rows(net(P_IN).mix, "in_", " in the inlet"))
	return out
func controls() -> Array:
	return [{"key": "gas", "label": "Take out", "type": "enum", "options": Defs.GAS_NAMES}, slider("limit", "Stop when a pipe reaches", 200.0, 20000.0, 100.0, "kPa")]
