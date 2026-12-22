extends "res://sim/devices/_machine.gd"
## Drydock marker. Holds a new hull in clamps above itself while it is being built, puts together one of the yard's own designs if
## asked, and cuts the boat loose once the check list is satisfied. A cable and an air pipe on the marker reach the boat through
## the clamps: its batteries charge, its air tanks fill, and its rooms can be pumped dry before it has any power of its own.
const Plans := preload("res://vehicles/templates.gd")
const Start := preload("res://vehicles/boat_start.gd")
const OWN := "Own design"
const CLEAR := 1.9                             ## m between the marker and the lowest part of the hull
const PARTS_PER_S := 9.0
const SHORE_WATTS := 3000.0
const STANDBY := 6.0
const PUMP := 0.16                             ## m3/s of water out of the rooms
const PORTS := [
	{"type": "power", "name": "shore power", "pos": Vector3(0.22, 0.32, -0.42), "dir": Vector3(0, 0, -1)},
	{"type": "gas", "name": "shore air", "pos": Vector3(-0.02, 0.32, -0.42), "dir": Vector3(0, 0, -1)}]

var _asked := -100.0                           ## when launching was refused; asking again soon after does it anyway
var _want := 0.0
var _check_t := 0.0
var _list: Array = []
var _parts := 0.0

func _setup() -> void:
	settings = {"design": OWN, "shore": true}
	state = {"sub": 0, "first": true, "job": "", "step": 0, "made": {}, "drain": false}

func ports() -> Array: return PORTS
func wants_power(port: int) -> bool: return port == 0
func demand(port: int) -> float: return STANDBY + _want if port == 0 and on and hp > 0.0 else 0.0
func fault() -> String: return "Broken. Weld it." if hp <= 0.0 else ("Switched off" if not on else "")

func hull() -> Structure: return Sim.structures.get(state.sub)
func boat() -> SubBody: return SubBody.of(hull())
func _empty(s: Structure) -> bool: return s.panels.is_empty() and s.devices.is_empty()
func busy() -> bool: return state.job != ""

# ---- where the hull hangs
## Bow towards the front of the marker, middle of the footprint above it, clear of the ground everywhere.
func _berth(lo: Vector3, hi: Vector3) -> Transform3D:
	var w := structure.xform * xform; var b := Basis(Vector3.UP, atan2(w.basis.z.x, w.basis.z.z) + PI); var mid := (lo + hi) * 0.5; var top := w.origin.y
	for i in 5: for j in 5:
		var p := w.origin + b * Vector3(lerpf(lo.x, hi.x, i / 4.0) - mid.x, 0, lerpf(lo.z, hi.z, j / 4.0) - mid.z); top = maxf(top, WorldGen.height(p.x, p.z))
	return Transform3D(b, Vector3(w.origin.x, top + CLEAR - lo.y, w.origin.z) - b * Vector3(mid.x, 0, mid.z))

## "" when a hull of this size fits here, or what is in the way.
func _blocked(xf: Transform3D, lo: Vector3, hi: Vector3, skip: Structure) -> String:
	if (xf * Vector3(0, hi.y, 0)).y > -1.0: return "Too shallow here"
	if xf.origin.y + lo.y - world_pos().y > CLEAR + 3.5: return "The ground is too steep here"
	for s: Structure in Sim.structures.values():
		if s == skip: continue
		for c: Vector3i in s.cell_comp:
			var p := xf.affine_inverse() * (s.xform * Structure.cell_center(c))
			if p.x > lo.x - 1.8 and p.x < hi.x + 1.8 and p.y > lo.y - 1.5 and p.y < hi.y + 1.5 and p.z > lo.z - 1.8 and p.z < hi.z + 1.8: return "%s is in the way" % s.name
	return ""

func _new_hull(name_: String, lo: Vector3, hi: Vector3) -> String:
	var old := hull(); var xf := _berth(lo, hi); var why := _blocked(xf, lo, hi, old)
	if why != "": return why
	if old and _empty(old): Sim.remove_structure(old)
	var s := Sim.add_structure("sub", name_, xf); state.sub = s.uid
	var b := boat()
	if b: b.clamp_to(uid)
	return ""
func _fresh_name(base: String) -> String:
	var n := 1; var used := {}
	for s: Structure in Sim.structures.values(): used[s.name] = true
	while used.has("%s %d" % [base, n]): n += 1
	return "%s %d" % [base, n]

# ---- every step
func tick(dt: float) -> void:
	active = false; _want = 0.0
	if stopped(fault()): return
	if state.first:
		state.first = false; var why := _new_hull(_fresh_name("Boat"), Vector3.ZERO, Vector3.ONE * Defs.CELL)
		if why != "": Events.toast.emit("No room for a hull: %s." % why.to_lower(), "warn")
	var s := hull(); var b := boat()
	if s == null: state.sub = 0; state.job = ""; status = "No hull here"; return
	if b and not b.clamped: b.clamp_to(uid)
	if busy(): _assemble(s, dt); return
	if _empty(s): status = "Hull marked out above. Build on it"; return
	_check_t -= dt
	if _check_t <= 0.0 and b: _check_t = 0.5; _list = b.launch_check()
	_shore(s, dt)
	if state.drain: return
	for e: Dictionary in _list: if not e.ok: status = e.text; return
	status = "Ready to launch"

func _assemble(s: Structure, dt: float) -> void:
	var n: int = maxi(1, Plans.plan(state.job).parts.size()); active = true; _parts += PARTS_PER_S * dt; status = "Assembling, %d%%" % int(100.0 * state.step / n)
	if Plans.plan(state.job).parts.is_empty(): state.job = ""; return            # the design was thrown away while the yard was at work
	while _parts >= 1.0 and state.step < n:
		_parts -= 1.0; Plans.add_part(s, state.job, state.step, state.made)
		if int(state.step) % 7 == 0: Sfx.play("build", s.xform * Vector3(1.25, 1.25, 2.5), -6.0)
		state.step += 1
	if state.step < n: return
	Plans.fit_out(s, state.job); state.job = ""; state.made = {}; _check_t = 0.0
	Events.toast.emit("%s is ready. Launch it from the marker." % s.name, "good"); Sfx.play("ui_good", world_pos())

## Shore power into the batteries aboard, shore air into the tanks, pumps on flooded rooms.
func _shore(s: Structure, dt: float) -> void:
	if not settings.shore: return
	var space := 0.0; var bats: Array[Device] = []
	for d: Device in s.devices.values(): if d.is_battery(0) and d.battery_max_in(dt) > 1.0: bats.append(d); space += d.battery_max_in(dt)
	var got := maxf(0.0, _asked_watts * powered); var spare := got * dt
	if state.drain: spare = _drain(s, dt, spare)
	if space > 0.0: for d in bats: d.battery_apply(minf(spare, space * dt) * d.battery_max_in(dt) / space)
	_want = minf(SHORE_WATTS, space) if not state.drain else SHORE_WATTS
	_asked_watts = _want; active = got > 20.0
	if not connected(1): return
	for n in s.nets:
		if n.type == Defs.NET_GAS and n.volume > 0.5: flow = pump(net(1), n, 600.0 * powered, 0.4, 60.0, dt, 5400.0, 50.0) / dt; break
var _asked_watts := 0.0

func _drain(s: Structure, dt: float, joules: float) -> float:
	var left := false; var had := joules
	for c in s.compartments:
		if c.water <= 0.02 and c.pressure() > 60.0: continue
		var sea := s.sea_pressure_local(Vector3(0, c.y_min * Defs.CELL, 0)); left = true
		if powered < 0.05: status = "Pumps have no shore power"; continue
		var air: Net = net(1) if connected(1) else null
		if air == null or air.pressure() < sea + 20.0: status = "Shore air is below the sea pressure. Raise it to %s" % Fmt.bar(sea + 50.0) if air else "Pipe breathing gas to the marker first"; continue
		var q := minf(minf(PUMP * dt, had / (sea * 1000.0 / 60.0)), c.water)                       # pumps here run on a sixtieth of the real work
		had -= q * sea * 1000.0 / 60.0; c.water -= q; status = "Pumping %s dry" % c.name
		var room := c.gas_volume(); var need := maxf(0.0, sea - c.mix.pressure(room)) * room / (Defs.R * c.temp)
		c.add_gas(air.mix.take(minf(need, 60.0 * dt)))
		break
	if not left: state.drain = false; Events.toast.emit("%s is dry." % s.name, "good")
	return maxf(0.0, had)

# ---- the yard's orders
func set_control(key: String, value: Variant) -> void:
	match key:
		"build": _order(String(settings.design))
		"launch": _launch()
		"lay": _toast(_new_hull(_fresh_name("Boat"), Vector3.ZERO, Vector3.ONE * Defs.CELL))
		"haul": _toast(_haul())
		"drain": state.drain = not state.drain
		"design": settings.design = pick(_designs(), value, settings.design); Plans.forget(settings.design)
		"keep": _keep()
		"forget": _forget()
		_: super.set_control(key, value)
static func _designs() -> Array: return [OWN] + Plans.NAMES + Sets.kept()

## Draws up the hull in the clamps, so that it can be put together again here or in another game.
func _keep() -> void:
	var s := hull()
	if s == null or _empty(s) or busy(): return
	if s.name == OWN or Plans.NAMES.has(s.name): _toast("The yard has a design called %s already. Name the boat on its helm" % s.name); return
	var plan := Sets.capture(s); var again := Sets.kept().has(s.name)
	if (plan.get("parts", []) as Array).is_empty() or not Sets.keep(s.name, plan): _toast("Not kept. The yard has room for 12 designs, forget one first"); return
	Plans.forget(s.name); Events.toast.emit("%s is %s in the design list." % [s.name, "brought up to date" if again else "kept"], "good"); Sfx.play("ui_good", world_pos())
func _forget() -> void:
	var id := String(settings.design)
	if Plans.NAMES.has(id) or not Sets.kept().has(id): return
	Sets.forget(id); Plans.forget(id); settings.design = OWN; Events.toast.emit("The yard has thrown the design of %s away." % id, "info")
func _toast(why: String) -> void: if why != "": Events.toast.emit(why + ".", "warn"); Sfx.play("ui_error", world_pos())

func _order(id: String) -> void:
	var s := hull()
	if busy() or not Plans.exists(id): return
	Plans.forget(id)
	if s and not _empty(s): _toast("There is a hull in the clamps already"); return
	var bill := Plans.cost(id); var short := _short(bill)
	if short != "": _toast(short); return
	var p := Plans.plan(id); var why := _new_hull(_fresh_name(id), p.lo, p.hi)
	if why != "": _toast(why); return
	_pay(bill); state.job = id; state.step = 0; state.made = {}; _parts = 0.0
	Events.toast.emit("The yard starts on %s." % hull().name, "info")

## Pockets first, then every locker of the base this marker belongs to.
func _pockets() -> Inventory: return Game.player.inventory if Game.player and is_instance_valid(Game.player) and Game.player.get("inventory") is Inventory else null
func _short(bill: Dictionary) -> String:
	if Game.creative: return ""
	var out: Array[String] = []; var short := Stores.missing(_pockets(), Stores.of(structure), bill)
	for id: String in short: out.append("%d %s" % [short[id], Registry.item_name(id).to_lower()])
	return "" if out.is_empty() else "Missing " + ", ".join(out)
func _pay(bill: Dictionary) -> void: if not Game.creative: Stores.pay(_pockets(), Stores.of(structure), bill)

func _launch() -> void:
	var b := boat()
	if b == null or busy() or _empty(hull()): _toast("There is nothing to launch"); return
	_list = b.launch_check()
	var bad: Array = _list.filter(func(e: Dictionary) -> bool: return not e.ok)
	if not bad.is_empty() and Sim.time - _asked > 10.0:
		_asked = Sim.time; _toast("%s: %s. Launch again to cut it loose anyway" % [bad[0].label, String(bad[0].text).to_lower().trim_suffix(".")]); return
	_release()
	if bad.is_empty(): Events.toast.emit("%s is loose. Go aboard and start her." % b.structure.name, "good")

func _release() -> void:
	var b := boat(); state.sub = 0; state.job = ""; state.drain = false; _asked = -100.0
	if b: b.launch(); Start.put_to_sleep(b)

## Pulls the nearest boat back into the clamps.
func _haul() -> String:
	if hull() and not _empty(hull()): return "There is a hull in the clamps already"
	var best: SubBody = null; var bd := 22.0
	for s: Structure in Sim.structures.values():
		var b := SubBody.of(s)
		if b == null or b.clamped or b.is_docked() or s.panels.is_empty(): continue
		var d := (s.xform * ((b._lo + b._hi) * 0.5)).distance_to(world_pos())
		if d < bd: bd = d; best = b
	if best == null: return "No boat within 22 m"
	if best.velocity.length() > 1.5: return "%s is moving too fast" % best.structure.name
	var lo := best._lo - Vector3(0.6, 0, 0.6); lo.y = best._low; var hi := best._hi + Vector3(0.6, 0.6, 0.6); var xf := _berth(lo, hi)
	var why := _blocked(xf, lo, hi, best.structure)
	if why != "": return why
	if hull(): Sim.remove_structure(hull())
	if best.helm and best.helm.state.started: best.helm.state.ran = true          # she has sailed: launching her again asks for nothing
	best.haul(xf, uid); state.sub = best.structure.uid; _check_t = 0.0
	return ""

func on_removed() -> void:
	var s := hull()
	if s == null: return
	if _empty(s): Sim.remove_structure(s); state.sub = 0
	else: _release()

## What the painted board on the marker shows: {name, now, lines: [{ok, text}]}. The same words as the window.
func board() -> Dictionary:
	var s := hull()
	if s == null: return {"name": "No hull", "now": "", "lines": []}
	if busy(): return {"name": s.name, "now": status, "lines": []}
	if _empty(s): return {"name": "Empty berth", "now": "Build above", "lines": []}
	return {"name": s.name, "now": "Ready to launch" if not _list.is_empty() and _list.all(func(e: Dictionary) -> bool: return e.ok) else "Still to do", "lines": _list}

# ---- the window
func use_text(action: String) -> String:
	if action == "interact": return "Open"
	var s := hull()
	return "Launch" if s and not _empty(s) and not busy() else ""
func on_use(_player: Node, action: String) -> bool:
	if action != "alt_interact" or use_text(action) == "": return false
	_launch(); return true

func readouts() -> Array:
	var s := hull(); var out := [row("hull", "In the clamps", "Nothing" if s == null else ("An empty berth" if _empty(s) else s.name), "", "text")]
	if busy():
		out.append(row("progress", "Assembled", 100.0 * state.step / Plans.plan(state.job).parts.size(), "%", "bar", {"min": 0.0, "max": 100.0})); return out
	if s and not _empty(s): for e: Dictionary in _list: out.append(row(e.key, e.label, e.text, "", "text", {"warn": not e.ok}))
	elif Plans.exists(settings.design):
		out.append(row("about", settings.design, Plans.ABOUT.get(settings.design, "Your own design."), "", "text"))
		out.append(row("cost", "Cost", Fmt.cost(Plans.cost(settings.design)), "", "text", {"warn": _short(Plans.cost(settings.design)) != ""}))
	if s and not _empty(s): out.append(row("shore", "Shore power", _asked_watts * powered, "W"))
	return out
func controls() -> Array:
	var s := hull(); var out: Array = []
	if busy(): return out
	if s == null or _empty(s):
		out.append({"key": "design", "label": "Design", "type": "enum", "options": _designs()})
		if Plans.exists(settings.design): out.append({"key": "build", "label": "Assemble it here", "type": "action"})
		elif s == null: out.append({"key": "lay", "label": "Lay a new hull", "type": "action"})
		if Plans.exists(settings.design) and not Plans.NAMES.has(settings.design): out.append({"key": "forget", "label": "Forget this design", "type": "action"})
		out.append({"key": "haul", "label": "Haul in the nearest boat", "type": "action"})
	else:
		out.append({"key": "launch", "label": "Launch", "type": "action"})
		out.append({"key": "drain", "label": "Stop the pumps" if state.drain else "Pump the rooms dry", "type": "action"})
		out.append({"key": "shore", "label": "Shore power and air", "type": "toggle"})
		out.append({"key": "keep", "label": "Keep this design", "type": "action"})
	return out
