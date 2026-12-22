class_name Net
extends RefCounted
## Everything joined by lines of one type. Gas nets hold a mix, water nets hold m3, power nets balance watts.

var type := "gas"
var ports: Array = []                ## [Device, port_index]
var lines: Array[Line] = []
# gas / water
var volume := 0.0
var mix := GasMix.new()
var water := 0.0                     ## m3 of fresh water in the net (water nets)
# power (W, refreshed every step)
var supply := 0.0
var demand := 0.0
var delivered := 0.0
var battery_flow := 0.0              ## + discharging, - charging
var stored := 0.0                    ## J in batteries
var stored_max := 0.0
var satisfaction := 1.0
var overload := 0.0                  ## seconds the thinnest cable has held the circuit back, fades when it no longer does
var sparing := false                 ## the batteries are down to KEEP and hold it for everything but First to go

const KEEP := 0.05                   ## share of a base's batteries the workshop never gets: it is for the air and the lamps

func pressure() -> float: return mix.pressure(volume)
func partial(gas: int) -> float: return mix.partial(gas, volume)
func water_space() -> float: return maxf(0.0, volume - water)
func fill() -> float: return clampf(water / maxf(volume, 1e-6), 0.0, 1.0)
func capacity() -> float:
	var c := INF
	for l in lines: c = minf(c, l.capacity())
	return c

func step_power(dt: float) -> void:
	supply = 0.0; demand = 0.0; stored = 0.0; stored_max = 0.0; delivered = 0.0
	var bats: Array[Device] = []
	var groups: Array = [[], [], []]
	for p in ports:
		var d: Device = p[0]; var i: int = p[1]
		if d.stage == 0: d.set_powered(i, 0.0); continue       # a frame has a socket and nothing behind it
		supply += d.supply(i)
		var w := d.demand(i)
		if w > 0.0:
			demand += w; groups[clampi(d.priority, 0, 2)].append([d, w, i])
		else:
			d.set_powered(i, 0.0 if d.wants_power(i) else 1.0)
		if d.is_battery(i): bats.append(d)
	var b_out := 0.0; var b_in := 0.0
	for b in bats:
		b_out += b.battery_max_out(dt); b_in += b.battery_max_in(dt)
		stored += b.battery_stored(); stored_max += b.battery_capacity()
	# A cable carries what it can and no more: nothing burns, what goes first waits.
	var most := capacity(); var avail := supply + b_out; var tight := avail > most and demand > most
	avail = minf(avail, most); sparing = false
	var left := avail
	for k in 3:                      # priority 0 is served first
		var g: Array = groups[k]
		if g.is_empty(): continue
		if k == 2 and b_out > 0.0 and stored <= stored_max * KEEP + b_out * dt and bats[0].structure.kind != "sub":
			left = clampf(supply + maxf(0.0, stored - stored_max * KEEP) / dt - (avail - left), 0.0, left); sparing = true
		var need := 0.0
		for e in g: need += e[1]
		var f := 1.0 if need <= left else (left / need if need > 0.0 else 1.0)
		for e in g: e[0].set_powered(e[2], f)
		delivered += minf(need, left); left = maxf(0.0, left - need)
	satisfaction = 1.0 if demand <= 0.0 else clampf(delivered / demand, 0.0, 1.0)
	var from_gen := minf(supply, delivered)
	var from_bat := delivered - from_gen
	var charge := minf(minf(supply - from_gen, b_in), most - delivered)
	battery_flow = from_bat - charge
	for b in bats:
		if from_bat > 0.0 and b_out > 0.0: b.battery_apply(-from_bat * dt * b.battery_max_out(dt) / b_out)
		elif charge > 0.0 and b_in > 0.0: b.battery_apply(charge * dt * b.battery_max_in(dt) / b_in)
	var used := from_gen + charge
	var share := used / supply if supply > 0.0 else 0.0
	for p in ports: if p[0].stage != 0: p[0].on_supply_used(p[1], share)
	overload = minf(overload + dt, 5.0) if tight else maxf(0.0, overload - dt)
