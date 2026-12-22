extends "res://sim/devices/locker.gd"
## Six hooks on a wall for machine parts. A locker labelled Parts that takes nothing else.

class Hooks extends Inventory:
	func add(id: String, n := 1, meta: Dictionary = {}) -> int:
		return super.add(id, n, meta) if Assembly.part_type(id) != "" else n

func _setup() -> void:
	settings = {"keep": "Parts"}
	_inv = Hooks.new(int(def.get("slots", 6)), def.get("name", "Parts rack"))
	_inv.changed.connect(_hand_back)
func controls() -> Array: return []
## It opens like any locker; the window is picked by script name, so it is asked for here.
func on_use(player: Node, action: String) -> bool:
	if action != "interact": return super.on_use(player, action)
	if Game.ui == null or not Game.ui.has_method("open"): return false
	Game.ui.call("open", "container", {"device": self})
	return true
func set_control(_key: String, _value: Variant) -> void: pass
func readouts() -> Array:
	return [{"key": "used", "label": "Hooks used", "value": used(), "unit": "", "kind": "bar", "min": 0, "max": _inv.slots.size()}]

## Dragging can swap something else onto a hook: it goes straight back to the diver.
func _hand_back() -> void:
	for i in _inv.slots.size():
		var s := _inv.slots[i]
		if s.is_empty() or Assembly.part_type(s.id) != "": continue
		var p := Game.player
		if p == null or not is_instance_valid(p) or not p.has_method("give"): return
		_inv.slots[i] = {}
		var bag: Variant = p.get("inventory")
		if not (s.has("meta") and bag is Inventory and (bag as Inventory).add(s.id, s.count, s.meta) == 0): p.call("give", s.id, s.count)
		Events.toast.emit("The rack holds parts only.", "info")
