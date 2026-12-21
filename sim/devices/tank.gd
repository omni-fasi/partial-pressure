extends "res://sim/devices/_machine.gd"
## Storage for gas or water. The volume simply joins the pipe network; this watches the pressure and the welds.

const RATED := 20000.0                    ## kPa
const SETTLE := 180.0                     ## s for the contents to reach the temperature around the tank

func is_water() -> bool: return port_type(0) == Defs.NET_WATER
func demand(_port: int) -> float: return 0.0
func fault() -> String: return "" if hp > 0.0 else "Burst. Weld it."

func tick(dt: float) -> void:
	var n := net(0)
	if is_water():
		stopped(fault()); active = n.water > 0.001 and hp > 0.0
		if hp <= 0.0: _spill(n, dt)
		elif not connected(0): status = "No pipe"
		else: status = "Empty" if n.water < 0.0005 else ("Full" if n.fill() > 0.995 else "")
		return
	var r := room(); var around := r.temp if r else Ocean.temperature(world_pos().y)
	if n.mix.total() > 0.0: n.mix.temp = lerpf(n.mix.temp, around, 1.0 - exp(-dt / SETTLE))
	var p := n.pressure()
	if hp <= 0.0:
		flow = -_leak(n, r, dt) / dt
		stopped(fault()); return
	active = p > 1.0
	flow = 0.0
	if p > RATED:
		hp = maxf(0.0, hp - (0.004 + (p / RATED - 1.0) * 0.25) * dt)
		status = "Over its rated pressure"
		if hp <= 0.0: _burst(n, r)
	elif not connected(0): status = "No pipe"
	elif p < 1.0: status = "Empty"
	else: status = ""

func _spill(n: Net, dt: float) -> void:
	var out := minf(n.water, 0.05 * dt); n.water -= out
	var r := room()
	if r and not r.flooded(): r.add_water(out, r.temp)

## A burst tank stays open at both ends until somebody welds it.
func _leak(n: Net, r: Compartment, dt: float) -> float:
	if r: return maxf(0.0, equalise(n, r, 0.004, dt, true))
	return overboard(n, 0.004, dt)

func _burst(n: Net, r: Compartment) -> void:
	var v := port_volume(0); var p := n.pressure()
	var m := n.mix.take_fraction(clampf(v / maxf(n.volume, 1e-6), 0.0, 1.0) * 0.9)
	Events.explosion.emit(world_pos(), minf(p * 1000.0 * v * 1.5 / WORK_SCALE, 6.0e5))
	Events.toast.emit("%s burst." % display_name(), "bad")
	if r:
		var before := r.pressure()
		put(r, m)
		Hazards.blast(structure, r, minf(r.pressure() - before, 700.0))
	else: Events.gas_vented.emit(world_pos(), m.total())

func on_removed() -> void:
	var n := net(0)
	if n and not is_water() and n.mix.total() > 1.0: Events.gas_vented.emit(world_pos(), n.mix.total() * port_volume(0) / maxf(n.volume, 1e-6))

func readouts() -> Array:
	var n := net(0)
	if n == null: return []
	if is_water():
		return [row("fill", "Filled", n.fill() * 100.0, "%", "bar", {"min": 0.0, "max": 100.0, "warn": n.fill() < 0.05}),
			row("litres", "In the whole pipework", n.water * 1000.0, "L")]
	var p := n.pressure()
	return [row("pressure", "Pressure", p, "kPa", "pressure", {"min": 0.0, "max": RATED, "warn": p > RATED * 0.95}),
		row("moles", "Gas in this tank", n.mix.total() * port_volume(0) / maxf(n.volume, 1e-6), "mol"),
		row("temp", "Temperature", Defs.k_to_c(n.mix.temp), "°C")] + gas_rows(n.mix)
