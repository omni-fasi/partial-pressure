class_name Ocean
extends RefCounted
## The sea as pure functions of position. World y = 0 is the surface, depth = -y.

static func depth(world_y: float) -> float: return maxf(0.0, -world_y)

## Absolute pressure, kPa.
static func pressure(world_y: float) -> float: return Defs.ATM + Defs.RHO_G * maxf(0.0, -world_y)

## Water temperature, K. Warm mixed layer, thermocline, then a cold deep.
static func temperature(world_y: float) -> float:
	var d := maxf(0.0, -world_y)
	return Defs.ZERO_C + 3.0 + 17.0 * exp(-maxf(0.0, d - 20.0) / 160.0)

## 0..1 downwelling daylight (before day/night).
static func light(world_y: float) -> float: return exp(-maxf(0.0, -world_y) / 55.0)

## Water current, m/s. Slow tide plus a gust field; stronger on exposed ridges is up to the caller.
static func current(world_pos: Vector3, time: float) -> Vector3:
	var tide := sin(time * TAU / 700.0)
	var ang := 0.6 + 0.35 * sin(world_pos.x * 0.004) + 0.35 * cos(world_pos.z * 0.005)
	var gust := 0.75 + 0.25 * sin(time * 0.21 + world_pos.x * 0.03) * cos(time * 0.13 + world_pos.z * 0.02)
	var s := (0.35 + 0.95 * absf(tide)) * gust * signf(tide if tide != 0.0 else 1.0)
	return Vector3(cos(ang) * s, 0.0, sin(ang) * s)
