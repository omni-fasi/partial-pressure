extends RefCounted
## Materials a machine can draw on: the pockets plus every locker and rack of its base (sim/stores.gd), counted once per scan.
var pockets: Inventory
var stores: Array[Inventory] = []
var _have := {}                          ## item -> count over all of it

func scan(pockets_: Inventory, d: Device) -> void:
	pockets = pockets_; stores = Stores.of(d.structure if d else null); _tally()
func _tally() -> void:
	_have.clear()
	for v: Inventory in ([pockets] if pockets else []) + stores:
		for s in v.slots:
			if not s.is_empty(): _have[s.id] = int(_have.get(s.id, 0)) + int(s.count)
func count(id: String) -> int: return _have.get(id, 0)
## How many times this cost is there.
func times(cost: Dictionary) -> int:
	if Game.creative: return 99
	var n := 99
	for id: String in cost: n = mini(n, count(id) / maxi(int(cost[id]), 1))
	return n
## Takes cost x n out, pockets first, into a new inventory. Null when it is not all there.
func gather(cost: Dictionary, n: int) -> Inventory:
	_tally()
	if times(cost) < n: return null
	var out := Inventory.new(128, "Gathered")
	if Game.creative: return out
	var all := {}
	for id: String in cost: all[id] = int(cost[id]) * n
	if not Stores.pay(pockets, stores, all): return null
	for id: String in all: out.add(id, all[id])
	_tally()
	return out
func give_back(from: Inventory) -> void:
	for s in from.slots:
		if not s.is_empty(): Game.player.give(s.id, int(s.count))
	_tally()
