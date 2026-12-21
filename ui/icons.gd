class_name Icons
extends RefCounted
## Icons.get_icon("item", "steel_plate") -> 128 px picture with a transparent background. Kinds: item, device, panel, line.
## The pictures are photographs of the real models: rerun `GD_TIMEOUT=170 tools/gd shot tools/make_icons.gd` after changing one.
const DIR := "res://assets/icons/"
static var _c := {}

static func get_icon(kind: String, id: String) -> Texture2D:
	var key := kind + "_" + id
	if not _c.has(key):
		var base := id                                 # a variant without its own picture shows its family: door_ti -> door, cutter_mk2 -> cutter
		while base != "" and not ResourceLoader.exists(DIR + kind + "_" + base + ".png"): base = base.left(maxi(base.rfind("_"), 0))
		_c[key] = load(DIR + kind + "_" + base + ".png") if base != "" else _blank(kind, id)
	return _c[key]
static func has_icon(kind: String, id: String) -> bool: return ResourceLoader.exists(DIR + kind + "_" + id + ".png")

## Plain labelled block for things that have no picture yet: a tile in the item's own colour.
static func _blank(kind: String, id: String) -> Texture2D:
	var c := Color(Registry.item(id).get("color", "8c979a")) if kind == "item" else Color("8c979a")
	var img := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(24, 104): for x in range(24, 104):
		var edge := x < 30 or y < 30 or x >= 98 or y >= 98
		img.set_pixel(x, y, c.darkened(0.45) if edge else c.darkened(0.15 * (y - 24) / 80.0))
	return ImageTexture.create_from_image(img)
