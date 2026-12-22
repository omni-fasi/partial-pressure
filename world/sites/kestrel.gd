extends "res://world/sites/site.gd"
## Station KESTREL, 900 m down at the foot of the trench. A real structure: a one-atmosphere radio room with a docking collar,
## a hall held at sea pressure, and between them the pot where Ruth Okafor and Dag Ruud have lived since the power went.
## Power comes from the shore cable (close the junction), a docked boat, or anything the diver builds. With power the
## scrubber and the oxygen feed clean the hall. Then there are two ways to finish: call the shore from the radio room
## (needs it dry, powered and under 2.5 bar), or knock on the pot and let them out.
signal ended(kind: String)                       ## "radio" | "open"

const NAME := "Station KESTREL"
const RADIO: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0)]
const POT := Vector3i(1, 0, 1)
const HALL: Array[Vector3i] = [Vector3i(2, 0, 0), Vector3i(3, 0, 0), Vector3i(4, 0, 0), Vector3i(2, 0, 1), Vector3i(3, 0, 1), Vector3i(4, 0, 1), Vector3i(1, 0, 2), Vector3i(2, 0, 2)]
const DEEP_RATING := 10500.0                     ## the inner door and the pot window were built for the whole sea
const SET_LIMIT := 250.0                         ## kPa: above this the transmitter's valves crack
const SHORE_WATTS := 2100.0
const DEFAULT_TEXT := "TWO OF US\nRUTH + DAG\nIN THE POT\nNO POWER SINCE FEB\nHALL AIR BAD"

var rang := false
var opened := false
var set_broken := false
var reached := false
var _knocked := 0                                ## knocks heard by them, for the slate
var _slate: Array[Label3D] = []
var _people: Array[Node3D] = []
var _pot_lights: Array[OmniLight3D] = []
var _mast: Array[OmniLight3D] = []
var _mast_glow: MeshInstance3D
var _strobe: Props.Beacon
var _hall_glow: MeshInstance3D
var _last_phase := -1.0
var _audio: AudioStreamPlayer
var _good_for := 0.0
var _bank: Device
static var _knock_cache := {}

func setup() -> void: id = "kestrel"; title = "Station KESTREL"; radius = 18.0
func structure_name() -> String: return NAME
func always_live() -> bool: return true

func locate() -> void:
	var c := WorldGen.canyon(1400.0)
	pos = seek(float(c.x), 1450.0, 900.0, 90.0, 8.0, 1200.0); yaw = 0.0

func describe() -> String:
	if opened: return "Deep station, one-atmosphere radio room and a saturation hall. Two people living in it."
	return "Deep station. One-atmosphere radio room, hall at sea pressure. Somebody knocks inside at six in the evening."

func _site_xf() -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), pos)
func _grid() -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(-6.25, top_under(pos, Vector2(7.0, 4.5), yaw) - pos.y + 1.4, -3.75))
func _sl(local: Transform3D) -> Transform3D: return _site_xf().affine_inverse() * structure.xform * local
func _f(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)

# ---- rooms --------------------------------------------------------------------------------------------------------------
func hall() -> Compartment: return structure.cell_comp.get(HALL[0]) if structure else null
func radio() -> Compartment: return structure.cell_comp.get(RADIO[0]) if structure else null
func pot() -> Compartment: return structure.cell_comp.get(POT) if structure else null
func inner_door() -> Vector4i: return _f(RADIO[1], Vector3i.RIGHT)
func pot_door() -> Vector4i: return _f(POT, Vector3i.RIGHT)
func limit() -> float: return SET_LIMIT
func console() -> Device: return dev("console", RADIO)
func dev(def_id: String, in_cells: Array) -> Device:
	if structure == null: return null
	for d: Device in structure.devices.values(): if d.def_id == def_id and d.finished() and in_cells.has(d.cell): return d
	return null

## True when the hall lamps get their power.
func powered() -> bool:
	var l := dev("light_ceiling", HALL)
	return l != null and l.powered > 0.5
func air_good() -> bool:
	var h := hall()
	return h != null and not h.flooded() and h.water < h.volume * 0.3 and h.partial(Defs.Gas.O2) >= 16.0 and h.partial(Defs.Gas.O2) <= 60.0 and h.partial(Defs.Gas.CO2) < 1.0
func radio_ok() -> bool:
	var r := radio(); var c := dev("console", RADIO)
	return r != null and not r.flooded() and r.water < 0.3 and r.pressure() <= SET_LIMIT and c != null and c.powered > 0.5 and not set_broken
## Watts the station takes from its circuit now, for the junction meter.
func draw() -> float:
	var b := dev("battery_bank", HALL)
	return b.net(0).demand if b and b.net(0) else 0.0

func make_structure() -> void:
	structure = Sim.add_structure("base", NAME, _site_xf() * _grid())
	var s := structure; var all: Array = RADIO + [POT] + HALL
	shell(s, all, "hull_syn")
	s.set_panel(inner_door(), "door")
	s.set_panel(_f(RADIO[1], Vector3i(0, 0, 1)), "window_ti")
	s.set_panel(pot_door(), "door").locked = true
	s.set_panel(_f(POT, Vector3i(0, 0, 1)), "window_ti")
	s.set_panel(_f(RADIO[0], Vector3i.LEFT), "door")
	s.set_panel(_f(Vector3i(4, 0, 1), Vector3i.DOWN), "moonpool")
	s.set_panel(_f(Vector3i(3, 0, 0), Vector3i(0, 0, -1)), "window_ti")
	for k: Vector4i in s.panels:                                   # months of cold and one bad night: worn, not leaking
		var p: Panel3 = s.panels[k]
		if p.type == "hull_syn": p.hp = 0.66 if _touches(k, HALL) else 0.82
	fix_ratings()
	s.rebuild_compartments()
	var floor_w := s.to_world(Vector3.ZERO).y; var sea := Ocean.pressure(floor_w); var cold := Ocean.temperature(floor_w)
	fill(hall(), parts([12.0, sea * 0.035, 2.0, sea * 0.965 - 14.0, 0.0]), sea, cold)
	fill(pot(), parts([26.0, sea * 0.035, 0.8, sea * 0.965 - 26.8, 0.0]), sea, cold)
	fill(radio(), parts([19.0, 81.5, 0.5, 0.0, 0.0]), Defs.ATM, cold)
	for c in s.compartments:
		if c == hall(): c.name = "KESTREL hall"
		elif c == pot(): c.name = "Pot"
		elif c == radio(): c.name = "Radio room"
	# radio room
	var console := mount(s, "console", _f(RADIO[0], Vector3i.DOWN), 1, 0.15, 0.8)
	var locker := mount(s, "locker", _f(RADIO[1], Vector3i.DOWN), 1, -0.55, 0.95)
	var ups := mount(s, "battery_small", _f(RADIO[1], Vector3i.DOWN), 1, 0.5, 0.95)
	var r_lamp := mount(s, "light_ceiling", _f(RADIO[1], Vector3i.UP), -1, 0.0, 0.0)
	var r_mon := mount(s, "wall_monitor", _f(RADIO[0], Vector3i(0, 0, 1)), -1, 0.3, 0.4)
	var collar := mount(s, "dock_collar", _f(RADIO[0], Vector3i.LEFT), -1, 0.0, 0.0)
	# hall
	var bank := mount(s, "battery_bank", _f(HALL[0], Vector3i.DOWN), 1, 0.0, 0.82)
	var amine := mount(s, "scrubber_amine", _f(HALL[2], Vector3i.DOWN), 1, -0.55, 0.78)
	var co2 := mount(s, "tank_gas", _f(HALL[2], Vector3i.DOWN), 1, 0.65, 0.75)
	var o2 := mount(s, "tank_gas", _f(HALL[7], Vector3i.DOWN), 1, 0.55, -0.75, 2)
	var reg := mount(s, "gas_regulator", _f(HALL[7], Vector3i.RIGHT), -1, 0.5, 0.35)
	var vent := mount(s, "room_vent", _f(HALL[7], Vector3i.RIGHT), -1, -0.35, 0.35)
	var lamps: Array = [mount(s, "light_ceiling", _f(HALL[1], Vector3i.UP), -1, 0.0, 0.0), mount(s, "light_ceiling", _f(HALL[4], Vector3i.UP), -1, 0.0, 0.0), mount(s, "light_ceiling", _f(HALL[6], Vector3i.UP), -1, 0.0, 0.0)]
	var h_mon := mount(s, "wall_monitor", _f(HALL[4], Vector3i(0, 0, 1)), -1, 0.0, 0.4)
	mount(s, "bed", _f(HALL[4], Vector3i.DOWN), 1, 0.0, -0.7, 1)
	mount(s, "bed", _f(HALL[6], Vector3i.DOWN), 1, 0.0, -0.7, 1)
	var h_locker := mount(s, "locker", _f(HALL[1], Vector3i.DOWN), 1, -0.86, 0.95)          # clear of the window
	for d: Device in [console, r_lamp, r_mon, collar, ups, amine, vent, h_mon] + lamps: link(s, "power", bank, 0, d, 0)
	link(s, "gas", o2, 0, reg, 0, 1); link(s, "gas", reg, 1, vent, 1, 1); link(s, "gas", amine, 1, co2, 0, 1)
	s.rebuild_nets()
	if console: console.label = "Transmitter"
	if o2:
		o2.label = "Oxygen"
		if o2.net(0): o2.net(0).mix = GasMix.at_pressure([1.0, 0.0, 0.0, 0.0, 0.0], 16000.0, o2.net(0).volume, cold)
	if co2:
		co2.label = "CO2 store"
		if co2.net(0): co2.net(0).mix = GasMix.at_pressure([0.0, 0.0, 1.0, 0.0, 0.0], 300.0, co2.net(0).volume, cold)
	if reg:
		reg.set_control("target", sea + 400.0)
		if reg.net(1): reg.net(1).mix = GasMix.at_pressure([1.0, 0.0, 0.0, 0.0, 0.0], sea + 400.0, reg.net(1).volume, cold)
	if vent: vent.set_control("mode", "Hold oxygen"); vent.set_control("o2_target", 32.0); vent.set_control("target", floorf(sea)); vent.set_control("limit", 20000.0)
	if amine: amine.set_control("target", 0.4); amine.set_control("limit", 15000.0)
	if bank: bank.state.charge = 0.0
	if ups: ups.state.charge = 0.0
	if locker and locker.inventory():
		for it: Array in [["fuel_pellet", 1], ["adv_electronics", 2], ["electronics", 4], ["glass", 2], ["ration", 6], ["medkit", 2]]: locker.inventory().add(it[0], it[1])
	if h_locker and h_locker.inventory():
		for it: Array in [["composite", 4], ["titanium_plate", 6], ["soda_lime", 4], ["water_bottle", 6]]: h_locker.inventory().add(it[0], it[1])
		h_locker.inventory().add("bottle_twin", 1, Suit.filled("bottle_twin", [0.004, 0.035, 0.0, 0.961, 0.0], 20000.0).meta)

static func _touches(k: Vector4i, cells: Array) -> bool:
	for c in Structure.face_cells(k): if cells.has(c): return true
	return false

## The inner door, the pot window and the outer door hold the whole sea. A plain definition would not, so ours carry their
## own rating. Panel definitions are not saved, so this runs after every load.
func fix_ratings() -> void:
	if structure == null: return
	for k: Vector4i in [inner_door(), _f(RADIO[1], Vector3i(0, 0, 1)), _f(RADIO[0], Vector3i.LEFT)]:
		var p: Panel3 = structure.panels.get(k)
		if p and p.rating() < DEEP_RATING: p.def = p.def.duplicate(); p.def["rating"] = DEEP_RATING

func adopt(s: Structure) -> void:
	structure = s; fix_ratings()

# ---- the look -----------------------------------------------------------------------------------------------------------
func build() -> void:
	if structure == null: return
	if not Sim.stepped.is_connected(_shore): Sim.stepped.connect(_shore)
	var g := _grid(); var o := g.origin
	var k := MeshKit.new()
	# name board along the hall's north wall
	k.box(Vector3(2.4, 0.7, 0.06), Vector3(o.x + 11.25, o.y + 1.9, o.z - 0.14), "paint_dark", 0.02)
	paint(k, "KESTREL", Vector3(o.x + 11.25, o.y + 1.68, o.z - 0.18), Vector3(0, 180, 0), 0.5, Color(0.95, 0.72, 0.2))
	k.box(Vector3(0.06, 0.5, 2.2), Vector3(o.x + 12.64, o.y + 2.0, o.z + 1.25), "paint_dark", 0.02)
	paint(k, "NORTHLINE", Vector3(o.x + 12.68, o.y + 1.85, o.z + 1.25), Vector3(0, 90, 0), 0.28, Color(0.9, 0.9, 0.85))
	# the mast: two floodlights and a strobe, dark until the station has power
	var mast := Vector3(o.x + 8.6, 0.0, o.z - 2.4); mast.y = floor_y(mast)
	k.cyl(0.14, 9.0, mast + Vector3(0, 4.5, 0), "paint_white", Vector3.ZERO, 12, 0.02)
	k.cyl(0.6, 0.5, mast + Vector3(0, 0.25, 0), "concrete", Vector3.ZERO, 14, 0.04)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.5, 0.36, 0.36), mast + Vector3(0.35 * s, 8.4, 0.25), "paint_dark", 0.04, Vector3(-30, 0, 0))
	k.box(Vector3(1.2, 0.08, 0.08), mast + Vector3(0, 8.4, 0), "paint_dark", 0.01)
	# shore cable arriving from the north, and a dead battery pod beside the hall
	var pts := PackedVector3Array([Vector3(o.x + 7.5, o.y + 0.4, o.z - 0.2)])
	for i in 9:
		var p := Vector3(o.x + 7.5 + sin(i * 0.6) * 1.5, 0.0, o.z - 1.5 - i * 4.0); p.y = floor_y(p) + (0.1 if i < 7 else -0.3)
		pts.append(p)
	k.tube(pts, 0.08, "rubber", 8, 0.9)
	var pod := Vector3(o.x + 14.4, 0.0, o.z + 5.5); pod.y = floor_y(pod)
	k.cyl(0.7, 3.0, pod + Vector3(0, 0.75, 0), "paint_yellow", Vector3(90, 0, 0), 18, 0.06)
	k.box(Vector3(1.8, 0.3, 3.2), pod + Vector3(0, 0.1, 0), "paint_dark", 0.03)
	add_kit(k)
	var gk := MeshKit.new()
	for s in [-1.0, 1.0]: gk.box(Vector3(0.36, 0.26, 0.02), mast + Vector3(0.35 * s, 8.35, 0.45), "glass", 0.004, Vector3(-30, 0, 0))
	_mast_glow = MeshInstance3D.new(); _mast_glow.mesh = gk.mesh(); add_child(_mast_glow)
	for s in [-1.0, 1.0]:
		var l := OmniLight3D.new(); l.position = mast + Vector3(0.35 * s, 8.0, 1.2); l.light_color = Color(1.0, 0.9, 0.75); l.light_energy = 2.2; l.omni_range = 22.0
		l.shadow_enabled = false; l.visible = false; add_child(l); _mast.append(l)
	# what a diver sees first: the strobe at the mast head, still on its own cells, and a red lamp at each end of the roof
	var hk := MeshKit.new()
	hk.cyl(0.13, 0.22, mast + Vector3(0, 9.06, 0), "paint_dark", Vector3.ZERO, 12, 0.02)
	hk.cyl(0.03, 0.3, mast + Vector3(0, 9.45, 0), "steel", Vector3.ZERO, 6, 0.0)
	for e: Vector3 in [Vector3(o.x + 0.45, o.y + 2.5, o.z + 1.25), Vector3(o.x + 12.05, o.y + 2.5, o.z + 2.5)]: hk.cyl(0.07, 0.22, e + Vector3(0, 0.11, 0), "paint_dark", Vector3.ZERO, 10, 0.01)
	add_kit(hk, Transform3D.IDENTITY, false, false)
	_strobe = add_beacon(mast + Vector3(0, 9.27, 0), Color(0.8, 0.9, 1.0), "double", 3.2, {"energy": 7.0, "reach": 19.0, "halo": 4.0, "power": 22.0, "lens": 0.1})
	for e: Array in [[Vector3(o.x + 0.45, o.y + 2.8, o.z + 1.25), 0.0], [Vector3(o.x + 12.05, o.y + 2.8, o.z + 2.5), 0.9]]:
		add_beacon(e[0], Color(1.0, 0.16, 0.06), "steady", 1.0, {"energy": 0.5, "reach": 4.0, "halo": 1.4, "power": 4.5, "lens": 0.055, "phase": e[1]})
	# light from the hall window: the torches in the pot spill a little into the dark hall; with power the hall lamps are on
	var hw := Structure.face_center(_f(HALL[1], Vector3i(0, 0, -1))) + Vector3(0, 0, 0.45)
	_hall_glow = Props.window_glow(Vector2(2.4, 2.4), Color(1.0, 0.86, 0.66), 5.0); _hall_glow.transform = _sl(Transform3D(Basis(Vector3.UP, PI), hw)); add_child(_hall_glow)
	_build_inside()
	_show_power(false)

func _build_inside() -> void:
	# the pot: two people, a torch and a slate at each window
	var pc := Structure.cell_center(POT) + Vector3(0, -Defs.CELL * 0.5, 0)
	for i in 2:
		var p := _person(i)
		p.transform = _sl(Transform3D(Basis(Vector3.UP, PI + (0.5 if i == 0 else -0.7)), pc + Vector3(-0.55 + i * 1.0, 0.07, 0.1 - i * 0.3)))
		add_child(p); _people.append(p)
	# a torch wedged on each side, so the faces and the slates read from both windows
	for at in [Vector3(0.3, 1.15, -0.55), Vector3(-0.3, 1.15, 0.6)]:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.8, 0.55); l.light_energy = 0.75; l.omni_range = 2.6; l.shadow_enabled = false
		l.position = _sl(Transform3D(Basis.IDENTITY, pc + at)).origin; add_child(l); _pot_lights.append(l)
	for e: Array in [[Vector3(0, 1.35, -0.95), PI], [Vector3(0, 1.35, 0.95), 0.0]]:
		var sk := MeshKit.new(); sk.box(Vector3(0.62, 0.5, 0.02), Vector3(0, 0, -0.012), "paint_white", 0.01); sk.box(Vector3(0.66, 0.54, 0.012), Vector3(0, 0, -0.03), Mats.tint("insulation", Color(0.45, 0.33, 0.22)), 0.005)
		var board := MeshInstance3D.new(); board.mesh = sk.mesh(); board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.transform = _sl(Transform3D(Basis(Vector3.UP, e[1]), pc + e[0])); add_child(board)
		var lab := Label3D.new(); lab.text = DEFAULT_TEXT; lab.font_size = 30; lab.pixel_size = 0.0019; lab.outline_size = 0
		lab.modulate = Color(0.06, 0.07, 0.09); lab.shaded = true; lab.double_sided = false; lab.position = Vector3(0, 0, 0.004)
		lab.width = 300.0; lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lab.line_spacing = -2.0
		var f := load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
		if f: lab.font = f
		board.add_child(lab); _slate.append(lab)
	# knock spots: the port in the pot door (hall side) and the pot window (radio side)
	var door_c := Structure.face_center(pot_door()); var win_c := Structure.face_center(_f(RADIO[1], Vector3i(0, 0, 1)))
	for e: Array in [[door_c + Vector3(0.12, 0.2, 0), "Pot door"], [win_c + Vector3(0, 0.1, -0.12), "Pot window"]]:
		var kb := Knock.new(); kb.site = self; kb.title = e[1]; kb.collision_layer = Defs.L_DEVICE; kb.collision_mask = 0
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.45, 0.45, 0.45); cs.shape = bs; kb.add_child(cs)
		kb.transform = _sl(Transform3D(Basis.IDENTITY, e[0])); add_child(kb)
	# the handset on the transmitter
	var c := dev("console", RADIO)
	if c:
		var hs := Handset.new(); hs.site = self; hs.collision_layer = Defs.L_DEVICE; hs.collision_mask = 0
		var hk := MeshKit.new(); hk.box(Vector3(0.22, 0.06, 0.07), Vector3(0, 0.03, 0), "black", 0.02); hk.cyl(0.035, 0.05, Vector3(-0.1, 0.07, 0), "black", Vector3.ZERO, 10, 0.01); hk.cyl(0.035, 0.05, Vector3(0.1, 0.07, 0), "black", Vector3.ZERO, 10, 0.01)
		hk.tube(PackedVector3Array([Vector3(0.11, 0.02, 0.0), Vector3(0.2, -0.05, 0.08), Vector3(0.3, -0.02, 0.0)]), 0.008, "black", 5, 0.04)
		var hm := MeshInstance3D.new(); hm.mesh = hk.mesh(); hs.add_child(hm)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.4, 0.25, 0.3); cs.shape = bs; hs.add_child(cs)
		hs.transform = _sl(c.xform * Transform3D(Basis.IDENTITY, Vector3(-0.55, 1.42, 0.15))); add_child(hs)
	add_note("kestrel_ruth", "Radio log", _sl(c.xform * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.45, 1.42, 0.1))) if c else _sl(Transform3D(Basis.IDENTITY, Structure.cell_center(RADIO[0]))))
	add_note("kestrel_dag", "Notebook on a bunk", _sl(Transform3D(Basis(Vector3.UP, 0.7), Structure.cell_center(HALL[4]) + Vector3(0.4, -Defs.CELL * 0.5 + 0.62, 0.55))))

## A figure sitting on the floor of the pot, knees up, in a station coverall.
static func _person(i: int) -> Node3D:
	var k := MeshKit.new(); var suit := Mats.tint("paint_white", Color(0.85, 0.42, 0.12) if i == 0 else Color(0.25, 0.32, 0.4)); var skin := Mats.tint("paint_white", Color(0.55, 0.38, 0.28) if i == 0 else Color(0.82, 0.66, 0.55))
	k.capsule(0.17, 0.62, Vector3(0, 0.42, -0.05), suit, Vector3(-12, 0, 0), 10)
	k.sphere(0.11, Vector3(0, 0.86, 0.0), skin, 12)
	k.sphere(0.115, Vector3(0, 0.9, -0.02), Mats.tint("paint_white", Color(0.12, 0.1, 0.09) if i == 0 else Color(0.5, 0.45, 0.4)), 10)
	for s in [-1.0, 1.0]:
		k.capsule(0.07, 0.48, Vector3(0.11 * s, 0.3, 0.2), suit, Vector3(-55, 0, 0), 8)
		k.capsule(0.065, 0.44, Vector3(0.11 * s, 0.2, 0.42), suit, Vector3(40, 0, 0), 8)
		k.box(Vector3(0.1, 0.08, 0.2), Vector3(0.11 * s, 0.04, 0.55), "rubber", 0.02)
		k.capsule(0.05, 0.42, Vector3(0.16 * s, 0.5, 0.12), suit, Vector3(-70, 0, 10 * s), 8)
	if i == 1: k.box(Vector3(0.3, 0.22, 0.02), Vector3(0, 0.56, 0.3), "paint_white", 0.005, Vector3(-30, 0, 0))   # Dag's own slate on his knees
	var n := MeshInstance3D.new(); n.mesh = k.mesh(); n.visibility_range_end = 80.0
	var holder := Node3D.new(); holder.add_child(n)
	return holder

func _show_power(on: bool) -> void:
	for l in _mast: l.visible = on
	if _hall_glow:
		var m := _hall_glow.material_override as StandardMaterial3D
		m.emission = Color(1.0, 0.8, 0.55) if on else Color(1.0, 0.6, 0.3); m.emission_energy_multiplier = 2.6 if on else 0.6
	if _mast_glow: _mast_glow.material_override = Mats.glow(Color(1.0, 0.9, 0.75), 3.0) if on else null

## Shore power down the cable while the junction breaker is closed: it goes into the battery bank, which feeds the circuit.
func _shore(dt: float) -> void:
	var j: Node = sites.site("junction") if sites else null
	if j == null or not j.get("closed") or structure == null: return
	if _bank == null or _bank.structure != structure or not structure.devices.has(_bank.uid): _bank = dev("battery_bank", HALL)
	if _bank and _bank.hp > 0.0: _bank.state.charge = minf(_bank.battery_capacity(), float(_bank.state.charge) + SHORE_WATTS * dt)

func _exit_tree() -> void:
	if Sim.stepped.is_connected(_shore): Sim.stepped.disconnect(_shore)

# ---- every half second ----------------------------------------------------------------------------------------------------
func live(dt: float) -> void:
	if structure == null: return
	var p: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	var near := p != null and is_instance_valid(p) and p.global_position.distance_to(pos) < 90.0
	if near and not reached: reached = true
	for l in _pot_lights: l.visible = near and not opened
	var on := powered(); _show_power(on)
	_hold_doors()
	if not set_broken:
		var r := radio()
		if r and (r.pressure() > SET_LIMIT + 50.0 or r.flooded()):
			set_broken = true
			if near: Events.toast.emit("Something in the transmitter cracks: the valves in the set did not take the pressure.", "bad")
	_good_for = _good_for + dt if on and air_good() else 0.0
	_slate_text(on)
	_knock_clock()

## The inner door stays shut while the two sides differ: nobody inside would open it into the sea.
func _hold_doors() -> void:
	var d: Panel3 = structure.panels.get(inner_door())
	var r := radio(); var h := hall()
	if d and r and h and not d.ruptured:
		var lock := absf(r.pressure() - h.pressure()) > 60.0
		d.set_meta("lock_reason", "Held shut by the pressure on the other side")
		if d.locked != lock:
			if lock and d.open: structure.set_open(inner_door(), false)
			d.locked = lock; structure.panel_changed.emit(inner_door())
	# the outer door opens only into a mated collar, which unlocks it itself: on its own it would let the sea into the radio room
	var key := _f(RADIO[0], Vector3i.LEFT)
	var outer: Panel3 = structure.panels.get(key); var collar := dev("dock_collar", [RADIO[0] + Vector3i.LEFT])
	if outer and collar and not outer.ruptured:
		outer.set_meta("lock_reason", "Opens only to a boat on the docking collar")
		if str(collar.state.get("mate", "")) == "" and not outer.locked:
			if outer.open: structure.set_open(key, false)
			outer.locked = true; structure.panel_changed.emit(key)
	var pd: Panel3 = structure.panels.get(pot_door())
	if pd and pd.locked: pd.set_meta("lock_reason", "Bolted from the inside")

func _slate_text(on: bool) -> void:
	var t := DEFAULT_TEXT
	if opened: t = "OUT\nTHANK YOU\nR + D"
	elif rang: t = "SHIP COMING\nWE HEARD IT\nTHANK YOU" if air_good() else "SHIP COMING\nNOW THE AIR\nPLEASE"
	elif on and air_good(): t = "AIR IS GOOD\nKNOCK 3 AND\nWE COME OUT\nOR RADIO FIRST\nYOUR CALL"
	elif on: t = "POWER IS ON\nSCRUBBER RUNS\nGIVE IT TIME" if hall() and hall().partial(Defs.Gas.CO2) < 4.0 else "POWER ON\nSCRUBBER IS\nBEHIND US. LOOK"
	elif _knocked > 0: t = "WE HEAR YOU\nNEED POWER\nSHORE CABLE\nWAS CUT"
	for l in _slate: if l.text != t: l.text = t

## Three knocks on the pot. With power and good air they come out; otherwise they answer and wait.
func knock(from_radio: bool) -> void:
	_knocked += 1; Sfx.play("relay", global_transform * Vector3.ZERO, -6.0)
	_play_knocks(3, 0.0)
	if opened: return
	if powered() and air_good():
		_open_pot(); return
	await get_tree().create_timer(2.6).timeout
	_play_knocks(2, 0.0)
	Events.radio.emit("", "[Two knocks come back from inside.]" if not from_radio else "[Two knocks come back. The slate does not change.]")

func _open_pot() -> void:
	opened = true
	var p: Panel3 = structure.panels.get(pot_door())
	if p: p.locked = false; structure.set_open(pot_door(), true)
	await get_tree().create_timer(2.4).timeout
	_play_knocks(3, 0.0)
	# they come out and sit down on their bunks
	for i in _people.size():
		var bed := Structure.cell_center(HALL[4] if i == 0 else HALL[6]) + Vector3(0.0, -Defs.CELL * 0.5 + 0.45, 0.7)
		_people[i].transform = _sl(Transform3D(Basis(Vector3.UP, PI * 0.5 * (1 if i == 0 else -1)), bed))
	ended.emit("open")

## The handset in the radio room.
func call_shore() -> void:
	if rang or not radio_ok(): return
	rang = true
	ended.emit("radio")

func repair_set(player: Node) -> bool:
	var inv: Inventory = player.get("inventory")
	if inv == null or not inv.has_all({"electronics": 2, "glass": 1}): return false
	inv.pay({"electronics": 2, "glass": 1}); set_broken = false; Sfx.play("build")
	return true

# ---- knocks at six in the evening -------------------------------------------------------------------------------------------
func _knock_clock() -> void:
	var ph := Game.day_phase()
	if _last_phase >= 0.0 and _last_phase < 0.75 and ph >= 0.75 and not opened: _evening()
	_last_phase = ph

func _evening() -> void:
	var p: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	if p == null or not is_instance_valid(p): return
	var j: Node = sites.site("junction") if sites else null
	var answered := j != null and bool(j.get("closed"))
	var d := p.global_position.distance_to(pos)
	var db := linear_to_db(clampf(1.25 - d / 1700.0, 0.12, 1.0))
	_play_knocks(2, db)
	if answered:
		await get_tree().create_timer(3.4).timeout
		_play_knocks(2, db)
	var where := "far off" if d > 400.0 else "close"
	Events.radio.emit("", "[Two knocks, %s. Metal on metal.%s]" % [where, " Then two more." if answered else ""])
	Events.discovered.emit("knocks")

func _play_knocks(n: int, db: float) -> void:
	if _audio == null:
		_audio = AudioStreamPlayer.new(); _audio.bus = "Master"; add_child(_audio)
	_audio.stream = knock_stream(n); _audio.volume_db = db; _audio.play()

## Metal struck from inside a hull, heard through water: a dull thump and a ring that dies quickly. Made once per count.
static func knock_stream(n: int) -> AudioStreamWAV:
	if _knock_cache.has(n): return _knock_cache[n]
	var rate := 22050; var gap := 0.78; var count := int(rate * (gap * n + 1.2)); var data := PackedByteArray(); data.resize(count * 2)
	var buf := PackedFloat32Array(); buf.resize(count)
	var r := RandomNumberGenerator.new(); r.seed = 900 + n
	for k in n:
		var start := int((k * gap + r.randf_range(-0.03, 0.03)) * rate)
		for i in int(rate * 1.1):
			var t := float(i) / rate; var j := start + i
			if j >= count: break
			var thump := sin(TAU * 92.0 * t) * exp(-t * 26.0) * 0.9
			var ring := (sin(TAU * 431.0 * t) * 0.35 + sin(TAU * 1187.0 * t) * 0.18 + sin(TAU * 2240.0 * t) * 0.08) * exp(-t * 9.0)
			var click := r.randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.4
			buf[j] += (thump + ring * 0.6 + click) * 0.55
	for i in count:
		var v := clampi(int(clampf(buf[i], -1.0, 1.0) * 32000.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = rate; w.stereo = false; w.data = data
	_knock_cache[n] = w
	return w

func save_extra() -> Dictionary: return {"rang": rang, "opened": opened, "broken": set_broken, "reached": reached, "knocked": _knocked}
func load_extra(d: Dictionary) -> void:
	rang = bool(d.get("rang", false)); opened = bool(d.get("opened", false)); set_broken = bool(d.get("broken", false)); reached = bool(d.get("reached", false)); _knocked = int(d.get("knocked", 0))
	if opened:
		for i in _people.size():
			var bed := Structure.cell_center(HALL[4] if i == 0 else HALL[6]) + Vector3(0.0, -Defs.CELL * 0.5 + 0.45, 0.7)
			_people[i].transform = _sl(Transform3D(Basis(Vector3.UP, PI * 0.5 * (1 if i == 0 else -1)), bed))

## The port in the pot door, or the pot window from the radio room.
class Knock extends StaticBody3D:
	var site: Node
	var title := ""
	func interact_info(_player: Node) -> Dictionary:
		var lines: Array = []
		if site.opened: lines.append("Open. They are out.")
		else: lines.append("A torch moves inside.")
		return {"title": title, "lines": lines, "actions": [] if site.opened else [{"action": "interact", "text": "Knock three times", "hold": 0.6}]}
	func interact(_player: Node, _action: String) -> void: site.knock(title == "Pot window")
	func scan_info() -> Dictionary: return {"id": "kestrel_pot", "title": "Hyperbaric pot", "text": "A small chamber inside the hall. Two people. Its own lime and oxygen, nearly spent."}

## Telephone handset on the transmitter.
class Handset extends StaticBody3D:
	var site: Node
	func interact_info(player: Node) -> Dictionary:
		if site.rang: return {"title": "Handset", "lines": ["The shore knows. A ship is coming."], "actions": []}
		var r: Compartment = site.radio()
		if site.set_broken:
			var ok: bool = player.get("inventory") != null and player.inventory.has_all({"electronics": 2, "glass": 1})
			var l := ["The valves are cracked. Two electronics and a glass envelope would rebuild it"]
			if r and r.pressure() > site.limit(): l.append("Not at this pressure: bring the room under 2.5 bar first")
			return {"title": "Transmitter", "lines": l, "actions": [{"action": "interact", "text": "Rebuild the set", "hold": 2.0}] if ok and r and r.pressure() <= site.limit() else []}
		var c: Device = site.console()
		if c == null or c.powered < 0.5: return {"title": "Handset", "lines": ["No power. The set is dead."], "actions": []}
		if r == null or r.pressure() > site.limit(): return {"title": "Handset", "lines": ["The room is over 2.5 bar. The set will not take it."], "actions": []}
		return {"title": "Handset", "lines": ["The set is warm. Shore frequency is taped to it."], "actions": [{"action": "interact", "text": "Call the surface", "hold": 1.8}]}
	func interact(player: Node, _action: String) -> void:
		if site.set_broken: site.repair_set(player)
		else: site.call_shore()
	func scan_info() -> Dictionary: return {"id": "kestrel_set", "title": "Transmitter", "text": "Long-range set with glass valves. Built for one atmosphere."}
