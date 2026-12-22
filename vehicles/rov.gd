extends CharacterBody3D
## The camera vehicle of an ROV dock (sim/devices/rov_dock.gd), out in the water: flying on its tether, winding in, or adrift after the
## tether parted. The dock owns everything that lasts (battery, basket, where it is); this node moves, looks and grabs.
## Mouse turns it, the move keys fly it where the camera looks. Left button: claw. Right button, held: scan. Alternate use: reel in.
const Dock := preload("res://sim/devices/rov_dock.gd")
const Tether := preload("res://vehicles/rov_tether.gd")
const Water := preload("res://vehicles/rov_water.gd")
const Model := preload("res://vehicles/rov_model.gd")
const Hud := preload("res://vehicles/rov_hud.gd")
const RADIUS := 0.24                      ## m: passes where a diver (0.28 and a bottle) does not
const SPEED := 2.3
const FAST := 3.6
const WINCH := 3.0                        ## m/s along the tether
const CLAW := 2.5                         ## m from the camera
const SCAN := 14.0
const SCAN_TIME := 1.1
const STRAIN_TIME := 3.5                  ## s of full thrust against a taut tether before it parts
const BEAMS := 31                         ## sonar strip, one beam a tick
const FAN := 1.05                         ## rad either side of ahead
const SONAR := 40.0
const TAIL := Vector3(0, 0.08, 0.34)
const EYE := Vector3(0, -0.02, -0.33)

var dock: Dock
var tether: GuideLine
var adrift := false
var reeling := false
var target := {}                          ## what the camera is on: {node, title, dist, claw: bool, scan: bool, why}
var progress := 0.0                       ## 0..1 of the claw or the scan under way
var strain := 0.0                         ## 0..1 towards parting
var sonar := PackedFloat32Array()         ## range per beam, SONAR = nothing
var said := ""                            ## last thing the console said, for the picture
var said_for := 0.0
var camera: Camera3D
var _hud: CanvasLayer
var _body: Node3D
var _lamps: Array[SpotLight3D] = []
var _strobe: OmniLight3D
var _hum: AudioStreamPlayer3D
var _stick := Vector3.ZERO
var _boost := false
var _grab := false
var _scan := false
var _yaw := 0.0
var _pitch := 0.0
var _spin := 0.0
var _lean := Vector2.ZERO
var _piloted := false
var _beam := 0
var _t := 0.0
var _look_in := 0.0
var _wrap_in := 0.0
var _wet_in := 0.0
var _silt_in := 0.0
var _ping_in := 1.0
var _wet := true
var _done: Node
var _start_n := 1
var _ball: SphereShape3D
var _rids: Array[RID] = []

func setup(d: Dock) -> void:
	dock = d; adrift = d.state.rov == "adrift"; name = "ROV"

func _ready() -> void:
	collision_layer = Defs.L_DEVICE; collision_mask = Defs.L_SOLID; motion_mode = CharacterBody3D.MOTION_MODE_FLOATING; safe_margin = 0.01
	platform_floor_layers = 0; platform_wall_layers = 0; platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = RADIUS; c.shape = s; add_child(c)
	_ball = SphereShape3D.new(); _ball.radius = 0.45; _rids = [get_rid()]
	sonar.resize(BEAMS); sonar.fill(SONAR)
	_body = Model.create(); add_child(_body)
	camera = Camera3D.new(); camera.near = 0.03; camera.far = 900.0; camera.fov = 72.0; camera.position = EYE; camera.cull_mask &= ~(Hands.LAYER | Model.LENS_LAYER); add_child(camera)
	for x: float in [-0.2, 0.2]:
		var l := SpotLight3D.new(); l.position = Vector3(x, 0.02, -0.34); l.rotation_degrees = Vector3(-4, -signf(x) * 5.0, 0); l.spot_range = 34.0; l.spot_angle = 36.0; l.spot_angle_attenuation = 0.8; l.spot_attenuation = 0.35
		l.light_energy = 1.7; l.light_color = Color(1.0, 0.93, 0.80); l.light_volumetric_fog_energy = 1.1; l.shadow_enabled = x > 0.0; l.shadow_bias = 0.06
		add_child(l); _lamps.append(l)
	_strobe = OmniLight3D.new(); _strobe.position = Vector3(0, 0.3, 0.1); _strobe.light_color = Color(1.0, 0.72, 0.3); _strobe.omni_range = 14.0; _strobe.light_energy = 0.0; add_child(_strobe)
	global_position = dock.state.pos; _yaw = float(dock.state.yaw); rotation.y = _yaw
	var terrain := Game.sys("terrain")
	if terrain and terrain.has_method("add_collision_focus"): terrain.add_collision_focus(self)
	if adrift: _set_adrift(); return
	_make_tether()
	_hum = Sfx.attach_loop("rov_loop", self, -60.0)

func _make_tether() -> void:
	var from := _start(); _start_n = from.size(); tether = Tether.new(); var kept: Dictionary = dock.state.line
	var pts: PackedVector3Array = PackedVector3Array(kept.get("pts", [])); var fresh := pts.size() < from.size()
	if fresh:
		for i in from.size(): tether.points.append(from[i]); tether.ties.append(1); tether.rests.append(from[i]); tether.turns.append(Vector3.ZERO)
	else:
		tether.points = pts; tether.ties = PackedByteArray(kept.ties); tether.rests = PackedVector3Array(kept.rests); tether.turns = PackedVector3Array(kept.turns)
	for i in range(1, tether.points.size()): tether._fixed_len += tether.points[i].distance_to(tether.points[i - 1])
	tether.end = global_position; tether.top_level = true
	add_child(tether)
## Where the tether leaves the dock now, in the world.
func _start() -> PackedVector3Array:
	var way: Dictionary = dock._way_out(); var out := PackedVector3Array()
	for p: Vector3 in way.get("points", [dock.xform * Dock.SPOOL]): out.append(dock.structure.xform * p)
	return out
func _home() -> Vector3:
	var way: Dictionary = dock._way_out()
	return dock.structure.xform * (way.pos as Vector3) if not way.is_empty() else dock.structure.xform * (dock.xform * (Dock.CRADLE + Vector3(0, 0.25, 1.25)))

func tail() -> Vector3: return global_transform * TAIL
func tether_out() -> float: return tether.length() if tether else 0.0
func heading() -> float: return fposmod(-rad_to_deg(rotation.y), 360.0)
func altitude() -> float: return global_position.y - WorldGen.height(global_position.x, global_position.z)
func home_bearing() -> float: var d := _home() - global_position; return fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)
func say(text: String) -> void: said = text; said_for = 3.0

## Writes what the dock keeps.
func store() -> void:
	dock.state.pos = global_position; dock.state.yaw = rotation.y
	if tether: dock.state.line = {"pts": tether.points.duplicate(), "ties": tether.ties.duplicate(), "rests": tether.rests.duplicate(), "turns": tether.turns.duplicate()}

# ---- the pilot
func take_over(yes: bool) -> void:
	_piloted = yes; _stick = Vector3.ZERO; _grab = false; _scan = false; progress = 0.0
	if yes:
		if _hud == null: _hud = Hud.new(); _hud.rov = self; add_child(_hud)
		camera.make_current(); return
	if _hud: _hud.queue_free(); _hud = null
	var p := Game.player
	if p and is_instance_valid(p) and p.get("camera") is Camera3D and (p.get("camera") as Camera3D).is_inside_tree(): (p.get("camera") as Camera3D).make_current()

func steer(input: Dictionary, _dt: float) -> void:
	_stick = input.get("move", Vector3.ZERO); _boost = input.get("boost", false); _grab = input.get("primary", false); _scan = input.get("secondary", false)
	var look: Vector2 = input.get("look", Vector2.ZERO)
	_yaw -= look.x; _pitch = clampf(_pitch - look.y, -1.2, 1.2)
	if reeling and _stick.length_squared() > 0.2 and dock.charge() > Dock.COMES_HOME_AT: reeling = false        # taking the stick stops the winch

func _physics_process(dt: float) -> void:
	if dock == null or dock.structure == null: queue_free(); return
	_t += dt; said_for = maxf(0.0, said_for - dt)
	if adrift: _drift(dt); return
	if dock.structure.kind == "sub":
		var from := _start()
		if from.size() == _start_n and from[0].distance_to(tether.points[0]) > 0.02: tether.shift_start(from)
	_wet_in -= dt
	if _wet_in <= 0.0: _wet_in = 0.1; _wet = Sim.sample(global_position).wet
	if reeling: _wind_in(dt)
	else: _fly(dt)
	if is_queued_for_deletion() or adrift: return
	tether.set_end(tail()); _wrap_in -= dt
	if _wrap_in <= 0.0 and not reeling: _wrap_in = 0.2; tether.wrap(get_world_3d().direct_space_state, _rids)
	if _piloted: _ping_beam(); _use(dt)

func _fly(dt: float) -> void:
	var live := float(dock.state.charge) > 0.0 or Game.creative
	rotation.y = lerp_angle(rotation.y, _yaw, 1.0 - exp(-7.0 * dt)); rotation.x = lerpf(rotation.x, _pitch, 1.0 - exp(-7.0 * dt))
	var wish := Vector3.ZERO
	if live and _piloted: wish = (global_basis * Vector3(_stick.x, 0, _stick.z) + Vector3.UP * _stick.y).limit_length(1.0)
	dock.spend((70.0 + wish.length() * (650.0 if _boost else 320.0)) * dt if live else 0.0)
	var v := wish * (FAST if _boost else SPEED)
	if not live: v = Vector3(0, -0.15, 0)
	velocity = velocity.lerp(v, 1.0 - exp(-2.4 * dt))
	if not _wet: velocity.y -= 7.0 * dt                       # out of the water it is a box
	elif global_position.y > -0.35: velocity.y = minf(velocity.y, 0.0)
	_hold(wish, dt)
	if adrift: return
	move_and_slide(); _keep_out()
	_animate(wish, dt)
	var home := _home().distance_to(global_position)
	if home > 5.0: dock.state.far = true
	elif home < 1.3 and dock.state.far: dock.come_home()

## The tether is as long as it is. Leaning on it is fine; full thrust against it for a few seconds is not.
func _hold(wish: Vector3, dt: float) -> void:
	var over := tether.length() - Dock.TETHER; var dir := (tail() - tether.last()).normalized()
	if over > 25.0: _part(); return                            # torn off by a boat driving away
	if over > 0.0: global_position -= dir * minf(over, 4.0 * dt); velocity -= dir * maxf(0.0, velocity.dot(dir))
	var pull := over > -0.4 and wish.dot(dir) > 0.35
	if pull and _boost: strain += dt / STRAIN_TIME
	else: strain = maxf(0.0, strain - dt * 0.8)
	if strain >= 1.0: _part()

## Rock without a collider: the seabed far from the diver, and cave walls.
func _keep_out() -> void:
	for i in 3:
		var d := Water.rock(global_position)
		if d < -RADIUS: return
		var n := Water.away(global_position)
		global_position += n * minf(d + RADIUS, 0.4); velocity -= n * minf(0.0, velocity.dot(n))

func _wind_in(dt: float) -> void:
	if not dock.is_running(): reeling = false; say("No power for the winch"); return
	velocity = Vector3.ZERO; var left := WINCH * dt
	while left > 0.0:
		var to := tether.last(); var d := global_position.distance_to(to)
		if tether.points.size() <= _start_n:
			var home := _home(); d = global_position.distance_to(home); to = home
			if d <= left + 0.05: dock.come_home(); return
		if d > left: global_position = global_position.move_toward(to, left); left = 0.0
		else: global_position = to; left -= d; tether.pop_point()
	_yaw = rotation.y; _animate(Vector3.ZERO, dt)

func _animate(wish: Vector3, dt: float) -> void:
	var drive := clampf(wish.length() * (1.0 if _boost else 0.65), 0.0, 1.0)
	_spin = lerpf(_spin, drive, 1.0 - exp(-5.0 * dt)); var l := global_basis.inverse() * velocity
	_lean = _lean.lerp(Vector2(l.z * 0.035, -l.x * 0.05), 1.0 - exp(-4.0 * dt)); _body.rotation = Vector3(_lean.x, 0, _lean.y)
	camera.position = EYE + Vector3(0, sin(_t * 1.3) * 0.006, 0); camera.rotation = Vector3(_lean.x * 0.5, 0, _lean.y + sin(_t * 0.9) * 0.004)
	Model.animate(_body, _spin, 1.0 if _grab else 0.0, dt)
	if _hum: _hum.volume_db = lerpf(-26.0, -10.0, _spin); _hum.pitch_scale = lerpf(0.85, 1.3, _spin)
	_silt_in -= dt
	if _silt_in <= 0.0 and drive > 0.3 and altitude() < 0.9:
		_silt_in = 0.45; var fx := Game.sys("fx")
		if fx and fx.has_method("burst"): fx.burst("silt", global_position - Vector3(0, minf(altitude(), 0.8), 0), Vector3.UP, 0.35)

# ---- adrift
func _part() -> void:
	if adrift: return
	store(); if tether: tether.queue_free(); tether = null
	dock.parted(); _set_adrift()
func _set_adrift() -> void:
	adrift = true; reeling = false; add_to_group("lost_rov")
	for l in _lamps: l.visible = false
	Model.lights(_body, false)
	if Game.ui and is_instance_valid(Game.ui) and Game.ui.has_method("add_mark"): Game.ui.add_mark("lost_rov", global_position, "ROV")
func _drift(dt: float) -> void:
	velocity = velocity.lerp(Vector3(0, -0.5, 0) + Ocean.current(global_position, Sim.time) * 0.15, 1.0 - exp(-1.0 * dt))
	if altitude() < RADIUS + 0.05 and WorldGen.cave_void(global_position) > 0.0: velocity = Vector3.ZERO
	else: move_and_slide(); _keep_out()
	rotation.x = lerpf(rotation.x, 0.12, dt)
	var beat := fmod(_t, 2.0); _strobe.light_energy = 6.0 if beat < 0.09 else 0.0; Model.strobe(_body, beat < 0.09)
	_ping_in -= dt
	if _ping_in <= 0.0:
		_ping_in = 6.0; Sfx.play("sonar_ping", global_position, -8.0)
		if Game.ui and is_instance_valid(Game.ui) and Game.ui.has_method("add_mark"): Game.ui.add_mark("lost_rov", global_position, "ROV")

# ---- the camera's eye: sonar, what is ahead, the claw
func _ping_beam() -> void:
	_beam = (_beam + 7) % BEAMS                               # hops, so the whole strip looks alive
	var a := lerpf(-FAN, FAN, _beam / float(BEAMS - 1)); var dir := global_basis.orthonormalized() * Vector3(sin(a), 0, -cos(a)); var from := global_position
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * SONAR, Defs.L_SOLID | Defs.L_ITEM | Defs.L_CREATURE, _rids))
	var d := from.distance_to(h.position) if not h.is_empty() else SONAR; var r := Water.ray(from, from + dir * d)
	sonar[_beam] = r if r >= 0.0 else d

func _use(dt: float) -> void:
	_look_in -= dt
	if _look_in <= 0.0: _look_in = 0.1; target = _look()
	if target.is_empty() or not is_instance_valid(target.node): progress = 0.0; target = {}; return
	if not _grab and not _scan: progress = 0.0; _done = null; return
	if _done == target.node: return
	if _grab and target.claw:
		if target.node.has_method("mine"): _pry(target.node, dt); return
		progress += dt / 0.7
		if progress >= 1.0: progress = 0.0; _done = target.node; take(target.node); _look_in = 0.0
	elif _grab and target.why != "": say(target.why); _done = target.node
	elif _scan and target.scan:
		if progress == 0.0: Sfx.play("scan", null, -4.0)
		progress += dt / SCAN_TIME
		if progress >= 1.0: progress = 0.0; _done = target.node; scan(target.node)
	else: progress = 0.0

func _look() -> Dictionary:
	var space := get_world_3d().direct_space_state; var from := camera.global_position; var dir := -camera.global_basis.z
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * SCAN, Interactor.MASK, _rids)); var d := from.distance_to(h.position) if not h.is_empty() else SCAN
	var hit := _describe(h.collider, d) if not h.is_empty() else {}
	if not hit.is_empty() and hit.claw: return hit
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = Interactor.ASSIST_MASK; q.exclude = _rids; q.transform = Transform3D(Basis.IDENTITY, from + dir * minf(1.3, maxf(d, 0.5)))
	for r in space.intersect_shape(q, 8):                      # small things do not need a perfect aim
		var e := _describe(r.collider, 1.3)
		if not e.is_empty() and e.claw: return e
	return hit

func _describe(collider: Variant, dist: float) -> Dictionary:
	var n := collider as Node
	while n and not (n.has_method("scan_info") or n.has_method("mine") or n.has_method("interact_info")): n = n.get_parent()
	if n == null or "device" in n and n.get("device") is Device: return {}
	var scans := n.has_method("scan_info"); var why := can_take(n); var title := ""
	if scans: var i: Variant = n.call("scan_info"); if i is Dictionary: title = str(i.get("title", i.get("name", "")))
	if title == "" and n.has_method("interact_info"): var i: Variant = n.call("interact_info", Game.player); if i is Dictionary: title = str(i.get("title", ""))
	return {"node": n, "title": title, "dist": dist, "claw": why == "" and dist <= CLAW, "scan": scans, "why": "" if why == "-" or dist > CLAW else why}

## "" when the claw can take it, "-" when it is nothing to take, else why not.
static func can_take(n: Node) -> String:
	if n is ItemDrop: return "" if (n as ItemDrop).item != "crate" else "Too heavy for the claw"
	if "bp" in n or n.has_method("take_drawings") or "poi" in n: return "Sealed. A diver has to open that"
	if n.get("inv") is Inventory: return "" if not (n.get("inv") as Inventory).is_empty() else "Empty"
	if n.has_method("mine"): return ""
	if n.is_in_group("liftable"): return "Too heavy for the claw"
	if "log_id" in n and n.has_method("interact"): return ""
	return "-"

## Picks up one thing now. Returns how many items went into the basket.
func take(n: Node) -> int:
	var got := 0
	if n is ItemDrop:
		var o := n as ItemDrop; var left := dock.basket.add(o.item, o.count, o.meta); got = o.count - left; o.count = left
		if got > 0: _caught(o.item, got)
		if left <= 0: o.queue_free()
	elif n.get("inv") is Inventory:
		var inv: Inventory = n.get("inv"); var site: Variant = n.get("site")
		if site is Node and (site as Node).has_method("found_by_hand"): site.found_by_hand()
		for i in inv.slots.size():
			var s := inv.slots[i]
			if s.is_empty(): continue
			var left := dock.basket.add(s.id, s.count, s.get("meta", {})); var k := int(s.count) - left
			if k > 0: got += k; _caught(s.id, k)
			if left > 0: s.count = left
			else: inv.slots[i] = {}
		inv.changed.emit()
	elif "log_id" in n: n.call("interact", Game.player, "interact"); return 0
	if got == 0: say("Basket full"); Sfx.play("ui_error")
	return got

func _pry(n: Node, dt: float) -> void:
	if _basket_full(): say("Basket full"); _done = n; return
	progress = fmod(progress + dt * 0.4, 1.0)
	var got: Variant = n.call("mine", dt * 0.8)
	if got is Dictionary: for id: String in got: var left := dock.basket.add(id, got[id]); _caught(id, int(got[id]) - left)
func _basket_full() -> bool: return dock.basket.slots.all(func(s: Dictionary) -> bool: return not s.is_empty())
func _caught(id: String, k: int) -> void:
	if k <= 0: return
	say("%s%s in the basket" % [Registry.item_name(id), " x %d" % k if k > 1 else ""]); Sfx.play("pickup", null, -2.0)

func scan(n: Node) -> void:
	var i: Variant = n.call("scan_info")
	if not (i is Dictionary) or (i as Dictionary).is_empty(): return
	var d: Dictionary = (i as Dictionary).duplicate(); d.id = str(d.get("id", n.name)); d.title = str(d.get("title", d.get("name", d.id))); d.text = str(d.get("text", d.get("desc", "")))
	say(d.title); Sfx.play("ui_good"); Events.scanned.emit(d.id)
	if Game.ui and is_instance_valid(Game.ui) and Game.ui.has_method("show_scan"): Game.ui.show_scan(d)

# ---- a diver beside it
func interact_info(_player: Node) -> Dictionary:
	var used := not dock.basket.is_empty()
	if adrift: return {"title": "ROV", "lines": ["Its tether has parted."], "actions": [{"action": "interact", "text": "Pick it up", "hold": 0.8}]}
	return {"title": "ROV", "lines": ["On its tether.", "Something in the basket" if used else "Basket empty"], "actions": [{"action": "interact", "text": "Empty the basket"}] if used else []}
func interact(player: Node, action: String) -> void:
	if action != "interact" or not player.has_method("give"): return
	for i in dock.basket.slots.size():
		var s := dock.basket.slots[i]
		if not s.is_empty(): player.give(s.id, s.count, s.get("meta", {})); dock.basket.slots[i] = {}
	Sfx.play("pickup", global_position)
	if not adrift: return
	player.give("rov", 1); Events.toast.emit("Put it back in the cradle of its dock.", "info"); dock.collected()
	if Game.ui and is_instance_valid(Game.ui) and Game.ui.has_method("clear_mark"): Game.ui.clear_mark("lost_rov")
	queue_free()
