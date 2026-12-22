extends "res://world/sites/site.gd"
## Haldane: Northline Mining's company town at the foot of the slope, built in 1971. In April 1976 the north well blew gas up
## through the power house floor; the town was closed and left for good that August. Eight buildings of real hull on one grid, a tram tube behind the north row, a dome greenhouse and a
## dry dock with the town tender still in it. KESTREL's crew later stripped it for spares.
## The puzzle: open the south well valve, rebuild the turbine set (bearing, exciter board, windings), weld the street cable where a lamp
## post came down on it, then close each building's breaker. Lights come on building by building, the lab's door actuator opens
## the lab, and two vents blow dormitory A's upper floor dry for a forward base.
## For the story and others:  generator_on() -> bool   lit_count() -> int   is_lit(building) -> bool   base_claimed: bool
##   Events.discovered("haldane_power") the first time the turbine runs, ("haldane_base") when dormitory A is dry and breathable.
const Plan := preload("res://world/sites/city/plan.gd")
const Look := preload("res://world/sites/city/look.gd")
const Rooms := preload("res://world/sites/city/rooms.gd")
const Dock := preload("res://world/sites/city/dock.gd")
const NAME := "Haldane"
const RATED := 8000.0                            ## W the turbine set makes on bore water
const STAGES := ["bearing", "exciter", "windings"]
const NEEDS := {"bearing": {"mechanical_parts": 4}, "exciter": {"electronics": 2}, "windings": {"copper_wire": 6}}
const FAULT := {"bearing": "Main bearing seized: 4 mechanical parts", "exciter": "Exciter board missing: 2 electronics",
	"windings": "Stator windings burnt: 6 copper wire"}
const DO := {"bearing": "Fit a new bearing", "exciter": "Fit an exciter board", "windings": "Rewind the stator"}
const BANK_MIX := [0.022, 0.05, 0.0, 0.928, 0.0] ## the dormitory gas bank: 250 m heliox with a little nitrogen
const BANK_KPA := 18000.0
const BASE := "dorm_a_up"
const SHOW_LIT := 300.0                          ## m: window glow and street lamps draw this far

var ground_floor := 0.0                               ## world y of the ground floor plates, decided by locate()
var bore_open := false                           ## the south well valve: hot water to the turbine set
var fixed := {}                                  ## stage -> true
var out_w := 0.0                                 ## W the turbine set makes now
var made := 0.0                                  ## J made so far
var base_claimed := false
var lab_opened := false
var said := {}                                   ## one-time lines already given
var plans := {}                                  ## bp -> Props.Plans
var turbine: StaticBody3D
var bore_valve: Props.Switch
var _devs := {}                                  ## cache: key -> Device
var _lit := {}                                   ## building id or "street" -> shown lit
var _glow := {}                                  ## building id -> MeshInstance3D of its lit windows
var _posts: Array = []                           ## street lamp Beacons
var _flywheel: Node3D
var _hum: Node
var _bore_lamp: MeshInstance3D
var _stack: Props.Beacon
var _was_running := false
static var _lamp_on: StandardMaterial3D
static var _lamp_off: StandardMaterial3D

func setup() -> void: id = "city"; title = "Haldane"; radius = 50.0; kind = "town"
func structure_name() -> String: return NAME
func always_live() -> bool: return false

func describe() -> String:
	var n := lit_count()
	if n == 0: return "Northline Mining's town, 1971 to 1976. Eight buildings and a tram tube, all dark. A tall stack at the east end."
	return "Northline Mining's town. Power on in %d of %d buildings." % [n, Plan.ORDER.size()]

# ---- where it stands --------------------------------------------------------------------------------------------------
## The flattest stretch of the plain at the slope foot, well clear of the canyon and of the vents, 230 to 290 m down.
## The street runs along the contours; the tube side faces up the slope.
func locate() -> void:
	var best := INF; var at := Vector3.ZERO; var turn := 0.0; var level := 0.0
	for side: float in [-1.0, 1.0]:
		for j in 21:
			var z := 680.0 + j * 15.0
			var cx := float(WorldGen.canyon(z).x)
			for i in 17:
				var x := cx + side * (160.0 + i * 15.0)
				if absf(x) > 980.0: continue
				var h := WorldGen.height(x, z)
				if -h < 234.0 or -h > 284.0: continue
				var ring := rough(x, z, h, 7.0)
				if ring > 3.5: continue
				var gx := WorldGen.height(x + 25.0, z) - WorldGen.height(x - 25.0, z); var gz := WorldGen.height(x, z + 25.0) - WorldGen.height(x, z - 25.0)
				var up := atan2(-gx, -gz) if absf(gx) + absf(gz) > 0.4 else 0.0
				var vent := _vent_penalty(x, z)
				for turn_by: float in [0.0, 0.35, -0.35]:
					var e := footprint(Vector3(x, h, z), up + turn_by)
					var score: float = (e.y - e.x) + ring * 0.5 + absf(-h - 258.0) * 0.03 + vent + absf(turn_by) * 1.5
					if score < best: best = score; at = Vector3(x, h, z); turn = up + turn_by; level = e.y
	if best == INF:                                                         # nothing passed: settle for the plain beside the canyon
		var c := WorldGen.canyon(820.0); at = Vector3(float(c.x) - 240.0, 0.0, 820.0); at.y = WorldGen.height(at.x, at.z)
		level = footprint(at, 0.0).y
	pos = at; yaw = turn; ground_floor = level + 0.45

## Lowest and highest ground (x, y) under every building and the tube, for a town centred at `at` turned by `yw`.
static func footprint(at: Vector3, yw: float) -> Vector2:
	var b := Basis(Vector3.UP, yw); var lo := INF; var hi := -INF
	for r: Rect2 in Plan.footprints():
		for q: Vector2 in [r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end, r.get_center()]:
			var w := at + b * Vector3((q.x - Plan.MIDDLE.x) * Plan.CELL, 0.0, (q.y - Plan.MIDDLE.y) * Plan.CELL)
			var h := WorldGen.height(w.x, w.z); lo = minf(lo, h); hi = maxf(hi, h)
	return Vector2(lo, hi)

static func _vent_penalty(x: float, z: float) -> float:
	var p := 0.0
	for v: Vector3 in WorldGen.vents():
		var d := Vector2(v.x - x, v.z - z).length()
		if d < 90.0: p += (90.0 - d) * 0.3
	return p

func _site_xf() -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), pos)
## Structure grid in the site's frame: the plan's middle on the site origin, the ground floor at ground_floor.
func _grid() -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(-Plan.MIDDLE.x * Plan.CELL, ground_floor - pos.y, -Plan.MIDDLE.y * Plan.CELL))
## Structure-local to this site's frame.
func _sl(local: Transform3D) -> Transform3D: return _grid() * local
func grid_to_world(p: Vector3) -> Vector3: return _site_xf() * (_grid() * p)
## Ground height under a structure-local point, as a structure-local y (0 is the ground floor plate).
func gy(x: float, z: float) -> float:
	var w := grid_to_world(Vector3(x, 0.0, z))
	return WorldGen.height(w.x, w.z) - ground_floor

# ---- the rooms -------------------------------------------------------------------------------------------------------
func room(cell: Vector3i) -> Compartment: return structure.cell_comp.get(cell) if structure else null
func base_room() -> Compartment: return room(Plan.TRAPPED[BASE].lo)
func trapped(tid: String) -> Compartment: return room(Plan.TRAPPED[tid].lo)
func face(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
func lab_door() -> Vector4i: return face(Plan.B.lab.front[0], Plan.B.lab.front[1])
func hatch(tid: String) -> Vector4i: return face(Plan.TRAPPED[tid].hatch, Vector3i.DOWN)

func make_structure() -> void:
	structure = Sim.add_structure("base", NAME, _site_xf() * _grid())
	var s := structure
	for bid: String in Plan.B:
		var b: Dictionary = Plan.B[bid]; var lo: Vector3i = b.lo; var hi: Vector3i = b.hi
		if bid == "power": shell(s, Plan.building_cells(bid), "hull"); continue            # one tall turbine hall
		for y in range(lo.y, hi.y + 1): shell(s, Plan.cells(Vector3i(lo.x, y, lo.z), Vector3i(hi.x, y, hi.z)), "hull")
	shell(s, Plan.tube_cells(), "hull")
	for c: Vector3i in Plan.tube_cells():                                                # the roof came down over the gap
		if not Plan.in_gap(c): continue
		for d: Vector3i in [Vector3i.UP, Vector3i(0, 0, 1), Vector3i(0, 0, -1)]: s.remove_panel(face(c, d))
	for bid: String in Plan.B:
		var b: Dictionary = Plan.B[bid]
		s.set_panel(face(b.front[0], b.front[1]), "door")
		if b.has("back"): s.set_panel(face(b.back[0], b.back[1]), "door")
		for k: Vector4i in windows(bid): s.set_panel(k, "window")
	s.set_panel(face(Plan.B.workshop.front[0] + Vector3i(1, 0, 0), Vector3i(0, 0, 1)), "frame")      # the roller door is gone
	for tid: String in Plan.TRAPPED:
		var h := s.set_panel(hatch(tid), "hatch"); h.open = true
	for c: Vector3i in Plan.DA_BULKHEAD: s.set_panel(face(c, Vector3i.RIGHT), "hull")
	_wear(s)
	s.rebuild_compartments()
	for c in s.compartments:
		var top := s.to_world(Vector3(0, (c.y_min + c.layers.size()) * Defs.CELL, 0) + Structure.cell_center(c.cells[0]) * Vector3(1, 0, 1))
		flood(c, Ocean.pressure(top.y), Ocean.temperature(top.y))
		c.name = _room_name(c)
	for tid: String in Plan.TRAPPED: _trap(tid)
	_machines(s)
	s.rebuild_nets()

## Faces that are windows: the street side of every floor, a few on the ends.
func windows(bid: String) -> Array[Vector4i]:
	var b: Dictionary = Plan.B[bid]; var lo: Vector3i = b.lo; var hi: Vector3i = b.hi; var out: Array[Vector4i] = []
	var d: Vector3i = b.front[1]; var row := hi.z if d.z > 0 else lo.z
	var busy: Array[Vector3i] = [b.front[0], b.breaker[0], Vector3i(10, 0, 8)]      # the last one carries the lab's door actuator
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector3i(x, y, row)
			if y == 0 and busy.has(c): continue
			if bid == "power" and y == 0: continue                              # the turbine hall has a blank wall at the bottom
			if bid == "workshop" and x == lo.x + 2: continue                    # the roller-door bay
			out.append(face(c, d))
		if bid in ["mess", "lab", "admin"]:
			for x: int in [lo.x, hi.x]: out.append(face(Vector3i(x, y, int((lo.z + hi.z) * 0.5)), Vector3i(-1 if x == lo.x else 1, 0, 0)))
	return out

## Fifty years of nobody: doors rusted out of their frames or torn, a roof plate gone, cracks.
func _wear(s: Structure) -> void:
	for bid: String in ["power", "dorm_b", "admin", "dock"]: s.set_panel(face(Plan.B[bid].front[0], Plan.B[bid].front[1]), "frame")
	var torn := func(k: Vector4i) -> void:
		var p: Panel3 = s.panels.get(k)
		if p: p.hp = 0.0; p.ruptured = true
	s.remove_panel(face(Plan.B.dorm_a.front[0], Plan.B.dorm_a.front[1]))                            # dormitory A: the door is gone
	torn.call(face(Plan.DA_WINDOW[0], Plan.DA_WINDOW[1]))                                            # and the window that lets its gas out
	torn.call(face(Vector3i(27, 1, 1), Vector3i.UP))                                               # a roof plate of the turbine hall
	torn.call(face(Vector3i(26, 0, 4), Vector3i.DOWN))                                             # where the north well came up
	torn.call(face(Vector3i(18, 0, 3), Vector3i.LEFT))                                             # the workshop's west wall
	var lab: Panel3 = s.panels.get(lab_door())
	if lab: lab.locked = true
	for k: Vector4i in [face(Vector3i(12, 0, 9), Vector3i.RIGHT), face(Vector3i(15, 0, 2), Vector3i.RIGHT)]:
		var p: Panel3 = s.panels.get(k)
		if p: p.hp = 0.48                                                                          # cracked: weepers, nothing more
	fix_locks()

## Lock reasons are not saved with the plates: they are put back after every load.
func fix_locks() -> void:
	if structure == null: return
	var lab: Panel3 = structure.panels.get(lab_door())
	if lab and lab.locked: lab.set_meta("lock_reason", "Held shut by its door actuator. No power")

func _room_name(c: Compartment) -> String:
	var cell := c.cells[0]
	for tid: String in Plan.TRAPPED:
		if c.cells.has(Plan.TRAPPED[tid].lo): return Plan.TRAPPED[tid].name
	var bid := Plan.owner_of(cell)
	if bid == "" or bid == "tube": return "Tram tube"
	var b: Dictionary = Plan.B[bid]
	if (b.hi as Vector3i).y == 0 or bid == "power": return String(b.name)
	return "%s, %s floor" % [b.name, "upper" if cell.y > 0 else "ground"]

## Gas trapped under a ceiling since 1976, at the sea's pressure where it meets the water.
func _trap(tid: String) -> void:
	var t: Dictionary = Plan.TRAPPED[tid]; var c := trapped(tid)
	if c == null: return
	var floor_l := float(c.y_min) * Defs.CELL; var area := 0.0
	for n in c.layers: area = maxf(area, n * Defs.FACE_AREA)
	c.water = minf(float(t.water) * float(c.layers[0]) * Defs.FACE_AREA, c.volume * 0.9)
	var line := structure.to_world(Structure.cell_center(c.cells[0]) * Vector3(1, 0, 1) + Vector3(0, floor_l + float(t.water), 0))
	var gas := Ocean.pressure(line.y) - Defs.VAPOUR
	var pp: Array = (t.pp as Array).duplicate()
	var rest := gas
	for i in 5: if float(pp[i]) >= 0.0: rest -= float(pp[i])
	for i in 5: if float(pp[i]) < 0.0: pp[i] = maxf(0.0, rest)
	c.temp = Ocean.temperature(line.y); c.p_full = Ocean.pressure(line.y)
	c.mix = GasMix.at_pressure(parts(pp), gas, c.volume - c.water, c.temp)
	c.name = t.name

# ---- machines -------------------------------------------------------------------------------------------------------
## Breakers on each building's street wall, lamps inside and over each door, the plant battery in the turbine hall, the lab's
## door actuator, the dormitory gas bank and its vents. Lines: the plant battery to the street breaker, the street cable west
## along the street, one tee to each breaker, and each building's own circuit.
func _machines(s: Structure) -> void:
	var down := Vector3i.DOWN; var up := Vector3i.UP
	var bank := mount(s, "battery_bank", face(Vector3i(24, 0, 1), down), 1, 0.0, 0.82)
	if bank: bank.label = "Plant battery"
	var breakers := {}
	for bid: String in Plan.ORDER:
		var e: Array = Plan.B[bid].breaker; var d: Vector3i = e[1]
		var br := mount(s, "breaker", face(e[0], d), 1 if d.x + d.y + d.z > 0 else -1, float(e[2]), 0.05)
		if br == null: continue
		br.label = "Breaker, street lights" if bid == "power" else "Breaker, %s" % String(Plan.B[bid].name).to_lower()
		br.on = false; breakers[bid] = br
	# lamps: [building, cell, kind]
	var lamps := {"power": [Vector3i(25, 1, 2), Vector3i(26, 1, 3)], "dorm_b": [Vector3i(2, 0, 1)], "dorm_a": [Vector3i(8, 1, 1)],
		"mess": [Vector3i(13, 0, 2)], "workshop": [Vector3i(19, 0, 2)], "admin": [Vector3i(3, 0, 9)], "lab": [Vector3i(11, 0, 9)], "dock": [Vector3i(23, 0, 11)]}
	for bid: String in Plan.ORDER:
		var feed: Device = bank if bid == "power" else breakers.get(bid)
		var port := 0 if bid == "power" else 1
		for c: Vector3i in lamps.get(bid, []):
			link(s, "power", feed, port, mount(s, "light_ceiling", face(c, up), -1, 0.0, 0.0), 0)
	# the tube and the town sign hang off the street breaker
	var street: Device = breakers.get("power")
	for x: int in [3, 22]:
		link(s, "power", street, 1, mount(s, "light_wall", face(Vector3i(x, 0, 0), Vector3i(0, 0, -1)), 1, 0.0, 0.55), 0)
	var fl_at := Vector3(-3.2 * Defs.CELL, 0.0, 6.6 * Defs.CELL); fl_at.y = gy(fl_at.x, fl_at.z)
	if not Registry.device("light_flood").is_empty():
		var fl := s.add_device("light_flood", Transform3D(Basis(Vector3.UP, deg_to_rad(-120.0)), fl_at))
		link(s, "power", street, 1, fl, 0)
	link(s, "power", bank, 0, street, 0, 1)
	_street_cable(s, breakers)
	# the lab door
	var act := mount(s, "door_actuator", face(Vector3i(10, 0, 8), Vector3i(0, 0, -1)), 1, 0.82, 0.05)
	if act: act.label = "Lab door actuator"; link(s, "power", breakers.get("lab"), 1, act, 0)
	_dormitory(s, breakers.get("dorm_a"))

## The street cable: from the street breaker in front of the power house down to the seabed, west along the middle of the street.
## It is two runs joined at the workshop: the western one lies crushed under a fallen lamp post and must be welded.
func _street_cable(s: Structure, breakers: Dictionary) -> void:
	var street: Device = breakers.get("power")
	if street == null: return
	var zc := 6.0 * Defs.CELL
	var lie := func(x: float, z: float) -> Vector3: return Vector3(x, gy(x, z) + 0.05, z)
	var start := s.port_local(street, 0)
	var east := PackedVector3Array([start, Vector3(start.x, gy(start.x, start.z + 0.25) + 0.05, start.z + 0.25)])
	var joint_x := 18.4 * Defs.CELL
	var x := start.x
	while x > joint_x + 2.6: east.append(lie.call(x, zc)); x -= 2.5
	east.append(lie.call(joint_x, zc))
	var e_line := _run(s, east, {"dev": street.uid, "port": 0}, {}, 1)
	var west := PackedVector3Array([lie.call(joint_x, zc), lie.call(17.8 * Defs.CELL, zc)])
	west.append(lie.call(15.0 * Defs.CELL, zc))                                 # the long leg under the lamp post: the burnt gap shows here
	x = 14.0 * Defs.CELL
	while x > 0.4 * Defs.CELL: west.append(lie.call(x, zc)); x -= 2.5
	var w_line := _run(s, west, {"line": e_line.uid}, {}, 1)
	w_line.broken = true
	for bid: String in Plan.ORDER:
		var br: Device = breakers.get(bid)
		if br == null or bid == "power": continue
		var p := s.port_local(br, 0); var bx := clampf(p.x, 0.5 * Defs.CELL, start.x - 1.0)
		var tee := PackedVector3Array([p, Vector3(p.x, gy(p.x, p.z) + 0.05, p.z + signf(zc - p.z) * 0.2), lie.call(bx, zc)])
		_run(s, tee, {"dev": br.uid, "port": 0}, {"line": (e_line if bx >= joint_x else w_line).uid}, 0)

func _run(s: Structure, pts: PackedVector3Array, a: Dictionary, b: Dictionary, tier: int) -> Line:
	return s.add_line("power", tier, a, b, pts)

## Dormitory A's upper floor, east of the bulkhead: the forward base. Bunks, a locker of KESTREL stores, a lime scrubber, an air
## monitor, a floor pump, and two vents fed from a heliox bank in the alley outside through a regulator.
func _dormitory(s: Structure, br: Device) -> void:
	var down := Vector3i.DOWN; var east := Vector3i.RIGHT
	for c: Vector3i in [Vector3i(8, 1, 2), Vector3i(9, 1, 2)]: mount(s, "bed", face(c, down), 1, 0.0, -0.1)
	var locker := mount(s, "locker", face(Vector3i(8, 1, 1), down), 1, 0.0, 0.9)
	var scrub := mount(s, "scrubber_lime", face(Plan.DA_BULKHEAD[0], east), 1, 0.0, 0.76)
	var mon := mount(s, "wall_monitor", face(Vector3i(9, 1, 1), Vector3i(0, 0, -1)), 1, 0.0, 0.95)
	var pump := mount(s, "bilge_pump", face(Vector3i(8, 1, 1), down), 1, -0.6, -0.6)
	var reg := mount(s, "gas_regulator", face(Vector3i(9, 1, 2), east), -1, -0.55, 0.1)
	var vents: Array[Device] = [mount(s, "room_vent", face(Vector3i(9, 1, 1), east), -1, 0.0, 0.9), mount(s, "room_vent", face(Vector3i(9, 1, 2), east), -1, 0.45, 0.9)]
	var tz := 2.0 * Defs.CELL; var tx := 11.0 * Defs.CELL
	var tank: Device = null
	if not Registry.device("tank_gas_large").is_empty(): tank = s.add_device("tank_gas_large", Transform3D(Basis(Vector3.UP, PI), Vector3(tx, gy(tx, tz), tz)))
	for d: Device in [scrub, mon, pump] + vents: link(s, "power", br, 1, d, 0)
	link(s, "gas", tank, 0, reg, 0, 1)
	for v: Device in vents: link(s, "gas", reg, 1, v, 1)
	s.rebuild_nets()
	var sea_floor := Ocean.pressure(s.to_world(Vector3(0, Defs.CELL, 0)).y)
	var cold := Ocean.temperature(s.to_world(Vector3.ZERO).y)
	if tank:
		tank.label = "Heliox bank"
		if tank.net(0): tank.net(0).mix = GasMix.at_pressure(BANK_MIX, BANK_KPA, tank.net(0).volume, cold)
	if reg:
		reg.label = "Bank regulator"; reg.set_control("target", sea_floor + 400.0)
		if reg.net(1): reg.net(1).mix = GasMix.at_pressure(BANK_MIX, sea_floor + 400.0, reg.net(1).volume, cold)
	for v: Device in vents:
		if v == null: continue
		v.label = "Room vent"; v.set_control("mode", "Fill room"); v.set_control("target", floorf(fill_target()))
	if scrub and scrub.inventory(): scrub.inventory().add("soda_lime", 2)
	if pump: pump.on = false; pump.label = "Floor pump"
	if mon: mon.label = "Air monitor"
	if locker and locker.inventory():
		for it: Array in [["soda_lime", 3], ["ration", 3], ["water_bottle", 3], ["medkit", 1], ["electronics", 1], ["o2_ampoule", 1]]:
			locker.inventory().add(it[0], it[1])

## Room pressure the vents fill dormitory A to: just short of the sea at its floor, so water ends at the floor and no gas
## bubbles away under the open hatch.
func fill_target() -> float:
	if structure == null: return 0.0
	return Ocean.pressure(structure.to_world(Vector3(0, Defs.CELL, 0)).y) + Defs.VAPOUR - 0.6

func adopt(s: Structure) -> void:
	structure = s; fix_locks(); _devs.clear()

func owns_structure(_s: Structure) -> bool: return false

## A machine of this kind with this label (labels are saved), or in these cells.
func dev(def_id: String, label_: String = "", cells: Array = []) -> Device:
	if structure == null: return null
	var key := def_id + "|" + label_ + "|" + str(cells)
	var d: Device = _devs.get(key)
	if d and d.structure == structure and structure.devices.has(d.uid): return d
	for x: Device in structure.devices.values():
		if x.def_id != def_id: continue
		if label_ != "" and x.label != label_: continue
		if not cells.is_empty() and not cells.has(x.cell): continue
		_devs[key] = x; return x
	return null
func bank() -> Device: return dev("battery_bank", "Plant battery")
func breaker(bid: String) -> Device:
	return dev("breaker", "Breaker, street lights" if bid == "power" else "Breaker, %s" % String(Plan.B[bid].name).to_lower())
## A lamp that says whether a building has power: its first ceiling lamp, the street's first tube lamp.
func ref_lamp(bid: String) -> Device:
	if bid == "street": return dev("light_wall", "", [Vector3i(3, 0, 0)])
	var cells: Array = Plan.building_cells(bid)
	return dev("light_ceiling", "", cells)
func is_lit(bid: String) -> bool:
	var l := ref_lamp(bid)
	return l != null and l.active
func lit_count() -> int:
	var n := 0
	for bid: String in Plan.ORDER: if is_lit(bid): n += 1
	return n
func generator_on() -> bool: return bore_open and repaired() and out_w > 200.0
func repaired() -> bool:
	for st: String in STAGES: if not fixed.get(st, false): return false
	return true
func street_cable() -> Line:
	if structure == null: return null
	for l: Line in structure.lines.values(): if l.type == "power" and l.a.has("line") and l.points.size() > 6: return l
	return null

# ---- power -------------------------------------------------------------------------------------------------------------
## The turbine set charges the plant battery whenever the bore runs and the set is whole.
func _feed(dt: float) -> void:
	var want := RATED * (0.97 + 0.03 * sin(Sim.time * 0.23)) if bore_open and repaired() else 0.0
	out_w = lerpf(out_w, want, 1.0 - exp(-dt / 5.0))
	if want <= 0.0 and out_w < 5.0: out_w = 0.0
	var b := bank()
	if b == null or out_w <= 0.0: return
	var cap := b.battery_capacity()
	var room_left := maxf(0.0, cap - float(b.state.charge))
	var j := minf(out_w * dt, room_left)
	b.state.charge = float(b.state.charge) + j; made += j

func set_bore(open: bool, by_hand := false) -> void:
	bore_open = open
	if bore_valve: bore_valve.is_on = open
	_show_bore()
	if not by_hand: return
	found_by_hand(); Sfx.play("valve", global_transform * bore_valve.position if bore_valve else global_position)
	if open and not repaired(): _say("bore_dry", "Hot water runs to the power house. The turbine set will not turn until it is mended.", "info")
	elif open: _say("bore_run", "Hot water reaches the turbine set. It starts to turn.", "good")

## The player fits the next part they have the stock for.
func mend(player: Node) -> bool:
	var inv: Inventory = player.get("inventory") if player else null
	for st: String in STAGES:
		if fixed.get(st, false): continue
		if inv == null or not inv.has_all(NEEDS[st]): continue
		inv.pay(NEEDS[st]); fixed[st] = true; Sfx.play("build", turbine.global_position if turbine else global_position); found_by_hand()
		if repaired(): _say("mended", "The turbine set is whole again.%s" % ("" if bore_open else " Open the well valve outside to drive it."), "good")
		return true
	return false
func next_stage() -> String:
	for st: String in STAGES: if not fixed.get(st, false): return st
	return ""

# ---- the look ---------------------------------------------------------------------------------------------------------
func build() -> void:
	if structure == null: return
	if not Sim.stepped.is_connected(_feed): Sim.stepped.connect(_feed)
	if _lamp_on == null: _lamp_on = Mats.glow(Color(0.2, 1.0, 0.35), 2.6); _lamp_off = Mats.glow(Color(1.0, 0.2, 0.06), 1.6)
	Look.build(self)
	Rooms.build(self)
	_interactive()
	_show_bore()
	_show_power(true)

## Things to use: the bore valve, the turbine set, the plan chests, lockers and desks, notes, scrap.
func _interactive() -> void:
	# the valve on the south well's head, east of the power house
	var well := Vector3(31.0 * Defs.CELL, 0.0, 2.6 * Defs.CELL); well.y = gy(well.x, well.z)
	var wk := MeshKit.new()
	DevKit.wheel(wk, 0.3, Vector3.ZERO, Vector3(-90, 0, 0), "paint_red", 6, 0.06)
	bore_valve = Props.Switch.new(); bore_valve.name = "bore_valve"; bore_valve.title = "South well valve"
	bore_valve.on_text = "Open the well valve"; bore_valve.off_text = "Shut the well valve"; bore_valve.hold = 1.6
	bore_valve.collision_layer = Defs.L_DEVICE; bore_valve.collision_mask = 0
	var wm := MeshInstance3D.new(); wm.mesh = wk.mesh(); wm.name = "wheel"; bore_valve.add_child(wm)
	var sh := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.4; sh.shape = sp; bore_valve.add_child(sh)
	bore_valve.transform = _sl(Transform3D(Basis.IDENTITY, well + Vector3(-0.62, 2.0, 0.0)))
	bore_valve.lines = func() -> Array:
		return ["Hot water to the power house" if bore_open else "Shut. The pipe to the power house is cold", "About 140 °C at the head"]
	bore_valve.changed = func(on: bool) -> void: set_bore(on, true)
	add_child(bore_valve)
	var lk := MeshKit.new(); lk.cyl(0.06, 0.1, Vector3.ZERO, "glass", Vector3.ZERO, 10, 0.005)
	_bore_lamp = MeshInstance3D.new(); _bore_lamp.mesh = lk.mesh(); _bore_lamp.transform = _sl(Transform3D(Basis.IDENTITY, well + Vector3(0.0, 2.1, 0.0))); add_child(_bore_lamp)
	# the turbine set in the middle of the hall
	turbine = Turbine.new(); turbine.site = self; turbine.name = "turbine_set"
	turbine.collision_layer = Defs.L_DEVICE; turbine.collision_mask = 0
	var hall := Vector3(25.5 * Defs.CELL + Defs.CELL * 0.5, 0.07, 3.0 * Defs.CELL)
	turbine.transform = _sl(Transform3D(Basis.IDENTITY, hall))
	var parts_: Array = Rooms.turbine_meshes()
	var body := MeshInstance3D.new(); body.mesh = parts_[0]; body.visibility_range_end = 90.0; turbine.add_child(body)
	_flywheel = MeshInstance3D.new(); (_flywheel as MeshInstance3D).mesh = parts_[1]; _flywheel.position = Vector3(1.95, 1.15, 0.0)
	(_flywheel as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF          # it turns: a caster would redraw every shadow in the hall each frame
	(_flywheel as MeshInstance3D).visibility_range_end = 60.0; turbine.add_child(_flywheel)
	for b: Array in Rooms.TURBINE_BOXES:
		var c := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = b[0]; c.shape = bs; c.position = b[1]; turbine.add_child(c)
	add_child(turbine)
	# drawings, stores, papers and scrap: small things, drawn only near and without shadows
	Rooms.props(self)
	Dock.props(self)
	for n: Node in loot.values() + scrap.values() + plans.values() + find_children("log_*", "StaticBody3D", false, false):
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).visibility_range_end = 40.0; (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _show_bore() -> void:
	if _bore_lamp: _bore_lamp.material_override = _lamp_on if bore_open else _lamp_off
	var w: Node3D = bore_valve.get_node_or_null("wheel") if bore_valve else null
	if w: w.rotation = Vector3(0, deg_to_rad(150.0 if bore_open else 0.0), 0)

## Shows which buildings have power: window glow, the street lamps, the turbine turning. Called every half second near the town.
func _show_power(force := false) -> void:
	for bid: String in Plan.ORDER + ["street"]:
		var on := is_lit("power") if bid == "power" else is_lit(bid)
		if not force and _lit.get(bid, false) == on: continue
		_lit[bid] = on
		if _glow.has(bid): (_glow[bid] as Node3D).visible = on
		if bid == "street":
			for b: Props.Beacon in _posts: b.set_on(on)
	var run := generator_on()
	if run != _was_running or force:
		_was_running = run
		if run and _hum == null and is_inside_tree(): _hum = Sfx.attach_loop("hum_turbine", turbine)
		elif not run and _hum: _hum.queue_free(); _hum = null

func _process(dt: float) -> void:
	if _flywheel and out_w > 1.0: _flywheel.rotate_object_local(Vector3.RIGHT, dt * out_w / RATED * 9.0)

func _exit_tree() -> void:
	if Sim.stepped.is_connected(_feed): Sim.stepped.disconnect(_feed)

# ---- every half second near the town -------------------------------------------------------------------------------
func live(_dt: float) -> void:
	if structure == null: return
	var p := Game.player as Node3D
	var d := p.global_position.distance_to(pos) if p and is_instance_valid(p) else INF
	if d < 320.0 and sites and sites.has_method("hear") and not found: sites.hear(id)
	if d < 230.0 and not said.has("seen") and lit_count() > 0: _say("seen", "Lights on the plain below: a whole street of them.", "info")
	_show_power()
	if generator_on() and not said.has("power"):
		_say("power", "The turbine set runs. Each building has its own breaker beside its door.", "good"); Events.discovered.emit("haldane_power")
	_doors()
	_dead_breakers()
	_base()

## With power the lab's actuator wakes, lets go of the door and opens it once.
func _doors() -> void:
	var act := dev("door_actuator", "Lab door actuator")
	var p: Panel3 = structure.panels.get(lab_door())
	if act == null or p == null: return
	if p.locked and act.powered > 0.3 and act.on:
		p.locked = false; structure.panel_changed.emit(lab_door())
		if not lab_opened:
			lab_opened = true; act.state.want = 1
			_say("lab", "A motor whines in the materials lab. Its door is opening.", "info")

## A closed breaker with nothing on its input: say why once.
func _dead_breakers() -> void:
	if said.has("cable") or not generator_on(): return
	for bid: String in Plan.ORDER:
		var br := breaker(bid)
		if br and br.on and br.net(0) and br.net(0).supply + br.net(0).stored <= 1.0:
			_say("cable", "That breaker is closed but nothing reaches it. The street cable from the power house is cut somewhere.", "warn"); return

## Dormitory A's upper floor dry and breathable: a place to sleep at 250 m.
func _base() -> void:
	if base_claimed: return
	var r := base_room()
	if r == null or r.flooded(): return
	var area := float(r.layers[0]) * Defs.FACE_AREA
	if r.water < area * 0.08 and r.partial(Defs.Gas.O2) >= 16.0 and r.partial(Defs.Gas.O2) <= 60.0 and r.partial(Defs.Gas.CO2) < 1.0:
		base_claimed = true; Events.discovered.emit("haldane_base")
		_say("base", "Dormitory A's upper floor is dry and the air will keep you. Shut its floor hatch, then run the floor pump for the last of the water.", "good")

func _say(key: String, text: String, kind_: String) -> void:
	if said.has(key): return
	said[key] = true
	if Game.ui and Game.ui.has_method("toast"): Game.ui.toast(text, kind_)
	else: Events.toast.emit(text, kind_)

# ---- saving ----------------------------------------------------------------------------------------------------------
func save_extra() -> Dictionary:
	var t := {}
	for bp: String in plans: if (plans[bp] as Props.Plans).taken: t[bp] = true
	return {"bore": bore_open, "fixed": fixed.duplicate(), "out": out_w, "made": made, "base": base_claimed, "lab": lab_opened, "said": said.duplicate(), "plans": t}
func load_extra(d: Dictionary) -> void:
	fixed = (d.get("fixed", {}) as Dictionary).duplicate(); out_w = float(d.get("out", 0.0)); made = float(d.get("made", 0.0))
	base_claimed = bool(d.get("base", false)); lab_opened = bool(d.get("lab", false)); said = (d.get("said", {}) as Dictionary).duplicate()
	var t: Dictionary = d.get("plans", {})
	for bp: String in plans: (plans[bp] as Props.Plans).set_taken(t.has(bp))
	set_bore(bool(d.get("bore", false)))
	fix_locks(); _devs.clear(); _show_power(true)

## The turbine set: a horizontal turbine on a bedplate, its generator and flywheel. Tells what it needs, takes the parts.
class Turbine extends StaticBody3D:
	var site: Node
	func interact_info(player: Node) -> Dictionary:
		var lines: Array = []
		var st: String = site.next_stage()
		if st != "":
			for s: String in STAGES: if not site.fixed.get(s, false): lines.append(FAULT[s])
			var inv: Inventory = player.get("inventory") if player else null
			if inv and inv.has_all(NEEDS[st]): return {"title": "Turbine set", "lines": lines, "actions": [{"action": "interact", "text": DO[st], "hold": 2.4}]}
			for s: String in STAGES:
				if not site.fixed.get(s, false) and inv and inv.has_all(NEEDS[s]):
					return {"title": "Turbine set", "lines": lines, "actions": [{"action": "interact", "text": DO[s], "hold": 2.4}]}
			return {"title": "Turbine set", "lines": lines, "actions": []}
		if not site.bore_open: return {"title": "Turbine set", "lines": ["Whole again", "No hot water. The well valve outside is shut"], "actions": []}
		var b: Device = site.bank()
		lines.append("Making %s" % Fmt.watts(site.out_w))
		if b: lines.append("Plant battery %d%%" % roundi(float(b.state.charge) / maxf(b.battery_capacity(), 1.0) * 100.0))
		return {"title": "Turbine set", "lines": lines, "actions": []}
	func interact(player: Node, _action: String) -> void: site.mend(player)
	func scan_info() -> Dictionary:
		return {"id": "haldane_turbine", "title": "Turbine set", "text": "Hot well water drives a small turbine and a 10 kW generator. Northline, 1971."}
