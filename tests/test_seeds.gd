extends Node
## Every new game has its own seed: named places must move with it, sit on that world's ground and keep clear of each other.
var T
const SEEDS := [1337, 7, 4242, 90210, 555001, 31]
func run() -> void:
	var where := {}; var shape := {}
	for sd: int in SEEDS:
		WorldGen.setup(sd); Game.seed_ = sd
		var spots := {}
		for id: String in ["city", "lark", "wren", "kestrel", "supply_boat"]:
			var path := "res://world/sites/%s.gd" % id
			var s: Node = load(path).new(); s.setup(); s.locate(); var p: Vector3 = s.pos
			spots[id] = [p, float(s.radius)]
			T.check(p.y > WorldGen.height(p.x, p.z) - 6.0 and p.y < WorldGen.height(p.x, p.z) + 12.0, "seed %d: %s sits on the ground (%.1f, ground %.1f)" % [sd, id, p.y, WorldGen.height(p.x, p.z)])
			if not where.has(id): where[id] = []
			where[id].append(Vector3i(p)); s.free()
		var whale: Node = load("res://world/sites/bones.gd").new(); whale.setup(); whale.locate(); whale.clear_of(spots.city[0], float(spots.city[1]) + float(whale.radius) + 10.0)
		var bd: float = Vector2(whale.pos.x - spots.city[0].x, whale.pos.z - spots.city[0].z).length()
		T.check(bd > float(spots.city[1]) + float(whale.radius), "seed %d: whale fall clear of Haldane (%.0f m)" % [sd, bd])
		T.check(absf(whale.pos.y - WorldGen.height(whale.pos.x, whale.pos.z)) < 1.0 and whale.pos.y < -200.0, "seed %d: whale fall on the plain (%.0f)" % [sd, whale.pos.y])
		if not where.has("bones"): where["bones"] = []
		where["bones"].append(Vector3i(whale.pos)); whale.free()
		var v := WorldGen.vents()
		if not where.has("vent0"): where["vent0"] = []
		where["vent0"].append(Vector3i(v[0]) if v.size() > 0 else Vector3i.ZERO)
		if not where.has("reef"): where["reef"] = []
		where["reef"].append(Vector3i(Vector3(WorldGen._home.x, 0, WorldGen._home.y)))
		for c: Dictionary in WorldGen.caves():
			var k := "cave " + String(c.id)
			if not where.has(k): where[k] = []; shape[k] = {}
			var at = c.get("pos", c.get("mouth", c.get("entrance", Vector3.ZERO))); where[k].append(Vector3i(at))
			# the shape as open/closed samples in the cave's own frame: the same string means the same cave moved elsewhere
			var sig := ""
			for x in range(-40, 41, 10): for y in range(-60, 1, 12): for z in range(-40, 41, 10): sig += "1" if WorldGen.cave_void(Vector3(at) + Vector3(x, y, z)) < 0.0 else "0"
			shape[k][sig] = true
		var ids := spots.keys()
		for i in ids.size(): for j in range(i + 1, ids.size()):
			var a: Array = spots[ids[i]]; var b: Array = spots[ids[j]]
			T.check((a[0] as Vector3).distance_to(b[0]) > float(a[1]) + float(b[1]), "seed %d: %s and %s overlap" % [sd, ids[i], ids[j]])
	for id: String in where:
		print("  ", id, " ", where[id])
		var seen := {}
		for p in where[id]: seen[p] = true
		T.check(seen.size() >= SEEDS.size() - 1, "%s moves with the seed" % id)
	for k: String in shape: print("  ", k, " different shapes: ", shape[k].size(), " of ", SEEDS.size())
	WorldGen.setup(1337); Game.seed_ = 1337
