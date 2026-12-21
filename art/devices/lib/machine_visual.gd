class_name MachineVisual
extends DeviceVisual
## DeviceVisual with the usual moving parts handled: status lamps, dials, screens and an eased `act` (0 idle, 1 working).
## Override build() (then call settle()), draw() for text and dial values a few times a second, animate(dt) for motion.
var lamps: Array[DevLamp] = []
var dials: Array[DevDial] = []
var screens: Array[DevScreen] = []
var act := 0.0                        ## eased activity, drives motion and glow
var redraw := 0.25                    ## seconds between draw() calls
var _wait := 0.0
var _rows := {}

func lamp(r: float, pos: Vector3, rot := Vector3.ZERO) -> DevLamp:
	var l := DevLamp.make(self, r, pos, rot); lamps.append(l)
	return l
func dial(r: float, pos: Vector3, rot := Vector3.ZERO, unit := "bar", red_from := 0.8, dark := false, case_ := "brass") -> DevDial:
	var d := DevDial.make(self, r, pos, rot, unit, red_from, dark, case_); dials.append(d)
	return d
func screen(size: Vector2, cols: int, rows: int, pos: Vector3, rot := Vector3.ZERO, color := DevScreen.AMBER) -> DevScreen:
	var s := DevScreen.make(self, size, cols, rows, pos, rot, color); screens.append(s)
	return s
## Call at the end of build(): draws once so ghosts, icons and freshly built machines look alive.
func settle() -> void:
	act = 1.0 if device == null else 0.0
	_wait = randf() * redraw                 # spread the redraws of a big base over frames
	_rows.clear(); draw(); animate(0.0)
	for l in lamps: l.show_device(device, 0.0)
	for d in dials: d.step(10.0)
	for s in screens: s.lit = has_power(); s.commit(); s.step(10.0)
func has_power() -> bool: return device == null or (device.on and device.hp > 0.0 and (device.powered > 0.3 or def.get("watts", 0.0) <= 0.0))
func working() -> bool: return device == null or (device.active and device.hp > 0.0)
## A live value by readout key (numbers and text), `fallback` for ghosts and unknown keys. Readouts are asked for once per draw().
func val(key: String, fallback: Variant) -> Variant:
	if device == null: return fallback
	if _rows.is_empty():
		for r: Dictionary in device.readouts(): _rows[r.key] = r.value
	return _rows.get(key, fallback)
func num(key: String, fallback := 0.0) -> float: return float(val(key, fallback))
func status_text() -> String: return "" if device == null else ("Off" if not device.on else device.status)
func refresh(dt: float) -> void:
	act = DevKit.ease_to(act, 1.0 if working() else 0.0, 1.6, dt)
	_wait -= dt
	if _wait <= 0.0:
		_wait = redraw; _rows.clear(); draw()
		var live := has_power()
		for s in screens: s.lit = live; s.commit()
	for l in lamps: l.show_device(device, dt)
	for d in dials: d.step(dt)
	for s in screens: s.step(dt)
	animate(dt)
func draw() -> void: pass
func animate(_dt: float) -> void: pass
