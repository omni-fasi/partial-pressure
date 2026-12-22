extends Node
signal stepped(dt: float)        ## after every simulation step
## Autoload "Sim": owns every Structure and advances them on a fixed step.
var structures := {}              ## uid -> Structure
var base: Structure               ## the one world-aligned seabed grid
var time := 0.0                   ## seconds simulated since the game began
var running := false
var pockets: Array[AirPocket] = []   ## gas trapped under rock or wrecks; their owners add, save and remove them
var _uid := 1
var _acc := 0.0

func next_uid() -> int: _uid += 1; return _uid

## Clears everything and creates the empty base grid at `origin` (world position of cell 0,0,0's corner).
func reset(origin := Vector3.ZERO) -> void:
	for s: Structure in structures.values(): s.dispose()
	structures.clear(); pockets.clear(); time = 0.0; _acc = 0.0; _uid = 1
	base = add_structure("base", "Base", Transform3D(Basis.IDENTITY, origin))

## A structure and its machines point at each other: without this every one of them would outlive the program.
func _exit_tree() -> void:
	for s: Structure in structures.values(): s.dispose()
	structures.clear(); base = null

func add_structure(kind: String, name_: String, xf: Transform3D) -> Structure:
	var s := Structure.new(); s.uid = next_uid(); s.kind = kind; s.name = name_; s.xform = xf
	structures[s.uid] = s
	Events.structure_added.emit(s)
	return s

func add_pocket(p: AirPocket) -> void: if not pockets.has(p): pockets.append(p)
func remove_pocket(p: AirPocket) -> void: pockets.erase(p)

func remove_structure(s: Structure) -> void:
	structures.erase(s.uid); Events.structure_removed.emit(s); s.dispose()

func _physics_process(delta: float) -> void:
	if not running: return
	_acc = minf(_acc + delta, 0.35)
	while _acc >= Defs.SIM_DT:
		_acc -= Defs.SIM_DT; step(Defs.SIM_DT)

func step(dt := Defs.SIM_DT) -> void:
	time += dt
	for s: Structure in structures.values(): s.step(dt)
	for p in pockets: p.step(dt)
	stepped.emit(dt)

func sample(world_pos: Vector3) -> Medium:
	var m := Medium.new(); m.pos = world_pos
	for s: Structure in structures.values():
		var l := s.to_local(world_pos)
		var c := s.comp_at_local(l)
		if c == null: continue
		m.structure = s; m.comp = c; m.temp = c.temp
		m.wet = c.flooded() or c.is_wet_at(l.y)
		m.pressure = c.pressure_at(l.y)
		m.surface_y = (s.xform * Vector3(l.x, c.level(), l.z)).y
		return m
	for p in pockets:                                                        # under a dome of trapped gas: comp is the pocket, structure stays null
		if not p.contains(world_pos) or p.flooded(): continue
		var sy := p.surface_y()
		m.comp = p; m.temp = p.temp; m.wet = world_pos.y < sy; m.pressure = p.pressure_at(world_pos.y); m.surface_y = sy
		return m
	m.wet = world_pos.y < 0.0
	m.pressure = Ocean.pressure(world_pos.y); m.temp = Ocean.temperature(world_pos.y)
	return m

func to_data() -> Dictionary:
	return {"time": time, "uid": _uid, "base": base.uid if base else 0, "structures": structures.values().map(func(s): return s.to_data())}
func from_data(d: Dictionary) -> void:
	for s: Structure in structures.values(): s.dispose()
	structures.clear(); time = d.time
	for sd in d.structures:
		var s := Structure.new(); s.from_data(sd); structures[s.uid] = s
		if s.uid == d.base: base = s
	_uid = d.uid
	for s: Structure in structures.values(): Events.structure_added.emit(s)
