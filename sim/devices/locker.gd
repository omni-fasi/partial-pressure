extends Device
## Storage. The window shows inventory(); taking the locker down hands its contents to the player standing next to it.
const REACH := 12.0
const WORDS: Array[String] = ["None", "Metal", "Parts", "Electrics", "Gas", "Food", "Finds", "Tools", "Spare"]

var _inv: Inventory

func _setup() -> void:
	settings = {"keep": ""}                ## the label: one of Stores.LABELS, "" for none
	_inv = Inventory.new(int(def.get("slots", 24)), def.get("name", "Locker"))
func inventory() -> Inventory: return _inv

func used() -> int:
	var n := 0
	for s in _inv.slots:
		if not s.is_empty(): n += 1
	return n

func tick(_dt: float) -> void: status = "Full" if used() == _inv.slots.size() else ""

func readouts() -> Array:
	return [{"key": "used", "label": "Slots used", "value": used(), "unit": "", "kind": "bar", "min": 0, "max": _inv.slots.size()},
		{"key": "free", "label": "Slots free", "value": _inv.slots.size() - used(), "unit": "", "hidden": _inv.slots.size() > used()}]

# ---- the label and putting things away ---------------------------------------------------------------------------
func controls() -> Array: return [{"key": "keep", "label": "Label", "type": "enum", "options": WORDS}]
func get_control(key: String) -> Variant:
	if key != "keep": return super.get_control(key)
	var w := Stores.label_of(self)
	return w if w != "" else "None"
func set_control(key: String, value: Variant) -> void:
	if key != "keep": super.set_control(key, value); return
	var w: String = WORDS[clampi(int(value), 0, WORDS.size() - 1)] if value is float or value is int else String(value)
	settings.keep = w if w in Stores.LABELS else ""
	if w == "None" and label in Stores.LABELS: label = ""          # an old typed name must not bring the label back

func use_text(action: String) -> String: return "Open" if action == "interact" else "Put everything away"
func on_use(player: Node, action: String) -> bool:
	if action != "alt_interact" or structure == null: return false
	var pockets: Variant = player.get("inventory")
	if not pockets is Inventory: return false
	var r := Stores.stow(pockets, structure, self)
	if r.moved > 0:
		# one sound either way: the sound system's own, if it listens for Events.stowed
		if not Events.stowed.get_connections().any(func(c: Dictionary) -> bool: return (c.callable as Callable).get_object() == Sfx): Sfx.play("stow", world_pos())
		Events.toast.emit("Put away %d thing%s in %d locker%s." % [r.moved, "" if r.moved == 1 else "s", r.lockers, "" if r.lockers == 1 else "s"], "good")
		return true
	var held := false
	for i in range(Stores.FIRST_SLOT, (pockets as Inventory).slots.size()):
		var slot: Dictionary = (pockets as Inventory).slots[i]
		if not slot.is_empty() and not Registry.item(slot.id).has("litres"): held = true
	Events.toast.emit("No room in the lockers." if held else "Nothing to put away. The hotbar stays with you.", "warn" if held else "info")
	return true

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
