class_name Inventory
extends RefCounted
## Slot inventory used by the player, lockers, fabricators and wrecks. A slot is {} or {id, count, meta?}.
signal changed()

var slots: Array[Dictionary] = []
var title := "Storage"

func _init(size := 20, title_ := "Storage") -> void:
	title = title_
	slots.resize(size)
	for i in size: slots[i] = {}

func count(id: String) -> int:
	var n := 0
	for s in slots:
		if s.get("id", "") == id: n += s.count
	return n

## Adds items and returns how many did NOT fit.
func add(id: String, n := 1, meta: Dictionary = {}) -> int:
	var stack: int = Registry.item(id).get("stack", 50)
	if meta.is_empty():
		for s in slots:
			if n <= 0: break
			if s.get("id", "") == id and not s.has("meta") and s.count < stack:
				var k: int = mini(n, stack - s.count)
				s.count += k; n -= k
	for i in slots.size():
		if n <= 0: break
		if slots[i].is_empty():
			var k: int = mini(n, stack)
			slots[i] = {"id": id, "count": k}
			if not meta.is_empty(): slots[i]["meta"] = meta.duplicate(true)
			n -= k
	changed.emit()
	return n

## Removes n items. All or nothing.
func remove(id: String, n := 1) -> bool:
	if count(id) < n: return false
	for i in range(slots.size() - 1, -1, -1):
		if n <= 0: break
		if slots[i].get("id", "") == id:
			var k: int = mini(n, slots[i].count)
			slots[i].count -= k; n -= k
			if slots[i].count <= 0: slots[i] = {}
	changed.emit()
	return true

func has_all(cost: Dictionary) -> bool:
	for id in cost:
		if count(id) < cost[id]: return false
	return true

func pay(cost: Dictionary) -> bool:
	if not has_all(cost): return false
	for id in cost: remove(id, cost[id])
	return true

func room_for(id: String, n := 1) -> bool:
	var stack: int = Registry.item(id).get("stack", 50)
	for s in slots:
		if s.is_empty(): n -= stack
		elif s.id == id and not s.has("meta"): n -= stack - s.count
	return n <= 0

## Moves a slot into another inventory (or swaps / merges with a slot when to_index >= 0).
func move(index: int, to: Inventory, to_index := -1) -> void:
	var s := slots[index]
	if s.is_empty(): return
	if to_index < 0:
		var left := to.add(s.id, s.count, s.get("meta", {}))
		if left <= 0: slots[index] = {}
		else: s.count = left
	else:
		var t := to.slots[to_index]
		if not t.is_empty() and t.id == s.id and not t.has("meta") and not s.has("meta") and not (to == self and to_index == index):
			var k: int = mini(s.count, int(Registry.item(s.id).get("stack", 50)) - t.count)
			t.count += k; s.count -= k
			if s.count <= 0: slots[index] = {}
		else:
			slots[index] = t; to.slots[to_index] = s
	changed.emit()
	if to != self: to.changed.emit()

func is_empty() -> bool:
	return slots.all(func(s): return s.is_empty())

func to_data() -> Array: return slots.duplicate(true)
func from_data(d: Array) -> void:
	slots.assign(d.duplicate(true)); changed.emit()
