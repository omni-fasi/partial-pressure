extends "res://world/creatures/long.gd"
## Deep hunter without eyes. Goes to the loudest thing it hears: tools, sprinting divers, running machines, engines, warm lamps.
## A still diver with the lamp off is not there. It will not come near a burning flare.
enum { DRIFT, SEEK, SEARCH, STRIKE, BACKOFF, BALK, LEAVE }
var state := DRIFT
var spot := Vector3.ZERO                       ## where it last heard something
var kind := ""                                 ## diver | hull | event
var hull: Structure
var _t := 0.0
var _lost := 0.0
var _ear := 0.0
var _click := 4.0
var _hits := 0
var _hurt := 0.0
var _away := Vector3.FORWARD
var _strength := 0.0
var _side := 1.0

func ready_() -> void: super.ready_(); turn = 1.3; accel = 3.0; clearance = 1.6; look = 8.0; _side = 1.0 if randf() < 0.5 else -1.0; want_speed = 1.6; spot = global_position
func go(s: int) -> void: state = s; _t = 0.0

func think(dt: float) -> void:
	_t += dt; _ear -= dt; _click -= dt; _lost += dt; _hurt = maxf(0.0, _hurt - dt * 4.0); var p := global_position
	if _ear <= 0.0 and state < BACKOFF:
		_ear = 0.3; var s: Array = fauna.heard(p); _strength = s[1]
		if s[1] > 0.09:
			spot = s[0]; _lost = 0.0; kind = s[2]; hull = s[3]
			if state == DRIFT or state == SEARCH: go(SEEK); Sfx.play("creature_click", p, 2.0, 0.8); _tell()
	if _click <= 0.0: _click = randf_range(6.0, 12.0) if state == DRIFT else randf_range(1.4, 3.0); Sfx.play("creature_click", p, 0.0, randf_range(0.9, 1.1))
	if state < BACKOFF:
		var f: Vector3 = fauna.flare_pos(p, 17.0)
		if f != Vector3.ZERO or (state in [SEEK, STRIKE] and fauna.flare_pos(spot, 11.0) != Vector3.ZERO and p.distance_to(spot) < 24.0): _away = f if f != Vector3.ZERO else spot; go(BALK); Sfx.play("creature_roar", p, -8.0, 1.25)
	jaw = lerpf(jaw, 0.5 if state == STRIKE else 0.03 + 0.03 * sin(phase * 0.3), minf(1.0, dt * 5.0)); glow = move_toward(glow, 0.25 if state in [SEEK, STRIKE] else 1.0, dt)
	match state:
		DRIFT:
			want_speed = 1.7; turn = 0.7; var home: Vector3 = fauna.eye - p; var far := Vector2(home.x, home.z).length(); home.y = 0.0
			want_dir = (fwd.rotated(Vector3.UP, 0.35 * _side * sin(_t * 0.21)) + home.normalized() * clampf((far - 38.0) * 0.03, -0.4, 1.0)); want_dir.y = clampf((WorldGen.height(p.x, p.z) + 9.0 + 5.0 * sin(_t * 0.13) - p.y) * 0.06, -0.4, 0.4)
			if _t > 150.0: go(LEAVE)
		SEEK:
			_go_to(spot, 4.3)
			if p.distance_to(spot) < 13.0:
				if kind != "event" and _strength > 0.09: go(STRIKE); Sfx.play("creature_roar", p, -2.0, 1.1)
				else: go(SEARCH)
			elif _lost > 7.0 and p.distance_to(spot) < 18.0: go(SEARCH)
			elif _t > 60.0: go(DRIFT)
		SEARCH:                                                                            # it knows something was here
			var o := p - spot; o.y = 0.0; var r := maxf(o.length(), 0.1); want_speed = 2.0; turn = 1.4; want_dir = o.cross(Vector3.UP).normalized() * _side + o / r * clampf((6.5 - r) * 0.3, -1.0, 1.0) + Vector3.UP * clampf((spot.y + 0.8 - p.y) * 0.2, -0.5, 0.5)
			if _t > 13.0: go(DRIFT); _t = 60.0; _side = -_side
		STRIKE: _strike(dt, p)
		BACKOFF:
			want_speed = 5.0 if _t < 3.0 else 2.6; turn = 1.5; want_dir = (_away + Vector3.UP * 0.12).normalized()
			if _t > 11.0: go(LEAVE if _hits >= (2 if kind == "hull" else 3) else DRIFT)
		BALK:                                                                              # circles the light at a distance, unhappy
			var o := p - _away; o.y *= 0.3; var r := maxf(o.length(), 0.1); want_speed = 6.5 if r < 15.0 else 2.6; turn = 2.6; want_dir = o / r * clampf((21.0 - r) * 0.25, -0.6, 1.4) + o.cross(Vector3.UP).normalized() * _side * 0.8
			if _t > 22.0: go(LEAVE)
		LEAVE:
			var off: Vector3 = p - fauna.eye; off.y = 0.0; want_dir = off.normalized() + Vector3.UP * 0.05; want_speed = 4.0; turn = 1.2
			if dist > fauna.sight * 1.2 + 8.0 or _t > 70.0: leaving = true

func _strike(dt: float, p: Vector3) -> void:
	var d := prey(); want_speed = 9.2; accel = 15.0; turn = 2.7; want_dir = (spot - p).normalized(); var r := p.distance_to(spot)
	if kind == "diver" and d and _strength > 0.05: spot = d.global_position + Vector3.UP * 0.8     # follows only what it can still hear
	if kind == "hull" and hull and hull in Sim.structures.values():
		spot = fauna.hull_point(hull, p)
		if r < 2.4: _hits += 1; fauna.strike_hull(hull, p, [0.13], fwd * 1.2e4); _break(p)
	elif d and p.distance_to(d.global_position + Vector3.UP * 0.8) < 1.25: _hits += 1; bite(d, 21.0, "Taken by a harker"); _break(p)
	elif r < 0.8 or _t > 4.5: _break(p); _t = 5.0
	if state != STRIKE: accel = 4.0
	elif dt > 0.0 and _t > 6.0: _break(p)
func _break(p: Vector3) -> void: _away = (fwd + Vector3(randf() - 0.5, 0.3, randf() - 0.5) + (p - spot).normalized() * 0.4).normalized(); go(BACKOFF); accel = 4.0
func _go_to(at: Vector3, v: float) -> void: want_dir = (at - global_position).normalized(); want_speed = v; turn = 1.5
func _tell() -> void:
	if kind == "diver" and fauna.may_say("harker"): Events.toast.emit("Something heard you. Lamp off, tools off, hold still.", "warn")
func on_hurt(damage: float, from: Node) -> void:
	_hurt += damage
	if _hurt > 50.0: _away = (global_position - from.global_position).normalized() if from is Node3D else -fwd; _hits += 1; go(BACKOFF); _hurt = 0.0; Sfx.play("creature_roar", global_position, 0.0, 1.3)
	elif from is Node3D: spot = from.global_position; kind = "diver"; if state < STRIKE: go(SEEK)
func keep() -> Dictionary: return {"hits": _hits}
func restore(d: Dictionary) -> void: _hits = int(d.get("hits", 0)); spot = global_position; go(DRIFT)
func beat() -> float: return 1.1 + speed * 0.75
func amplitude() -> float: return 0.22 + minf(speed * 0.025, 0.2)
