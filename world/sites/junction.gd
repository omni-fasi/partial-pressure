extends "res://world/sites/site.gd"
## Where the shore cable splits for KESTREL. A contractor opened the breaker in February because the office said the station
## was lost. Closing it again sends shore power down the KESTREL leg: about two kilowatts, enough for the scrubber and the lamps.
const LEG_WATTS := 2100.0

var closed := false
var breaker: Props.Switch
var _lamp: MeshInstance3D
var _open_lamp: Props.Beacon
var _live_lamp: Props.Beacon
static var _red: StandardMaterial3D
static var _green: StandardMaterial3D

func setup() -> void: id = "junction"; title = "Cable junction"; radius = 9.0

func locate() -> void:
	var c := WorldGen.canyon(395.0)
	pos = seek(float(c.x) + 18.0, 395.0, 110.0, 70.0, 6.0, 200.0); yaw = 0.2

func describe() -> String: return "Shore power junction. The KESTREL leg is %s." % ("live" if closed else "isolated")

## Watts the KESTREL leg carries now (what the station draws, up to what the cable gives).
func leg_watts() -> float:
	if not closed: return 0.0
	var k: Node = sites.site("kestrel") if sites else null
	return minf(LEG_WATTS, float(k.call("draw")) if k and k.has_method("draw") else 0.0)

func build() -> void:
	var k := MeshKit.new()
	var base := Vector3(0, floor_y(Vector3.ZERO), 0)
	k.box(Vector3(4.6, 0.3, 3.4), base + Vector3(0, 0.0, 0), "concrete", 0.04)                     # mattress
	for x in [-1.8, 1.8]: k.box(Vector3(0.18, 0.2, 2.8), base + Vector3(x, 0.25, 0), "paint_yellow", 0.02)
	for c in [Vector3(-1.8, 0, -1.3), Vector3(1.8, 0, -1.3), Vector3(-1.8, 0, 1.3), Vector3(1.8, 0, 1.3)]:
		k.box(Vector3(0.14, 1.9, 0.14), base + c + Vector3(0, 1.1, 0), "paint_yellow", 0.02)
	for z in [-1.3, 1.3]: k.box(Vector3(3.74, 0.14, 0.14), base + Vector3(0, 2.05, z), "paint_yellow", 0.02)
	for x in [-1.8, 1.8]: k.box(Vector3(0.14, 0.14, 2.74), base + Vector3(x, 2.05, 0), "paint_yellow", 0.02)
	k.cyl(0.5, 2.6, base + Vector3(0, 0.85, -0.2), "paint_yellow", Vector3(0, 0, 90), 20, 0.05)       # the joint can
	for x in [-1.3, 1.3]: k.cyl(0.56, 0.12, base + Vector3(x, 0.85, -0.2), "steel_dark", Vector3(0, 0, 90), 20, 0.02)
	k.bolts(Vector2(0.7, 0.7), base + Vector3(0, 1.36, -0.2), "steel_dark", 0.02, Vector3(-90, 0, 0))
	paint(k, "NORTHLINE  JB-3", base + Vector3(0, 0.85, 0.31), Vector3.ZERO, 0.14, Color(0.1, 0.1, 0.1))
	# breaker cabinet with a meter window
	k.box(Vector3(0.7, 1.0, 0.42), base + Vector3(0.9, 0.95, 0.95), "paint_green", 0.03)
	k.box(Vector3(0.3, 0.16, 0.02), base + Vector3(0.78, 1.25, 1.17), "glass_dark", 0.004)
	paint(k, "KESTREL LEG", base + Vector3(0.9, 1.08, 1.17), Vector3.ZERO, 0.07, Color(0.9, 0.9, 0.85))
	# armoured cables: north to the shore, south down the canyon to the station
	for e: Array in [[Vector3(-1.3, 0.85, -0.2), Vector3(-1.0, 0, 0), -1.0], [Vector3(1.3, 0.85, -0.2), Vector3(1.0, 0, 0), 1.0]]:
		var pts := PackedVector3Array([base + e[0]]); var dir: Vector3 = e[1]
		for i in 10:
			var p: Vector3 = e[0] + dir * (1.2 + i * 3.4) + Vector3(0, 0, sin(i * 0.7) * 0.8 * e[2])
			p.y = floor_y(p) + (0.08 if i < 8 else -0.25)
			pts.append(p)
		k.tube(pts, 0.075, "rubber", 8, 0.8)
	k.cyl(0.08, 0.16, base + Vector3(1.8, 2.2, -1.3), "paint_dark", Vector3.ZERO, 10, 0.01)
	add_kit(k)
	# a marker lamp on the frame says how the KESTREL leg stands from a long way off: red pulse isolated, green steady live
	_open_lamp = add_beacon(base + Vector3(1.8, 2.36, -1.3), Color(1.0, 0.16, 0.06), "pulse", 3.0, {"energy": 2.0, "reach": 9.0, "halo": 2.4, "power": 14.0, "lens": 0.065})
	_live_lamp = add_beacon(base + Vector3(1.8, 2.36, -1.3), Color(0.2, 1.0, 0.4), "steady", 1.0, {"energy": 0.8, "reach": 7.0, "halo": 2.0, "power": 6.0, "lens": 0.065})
	# the lever and its lamp
	var lk := MeshKit.new()
	lk.box(Vector3(0.06, 0.06, 0.12), Vector3(0, 0, 0.06), "steel_dark", 0.01)
	lk.cyl(0.025, 0.42, Vector3(0, 0.2, 0.12), "steel", Vector3.ZERO, 8, 0.005)
	lk.cyl(0.045, 0.12, Vector3(0, 0.42, 0.12), "paint_red", Vector3.ZERO, 10, 0.01)
	breaker = Props.Switch.new(); breaker.name = "breaker"; breaker.title = "Breaker, KESTREL leg"
	breaker.on_text = "Close the breaker"; breaker.off_text = "Open the breaker"; breaker.hold = 1.6
	breaker.collision_layer = Defs.L_DEVICE; breaker.collision_mask = 0
	var lm := MeshInstance3D.new(); lm.mesh = lk.mesh(); lm.name = "lever"; breaker.add_child(lm)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.35, 0.6, 0.35); cs.shape = bs; cs.position = Vector3(0, 0.2, 0.1); breaker.add_child(cs)
	breaker.position = base + Vector3(1.08, 0.8, 1.16)
	breaker.lines = func() -> Array: return ["KESTREL leg: %.1f kW" % (leg_watts() / 1000.0) if closed else "KESTREL leg: isolated"]
	breaker.changed = func(on: bool) -> void: set_closed(on, true)
	add_child(breaker)
	if _red == null: _red = Mats.glow(Color(1.0, 0.12, 0.05), 2.5); _green = Mats.glow(Color(0.15, 1.0, 0.3), 2.5)
	var lamp := MeshKit.new(); lamp.cyl(0.035, 0.03, Vector3.ZERO, "glass", Vector3(90, 0, 0), 10, 0.005)
	_lamp = MeshInstance3D.new(); _lamp.mesh = lamp.mesh(); _lamp.position = base + Vector3(1.0, 1.3, 1.17); add_child(_lamp)
	add_note("junction_tag", "Tag on the lever", Transform3D(Basis(Vector3.UP, 0.1), base + Vector3(0.72, 0.85, 1.2)), "tag")
	add_note("junction_form", "Work form in a pouch", Transform3D(Basis(Vector3.UP, -0.5), base + Vector3(-0.8, 0.16, 1.2)))
	add_loot("spares", "ROV spares case", Transform3D(Basis(Vector3.UP, 0.4), base + Vector3(-1.0, 0.15, -1.15)), {"copper_wire": 12, "electronics": 2, "battery_cell": 2}, "case")
	_show()

func set_closed(on: bool, by_hand := false) -> void:
	closed = on; if breaker: breaker.is_on = on
	_show()
	if not by_hand: return
	found_by_hand()
	Sfx.play("relay", global_position)
	if on: Events.toast.emit("The breaker closes. Something at the far end starts to draw power.", "good")
	else: Events.toast.emit("The breaker opens. The KESTREL leg is dead again.", "warn")

func _show() -> void:
	if _lamp: _lamp.material_override = _green if closed else _red
	if _open_lamp: _open_lamp.set_on(not closed)
	if _live_lamp: _live_lamp.set_on(closed)
	var lever: Node3D = breaker.get_node_or_null("lever") if breaker else null
	if lever: lever.rotation = Vector3(deg_to_rad(-40.0 if closed else 40.0), 0, 0)

func save_extra() -> Dictionary: return {"closed": closed}
func load_extra(d: Dictionary) -> void: set_closed(bool(d.get("closed", false)))
