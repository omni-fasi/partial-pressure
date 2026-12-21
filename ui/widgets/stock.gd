extends RefCounted
## Materials within reach: the pockets plus every locker in the room of a machine. Crafting draws from all of them at once.
var pockets: Inventory
var stores: Array[Inventory] = []

func scan(pockets_: Inventory, d: Device) -> void:
	pockets = pockets_; stores.clear()
	if d == null or d.structure == null: return
	var r := d.room()
	if r == null: return
	for o: Device in d.structure.devices.values():
		if o != d and o.hp > 0.0 and String(o.def.get("script", "")).ends_with("/locker.gd") and o.room() == r and o.inventory(): stores.append(o.inventory())
func count(id: String) -> int:
	var n := pockets.count(id) if pockets else 0
	for s in stores: n += s.count(id)
	return n
## How many times this cost is there.
func times(cost: Dictionary) -> int:
	if Game.creative: return 99
	var n := 99
	for id: String in cost: n = mini(n, count(id) / maxi(int(cost[id]), 1))
	return n
## Takes cost x n out, pockets first, into a new inventory. Null when it is not all there.
func gather(cost: Dictionary, n: int) -> Inventory:
	if times(cost) < n: return null
	var out := Inventory.new(128, "Gathered")
	if Game.creative: return out
	for id: String in cost:
		var want := int(cost[id]) * n
		for s: Inventory in ([pockets] as Array[Inventory]) + stores:
			var k := mini(want, s.count(id)) if s else 0
			if k > 0 and s.remove(id, k): out.add(id, k); want -= k
			if want <= 0: break
	return out
func give_back(from: Inventory) -> void:
	for s in from.slots:
		if not s.is_empty(): Game.player.give(s.id, int(s.count))
