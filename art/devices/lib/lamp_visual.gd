class_name LampVisual
extends MachineVisual
## Base of the real lamps: warm glow part plus Light3Ds, dimmed and flickering when the supply sags.
## At most SHADOWED lamps near the camera cast shadows, so a big base stays cheap.
const WARM := Color(1.0, 0.86, 0.68)
const SHADOWED := 4
static var _casting := 0
var lights: Array[Light3D] = []
var energies := PackedFloat32Array()
var sizes := PackedFloat32Array()      ## light_size as designed: soft (PCSS) shadows only on high quality, they cost 3 ms of GPU in a lit base
var glow: MeshInstance3D
var glow_level := 3.0
var shadow_range := 0.0               ## > 0: lights cast shadows when the camera is this near
var _level := -1.0
var _warm := 0.0
var _clock := randf() * 100.0
var _cast := false
var _seen := 0

## Machines far from the player are not refreshed, but a dark window must go dark all the same.
func _ready() -> void:
	if device == null: return
	var t := Timer.new(); t.wait_time = 0.5; t.autostart = true; add_child(t); t.timeout.connect(_late)
func _late() -> void:
	if Time.get_ticks_msec() - _seen > 400: super.refresh(0.5)
func refresh(dt: float) -> void: _seen = Time.get_ticks_msec(); super.refresh(dt)
func light(l: Light3D, energy: float, pos: Vector3, rot := Vector3.ZERO, fade_from := 34.0) -> Light3D:
	l.light_color = WARM; l.position = pos; l.rotation_degrees = rot; l.light_energy = energy; l.shadow_enabled = false
	l.shadow_caster_mask = Defs.NOT_LIFE                                       # keeps the shadow map cached; see Defs.R_LIFE
	if def.get("place", "indoor") == "indoor": l.light_cull_mask = Defs.NOT_LIFE      # nothing alive inside a room
	l.distance_fade_enabled = true; l.distance_fade_begin = fade_from; l.distance_fade_length = fade_from * 0.3; l.light_specular = 0.35
	add_child(l); lights.append(l); energies.append(energy); sizes.append(l.light_size)
	return l
func animate(dt: float) -> void:
	var want := 1.0
	if device: want = clampf(device.powered, 0.0, 1.0) * float(device.settings.get("brightness", 100.0)) * 0.01 if device.active else 0.0
	_clock += dt; _warm = want if dt <= 0.0 else DevKit.ease_to(_warm, want, 9.0 if want > _warm else 14.0, dt)
	var lv := _warm
	if want > 0.02 and device and device.powered < 0.95:           # brown-out: the ballast cannot hold the arc
		lv *= 0.55 + 0.45 * absf(sin(_clock * 13.0) * sin(_clock * 7.3 + 1.0)) if fmod(_clock, 2.7) > 0.5 else 0.12
	if absf(lv - _level) < 0.004: return
	_level = lv
	if glow: DevGlow.put(glow, WARM, glow_level * lv, 0.0, Color(0.72, 0.70, 0.62))
	for i in lights.size(): lights[i].light_energy = energies[i] * lv; lights[i].visible = lv > 0.01
func draw() -> void:
	if shadow_range <= 0.0 or not is_inside_tree(): return
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else INF
	if _cast and (d > shadow_range * 1.2 or _level < 0.05): _set_cast(false)
	elif not _cast and d < shadow_range and _level > 0.05 and _casting < SHADOWED: _set_cast(true)
func _set_cast(on: bool) -> void:
	_cast = on; _casting += 1 if on else -1
	var soft: bool = Game.env != null and Game.env.get("quality") == "high"
	for i in lights.size(): lights[i].shadow_enabled = on; lights[i].light_size = sizes[i] if soft or not on else 0.0
func _exit_tree() -> void:
	if _cast: _set_cast(false)
