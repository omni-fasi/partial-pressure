class_name DeviceVisual
extends Node3D
## Base of every machine model. Files live in art/devices/<visual id>.gd. Geometry contract: header of data/devices/devices.gd.
var device: Device                 ## null while used as ghost preview or icon
var def: Dictionary
func build() -> void:              ## make the meshes; must work with device == null
	generic()
func refresh(_dt: float) -> void:  ## called every frame while the player is near; read device.active, powered, readouts
	pass
func generic() -> void:            ## fallback look
	var s: Vector3 = def.get("size", Vector3.ONE); var k := MeshKit.new()
	var c := Vector3(0, s.y * 0.5, 0)
	match def.get("mount", "floor"):
		"wall": c = Vector3(0, 0, s.z * 0.5)
		"ceiling": c = Vector3(0, -s.y * 0.5, 0)
	k.box(s, c, "paint_white", 0.03)
	k.box(Vector3(s.x * 0.7, s.y * 0.3, 0.02), c + Vector3(0, s.y * 0.2, s.z * 0.5), "paint_dark")
	add_child(k.node())
