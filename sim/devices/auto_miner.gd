extends "res://sim/devices/_machine.gd"
## Drills ore out of the seabed under it into its hopper. What comes up depends on where it stands (WorldGen.ore_table).
const PERIOD := 9.0                       ## s per lump at full power
const SLOTS := 12
const MAX_GAP := 3.0                      ## m of water allowed between its foot and the ground
const IDLE_WATTS := 20.0

var _hopper: Inventory
var _table := {}
var _ground := -INF
var _full := false

func _setup() -> void:
	priority = 2
	state = {"progress": 0.0, "mined": 0}
	_hopper = Inventory.new(SLOTS, "Hopper")
func inventory() -> Inventory: return _hopper

func _survey() -> void:
	var p := world_pos()
	_ground = WorldGen.height(p.x, p.z); _table = WorldGen.ore_table(p.x, p.z)
func _why_not() -> String:
	if _table.is_empty(): _survey()
	var why := fault()
	return "No seabed under it" if why == "" and absf(world_pos().y - _ground) > MAX_GAP else why
func demand(_port: int) -> float:
	if hp <= 0.0 or _why_not() != "": return 0.0
	return IDLE_WATTS if _full else float(def.watts)

func tick(dt: float) -> void:
	active = false; status = _why_not()
	if status != "": return
	_full = not _table.keys().all(func(id: String) -> bool: return _hopper.room_for(id, 1))
	if _full: status = "Hopper is full"; return
	status = power_fault()
	if status != "": return
	active = true
	if powered < 0.95: status = "Low power"
	state.progress += dt * powered / PERIOD
	while state.progress >= 1.0:
		state.progress -= 1.0
		if _hopper.add(_pick(), 1) == 0: state.mined += 1

func _pick() -> String:
	var sum := 0.0
	for id in _table: sum += _table[id]
	var x := randf() * sum
	for id: String in _table:
		x -= _table[id]
		if x <= 0.0: return id
	return _table.keys()[0]

func use_text(action: String) -> String: return "Open" if action == "interact" else "Empty the hopper"
func on_use(player: Node, action: String) -> bool:
	if action != "alt_interact" or not player.has_method("give"): return false
	if _hopper.is_empty(): Events.toast.emit("The hopper is empty.", "info"); return true
	var bag: Variant = player.get("inventory")
	for i in _hopper.slots.size():
		if _hopper.slots[i].is_empty(): continue
		if bag is Inventory: _hopper.move(i, bag)          # what does not fit stays in the hopper
		else: player.call("give", _hopper.slots[i].id, _hopper.slots[i].count); _hopper.slots[i] = {}
	if not _hopper.is_empty(): Events.toast.emit("Your bag is full.", "warn")
	return true

func readouts() -> Array:
	if _table.is_empty(): _survey()
	var sum := 0.0; var names := []; var used := 0
	for id in _table: sum += _table[id]
	var ids := _table.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _table[a] > _table[b])
	for id: String in ids: names.append("%s %d%%" % [Registry.item_name(id), roundi(_table[id] / sum * 100.0)])
	for s in _hopper.slots: used += int(not s.is_empty())
	return [
		{"key": "ground", "label": "Ground", "value": ", ".join(names), "unit": "", "kind": "text"},
		{"key": "rate", "label": "Rate", "value": 60.0 / PERIOD * powered if active else 0.0, "unit": "a minute"},
		{"key": "hopper", "label": "Hopper", "value": 100.0 * used / SLOTS, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0, "warn": _full},
		{"key": "mined", "label": "Mined so far", "value": state.mined, "unit": ""},
	]
