extends Node
var T
func run() -> void:
	for id in Registry.devices:
		var d: Dictionary = Registry.devices[id]
		for i in d.cost: T.check(Registry.items.has(i), "%s cost item %s" % [id, i])
	for id in Registry.panels:
		for i in Registry.panels[id].cost: T.check(Registry.items.has(i), "%s cost item %s" % [id, i])
	var made := {}
	for id in Registry.recipes:
		var r: Dictionary = Registry.recipes[id]
		for i in r["in"]: T.check(Registry.items.has(i), "recipe %s input %s" % [id, i])
		for i in r.out: T.check(Registry.items.has(i), "recipe %s output %s" % [id, i]); made[i] = true
	for id in Registry.items:
		if Registry.items[id].cat == "material": T.check(made.has(id), "material %s has a recipe" % id)
	T.check(WorldGen.vents().size() > 8, "vents exist: %d" % WorldGen.vents().size())
	print("  spawn ", WorldGen.height(0, 0), " biomes ", [WorldGen.biome(0, 0), WorldGen.biome(0, 400), WorldGen.biome(0, 750), WorldGen.biome(0, 1150), WorldGen.biome(0, 1600)])
	print("  %d devices, %d panels, %d items, %d recipes" % [Registry.devices.size(), Registry.panels.size(), Registry.items.size(), Registry.recipes.size()])
