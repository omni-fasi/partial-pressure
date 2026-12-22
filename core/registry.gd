extends Node
## All static game data. Files in data/<kind>/*.gd each expose `static func data() -> Dictionary` (id -> definition).
var items := {}
var devices := {}
var panels := {}
var recipes := {}

func _init() -> void:
	reload()

func reload() -> void:
	items = _load_dir("res://data/items/")
	devices = _load_dir("res://data/devices/")
	panels = _load_dir("res://data/panels/")
	recipes = _load_dir("res://data/recipes/")

func _load_dir(dir: String) -> Dictionary:
	var out := {}
	for f in ResourceLoader.list_directory(dir):
		if not (f.ends_with(".gd") or f.ends_with(".gdc")):
			continue
		var s = load(dir + f)
		if s == null or not s.has_method("data"):
			push_warning("Registry: %s%s has no data()" % [dir, f])
			continue
		var d: Dictionary = s.data()
		for id in d:
			if out.has(id):
				push_warning("Registry: duplicate id %s in %s%s" % [id, dir, f])
			d[id]["id"] = id
			out[id] = d[id]
	return out

## Blueprint id that locks `id` (item, device, panel or recipe), or "" when it is known from the start.
## A recipe without its own "blueprint" is locked by the blueprint of the thing it makes.
func blueprint_of(id: String) -> String:
	for table: Dictionary in [recipes, devices, panels, items]:
		var d: Dictionary = table.get(id, {})
		if d.has("blueprint"): return String(d.blueprint)
	var r: Dictionary = recipes.get(id, {})
	if r.get("out") is Dictionary:
		for o in r.out:
			for table: Dictionary in [devices, panels, items]:
				var d: Dictionary = table.get(String(o), {})
				if d.has("blueprint"): return String(d.blueprint)
	return ""
## Every blueprint id mentioned by any data file -> Array of the ids it unlocks.
func blueprints() -> Dictionary:
	var out := {}
	for table: Dictionary in [items, devices, panels, recipes]:
		for id in table:
			var d: Dictionary = table[id]
			if d.has("blueprint"):
				if not out.has(d.blueprint): out[d.blueprint] = []
				out[d.blueprint].append(id)
	return out

func item(id: String) -> Dictionary: return items.get(id, {"id": id, "name": id.capitalize(), "stack": 50})
func device(id: String) -> Dictionary: return devices.get(id, {})
func panel(id: String) -> Dictionary: return panels.get(id, {})
func item_name(id: String) -> String: return item(id).get("name", id)
