extends "res://sim/devices/_machine.gd"
## Fills a cylinder from the pipe. The cylinder stays in the diver's hands: `bottle` is a reference to an inventory or suit slot
## and its meta.mix is changed in place. It lets go by itself when the diver walks off.

const MODES := ["Fill", "Empty into the room"]
const MOST := 3.0                         ## mol/s
const REACH := 4.5                        ## m of hose
const P_GAS := 1

var bottle: Dictionary = {}               ## the slot, {} when nothing is connected
var target_kpa: float:
	get: return settings.get("target_kpa", 20000.0)
	set(v): settings["target_kpa"] = v
var _cyl := Net.new()

func _setup() -> void: settings = {"target_kpa": 20000.0, "mode": MODES[0]}
func set_control(key: String, value: Variant) -> void:
	if key == "detach": detach()
	else: settings[key] = pick(MODES, value, settings.mode) if key == "mode" else value

static func is_bottle(slot: Dictionary) -> bool: return Registry.item(slot.get("id", "")).has("litres") if slot.has("id") else false
static func litres(slot: Dictionary) -> float: return Registry.item(slot.get("id", "")).get("litres", 12.0)
static func bottle_mix(slot: Dictionary) -> GasMix:
	var meta: Dictionary = slot.get("meta", {})
	return GasMix.from_data(meta.mix) if meta.has("mix") else GasMix.new()
static func bottle_pressure(slot: Dictionary) -> float: return bottle_mix(slot).pressure(litres(slot) / 1000.0)

func attach(slot: Dictionary) -> bool:
	if not is_bottle(slot): return false
	if not slot.has("meta"): slot["meta"] = {}
	if not slot.meta.has("mix"): slot.meta["mix"] = GasMix.new().to_data()
	bottle = slot; _held = false; idle = false
	return true
func detach() -> void: bottle = {}; _held = false

## Highest pressure this cylinder may be filled to here.
func goal() -> float: return minf(target_kpa, Registry.item(bottle.get("id", "")).get("max_kpa", 23000.0))

## The emptiest cylinder the player carries or wears.
func _pick_bottle(player: Node) -> Dictionary:
	var found: Array[Dictionary] = []
	if "suit" in player and player.suit and "gear" in player.suit:
		for k in ["tank", "tank2"]: found.append(player.suit.gear.get(k, {}))
	if "inventory" in player and player.inventory: found.append_array(player.inventory.slots)
	var best := {}; var low := INF
	for s in found:
		if not is_bottle(s): continue
		var p := bottle_pressure(s)
		if p < low: low = p; best = s
	return best

func on_use(player: Node, action: String) -> bool:
	if action != "alt_interact": return false
	if not bottle.is_empty(): detach(); Sfx.play("valve", world_pos()); return true
	var s := _pick_bottle(player)
	if s.is_empty(): Events.toast.emit("No cylinder on you.", "warn"); return true
	attach(s); Sfx.play("valve", world_pos())
	return true
func use_text(action: String) -> String:
	if action == "interact": return "Open"
	return "Connect cylinder" if bottle.is_empty() else "Disconnect cylinder"

func tick(dt: float) -> void:
	var rested := idle
	idle = true
	if not bottle.is_empty():
		if not is_bottle(bottle) or not bottle.has("meta"): detach()
		elif Game.player and is_instance_valid(Game.player) and Game.player.is_inside_tree() and Game.player.global_position.distance_to(world_pos()) > REACH: detach()
	if stopped(fault()): return
	if bottle.is_empty(): stopped("Ready. No cylinder connected"); return
	var r := room()
	_cyl.volume = litres(bottle) / 1000.0; _cyl.mix = bottle_mix(bottle)
	_cyl.mix.temp = lerpf(_cyl.mix.temp, r.temp, 1.0 - exp(-dt / 20.0))      # compression heat bleeds into the room
	if settings.mode == MODES[1]:
		flow = -maxf(0.0, equalise(_cyl, r, 0.0004, dt, true)) / dt
		active = flow < -0.001; status = "" if active else "Cylinder is empty"
		_write(); return
	var why := ""
	if not connected(P_GAS): why = "No gas pipe"
	elif reached(_cyl.pressure(), goal(), goal() * 0.01): why = "Full. Disconnect the cylinder"
	elif net(P_GAS).pressure() < 5.0: why = "Pipe is empty"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	if rested: status = ""; return
	flow = pump(net(P_GAS), _cyl, def.watts * powered * clampf(hp * 1.5, 0.0, 1.0), 0.2, MOST, dt, goal()) / dt
	active = flow > 0.001
	_write()
	add_waste_heat(def.watts * powered * dt)
	var lim := limits(net(P_GAS).mix)
	status = lim.bad if lim.bad != "" else ("" if powered > 0.95 else "Low power")
	Hazards.spark(self, dt, 0.2)

func _write() -> void:
	var d := _cyl.mix.to_data(); var a: Array = bottle.meta.mix
	for i in d.size(): a[i] = d[i]

## Where a mix can be breathed: {min_m, max_m, clear_m, bad}. bad = reason it must not be breathed at all.
static func limits(m: GasMix) -> Dictionary:
	var o2 := m.fraction(Defs.Gas.O2); var n2 := m.fraction(Defs.Gas.N2)
	var at := func(kpa: float, x: float) -> float: return INF if x < 1e-6 else maxf(0.0, (kpa / x - Defs.ATM) / Defs.RHO_G)
	var bad := ""
	if m.total() > 1e-6:
		if m.fraction(Defs.Gas.H2) > 0.005: bad = "Hydrogen in the mix. Do not breathe it"
		elif m.fraction(Defs.Gas.CO2) > 0.01: bad = "CO2 in the mix. Do not breathe it"
		elif o2 < 0.005: bad = "No oxygen in the mix"
	return {"min_m": at.call(16.0, o2), "max_m": at.call(140.0, o2), "clear_m": at.call(320.0, n2), "bad": bad}
static func limits_text(m: GasMix) -> String:
	if m.total() < 1e-6: return "Empty"
	var l := limits(m)
	if l.bad != "": return l.bad
	var t := "%d to %d m" % [ceili(l.min_m), int(minf(l.max_m, 999.0))]
	return t if l.clear_m >= l.max_m or l.clear_m > 900.0 else t + ", clear head to %d m" % int(l.clear_m)

func readouts() -> Array:
	var pipe := net(P_GAS); var pm := pipe.mix if pipe else GasMix.new()
	var out := [kpa_row("pipe", "Pipe", pipe), row("pipe_o2", "Oxygen in the pipe", pm.fraction(Defs.Gas.O2) * 100.0, "%"),
		row("pipe_use", "Pipe gas is good for", limits_text(pm), "", "text")]
	if bottle.is_empty(): return out + [row("bottle", "Cylinder", "None connected", "", "text")]
	var p := bottle_pressure(bottle); var bm := bottle_mix(bottle)
	out.append(row("bottle", "Cylinder", Registry.item_name(bottle.id), "", "text"))
	out.append(row("fill", "Cylinder pressure", p, "kPa", "bar", {"min": 0.0, "max": goal()}))
	out.append(row("bottle_use", "Cylinder is good for", limits_text(bm), "", "text"))
	out.append_array(gas_rows(bm, "bottle_", " in the cylinder"))
	return out
func controls() -> Array:
	return [{"key": "mode", "label": "Mode", "type": "enum", "options": MODES}, slider("target_kpa", "Fill to", 1000.0, 23000.0, 500.0, "kPa"),
		{"key": "detach", "label": "Disconnect cylinder", "type": "action"}]
