extends Node3D
## Short, big light shows: a fireball, a shock shell, a flat shock ring and a flash of light, from a small pool.
## art/fx.gd adds the sparks, smoke and bubbles around them.

const FLASH := preload("res://art/shaders/fx_flash.gdshader")
const POOL := 4

class Blast:
	extends RefCounted
	var live := false
	var t := 0.0
	var dur := 1.0
	var size := 1.0
	var ball: MeshInstance3D
	var shell: MeshInstance3D
	var ring: MeshInstance3D
	var light: OmniLight3D
	var peak := 0.0
	var mats: Array[ShaderMaterial] = []

var blasts: Array[Blast] = []
var fog_k := 0.03

func _ready() -> void:
	var sph := SphereMesh.new(); sph.radius = 1.0; sph.height = 2.0; sph.radial_segments = 28; sph.rings = 14
	var quad := QuadMesh.new(); quad.size = Vector2(2, 2)
	for i in POOL:
		var b := Blast.new()
		b.ball = _mesh(sph, 0, b); b.shell = _mesh(sph, 1, b); b.ring = _mesh(quad, 2, b)
		b.light = OmniLight3D.new(); b.light.shadow_enabled = false; b.light.visible = false; b.light.light_specular = 0.3; b.light.light_color = Color(1.0, 0.62, 0.3)
		add_child(b.light); blasts.append(b)

func _mesh(m: Mesh, kind: int, b: Blast) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.visible = false; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new(); sm.shader = FLASH; sm.set_shader_parameter("kind", kind); mi.material_override = sm
	mi.extra_cull_margin = 60.0; add_child(mi); b.mats.append(sm)
	return mi

func active() -> int:
	var n := 0
	for b in blasts: n += 1 if b.live else 0
	return n

## kind: "fire" (hydrogen in a room), "water" (the same energy under water or an implosion: a cold shell and no flame). size is a radius in metres.
func fire(kind: String, pos: Vector3, normal: Vector3, size: float) -> void:
	var b: Blast = null
	for c in blasts:
		if not c.live: b = c; break
		if b == null or c.t > b.t: b = c
	if b == null: return
	b.live = true; b.t = 0.0; b.size = size; b.peak = clampf(size * 2.2, 1.0, 9.0)
	var wet := kind != "fire"
	b.dur = 0.9 + size * 0.12 if not wet else 1.4 + size * 0.15
	var hot := Color(1.0, 0.82, 0.5) if not wet else Color(0.75, 0.95, 1.0)
	var cool := Color(0.9, 0.2, 0.04) if not wet else Color(0.12, 0.45, 0.6)
	for m in b.mats:
		m.set_shader_parameter("hot", hot); m.set_shader_parameter("cool", cool); m.set_shader_parameter("t", 0.0); m.set_shader_parameter("fog_k", fog_k)
	b.mats[0].set_shader_parameter("power", 1.0)
	b.mats[1].set_shader_parameter("power", 0.7 if not wet else 0.3); b.mats[2].set_shader_parameter("power", 1.0)
	b.ball.visible = not wet; b.shell.visible = true; b.ring.visible = true
	b.ball.global_position = pos; b.shell.global_position = pos; b.ring.global_position = pos + normal * 0.03
	# a ring lies in the plane across the normal; a quad faces +Z, so turn Z onto the normal
	var n := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var axis := Vector3.FORWARD.cross(n) if absf(n.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	b.ring.global_basis = Basis(axis.normalized(), Vector3.FORWARD.angle_to(n)) if axis.length() > 0.001 else Basis.IDENTITY
	b.light.global_position = pos + n * 0.5; b.light.visible = not wet; b.light.omni_range = 6.0 + size * 5.0; b.light.light_energy = 0.0
	_apply(b)

func _apply(b: Blast) -> void:
	var t := b.t
	var grow := 1.0 - pow(1.0 - clampf(t * 1.3, 0.0, 1.0), 3.0)
	b.ball.scale = Vector3.ONE * b.size * (0.2 + 0.55 * grow)
	b.shell.scale = Vector3.ONE * b.size * (0.3 + 1.0 * grow)
	b.ring.scale = Vector3.ONE * b.size * 2.2
	for m in b.mats: m.set_shader_parameter("t", t)
	b.light.light_energy = b.peak * pow(1.0 - t, 2.5) * smoothstep(0.0, 0.05, t)

func _process(dt: float) -> void:
	for b in blasts:
		if not b.live: continue
		b.t += dt / b.dur
		if b.t >= 1.0:
			b.live = false; b.ball.visible = false; b.shell.visible = false; b.ring.visible = false; b.light.visible = false; continue
		_apply(b)
