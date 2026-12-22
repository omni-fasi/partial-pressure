extends RefCounted
## Where there is water to fly through, straight from the world generator: above the seabed, or inside a cave. The game keeps
## colliders for the ground only near the diver, and the ROV goes much further than that.

## Metres to rock, negative in free water.
static func rock(p: Vector3) -> float:
	var g := WorldGen.height(p.x, p.z) - p.y
	if g < -4.0: return g
	return minf(g * 0.8, WorldGen.cave_void(p))
## Unit direction that leads away from rock.
static func away(p: Vector3) -> Vector3:
	const E := 0.15
	var d := Vector3(rock(p + Vector3(E, 0, 0)) - rock(p - Vector3(E, 0, 0)), rock(p + Vector3(0, E, 0)) - rock(p - Vector3(0, E, 0)), rock(p + Vector3(0, 0, E)) - rock(p - Vector3(0, 0, E)))
	return -d.normalized() if d.length_squared() > 1e-9 else Vector3.UP
## Distance from `a` towards `b` at which rock starts, or -1 when the way is clear.
static func ray(a: Vector3, b: Vector3) -> float:
	var l := a.distance_to(b)
	if l < 0.05: return -1.0
	var dir := (b - a) / l; var t := 0.05
	var was := 0.05
	for i in 160:
		var d := rock(a + dir * t)
		if d >= 0.0:
			for k in 3:                                       # the steps are coarse: close in on the face
				var m := (was + t) * 0.5
				if rock(a + dir * m) >= 0.0: t = m
				else: was = m
			return t if t > 0.3 else -1.0                     # an end that rests on rock does not block its own line
		was = t; t += maxf(-d * 0.8, 0.5)
		if t >= l: return -1.0
	return -1.0
