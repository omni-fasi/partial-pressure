extends RefCounted
## Models one find from its plan entry (layout.gd). Runs on a worker thread: plain data in, plain data out
## ({arrays: {material name: surface arrays}, boxes, texts, props, tris}); poi.gd makes the nodes on the main thread.
const Kit := preload("res://world/pois/kit.gd")
const Growth := preload("res://world/pois/growth.gd")
const Ships := preload("res://world/pois/ships.gd")
const Craft := preload("res://world/pois/craft.gd")
const Science := preload("res://world/pois/science.gd")

static func build(e: Dictionary) -> Dictionary:
	var k := Kit.new()
	k.pos = e.pos; k.yaw = float(e.yaw); k.depth = float(e.depth); k.age = int(e.age); k.rng.seed = int(e.seed)
	match str(e.kind):
		"trawler": Ships.trawler(k, e)
		"dive_ship": Ships.dive_ship(k, e)
		"salvage_barge": Ships.salvage_barge(k, e)
		"schooner": Ships.schooner(k, e)
		"lifeboat": Ships.lifeboat(k, e)
		"aircraft": Craft.aircraft(k, e)
		"car": Craft.car(k, e)
		"containers": Craft.containers(k, e)
		"mooring": Craft.mooring(k, e)
		"debris": Craft.debris(k, e)
		"survey_camp": Science.survey_camp(k, e)
		"research_lander": Science.research_lander(k, e)
		"sonar_array": Science.sonar_array(k, e)
		"cable_repeater": Science.cable_repeater(k, e)
		"diver_cache": Science.diver_cache(k, e)
	k.xf = Transform3D.IDENTITY
	Growth.apply(k)
	return {"arrays": k.arrays(), "boxes": k.boxes, "texts": k.texts, "props": k.props}
