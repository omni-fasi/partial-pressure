extends CompositorEffect
## The reflection on window glass. Glass is drawn in the transparent pass, after the main ray-traced pass, so its reflection
## (traced in the same ray generation pass, see rt_shaders.gd) is added here, after the sea haze and the glass itself are drawn:
## it sits in front of everything else in the picture.
var main: CompositorEffect             ## rt_effect.gd

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT

func _render_callback(type: int, data: RenderData) -> void:
	if type == EFFECT_CALLBACK_TYPE_POST_TRANSPARENT and main != null and main.has_method("render_glass"):
		main.render_glass(data)
