extends "res://world/creatures/long.gd"
## The thing near KESTREL. Mostly a chain of lights going past in the dark. If something is loud, the lights go out, and a few
## seconds later it comes. Going quiet during those seconds makes it lose interest.
enum { PASS, DARK, STRIKE, LEAVE }
var state := PASS
var spot := Vector3.ZERO
var kind := ""
var hull: Structure
var _t := 0.0
var _age := 0.0
var _anger := 0.0
var _strength := 0.0
var _ear := 0.0
var _way := Vector3.ZERO
var _strikes := 0
var _groan := 6.0
var _away := Vector3.FORWARD

func ready_() -> void: super.ready_(); turn = 0.34; accel = 1.6; clearance = 7.0; look = 34.0; pitch_max = 0.5; want_speed = 4.2; speed = 4.2; _next_way()
func go(s: int) -> void: state = s; _t = 0.0

func think(dt: float) -> void:
	_t += dt; _age += dt; _ear -= dt; _groan -= dt; var p := global_position
	if _ear <= 0.0:
		_ear = 0.35; var s: Array = fauna.heard(p, 2.2, false); _strength = s[1]
		if s[1] > 0.12: spot = s[0]; kind = s[2]; hull = s[3]
		_anger = clampf(_anger + (0.35 * (s[1] * 0.22) if s[1] > 0.22 else -0.02), 0.0, 1.0)
	if _groan <= 0.0: _groan = randf_range(16.0, 30.0); fauna.call_far("creature_roar", p, 260.0, 0.45)
	glow = move_toward(glow, 1.0 if state in [PASS, LEAVE] else 0.0, dt * (0.35 if state == PASS else 2.2)); jaw = lerpf(jaw, 0.75 if state == STRIKE and p.distance_to(spot) < 30.0 else 0.03 + 0.02 * sin(phase * 0.2), minf(1.0, dt * 2.5))
	match state:
		PASS:
			want_speed = 4.2; turn = 0.34; accel = 1.6; want_dir = (_way - p).normalized()
			if p.distance_to(_way) < 22.0 or _t > 40.0: _next_way()
			if _anger >= 1.0 and kind != "event" and p.distance_to(spot) < 130.0:
				go(DARK); Sfx.play("far_boom", p, 0.0, 0.7)
				if fauna.may_say("tenant"): Events.toast.emit("The lights went out.", "bad")
			elif _age > 210.0: go(LEAVE)
		DARK:
			var to := spot - p; to.y = 0.0; want_speed = 6.0; turn = 0.8; want_dir = (to.normalized() + to.cross(Vector3.UP).normalized() * 0.5).normalized()      # comes round in the dark
			if _t > 1.0 and _strength < 0.10: _anger = 0.25; go(PASS); _next_way()
			elif _t > 5.5: go(STRIKE); fauna.call_far("creature_roar", p, 200.0, 0.6)
		STRIKE: _strike(p)
		LEAVE:
			want_speed = 6.5; turn = 0.6; want_dir = _away
			if _t < 0.2: _away = p - fauna.eye; _away.y = 0.0; _away = _away.normalized() + Vector3.UP * 0.05
			if dist > fauna.sight * 1.3 + 40.0 or _t > 60.0: leaving = true

func _strike(p: Vector3) -> void:
	want_speed = 15.0; accel = 7.0; turn = 1.15; want_dir = (spot - p).normalized(); var d := prey()
	if kind == "hull" and hull and hull in Sim.structures.values():
		spot = fauna.hull_point(hull, p)
		if p.distance_to(spot) < 5.0: _strikes += 1; fauna.strike_hull(hull, p, [0.38, 0.24, 0.16], fwd * 9.0e4); _end()
	elif d:
		if _strength > 0.06: spot = d.global_position + Vector3.UP * 0.8
		if (p - fwd).distance_to(d.global_position + Vector3.UP * 0.8) < 3.2: _strikes += 1; bite(d, 48.0, "Taken by the tenant"); d.velocity += fwd * 7.0; _end()
	if state == STRIKE and (_t > 11.0 or p.distance_to(spot) < 2.0): _end()
func _end() -> void: _anger = 0.0; accel = 2.0; go(LEAVE if _strikes >= 2 or _age > 150.0 else PASS); _next_way()
## Next point of a wide round that keeps brushing the edge of the diver's sight.
func _next_way() -> void:
	_t = 0.0; var e: Vector3 = fauna.eye; var out := global_position - e; out.y = 0.0; out = out.normalized() if out.length() > 1.0 else Vector3.RIGHT
	_way = e + out.rotated(Vector3.UP, randf_range(1.0, 1.5) * (1.0 if get_instance_id() % 2 else -1.0)) * fauna.sight * randf_range(0.72, 1.15); _way.y = maxf(WorldGen.height(_way.x, _way.z) + 13.0, e.y + randf_range(-6.0, 16.0))
func on_hurt(damage: float, _from: Node) -> void: _anger = minf(1.0, _anger + damage * 0.01)
func keep() -> Dictionary: return {"age": _age, "strikes": _strikes}
func restore(d: Dictionary) -> void: _age = float(d.get("age", 0.0)); _strikes = int(d.get("strikes", 0)); _anger = 0.0; glow = 1.0; go(PASS); _next_way()
func beat() -> float: return 0.5 + speed * 0.10
func amplitude() -> float: return 1.5
