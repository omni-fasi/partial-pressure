extends Device
## Storage. The window shows inventory(); taking the locker down hands its contents to the player standing next to it.
const REACH := 12.0

var _inv: Inventory

func _setup() -> void: _inv = Inventory.new(int(def.get("slots", 24)), def.get("name", "Locker"))
func inventory() -> Inventory: return _inv

func used() -> int:
	var n := 0
	for s in _inv.slots:
		if not s.is_empty(): n += 1
	return n

func tick(_dt: float) -> void: status = "Full" if used() == _inv.slots.size() else ""

func readouts() -> Array:
	return [{"key": "used", "label": "Slots used", "value": used(), "unit": "", "kind": "bar", "min": 0, "max": _inv.slots.size()},
		{"key": "free", "label": "Slots free", "value": _inv.slots.size() - used(), "unit": ""}]

func on_removed() -> void:
	var p := Game.player
	if p == null or not is_instance_valid(p) or not p.has_method("give") or p.global_position.distance_to(world_pos()) > REACH: return
	for i in _inv.slots.size():
		var s := _inv.slots[i]
		if s.is_empty(): continue
		_inv.slots[i] = {}
		var bag: Variant = p.get("inventory")
		if s.has("meta") and bag is Inventory and (bag as Inventory).add(s.id, s.count, s.meta) == 0: continue
		p.call("give", s.id, s.count)
	_inv.changed.emit()
