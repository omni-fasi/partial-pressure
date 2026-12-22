extends RefCounted
## Machines for finding things: the ROV dock and its tethered camera vehicle, the sonar mast, the recompression chamber.
## Geometry contract as in devices.gd: floor and seabed mounts have their origin at the floor centre, front +Z.
static func data() -> Dictionary:
	return {
		"rov_dock": {"name": "ROV dock", "cat": "control", "script": "res://sim/devices/rov_dock.gd", "mount": "floor", "size": Vector3(2.2, 1.9, 1.5),
			"watts": 600.0, "tier": 1, "place": "any", "blueprint": "bp_rov",
			"cost": {"steel_plate": 6, "titanium_plate": 2, "mechanical_parts": 4, "electronics": 4, "copper_wire": 12, "battery_cell": 2, "rare_earth": 2, "calcite_spar": 1, "polymer": 2},
			"ports": [{"type": "power", "name": "power", "pos": Vector3(-0.75, 0.35, -0.75), "dir": Vector3.FORWARD}],
			"desc": "A small camera vehicle on 150 m of tether, and the console that flies it. Goes where a diver cannot, scans, and brings small things home. Stand it on the seabed, or in a room with a moon pool."},
		"sonar_mast": {"name": "Sonar mast", "cat": "control", "script": "res://sim/devices/sonar_mast.gd", "mount": "seabed", "size": Vector3(2.4, 7.0, 2.4),
			"watts": 400.0, "tier": 1, "place": "outdoor", "blueprint": "bp_sonar_mast",
			"cost": {"titanium_plate": 4, "steel_plate": 8, "electronics": 4, "adv_electronics": 1, "calcite_spar": 2, "copper_wire": 12},
			"ports": [{"type": "power", "name": "power", "pos": Vector3(0.0, 0.3, -1.2), "dir": Vector3.FORWARD}],
			"desc": "Listens 600 m round the base. Every half minute it marks what answered on the map: wrecks, caves, vents."},
		"recompression_chamber": {"name": "Recompression chamber", "cat": "living", "script": "res://sim/devices/recompression_chamber.gd", "mount": "floor", "size": Vector3(2.3, 1.8, 1.4),
			"watts": 300.0, "tier": 1, "place": "indoor", "blueprint": "bp_chamber",
			"cost": {"steel_plate": 10, "glass": 2, "mechanical_parts": 4, "electronics": 2, "polymer": 2, "pipe": 2},
			"ports": [{"type": "power", "name": "power", "pos": Vector3(0.75, 0.3, -0.7), "dir": Vector3.FORWARD},
				{"type": "gas", "name": "supply", "pos": Vector3(-0.75, 0.3, -0.7), "dir": Vector3.FORWARD}],
			"desc": "A steel tube for one. It presses you back down until the bubbles shrink, then brings you up on a schedule worked out from your own body. Wants air or oxygen in its pipe."},
	}
