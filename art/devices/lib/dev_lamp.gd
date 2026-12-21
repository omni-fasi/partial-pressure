class_name DevLamp
extends MeshInstance3D
## Indicator lamp: metal bezel and a domed lens facing +Z.  var l := DevLamp.make(self, 0.014, pos); l.show_device(device, dt)
## Every lamp in the game shares one material, so a wall of them costs next to nothing.
static var _mat: ShaderMaterial
var state := -1
var blink := false                 ## flash at 1.5 Hz
var _t := 0.0
var _lit := true
var _was := "?"                     ## last status seen, so the text is judged only when it changes
var _was_active := false
var _was_on := false
var _was_dead := false

static func make(parent: Node3D, r: float, pos: Vector3, rot := Vector3.ZERO, state_ := DevKit.OFF) -> DevLamp:
	var l := DevLamp.new(); l.mesh = DevKit.mesh("lamp%.4f" % r, l._model.bind(r)); l.position = pos; l.rotation_degrees = rot
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; l.visibility_range_end = 20.0 + r * 1500.0; parent.add_child(l); l.set_state(state_)
	return l
func _model(k: MeshKit, r: float) -> void:
	if _mat == null:
		var sh := Shader.new(); sh.code = CODE; _mat = ShaderMaterial.new(); _mat.shader = sh
	# the shader tells lens from bezel by the radius it is given in UV.x (MeshKit writes x + z there, so lift it by hand)
	var s := k._surf(_mat); var seg := 12
	for part in [[Vector2(1.0, 0.0), Vector2(0.94, 0.42), Vector2(0.62, 0.86), Vector2(0.0, 1.0)], [Vector2(1.45, 0.0), Vector2(1.38, 0.36), Vector2(1.0, 0.40)]]:
		for j in part.size() - 1:
			var p: Vector2 = part[j] * r; var q: Vector2 = part[j + 1] * r; var n := Vector2(q.y - p.y, p.x - q.x).normalized(); var flag := 1.0 if part.size() == 4 else 0.0
			for i in seg:
				var c0 := Vector3(cos(TAU * i / seg), sin(TAU * i / seg), 0); var c1 := Vector3(cos(TAU * (i + 1) / seg), sin(TAU * (i + 1) / seg), 0)
				for v in [[c0, q], [c1, p], [c0, p], [c0, q], [c1, q], [c1, p]]:
					s.set_normal((v[0] * n.x + Vector3.BACK * n.y).normalized()); s.set_uv(Vector2(flag, 0)); s.add_vertex(v[0] * v[1].x + Vector3.BACK * v[1].y)
func _show(s: int) -> void:
	var c: Color = DevKit.LAMP_COLOR[s]; set_instance_shader_parameter("lens", Vector4(c.r, c.g, c.b, 0.0 if s == DevKit.OFF else 1.0))
func set_state(s: int, blink_ := false) -> void:
	blink = blink_
	if s != state: state = s; _lit = true; _show(s)
## Follows the machine's own status; call every frame. Red blinks.
func show_device(d: Device, dt: float) -> void:
	if d == null: set_state(DevKit.GREEN)
	elif d.active != _was_active or d.on != _was_on or d.status != _was or (d.hp <= 0.0) != _was_dead:
		_was = d.status; _was_active = d.active; _was_on = d.on; _was_dead = d.hp <= 0.0; var s := DevKit.state_of(d); set_state(s, s == DevKit.RED)
	step(dt)
func step(dt: float) -> void:
	if not blink:
		if not _lit: _lit = true; _show(state)
		return
	_t = fmod(_t + dt, 0.66); var lit := _t < 0.4
	if lit != _lit: _lit = lit; _show(state if lit else DevKit.OFF)
const CODE := "
shader_type spatial;
instance uniform vec4 lens = vec4(0.1, 0.1, 0.09, 0.0);
void fragment() {
	float on = step(0.5, UV.x); float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.42, 0.41), mix(vec3(0.05, 0.05, 0.045) + lens.rgb * 0.10, lens.rgb * 0.35, lens.a), on);
	METALLIC = mix(0.4, 0.0, on); ROUGHNESS = mix(0.4, 0.15, on);
	EMISSION = lens.rgb * lens.a * on * (0.45 + 0.95 * facing * facing);
}
"
