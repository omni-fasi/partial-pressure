extends "res://sim/devices/_machine.gd"
## A fan that pushes room air through soda lime. One cartridge holds 90 mol of CO2; spares wait in the two slots behind it.

const CAPACITY := 90.0                    ## mol per cartridge
const AIR_FLOW := 0.26                    ## m3/s at full fan
const HEAT := 6000.0                      ## J per mol absorbed (compressed-time scale)
const ITEM := "soda_lime"

var rate := 0.0                           ## mol/s absorbed last step
var _spares := Inventory.new(2, "Spare cartridges")

func _setup() -> void:
	priority = 0
	settings = {"fan": 100.0}
	state = {"loaded": false, "used": 0.0}   ## used = mol absorbed by the cartridge in place

func inventory() -> Inventory: return _spares
func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	return standby_watts() if idle else maxf(standby_watts(), def.watts * settings.fan * 0.01)
func left() -> float: return maxf(0.0, CAPACITY - state.used) if state.loaded else 0.0

## Takes a fresh cartridge from the spares. The spent one is chalk and goes in the bin.
func _swap() -> bool:
	if not _spares.remove(ITEM, 1): return false
	state.loaded = true; state.used = 0.0
	return true

## Puts cartridges in by hand: first into the holder, then into the spare slots. Returns how many were taken.
func load_from(inv: Inventory, most := 1) -> int:
	var k := 0
	while k < most and inv.count(ITEM) > 0 and _spares.room_for(ITEM):
		inv.remove(ITEM, 1); _spares.add(ITEM, 1); k += 1
	if left() <= 0.0: _swap()
	return k

func on_use(player: Node, action: String) -> bool:
	if action != "alt_interact" or not ("inventory" in player): return false
	var inv: Inventory = player.inventory
	if inv == null: return false
	if inv.count(ITEM) == 0: Events.toast.emit("No soda lime cartridge on you.", "warn"); return true
	if load_from(inv) > 0: Sfx.play("valve", world_pos()); Events.toast.emit("Cartridge loaded.", "good")
	else: Events.toast.emit("The scrubber is full of spares.", "info")
	return true
func use_text(action: String) -> String: return "Open" if action == "interact" else "Load cartridge"

func tick(dt: float) -> void:
	var rested := idle
	rate = 0.0; idle = true
	if left() <= 0.0: _swap()
	if stopped(fault()): return
	var why := ""
	if not state.loaded: why = "No cartridge"
	elif left() <= 0.0: why = "Cartridge spent"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	if rested: status = ""; return
	var r := room()
	# lime slows down when it is nearly spent, and in the cold
	var bite := clampf(left() / (CAPACITY * 0.12), 0.25, 1.0) * clampf(remap(r.temp, 275.0, 285.0, 0.7, 1.0), 0.7, 1.0) * 0.95
	var swept: float = AIR_FLOW * settings.fan * 0.01 * powered * clampf(hp * 1.5, 0.0, 1.0) * dt / r.gas_volume()
	var got := minf(r.mix.n[Defs.Gas.CO2] * minf(swept * bite, 0.5), left())
	r.mix.remove(Defs.Gas.CO2, got)
	state.used += got
	rate = got / dt; flow = rate
	add_waste_heat(def.watts * settings.fan * 0.01 * powered * dt + got * HEAT)
	active = true
	status = "" if left() > CAPACITY * 0.1 else "Cartridge nearly spent"
	Hazards.spark(self, dt, 0.15)

func readouts() -> Array:
	var r := room(); var pct := left() / CAPACITY * 100.0
	return [
		row("cartridge", "Cartridge left", pct, "%", "bar", {"min": 0.0, "max": 100.0, "warn": pct < 15.0}),
		row("spares", "Spares inside", _spares.count(ITEM)),
		row("rate", "Taking out", rate * 60.0, "mol/min"),
		row("eta", "Lasts", Fmt.time(minf(left() / rate, 359999.0)) if rate > 0.0005 else "Not absorbing", "", "text"),
		row("co2", "CO2 in the room", r.partial(Defs.Gas.CO2) if r else 0.0, "kPa", "number", {"min": 0.0, "max": 4.0, "warn": r != null and r.partial(Defs.Gas.CO2) > 1.0}),
	]
func controls() -> Array: return [slider("fan", "Fan", 20.0, 100.0, 5.0, "%")]
