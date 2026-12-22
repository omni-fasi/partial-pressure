extends DeviceVisual
## Two-door steel locker, used hard.
const B := preload("res://art/devices/lib_b.gd")
var _word: MeshInstance3D
var _shown := ""

func build() -> void:
	B.parts(self, "locker", _make)
	_word = MeshInstance3D.new(); _word.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _word.visible = false; add_child(_word)
	refresh(0.0)
## The label, stencilled on an enamel plate across both doors.
func refresh(_dt: float) -> void:
	var w := Stores.label_of(device) if device else ""
	if w == _shown: return
	_shown = w; _word.visible = w != ""
	if w != "": _word.mesh = B.mesh("locker_label_" + w, _stencil.bind(w))
static func _stencil(k: MeshKit, w: String) -> void:
	k.box(Vector3(0.66, 0.2, 0.01), Vector3(0, 1.22, 0.248), "paint_orange", 0.004); k.box(Vector3(0.62, 0.16, 0.012), Vector3(0, 1.22, 0.251), "paint_white", 0.003)
	B.text(k, w.to_upper(), Vector3(0, 1.22, 0.258), 0.072)
func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.78, 0.09, 0.44), Vector3(0, 0.045, -0.01), "paint_dark", 0.004)
	k.box(Vector3(0.8, 1.78, 0.46), Vector3(0, 0.98, -0.02), "paint_teal", 0.012); k.box(Vector3(0.8, 0.03, 0.48), Vector3(0, 1.885, -0.01), "paint_dark", 0.006)
	for s in [-1.0, 1.0]:
		var x: float = 0.196 * s
		k.box(Vector3(0.37, 1.7, 0.02), Vector3(x, 0.98, 0.22), "paint_white", 0.007); k.box(Vector3(0.31, 0.62, 0.008), Vector3(x, 0.92, 0.232), "paint_white", 0.004)
		for y in [1.62, 0.42]:
			for i in 5: k.box(Vector3(0.2, 0.008, 0.012), Vector3(x, y - 0.05 + 0.026 * i, 0.232), "paint_dark", 0.0, Vector3(35, 0, 0))
		for y in [0.24, 0.98, 1.72]: d.cyl(0.009, 0.09, Vector3(0.388 * s, y, 0.226), "steel", Vector3.ZERO, 8, 0.002)
		k.box(Vector3(0.036, 0.13, 0.01), Vector3(0.05 * s, 1.0, 0.235), "steel_dark", 0.003); k.box(Vector3(0.018, 0.1, 0.02), Vector3(0.05 * s, 1.0, 0.243), "steel", 0.005)
	d.cyl(0.012, 0.02, Vector3(-0.05, 0.915, 0.24), "brass", Vector3(90, 0, 0), 12, 0.002)
	B.text(d, "04", Vector3(-0.196, 1.4, 0.2305), 0.09, Vector3.ZERO, Color(0.80, 0.28, 0.06)); B.text(d, "05", Vector3(0.196, 1.4, 0.2305), 0.09, Vector3.ZERO, Color(0.80, 0.28, 0.06))
	B.plate(d, "STORES", Vector3(0.196, 1.25, 0.23), 0.02)
	k.box(Vector3(0.12, 0.08, 0.002), Vector3(-0.21, 1.2, 0.2315), "paint_yellow", 0.0, Vector3(0, 0, -4))            # taped note
	k.box(Vector3(0.7, 0.05, 0.006), Vector3(0, 0.155, 0.232), "hazard", 0.0)
