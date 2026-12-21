extends "res://sim/devices/_machine.gd"
## Docking collar. Bolts around a pressure door from outside. Two collars that meet lock together, pump the tunnel dry, let the
## rooms behind them come to one pressure and open both doors. While mated they also join the two electric circuits.
## The boat's collar leads; the other end only mirrors it. SubBody does the flying (see its magnets).
enum Phase { FREE, MATED, OPEN, CASTING }
const TUNNEL_TIME := 1.6
const GENTLE := 45.0                           ## kPa of difference that is equalised without asking
const VALVE := 0.010                           ## m2
const PASSAGE := 0.8                           ## m2 both ways once the doors stand open
const RATED := 10500.0                         ## kPa the shut collar cover holds, so the door behind it does not limit the boat
const MAX_WATTS := 40000.0
const CHARGE := 6000.0                         ## W that go into the batteries of a moored boat

var watts := 0.0                               ## carried now, + means into this structure
var _dem := 0.0
var _sup := 0.0
var _got := 0.0
var _sent := 0.0
var _want := 0.0
var _key := Vector4i.MAX
var _watch := 0.0
var _hooked: Array = []                        ## structures whose rooms we listen to while the doors are open
var _warned := -100.0

func _setup() -> void:
	settings = {"auto": true}
	state = {"mate": "", "docked": false, "lead": false, "phase": Phase.FREE, "t": 0.0, "go": false, "buffer": 0.0}

# ---- geometry
## The mating plane in hull space, +Z pointing out.
func face() -> Transform3D: return xform * Transform3D(Basis.IDENTITY, Vector3(0, 0, (def.get("size", Vector3.ONE) as Vector3).z))
func inner_cell() -> Vector3i: return Structure.cell_of(xform * Vector3(0, 0, -0.4))
func outer_cell() -> Vector3i: return inner_cell() + Vector3i(xform.basis.z.round())
func behind() -> Compartment: return structure.cell_comp.get(inner_cell())
func door() -> Panel3:
	if _key == Vector4i.MAX: _key = Structure.face_key(inner_cell(), Vector3i(xform.basis.z.round()))
	var p: Panel3 = structure.panels.get(_key)
	return p if p and p.type.begins_with("door") else null

func partner() -> Device:
	if state.mate == "": return null
	var p: PackedStringArray = String(state.mate).split(":"); var s: Structure = Sim.structures.get(int(p[0]))
	var d: Device = s.devices.get(int(p[1])) if s else null
	return d if d and d.hp > 0.0 and d.state.get("mate", "") == address() else null
func address() -> String: return "%d:%d" % [structure.uid, uid]
func free_to_mate() -> bool: return structure != null and hp > 0.0 and on and state.mate == "" and door() != null
func casting() -> bool: return state.phase == Phase.CASTING
func ready_to_part() -> bool: return state.phase == Phase.CASTING and state.t <= 0.0

# ---- mating
func mate(o: Device) -> void:
	for e: Array in [[self, o, true], [o, self, false]]:
		var d: Device = e[0]; d.state.mate = e[1].address(); d.state.docked = true; d.state.lead = e[2]; d.state.phase = Phase.MATED; d.state.t = TUNNEL_TIME; d.state.go = false; d.state.buffer = 0.0; d.state.told = false
	_lock(true); Sfx.play("relay", world_pos())

## Asks to part: shuts both doors, then SubBody lets go. Returns "" or why not.
func cast_off() -> String:
	if state.mate == "": return "Not docked"
	if state.phase == Phase.CASTING: return ""
	var o := partner()
	if o and not state.lead: return o.cast_off()
	if state.phase == Phase.OPEN:
		if _someone_between(): return "Somebody is standing in the collar"
		for d: Device in [self, o]:
			var p: Panel3 = d.door() if d else null
			if p and p.ruptured and Sim.time - _warned > 8.0: _warned = Sim.time; return "A door is torn and will not shut. Cast off again to do it anyway"
	_doors(false); _bridge(false); state.phase = Phase.CASTING; state.t = 1.3
	if o: o.state.phase = Phase.CASTING
	return ""

func part() -> void:
	_bridge(false); var o := partner()
	for d: Device in [self, o]:
		if d == null: continue
		if d.structure: d._lock_one(false)
		d.state.mate = ""; d.state.docked = false; d.state.lead = false; d.state.phase = Phase.FREE; d.state.go = false; d.state.buffer = 0.0; d._dem = 0.0; d._sup = 0.0; d.watts = 0.0

func _someone_between() -> bool:
	var p := Game.player
	if p == null or not is_instance_valid(p) or not p.is_inside_tree(): return false
	var l := (structure.xform * face()).affine_inverse() * (p.global_position + Vector3.UP * 0.6)
	return absf(l.x) < 1.2 and absf(l.y) < 1.4 and absf(l.z) < 0.95

func on_removed() -> void:
	if state.mate != "": _doors(false); part()
	_strengthen(true)

func _lock_one(yes: bool) -> void:
	var p := door()
	if p and p.locked != yes: p.locked = yes; structure.panel_changed.emit(_key)
func _lock(yes: bool) -> void:
	var o := partner(); _lock_one(yes)
	if o: o._lock_one(yes)
func _doors(open: bool) -> void:
	for d: Device in [self, partner()]:
		if d == null or d.structure == null: continue
		var p: Panel3 = d.door()
		if p == null: continue
		p.locked = false
		if p.open != open: d.structure.set_open(d._key, open)
		if not open: d._lock_one(true)

## While the doors stand open the space in the collars belongs to the rooms behind them: people in it breathe, the sea does not get in.
func _bridge(yes: bool) -> void:
	for s: Structure in _hooked: if s.compartments_changed.is_connected(_rebridge): s.compartments_changed.disconnect(_rebridge)
	_hooked.clear()
	for d: Device in [self, partner()]:
		if d == null or d.structure == null: continue
		var s: Structure = d.structure; var c: Vector3i = d.outer_cell(); var was: Compartment = s.cell_comp.get(c)
		if yes: d._span(); _hooked.append(s)
		elif was and not was.cells.has(c): s.cell_comp.erase(c)
		s._openings_dirty = true; s.compartments_changed.emit()
	for s: Structure in _hooked: s.compartments_changed.connect(_rebridge)
func _rebridge() -> void: for d: Device in [self, partner()]: if d and d.structure: d._span()
func _span() -> void:
	var r := behind(); var c := outer_cell()
	if r and structure.cell_comp.get(c) == null: structure.cell_comp[c] = r; structure._openings_dirty = true
	elif r == null and structure.cell_comp.has(c) and not (structure.cell_comp[c] as Compartment).cells.has(c): structure.cell_comp.erase(c); structure._openings_dirty = true
## After loading: the doors are already open, so the bridge must be there before the first step.
func relink() -> void:
	if state.lead and state.phase == Phase.OPEN: _bridge(true)

# ---- power
func demand(_port: int) -> float: return (float(def.get("watts", 50.0)) if on and hp > 0.0 and state.mate != "" else 2.0) + _dem
func supply(_port: int) -> float: return _sup
func on_supply_used(_port: int, f: float) -> void: _sent = f
func set_powered(_port: int, f: float) -> void: powered = f; _got = f

## Makes both circuits behave like one, a step late, with a small buffer so that no energy appears or vanishes.
func _couple(o: Device, dt: float) -> void:
	var a := net(0); var b: Net = o.net(0)
	var got: float = (_dem * _got + o._dem * o._got) * dt; var sent: float = (_sup * _sent + o._sup * o._sent) * dt
	state.buffer = maxf(0.0, state.buffer + got - sent)
	watts = lerpf(watts, _sup * _sent - _dem * _got, 0.3); o.watts = -watts
	var gave := [_dem, o._dem]; var offered := [_sup, o._sup]
	_dem = 0.0; _sup = 0.0; o._dem = 0.0; o._sup = 0.0
	if a == null or b == null or a.lines.is_empty() or b.lines.is_empty() or not on or not o.on: _want = 0.0; return
	var ideal := clampf(_balance(a, b, gave, offered, dt) - _top_up(a, b, o), -MAX_WATTS, MAX_WATTS)
	_want = lerpf(_want, ideal, 0.5) if absf(ideal - _want) > 0.5 else ideal
	var w := absf(_want); var from: Device = self if _want > 0.0 else o; var to: Device = o if _want > 0.0 else self
	from._dem = clampf(w - (state.buffer / dt - w) * 0.5, 0.0, MAX_WATTS); to._sup = clampf(state.buffer / dt, 0.0, MAX_WATTS)

## A moored boat fills its batteries from the base as long as the base has some to spare; two boats share.
func _top_up(a: Net, b: Net, o: Device) -> float:
	if a.stored_max <= 0.0 or b.stored_max <= 0.0: return 0.0
	var fa := a.stored / a.stored_max; var fb := b.stored / b.stored_max
	if o.structure.kind == "sub": return CHARGE * clampf((fb - fa) * 10.0, -1.0, 1.0)
	return CHARGE * clampf((0.98 - fa) * 20.0, 0.0, 1.0) * clampf((fb - 0.25) * 20.0, 0.0, 1.0)

## Watts from a to b that one joined circuit would carry.
static func _balance(a: Net, b: Net, gave: Array, offered: Array, dt: float) -> float:
	var ga := maxf(0.0, a.supply - offered[0]); var gb := maxf(0.0, b.supply - offered[1]); var da := maxf(0.0, a.demand - gave[0]); var db := maxf(0.0, b.demand - gave[1])
	var oa := 0.0; var ia := 0.0; var ob := 0.0; var ib := 0.0
	for p in a.ports: if p[0].is_battery(p[1]): oa += p[0].battery_max_out(dt); ia += p[0].battery_max_in(dt)
	for p in b.ports: if p[0].is_battery(p[1]): ob += p[0].battery_max_out(dt); ib += p[0].battery_max_in(dt)
	var g := ga + gb; var d := da + db
	if g >= d:
		var ch := minf(g - d, ia + ib); var used := (d + ch) / g if g > 0.0 else 0.0
		return db + (ch * ib / (ia + ib) if ia + ib > 0.0 else 0.0) - gb * used
	var bat := minf(d - g, oa + ob)
	return db * (g + bat) / d - gb - (bat * ob / (oa + ob) if oa + ob > 0.0 else 0.0)

# ---- every step
func tick(dt: float) -> void:
	_watch -= dt
	if _watch <= 0.0: _watch = 1.0; _strengthen()
	active = state.docked
	if hp <= 0.0:
		status = "Broken. Weld it."
		if state.mate != "": _doors(false); part()
		return
	if state.mate == "":
		status = "Needs a pressure door behind it" if door() == null else ("Switched off" if not on else ("No power. Short reach" if powered < 0.05 else ""))
		return
	var o := partner()
	if o == null: _doors(false); part(); return
	if not state.lead: return                         # the other end does the work and sets our status
	_couple(o, dt)
	state.t = maxf(0.0, state.t - dt); o.state.t = state.t; o.state.phase = state.phase
	match int(state.phase):
		Phase.MATED: status = _match_up(o, dt)
		Phase.OPEN: status = _flow_through(o, dt)
		Phase.CASTING: status = "Letting go"
	o.status = status

## Level of water above the door sill, m. Both doors share one height in the world.
static func _over_sill(d: Device, r: Compartment) -> float: return maxf(0.0, r.level() - (d.xform.origin.y - 1.1)) if r.water > 0.001 else 0.0

func _match_up(o: Device, dt: float) -> String:
	if state.t > 0.0: return "Pumping the tunnel dry"
	var a := behind(); var b: Compartment = o.behind()
	if a == null: return "The room behind this collar is not sealed"
	if b == null: return "The room behind the other collar is not sealed"
	var wa := _over_sill(self, a); var wb := _over_sill(o, b)
	if maxf(wa, wb) > 0.05 and absf(wa - wb) > 0.05 and not state.go: return "%s is flooded. Open anyway from the collar" % (a.name if wa > wb else b.name)
	if a.flooded() or b.flooded():
		if not state.go: return "Flooded on both sides"
	var dp := absf(a.pressure() - b.pressure())
	if dp > GENTLE and not state.go or not settings.auto and not state.go:
		if not state.get("told", false): state.told = true; Events.toast.emit("Docked. %s here, %s there. Use the collar to equalise." % [Fmt.bar(a.pressure()), Fmt.bar(b.pressure())], "info")
		return "%s here, %s there. Equalise from the collar" % [Fmt.bar(a.pressure()), Fmt.bar(b.pressure())]
	state.go = state.go or dp > 2.0
	if not a.flooded() and not b.flooded(): equalise(a, b, VALVE, dt)
	if dp < 2.0 or a.flooded() or b.flooded(): _open_up(o); return ""
	return "Equalising, %s to go" % Fmt.kpa(dp)

func _open_up(o: Device) -> void:
	state.phase = Phase.OPEN; o.state.phase = Phase.OPEN; state.go = false
	_bridge(true); _doors(true); _lock(false)
	Sfx.play("ui_good", world_pos()); Events.toast.emit("Collar open. Walk through.", "good")

func _flow_through(o: Device, dt: float) -> String:
	var p := door(); var q: Panel3 = o.door(); var a := behind(); var b: Compartment = o.behind()
	if p == null or q == null or a == null or b == null: return "The room behind a collar is no longer sealed"
	if not ((p.open or p.ruptured) and (q.open or q.ruptured)): flow = 0.0; return "Door shut"
	if a.flooded() and b.flooded(): return "Flooded"
	flow = equalise(a, b, PASSAGE, dt) / dt
	var wa := _over_sill(self, a); var wb := _over_sill(o, b); var d := wa - wb
	if absf(d) > 0.004:                                  # water runs over the sill until it stands level
		var src := a if d > 0.0 else b; var dst := b if d > 0.0 else a
		var most := absf(d) * 0.35 / (1.0 / maxf(a.surface_area(), 1.0) + 1.0 / maxf(b.surface_area(), 1.0))
		var m3 := minf(minf(1.6 * maxf(wa, wb) * sqrt(absf(d)) * dt, most), minf(src.water, dst.volume - dst.water))
		var t := src.temp; dst.add_water(src.remove_water(m3), t)
	if not a.flooded() and not b.flooded():              # people and fans stir the air through the opening
		var v := 1.1 * dt; var ma := a.mix.take_fraction(minf(0.3, v / a.gas_volume())); var mb := b.mix.take_fraction(minf(0.3, v / b.gas_volume()))
		a.add_gas(mb); b.add_gas(ma)
	return ""

## The shut collar carries the sea for the door behind it.
func _strengthen(gone := false) -> void:
	var p := door()
	if p == null: return
	var want := not gone and hp > 0.3
	if want and float(p.def.rating) < RATED: p.def = p.def.duplicate(); p.def.rating = RATED
	elif not want and float(p.def.rating) >= RATED: p.def = Registry.panel(p.type)

# ---- people
func use_text(action: String) -> String:
	if state.mate == "": return "Open" if action == "interact" else ""
	if action == "alt_interact": return "Cast off" if state.phase != Phase.CASTING else ""
	return "Equalise and open" if state.phase == Phase.MATED and not _lead().state.go else "Open"
func _lead() -> Device:
	var o := partner()
	return self if state.lead or o == null else o
func on_use(player: Node, action: String) -> bool:
	if state.mate == "": return false
	if action == "alt_interact": set_control("cast_off", true); return true
	if state.phase != Phase.MATED or _lead().state.go: return false
	var risk := _risk(player)
	if risk != "" and Sim.time - _warned > 7.0: _warned = Sim.time; Events.toast.emit(risk + " Use again to do it anyway.", "warn"); return true
	set_control("equalise", true)
	return true

## The gas in this person's blood would not like the pressure both rooms end up with.
func _risk(player: Node) -> String:
	var o := partner(); var a := behind(); var b: Compartment = o.behind() if o else null
	if a == null or b == null: return ""
	var end := (a.pressure() * a.gas_volume() + b.pressure() * b.gas_volume()) / (a.gas_volume() + b.gas_volume())
	var body: Variant = player.get("physio") if player else null
	if body is Object and body.has_method("ceiling_kpa") and float(body.call("ceiling_kpa")) > end + 3.0: return "Pressure would drop to %s. You would get the bends." % Fmt.bar(end)
	return ""

func set_control(key: String, value: Variant) -> void:
	match key:
		"equalise": if state.phase == Phase.MATED: _lead().state.go = true; Sfx.play("valve", world_pos())
		"cast_off":
			var why := cast_off()
			if why != "": Events.toast.emit(why + ".", "warn")
		_: super.set_control(key, value)

func readouts() -> Array:
	var o := partner(); var a := behind(); var b: Compartment = o.behind() if o else null
	var names := {Phase.FREE: "Free", Phase.MATED: "Mated, doors shut", Phase.OPEN: "Open", Phase.CASTING: "Letting go"}
	var out := [row("mated", "Collar", names[int(state.phase)], "", "text"), row("here", "Behind this one", a.pressure() if a else outside_pressure(), "kPa", "pressure")]
	if o:
		out.append(row("there", "Behind the other", b.pressure() if b else o.outside_pressure(), "kPa", "pressure"))
		out.append(row("watts", "Power coming in", watts, "W"))
	return out
func controls() -> Array:
	var out := [{"key": "auto", "label": "Open by itself when pressures are close", "type": "toggle"}]
	if state.mate != "":
		if state.phase == Phase.MATED: out.append({"key": "equalise", "label": "Equalise and open", "type": "action"})
		out.append({"key": "cast_off", "label": "Cast off", "type": "action"})
	return out
