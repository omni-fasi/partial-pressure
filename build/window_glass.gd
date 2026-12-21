extends RefCounted
## Shared window material.
const Kit := preload("res://build/panel_kit.gd")
static var _m: ShaderMaterial
static func material() -> ShaderMaterial:
	if _m == null:
		_m = ShaderMaterial.new(); _m.shader = load("res://build/window_glass.gdshader"); _m.resource_name = "window"
		_m.set_shader_parameter("noise_t", Kit.noise_tex(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5)); _m.set_shader_parameter("crack_t", Kit.noise_tex(FastNoiseLite.TYPE_CELLULAR, 0.022, 9))
	return _m
