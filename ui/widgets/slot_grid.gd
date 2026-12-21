extends GridContainer
## A grid of slots over an inventory. Forwards the slots' signals.
signal picked(slot: Control)
signal quick(slot: Control)
signal used(slot: Control)
const Slot := preload("res://ui/widgets/slot.gd")
var views: Array[Control] = []
func setup(inv: Inventory, per_row: int, px := 68.0, from := 0, to := -1, opts := {}) -> void:
	UITheme.clear(self); views.clear(); columns = per_row
	add_theme_constant_override("h_separation", 6); add_theme_constant_override("v_separation", 6)
	for i in range(from, inv.slots.size() if to < 0 else to):
		var s := Slot.make(inv, i, px)
		for k in opts: s.set(k, opts[k])
		s.picked.connect(func(x: Control) -> void: picked.emit(x)); s.quick.connect(func(x: Control) -> void: quick.emit(x)); s.used.connect(func(x: Control) -> void: used.emit(x))
		add_child(s); views.append(s)
