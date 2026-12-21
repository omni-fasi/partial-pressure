extends Device
## Opens and closes the nearest pressure door or hatch, by hand from its window or by logic. Commands act once:
## a door moved by hand afterwards stays where it was put until the next command.
const REACH := 4.0                             ## m
const SAFE_DP := 6.0                           ## kPa the interlock accepts across a door
const RESCAN := 1.0

var _key := Vector4i.ZERO
var _has := false
var _age := INF

func _setup() -> void:
	priority = 0
	settings = {"interlock": true}
	state = {"want": -1}                       ## -1 nothing pending, 0 close, 1 open

func panel() -> Panel3:
	var p: Panel3 = structure.panels.get(_key) if _has else null
	if p == null or not p.def.get("operable", false) or _age > RESCAN: _scan(); p = structure.panels.get(_key) if _has else null
	return p

func _scan() -> void:
	_age = 0.0; _has = false
	var best := REACH
	for k: Vector4i in structure.panels:
		if not structure.panels[k].def.get("operable", false): continue
		var d := Structure.face_center(k).distance_to(local_pos())
		if d < best: best = d; _key = k; _has = true

## kPa across the door, always positive. Large means it must not be opened.
func across() -> float:
	var p := panel()
	if p == null: return 0.0
	var c := Structure.face_cells(p.key); var at := Structure.face_center(p.key); var sea := structure.sea_pressure_local(at)
	var a: Compartment = structure.cell_comp.get(c[0]); var b: Compartment = structure.cell_comp.get(c[1])
	return absf((a.pressure_at(at.y) if a else sea) - (b.pressure_at(at.y) if b else sea))
## True when one side holds water at door height and the other does not.
func holds_water() -> bool:
	var p := panel()
	if p == null: return false
	var c := Structure.face_cells(p.key); var y := Structure.face_center(p.key).y - 0.9
	var a: Compartment = structure.cell_comp.get(c[0]); var b: Compartment = structure.cell_comp.get(c[1])
	return (a == null or a.is_wet_at(y) or a.flooded()) != (b == null or b.is_wet_at(y) or b.flooded())

func tick(dt: float) -> void:
	_age += dt; active = false
	var p := panel()
	if p == null: status = "No door or hatch within 4 m"; return
	if not on: status = "Switched off"; return
	if powered < 0.3: status = "No power"; return
	status = ""
	if p.ruptured: status = "The door is gone"; state.want = -1; return
	if state.want < 0: return
	if p.open == (state.want == 1): state.want = -1; return
	if state.want == 1 and settings.interlock and (across() > SAFE_DP or holds_water()):
		status = "Interlock: water behind the door" if holds_water() else "Interlock: %s across the door" % Fmt.kpa(across())
		return
	if p.locked: status = "The door is locked"; return
	if structure.set_open(_key, state.want == 1):
		active = true; state.want = -1
		Sfx.play("door", structure.to_world(Structure.face_center(_key)))

func readouts() -> Array:
	var p := panel()
	return [
		{"key": "door", "label": "Door", "value": ("Open" if p.open else ("Locked" if p.locked else "Shut")) if p else "None", "unit": "", "kind": "text"},
		{"key": "is_open", "label": "Is open", "value": p != null and p.open, "unit": "", "hidden": true},
		{"key": "across", "label": "Pressure across it", "value": across(), "unit": "kPa", "kind": "pressure", "warn": across() > SAFE_DP},
		{"key": "wet", "label": "Holds back water", "value": holds_water(), "unit": "", "warn": holds_water()},
	]
func controls() -> Array:
	return [{"key": "open", "label": "Open", "type": "toggle"},
		{"key": "interlock", "label": "Refuse to open against pressure or water", "type": "toggle"}]
func set_control(key: String, value: Variant) -> void:
	if key == "open": state.want = 1 if value else 0
	else: super.set_control(key, value)
func get_control(key: String) -> Variant:
	if key != "open": return super.get_control(key)
	var p := panel()
	return p != null and p.open
