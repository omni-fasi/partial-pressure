class_name Player
extends CharacterBody3D
## First-person diver. The origin is always the lowest point of the body: feet when standing, fins when swimming.
## The eye keeps its world position whenever the body changes shape, so flooding, ledges and hatches never make the view jump.
## Runs before every other physics process (see PRIORITY) so a moving submarine carries the player and never lags behind.

signal held_changed()

enum Mode { WALK, SWIM, CLIMB, LEDGE, HELM }

const PRIORITY := -100
const RADIUS := 0.28
const STAND_H := 1.72
const SMALL_H := 1.0                     ## crouched, on ladders and ledges
const LAMP_ENERGY := 13.0
const SWIM_H := 0.66                     ## stretched out flat: fits under a base that stands a metre off the seabed
const EYE_STAND := 1.58
const EYE_CROUCH := 0.84
const EYE_SWIM := 0.46
const EYE_SMALL := 0.72
const EYE_SIT := 1.18
const FLOAT_EYE := 0.17                  ## eye height above the water when floating at the surface
const WALK := 3.1
const SPRINT := 4.9
const CROUCH := 1.6
const SWIM := 2.5
const SWIM_SPRINT := 3.9
const JUMP := 3.8
const STEP_UP := 0.38
const STEP_LOW := 0.21
const HOTBAR := 8
const START_KIT := {"builder": 1, "cutter": 1, "welder": 1, "scanner": 1, "flare": 4, "ration": 3, "water_bottle": 3, "medkit": 1, "o2_ampoule": 2, "soda_lime": 1}

# ---- contract
var camera: Camera3D
var medium := Medium.new()
var physio: Physiology
var suit: Suit
var inventory := Inventory.new(32, "Pockets")
var held_slot := 0
var swimming := false
var aboard: Structure                    ## the submarine we are inside
var controlling: Object                  ## helm target
var noise := 0.0                         ## 0..1, what creatures hear
var focus := {}                          ## what the crosshair is on: {title, lines, actions:[{action, key, text}], hold, progress, node}; {} = nothing
var tool_info := {}                      ## held tool prompt: {title, lines, actions, progress}; {} = nothing
# ---- extra, for UI and other systems
var mode := Mode.WALK
var dead := false
var death_cause := ""
var exertion := 0.0                      ## 0..1 smoothed
var lamp_on := false
var submersion := 0.0                    ## 0 dry .. 1 completely under
var surface_y := 0.0                     ## world height of the water the body is in
var respawn_in := 0.0                    ## seconds left before an automatic respawn when no window is open
var mouse_sensitivity := 0.0022
var invert_y := false
var base_fov := 75.0
var motion_scale := 1.0                  ## 0 switches off bob, sway and shake
var head: Node3D
var hands: Hands
var interactor: Interactor
var lamp: SpotLight3D

var _home: Node                          ## parent while not aboard
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _h := STAND_H                        ## height of the collision shape now
var _eye := EYE_STAND                    ## current eye height above the origin
var _pitch := 0.0
var _prev_pos := Vector3.ZERO            ## parent-local position one physics tick ago, for render interpolation
var _lvel := Vector3.ZERO                ## velocity in the parent's frame while aboard
var _sub_xf := {}                        ## uid -> Transform3D one tick ago
var _off_board := 0.0
var _depth := 0.0                        ## metres of water above the origin
var _move_in := Vector2.ZERO
var _updown := 0.0
var _input_on := false
var _need_release := false               ## a window just closed: ignore the key that closed it
var _look_acc := Vector2.ZERO
var _coyote := 0.0
var _jump_buf := 0.0
var _fall_v := 0.0
var _seat := Transform3D.IDENTITY
var _ledge_a := Vector3.ZERO
var _ledge_b := Vector3.ZERO
var _ledge_t := 0.0
var _ledge_dur := 0.5
var _ledge_probe := 0.0
var _climb_key := Vector4i.ZERO
var _climb_s: Structure
var _regrab := 0.0
var _stuck_t := 0.0
var _water_v := Vector3.ZERO
var _water_t := 0.0
var _bob := 0.0
var _kick := 0.0
var _trauma := 0.0
var _roll := 0.0
var _cam_t := 0.0
var _step_side := 1.0
var _breath_t := 0.0
var _breath_in := false
var _vented := 0.0                       ## mol the suit let out since the last exhale, for bubbles
var _heart_t := 0.0
var _gasp_t := 0.0
var _was_wet := false
var _bed := {}                           ## {structure: uid, device: uid}
var _started := false
var _record := 0

func _init() -> void:
	physio = Physiology.new()
	suit = Suit.new()
	collision_layer = Defs.L_PLAYER
	collision_mask = Defs.L_SOLID
	process_physics_priority = PRIORITY
	platform_floor_layers = 0            # moving hulls carry us by parenting, never by floor velocity
	platform_wall_layers = 0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.28
	safe_margin = 0.01

func _ready() -> void:
	_home = get_parent()
	_capsule = CapsuleShape3D.new(); _capsule.radius = RADIUS; _capsule.height = STAND_H
	_shape = CollisionShape3D.new(); _shape.shape = _capsule; _shape.position.y = STAND_H * 0.5; add_child(_shape)
	head = Node3D.new(); head.name = "Head"; head.position.y = _eye; add_child(head)
	camera = Camera3D.new(); camera.name = "Camera"; camera.near = 0.04; camera.far = 900.0; camera.fov = base_fov; head.add_child(camera)
	camera.make_current()
	lamp = SpotLight3D.new(); lamp.name = "Lamp"; lamp.position = Vector3(0.07, 0.17, -0.05)
	lamp.spot_range = 40.0; lamp.spot_angle = 50.0; lamp.spot_angle_attenuation = 5.0; lamp.spot_attenuation = 0.85; lamp.light_energy = LAMP_ENERGY
	lamp.light_color = Color(1.0, 0.95, 0.86); lamp.light_volumetric_fog_energy = 0.6; lamp.shadow_enabled = true; lamp.shadow_bias = 0.06
	lamp.light_cull_mask = 0xFFFFF & ~Hands.LAYER; lamp.visible = false; lamp.light_projector = _beam()
	camera.add_child(lamp)
	hands = Hands.new(); hands.player = self; hands.name = "Hands"; camera.add_child(hands)
	interactor = Interactor.new(); interactor.player = self; interactor.name = "Interactor"; add_child(interactor)
	inventory.changed.connect(_on_inventory_changed); suit.changed.connect(_on_inventory_changed)
	Sim.stepped.connect(_on_sim_step)
	Events.game_saving.connect(_on_saving); Events.game_loading.connect(_on_loading)
	Events.device_used.connect(_on_device_used)
	Events.structure_removed.connect(_on_structure_removed)
	Events.explosion.connect(_on_explosion); Events.panel_ruptured.connect(_on_panel_ruptured)
	set_physics_process(false)

func start(is_new: bool) -> void:
	_started = true
	if is_new:
		if inventory.is_empty():
			var kit := START_KIT
			for id in kit: inventory.add(id, kit[id])
			if Game.creative: inventory.add("cutter_mk2"); inventory.add("scooter"); inventory.add("speargun")
		_place(_respawn_spot())
		if ResourceLoader.exists("res://main/starter_base.gd"):        # first look: whatever the lander wants read first
			var sb: Variant = load("res://main/starter_base.gd")
			if sb and sb.has_method("spawn_transform") and global_position.distance_to(sb.spawn_point()) < 0.8:
				var f: Vector3 = -(sb.spawn_transform() as Transform3D).basis.z; rotation.y = atan2(-f.x, -f.z)
	set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hands.refresh()

# ------------------------------------------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _captured():
		if _started and not _ui_open() and not get_tree().paused:      # click back into the game after alt-tab
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _need_release = true
		return
	if not _started or dead or _ui_open(): return
	if event is InputEventMouseMotion:
		if _captured(): look_by((event as InputEventMouseMotion).screen_relative * mouse_sensitivity)      # unscaled: the same turn at any window size
		return
	if not event.is_pressed() or event.is_echo(): return
	for i in HOTBAR:
		if event.is_action_pressed("slot_%d" % (i + 1)): select_slot(i); return
	if event.is_action_pressed("slot_next"): select_slot((held_slot + 1) % HOTBAR)
	elif event.is_action_pressed("slot_prev"): select_slot((held_slot + HOTBAR - 1) % HOTBAR)
	elif event.is_action_pressed("flashlight"): set_lamp(not lamp_on)
	elif event.is_action_pressed("helmet"): toggle_helmet()
	elif event.is_action_pressed("suit_gas"): switch_gas()

## The mouse steers the view. A display without a pointer (headless, a test driver) cannot capture one, so its motion always counts.
func _captured() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not DisplayServer.has_feature(DisplayServer.FEATURE_MOUSE)

## Turns the view. At a helm that steers with the mouse the motion goes to the machine instead.
func look_by(d: Vector2) -> void:
	if invert_y: d.y = -d.y
	_look_acc += d
	if mode == Mode.HELM:
		if controlling and controlling.has_method("uses_look") and controlling.uses_look(): return
		rotation.y = clampf(wrapf(rotation.y - d.x - _seat_yaw(), -PI, PI), -2.2, 2.2) + _seat_yaw()
	else: rotation.y = wrapf(rotation.y - d.x, -PI, PI)
	_pitch = clampf(_pitch - d.y, -1.54, 1.54)

func _ui_open() -> bool: return Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and Game.ui.is_open()
func pressed(action: String) -> bool: return _input_on and Input.is_action_pressed(action)
func just_pressed(action: String) -> bool: return _input_on and Input.is_action_just_pressed(action)

func _read_input() -> void:
	var open := _ui_open()
	_input_on = not open and not dead and physio.conscious()
	if open: _need_release = true
	elif _need_release and not (Input.is_action_pressed("interact") or Input.is_action_pressed("alt_interact") or Input.is_action_pressed("primary") or Input.is_action_pressed("secondary")): _need_release = false
	_move_in = Vector2.ZERO; _updown = 0.0
	if not _input_on: return
	_move_in = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_forward", "move_back")).limit_length(1.0)
	_updown = Input.get_axis("crouch", "jump")

## True when tools and interaction may react (no window, no key still held from closing one).
func can_act() -> bool: return _input_on and not _need_release and mode != Mode.HELM and mode != Mode.LEDGE

# ------------------------------------------------------------------------------------------------- physics tick
func _physics_process(dt: float) -> void:
	_read_input()
	_track_subs()
	if aboard: velocity = _frame() * _lvel
	up_direction = _up()
	_prev_pos = position
	medium = Sim.sample(eye_pos())
	_update_aboard(dt)
	_measure_water()
	_stay_above_ground()
	_track_water_sounds()
	_regrab = maxf(0.0, _regrab - dt); _ledge_probe = maxf(0.0, _ledge_probe - dt)
	_jump_buf = 0.13 if just_pressed("jump") else maxf(0.0, _jump_buf - dt)
	match mode:
		Mode.WALK: _tick_walk(dt)
		Mode.SWIM: _tick_swim(dt)
		Mode.CLIMB: _tick_climb(dt)
		Mode.LEDGE: _tick_ledge(dt)
		Mode.HELM: _tick_helm(dt)
	swimming = mode == Mode.SWIM
	if aboard: _lvel = _frame().inverse() * velocity
	_ease_eye(dt)
	_check_stuck(dt)
	head.position = Vector3(0, _eye, 0)              # rays of this tick start at the true eye, not the interpolated one
	head.rotation = Vector3(_pitch, 0, 0)
	interactor.tick(dt)
	if lamp_on: _dim_lamp(dt)
	hands.tick(dt)
	_update_noise(dt)
	if dead: _tick_dead(dt)

func _up() -> Vector3: return (get_parent() as Node3D).global_basis.y.normalized() if aboard else Vector3.UP
func _frame() -> Basis: return (get_parent() as Node3D).global_basis.orthonormalized()
func eye_pos() -> Vector3: return global_position + up_direction * _eye
## Where the diver sees from, for whatever streams the world: the eye, or the camera of a vehicle flown from a console.
func viewpoint() -> Vector3:
	if mode == Mode.HELM and controlling and is_instance_valid(controlling) and controlling.has_method("rov"):
		var r: Variant = controlling.call("rov")
		if r is Node3D and is_instance_valid(r) and (r as Node3D).is_inside_tree(): return (r as Node3D).global_position
	return global_position
func look_dir() -> Vector3: return -(global_basis.orthonormalized() * Basis(Vector3.RIGHT, _pitch)).z
func _flat_look() -> Vector3: return -global_basis.z.normalized()
func height() -> float: return _h
func _is_low() -> bool: return _h < STAND_H
func is_heavy() -> bool: return suit.is_hard()                       ## walks on the seabed instead of swimming

## Where the water stands on the body. The head and the feet can be in different rooms (moon pool, hatch).
func _measure_water() -> void:
	var y := global_position.y
	if medium.wet:
		surface_y = medium.surface_y; _depth = maxf(surface_y - y, _eye + 0.1)
	else:
		var f := Sim.sample(global_position + up_direction * 0.03)
		if not f.wet: _depth = 0.0; surface_y = y - 10.0
		else:
			surface_y = f.surface_y
			if medium.structure and medium.comp and f.comp != medium.comp:   # water ends at the floor between the two cells
				var s := medium.structure; var l := s.to_local(f.pos)
				surface_y = minf(surface_y, (s.xform * Vector3(l.x, (floorf(l.y / Defs.CELL) + 1.0) * Defs.CELL, l.z)).y)
			_depth = clampf(surface_y - y, 0.0, _eye)
	submersion = clampf(_depth / height(), 0.0, 1.0)

var _cave_ok := Vector3.INF              ## the last place in a cave where the body was in open water
## Terrain is a one-sided sheet and its collision loads around the player: never end up beneath it, unless a cave is there.
func _stay_above_ground() -> void:
	if medium.structure or mode == Mode.HELM or mode == Mode.LEDGE: return
	var ground := WorldGen.height(global_position.x, global_position.z)
	if global_position.y >= ground - 0.7: _cave_ok = Vector3.INF; return
	var caves := Game.sys("caves")
	if caves and caves.has_method("holds"):
		if caves.holds(global_position): _cave_ok = global_position; return
		if _cave_ok != Vector3.INF and global_position.distance_to(_cave_ok) < 3.0:      # pushed into the cave wall: back into the water, not up through the roof
			global_position = _cave_ok; velocity = Vector3.ZERO; _prev_pos = position; return
	global_position.y = ground + 0.15; velocity.y = maxf(velocity.y, 0.0); _prev_pos = position

# ---- walking (also the seabed in a hard suit)
func _tick_walk(dt: float) -> void:
	var heavy := is_heavy()
	if not heavy and (medium.wet or _depth > 1.32): _enter_swim(); _tick_swim(dt); return
	if _try_climb(): return
	var up := up_direction; var wet := submersion
	var want_small := pressed("crouch") and not (heavy and wet > 0.9)
	if _h < SMALL_H and _fits(global_position + up * 0.05, SMALL_H): _set_height(SMALL_H)
	if want_small and _h == STAND_H: _set_height(SMALL_H)
	elif not want_small and _is_low() and _can_stand(): _set_height(STAND_H)
	var dir := global_basis.orthonormalized() * Vector3(_move_in.x, 0, _move_in.y)
	var run := pressed("sprint") and _move_in.y < 0.1 and not _is_low()
	var speed := CROUCH if _is_low() else (SPRINT if run else WALK)
	speed *= lerpf(1.0, 0.42, smoothstep(0.12, 0.8, wet)) * _speed_factor()
	if heavy: speed *= 0.75 if wet < 0.5 else 1.45
	var grounded := is_on_floor()
	_coyote = 0.12 if grounded else maxf(0.0, _coyote - dt)
	var vy := velocity.dot(up); var flat := velocity - up * vy
	flat = flat.move_toward(dir * speed, (30.0 if grounded else 7.0) * dt * lerpf(1.0, 0.35, wet))
	if wet > 0.0: flat *= exp(-wet * 0.8 * dt)
	vy -= Defs.G * lerpf(1.0, 0.24, clampf(wet * 1.25, 0.0, 1.0)) * dt
	if wet > 0.05: vy *= exp(-wet * 1.4 * dt)
	if _jump_buf > 0.0:
		if not grounded or _facing_step() or wet > 0.25:
			var spin := wet > 0.25 and _move_in == Vector2.ZERO
			if _start_ledge(_wish_flat(), 0.42, 1.35, 1.5 if wet > 0.25 else 0.85, global_position.y, spin): return
		if _coyote > 0.0 and not _is_low():
			vy = JUMP * lerpf(1.0, 0.8, wet); _coyote = 0.0; _jump_buf = 0.0; grounded = false; exertion = minf(1.0, exertion + 0.06)
	elif wet > 0.25 and _ledge_probe <= 0.0 and (pressed("jump") or (_move_in.y < -0.3 and _facing_step())):      # wading at a pool rim: push on and climb out
		_ledge_probe = 0.1; var jumping := pressed("jump")
		if _start_ledge(_wish_flat(), 0.42, 1.35, 1.5 if jumping else 0.85, global_position.y, jumping and _move_in == Vector2.ZERO): return
	if heavy and wet > 0.8 and pressed("jump"): vy = minf(vy + 6.0 * dt, 1.9)       # hard suit thruster
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.28 if grounded and vy <= 0.1 else 0.0
	velocity = flat + up * vy
	_fall_v = maxf(0.0, -vy)
	var before := flat
	move_and_slide()
	if _move_in != Vector2.ZERO and is_on_wall():
		if not (grounded and _try_step(before, dt)): _round_edge(before, dt, [global_basis.x.normalized()], STEP_LOW if grounded else 0.0)
	if is_on_floor() and not grounded: _land(wet)
	_footsteps(dt, flat.length(), grounded)
	_exert(dt, (0.75 if run else 0.2) * clampf(flat.length() / WALK, 0.0, 1.0) + wet * 0.15 * minf(1.0, flat.length()))

func _facing_step() -> bool: return is_on_wall() and get_wall_normal().dot(_wish_flat()) < -0.5
func _wish_flat() -> Vector3:
	var d := global_basis.orthonormalized() * Vector3(_move_in.x, 0, _move_in.y)
	return d.normalized() if d.length_squared() > 0.01 else _flat_look()

func _land(wet: float) -> void:
	if _fall_v > 2.0: _trauma = minf(0.5, _trauma + _fall_v * 0.018 * (1.0 - wet)); _step_sound(1.0)
	if _fall_v > 9.0 and wet < 0.3: hurt((_fall_v - 9.0) * 9.0, "a fall")

## CharacterBody3D stops dead at sills and machine plinths; lift over anything up to STEP_UP.
func _try_step(flat: Vector3, dt: float) -> bool:
	if flat.length() < 0.4 or get_wall_normal().dot(flat.normalized()) > -0.25: return false
	return _step_over(flat, dt, STEP_LOW) or _step_over(flat, dt, STEP_UP)
func _step_over(flat: Vector3, dt: float, by: float) -> bool:         # low first: a door leaves little headroom over its sill
	var up := up_direction; var t := global_transform; var rise := up * by
	if test_move(t, rise): return false
	t.origin += rise
	var fwd := flat.normalized() * maxf(flat.length() * dt * 1.5, 0.12)
	if test_move(t, fwd): return false
	t.origin += fwd
	var hit := KinematicCollision3D.new()
	if not test_move(t, -rise * 1.05, hit): return false
	if hit.get_normal().dot(up) < 0.6: return false
	var to := t.origin + hit.get_travel(); var lift := (to - global_position).dot(up)
	if lift < 0.02: return false
	global_position = to; _eye -= lift; velocity = flat
	return true

## Caught on a door jamb or hatch rim: if the way is clear a hand's width to one side, drift there.
func _round_edge(want: Vector3, dt: float, sides: Array, rise: float) -> void:
	if want.length() < 0.4 or get_wall_normal().dot(want.normalized()) > -0.5: return
	var fwd := want.normalized() * 0.30; var lift := up_direction * rise
	for d: float in [0.10, 0.20, 0.32, 0.46]:                # 0.46: a moon pool rim met from below, body radius and all
		for side: Vector3 in sides:
			for sg: float in [1.0, -1.0]:
				var t := global_transform; var off := side * sg * d
				if test_move(t, off): continue
				t.origin += off
				if rise > 0.0:
					if test_move(t, lift): continue
					t.origin += lift
				if test_move(t, fwd): continue
				move_and_collide(off.normalized() * minf(d, 1.8 * dt)); return

# ---- swimming
func _enter_swim() -> void:
	if mode != Mode.SWIM and velocity.length() > 1.6: _splash(clampf(velocity.length() / 6.0, 0.2, 1.0))
	mode = Mode.SWIM; floor_snap_length = 0.0
	if _h > SWIM_H:
		var lift := maxf(0.0, _eye - EYE_SWIM); _set_height(SWIM_H)
		if not test_move(global_transform, up_direction * lift): global_position += up_direction * lift; _eye -= lift

func _tick_swim(dt: float) -> void:
	var up := up_direction
	if is_heavy() and _depth > 0.0: _leave_swim(); return
	# feet can reach the floor and the head is out: stand up
	if not medium.wet:
		var hit := KinematicCollision3D.new(); var reach := EYE_STAND - _eye + 0.06
		if test_move(global_transform, -up * reach, hit) and hit.get_normal().dot(up) > 0.6 and _depth + hit.get_travel().length() < 1.12:
			global_position += hit.get_travel(); _eye += hit.get_travel().length(); _leave_swim(); return
		if _depth <= 0.0: _leave_swim(); return
	var sprint := pressed("sprint"); var scoot := hands.scooter_active()
	var look := Basis(global_basis.orthonormalized() * Basis(Vector3.RIGHT, _pitch))
	var wish := look * Vector3(_move_in.x, 0, _move_in.y) + up * _updown
	if scoot and wish.length_squared() < 0.05: wish = -look.z
	wish = wish.limit_length(1.0)
	var speed := (SWIM * 2.0 if scoot else (SWIM_SPRINT if sprint else SWIM)) * _speed_factor() * suit.speed_factor()
	if _move_in.y > 0.5: speed *= 0.75                       # nobody fins backwards well
	_kick += dt * (0.0 if wish == Vector3.ZERO else (9.5 if sprint and not scoot else 5.5))
	speed *= 1.0 + (0.0 if scoot else 0.09 * sin(_kick))
	_water_t -= dt
	if _water_t <= 0.0: _water_t = 0.2; _find_current()
	_water_v = _water_v.lerp(_target_current, 1.0 - exp(-2.0 * dt))
	var rel := velocity - _water_v; var goal := wish * speed
	var k := (2.9 if goal.length_squared() > rel.length_squared() else 2.2) if wish != Vector3.ZERO else 1.15
	rel = goal + (rel - goal) * exp(-k * dt)
	var floating := not medium.wet or (surface_y - eye_pos().y < 0.05 and medium.comp != null)
	if floating and wish.dot(up) > -0.3:                     # ride at the surface instead of bouncing through it
		var dy := _water_top() + FLOAT_EYE - eye_pos().y
		var vy := rel.dot(up)
		var target := clampf(dy * 5.0, -2.2, 1.8) + sin(Sim.time * 1.7) * 0.05
		rel += up * ((vy - Defs.G * 0.7 * dt if dy < -0.3 else lerpf(vy, target, 1.0 - exp(-9.0 * dt))) - vy)
	elif wish == Vector3.ZERO: rel -= up * 0.05 * dt          # a hair heavy, like a trimmed diver
	velocity = rel + _water_v
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	if not medium.wet and _ledge_probe <= 0.0 and (pressed("jump") or _move_in.y < -0.3):
		_ledge_probe = 0.1
		var spin := pressed("jump") and _move_in == Vector2.ZERO
		if _start_ledge(_wish_flat(), -0.25, 1.25, 1.5 if pressed("jump") else 1.0, surface_y, spin): return
	var before := velocity
	move_and_slide()
	if wish != Vector3.ZERO and is_on_wall(): _round_edge(before, dt, [look.x, look.y], 0.0)
	_exert(dt, (0.14 if scoot else (0.95 if sprint else 0.45)) * wish.length())

## Height of the water to float on: the open sea has waves.
func _water_top() -> float:
	if medium.comp == null and surface_y == 0.0 and Game.env and Game.env.has_method("surface_height"): return maxf(0.0, Game.env.surface_height(global_position))
	return surface_y

func _leave_swim() -> void:
	mode = Mode.WALK; motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	if _can_stand(): _set_height(STAND_H)

var _target_current := Vector3.ZERO
## Current at the diver, weaker near the bottom and in the lee of a hull.
func _find_current() -> void:
	_target_current = Vector3.ZERO
	if medium.comp or global_position.y > -0.2: return
	var p := global_position
	if p.y < WorldGen.height(p.x, p.z) - 0.5:                # in a cave: its own water, not the sea's
		var caves := Game.sys("caves")
		if caves and caves.has_method("current_at"): _target_current = caves.current_at(p); return
	var c := Ocean.current(p, Sim.time) * 0.55
	c *= clampf(0.35 + (p.y - WorldGen.height(p.x, p.z)) * 0.16, 0.35, 1.0)
	for s: Structure in Sim.structures.values():
		var cell := Structure.cell_of(s.to_local(p))
		for d in Structure.DIRS:
			if s.cell_comp.has(cell + d): _target_current = c * 0.12; return
	_target_current = c

# ---- ledges: moon pool rims, hatch rims, decks, plinths
## Looks for a floor to climb onto. Heights are measured from `ref_y`. `spin` also tries the other directions.
func _start_ledge(dir: Vector3, low: float, high: float, reach: float, ref_y: float, spin := false) -> bool:
	var up := up_direction
	dir = (dir - up * dir.dot(up)).normalized()
	if dir == Vector3.ZERO: return false
	var origin := global_position + up * (ref_y - global_position.y)
	var space := get_world_3d().direct_space_state
	var top := origin + up * (high + 0.3)
	var eye := eye_pos()
	if _ray(space, eye, top): top = origin + up * maxf(low + 0.3, minf(high, (eye - origin).dot(up) + 0.1))
	for i in (8 if spin else 1):
		var d := dir.rotated(up, [0.0, 0.785, -0.785, 1.571, -1.571, 2.356, -2.356, PI][i])
		var r := 0.42
		while r <= reach:
			var from := top + d * r
			if _ray(space, top, from): break
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - up * ((from - origin).dot(up) - low), collision_mask, [get_rid()]))
			if not hit.is_empty() and (hit.normal as Vector3).dot(up) > 0.75:
				var at: Vector3 = hit.position
				var further := at + d * 0.2
				if _fits(further + up * 0.05, SMALL_H) and _ray(space, further + up * 0.2, further - up * 0.15): at = further
				if _fits(at + up * 0.05, SMALL_H): _begin_ledge(at + up * 0.02); return true
			r += 0.18
	return false

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, collision_mask, [get_rid()])).is_empty()

func _begin_ledge(to: Vector3) -> void:
	if mode == Mode.WALK or mode == Mode.CLIMB:              # pull the legs up, keep the eye
		if _h > SMALL_H: _set_height(SMALL_H)
	var par := get_parent() as Node3D
	_ledge_a = position; _ledge_b = par.global_transform.affine_inverse() * to
	_ledge_t = 0.0; _ledge_dur = clampf(0.34 + _ledge_a.distance_to(_ledge_b) * 0.2, 0.4, 0.95)
	mode = Mode.LEDGE; velocity = Vector3.ZERO; _jump_buf = 0.0
	if submersion > 0.2: Sfx.play("splash", global_position)
	hands.pull_up(_ledge_dur)

func _tick_ledge(dt: float) -> void:
	_ledge_t = minf(1.0, _ledge_t + dt / _ledge_dur)
	var rise := smoothstep(0.0, 0.7, _ledge_t); var go := smoothstep(0.3, 1.0, _ledge_t)
	position = Vector3(lerpf(_ledge_a.x, _ledge_b.x, go), lerpf(_ledge_a.y, _ledge_b.y, rise), lerpf(_ledge_a.z, _ledge_b.z, go))
	velocity = Vector3.ZERO; _exert(dt, 0.6)
	if _ledge_t >= 1.0:
		mode = Mode.WALK; _coyote = 0.1; _regrab = 0.5
		if _can_stand(): _set_height(STAND_H)
		_step_sound(0.7)

# ---- ladders and open hatches between dry decks
## Panel key of a climbable opening above (want_up) or below the body, or an empty array.
func _opening(s: Structure, above: bool) -> Array:
	var l := s.to_local(global_position + up_direction * (0.35 if above else 0.2)); var c := Structure.cell_of(l)
	var k := Vector4i(c.x, c.y if above else c.y - 1, c.z, 1)
	if not s.panels.has(k): return []
	var p: Panel3 = s.panels[k]
	if not (p.type == "ladder" or (p.type.begins_with("hatch") and (p.open or p.ruptured))): return []
	var ctr := Structure.face_center(k)
	if Vector2(ctr.x - l.x, ctr.z - l.z).length() > 0.8: return []
	return [k]

func _try_climb() -> bool:
	var s := medium.structure
	if s == null or _regrab > 0.0: return false
	var fwd := _move_in.y < -0.3
	var above := _opening(s, true)
	if not above.is_empty() and ((fwd and _pitch > 0.42) or (pressed("jump") and _pitch > 0.2)): return _begin_climb(s, above[0])
	var below := _opening(s, false)
	if below.is_empty(): return false
	var ctr := s.to_world(Structure.face_center(below[0]) - Vector3(0, 0.9, 0))
	if Sim.sample(ctr).wet: return false                     # water under the hatch: just drop in
	if (pressed("crouch") or (fwd and _pitch < -0.75)) or (not is_on_floor() and velocity.dot(up_direction) < -0.8): return _begin_climb(s, below[0])
	return false

func _begin_climb(s: Structure, k: Vector4i) -> bool:
	_climb_s = s; _climb_key = k; mode = Mode.CLIMB; velocity = Vector3.ZERO
	_set_height(SMALL_H)
	return true

func _tick_climb(dt: float) -> void:
	var s := _climb_s; var up := up_direction
	if s == null or not s.panels.has(_climb_key) or medium.wet: mode = Mode.WALK; return
	var l := s.to_local(global_position); var ctr := Structure.face_center(_climb_key)
	var above := l.y > ctr.y - 0.4
	var want := _updown
	if want == 0.0 and _move_in.y != 0.0: want = -signf(_move_in.y) * (1.0 if _pitch > -0.55 else -1.0)
	if just_pressed("jump") and _pitch < 0.1 and not above: mode = Mode.WALK; _regrab = 0.5; return
	var k := 1.0 - exp(-10.0 * dt)
	var next := Vector3(lerpf(l.x, ctr.x, k), l.y + want * 2.1 * _speed_factor() * dt, lerpf(l.z, ctr.z, k))
	if want > 0.0:
		var c := Structure.cell_of(l + Vector3(0, SMALL_H, 0)); var lid := Vector4i(c.x, c.y, c.z, 1); var over: Panel3 = s.panels.get(lid)
		if over and lid != _climb_key and next.y + SMALL_H > (c.y + 1) * Defs.CELL - 0.1 and over.type != "ladder" and over.open_area() < 0.5: next.y = l.y     # shut overhead
		if next.y > ctr.y + 0.12:
			global_position = s.to_world(next)
			if _start_ledge(_flat_look(), -0.35, 0.6, 1.5, s.to_world(ctr).y, true): _regrab = 0.6; return
			if over and lid != _climb_key and (over.type == "ladder" or (over.type.begins_with("hatch") and over.open)): _climb_key = lid
			else: next.y = minf(next.y, ctr.y + 0.14)
	elif want < 0.0:
		var hit := KinematicCollision3D.new()
		if not above and test_move(global_transform, up * want * 2.1 * dt * 2.0, hit) and hit.get_normal().dot(up) > 0.6:
			mode = Mode.WALK; _regrab = 0.4; return
		var c := Structure.cell_of(next + Vector3(0, 0.05, 0)); var below := Vector4i(c.x, c.y - 1, c.z, 1)
		if below != _climb_key and s.panels.has(below) and s.panels[below].type == "ladder": _climb_key = below
	global_position = s.to_world(next); velocity = Vector3.ZERO
	_bob += absf(want) * dt * 5.0
	if want != 0.0 and fposmod(_bob, 2.4) < dt * 5.0: Sfx.play("step_metal", global_position)
	_exert(dt, 0.45 * absf(want))

# ---- helm
## Sits the player down. `seat` is where the feet go, looking along -Z; world or structure-local space, whichever is nearer.
func begin_control(target: Object, seat: Transform3D) -> void:
	var par := get_parent() as Node3D
	if aboard and seat.origin.distance_to(global_position) > (par.global_transform * seat.origin).distance_to(global_position): _seat = seat
	else: _seat = par.global_transform.affine_inverse() * seat
	_seat.basis = _seat.basis.orthonormalized()
	controlling = target; mode = Mode.HELM; velocity = Vector3.ZERO; _look_acc = Vector2.ZERO
	var e := eye_pos(); position = _seat.origin; _eye = clampf((e - global_position).dot(up_direction), 0.4, 2.0)
	_prev_pos = position; _set_height(SMALL_H); rotation.y = _seat_yaw(); _pitch = 0.0
	_need_release = true; hands.refresh()

func end_control() -> void:
	if mode != Mode.HELM: return
	var t := controlling; controlling = null; mode = Mode.WALK; velocity = Vector3.ZERO; _need_release = true; _regrab = 0.4
	if not _fits(global_position + up_direction * 0.05, SMALL_H): _unstick()
	if _can_stand(): _set_height(STAND_H)
	if t and is_instance_valid(t) and t.has_method("released"): t.released(self)
	hands.refresh()

func _seat_yaw() -> float: return atan2(_seat.basis.z.x, _seat.basis.z.z)

func _tick_helm(dt: float) -> void:
	position = _seat.origin; velocity = Vector3.ZERO; _jump_buf = 0.0
	if controlling == null or not is_instance_valid(controlling): controlling = null; mode = Mode.WALK; _need_release = true; hands.refresh(); return
	if _input_on and not _need_release and just_pressed("interact"): end_control(); return
	if controlling.has_method("control"):
		controlling.control({"move": Vector3(_move_in.x, _updown, _move_in.y), "look": _look_acc, "boost": pressed("sprint"),
			"primary": pressed("primary") and not _need_release, "secondary": pressed("secondary") and not _need_release}, dt)
	_look_acc = Vector2.ZERO; _exert(dt, 0.05)

# ------------------------------------------------------------------------------------------------- body shape
func _set_height(h: float) -> void:
	_h = h; _capsule.height = h; _shape.position.y = h * 0.5
func _can_stand() -> bool: return _fits(global_position + up_direction * 0.05, STAND_H)
## Is there room for the body with its lowest point at `at`?
func _fits(at: Vector3, h: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); var c := CapsuleShape3D.new(); c.radius = RADIUS - 0.02; c.height = h - 0.06
	q.shape = c; q.collision_mask = collision_mask; q.exclude = [get_rid()]
	q.transform = Transform3D(_frame() if aboard else Basis.IDENTITY, at + up_direction * h * 0.5)
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _ease_eye(dt: float) -> void:
	var want := EYE_STAND
	match mode:
		Mode.SWIM: want = EYE_SWIM
		Mode.LEDGE, Mode.CLIMB: want = EYE_SMALL
		Mode.HELM: want = EYE_SIT
		_: want = EYE_CROUCH if _is_low() else EYE_STAND
	if dead: want = 0.3
	_eye = lerpf(_eye, want, 1.0 - exp(-(9.0 if absf(want - _eye) < 0.5 else 7.0) * dt))

## If the player pushes and nothing moves while something overlaps the body, step to the nearest free spot.
func _check_stuck(dt: float) -> void:
	if mode > Mode.SWIM or dead: _stuck_t = 0.0; return
	var trying := _move_in != Vector2.ZERO or _updown != 0.0
	if not trying or position.distance_squared_to(_prev_pos) > 1e-5: _stuck_t = maxf(0.0, _stuck_t - dt * 2.0); return
	_stuck_t += dt
	if _stuck_t > 0.7:
		_stuck_t = 0.0
		if not _fits(global_position, _h): _unstick()

func _unstick() -> void:
	var up := up_direction
	for r: float in [0.3, 0.6, 0.9, 1.3, 1.8, 2.4]:
		for i in 14:
			var d: Vector3 = Vector3.UP if i == 12 else (Vector3.DOWN if i == 13 else Vector3(cos(i * TAU / 12.0), 0.0, sin(i * TAU / 12.0)))
			var at := global_position + d * r
			if _fits(at + up * 0.05, SMALL_H): _eye -= (at - global_position).dot(up); global_position = at; _eye = clampf(_eye, 0.3, 1.7); _set_height(SMALL_H); return

# ------------------------------------------------------------------------------------------------- submarines
func _track_subs() -> void:
	if Sim.structures.size() < 2: return
	for s: Structure in Sim.structures.values():
		if s.kind == "sub": _sub_xf[s.uid] = [_sub_xf.get(s.uid, [s.xform, s.xform])[1], s.xform]

func _sub_velocity(s: Structure) -> Vector3:
	var e: Array = _sub_xf.get(s.uid, [])
	if e.is_empty(): return Vector3.ZERO
	var l: Vector3 = (e[1] as Transform3D).affine_inverse() * global_position
	return ((e[1] as Transform3D) * l - (e[0] as Transform3D) * l) / maxf(get_physics_process_delta_time(), 1e-4)

func _update_aboard(dt: float) -> void:
	if mode == Mode.HELM: return
	var s: Structure = medium.structure if medium.structure and medium.structure.kind == "sub" else null
	if s and not (s.body is Node3D and is_instance_valid(s.body) and s.body.is_inside_tree()): s = null
	if s == aboard: _off_board = 0.0; return
	if s == null:                                            # a bob through the hatch is not leaving
		_off_board += dt
		if _off_board < 0.12: return
	_board(s)

func _board(s: Structure) -> void:
	var v := velocity
	if aboard: v += _sub_velocity(aboard)
	var f := -global_basis.z; var par: Node3D = s.body if s else _home as Node3D
	if par == null: par = _home as Node3D
	reparent(par, true)
	aboard = s; _off_board = 0.0
	var l := par.global_basis.orthonormalized().inverse() * f
	basis = Basis(Vector3.UP, atan2(-l.x, -l.z)); scale = Vector3.ONE
	up_direction = _up()
	if aboard: v -= _sub_velocity(aboard)
	velocity = v; _lvel = _frame().inverse() * v; _prev_pos = position
	camera.make_current()

func _on_structure_removed(s: Structure) -> void:
	if s == aboard:                                          # its nodes are about to be freed: get out first
		if mode == Mode.HELM: end_control()
		_board(null)
	if s == _climb_s: _climb_s = null
	_sub_xf.erase(s.uid)

# ------------------------------------------------------------------------------------------------- body chemistry, 0.1 s
func _on_sim_step(dt: float) -> void:
	if not _started or dead: return
	var skipping := Game.state == Game.State.PLAYING and not Sim.running    # Game.skip_time drives the simulation (sleeping)
	if skipping: medium = Sim.sample(eye_pos()); exertion = 0.0
	var hp := physio.health
	var breath := suit.breath(medium)
	physio.step(dt, breath, medium, exertion, suit.insulation())
	_vented += suit.consume(dt, physio.breathing_lpm(), medium)          # bottle exhaust goes into a room by itself
	_trade_air(dt, breath)
	if skipping and physio.health < 8.0 and hp > 0.0:         # a bad night leaves you weak, not dead
		physio.health = 8.0; physio.dead = false; physio.cause = ""
	if medium.comp and not medium.wet and medium.temp > 335.0: hurt((medium.temp - 335.0) * 0.12 * dt, "burns")
	if physio.dead: die(physio.cause); return
	var d := int(-global_position.y)
	if d > _record: _record = d; Events.depth_record.emit(d)
	if Game.env and Game.env.has_method("set_effects"): Game.env.set_effects(physio.effects())

## Lungs take oxygen from the room and give back CO2 and warmth. Bottled gas is let out by the suit itself.
func _trade_air(dt: float, breath: Dictionary) -> void:
	var c := medium.comp
	if c == null or Game.creative: return
	var m := physio.metabolism()
	if breath.source == "room" and not medium.wet:
		var want: float = m.o2 * dt; var got := c.mix.remove(Defs.Gas.O2, want)
		c.mix.add(Defs.Gas.CO2, m.co2 * dt * (got / maxf(want, 1e-9)))
	c.add_heat(m.heat * dt)

func _speed_factor() -> float: return 1.0 if Game.creative else clampf(physio.speed_factor(), 0.25, 1.2)
func _exert(dt: float, v: float) -> void:
	exertion = move_toward(exertion, clampf(v + hands.effort(), 0.0, 1.0), dt * (0.5 if v > exertion else 0.18))

func hurt(amount: float, cause: String) -> void:
	if dead or Game.creative or amount <= 0.0: return
	physio.damage(amount, cause)
	if amount > 1.0:
		_trauma = minf(1.0, _trauma + amount * 0.02); Sfx.play("hurt", eye_pos())
		if Game.env and Game.env.has_method("flash"): Game.env.flash(Color(0.55, 0.05, 0.03), clampf(amount / 45.0, 0.12, 0.7))
	if physio.dead: die(physio.cause)
func heal(amount: float) -> void: physio.heal(amount)
func shake(strength: float) -> void: _trauma = minf(1.0, _trauma + strength)

# ------------------------------------------------------------------------------------------------- death
func die(cause: String) -> void:
	if dead: return
	if mode == Mode.HELM: end_control()
	dead = true; death_cause = cause; respawn_in = 6.0; mode = Mode.SWIM if submersion > 0.5 else Mode.WALK
	Game.state = Game.State.DEAD
	hands.refresh(); focus = {}; tool_info = {}
	if Game.difficulty == "hard": _drop_crate()
	Events.player_died.emit(cause)

func _tick_dead(dt: float) -> void:
	if _ui_open(): return                                    # a death screen is up; it calls respawn()
	respawn_in -= dt
	if respawn_in <= 0.0: respawn()

func respawn() -> void:
	if not dead: return
	dead = false; death_cause = ""
	physio.reset()
	velocity = Vector3.ZERO; _trauma = 0.0; _pitch = 0.0
	if aboard: _board(null)
	_place(_respawn_spot())
	Game.state = Game.State.PLAYING
	if not _breathable(medium): suit.emergency_fill(medium)
	hands.refresh(); Events.player_respawned.emit()

## Hard difficulty: everything except the builder stays where you died.
func _drop_crate() -> void:
	var lost: Array = []
	for i in inventory.slots.size():
		var s := inventory.slots[i]
		if s.is_empty() or s.id == "builder": continue
		lost.append(s); inventory.slots[i] = {}
	inventory.changed.emit()
	if not lost.is_empty(): ItemDrop.spawn_crate(lost, global_position + up_direction * 0.4)

func _breathable(m: Medium) -> bool:
	if m.comp == null: return not m.wet
	var o := m.partial(Defs.Gas.O2)
	return not m.wet and o > 15.0 and o < 150.0 and m.partial(Defs.Gas.CO2) < 3.5
func _room_ok(c: Compartment) -> bool:
	return not c.flooded() and c.water_depth() < 0.9 and c.partial(Defs.Gas.O2) > 15.0 and c.partial(Defs.Gas.O2) < 150.0 and c.partial(Defs.Gas.CO2) < 3.5

## Last bed, else the best dry room of the base, else the seabed beside it.
func _respawn_spot() -> Vector3:
	for s: Structure in Sim.structures.values():
		if s.uid != _bed.get("structure", -1) or not s.devices.has(_bed.get("device", -1)): continue
		var d: Device = s.devices[_bed.device]; var r := d.room()
		if r and _room_ok(r): return _floor_near(s, d.xform * Vector3(0.0, 0.6, 0.0))
	if Sim.base and Sim.base._dirty_rooms: Sim.base.rebuild_compartments()
	if ResourceLoader.exists("res://main/starter_base.gd") and Sim.base:
		var sb: Variant = load("res://main/starter_base.gd")
		if sb and sb.has_method("spawn_point"):                # only while the lander's living cell is still a room to breathe in
			var at := Sim.base.to_local(sb.spawn_point()); var c := Sim.base.comp_at_local(at + Vector3(0, 0.5, 0))
			if c and _room_ok(c): return _floor_near(Sim.base, at)
	if Sim.base:
		var best: Compartment = null
		for c in Sim.base.compartments:
			if _room_ok(c) and (best == null or c.cells.size() > best.cells.size()): best = c
		if best:
			var pick := best.cells[0]
			for c in best.cells:                             # a cell with a real floor, away from the moon pool
				var p: Panel3 = Sim.base.panels.get(Vector4i(c.x, c.y - 1, c.z, 1))
				if p and p.seals() and not p.def.get("operable", false) and not p.def.get("always_open", false): pick = c; break
			return _floor_near(Sim.base, Structure.cell_center(pick))
	return Vector3(4.0, WorldGen.height(4.0, 12.0) + 1.4, 12.0)

func _floor_near(s: Structure, local: Vector3) -> Vector3:
	var c := Structure.cell_of(local)
	return s.to_world(Vector3(local.x, c.y * Defs.CELL + 0.14, local.z))

## Puts the body at (or right beside) a world position and settles the state for it.
func _place(at: Vector3) -> void:
	velocity = Vector3.ZERO; _lvel = Vector3.ZERO
	_set_height(SMALL_H); global_position = at; up_direction = Vector3.UP
	if is_inside_tree() and not _fits(at + Vector3(0, 0.05, 0), SMALL_H):
		var room := Sim.sample(at + Vector3(0, 0.5, 0)).comp           # stay on the same side of the walls
		for r: float in [0.45, 0.8, 1.15]:
			var done := false
			for i in 12:
				var q := at + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * r
				if _fits(q + Vector3(0, 0.05, 0), SMALL_H) and Sim.sample(q + Vector3(0, 0.5, 0)).comp == room: global_position = q; done = true; break
			if done: break
	_eye = EYE_SWIM; medium = Sim.sample(global_position + Vector3(0, EYE_SWIM, 0))
	mode = Mode.SWIM if medium.wet and not is_heavy() else Mode.WALK
	if mode == Mode.WALK and _can_stand(): _set_height(STAND_H); _eye = EYE_STAND
	_prev_pos = position; _was_wet = medium.wet; _bob = 0.0
	head.position = Vector3(0, _eye, 0)

func teleport(world_pos: Vector3) -> void:
	if mode == Mode.HELM: end_control()
	if aboard: _board(null)
	_place(world_pos)

# ------------------------------------------------------------------------------------------------- things carried
func held() -> Dictionary: return inventory.slots[held_slot]
func select_slot(i: int) -> void:
	if i == held_slot or mode == Mode.HELM: return
	held_slot = clampi(i, 0, HOTBAR - 1); hands.refresh(); held_changed.emit()

## Adds items; what does not fit drops at the feet. Returns how much was dropped.
func give(id: String, n := 1, meta: Dictionary = {}) -> int:
	if n <= 0: return 0
	var left := inventory.add(id, n, meta)
	if left < n: Events.item_gained.emit(id, n - left)
	if left > 0:
		ItemDrop.spawn(id, left, camera.global_position + look_dir() * 0.7, look_dir() * 0.8, meta)
		Events.toast.emit("Pockets full. Dropped %d %s." % [left, Registry.item_name(id).to_lower()], "warn")
	return left

## Throws a slot (or part of it) into the world.
func drop_slot(i: int, n := 0) -> void:
	var s := inventory.slots[i]
	if s.is_empty(): return
	var k: int = s.count if n <= 0 else mini(n, s.count)
	var meta: Dictionary = s.get("meta", {})
	ItemDrop.spawn(s.id, k, camera.global_position + look_dir() * 0.6, velocity + look_dir() * 1.6, meta)
	s.count -= k
	if s.count <= 0: inventory.slots[i] = {}
	inventory.changed.emit()

func _on_inventory_changed() -> void:
	if hands and is_inside_tree(): hands.refresh()

## Uses a food, medical or suit item straight from a slot. Returns true when something happened.
func use_slot(i: int) -> bool:
	var s := inventory.slots[i]
	if s.is_empty() or dead: return false
	var def := Registry.item(s.id); var cat: String = def.get("cat", "")
	if s.id == "o2_ampoule":                                      # the suit meters it out only when nothing better is there
		suit.use_ampoule(); Sfx.play("breath_in", eye_pos()); Events.toast.emit("Ampoule in the mask. Forty breaths.", "good")
	elif s.id == "soda_lime":
		if suit.fit_cartridge(inventory): Sfx.play("valve", eye_pos()); Events.toast.emit("Fresh cartridge in the rebreather.", "good"); return true
		Events.toast.emit("The cartridge in it is still good." if suit.has_rebreather() else "Goes in a rebreather or a scrubber.", "info"); return false
	elif cat == "medical":
		if physio.health >= 99.0: Events.toast.emit("Nothing to patch.", "info"); return false
		heal(def.get("heal", 30.0)); Events.toast.emit("Wounds closed.", "good")
	elif cat == "food": physio.eat(def)
	elif suit.slot_for(s.id) != "": return equip_slot(i)
	else: return false
	s.count -= 1
	if s.count <= 0: inventory.slots[i] = {}
	inventory.changed.emit()
	return true

## Swaps a carried bottle or piece of gear with what the suit is wearing.
func equip_slot(i: int) -> bool:
	var s := inventory.slots[i]
	if s.is_empty(): return false
	var to := suit.slot_for(s.id)
	if to == "": return false
	inventory.slots[i] = suit.equip(to, s)
	Events.toast.emit("%s fitted." % Registry.item_name(s.id), "info"); Sfx.play("helmet_on", eye_pos())
	inventory.changed.emit()
	return true

## A dive light made for thirty metres of dark water burns a close white wall out: turn it down near things.
func _dim_lamp(dt: float) -> void:
	var d := interactor.distance if interactor.distance < INF else 99.0
	lamp.light_energy = lerpf(lamp.light_energy, lerpf(1.6, LAMP_ENERGY, smoothstep(0.8, 8.0, d)), 1.0 - exp(-5.0 * dt))

## What the reflector throws: a hot middle and a wide weak spill that ends in nothing, never in a hard circle on the rock.
static var _beam_tex: ImageTexture
static func _beam() -> ImageTexture:
	if _beam_tex: return _beam_tex
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	for y in 256: for x in 256:
		var r := Vector2(x - 127.5, y - 127.5).length() / 127.5
		var v := (0.50 * exp(-r * r * 8.0) + 0.50 * exp(-r * r * 2.0)) * smoothstep(0.98, 0.40, r) * (1.0 + 0.05 * sin(r * 40.0) * exp(-r * 4.0))
		img.set_pixel(x, y, Color(v, v, v).linear_to_srgb())
	img.generate_mipmaps(); _beam_tex = ImageTexture.create_from_image(img)
	return _beam_tex

func set_lamp(on: bool) -> void:
	lamp_on = on; lamp.visible = on; hands.set_fill(on); Sfx.play("relay", eye_pos())
func toggle_helmet() -> void:
	suit.helmet = not suit.helmet; Sfx.play("helmet_on" if suit.helmet else "helmet_off", eye_pos())
	if not suit.helmet and medium.wet: Events.toast.emit("Helmet off, under water.", "bad")
	else: Events.toast.emit("Helmet %s." % ("on" if suit.helmet else "off"), "info")
func switch_gas() -> void:
	if suit.switch_tank(): Sfx.play("valve", eye_pos()); Events.toast.emit("Breathing %s." % suit.bottle_name(suit.active_tank), "info")
	else: Sfx.play("ui_error"); Events.toast.emit("Only one bottle fitted.", "info")

# ------------------------------------------------------------------------------------------------- noise and sound
func _update_noise(dt: float) -> void:
	var v := velocity.length(); var n := 0.06
	match mode:
		Mode.SWIM: n = 0.08 + clampf(v / 6.0, 0.0, 0.5) * (1.3 if pressed("sprint") else 0.7)
		Mode.WALK: n = 0.05 + clampf(v / 7.0, 0.0, 0.5) * (0.4 if _is_low() else 1.0) * (0.35 if medium.comp else 1.0)
	noise = move_toward(noise, clampf(maxf(n, hands.loudness()), 0.0, 1.0), dt * 2.0)

func _footsteps(dt: float, v: float, grounded: bool) -> void:
	if not grounded or v < 0.4: return
	var before := _bob; _bob += v * dt * 1.35 + dt * 0.8
	if int(before / PI) != int(_bob / PI): _step_side = -_step_side; _step_sound(clampf(v / SPRINT, 0.3, 1.0))
func _step_sound(_loud: float) -> void: Sfx.play("step_metal" if medium.structure or aboard else "step_sand", global_position)
func _splash(strength: float) -> void:
	Sfx.play("splash", global_position + up_direction * 0.6)
	var fx := Game.sys("fx")
	if fx and fx.has_method("burst"): fx.burst("splash", Vector3(global_position.x, surface_y, global_position.z), up_direction, strength)

func _track_water_sounds() -> void:
	if medium.wet != _was_wet:
		_was_wet = medium.wet
		if absf(velocity.dot(up_direction)) > 0.9 and mode != Mode.LEDGE: _splash(clampf(velocity.length() / 5.0, 0.2, 1.0))

func _process(dt: float) -> void:
	if not _started: return
	_cam_t += dt
	# render between the last two physics positions, in the parent's frame so a moving hull stays rock solid
	var f := Engine.get_physics_interpolation_fraction()
	var off := (_prev_pos - position) * (1.0 - f) if _prev_pos.distance_squared_to(position) < 1.0 else Vector3.ZERO
	head.position = basis.inverse() * off + Vector3(0, _eye, 0)
	head.rotation = Vector3(_pitch, 0, 0)
	_animate_camera(dt)
	hands.animate(dt)
	_breathing(dt)

func _animate_camera(dt: float) -> void:
	var m := motion_scale; var e := physio.effects(); var pos := Vector3.ZERO; var rot := Vector3.ZERO; var v := velocity.length()
	if mode == Mode.WALK and is_on_floor():
		var a := clampf(v / SPRINT, 0.0, 1.0); pos += Vector3(cos(_bob) * 0.010, -absf(sin(_bob)) * 0.020, 0.0) * a
	elif mode == Mode.SWIM:
		pos.y += sin(_cam_t * 1.15) * 0.010; rot.x += sin(_kick) * 0.0022 * clampf(v / 3.0, 0.0, 1.0); rot.z += sin(_kick * 0.5) * 0.004 * clampf(v / 3.0, 0.0, 1.0)
	elif mode == Mode.LEDGE: pos.y -= sin(_ledge_t * PI) * 0.05; rot.x -= sin(_ledge_t * PI) * 0.06
	_roll = lerpf(_roll, -_move_in.x * (0.016 if mode == Mode.SWIM else 0.006), 1.0 - exp(-4.0 * dt)); rot.z += _roll
	var drunk: float = e.get("narcosis", 0.0); var dizzy := maxf(maxf(e.get("co2", 0.0), e.get("hypoxia", 0.0)), e.get("cns", 0.0))
	var sway: float = drunk * 0.032 + dizzy * 0.012
	if sway > 0.0005: rot += Vector3(sin(_cam_t * 0.52), sin(_cam_t * 0.37 + 1.0), sin(_cam_t * 0.29 + 2.0) * 1.2) * sway
	var tr: float = e.get("tremor", 0.0) + e.get("cold", 0.0) * 0.35
	if tr > 0.02: rot += Vector3(sin(_cam_t * 53.0) + sin(_cam_t * 71.0), sin(_cam_t * 61.0) + sin(_cam_t * 47.0), 0.0) * 0.0011 * tr
	_trauma = maxf(0.0, _trauma - dt * 1.3)
	if _trauma > 0.01:
		var s := _trauma * _trauma * 0.028; rot += Vector3(sin(_cam_t * 37.0) * s, sin(_cam_t * 43.0 + 1.0) * s, sin(_cam_t * 31.0 + 2.0) * s)
	if dead: rot.z += 0.35
	camera.position = camera.position.lerp(pos * m, 1.0 - exp(-18.0 * dt)); camera.rotation = camera.rotation.lerp(rot * m, 1.0 - exp(-22.0 * dt))
	var fov := base_fov + (3.5 * m if v > 3.3 and (pressed("sprint") or hands.scooter_active()) else 0.0)
	if absf(camera.fov - fov) > 0.02: camera.fov = lerpf(camera.fov, fov, 1.0 - exp(-5.0 * dt))

func _breathing(dt: float) -> void:
	if dead or Game.creative: return
	var load := clampf(exertion + physio.co2_load * 0.8, 0.0, 1.0)
	_breath_t -= dt
	if _breath_t <= 0.0:
		_breath_in = not _breath_in
		var period := lerpf(4.6, 1.5, load); _breath_t = period * (0.42 if _breath_in else 0.58)
		if suit.helmet or load > 0.55:
			Sfx.play("breath_fast" if load > 0.75 and _breath_in else ("breath_in" if _breath_in else "breath_out"), camera.global_position)
			if not _breath_in and medium.wet and _vented > 0.005:              # a closed loop, an empty bottle or a bare head blows nothing
				var fx := Game.sys("fx")
				if fx and fx.has_method("burst"): fx.burst("breath", camera.global_position + camera.global_basis * Vector3((0.16 if randf() < 0.5 else -0.16), -0.26, 0.02), Vector3.UP, 0.5 + load * 0.5)
		if not _breath_in: _vented = 0.0
	var o2 := physio.o2_sat; var weak := o2 < 0.82 or physio.health < 30.0
	if weak:
		_heart_t -= dt
		if _heart_t <= 0.0: _heart_t = 0.72 if o2 > 0.6 else 0.5; Sfx.play("heartbeat", camera.global_position)
		_gasp_t -= dt
		if o2 < 0.7 and _gasp_t <= 0.0: _gasp_t = 5.0; Sfx.play("gasp", camera.global_position)

# ------------------------------------------------------------------------------------------------- events
func _on_device_used(d: Device) -> void:
	if d and d.def_id == "bed" and d.structure: _bed = {"structure": d.structure.uid, "device": d.uid}

func _on_explosion(at: Vector3, energy: float) -> void:
	var r := maxf(1.0, at.distance_to(global_position)); var power := sqrt(maxf(energy, 0.0)) / 90.0
	shake(clampf(power * 6.0 / r, 0.0, 0.9))
	if r < 14.0: hurt(clampf(power * 60.0 / (r * r), 0.0, 90.0), "an explosion"); velocity += (global_position - at).normalized() * clampf(power * 8.0 / r, 0.0, 7.0)

func _on_panel_ruptured(s: Structure, key: Vector4i) -> void:
	var at := s.to_world(Structure.face_center(key)); var r := at.distance_to(global_position)
	shake(clampf(5.0 / maxf(r, 4.0), 0.0, 0.9))
	if r < 5.0 and medium.structure == s:
		var bar := absf((s.panels[key] as Panel3).load_kpa) / 100.0 if s.panels.has(key) else 0.0
		hurt(clampf(bar * 3.0, 0.0, 35.0) * (1.0 - r / 5.0), "a hull failure")

# ------------------------------------------------------------------------------------------------- saving
func _on_saving(data: Dictionary) -> void:
	var drops := []
	for n in get_tree().get_nodes_in_group("item_drop"):
		if n is ItemDrop and not n.is_queued_for_deletion(): drops.append(n.to_data())
	data["player"] = {"pos": position if aboard else global_position, "aboard": aboard.uid if aboard else 0, "yaw": rotation.y, "pitch": _pitch, "slot": held_slot, "lamp": lamp_on,
		"inv": inventory.to_data(), "suit": suit.to_data(), "physio": physio.to_data(), "bed": _bed.duplicate(), "drops": drops, "record": _record}

func _on_loading(data: Dictionary) -> void:
	var d: Dictionary = data.get("player", {})
	if d.is_empty(): _place(_respawn_spot()); return
	inventory.from_data(d.inv); held_slot = d.slot; _bed = d.bed; _record = d.get("record", 0)
	suit.from_data(d.suit); physio.from_data(d.physio)
	var s: Structure = Sim.structures.get(d.aboard)
	if s and s.body is Node3D and is_instance_valid(s.body): _place(s.body.global_transform * (d.pos as Vector3)); _board(s)
	else: _place(s.xform * (d.pos as Vector3) if s else d.pos)
	rotation = Vector3(0, d.yaw, 0); _pitch = d.pitch
	lamp_on = d.lamp; lamp.visible = lamp_on; hands.set_fill(lamp_on)
	for e in d.drops: ItemDrop.from_data(e)
	hands.refresh()
