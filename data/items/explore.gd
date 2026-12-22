extends RefCounted
## The remote vehicle as a thing you can carry: hauled home after its tether parted, or made new.
static func data() -> Dictionary:
	return {
		"rov": {"name": "Remote vehicle", "cat": "gear", "stack": 1, "color": "e8b02a", "blueprint": "bp_rov", "desc": "A camera, two lamps and a claw. Goes in the cradle of an ROV dock."},
	}
