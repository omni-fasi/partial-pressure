class_name Panel3
extends RefCounted
## One face of the building grid: hull plate, window, door, hatch, moon pool, open frame, deck grate.
## Definition fields (data/panels): name, desc, rating (kPa it holds), seals, open_area (m2 when open),
## operable (door/hatch), always_open (moon pool / open frame), transparent, orient: any|wall|floor, cost, u (W/m2K), tier.

var key: Vector4i
var type: String
var hp := 1.0            ## 1 perfect, below 0.6 it leaks, 0 ruptured
var open := false
var locked := false
var ruptured := false
var load_kpa := 0.0      ## signed pressure load, for the view/UI: + means pushed towards +axis
var def: Dictionary

func _init(key_ := Vector4i.ZERO, type_ := "") -> void:
	key = key_; type = type_; def = Registry.panel(type_)

func seals() -> bool: return def.get("seals", true)
func rating() -> float: return def.get("rating", 400.0)
func breach_area() -> float:
	if ruptured: return Defs.FACE_AREA * 0.55
	return 0.0 if hp >= 0.6 else lerpf(0.02, 0.0004, hp / 0.6)
func open_area() -> float:
	var a := breach_area()
	if def.get("always_open", false) or (open and def.get("operable", false)): a = maxf(a, def.get("open_area", 2.0))
	return a
func stress_ratio() -> float: return absf(load_kpa) / maxf(rating(), 1.0)

func to_data() -> Array: return [key, type, hp, open, locked, ruptured]
static func from_data(d: Array) -> Panel3:
	var p := Panel3.new(d[0], d[1]); p.hp = d[2]; p.open = d[3]; p.locked = d[4]; p.ruptured = d[5]
	return p
