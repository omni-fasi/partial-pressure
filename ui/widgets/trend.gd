extends RefCounted
## Smooths a value and says which way it is going. `dir`: -1 falling, 0 steady, 1 rising. Reset it when the thing measured changes.
var value := 0.0
var rate := 0.0                        ## units per second, averaged over about eight seconds
var dir := 0
var _age := 0.0
var _tag: Variant = null

## `tag` identifies what is measured (a room, a bottle); a new tag starts over. `dead` is the change per minute that counts as nothing.
func feed(v: float, dt: float, dead: float, tag: Variant = null) -> int:
	if tag != _tag or absf(v - value) > maxf(absf(value) * 0.35, dead * 3.0) and _age > 0.0: _tag = tag; _age = 0.0; rate = 0.0; dir = 0; value = v; return 0
	if dt > 0.0:
		rate += ((v - value) / dt - rate) * (1.0 - exp(-dt / 8.0)); _age += dt
	value = v
	var r := rate * 60.0 / maxf(1.0 - exp(-_age / 8.0), 0.05)
	if _age < 1.5: dir = 0
	elif absf(r) > dead: dir = 1 if r > 0.0 else -1
	elif absf(r) < dead * 0.7: dir = 0
	return dir
