extends DeviceVisual
## The model of every furnishing: one merged mesh per kind (see kit.gd), shared by every copy. The few lively ones add the radio's
## music, the desk lamp's light, the bell's note and the clock's hands.
const K := preload("res://art/devices/decor/kit.gd")
const Furniture := preload("res://art/devices/decor/furniture.gd")
const Walls := preload("res://art/devices/decor/walls.gd")
const Audio := preload("res://art/devices/decor/radio_audio.gd")
const LAMP_ENERGY := 0.9
static var _meshes := {}

var mesh: MeshInstance3D
var light: OmniLight3D
var speaker: AudioStreamPlayer3D
var minute := -1                ## what the clock shows now, 0..1439
var lit := -1.0
var swing := 0.0
var _rung := 0
var _have := -1
var _making: Audio

func build() -> void:
	var id: String = def.get("model", "")
	if not _meshes.has(id):
		var k := MeshKit.new()
		if not Furniture.build(id, k): Walls.build(id, k)
		_meshes[id] = K.bake(k)
	mesh = MeshInstance3D.new(); mesh.mesh = _meshes[id]; add_child(mesh)
	if def.mount == "wall" and (def.size as Vector3).z < 0.1: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 45.0; mesh.visibility_range_end_margin = 2.0
	match def.get("does", ""):
		"clock": show_time(10 * 60 + 10)
		"lamp":
			light = OmniLight3D.new(); light.omni_range = 2.8; light.omni_attenuation = 1.2; light.light_color = Color(1.0, 0.80, 0.52); light.light_energy = 0.0; light.visible = false
			light.position = Vector3(0, 0.08, 0.38); light.shadow_enabled = false; light.light_cull_mask = Defs.NOT_LIFE
			light.distance_fade_enabled = true; light.distance_fade_begin = 16.0; light.distance_fade_length = 5.0; light.light_specular = 0.3
			add_child(light); _set_lit(0.0)
		"radio": _set_lit(0.0)
		"bell":
			if device: _rung = int(device.state.get("rung", 0))
		"trophy": _set_have(6 if device == null else _keepsakes())
		"tank": _set_lit(0.75)
	if def.get("model", "") == "trophy_shelf": _set_lit(0.6)
	if device != null and def.get("does", "") in ["clock", "lamp", "radio"]: refresh(0.0)

## The builder wants a box it can clear; a rug is only as tall as a rug, so nobody trips on it.
func colliders() -> Array:
	var s: Vector3 = def.get("size", Vector3.ONE)
	if def.get("model", "") == "rug": return [[Vector3(s.x, 0.02, s.z), Vector3(0, 0.01, 0)]]
	return [[s, preload("res://build/device_node.gd").centre(def)]]

func _set_lit(v: float) -> void:
	if v == lit: return
	lit = v; mesh.set_instance_shader_parameter("lit", v)

## Turns the hands to `m` minutes after midnight.
func show_time(m: int) -> void:
	if m == minute: return
	minute = m
	mesh.set_instance_shader_parameter("hour_a", TAU * (m % 720) / 720.0)
	mesh.set_instance_shader_parameter("min_a", TAU * (m % 60) / 60.0)

func _keepsakes() -> int: return clampi(1 + Game.known.size(), 1, 6)
func _set_have(n: int) -> void:
	if n == _have: return
	_have = n; mesh.set_instance_shader_parameter("have", float(n))

func refresh(dt: float) -> void:
	if device == null: return
	match def.get("does", ""):
		"clock": show_time(int(Game.day_phase() * 1440.0) % 1440)
		"trophy": _set_have(_keepsakes())
		"lamp":
			var on_ := 1.0 if device.active else 0.0
			_set_lit(on_); light.visible = on_ > 0.0; light.light_energy = LAMP_ENERGY * on_ * clampf(device.powered, 0.3, 1.0)
		"radio": _radio(device.on and device.hp > 0.0)
		"bell": _bell(dt)

func _radio(on_: bool) -> void:
	_set_lit(1.0 if on_ else 0.0)
	if not on_:
		if speaker and speaker.playing: speaker.stop()
		return
	if speaker == null:
		speaker = AudioStreamPlayer3D.new(); speaker.position = Vector3(0, 0, 0.2); speaker.bus = "Machines" if AudioServer.get_bus_index("Machines") >= 0 else "Master"
		speaker.unit_size = 2.5; speaker.max_distance = 16.0; speaker.volume_db = -8.0; add_child(speaker)
	if speaker.stream == null:
		# the programme is made a slice per frame, so switching on never stops the game
		if _making == null: _making = Audio.new()
		var s := _making.step()
		if s == null: return
		speaker.stream = s
	if not speaker.playing and speaker.is_inside_tree(): speaker.play()

func _bell(dt: float) -> void:
	var n := int(device.state.get("rung", 0))
	if n != _rung:
		_rung = n; swing = 0.28
		if speaker == null:
			speaker = AudioStreamPlayer3D.new(); speaker.bus = "Machines" if AudioServer.get_bus_index("Machines") >= 0 else "Master"; speaker.unit_size = 4.0; speaker.max_distance = 30.0
			speaker.position = Vector3(0, 0, 0.16); speaker.stream = Audio.bell(); add_child(speaker)
		if speaker.is_inside_tree(): speaker.play()
	if swing > 0.0:
		swing = swing * exp(-1.6 * dt) if swing > 0.004 else 0.0
		mesh.set_instance_shader_parameter("swing", swing)
