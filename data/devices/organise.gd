extends RefCounted
## Things that keep a base in order (docs/ROUND4.md 4D). Geometry contract as in devices.gd: wall mounts have their origin at the
## back centre on the wall and grow to +Z.
static func data() -> Dictionary:
	return {
		"parts_rack": {"name": "Parts rack", "cat": "living", "script": "res://sim/devices/parts_rack.gd", "mount": "wall", "size": Vector3(2.0, 1.2, 0.4),
			"watts": 0.0, "tier": 0, "place": "indoor", "cost": {"steel_plate": 2}, "ports": [], "slots": 6,
			"desc": "Six hooks for motors, pumps and the rest. Crafting and building take from it like from a locker."},
	}
