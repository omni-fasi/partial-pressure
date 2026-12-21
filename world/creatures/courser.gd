extends Creature
## Shelf predator. Curious, circles closer each time, then takes one bite. Light in the face, a flare or a blow sends it away.
enum { PROWL, CIRCLE, LUNGE, BREAK, FLEE, LEAVE }
var state := PROWL
var _t := 0.0
var _ring := 15.0
var _side := 1.0
var _glare := 0.0
var _bites := 0
var _alone := 0.0
var _away := Vector3.FORWARD
var _warned := false

func ready_() -> void: turn = 1.5; accel = 3.0; clearance = 1.0; look = 7.0; _side = 1.0 if randf() < 0.5 else -1.0; go(PROWL)
func go(s: int) -> void: state = s; _t = 0.0

func think(dt: float) -> void:
	_t += dt; var d := prey(); var p := global_position; var to := (d.global_position + Vector3.UP * 0.8 - p) if d else Vector3.ZERO; var r := to.length()
	if state < BREAK:
		if fauna.flare_near(p, 13.0) or (d and fauna.flare_near(d.global_position, 6.0) and r < 14.0): scare(p + to); return
		_glare = maxf(0.0, _glare + (dt if dazzled(d) else -dt * 0.35))
		if _glare > 0.7: scare(d.global_position); return
	jaw = move_toward(jaw, 0.0, dt * 1.5)
	match state:
		PROWL:
			want_speed = 1.7; turn = 0.9
			if d: _orbit(to, 24.0)
			else: want_dir = fwd.rotated(Vector3.UP, 0.25 * _side * dt * 8.0); want_dir.y = 0.0
			if d and r < 34.0 and _t > 9.0: go(CIRCLE); _ring = 15.0
			elif d == null and _t > 25.0: go(LEAVE)
		CIRCLE:
			if d == null:
				_alone += dt; want_dir = fwd.rotated(Vector3.UP, 0.4 * _side)
				if _alone > 12.0: go(LEAVE)
				return
			_alone = 0.0; _ring = move_toward(_ring, 5.2, dt * 0.29); want_speed = 2.5; turn = 1.7; _orbit(to, _ring)
			if _ring < 9.0 and not _warned:
				_warned = true; Sfx.play("creature_click", p, 0.0, 0.55)
				if fauna.may_say("courser"): Events.toast.emit("Something is circling you. It dislikes a lamp in the face.", "warn")
			if _ring < 5.6 and r < 7.5 and _t > 8.0: go(LUNGE); Sfx.play("creature_roar", p, -9.0, 1.5)
		LUNGE:
			if d == null: go(BREAK); return
			want_dir = to / maxf(r, 0.01); want_speed = 8.6; turn = 3.4; accel = 16.0; jaw = lerpf(jaw, 0.55 if r < 4.5 else 0.1, minf(1.0, dt * 9.0))
			if (p + fwd * 1.5).distance_to(p + to) < 1.05: bite(d, 16.0, "a grey courser"); _bites += 1; go(BREAK); jaw = 0.0
			elif _t > 2.6: go(BREAK)
		BREAK:
			accel = 5.0; turn = 1.6; want_speed = 5.0 if _t < 2.5 else 2.2
			if _t < 0.1: _away = (fwd * 1.4 + Vector3(randf() - 0.5, 0.25, randf() - 0.5)).normalized()
			want_dir = _away
			if d and _t > 3.5: _orbit(to, 17.0)
			if _t > 13.0:
				if _bites >= 2 or d == null: go(LEAVE)
				else: go(CIRCLE); _ring = 12.0; _warned = false
		FLEE:
			want_dir = _away; want_speed = 7.5; accel = 14.0; turn = 3.0
			if _t > 5.0: go(LEAVE)
		LEAVE:
			want_speed = 2.6; accel = 3.0; turn = 1.0; var off: Vector3 = p - fauna.eye; off.y = 0.0; want_dir = off.normalized()
			if dist > fauna.sight * 1.15 or _t > 60.0: leaving = true

## Swims a ring of radius `ring` round the diver.
func _orbit(to: Vector3, ring: float) -> void:
	var out := Vector3(-to.x, 0, -to.z); var r := maxf(out.length(), 0.1); out /= r
	want_dir = out.cross(Vector3.UP) * _side + out * clampf((ring - r) * 0.22, -1.3, 1.3); want_dir.y = clampf((to.y + sin(_t * 0.35) * 1.4) * 0.12, -0.5, 0.5)
func scare(from: Vector3) -> void:
	if state == FLEE or state == LEAVE: return
	_away = global_position - from; _away.y = absf(_away.y) * 0.2; _away = _away.normalized(); go(FLEE); fauna.rest_threat("courser", 1.0)
func on_hurt(_d: float, from: Node) -> void: scare(from.global_position if from is Node3D else global_position + fwd)
func keep() -> Dictionary: return {"bites": _bites}
func restore(d: Dictionary) -> void: _bites = int(d.get("bites", 0)); go(PROWL)
func beat() -> float: return 1.6 + speed * 1.5
func amplitude() -> float: return 0.09 + minf(speed * 0.028, 0.16)
