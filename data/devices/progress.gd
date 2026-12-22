extends RefCounted
## Machines of the progression: the research bench that reads damaged data tapes into blueprints.
## Geometry contract as in devices.gd: floor mount, origin at the floor centre, front +Z.
static func data() -> Dictionary:
	return {
		"research_bench": {"name": "Research bench", "cat": "industry", "script": "res://sim/devices/research_bench.gd", "mount": "floor", "size": Vector3(1.4, 1.6, 0.8),
			"watts": 300.0, "tier": 0, "cost": {"steel_plate": 3, "electronics": 4, "glass": 2, "copper_wire": 4}, "place": "indoor",
			"ports": [{"type": "power", "name": "power", "pos": Vector3(0.35, 0.8, -0.4), "dir": Vector3.FORWARD}],
			"desc": "Reads damaged data tapes, one at a time. A tape that still holds a plan becomes a blueprint."},
	}
