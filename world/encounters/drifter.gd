extends StaticBody3D
## A survey crate lost off somebody's ship, hanging under its float and going where the tide goes. A lamp on the float blinks.
## Where it is at any moment comes from the schedule (encounters.gd drifter_at); this is only the thing itself.
const Props := preload("res://world/sites/props.gd")

const STAR := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying float glow;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float d = distance(c, CAMERA_POSITION_WORLD);
	float size = 0.012 * d + 0.1;
	glow = (0.25 + 0.75 * pow(0.5 + 0.5 * sin(TIME * 3.5), 3.0)) * smoothstep(8.0, 25.0, d) * exp(-max(d - 60.0, 0.0) * 0.05);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(c, 1.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.75, 0.35) * glow * 2.0;
	ALPHA = pow(max(1.0 - r, 0.0), 2.0) + pow(max(1.0 - r * 3.0, 0.0), 2.0);
}
"""
static var _star: Shader

var owner_sys: Node
var day := 0

func _ready() -> void:
	collision_layer = Defs.L_ITEM; collision_mask = 0; name = "Drifter"
	var k := MeshKit.new()
	k.box(Vector3(0.8, 0.46, 0.55), Vector3.ZERO, "paint_orange", 0.05)
	for x: float in [-0.26, 0.26]: k.box(Vector3(0.06, 0.48, 0.57), Vector3(x, 0, 0), "steel_dark", 0.008)
	for x: float in [-0.16, 0.16]: k.box(Vector3(0.07, 0.09, 0.03), Vector3(x, 0.1, 0.29), "brass", 0.008)
	k.box(Vector3(0.3, 0.12, 0.004), Vector3(0, -0.08, 0.278), "paint_white", 0.0)
	for x: float in [-0.3, 0.3]: k.tube(PackedVector3Array([Vector3(x, 0.22, 0), Vector3(0, 0.75, 0)]), 0.012, "rubber", 6, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.75, 0), Vector3(0.05, 1.2, 0), Vector3(0, 1.6, 0)]), 0.014, "rubber", 6, 0.04)
	k.sphere(0.34, Vector3(0, 1.9, 0), "rubber_orange", 16)
	k.ring(0.345, 0.025, Vector3(0, 1.9, 0), "paint_white", Vector3.ZERO, 20, 4)
	k.cyl(0.03, 0.22, Vector3(0, 2.3, 0), "steel", Vector3.ZERO, 8, 0.004)
	var m := k.node(); m.visibility_range_end = 120.0; add_child(m)
	var lamp := Props.Beacon.new(); lamp.position = Vector3(0, 2.45, 0); lamp.color = Color(1.0, 0.82, 0.4); lamp.pattern = "pulse"; lamp.period = 1.8
	lamp.energy = 2.0; lamp.reach = 8.0; lamp.halo = 3.0; lamp.power = 14.0; lamp.lens = 0.09; add_child(lamp)
	# the water hides a lamp within thirty metres; this one has to be seen from sixty at night, so it gets a point of its own
	var star := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE; var sm := ShaderMaterial.new()
	if _star == null: _star = Shader.new(); _star.code = STAR
	sm.shader = _star; q.material = sm; star.mesh = q; star.position = lamp.position; star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0); add_child(star)
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(1.0, 0.7, 0.75); c.shape = b; add_child(c)

func interact_info(_player: Node) -> Dictionary:
	return {"title": "Drifting survey crate", "lines": ["Lost off a ship. Still sealed."], "actions": [{"action": "interact", "text": "Open it", "hold": 1.2}]}
func interact(player: Node, _action: String) -> void: owner_sys.catch_drifter(day, player)
func scan_info() -> Dictionary:
	return {"id": "drifter", "title": "Drifting survey crate", "text": "A sealed crate under a float. The tide is taking it away."}
