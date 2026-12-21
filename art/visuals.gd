class_name Visuals
extends RefCounted
## Makes the model for a device id. Meshes are cached per id by the visual itself if it wants to.
static func create(def_id: String, device: Device = null) -> DeviceVisual:
	var def := Registry.device(def_id); var path := "res://art/devices/%s.gd" % def.get("visual", def_id)
	var v: DeviceVisual = null
	if ResourceLoader.exists(path):
		var s = load(path)
		if s and s.can_instantiate(): v = s.new()
	if v == null: v = DeviceVisual.new()
	v.device = device; v.def = def; v.name = "Visual"
	v.build()
	return v
