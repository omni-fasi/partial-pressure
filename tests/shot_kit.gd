extends Node3D
var T
func run() -> void:
	var cam := Camera3D.new(); cam.position = Vector3(1.4, 1.7, 3.2); add_child(cam); cam.look_at(Vector3(0.3, 0.7, 0))
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, 35, 0); l.shadow_enabled = true; add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.05, 0.12, 0.15)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.5, 0.6, 0.65); e.ambient_light_energy = 0.7; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment = e; add_child(we)
	var k := MeshKit.new()
	k.box(Vector3(4, 0.1, 3), Vector3(0, -0.05, 0), "grate")
	k.box(Vector3(1, 1.6, 0.7), Vector3(-0.6, 0.8, 0), "paint_white", 0.04).box(Vector3(0.8, 0.5, 0.03), Vector3(-0.6, 1.1, 0.36), "black").quad(Vector2(0.7, 0.4), Vector3(-0.6, 1.1, 0.378), Mats.glow(Color(1, 0.6, 0.2), 1.5))
	k.bolts(Vector2(0.9, 1.5), Vector3(-0.6, 0.8, 0.35)).box(Vector3(1.02, 0.12, 0.72), Vector3(-0.6, 0.12, 0), "hazard", 0.02)
	k.capsule(0.35, 1.8, Vector3(0.6, 0.95, 0), "paint_orange").ring(0.36, 0.03, Vector3(0.6, 0.6, 0), "steel").cyl(0.08, 0.2, Vector3(0.6, 1.9, 0), "brass")
	k.tube(PackedVector3Array([Vector3(-0.1, 0.4, 0.2), Vector3(0.2, 0.4, 0.2), Vector3(0.2, 0.4, 0.7), Vector3(1.4, 0.4, 0.7), Vector3(1.4, 1.4, 0.7)]), 0.04, "copper")
	k.pipe_ring(0.3, 0.24, 0.12, Vector3(1.4, 1.5, -0.4), "steel_dark", Vector3(90, 0, 0)).sphere(0.18, Vector3(1.4, 0.2, -0.3), "rubber_orange")
	add_child(k.node())
	await T.shot("/tmp/claude-1000/s/906258323848/scratchpad/kit.png")
