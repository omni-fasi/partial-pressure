extends MeshInstance3D
## The top of the sea: a ring grid that follows the camera, moved by six waves. The same sum runs in the shader and in height().
const REACH := 900.0
const RINGS := 128
const SEGS := 120
const LENGTHS: Array[float] = [34.0, 21.0, 13.0, 8.4, 5.6, 3.7]          ## wavelengths, m
const AMPS: Array[float] = [0.085, 0.07, 0.05, 0.034, 0.022, 0.014]      ## calm sea, m
const GAIN: Array[float] = [9.0, 7.0, 5.0, 3.5, 2.5, 2.0]                ## how much a storm adds
const TURN: Array[float] = [0.0, 0.42, -0.55, 0.9, -1.1, 0.2]            ## heading against the wind, rad
const WIND := 0.6

var mat: ShaderMaterial
var waves := PackedVector4Array()       ## kx, kz, omega, amplitude

func _init() -> void:
	name = "SeaSurface"
	waves.resize(6)
	for i in 6:
		var k := TAU / LENGTHS[i]; var a := WIND + TURN[i]
		waves[i] = Vector4(cos(a) * k, sin(a) * k, -sqrt(9.81 * k), AMPS[i])
	mesh = _grid()
	mat = ShaderMaterial.new(); mat.shader = load("res://art/shaders/sea_surface.gdshader")
	mat.set_shader_parameter("reach", REACH)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-REACH, -6, -REACH), Vector3(REACH * 2, 12, REACH * 2))

func set_storm(storm: float) -> void:
	for i in 6: waves[i].w = AMPS[i] * (1.0 + GAIN[i] * storm)

## World y of the surface at a point, at clock `t`.
func height(x: float, z: float, t: float) -> float:
	var h := 0.0
	for w in waves: h += w.w * sin(w.x * x + w.y * z + w.z * t)
	return h

func _grid() -> ArrayMesh:
	var v := PackedVector3Array(); var idx := PackedInt32Array()
	v.append(Vector3.ZERO)
	var grow := pow(REACH / 0.35, 1.0 / (RINGS - 1))
	for r in RINGS:
		var rad := 0.35 * pow(grow, r)
		for s in SEGS:
			var a := TAU * (s + 0.5 * (r % 2)) / SEGS
			v.append(Vector3(cos(a) * rad, 0, sin(a) * rad))
	for s in SEGS: idx.append_array([0, 1 + s, 1 + (s + 1) % SEGS])
	for r in RINGS - 1:
		var a := 1 + r * SEGS; var b := a + SEGS; var odd := r % 2
		for s in SEGS:
			var n := (s + 1) % SEGS
			if odd == 0: idx.append_array([a + s, b + s, a + n, a + n, b + s, b + n])
			else: idx.append_array([a + s, b + s, b + n, a + s, b + n, a + n])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
