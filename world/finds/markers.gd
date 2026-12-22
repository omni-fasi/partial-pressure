class_name GearMarkers
extends RefCounted
## What the map and the HUD read to show the diver's own markers (marker buoys for now), without knowing about the gear:
##   load("res://world/finds/markers.gd").list() -> [{id, name, pos: Vector3, kind}]
## The same list is on the node in group "markers" (GearWorld). Empty while no game runs.

static func list() -> Array:
	return GearWorld.it.list() if GearWorld.it != null and is_instance_valid(GearWorld.it) else []
