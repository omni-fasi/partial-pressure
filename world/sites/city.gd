extends "res://world/sites/site.gd"
## Haldane: Northline Mining's town for divers at the foot of the slope, built in 1971. In April 1976 the north well blew gas up
## through the power house floor; the town was closed and left for good that August, and the sea has had it since. Eight modules of
## real hull on legs, a tram tube, a broken greenhouse and a dry dock with the town tender rusting in it. Nobody ever walked or drove
## out here: divers moved along hand lines. KESTREL's crew later stripped it for spares.
## Every world has its own town: city/plan.gd lays it out from the seed and the ground (layout, height, damage, lamps), city/ground.gd
## drifts silt against it, look, yard, dock, growth, rooms and lamps build what is seen. Nothing of the layout is saved.
## The puzzle: open the south well valve, rebuild the turbine set (bearing, exciter board, windings), weld the main cable where a
## mast came down on it, then close each building's breaker. Lamps come on building by building, the lab's door actuator opens the
## lab, and two vents blow dormitory A's upper floor dry for a forward base.
## For the story and others:  generator_on() -> bool   lit_count() -> int   is_lit(building) -> bool   base_claimed: bool
##   Events.discovered("haldane_power") the first time the turbine runs, ("haldane_base") when dormitory A is dry and breathable.
const Plan := preload("res://world/sites/city/plan.gd")
const Look := preload("res://world/sites/city/look.gd")
const Rooms := preload("res://world/sites/city/rooms.gd")
const Dock := preload("res://world/sites/city/dock.gd")
const Ground := preload("res://world/sites/city/ground.gd")
const Kit := preload("res://world/sites/city/kit.gd")
const Lamps := preload("res://world/sites/city/lamps.gd")
const Slim := preload("res://world/sites/city/slim.gd")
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

var plan: Plan                                    ## this world's town, made by locate()
var land: Ground                                 ## the seabed under it with its silt, made when first asked for
var flow_world := Vector3.RIGHT                  ## where the current runs to
var perches: Array = []                          ## [place, up] in the town's frame: loose things for growth to sit on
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
var _panes: MeshInstance3D                       ## every window of the town
var _panes_dirty := false
var _power := PackedVector4Array()               ## per building: rgb of its light, a how much of it there is
var _since := PackedFloat32Array()               ## per building: s since its power came
var _worn: Array = []                            ## room lamps that no longer burn right: [LampVisual, how much is left, mode]
var _swing: Node3D                               ## the lamp hanging from its cable
var _alarm: SpotLight3D                          ## a warning lamp still turning in an empty room
var _drill: Node3D                               ## the machine that starts when nobody asked
var _drill_hum: Node
var _next_run := 40.0
var _posts: Array = []                           ## Lamps.Worn: the outside lamps that still work
var _flywheel: Node3D
var _hum: Node
var _bore_lamp: MeshInstance3D
var _stack: Props.Beacon
var _was_running := false
var _slim_for: Object                            ## the structure view already made cheap to draw
var _sky: Array = []                             ## MeshInstance3D: light hanging in the water over the town, seen from far off
var _sky_v := 0.0
var _mist: MultiMeshInstance3D                   ## murk between the buildings, seen from the slope
static var _lamp_on: StandardMaterial3D
static var _lamp_off: StandardMaterial3D

func setup() -> void: id = "city"; title = "Haldane"; radius = 50.0; kind = "town"
func structure_name() -> String: return NAME
func always_live() -> bool: return false

func describe() -> String:
	var n := lit_count()
	if n == 0: return "Northline Mining's town, 1971 to 1976. Eight modules and a tram tube, all dark. A leaning stack by the power house."
	return "Northline Mining's town. Power on in %d of %d buildings." % [n, Plan.ORDER.size()]

# ---- where it stands --------------------------------------------------------------------------------------------------
## The flattest stretch of the plain at the slope foot, well clear of the canyon and of the vents, 230 to 290 m down.
## The long side runs along the contours; the tube side faces up the slope. The plan then fits each module to the ground.
func locate() -> void:
	var best := INF; var at := Vector3.ZERO; var turn := 0.0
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
				var least: float = ring * 0.5 + absf(-h - 258.0) * 0.03 + vent
				for turn_by: float in [0.0, 0.35, -0.35]:
					if least + absf(turn_by) * 1.5 >= best: continue              # cannot win even on a billiard table
					var e := footprint(Vector3(x, h, z), up + turn_by)
					var score: float = (e.y - e.x) + least + absf(turn_by) * 1.5
					if score < best: best = score; at = Vector3(x, h, z); turn = up + turn_by
	if best == INF:                                                         # nothing passed: settle for the plain beside the canyon
		var c := WorldGen.canyon(820.0); at = Vector3(float(c.x) - 240.0, 0.0, 820.0); at.y = WorldGen.height(at.x, at.z)
	pos = at; yaw = turn
	var vent := INF; var towards := Vector3.ZERO                            # the power house stands on the side of the nearest vent: its glow is behind the stack
	for v: Vector3 in WorldGen.vents(): var d := Vector2(v.x - at.x, v.z - at.z).length(); if d < vent: vent = d; towards = v - at
	if vent < INF and (Basis(Vector3.UP, turn).inverse() * towards).x < 0.0:
		var e := footprint(at, turn + PI)
		if e.y - e.x < 6.0: yaw = wrapf(turn + PI, -PI, PI)
	lay_out()

## Plans the town for the ground it stands on.
func lay_out() -> void:
	flow_world = Ocean.current(pos, 175.0) * Vector3(1, 0, 1); flow_world = flow_world.normalized() if flow_world.length() > 0.01 else Vector3.RIGHT
	var b := Basis(Vector3.UP, yaw); var f := b.inverse() * flow_world
	var h := func(x: float, z: float) -> float: var w := pos + b * Vector3(x - Plan.MIDDLE.x * Plan.CELL, 0.0, z - Plan.MIDDLE.y * Plan.CELL); return WorldGen.height(w.x, w.z)
	plan = Plan.make(Game.seed_, h, Vector2(f.x, f.z).normalized()); ground_floor = plan.floor_y; land = null
## The seabed with its drifts. Built on first use: finding the place does not need it.
func seabed() -> Ground:
	if land == null: land = Ground.new(plan, gy)
	return land
## 0..1: how much of the glow behind the town (seen past its west, middle or east part) comes from a vent.
func vent_heat(i: int) -> float:
	var near := INF; var at := grid_to_world(Vector3([10.0, 38.0, 68.0][i], 0, 14.0))
	for v: Vector3 in WorldGen.vents(): near = minf(near, Vector2(v.x - at.x, v.z - at.z).length())
	return clampf(1.0 - (near - 60.0) / 200.0, 0.0, 1.0)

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
func base_room() -> Compartment: return room(plan.trapped[BASE].lo)
func trapped(tid: String) -> Compartment: return room(plan.trapped[tid].lo)
func face(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
func lab_door() -> Vector4i: return face(plan.b.lab.front[0], plan.b.lab.front[1])
func hatch(tid: String) -> Vector4i: return face(plan.trapped[tid].hatch, Vector3i.DOWN)

func make_structure() -> void:
	structure = Sim.add_structure("base", NAME, _site_xf() * _grid())
	var s := structure
	for bid: String in Plan.ORDER:
		var b: Dictionary = plan.b[bid]; var lo: Vector3i = b.lo; var hi: Vector3i = b.hi
		if bid == "power": shell(s, plan.building_cells(bid), "hull"); continue            # one tall turbine hall
		for y in range(lo.y, hi.y + 1): shell(s, Plan.cells(Vector3i(lo.x, y, lo.z), Vector3i(hi.x, y, hi.z)), "hull")
	shell(s, Plan.tube_cells(), "hull")
	for c: Vector3i in Plan.tube_cells():                                                # the roof came down over the gap
		if not plan.in_gap(c): continue
		for d: Vector3i in [Vector3i.UP, Vector3i(0, 0, 1), Vector3i(0, 0, -1)]: s.remove_panel(face(c, d))
	for bid: String in Plan.ORDER:
		var b: Dictionary = plan.b[bid]
		s.set_panel(face(b.front[0], b.front[1]), "door")
		if b.has("back"): s.set_panel(face(b.back[0], b.back[1]), "door")
	for e: Dictionary in plan.panes: s.set_panel(face(e.cell, e.dir), "window")
	for c: Vector3i in plan.pools: s.set_panel(face(c, Vector3i.DOWN), "moonpool")
	s.set_panel(face(plan.b.workshop.front[0] + Vector3i(1, 0, 0), Vector3i(0, 0, 1)), "frame")      # the roller door is gone
	for tid: String in plan.trapped:
		var h := s.set_panel(hatch(tid), "hatch"); h.open = true
	for c: Vector3i in plan.da_bulkhead: s.set_panel(face(c, Vector3i.RIGHT), "hull")
	_wear(s)
	s.rebuild_compartments()
	for c in s.compartments:
		var top := s.to_world(Vector3(0, (c.y_min + c.layers.size()) * Defs.CELL, 0) + Structure.cell_center(c.cells[0]) * Vector3(1, 0, 1))
		flood(c, Ocean.pressure(top.y), Ocean.temperature(top.y))
		c.name = _room_name(c)
	for tid: String in plan.trapped: _trap(tid)
	_machines(s)
	s.rebuild_nets()

## What the blowout and the sea did to the hull: doors out of their frames, plates burst outwards, panes gone or cracked.
func _wear(s: Structure) -> void:
	for bid: String in ["power", "dorm_b", "admin", "dock"]: s.set_panel(face(plan.b[bid].front[0], plan.b[bid].front[1]), "frame")
	s.remove_panel(face(plan.b.dorm_a.front[0], plan.b.dorm_a.front[1]))                            # dormitory A: the door is gone
	var gone: Array = plan.torn.duplicate()
	for e: Dictionary in plan.panes:
		if e.broken: gone.append([e.cell, e.dir]); continue
		var w: Panel3 = s.panels.get(face(e.cell, e.dir))
		if w and e.crack > 0.0: w.hp = 1.0 - float(e.crack)
	for e: Array in gone:
		var p: Panel3 = s.panels.get(face(e[0], e[1]))
		if p: p.hp = 0.0; p.ruptured = true
	var lab: Panel3 = s.panels.get(lab_door())
	if lab: lab.locked = true
	fix_locks()

## Lock reasons are not saved with the plates: they are put back after every load.
func fix_locks() -> void:
	if structure == null: return
	var lab: Panel3 = structure.panels.get(lab_door())
	if lab and lab.locked: lab.set_meta("lock_reason", "Held shut by its door actuator. No power")

func _room_name(c: Compartment) -> String:
	var cell := c.cells[0]
	for tid: String in plan.trapped:
		if c.cells.has(plan.trapped[tid].lo): return plan.trapped[tid].name
	var bid := plan.owner_of(cell)
	if bid == "" or bid == "tube": return "Tram tube"
	var b: Dictionary = plan.b[bid]
	if (b.hi as Vector3i).y == (b.lo as Vector3i).y or bid == "power": return String(b.name)
	return "%s, %s floor" % [b.name, "upper" if cell.y > (b.lo as Vector3i).y else "ground"]

## Gas trapped under a ceiling since 1976, at the sea's pressure where it meets the water.
func _trap(tid: String) -> void:
	var t: Dictionary = plan.trapped[tid]; var c := trapped(tid)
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
## Breakers beside each way in, a lamp or two inside, the plant battery in the turbine hall, the lab's door actuator, the
## dormitory gas bank and its vents. Lines: the plant battery to the main breaker, the main cable west along the lane, one tee
## to each breaker, and each building's own circuit.
func _machines(s: Structure) -> void:
	var down := Vector3i.DOWN; var up := Vector3i.UP
	var bank := mount(s, "battery_bank", face(plan.b.power.lo, down), 1, 0.0, 0.82)
	if bank: bank.label = "Plant battery"
	var breakers := {}
	for bid: String in Plan.ORDER:
		var e: Array = plan.b[bid].breaker; var d: Vector3i = e[1]
		var br := mount(s, "breaker", face(e[0], d), 1 if d.x + d.y + d.z > 0 else -1, float(e[2]), 0.05)
		if br == null: continue
		br.label = _breaker_label(bid)
		br.on = false; breakers[bid] = br
	for bid: String in Plan.ORDER:
		var feed: Device = bank if bid == "power" else breakers.get(bid)
		var port := 0 if bid == "power" else 1
		for c: Vector3i in plan.b[bid].lamps:
			link(s, "power", feed, port, mount(s, "light_ceiling", face(c, up), -1, 0.0, 0.0), 0)
	var street: Device = breakers.get("power")                                      # it feeds the tube and the lamps outside
	for x: int in tube_lamps(): link(s, "power", street, 1, mount(s, "light_wall", face(Vector3i(x, 0, 0), Vector3i(0, 0, -1)), 1, 0.0, 0.55), 0)
	link(s, "power", bank, 0, street, 0, 1)
	_street_cable(s, breakers)
	# the lab door
	var act := mount(s, "door_actuator", face(plan.b.lab.lo, Vector3i(0, 0, -1)), 1, 0.82, 0.05)
	if act: act.label = "Lab door actuator"; link(s, "power", breakers.get("lab"), 1, act, 0)
	_dormitory(s, breakers.get("dorm_a"))

## Tube cells with a lamp: one at each end, clear of the fall.
func tube_lamps() -> Array[int]: return [3, 22] if plan.fixed_layout else [7 if absi(plan.gap.x - 3) < 3 else 3, 25]
func _breaker_label(bid: String) -> String: return "Breaker, outside lamps" if bid == "power" else "Breaker, %s" % String(plan.b[bid].name).to_lower()

## The main cable: from the breaker at the power house down to low trestles and west along the lane. It is two runs joined just
## east of the cut: the western one lies crushed under a fallen mast and must be welded.
func _street_cable(s: Structure, breakers: Dictionary) -> void:
	var street: Device = breakers.get("power")
	if street == null: return
	var zc := Plan.CABLE_Z; var g := seabed()
	var lie := func(x: float, z: float) -> Vector3: return Vector3(x, g.at(x, z) + (0.05 if absf(x - plan.cut * Defs.CELL) < 8.0 else 0.34), z)
	var start := s.port_local(street, 0)
	var east := PackedVector3Array([start, Vector3(start.x, g.at(start.x, start.z + 0.25) + 0.05, start.z + 0.25)])
	var joint_x := (plan.cut + 1.4) * Defs.CELL
	var x := start.x
	while x > joint_x + 2.6: east.append(lie.call(x, zc)); x -= 2.5
	east.append(lie.call(joint_x, zc))
	var e_line := _run(s, east, {"dev": street.uid, "port": 0}, {}, 1)
	var west := PackedVector3Array([lie.call(joint_x, zc), lie.call((plan.cut + 0.8) * Defs.CELL, zc)])
	west.append(lie.call((plan.cut - 2.0) * Defs.CELL, zc))                      # the long leg under the mast: the burnt gap shows here
	x = (plan.cut - 3.0) * Defs.CELL
	while x > 0.4 * Defs.CELL: west.append(lie.call(x, zc)); x -= 2.5
	var w_line := _run(s, west, {"line": e_line.uid}, {}, 1)
	w_line.broken = true
	for bid: String in Plan.ORDER:
		var br: Device = breakers.get(bid)
		if br == null or bid == "power": continue
		var p := s.port_local(br, 0); var bx := clampf(p.x, 0.5 * Defs.CELL, start.x - 1.0)
		var tee := PackedVector3Array([p, Vector3(p.x, g.at(p.x, p.z) + 0.05, p.z + signf(zc - p.z) * 0.2), lie.call(bx, zc)])
		_run(s, tee, {"dev": br.uid, "port": 0}, {"line": (e_line if bx >= joint_x else w_line).uid}, 0)

func _run(s: Structure, pts: PackedVector3Array, a: Dictionary, b: Dictionary, tier: int) -> Line:
	return s.add_line("power", tier, a, b, pts)

## Dormitory A's upper floor, east of the bulkhead: the forward base. Bunks, a locker of KESTREL stores, a lime scrubber, an air
## monitor, a floor pump, and two vents fed from a heliox bank in the alley outside through a regulator.
func _dormitory(s: Structure, br: Device) -> void:
	var down := Vector3i.DOWN; var east := Vector3i.RIGHT; var o: Vector3i = plan.b.dorm_a.lo
	for c: Vector3i in [o + Vector3i(2, 1, 1), o + Vector3i(3, 1, 1)]: mount(s, "bed", face(c, down), 1, 0.0, -0.1)
	var locker := mount(s, "locker", face(o + Vector3i(2, 1, 0), down), 1, 0.0, 0.9)
	var scrub := mount(s, "scrubber_lime", face(plan.da_bulkhead[0], east), 1, 0.0, 0.76)
	var mon := mount(s, "wall_monitor", face(o + Vector3i(3, 1, 0), Vector3i(0, 0, -1)), 1, 0.0, 0.95)
	var pump := mount(s, "bilge_pump", face(o + Vector3i(2, 1, 0), down), 1, -0.6, -0.6)
	var reg := mount(s, "gas_regulator", face(o + Vector3i(3, 1, 1), east), -1, -0.55, 0.1)
	var vents: Array[Device] = [mount(s, "room_vent", face(o + Vector3i(3, 1, 0), east), -1, 0.0, 0.9), mount(s, "room_vent", face(o + Vector3i(3, 1, 1), east), -1, 0.45, 0.9)]
	var tz := (o.z + 1.0) * Defs.CELL; var tx := (o.x + 5.0) * Defs.CELL
	var tank: Device = null
	if not Registry.device("tank_gas_large").is_empty(): tank = s.add_device("tank_gas_large", Transform3D(Basis(Vector3.UP, PI), Vector3(tx, seabed().at(tx, tz), tz)))
	for d: Device in [scrub, mon, pump] + vents: link(s, "power", br, 1, d, 0)
	link(s, "gas", tank, 0, reg, 0, 1)
	for v: Device in vents: link(s, "gas", reg, 1, v, 1)
	s.rebuild_nets()
	var sea_floor := Ocean.pressure(s.to_world(Vector3(0, base_floor(), 0)).y)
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

## Floor of the forward base, m in the town's frame.
func base_floor() -> float: return float((plan.trapped[BASE].lo as Vector3i).y) * Defs.CELL
## Room pressure the vents fill dormitory A to: just short of the sea at its floor, so water ends at the floor and no gas
## bubbles away under the open hatch.
func fill_target() -> float:
	if structure == null: return 0.0
	return Ocean.pressure(structure.to_world(Vector3(0, base_floor(), 0)).y) + Defs.VAPOUR - 0.6

func adopt(s: Structure) -> void:
	structure = s
	if not _matches(s):                                                          # saved before towns differed: keep the layout it was built with
		var f := s.xform.basis.inverse() * flow_world; yaw = s.xform.basis.get_euler().y; ground_floor = s.xform.origin.y
		pos = s.xform * Vector3(Plan.MIDDLE.x * Plan.CELL, 0.0, Plan.MIDDLE.y * Plan.CELL); pos.y = WorldGen.height(pos.x, pos.z); land = null
		plan = Plan.legacy(Game.seed_, Vector2(f.x, f.z).normalized(), ground_floor); plan.read(s)
		if structure.devices.values().any(func(d: Device) -> bool: return d.label == "Breaker, street lights"):
			for d: Device in structure.devices.values(): if d.label == "Breaker, street lights": d.label = _breaker_label("power")
	fix_locks(); _devs.clear()

## Is this the town the plan describes? True for any save made since the plan follows the seed.
func _matches(s: Structure) -> bool:
	if s.xform.origin.distance_to((_site_xf() * _grid()).origin) > 0.5: return false
	var n := 0
	for bid: String in Plan.ORDER:
		var lo: Vector3i = plan.b[bid].lo; var hi: Vector3i = plan.b[bid].hi
		for c: Vector3i in [Vector3i(lo.x, hi.y, lo.z), Vector3i(hi.x, hi.y, hi.z)]: if s.panels.has(face(c, Vector3i.UP)): n += 1
		if s.panels.has(face(lo, Vector3i.DOWN)): n += 1
	return n >= 20                                                               # of 24: the player may have cut some away

func owns_structure(_s: Structure) -> bool: return false

## A machine of this kind with this label (labels are saved), or in these cells.
func dev(def_id: String, label_: String = "", cells: Array = []) -> Device:
	if structure == null: return null
	var key := def_id + "|" + label_ + "|" + str(cells)
	var d: Device = _devs.get(key)
	if d and d.structure == structure and structure.devices.has(d.uid): return d
	for x: Device in structure.devices.values():
		if x.def_id != def_id or not x.finished(): continue
		if label_ != "" and x.label != label_: continue
		if not cells.is_empty() and not cells.has(x.cell): continue
		_devs[key] = x; return x
	return null
func bank() -> Device: return dev("battery_bank", "Plant battery")
func breaker(bid: String) -> Device:
	return dev("breaker", _breaker_label(bid))
## A lamp that says whether a building has power: its first ceiling lamp, the first tube lamp for what is outside.
func ref_lamp(bid: String) -> Device:
	if bid == "street": return dev("light_wall", "", [Vector3i(tube_lamps()[0], 0, 0)])
	var cells: Array = plan.building_cells(bid)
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
	seabed(); _surfaces(); perches.clear()
	if _lamp_on == null: _lamp_on = Mats.glow(Color(0.2, 1.0, 0.35), 2.6); _lamp_off = Mats.glow(Color(1.0, 0.2, 0.06), 1.6)
	Look.build(self)
	Rooms.build(self)
	_interactive(); _haunt()
	_panes = MeshInstance3D.new(); _panes.name = "panes"; _panes.transform = _grid(); _panes.mesh = Look.panes(self); _panes.visibility_range_end = Look.SHOW; _panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_panes)
	if not structure.panel_changed.is_connected(_pane_changed): structure.panel_changed.connect(_pane_changed)
	_show_bore()
	_show_power(true)

## What the derelict material has to know about this town: its frame, its current, where the well came up, which rooms hold gas.
func _surfaces() -> void:
	_power.resize(8); _since.resize(8); _since.fill(0.0); var r := plan.rng("tints")
	for i in 8: var c: Color = Lamps.TINTS[r.randi_range(0, 3)]; _power[i] = Vector4(c.r, c.g, c.b, 0.0)
	var frame := _site_xf() * _grid(); var lo: Array[Vector4] = []; var hi: Array[Vector4] = []
	for tid: String in plan.trapped:
		var a := Vector3(plan.trapped[tid].lo) * Defs.CELL; var b := (Vector3(plan.trapped[tid].hi) + Vector3.ONE) * Defs.CELL
		lo.append(Vector4(a.x - 0.1, a.y - 0.02, a.z - 0.1, a.y + float(plan.trapped[tid].water))); hi.append(Vector4(b.x + 0.1, b.y + 0.1, b.z + 0.1, 1.0))
	for i in 2:
		var m := Kit.material(i)
		m.set_shader_parameter("to_town", Projection(frame.affine_inverse())); m.set_shader_parameter("flow", flow_world); m.set_shader_parameter("blow", frame * Vector3(66.2, 1.0, 8.7))
		m.set_shader_parameter("tide_lo", lo); m.set_shader_parameter("tide_hi", hi)

func _pane_changed(_k: Variant = null) -> void: _panes_dirty = true

## Things that go on without anyone: a warning lamp turning in an empty room, a drill in the workshop that runs by itself.
func _haunt() -> void:
	var o: Vector3 = plan.origin("admin"); var p := o + Vector3(7.0, 2.2, 2.6)
	_alarm = SpotLight3D.new(); _alarm.light_color = Color(1.0, 0.09, 0.03); _alarm.light_energy = 0.0; _alarm.spot_range = 9.0; _alarm.spot_angle = 26.0; _alarm.spot_attenuation = 1.2; _alarm.visible = false
	_alarm.distance_fade_enabled = true; _alarm.distance_fade_begin = 60.0; _alarm.distance_fade_length = 20.0; _alarm.transform = _sl(Transform3D(Basis.IDENTITY, p)); _alarm.light_cull_mask = Defs.NOT_LIFE; add_child(_alarm)
	var k := Kit.new(); k.cyl(0.03, 0.9, Vector3(0, -0.35, 0), "steel", Vector3.ZERO, 8, 0.0); k.cyl(0.07, 0.16, Vector3(0, 0.08, 0), "steel_dark", Vector3.ZERO, 8, 0.01); k.box(Vector3(0.26, 0.05, 0.05), Vector3(0, -0.05, 0), "steel", 0.0)
	var m := MeshInstance3D.new(); m.mesh = k.bake(1); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_end = 18.0; _drill = m
	_drill.transform = _sl(Transform3D(Basis(Vector3.BACK, PI * 0.5), plan.origin("workshop") + Vector3(8.95, 1.1, 5.0))); add_child(_drill)

## Things to use: the bore valve, the turbine set, the plan chests, lockers and desks, notes, scrap.
func _interactive() -> void:
	# the valve on the south well's head, east of the power house
	var well := Vector3(77.5, 0.0, 6.5); well.y = gy(well.x, well.z)
	var wk := Kit.new()
	DevKit.wheel(wk, 0.3, Vector3.ZERO, Vector3(-90, 0, 0), "paint_red", 6, 0.06)
	bore_valve = Props.Switch.new(); bore_valve.name = "bore_valve"; bore_valve.title = "South well valve"
	bore_valve.on_text = "Open the well valve"; bore_valve.off_text = "Shut the well valve"; bore_valve.hold = 1.6
	bore_valve.collision_layer = Defs.L_DEVICE; bore_valve.collision_mask = 0
	var wm := MeshInstance3D.new(); wm.mesh = wk.mesh(); wm.name = "wheel"; bore_valve.add_child(wm)
	var sh := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.4; sh.shape = sp; bore_valve.add_child(sh)
	bore_valve.transform = _sl(Transform3D(Basis.IDENTITY, well + Vector3(-0.62, 2.05, 0.0)))
	bore_valve.lines = func() -> Array:
		return ["Hot water to the power house" if bore_open else "Shut. The pipe to the power house is cold", "About 140 °C at the head"]
	bore_valve.changed = func(on: bool) -> void: set_bore(on, true)
	add_child(bore_valve)
	var lk := MeshKit.new(); lk.cyl(0.06, 0.1, Vector3.ZERO, "glass", Vector3.ZERO, 10, 0.005)
	_bore_lamp = MeshInstance3D.new(); _bore_lamp.mesh = lk.mesh(); _bore_lamp.transform = _sl(Transform3D(Basis.IDENTITY, well + Vector3(0.0, 2.1, 0.0))); add_child(_bore_lamp)
	# the turbine set in the middle of the hall
	turbine = Turbine.new(); turbine.site = self; turbine.name = "turbine_set"
	turbine.collision_layer = Defs.L_DEVICE; turbine.collision_mask = 0
	var hall: Vector3 = plan.origin("power") + Vector3(5.0, 0.07, 5.0)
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
			(m as MeshInstance3D).visibility_range_end = 17.0; (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _show_bore() -> void:
	if _bore_lamp: _bore_lamp.material_override = _lamp_on if bore_open else _lamp_off
	var w: Node3D = bore_valve.get_node_or_null("wheel") if bore_valve else null
	if w: w.rotation = Vector3(0, deg_to_rad(150.0 if bore_open else 0.0), 0)

## Shows which buildings have power: what is left of the windows, the lamps outside, the turbine turning. Every half second near the town.
func _show_power(force := false) -> void:
	for bid: String in Plan.ORDER + ["street"]:
		var on := is_lit(bid)
		if not force and _lit.get(bid, false) == on: continue
		_lit[bid] = on; var i := Plan.ORDER.find(bid)
		if i >= 0: _power[i].w = (1.0 if on else 0.0); _since[i] = 60.0 if force else 0.0
		else: for b: Props.Beacon in _posts: b.set_on(on and force)
		if on and not force and is_inside_tree(): _come_on(bid)
	_put_power()
	var run := generator_on()
	if run != _was_running or force:
		_was_running = run
		if run and _hum == null and is_inside_tree(): _hum = Sfx.attach_loop("hum_turbine", turbine)
		elif not run and _hum: _hum.queue_free(); _hum = null
func _put_power() -> void:
	var m := Kit.pane_material(); m.set_shader_parameter("lamp", _power); m.set_shader_parameter("since", _since)

## A building gets its power back: the relay bangs over and what lamps are left stutter and catch. The ones outside strike one
## after another, away from the power house. Counts them for the diver, who may be standing at one breaker with their back to the rest.
func _come_on(bid: String) -> void:
	var tw := create_tween()
	if bid == "street":
		if not _posts.is_empty(): Sfx.play("relay", _posts[0].global_position)
		for post: Props.Beacon in _posts:
			tw.tween_callback(func() -> void: if _lit.get("street", false): post.set_on(true); Sfx.play("relay", post.global_position))
			tw.tween_interval(0.9)
		return
	var b: Dictionary = plan.b[bid]; var i := Plan.ORDER.find(bid)
	Sfx.play("relay", grid_to_world((Vector3(b.lo) + Vector3(b.hi) + Vector3.ONE) * 0.5 * Defs.CELL))
	for step: Array in [[0.0, 0.0], [0.4, 0.7], [0.07, 0.0], [0.5, 0.5], [0.06, 0.0], [0.9, 0.35], [0.12, 0.1], [0.3, 1.0]]:          # a bad contact, then the arc holds
		tw.tween_callback(func() -> void: _power[i].w = step[1] if _lit.get(bid, false) else 0.0; _put_power()).set_delay(step[0])
	var n := lit_count()
	if n == Plan.ORDER.size():
		_say("all_lit", "All of Haldane has power. What still works will show from the slope.", "good"); Events.discovered.emit("haldane_lit")
	elif n > 1: _say("lit_" + bid, "%s has power. %d of %d buildings." % [b.name, n, Plan.ORDER.size()], "good")

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or _power.is_empty() or cam.global_position.distance_to(global_position) > 340.0: return
	var want := lit_share() if _lit.size() > 0 else 0.0
	if absf(want - _sky_v) > 0.002:
		_sky_v = move_toward(_sky_v, want, dt * 0.2)
		for m: MeshInstance3D in _sky: m.set_instance_shader_parameter("power", _sky_v * Look.WARM_POWER)
		if _mist: _mist.set_instance_shader_parameter("power", _sky_v * Look.MIST_WARM)
	if _flywheel and out_w > 1.0: _flywheel.rotate_object_local(Vector3.RIGHT, dt * out_w / RATED * 9.0)
	var t := Time.get_ticks_msec() * 0.001
	if _swing: _swing.rotation = Vector3(sin(t * 1.07) * 0.16, 0.0, sin(t * 0.83 + 1.0) * 0.22 + 0.10)
	if _alarm:
		_alarm.visible = _lit.get("admin", false)
		if _alarm.visible: _alarm.rotation = Vector3(-0.22, t * 2.6, 0.0); _alarm.light_energy = 5.0
	for e: Array in _worn:                                                      # room lamps: what is left of their light
		if not is_instance_valid(e[0]): continue
		var v: LampVisual = e[0]
		if v._level <= 0.01: continue
		var k: float = e[1]; var h := fposmod(sin(floorf(t * 10.0 + k * 90.0) * 12.9898) * 43758.5, 1.0)
		if e[2] == 1 and h < (0.6 if fposmod(t * 0.19 + k, 1.0) > 0.6 else 0.04): k *= 0.08
		for i in v.lights.size(): v.lights[i].light_energy = v.energies[i] * v._level * k
	if _drill and _drill_hum: _drill.rotate_object_local(Vector3.UP, dt * 21.0)

## Every half second: how long each lamp has burned, and whether the lathe in the workshop feels like running.
func _restless(dt: float) -> void:
	var moved := false
	for i in _since.size(): if _power[i].w > 0.0 and _since[i] < 60.0: _since[i] += dt; moved = true
	if moved: _put_power()
	if _drill == null or not _lit.get("workshop", false):
		if _drill_hum: _drill_hum.queue_free(); _drill_hum = null
		return
	_next_run -= dt
	if _next_run > 0.0 or not is_inside_tree(): return
	if _drill_hum: _drill_hum.queue_free(); _drill_hum = null; _next_run = randf_range(70.0, 160.0); Sfx.play("relay", _drill.global_position)
	else: _drill_hum = Sfx.attach_loop("hum_fan", _drill); _next_run = randf_range(9.0, 16.0); Sfx.play("relay", _drill.global_position)
## The lamps the rooms still have, each worn its own way.
func _wear_lamps() -> void:
	_worn.clear(); var r := plan.rng("room lamps")
	for d: Device in structure.devices.values():
		if not d.def_id in ["light_ceiling", "light_wall"]: continue
		var keep := r.randf_range(0.10, 0.30); var mode := 1 if r.randf() < 0.4 else 0; var c: Color = Lamps.TINTS[r.randi_range(0, 3)]
		if plan.owner_of(d.cell) == "dorm_a": keep = 0.7; mode = 0                  # KESTREL's crew changed that one
		for n: Node in structure.body.get_children():
			if n.get("device") != d or not n.get("visual") is LampVisual: continue
			var v: LampVisual = n.get("visual"); _worn.append([v, keep, mode])
			for l in v.lights: l.light_color = c; l.light_volumetric_fog_energy = 0.35

## How much of the town is lit, 0..1, the lamps outside counting for as much as two buildings.
func lit_share() -> float:
	var n := 0.0
	for bid: String in _lit: if _lit[bid]: n += 2.0 if bid == "street" else 1.0
	return n / float(Plan.ORDER.size() + 2)

func _exit_tree() -> void:
	if Sim.stepped.is_connected(_feed): Sim.stepped.disconnect(_feed)

# ---- every half second near the town -------------------------------------------------------------------------------
func live(_dt: float) -> void:
	if structure == null: return
	if structure.body != _slim_for and Slim.apply(structure): _slim_for = structure.body; _wear_lamps()
	if _panes_dirty and _panes: _panes_dirty = false; _panes.mesh = Look.panes(self)
	_restless(_dt)
	var p: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	var d := p.global_position.distance_to(pos) if p and is_instance_valid(p) else INF
	if d < 320.0 and sites and sites.has_method("hear") and not found: sites.hear(id)
	if d < 230.0 and not said.has("seen") and lit_count() > 0: _say("seen", "Light on the plain below. Not much of it, and none of it steady.", "info")
	_show_power()
	if generator_on() and not said.has("power"):
		_say("power", "The turbine set runs. Each building has its own breaker beside its way in.", "good"); Events.discovered.emit("haldane_power")
		if Sfx.has_method("music"): Sfx.music("town_lights", 4.0)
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
			_say("cable", "That breaker is closed but nothing reaches it. The main cable from the power house is cut somewhere.", "warn"); return

## Dormitory A's upper floor dry and breathable: a place to sleep at depth.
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
