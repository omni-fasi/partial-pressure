class_name Forecast
extends RefCounted
## What runs out first, and the power of a base at a glance (docs/ROUND4.md 4E and 5). Static, cached 1 s per structure, never per step.
## Power is not guessed from this moment alone: the tide and the sun are functions of time, so the circuits are run forward to the
## slack water or the night that would empty them. Air, water and food are what is there against what one diver uses.
const HORIZON := 3.0 * Defs.DAY_LENGTH     ## lines further off than this are not news
const AMBER := 600.0
const RED := 180.0
const LINES := 6
const DT := 15.0                           ## s per step of the run forward
const EXERTION := 0.15                     ## someone pottering about their base
const BAD_CO2 := 4.0                       ## kPa, where the air monitor says danger
const LOW_O2 := 16.0
const RATIO := 0.008314                    ## n = kPa m3 / (RATIO K)
const SWEEP := 0.005                       ## share of a small room's CO2 one scrubber takes each second
const TIRED := 0.4                         ## share of that it still manages over its last few mol
const SPENT := 3.0                         ## mol left in all the cartridges
const SHORE := "dock.gd"
const MAKERS := ["turbine.gd", "solar.gd", "thermo.gd", "reactor.gd", "fuel_cell.gd", "crank.gd"]

static var _base := {}                     ## structure instance id -> [Sim.time, device count, answer]
static var _power := {}
static var _runs := {}

static func clear() -> void: _base.clear(); _power.clear(); _runs.clear()
## A structure is gone, or one of its machines: the answers of power() hold on to machines.
static func forget(s: Structure) -> void:
	var id := s.get_instance_id()
	_base.erase(id); _power.erase(id); _runs.erase(id)

## [{id, label, eta (s, INF = fine), level 0..2, advice}], soonest first.
## ids: oxygen co2 scrubber battery water food ballast.
static func base(s: Structure) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if s == null: return out
	var had: Variant = _cached(_base, s)
	if had != null: return had
	if not Game.creative: _air(s, out); _needs(s, out); _boat_air(s, out)
	_battery(s, out)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.eta < b.eta)
	if out.size() > LINES: out.resize(LINES)
	_base[s.get_instance_id()] = [Sim.time, s.devices.size(), out]
	return out

## W, J and s; eta + to full, - to flat, INF steady. tight: W a cable at its limit carries, 0 when none is. makers [{device, w}], users [{device, w, priority, shed}].
static func power(s: Structure) -> Dictionary:
	var out := {"made": 0.0, "used": 0.0, "stored": 0.0, "stored_max": 0.0, "eta": INF, "tight": 0.0, "makers": [], "users": []}
	if s == null: return out
	var had: Variant = _cached(_power, s)
	if had != null: return had
	for d: Device in s.devices.values():
		if not d.finished(): continue
		var watts := float(d.def.get("watts", 0.0)); var script := _script(d)
		for i in d.ports().size():
			if d.port_type(i) != Defs.NET_POWER: continue
			var wired := _wired(d, i)
			if d.is_battery(i): out.stored += d.battery_stored(); out.stored_max += d.battery_capacity() if d.on and d.hp > 0.0 else 0.0
			elif watts > 0.0:
				var w := d.demand(i) if wired else 0.0
				out.users.append({"device": d, "w": w, "priority": d.priority, "shed": w > 0.0 and d.powered < 0.95}); out.used += w
			elif script in MAKERS or script == SHORE and d.supply(i) > 0.0:
				var w := d.supply(i) if wired else 0.0
				if script == "crank.gd" and w <= 0.0: break
				out.makers.append({"device": d, "w": w}); out.made += w
			else: continue                       # a transformer's two sides move power, they neither make nor use it
			break
	for n in s.nets: if n.type == Defs.NET_POWER and n.overload > 2.0: out.tight = maxf(out.tight, n.capacity())
	out.users.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.priority < b.priority or a.priority == b.priority and a.w > b.w)
	out.makers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.w > b.w)
	var flat := INF; var full := INF
	for r: Dictionary in _forward(s):
		flat = minf(flat, r.flat)
		if r.full < INF: full = r.full if full == INF else maxf(full, r.full)
	if out.made > out.used + 1.0 and full < flat: out.eta = full
	elif flat < INF: out.eta = -flat
	_power[s.get_instance_id()] = [Sim.time, s.devices.size(), out]
	return out

## Seconds the rooms stay breathable for one diver with every machine dead: whichever of oxygen and CO2 goes first.
static func air(s: Structure) -> float:
	var r := _rooms(s)
	if r.is_empty(): return 0.0
	return minf(r.o2 / _use(), r.co2_room / (_use() * Physiology.RQ))

## Every power circuit is dead: nothing made, nothing stored.
static func dark(s: Structure) -> bool:
	var p := power(s)
	return p.made < 1.0 and p.stored < 1.0 and not p.users.is_empty()

# ------------------------------------------------------------------------------------------------- inside
static func _cached(table: Dictionary, s: Structure) -> Variant:
	var e: Variant = table.get(s.get_instance_id())
	if e != null and Sim.time >= e[0] and Sim.time - e[0] < 1.0 and e[1] == s.devices.size(): return e[2]
	for k: int in table.keys(): if not is_instance_id_valid(k): table.erase(k)
	return null
static func _script(d: Device) -> String: return String(d.def.get("script", "")).get_file()
static func _wired(d: Device, i: int) -> bool: return d.net(i) != null and not d.net(i).lines.is_empty()
static func _works(d: Device) -> bool: return d.finished() and d.on and d.hp > 0.0 and (d.powered > 0.3 or float(d.def.get("watts", 0.0)) <= 0.0)
static func _line(id: String, label: String, eta: float, advice: String) -> Dictionary:
	return {"id": id, "label": label, "eta": eta, "level": 2 if eta < RED else (1 if eta < AMBER else 0), "advice": advice}
static func _add(out: Array[Dictionary], id: String, label: String, eta: float, advice: String) -> void:
	if eta <= HORIZON: out.append(_line(id, label, maxf(0.0, eta), advice))
static func _use() -> float: return Physiology.REST_O2 * Physiology.met(EXERTION) * Game.need_scale()
static func _lockers_hold(s: Structure, id: String) -> int: return Stores.count(null, Stores.of(s), id)
static func _find(s: Structure, script: String) -> Array[Device]:
	var out: Array[Device] = []
	for d: Device in s.devices.values(): if d.finished() and _script(d) == script: out.append(d)
	return out

## Dry rooms pooled: mol of O2 above what is safe, mol of CO2 they can still take, mean CO2. Empty when there are none.
static func _rooms(s: Structure) -> Dictionary:
	if s == null: return {}
	var o2 := 0.0; var co2_room := 0.0; var any := false
	for c in s.compartments:
		if c.flooded(): continue
		any = true
		var per := c.gas_volume() / (RATIO * c.temp)            # mol per kPa
		o2 += maxf(0.0, c.partial(Defs.Gas.O2) - LOW_O2) * per; co2_room += maxf(0.0, BAD_CO2 - c.partial(Defs.Gas.CO2)) * per
	return {"o2": o2, "co2_room": co2_room} if any else {}

static func _air(s: Structure, out: Array[Dictionary]) -> void:
	var r := _rooms(s)
	if r.is_empty(): return
	var use := _use(); var made := 0.0; var algae := 0.0
	for d in _find(s, "algae_tank.gd"): algae += float(d.get("_rate"))
	made += algae
	var cells := _find(s, "electrolyzer.gd")
	for d in cells:
		if _works(d) and d.room() != null and not d.call("drowned", d.room()): made += 0.1 * _electro_share(d)
	# oxygen in pipes and tanks counts only when something can let it out into a room
	var piped := 0.0; var open := false
	for d: Device in s.devices.values():
		if _script(d) in ["room_vent.gd", "passive_vent.gd"] and _works(d): open = true
	if open:
		for n in s.nets: if n.type == Defs.NET_GAS and not n.lines.is_empty(): piped += n.mix.n[Defs.Gas.O2]
	if made < use:
		var say := "Build an electrolyser."
		if not cells.is_empty(): say = "The electrolyser has no power." if cells.all(func(d: Device) -> bool: return not _works(d)) else "Turn the electrolyser up."
		_add(out, "oxygen", "Oxygen", (r.o2 + piped) / (use - made), say)
	# carbon dioxide: cartridges while a scrubber runs, the room itself when none does
	var co2 := use * Physiology.RQ - algae
	if co2 <= 0.0 or _find(s, "scrubber_amine.gd").any(_works): return
	var lime := _find(s, "scrubber_lime.gd"); var mol := 0.0
	for d in lime:
		if _works(d) and d.room() != null: mol += float(d.call("left")) + d.inventory().count("soda_lime") * 90.0
	if mol > 0.0:
		# what hangs in the air goes into the cartridge first, but lime that is nearly spent works slowly and leaves more hanging at the end
		var excess := 0.0
		for c in s.compartments: if not c.flooded(): excess += c.mix.n[Defs.Gas.CO2]
		excess -= co2 / (SWEEP * TIRED)
		_add(out, "scrubber", "Scrubber cartridge", (mol - excess) / co2 if mol > excess else mol / (excess * SWEEP), "Load a spare from the lockers." if _lockers_hold(s, "soda_lime") > 0 else "Bake coral lime into soda lime.")
		if mol < SPENT and not out.is_empty() and out[-1].id == "scrubber": out[-1].level = 2                 # as good as spent, however long the air hides it
		return
	var why := "Build a lime scrubber."
	if not lime.is_empty():
		var empty := lime.all(func(d: Device) -> bool: return float(d.call("left")) <= 0.0 and d.inventory().count("soda_lime") == 0)
		why = "Load a soda lime cartridge." if empty else "The scrubber has no power."
	_add(out, "co2", "Carbon dioxide", float(r.co2_room) / co2, why)

static func _electro_share(d: Device) -> float:
	return (load("res://sim/devices/electrolyzer.gd") as GDScript).call("gas_factor", float(d.settings.rate) * 0.01) * d.mod("rate")

## Drinking water and food: what is in the lockers, the pockets, the pipes and the diver, against what the diver gets through.
static func _needs(s: Structure, out: Array[Dictionary]) -> void:
	if s.kind != "base" or _rooms(s).is_empty(): return
	var player: Variant = Game.player if is_instance_valid(Game.player) else null
	var body: Variant = player.get("physio") if player else null
	if body == null: return                        # nobody to go thirsty
	var water := float(body.water); var food := float(body.food)
	var holds: Array = Stores.of(s)
	if player and player.get("inventory") is Inventory: holds = holds + [player.get("inventory")]
	for v: Inventory in holds:
		for slot in v.slots:
			if slot.is_empty(): continue
			var def := Registry.item(slot.id)
			water += maxf(0.0, float(def.get("water", 0.0))) * int(slot.count); food += maxf(0.0, float(def.get("food", 0.0))) * int(slot.count)
	var work := (0.75 + 0.5 * EXERTION) * Game.need_scale()
	var taps := _find(s, "water_tap.gd"); var desal := _find(s, "desalinator.gd"); var flowing := false; var say := "Build a desalinator, a tank and a tap."
	for tap in taps:
		var n := tap.net_named("water")
		if n == null: continue
		water += n.water * 1000.0 / 0.5 * float(Registry.item("water_bottle").get("water", 40.0))
		for d in desal: if d.net_named("water") == n and _works(d): flowing = true
	if not desal.is_empty(): say = "The desalinator has no power." if desal.all(func(d: Device) -> bool: return not _works(d)) else ("Put a tap on the water pipe." if taps.is_empty() else "Join the desalinator to the tap.")
	if not flowing: _add(out, "water", "Drinking water", water / (2.4 / 60.0 * work), say)
	var bars := 0.0
	for d in _find(s, "algae_tank.gd"): bars += float(d.get("_rate")) / 4.0 * float(Registry.item("algae_bar").get("food", 0.0))
	var eats := 1.7 / 60.0 * work - bars
	if eats > 0.0: _add(out, "food", "Food", food / eats, "Catch fish for the galley, or grow algae.")

## A boat that cannot blow its tanks cannot come up: for the boat itself, and for one lying at the base.
static func _boat_air(s: Structure, out: Array[Dictionary]) -> void:
	var boats: Array[Structure] = []
	if s.kind == "sub": boats.append(s)
	else:
		for d in _find(s, SHORE):
			var mate: Device = d.call("partner")
			if mate and mate.structure.kind == "sub": boats.append(mate.structure)
	for b in boats:
		for d in _find(b, "ballast.gd"):
			if not _wired(d, 1): continue
			for r: Dictionary in d.readouts():
				if r.key == "blows" and float(r.value) < 1.0:
					_add(out, "ballast", "Boat air", 0.0, "Fill the boat's air tank before you leave.")
					out[out.size() - 1].level = 1
					return

static func _battery(s: Structure, out: Array[Dictionary]) -> void:
	var found: Dictionary = {}
	for r: Dictionary in _forward(s):
		if found.is_empty() or r.flat < found.flat: found = r
	if found.is_empty() or found.flat > HORIZON: return
	var worst: float = found.flat
	var say := "The base uses more than it makes. Add a turbine."
	if not found.capable: say = "Nothing is charging it. Build a turbine or turn the crank."
	elif not found.battery: say = "Not enough now. Add a turbine or switch something off." if worst <= 0.0 else "Stops at slack tide. Add a battery."
	elif found.rate: say = "More is asked for than it gives at once. Run fewer machines, or add a battery."
	elif found.slack: say = "Flat at slack tide. Add a turbine or a bigger battery."
	elif found.work: say = "Then the workshop waits. Add a turbine."
	_add(out, "battery", "Battery" if found.battery else "Power", worst, say)
	if found.work and found.battery: out[out.size() - 1].level = mini(out[out.size() - 1].level, 1)       # the lamps and the air run on
	var p := power(s)
	if p.stored_max > 0.0 and p.stored < p.stored_max * 0.05 and out[out.size() - 1].level == 0: out[out.size() - 1].level = 1

## Every circuit run forward: [{flat, full, slack, battery, capable}].
static func _forward(s: Structure) -> Array:
	var had: Variant = _cached(_runs, s)
	if had != null: return had
	var out := []
	for c: Dictionary in _circuits(s):
		var r := _run(c)
		r.battery = not c.bats.is_empty(); r.capable = not c.makers.is_empty()
		out.append(r)
	_runs[s.get_instance_id()] = [Sim.time, s.devices.size(), out]
	return out

## Circuits joined by a closed breaker or transformer are counted as one. Only those with something drawing are kept.
## A maker is read once here so that the run forward is only arithmetic: [kind, W, position, current factor, s it lasts].
static func _circuits(s: Structure) -> Array[Dictionary]:
	var up := {}
	var find := func(n: Net) -> Net:
		while up.has(n): n = up[n]
		return n
	for d: Device in s.devices.values():
		if _script(d) != "transformer.gd" or not d.on or d.hp <= 0.0 or d.net(0) == null or d.net(1) == null: continue
		var a: Net = find.call(d.net(0)); var b: Net = find.call(d.net(1))
		if a != b: up[a] = b
	var by := {}
	for n in s.nets:
		if n.type != Defs.NET_POWER or n.lines.is_empty(): continue
		var root: Net = find.call(n)
		if not by.has(root): by[root] = {"bats": [], "users": [], "makers": [], "most": 0.0, "keep": Net.KEEP if s.kind != "sub" else 0.0}
		var c: Dictionary = by[root]; c.most += n.capacity()
		for p in n.ports:
			var d: Device = p[0]; var i: int = p[1]
			if not d.finished(): continue
			if d.is_battery(i): c.bats.append(d)
			elif float(d.def.get("watts", 0.0)) > 0.0:
				var w := d.demand(i)
				if w > 0.0:
					var busy: float = d.call("time_left") if _script(d) == "crafter.gd" else INF
					c.users.append([w, busy, d.priority == 2])
			elif _script(d) in MAKERS or _script(d) == SHORE:
				var m := _maker(d)
				if not m.is_empty(): c.makers.append(m)
	var out: Array[Dictionary] = []
	for c: Dictionary in by.values(): if not c.users.is_empty(): out.append(c)
	return out

enum { TIDE, SUN, STEADY }

## Empty when it gives nothing and will not without being mended or fed.
static func _maker(d: Device) -> Array:
	var health := clampf(d.hp * 1.5, 0.0, 1.0); var script := _script(d)
	if script in ["turbine.gd", "solar.gd", "fuel_cell.gd"] and d.call("fault") != "": return []
	match script:
		"turbine.gd":
			var site := float(d.get("_site"))
			return [TIDE, float(d.call("rated")) * health, d.world_pos(), (site if site > 0.0 else 1.0) * float(d.get("_wake")), INF]
		"solar.gd": return [SUN, 900.0 * float(d.call("depth_factor")) * health, Vector3.ZERO, 1.0, INF]
		"reactor.gd":
			var top := float(d.call("rated")) * float(d.settings.throttle) * 0.01
			if not d.on or d.state.scram or top * health <= 0.0: return []
			var fuel := float(d.state.fuel) + d.inventory().count("fuel_pellet") * 2.7e8
			return [STEADY, top * health, Vector3.ZERO, 1.0, fuel / (top * 3.0)] if fuel > 0.0 else []
		"fuel_cell.gd":
			if d.net(1) == null or d.net(2) == null: return []
			var top := float(d.call("rated")) * float(d.settings.limit) * 0.01 * health
			var fuel := minf(d.net(1).mix.n[Defs.Gas.H2], d.net(2).mix.n[Defs.Gas.O2] * 2.0) * 3530.0
			return [STEADY, top, Vector3.ZERO, 1.0, fuel / top] if top > 0.0 and fuel > 0.0 else []
		"crank.gd": return []                                # nobody is going to stand there all day
	var w := d.supply(0)
	return [STEADY, w, Vector3.ZERO, 1.0, INF] if w > 0.0 else []

## W a maker gives `t` seconds from now.
static func _made(m: Array, t: float) -> float:
	match int(m[0]):
		TIDE:
			var v := Ocean.current(m[2], Sim.time + t).length() * float(m[3])
			return 0.0 if v < 0.2 else float(m[1]) * minf(1.0, pow(v / 0.85, 3.0))
		SUN:
			var phase := fposmod((Sim.time + t) / Defs.DAY_LENGTH + 0.33, 1.0)
			return float(m[1]) * clampf(sin((phase - 0.25) * TAU) * 1.4 + 0.1, 0.02, 1.0)
	return float(m[1]) if t < float(m[4]) else 0.0

## Runs one circuit forward: {flat: s until something on it goes short, full: s until its batteries are full, slack: flat came at slack tide,
## rate: the batteries hold enough but cannot give it that fast, work: it is the workshop that goes short, at the share of the battery it never gets (Net.KEEP)}.
static func _run(c: Dictionary) -> Dictionary:
	var have := 0.0; var cap := 0.0; var out_w := 0.0; var in_w := 0.0
	for b: Device in c.bats:
		if not b.on or b.hp <= 0.0: continue
		var keep := float(b.settings.get("reserve", 0.0)) * 0.01 * b.battery_capacity()
		var mode := String(b.settings.get("mode", "Automatic"))
		if mode != "Charge only": have += maxf(0.0, b.battery_stored() - keep); out_w += float(b.def.get("rate", 3000.0))
		if mode != "Discharge only": in_w += float(b.def.get("rate", 3000.0)); cap += b.battery_capacity() - keep
		else: cap += maxf(0.0, b.battery_stored() - keep)
	var full := INF; var t := 0.0
	var steady := 0.0; var later := 0.0; var queued: Array = []        # only a fabricator's draw changes as time goes on
	for u: Array in c.users:
		if float(u[1]) != INF: queued.append(u); continue
		steady += float(u[0])
		if u[2]: later += float(u[0])
	while t <= HORIZON:
		var use := steady; var work := later; var bal := 0.0
		for u: Array in queued:
			var w := float(u[0]) if t < float(u[1]) else minf(float(u[0]), 15.0)
			use += w
			if u[2]: work += w
		for m: Array in c.makers: bal += _made(m, t)
		bal -= minf(use, c.most)
		if bal < -1.0:
			var held: float = cap * float(c.keep) if work > 50.0 else 0.0; var spare := maxf(0.0, have - held)
			if -bal > out_w or spare <= -bal * DT:
				var flat := t + (spare / -bal if -bal <= out_w else 0.0)
				var slack := false
				for m: Array in c.makers: if m[0] == TIDE and Ocean.current(m[2], Sim.time + flat).length() < 0.6: slack = true
				return {"flat": flat, "full": full, "slack": slack, "work": work > 50.0, "rate": -bal > out_w and have > held + 1.0}
			have += bal * DT
		else:
			have = minf(cap, have + minf(bal, in_w) * 0.95 * DT)
			if full == INF and cap > 0.0 and bal > 1.0 and have >= cap - 1.0: full = t + DT
		t += DT
	return {"flat": INF, "full": full, "slack": false, "work": false, "rate": false}
