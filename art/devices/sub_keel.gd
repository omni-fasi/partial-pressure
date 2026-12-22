extends DeviceVisual
## Drydock marker: concrete pad, two timber keel blocks, a striped pole with a strobe, and the yard board in front of it: what the hull
## in the clamps still lacks, one lamp and one line each, readable while welding on the bow.
const B := preload("res://art/devices/lib_b.gd")
var _strobe: StandardMaterial3D
var _t := 0.0
const BOARD := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9.0)), Vector3(0, 1.10, 0.52))
const COLS := 20
const ROWS := 14                                ## name, what now, then two for each of the six
const FACE := Vector2(1.36, 1.12)               ## the screen
const LINES := ["HULL", "HELM", "POWER", "THRUST", "BALLAST", "WEIGHT"]
var _screen: DevScreen
var _lamps: Array[DevLamp] = []
var _wait := 0.0

func build() -> void:
	B.parts(self, "sub_keel", _make)
	_strobe = B.own_glow(Color(1.0, 0.62, 0.15)); _strobe.emission_energy_multiplier = 3.0
	B.part(self, "sub_keel_strobe", func(k: MeshKit) -> void: k.capsule(0.034, 0.1, Vector3.ZERO, "black", Vector3.ZERO, 12), Vector3(-0.36, 0.925, -0.36), Vector3.ZERO, false).material_override = _strobe
	var o := Node3D.new(); o.transform = BOARD; add_child(o)
	_screen = DevScreen.make(o, FACE, COLS, ROWS, Vector3(0.32, -0.05, 0.034), Vector3.ZERO, DevScreen.GREEN)
	for i in 6: _lamps.append(DevLamp.make(o, 0.036, Vector3(-0.90, _row(i), 0.032)))
	_write()

## Middle of line i on the board.
static func _row(i: int) -> float: return -0.05 + FACE.y * 0.94 * (0.5 - (2.0 + i * 2.0 + 0.5) / ROWS)
## The board is looked at and used like the marker itself.
func colliders() -> Array: return [[Vector3(1.0, 0.45, 1.0), Vector3(0, 0.225, 0)], [Vector3(2.16, 1.36, 0.3), BOARD.origin]]

func _write() -> void:
	var b: Dictionary = device.call("board") if device else {"name": "BOAT 1", "now": "", "lines": []}; var list: Array = b.lines
	_screen.line(0, String(b.name).to_upper().left(COLS), DevScreen.BRIGHT); _screen.line(1, String(b.now).left(COLS), DevScreen.DIM)
	for i in 6:
		var e: Dictionary = list[i] if i < list.size() else {}; var w := _wrap(String(e.get("text", ""))); var ink := DevScreen.NORMAL if e.get("ok", true) else DevScreen.C_AMBER
		for j in 2: _screen.line(2 + i * 2 + j, w[j], ink)
		_lamps[i].set_state(DevKit.OFF if e.is_empty() else (DevKit.GREEN if e.ok else DevKit.AMBER))
	_screen.commit()
static func _wrap(t: String) -> PackedStringArray:
	if t.length() <= COLS: return [t, ""]
	var cut := t.rfind(" ", COLS)
	if cut <= 0: cut = COLS
	var rest := t.substr(cut).strip_edges()
	return [t.left(cut), rest if rest.length() <= COLS else rest.left(COLS - 2) + ".."]

func refresh(dt: float) -> void:
	_screen.step(dt); _wait -= dt
	if _wait <= 0.0: _wait = 0.5; _write()
	_t = fmod(_t + dt, 1.6); _strobe.emission_energy_multiplier = 6.0 if _t < 0.12 or (_t > 0.24 and _t < 0.36) else 0.15

func _make(k: MeshKit, d: MeshKit) -> void:
	var o := k.xf; k.xf = o * BOARD; d.xf = d.xf * BOARD                                                              # the yard board
	k.box(Vector3(2.14, 1.34, 0.05), Vector3.ZERO, "paint_white", 0.02); k.box(Vector3(2.16, 0.1, 0.066), Vector3(0, 0.63, 0), "paint_orange", 0.012); B.text(d, "DRYDOCK", Vector3(-0.74, 0.63, 0.033), 0.05, Vector3.ZERO, DevKit.CHALK)
	DevKit.frame(k, FACE + Vector2(0.02, 0.02), Vector3(0.32, -0.05, 0.026), Vector3.ZERO, 0.035, 0.03, "steel_dark")
	for x in [-1.02, 1.02]: for y in [-0.62, 0.53]: DevKit.bolt(d, 0.02, Vector3(x, y, 0.026), "steel_dark")
	for i in 6:
		B.text(d, LINES[i], Vector3(-0.62, _row(i), 0.026), 0.062)
		if i > 0: d.box(Vector3(0.62, 0.005, 0.002), Vector3(-0.71, _row(i) + FACE.y * 0.94 / ROWS, 0.0255), "steel_dark", 0.0)
	k.xf = o; d.xf = Transform3D.IDENTITY
	for x in [-0.8, 0.8]: k.box(Vector3(0.07, 1.0, 0.05), Vector3(x, 0.5, 0.52), "steel_dark", 0.006); k.box(Vector3(0.24, 0.06, 0.5), Vector3(x, 0.03, 0.4), "concrete", 0.02)
	var wood := B.paint(Color(0.36, 0.23, 0.11))
	B.prism(k, PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]), 0.14, Vector3(0, 0.07, 0), "concrete", Vector3(90, 0, 0), 0.03)
	for z in [-0.22, 0.24]:
		k.box(Vector3(0.62, 0.13, 0.16), Vector3(0.06, 0.205, z), wood, 0.012)
		for s in [-1.0, 1.0]: B.prism(k, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.27, 0.2), Vector2(0.0, 0.05)]), 0.14, Vector3(0.06 + 0.04 * s, 0.27, z), wood, Vector3(0, 0 if s > 0.0 else 180, 0), 0.008)
		for x in [-0.2, 0.32]: k.box(Vector3(0.03, 0.15, 0.175), Vector3(x, 0.205, z), "steel_dark", 0.003)
	k.box(Vector3(0.012, 0.004, 0.9), Vector3(0.06, 0.1425, 0.0), "paint_orange", 0.0)                             # centre line
	for x in [-0.42, 0.42]: for z in [-0.42, 0.42]: if x > 0.0 or z > 0.0: DevKit.eye(k, Vector3(x, 0.14, z), Vector3(-90, 0, 0), 0.028, "steel")
	for i in 6: k.cyl(0.022, 0.115, Vector3(-0.36, 0.2 + 0.115 * i, -0.36), "paint_orange" if i % 2 == 0 else "paint_white", Vector3.ZERO, 12, 0.0)
	k.cyl(0.06, 0.03, Vector3(-0.36, 0.155, -0.36), "steel_dark", Vector3.ZERO, 14, 0.005); k.cyl(0.045, 0.02, Vector3(-0.36, 0.87, -0.36), "steel_dark", Vector3.ZERO, 14, 0.004)
	for i in 4: var a := TAU * i / 4.0; k.tube(PackedVector3Array([Vector3(-0.36 + cos(a) * 0.045, 0.87, -0.36 + sin(a) * 0.045), Vector3(-0.36 + cos(a) * 0.045, 0.97, -0.36 + sin(a) * 0.045), Vector3(-0.36, 0.992, -0.36)]), 0.005, "steel", 6, 0.02)
	k.box(Vector3(0.28, 0.2, 0.014), Vector3(-0.2, 0.62, -0.36), "paint_yellow", 0.004); B.text(d, "DRYDOCK", Vector3(-0.19, 0.65, -0.352), 0.04); B.text(d, "KEEP 5 m CLEAR", Vector3(-0.19, 0.585, -0.352), 0.021)
	k.box(Vector3(0.8, 0.05, 0.004), Vector3(0, 0.07, 0.5), "hazard", 0.0)
	# shore box: the cable and air pipe that feed a boat in the clamps
	k.box(Vector3(0.44, 0.26, 0.075), Vector3(0.1, 0.27, -0.3425), "paint_white", 0.012); k.box(Vector3(0.48, 0.022, 0.1), Vector3(0.1, 0.411, -0.345), "paint_orange", 0.005)
	DevKit.port(k, "power", Vector3(0.22, 0.32, -0.42), Vector3.FORWARD, 0.03); DevKit.port(k, "gas", Vector3(-0.02, 0.32, -0.42), Vector3.FORWARD, 0.03)
	B.plate(d, "SHORE FEED", Vector3(0.1, 0.18, -0.381), 0.02, Vector3(0, 180, 0))
