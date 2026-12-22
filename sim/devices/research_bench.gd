extends "res://sim/devices/_machine.gd"
## Research bench: reads damaged data tapes, one at a time, into the next blueprint of the research pool (data/items/progress.gd),
## and into log fragments once the pool is read out. Tapes go in with the second use key, by its window or through its rack.
## It starts the next tape by itself while it has power and something is left to read.
const Progress := preload("res://data/items/progress.gd")
const ITEM := "data_tape"
const READ_TIME := 180.0                  ## s per tape at full power
const RACK := 6
const IDLE_WATTS := 12.0
const HEAT := 0.8                         ## share of the power left in the room as heat

var _rack := Inventory.new(RACK, "Tape rack")
var _left := -1                           ## plans and fragments still on tapes, refreshed once a second
var _left_t := 0.0

func _setup() -> void:
	priority = 2
	state = {"progress": 0.0, "reading": false, "read": 0, "last": "", "last_kind": ""}
func inventory() -> Inventory: return _rack

func on_use(player: Node, action: String) -> bool:
	if action != "alt_interact" or not ("inventory" in player) or player.inventory == null: return false
	var k := load_from(player.inventory)
	Events.toast.emit("%d %s in the rack." % [k, "tape" if k == 1 else "tapes"] if k > 0 else ("The tape rack is full." if player.inventory.count(ITEM) > 0 else "No data tapes on you."), "good" if k > 0 else "warn")
	return true
func use_text(action: String) -> String: return "Open" if action == "interact" else "Load tapes"

## Moves tapes from `inv` into the rack. Returns how many went.
func load_from(inv: Inventory) -> int:
	var k := 0
	while inv.count(ITEM) > 0 and _rack.room_for(ITEM):
		inv.remove(ITEM, 1); _rack.add(ITEM, 1); k += 1
	return k

func set_control(key: String, value: Variant) -> void:
	var p: Node = Game.player
	var pockets: Inventory = p.get("inventory") as Inventory if p and is_instance_valid(p) else null
	match key:
		"load":
			if pockets: var k := load_from(pockets); Events.toast.emit("%d %s in the rack." % [k, "tape" if k == 1 else "tapes"] if k > 0 else "No data tapes on you.", "good" if k > 0 else "warn")
		"unload":
			if pockets:
				var n := _rack.count(ITEM); var left := pockets.add(ITEM, n); _rack.remove(ITEM, n - left)
				if left > 0: Events.toast.emit("Your pockets are full.", "warn")
		_: settings[key] = value

func demand(_port: int) -> float:
	if fault() != "": return 0.0
	return float(def.get("watts", 300.0)) if state.reading else IDLE_WATTS

func tick(dt: float) -> void:
	active = false
	_left_t -= dt
	if _left_t <= 0.0 or _left < 0: _left_t = 1.0; _left = Progress.research_left()
	status = fault()
	if status != "": return
	status = power_fault()
	if status != "": return
	if not state.reading:
		if _left <= 0: status = "Nothing new on these tapes" if _rack.count(ITEM) > 0 else "Nothing left to read"; return
		if _rack.count(ITEM) <= 0: status = "Waiting for a tape"; return
		_rack.remove(ITEM, 1); state.reading = true; state.progress = 0.0
	active = true
	add_waste_heat(float(def.get("watts", 300.0)) * powered * HEAT * dt)
	state.progress += dt * powered / READ_TIME
	if powered < 0.95: status = "Low power"
	if state.progress >= 1.0: _finish()

## The tape is read: a plan if the pool has one, else a fragment, else noise.
func _finish() -> void:
	state.reading = false; state.progress = 0.0; state.read = int(state.read) + 1; _left_t = 0.0
	var r := Progress.next_research()
	match String(r.kind):
		"blueprint":
			state.last = "Blueprint: %s" % Progress.name_of(r.id); state.last_kind = "blueprint"
			Game.learn(r.id, Progress.TAPE_FROM)
		"log":
			var e := Progress.log_entry(r.id); state.last = "Fragment: %s" % str(e.get("title", "a log")); state.last_kind = "log"
			Progress.read_log(r.id)
		_:
			state.last = "Noise. Nothing on it."; state.last_kind = "none"
	if Sim.running: Sfx.play("craft_done", world_pos())

## A tape half read when the bench is taken apart goes back to the diver.
func on_removed() -> void:
	if not state.reading: return
	state.reading = false; state.progress = 0.0
	var p: Node = Game.player
	if p and is_instance_valid(p) and p.has_method("give"): p.call("give", ITEM, 1)

func readouts() -> Array:
	var left := _left if _left >= 0 else Progress.research_left()
	return [
		row("reading", "Reading", "Tape %d" % (int(state.read) + 1) if state.reading else "Nothing", "", "text"),
		row("progress", "This tape", float(state.progress) * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("time_left", "Done in", (1.0 - float(state.progress)) * READ_TIME if state.reading else 0.0, "s"),
		row("tapes", "Tapes in the rack", _rack.count(ITEM)),
		row("read", "Tapes read", int(state.read)),
		row("left", "Still on tapes", left, "", "number", {"warn": left <= 0}),
		row("last", "Last read", String(state.last) if String(state.last) != "" else "Nothing yet", "", "text"),
	]
func controls() -> Array:
	return [{"key": "load", "label": "Load tapes from your pockets", "type": "action"}, {"key": "unload", "label": "Take the tapes out", "type": "action"}]
