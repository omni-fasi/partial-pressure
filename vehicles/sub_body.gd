class_name SubBody
extends Node3D
## One submarine under way. Everything it can do follows from what was built: plates and machines weigh, sealed rooms and empty
## ballast tanks lift, water inside drags it down and tilts it, thrusters push where they are mounted.
## Runs in two beats: tick() moves the hull every physics frame, sim_step() does weights, valves and sensors ten times a second.
## Bow = the way the helm looks (-Z of the hull until there is a helm). The drydock melts lead into the keel so that a finished
## boat with dry rooms and half-full ballast tanks floats level and weightless; every litre after that is the pilot's problem.

const TILT_MAX := 0.349                       ## 20 degrees
const HEAVE := 1.6                            ## m/s climb the depth control asks for
const TURN := 0.42                            ## rad/s
const CD := Vector3(0.95, 1.10, 0.30)         ## drag side on, vertical, bow on
const RIGHTING := 0.55                        ## m, least lever between lift and weight: hidden keel weight keeps odd designs usable
const TRIM_SHIFT := 0.13                      ## m of lopsided weight the automatic trim pumps can cancel
const BUMP := 1.1                             ## m/s of contact that costs nothing
const KG := {"hull": 900.0, "hull_ti": 700.0, "hull_syn": 520.0, "window": 760.0, "window_ti": 860.0, "door": 1000.0, "hatch": 860.0, "door_ti": 780.0, "hatch_ti": 670.0, "moonpool": 800.0, "frame": 260.0, "deck": 220.0, "ladder": 220.0}
const MACHINE_KG := 600.0                     ## per m3 of machine
const ITEM_KG := 2.0
const MAGNETS := 7.0                          ## m at which collars feel each other
const RAYS := 72                              ## bearings of one sonar sweep
const PING_RANGE := 220.0
const CHARGED := 0.5                          ## share of the batteries the yard wants full before the lamp goes green
const MACH := preload("res://sim/devices/_machine.gd")
const Dock := preload("res://sim/devices/dock.gd")
const Drill := preload("res://sim/devices/drill_arm.gd")
const Thruster := preload("res://sim/devices/thruster.gd")
const Ballast := preload("res://sim/devices/ballast.gd")
const Helm := preload("res://sim/devices/helm.gd")
const Start := preload("res://vehicles/boat_start.gd")
const Trial := preload("res://vehicles/sea_trial.gd")
const Stencil := preload("res://vehicles/name_stencil.gd")

static var _all := {}                         ## structure uid -> SubBody

var structure: Structure
# ---- motion (world space, of the centre of mass)
var velocity := Vector3.ZERO
var yaw := 0.0
var tilt := Vector2.ZERO                      ## rotation about the hull's X and Z axis, rad
var yaw_rate := 0.0
var tilt_rate := Vector2.ZERO
var clamped := false                          ## held by the drydock
var keel := 0                                 ## uid of the drydock marker holding it
var grounded := false
# ---- the pilot's side
var pilot: Node
var helm: Device                              ## the helm in charge
var stick := Vector3.ZERO                     ## x right, y up, z back
var boost := false
var hold_y := 0.0                             ## depth the control holds, world y of the centre of mass
var hold_heading := 0.0                       ## rad, compass
var drilling := false
# ---- what it knows about itself, for the helm and the HUD
var speed := 0.0                              ## m/s over the ground, + ahead
var climb := 0.0
var altitude := INF                           ## m between keel and seabed
var mass := 1000.0
var lift := 0.0                               ## N, everything that floats
var balance := 0.0                            ## N, + means it rises by itself
var lead := 0.0                               ## kg of trim lead; below 0 the design is that much too heavy
var flood_kg := 0.0
var margin := INF                             ## m of extra depth until the weakest plate reaches its rating
var margin_up := INF                          ## m it may rise before the room air bursts a plate
var weakest := Vector4i.ZERO
var throttle := 0.0                           ## 0..1 how hard the thrusters work
var noise := 0.0                              ## 0..1, what creatures hear
var dock_view := {}                           ## nearest free collar: {own, other, distance, angle, side, up, pulling}
var sonar := {"time": -1000.0, "range": PING_RANGE, "origin": Vector3.ZERO, "rays": PackedFloat32Array(), "contacts": [], "sweep": 1.0}

class Engine_:
	var dev: Thruster
	var push := Vector3.ZERO                    ## hull direction it pushes the boat
	var at := Vector3.ZERO

var _dirty := true
var _frames := {}                    ## uid -> true: machines aboard that are not finished
var _engines: Array[Engine_] = []
var _tanks: Array[Ballast] = []
var _docks: Array[Dock] = []
var _drills: Array[Drill] = []
var _helms: Array[Helm] = []
var _stores: Array[Device] = []
var _rooms: Array = []                        ## [Compartment, centre]
var _lift_cells := PackedVector3Array()
var _fixed_kg := 0.0
var _fixed_w := Vector3.ZERO
var _cargo_kg := 0.0
var _cargo_w := Vector3.ZERO
var _vol := 0.0
var _vol_w := Vector3.ZERO
var _com := Vector3.ZERO
var _cob := Vector3.ZERO
var _low := 0.0                               ## hull y of the lowest solid point
var _lo := Vector3.ZERO
var _hi := Vector3.ZERO
var _area := Vector3.ONE                      ## m2 seen along X, Y, Z
var _fwd := Vector3.FORWARD
var _boxes: Array = []                        ## [Transform3D, BoxShape3D] solid parts for collision
var _rids: Array[RID] = []
var _rid_view: Node
var _rid_n := 0
var _stick_t := 0.0
var _lead_at := Vector3.ZERO
var _dv := 0.0                                ## m3 the ballast should take in (+) or lose (-)
var _valving := false
var _anchor := Vector3.INF
var _layer_y := INF
var _bump_t := 0.0
var _turning := 0.0                           ## s left in which the hull may still be swinging
var _diving := 0.0
var _slow := 0.0
var _slower := 0.0
var _away := 0.0                              ## s without magnets after casting off
var _push_t := 0.0
var _said := {}
var _haul_to := Transform3D.IDENTITY
var _haul_from := Transform3D.IDENTITY
var _haul_t := 1.0
var _dock: Dock                               ## our collar while mated
var _dock_rel := Transform3D.IDENTITY
var _dock_ease := 1.0
var _dock_from := Transform3D.IDENTITY
var _ray_i := RAYS
var _arms := PackedFloat32Array()
var _f := Vector3.ZERO
var _m := Vector3.ZERO
var _lean := Vector2.ZERO
var _loop: AudioStreamPlayer3D
var _query := PhysicsShapeQueryParameters3D.new()
var _alarm := 0
var starter := Start.new(self)
var trials := Trial.new(self)
var _name_board: Node3D                       ## the painted name, only where there is something to see it
var _voice := Vector2.ONE                     ## pitch and loudness the fitted parts give the drive
var guard_flow := 0.0                         ## mol/s going into the moon pool room

static func of(s: Structure) -> SubBody:
	var b: Variant = _all.get(s.uid) if s else null
	return b if b is SubBody and is_instance_valid(b) and b.structure == s else null

func setup(s: Structure) -> void:
	structure = s; name = "Sub%d" % s.uid; _all[s.uid] = self
	_read_pose(); global_place()
	s.panel_changed.connect(_on_panel); s.compartments_changed.connect(_mark)
	s.device_added.connect(_on_device); s.device_removed.connect(_on_device)

func _ready() -> void:
	_loop = Sfx.attach_loop("thruster", self, -60.0)
	if DisplayServer.get_name() != "headless": _name_board = Stencil.new(); add_child(_name_board)

func detach() -> void:
	if structure == null: return
	for c: Array in [[structure.panel_changed, _on_panel], [structure.compartments_changed, _mark], [structure.device_added, _on_device], [structure.device_removed, _on_device]]:
		if (c[0] as Signal).is_connected(c[1]): (c[0] as Signal).disconnect(c[1])
	if _all.get(structure.uid) == self: _all.erase(structure.uid)
	if _alarm > 0: Events.alarm.emit("sub_hull_%d" % structure.uid, "", 0)
	starter.stop(); structure = null; helm = null; pilot = null; _dock = null; _engines.clear(); _tanks.clear(); _docks.clear(); _drills.clear(); _helms.clear(); _stores.clear(); _rooms.clear()
func _exit_tree() -> void: if structure and _all.get(structure.uid) == self: _all.erase(structure.uid)

func _mark() -> void: _dirty = true
func _on_panel(_k: Vector4i) -> void: _dirty = true
func _on_device(_d: Device) -> void: _dirty = true
## A machine became a frame or the other way round. Parts going in and the weld change nothing for the hull.
func _on_assembly(d: Device) -> void: if d.finished() == _frames.has(d.uid): _dirty = true
## The sea trial: {running, step, lines: [{key, label, ok, text, done, share}]}. Empty until one has been run.
func trial() -> Dictionary: return trials.view()

## The first start is over: one line from the surface for the first boat ever, then the trial watches by itself.
func on_started(first: bool) -> void:
	hold_y = (structure.xform * _com).y; hold_heading = heading(); _anchor = Vector3.INF
	Events.boat_started.emit(structure, first)
	if not first: return
	if not Game.flags.get("boat_ran", false):
		Game.flags["boat_ran"] = true; var story := Game.sys("story")
		if story and story.has_method("_moment"): story.call("_moment", "boat_ran", "She runs. Take her out slowly.")
	if not is_docked(): trials.begin()
## A thruster catching shakes the hull a little.
func shiver(at: Vector3) -> void:
	var arm := at - _com; tilt_rate += Vector2(signf(arm.z), -signf(arm.x)) * 0.012
	if player_aboard() and Game.player.has_method("shake"): Game.player.shake(0.09)
## What the fitted parts do to the sound: a quiet propeller is lower and softer, a fast motor higher.
static func voice(d: Device) -> float: return (0.5 + 0.5 * d.mod("noise")) * pow(d.mod("speed"), 0.35)

## Takes yaw and tilt from the structure's transform (after loading or being placed).
func _read_pose() -> void:
	var b := structure.xform.basis.orthonormalized(); var up := b.y
	var t := Vector3.UP.cross(up); var a := asin(clampf(t.length(), 0.0, 1.0))
	var lean := Basis(t.normalized(), a) if a > 1e-4 else Basis.IDENTITY      # world tilt * yaw
	var flat := lean.inverse() * b; yaw = atan2(flat.z.x, flat.z.z)
	var l := Basis(Vector3.UP, -yaw) * (t.normalized() * a if a > 1e-4 else Vector3.ZERO); tilt = Vector2(l.x, l.z)
	hold_y = (structure.xform * _com).y; hold_heading = heading()

func pose() -> Basis:
	var t := Vector3(tilt.x, 0, tilt.y); var a := t.length()
	return Basis(Vector3.UP, yaw) * (Basis(t / a, a) if a > 1e-5 else Basis.IDENTITY)

func global_place() -> void:
	transform = structure.xform
	var v := structure.body
	if v is Node3D and is_instance_valid(v) and v.is_inside_tree(): v.global_transform = structure.xform

# ------------------------------------------------------------------------------------------------- for others
func depth() -> float: return maxf(0.0, -(structure.xform * _com).y)
func bow() -> Vector3: return structure.xform.basis * _fwd
## Compass bearing of the bow, rad. 0 north (-Z), clockwise.
func heading() -> float: var f := structure.xform.basis * _fwd; return fposmod(atan2(f.x, -f.z), TAU)
func volume() -> float: return _vol
func is_docked() -> bool: return _dock != null
func docked_to() -> Structure:
	var o := _dock.partner() if _dock else null
	return o.structure if o else null
## Can the pilot steer? A helm nobody has started is as dead as one without a cable.
func has_power() -> bool: return live() and helm.state.started
func live() -> bool: return helm != null and helm.on and helm.hp > 0.0 and helm.powered > 0.3
func setting(key: String, fallback: Variant) -> Variant: return helm.settings.get(key, fallback) if helm else fallback
func size() -> Vector3: return _hi - _lo
## Nose-up and starboard-down angles in degrees.
func trim_angles() -> Vector2:
	var b := structure.xform.basis
	return Vector2(rad_to_deg(asin(clampf((b * _fwd).y, -1.0, 1.0))), rad_to_deg(asin(clampf(-(b * _fwd.cross(Vector3.UP)).y, -1.0, 1.0))))
func ballast_fill() -> float:
	var w := 0.0; var c := 0.0
	for t in _tanks: w += t.state.water; c += t.capacity()
	return w / c if c > 0.0 else 0.0
func tanks() -> Array[Ballast]: return _tanks
## Pressure of the blowing air, kPa, and how many complete blows of every tank it is good for here.
func air() -> Dictionary:
	var seen := {}; var p := 0.0; var mol := 0.0; var sea := Ocean.pressure(structure.xform.origin.y); var need := 0.0
	for t in _tanks:
		need += sea * t.capacity() / (Defs.R * 280.0); var n := t.net(1)
		if n == null or not t.connected(1) or seen.has(n): continue
		seen[n] = true; p = maxf(p, n.pressure()); mol += maxf(0.0, n.pressure() - sea) * n.volume / (Defs.R * n.mix.temp)
	return {"kpa": p, "blows": mol / need if need > 0.0 else 0.0, "sea": sea}
## Charge of every battery aboard, 0..1, and seconds left at this load (INF when charging).
func energy() -> Dictionary:
	var j := 0.0; var most := 0.0; var out := 0.0
	for n in structure.nets:
		if n.type == Defs.NET_POWER and n.stored_max > 0.0: j += n.stored; most += n.stored_max; out += n.battery_flow
	return {"charge": j / most if most > 0.0 else 0.0, "left": j / out if out > 1.0 else INF, "flow": out}

## Puts items into the cargo racks aboard. Returns what did not fit.
func stow(id: String, n: int) -> int:
	for d in _stores:
		if n <= 0: break
		n = d.inventory().add(id, n)
	return n

## What still keeps this hull in the drydock: [{key, label, ok, text}].
func launch_check() -> Array:
	survey()
	var out := []; var dry := false; var wet := 0
	for c in structure.compartments:
		if c.water < c.volume * 0.12: dry = true
		else: wet += 1
	var sealed := "Sealed" if dry and wet == 0 else ("No sealed room yet. Close every face" if structure.compartments.is_empty() else ("%d room%s full of water. Pump %s dry" % [wet, "" if wet == 1 else "s", "it" if wet == 1 else "them"]))
	out.append({"key": "sealed", "label": "Hull", "ok": dry and wet == 0, "text": sealed})
	out.append({"key": "helm", "label": "Helm", "ok": not _helms.is_empty(), "text": "Fitted" if not _helms.is_empty() else _unfitted("helm", "No helm aboard")})
	var e := energy(); var enough: bool = e.charge >= (CHARGED if clamped else 0.05); var has: bool = enough and (_helms.is_empty() or _helms[0].powered > 0.3)
	out.append({"key": "power", "label": "Power", "ok": has, "text": "%d%% charged" % int(e.charge * 100.0) if has else (("No charged battery" if e.charge <= 0.001 else "Charging, %d%% of %d%%" % [int(e.charge * 100.0), int(CHARGED * 100.0)]) if not enough else "The helm has no power")})
	var ahead := 0.0; var idle := 0
	for g in _engines:
		if g.dev.ready(): ahead += g.dev.rated() * absf(g.push.dot(_fwd))
		else: idle += 1
	out.append({"key": "thrust", "label": "Thrust", "ok": ahead > 0.0, "text": "%.0f kN ahead%s" % [ahead / 1000.0, "" if idle == 0 else ", %d of %d not wired" % [idle, _engines.size()]] if ahead > 0.0 else ("No thruster pushes fore and aft" if _engines.size() > idle else (_unfitted("thruster", "No thruster fitted") if _engines.is_empty() else "Thrusters are not wired"))})
	var piped := _tanks.filter(func(t: Ballast) -> bool: return t.can_blow()).size()
	out.append({"key": "ballast", "label": "Ballast", "ok": piped > 0, "text": "%d tank%s with air" % [piped, "" if piped == 1 else "s"] if piped > 0 else (_unfitted("ballast", "No ballast tank") if _tanks.is_empty() else "Ballast tanks have no compressed air")})
	out.append({"key": "weight", "label": "Weight", "ok": lead >= 0.0 and _vol > 0.0, "text": ("%.1f t of trim lead fitted" % (lead / 1000.0) if lead >= 0.0 else "%.1f t too heavy. Add sealed volume" % (-lead / 1000.0)) if _vol > 0.0 else "Nothing floats yet"})
	return out

## What the first frame of this kind still wants, or `none` when there is not even a frame.
func _unfitted(kind: String, none: String) -> String:
	for d: Device in structure.devices.values():
		if d.def_id.begins_with(kind) and not d.finished(): return "%s %s" % [d.display_name(), "is not welded shut" if Assembly.missing(d).is_empty() else Assembly.needs_text(d).trim_suffix(".").to_lower()]
	return none

func say(id: String, text: String, kind := "info", every := 6.0) -> void:
	if Sim.time - float(_said.get(id, -1000.0)) < every: return
	_said[id] = Sim.time; Events.toast.emit(text, kind)
func player_aboard() -> bool: return Game.player != null and is_instance_valid(Game.player) and Game.player.get("aboard") == structure

# ------------------------------------------------------------------------------------------------- reading the hull
static func _mid(d: Device) -> Vector3: return d.xform * preload("res://build/device_node.gd").centre(d.def)
static func weight_of(d: Device) -> float:
	var s: Vector3 = d.def.get("size", Vector3.ONE)
	return 260.0 + 15.0 * s.z if d is Ballast else minf(s.x * s.y * s.z, 8.0) * MACHINE_KG

## Works out everything that only changes when something is built, bent or removed.
func survey() -> void:
	if not _dirty: return
	_dirty = false
	var cells := {}; _rooms.clear(); _vol = 0.0; _vol_w = Vector3.ZERO; _lift_cells.clear()
	for c in structure.compartments:
		var mid := Vector3.ZERO
		for q in c.cells: var p := Structure.cell_center(q); mid += p; _lift_cells.append(p); cells[q] = true
		mid /= c.cells.size(); _rooms.append([c, mid]); _vol += c.volume; _vol_w += mid * c.volume
	_fixed_kg = 0.0; _fixed_w = Vector3.ZERO
	for k: Vector4i in structure.panels:
		var m: float = KG.get((structure.panels[k] as Panel3).type, 800.0); _fixed_kg += m; _fixed_w += Structure.face_center(k) * m
		if structure.compartments.is_empty() and k.w == 1: cells[Structure.face_cells(k)[1]] = true      # an open hull is as big as its decks
	_engines.clear(); _tanks.clear(); _docks.clear(); _drills.clear(); _helms.clear(); _stores.clear(); _frames.clear()
	for d: Device in structure.devices.values():
		var m := weight_of(d); _fixed_kg += m; _fixed_w += _mid(d) * m
		if not d.fit.is_empty() and not d.assembly_changed.is_connected(_on_assembly): d.assembly_changed.connect(_on_assembly.bind(d))
		if not d.finished(): _frames[d.uid] = true; continue                      # a frame weighs, and does nothing else
		if d is Thruster: var e := Engine_.new(); e.dev = d; e.push = -d.xform.basis.z.normalized(); e.at = d.xform * Vector3(0, 0, 0.6); _engines.append(e)
		elif d is Ballast: _tanks.append(d); _vol += d.capacity(); _vol_w += _mid(d) * d.capacity()
		elif d is Dock: _docks.append(d)
		elif d is Drill: _drills.append(d)
		elif d is Helm: _helms.append(d)
		elif d.inventory() != null: _stores.append(d)
	if helm == null or not _helms.has(helm): helm = _helms[0] if not _helms.is_empty() else null
	_voice = Vector2.ZERO; var pull := 0.0
	for e in _engines: var w := e.dev.rated(); pull += w; _voice += Vector2(voice(e.dev), e.dev.mod("noise")) * w
	_voice = _voice / pull if pull > 0.0 else Vector2.ONE
	_find_bow(); _measure(cells); _fit_lead(); _weigh_cargo(); _weigh()
	_rid_view = null

func _find_bow() -> void:
	var f := Vector3.ZERO
	if helm: f = -helm.xform.basis.z
	else:
		for e in _engines: f += e.push * e.dev.rated()
	f.y = 0.0
	if f.length() < 0.1: _fwd = Vector3.FORWARD
	elif absf(f.x) > absf(f.z): _fwd = Vector3(signf(f.x), 0, 0)
	else: _fwd = Vector3(0, 0, signf(f.z))

func _measure(cells: Dictionary) -> void:
	_lo = Vector3.ZERO; _hi = Vector3.ONE * Defs.CELL; var first := true; var seen: Array[Dictionary] = [{}, {}, {}]
	for c: Vector3i in cells:
		var a := Vector3(c) * Defs.CELL; var b := a + Vector3.ONE * Defs.CELL
		_lo = a if first else _lo.min(a); _hi = b if first else _hi.max(b); first = false
		seen[0][Vector2i(c.y, c.z)] = true; seen[1][Vector2i(c.x, c.z)] = true; seen[2][Vector2i(c.x, c.y)] = true
	_area = Vector3(maxi(1, seen[0].size()), maxi(1, seen[1].size()), maxi(1, seen[2].size())) * Defs.FACE_AREA
	_low = _lo.y - 0.12; _boxes.clear()
	for e: Array in _merge(cells):
		var s := BoxShape3D.new(); s.size = Vector3(e[1] - e[0] + Vector3i.ONE) * Defs.CELL + Vector3.ONE * 0.2
		_boxes.append([Transform3D(Basis.IDENTITY, (Vector3(e[0]) + Vector3(e[1]) + Vector3.ONE) * 0.5 * Defs.CELL), s])
	for t in _tanks:
		var s := BoxShape3D.new(); s.size = Vector3(0.84, 0.84, 2.15); _boxes.append([t.xform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.1)), s])
		_low = minf(_low, _mid(t).y - 0.42)

## Few big boxes instead of many cells: grow along Z, then X, then Y.
static func _merge(cells: Dictionary) -> Array:
	var left := cells.duplicate(); var out := []; var order: Array = left.keys(); order.sort()
	for c: Vector3i in order:
		if not left.has(c): continue
		var hi := c
		for ax: int in [2, 0, 1]:
			while true:
				var ok := true; var n := hi; n[ax] += 1
				for x in range(c.x, n.x + 1): for y in range(c.y, n.y + 1): for z in range(c.z, n.z + 1):
					if not left.has(Vector3i(x, y, z)): ok = false
				if not ok: break
				hi = n
		for x in range(c.x, hi.x + 1): for y in range(c.y, hi.y + 1): for z in range(c.z, hi.z + 1): left.erase(Vector3i(x, y, z))
		out.append([c, hi])
	return out

## Lead in the keel: weightless and level with dry rooms and half-full tanks.
func _fit_lead() -> void:
	lead = 0.0; _lead_at = Vector3.ZERO
	if _vol <= 0.0: return
	var kg := _fixed_kg; var w := _fixed_w
	for t in _tanks: var k := t.capacity() * 0.5 * Defs.RHO; kg += k; w += _mid(t) * k
	lead = _vol * Defs.RHO - kg
	if lead <= 0.0: return
	var c := _vol_w / _vol; var at := (c * (kg + lead) - w) / lead
	_lead_at = Vector3(clampf(at.x, _lo.x + 0.2, _hi.x - 0.2), _lo.y - 0.05, clampf(at.z, _lo.z + 0.2, _hi.z - 0.2))
	_fixed_kg += lead; _fixed_w += _lead_at * lead

func _weigh_cargo() -> void:
	_cargo_kg = 0.0; _cargo_w = Vector3.ZERO
	for d in _stores:
		var n := 0
		for s in d.inventory().slots: n += int(s.get("count", 0))
		_cargo_kg += n * ITEM_KG; _cargo_w += _mid(d) * n * ITEM_KG
	for n in structure.nets:
		if n.type != Defs.NET_WATER or n.water <= 0.0: continue
		for p in n.ports: var k: float = n.water * Defs.RHO * p[0].port_volume(p[1]) / maxf(n.volume, 1e-6); _cargo_kg += k; _cargo_w += _mid(p[0]) * k

func _weigh() -> void:
	var m := _fixed_kg + _cargo_kg; var w := _fixed_w + _cargo_w; flood_kg = 0.0
	for t in _tanks: var k: float = t.state.water * Defs.RHO; m += k; w += _mid(t) * k
	for e: Array in _rooms:
		var c: Compartment = e[0]
		if c.water < 0.002: continue
		var k := c.water * Defs.RHO; var at: Vector3 = e[1]; at.y = (c.y_min * Defs.CELL + c.level()) * 0.5
		m += k; w += at * k; flood_kg += k
	mass = maxf(m, 500.0); _com = w / mass if m > 0.0 else (_lo + _hi) * 0.5
	_cob = _vol_w / _vol if _vol > 0.0 else _com

# ------------------------------------------------------------------------------------------------- ten times a second
func sim_step(dt: float) -> void:
	if structure == null: return
	survey(); _weigh()
	_slow -= dt; _slower -= dt
	if _slow <= 0.0: _slow = 0.5; _check_hull(); _look_down(); _look_for_docks()
	if _slower <= 0.0:
		_slower = 2.0; _weigh_cargo()
		if _name_board: _name_board.call("sync", self)
		if pilot and has_power() and not clamped and not _dock:
			var e := energy(); var far: float = (helm.state.sheet as Dictionary).get("range_m", 0.0) * e.charge
			if e.charge < 0.05: say("flat", "Battery %d%%. Dead in the water soon. The yard can tow her in." % int(e.charge * 100.0), "bad", 120.0)
			elif e.charge < 0.25 and e.flow > 0.0: say("low", "Battery %d%%. Turn for home.%s" % [int(e.charge * 100.0), " Good for about %d m." % (roundi(far / 50.0) * 50) if far > 50.0 else ""], "warn", 300.0)
	if _dock and _dock.partner() == null: _let_go()
	_run_valves(dt); _guard_pools(dt); _sweep()
	for d in _drills: d.trigger = drilling and has_power() and not clamped
	var work := 0.0
	for e in _engines: work = maxf(work, absf(e.dev.state.throttle))
	throttle = work
	var loud := 0.04 + 0.62 * work * work + (0.22 if _valving else 0.0)
	for d in _drills: if d.active: loud = maxf(loud, 0.9)
	if Sim.time - float(sonar.time) < 1.5: loud = maxf(loud, 0.95)
	if bool(setting("silent", false)): loud *= 0.6
	noise = move_toward(noise, clampf(loud, 0.0, 1.0), dt * (3.0 if loud > noise else 0.4))
	trials.step(dt)
	if _loop:                                             # a boat that runs hums, also at rest; what is bolted to the shaft gives it its voice
		var hum := (0.045 if has_power() and not clamped else 0.0) + work * 0.8
		_loop.volume_db = linear_to_db(clampf(hum * _voice.y, 0.0001, 1.0)); _loop.pitch_scale = (0.7 + 0.5 * work) * _voice.x

func _check_hull() -> void:
	margin = INF; margin_up = INF
	for k: Vector4i in structure.panels:
		var p: Panel3 = structure.panels[k]
		if not p.seals() or p.ruptured or p.def.get("always_open", false): continue
		var c := Structure.face_cells(k); var a: Compartment = structure.cell_comp.get(c[0]); var b: Compartment = structure.cell_comp.get(c[1])
		if a == b: continue
		if a and b:                                        # a bulkhead counts when one side follows the sea through an open floor
			var pa := _has_pool(a)
			if pa == _has_pool(b): continue
			if pa: a = null
			else: b = null
		var at := Structure.face_center(k); var gap := structure.sea_pressure_local(at) - (a if a else b).pressure_at(at.y); var r := p.rating() * clampf(p.hp * 1.6, 0.2, 1.0)
		if (r - gap) / Defs.RHO_G < margin: margin = (r - gap) / Defs.RHO_G; weakest = k
		margin_up = minf(margin_up, (r + gap) / Defs.RHO_G)
	var level := 0
	if player_aboard() or pilot: level = 2 if margin < 2.0 or margin_up < 2.0 else (1 if margin < 14.0 or margin_up < 12.0 else 0)
	if level != _alarm:
		_alarm = level; var up := margin_up < margin
		Events.alarm.emit("sub_hull_%d" % structure.uid, ("%s: room air is too much for this depth" if up else "%s: hull close to its limit") % structure.name if level > 0 else "", level)

func _look_down() -> void:
	var p := structure.xform * Vector3(_cob.x, _low, _cob.z); altitude = p.y - WorldGen.height(p.x, p.z)

# ---- ballast
func _run_valves(dt: float) -> void:
	var live := has_power() and not clamped
	if not live:
		for t in _tanks: t.valve = 0.0
		_valving = false; return
	var quiet: float = 0.4 if bool(setting("silent", false)) else 1.0
	if _dock: _dv = balance / (Defs.RHO_G * 1000.0)
	elif not bool(setting("depth_hold", true)):
		for t in _tanks: t.valve = clampf(stick.y, -1.0, 1.0) * quiet
		_valving = absf(stick.y) > 0.05; return
	var cap := 0.0
	for t in _tanks: cap += t.capacity()
	var dead := 0.03 + 0.03 * cap
	if absf(_dv) > dead: _valving = true
	elif absf(_dv) < dead * 0.35: _valving = false
	var lean := Vector2(_com.x - _cob.x, _com.z - _cob.z); var blown := not _tanks.any(func(t: Ballast) -> bool: return t.can_blow())
	for t in _tanks:
		if not _valving: t.valve = 0.0; continue
		var share := 1.0; var side := Vector2(_mid(t).x - _cob.x, _mid(t).z - _cob.z)
		if lean.length() > 0.03 and side.length() > 0.3:              # empty the heavy side first, fill the light side first
			share = clampf(1.0 - lean.normalized().dot(side.normalized()) * signf(_dv) * minf(1.0, lean.length() * 6.0), 0.0, 1.0)
		t.valve = clampf(-_dv / maxf(0.3 * _tanks.size(), 0.1), -0.25 if blown else -1.0, 1.0) * share * quiet        # what the pumps cannot get out again is not let in
	if _dv < -dead * 2.0 and _tanks.all(func(t: Ballast) -> bool: return not t.can_blow()) and not _tanks.is_empty() and (pilot or player_aboard()): say("air", "Out of ballast air. The pumps lift her, slowly.", "warn", 120.0)

## Blows every tank by hand. Works without power as long as there is air.
func emergency_blow() -> void:
	for t in _tanks: t.emergency = 14.0
	hold_y = minf(-0.5, (structure.xform * _com).y + 400.0); Sfx.play("valve", structure.xform.origin)
	Events.toast.emit("Blowing all ballast." if not _tanks.is_empty() else "There is no ballast to blow.", "warn")

## Feeds blowing air into a room with an open floor, just enough to keep the sea out of it while the boat goes down.
func _guard_pools(dt: float) -> void:
	guard_flow = 0.0
	if not has_power() or not bool(setting("pool_guard", true)) or _tanks.is_empty(): return
	for e: Array in _rooms:
		var c: Compartment = e[0]
		if c.flooded() or c.water < 0.05 or not _has_pool(c): continue
		if c.water_depth() < 0.09: continue                   # a puddle in the pool is right: lower than that, air spills out below
		var y := c.y_min * Defs.CELL + 0.05; var want := structure.sea_pressure_local(Vector3(0, y, 0)) - c.pressure()
		if want <= 0.0: continue
		for t in _tanks:
			if not t.can_blow(): continue
			var n := t.net(1); var mol := minf(want / _kpa_per_mol(c), MACH.orifice(n.pressure(), c.pressure(), 0.003, n.mix) * dt)
			mol = minf(mol, 160.0 * dt); c.add_gas(n.mix.take(mol)); guard_flow += mol / dt; break
static func _kpa_per_mol(c: Compartment) -> float: return Defs.R * c.temp / c.gas_volume()

func _has_pool(c: Compartment) -> bool:
	for q in c.cells:
		if q.y != c.y_min: continue
		var p: Panel3 = structure.panels.get(Vector4i(q.x, q.y - 1, q.z, 1))
		if p and structure.cell_comp.get(q - Vector3i(0, 1, 0)) == null and (p.type == "moonpool" or p.type.begins_with("hatch") and p.open): return true
	return false

# ------------------------------------------------------------------------------------------------- the helm talks to us
## What the pilot does this tick; see Player.begin_control.
func steer(input: Dictionary) -> void:
	stick = input.get("move", Vector3.ZERO); boost = input.get("boost", false); _stick_t = 0.15
	drilling = input.get("primary", false)
	if input.get("secondary", false): ping()
	if clamped and stick.length() > 0.4: say("clamped", "Held by the drydock. Launch it from the marker.", "info", 8.0)

func let_go_of_helm() -> void:
	pilot = null; stick = Vector3.ZERO; boost = false; drilling = false; _anchor = Vector3.INF

func ping() -> void:
	if Sim.time - float(sonar.time) < 3.0 or not has_power(): return
	sonar.time = Sim.time; sonar.origin = structure.xform * _cob; sonar.range = PING_RANGE; sonar.contacts = _contacts(PING_RANGE); sonar.sweep = 0.0
	var r := PackedFloat32Array(); r.resize(RAYS); r.fill(-1.0); sonar.rays = r; _ray_i = 0
	Sfx.play("sonar_ping", structure.xform.origin)

## Distance to rock along each bearing at our depth, a few bearings per step so that a ping never stutters.
func _sweep() -> void:
	if _ray_i >= RAYS: return
	var rays: PackedFloat32Array = sonar.rays; var o: Vector3 = sonar.origin
	for i in 9:
		if _ray_i >= RAYS: break
		var a := TAU * _ray_i / RAYS; var d := Vector2(sin(a), -cos(a)); var r := 6.0; var hit: float = sonar.range
		while r < float(sonar.range):
			if WorldGen.height(o.x + d.x * r, o.z + d.y * r) > o.y: hit = r; break
			r += 3.0 + r * 0.05
		rays[_ray_i] = hit; _ray_i += 1
	sonar.rays = rays; sonar.sweep = float(_ray_i) / RAYS

func _contacts(far: float) -> Array:
	var out := []; var me: Vector3 = structure.xform * _cob
	var add := func(kind: String, name_: String, at: Vector3) -> void:
		var d := at - me
		if d.length() <= far: out.append({"kind": kind, "name": name_, "pos": at, "distance": d.length(), "bearing": fposmod(atan2(d.x, -d.z), TAU), "depth": -at.y})
	var fauna := Game.sys("fauna")
	if fauna and fauna.has_method("nearby"):
		for c in fauna.call("nearby", me, far): if c is Node3D and is_instance_valid(c): add.call("creature", String(str(c.get("creature_id"))).replace("_", " ").capitalize(), (c as Node3D).global_position)
	var sites := Game.sys("sites")
	if sites and sites.has_method("list"):
		for s: Dictionary in sites.call("list"): add.call("site", s.name if s.get("found", false) else "Large metal echo", s.pos)
	for s: Structure in Sim.structures.values():
		if s.kind == "base" and s != Sim.base: continue      # wrecks and stations echo through the sites list, nameless until found
		if s != structure and not s.compartments.is_empty(): add.call("base" if s.kind == "base" else "sub", s.name, s.xform * Structure.cell_center(s.compartments[0].cells[0]))
	for v in WorldGen.vents(): add.call("vent", "Hot water plume", v)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	return out

# ------------------------------------------------------------------------------------------------- sixty times a second
func tick(dt: float) -> void:
	if structure == null: return
	survey()
	starter.step(dt)
	_stick_t -= dt; _bump_t -= dt; _away = maxf(0.0, _away - dt)
	if _stick_t <= 0.0: stick = Vector3.ZERO; boost = false; drilling = false
	if clamped:
		_still()
		if _haul_t < 1.0:
			_haul_t = minf(1.0, _haul_t + dt / 5.0); structure.xform = _haul_from.interpolate_with(_haul_to, smoothstep(0.0, 1.0, _haul_t)); global_place()
			if _haul_t >= 1.0: _read_pose()
		return
	if _dock: _ride(dt); return
	if _magnets(dt): return
	var b := structure.xform.basis; var inv := b.transposed(); var c := structure.xform * _com
	lift = Defs.RHO_G * 1000.0 * _vol * _submerged(c); balance = lift - mass * Defs.G
	var water := _current(c); var v := inv * (velocity - water)
	speed = (inv * velocity).dot(_fwd); climb = velocity.y
	_drive(dt, c); var force := _f; var turn := _m; var lean := _lean
	force += inv * (Vector3(0, balance + _layer(c.y), 0) + _hold_station(c, water))
	if c.y > -9.0: force += inv * Vector3(0, mass * 0.10 * exp(c.y / 4.0) * sin(Sim.time * 1.15), 0)       # swell
	# ---- straight-line motion: thrust explicit, drag implicit, so no speed can make it blow up
	var added := Vector3(0.7, 0.8, 0.25) * _vol * Defs.RHO if absf(_fwd.z) > 0.5 else Vector3(0.25, 0.8, 0.7) * _vol * Defs.RHO
	var cd := CD if absf(_fwd.z) > 0.5 else Vector3(CD.z, CD.y, CD.x)
	for i in 3:
		var m := mass + added[i]; var w := v[i] + force[i] / m * dt
		v[i] = w / (1.0 + (0.5 * Defs.RHO * cd[i] * _area[i] * absf(w) + 60.0 * _area[i]) / m * dt)
	velocity = b * v + water
	# ---- turning
	var ext := _hi - _lo; var iy := (mass + _vol * Defs.RHO * 0.4) * (ext.x * ext.x + ext.z * ext.z) / 12.0
	yaw_rate += turn.y / iy * dt
	var l := maxf(ext.x, ext.z)
	yaw_rate /= 1.0 + (16.0 * ext.y * pow(l, 4.0) * absf(yaw_rate) + 0.12 * iy) / iy * dt
	yaw_rate = clampf(yaw_rate, -0.9, 0.9)
	_rock(dt, turn, lean, ext)
	yaw = wrapf(yaw + yaw_rate * dt, -PI, PI)
	c += velocity * dt
	_put(c)
	_touch(dt)

func _still() -> void: velocity = Vector3.ZERO; yaw_rate = 0.0; tilt_rate = Vector2.ZERO; speed = 0.0; climb = 0.0; _quiet()
func _quiet() -> void: for e in _engines: e.dev.ask = 0.0
## A blow from outside, such as an animal ramming the hull: impulse in N s. Shoves the boat and rocks it; held or mated boats take it in the clamps.
func knock(impulse: Vector3) -> void:
	if structure == null or clamped or _dock: return
	var dv := impulse / maxf(mass, 1.0); var l := structure.xform.basis.transposed() * dv
	velocity += dv; tilt_rate += Vector2(l.z, -l.x) * 0.12; yaw_rate = clampf(yaw_rate + l.x * 0.04, -0.9, 0.9)

func _put(c: Vector3) -> void:
	var b := pose(); structure.xform = Transform3D(b, c - b * _com); global_place()

## Pitch and roll: the righting lever of lift above weight, uneven load, thrust off the centre, and the stops at 20 degrees.
func _rock(dt: float, turn: Vector3, lean: Vector2, ext: Vector3) -> void:
	var up := maxf(lift, mass * Defs.G * 0.5); var arm := maxf(_cob.y - _com.y, RIGHTING); var k := up * arm
	var off := Vector2(_com.x - _cob.x, _com.z - _cob.z)
	if has_power() and bool(setting("level", true)) and off.length() > 1e-4: off -= off.normalized() * minf(off.length(), TRIM_SHIFT)
	var ix := (mass + _vol * Defs.RHO * 0.5) * (ext.y * ext.y + ext.z * ext.z) / 12.0; var iz := (mass + _vol * Defs.RHO * 0.5) * (ext.y * ext.y + ext.x * ext.x) / 12.0
	var m := Vector2(off.y, -off.x) * up + Vector2(turn.x, turn.z) * 0.35
	var a := tilt.length(); var stop := maxf(0.0, a - TILT_MAX * 0.85) * 9.0
	var goal := lean
	for i in 2:
		var inertia := ix if i == 0 else iz; var kk := k * (1.0 + stop)
		var acc := (m[i] - kk * (tilt[i] - goal[i])) / inertia
		tilt_rate[i] = (tilt_rate[i] + acc * dt) / (1.0 + 1.5 * sqrt(kk / inertia) * dt)
	tilt += tilt_rate * dt
	if tilt.length() > TILT_MAX:
		tilt = tilt.normalized() * TILT_MAX; var n := tilt.normalized(); tilt_rate -= n * maxf(0.0, tilt_rate.dot(n))

func _submerged(c: Vector3) -> float:
	if c.y < -(_hi - _lo).length(): return 1.0
	var s := 0.0; var v := 0.0; var h := Defs.CELL * 0.5
	for p in _lift_cells: s += clampf((h - (structure.xform * p).y) / Defs.CELL, 0.0, 1.0) * Defs.CELL_VOL; v += Defs.CELL_VOL
	for t in _tanks: var q := t.capacity(); s += clampf(0.5 - (structure.xform * _mid(t)).y / 0.9, 0.0, 1.0) * q; v += q
	return s / v if v > 0.0 else 1.0

func _current(c: Vector3) -> Vector3:
	var w := Ocean.current(c, Sim.time) * 0.5 * clampf(0.3 + altitude * 0.05, 0.3, 1.0)
	return w * (0.15 if pilot == null and _anchor != Vector3.INF else 1.0)

## A boat nobody steers comes to rest on a layer of denser water instead of creeping away for ever.
func _layer(y: float) -> float:
	if has_power() and bool(setting("depth_hold", true)) or stick != Vector3.ZERO or _vol <= 0.0: _layer_y = INF; return 0.0
	if _layer_y == INF: _layer_y = y
	var most := mass * Defs.G * 0.012; var f := (_layer_y - y) * most * 0.6
	if absf(f) > most: _layer_y = y + signf(_layer_y - y) / 0.6                # dragged through it
	return clampf(f, -most, most) - velocity.y * mass * 0.05

## Small bursts of thrust that keep an unattended boat over its spot.
func _hold_station(c: Vector3, water: Vector3) -> Vector3:
	if pilot != null or not bool(setting("park", true)) or absf(float(setting("cruise", 0.0))) > 1.0 or velocity.length() > 2.5 or helm == null: _anchor = Vector3.INF; return Vector3.ZERO
	if _anchor == Vector3.INF: _anchor = c + velocity * 2.0
	var most := 0.0
	if has_power(): for e in _engines: if e.dev.ready() and e.dev.powered > 0.05: most += e.dev.rated() * 0.3
	var d := _anchor - c; d.y = 0.0
	if d.length() > 12.0: _anchor = c
	var want := (d * 0.05 - Vector3(velocity.x, 0, velocity.z) * 0.5) * mass - water * absf(water.length()) * 500.0
	want = want.limit_length(most)
	var k := want.length() / maxf(most / 0.3, 1.0) if want.length() > most * 0.04 else 0.0      # the thrusters show and pay for it
	for e in _engines: if absf(e.push.y) < 0.5: e.dev.ask = maxf(e.dev.ask, k)
	return want

# ---- helm orders to thruster orders. Leaves force, moment and the wanted lean in _f, _m, _lean, all in hull space.
func _drive(dt: float, c: Vector3) -> void:
	var f := Vector3.ZERO; var m := Vector3.ZERO; _f = f; _m = m; _lean = Vector2.ZERO
	if starter.running():                                 # coughing thrusters push like any other, only hardly
		for e in _engines: if e.dev.powered > 0.02: var p := e.push * e.dev.ask * minf(e.dev.powered, 1.0) * e.dev.rated(); f += p; m += (e.at - _com).cross(p)
		_f = f; _m = m; _dv = 0.0; return
	if not has_power(): _quiet(); _dv = 0.0; return
	var quiet := bool(setting("silent", false)); var most: float = 0.3 if quiet else (1.0 if boost else 0.8)
	var cruise := float(setting("cruise", 0.0)) / 100.0
	if absf(stick.z) > 0.3 and cruise != 0.0 and signf(stick.z) == signf(cruise): helm.settings.cruise = 0.0; cruise = 0.0      # pulling back cancels it
	var ahead := clampf(-stick.z + cruise, -1.0, 1.0) * most
	# heading
	var want := -stick.x * TURN * (0.5 if quiet else 1.0)
	if absf(stick.x) > 0.05: _turning = 6.0
	_turning -= dt
	if _turning > 0.0:                                    # let the swing die out first, then hold what it came to
		if absf(stick.x) <= 0.05 and absf(yaw_rate) < 0.03: _turning = 0.0
		hold_heading = heading(); helm.settings.heading = roundf(rad_to_deg(hold_heading))
	elif bool(setting("heading_hold", true)): want = clampf(angle_difference(hold_heading, heading()) * 0.7, -0.25, 0.25)
	var ext := _hi - _lo; var iy := (mass + _vol * Defs.RHO * 0.4) * (ext.x * ext.x + ext.z * ext.z) / 12.0
	var need := iy * clampf((want - yaw_rate) * 1.6, -0.5, 0.5); var direct := 0.0; var swing := 0.0; var far := 0.1
	if _arms.size() != _engines.size(): _arms.resize(_engines.size())
	for i in _engines.size():
		var e := _engines[i]; var arm := (e.at - _com).cross(e.push).y; _arms[i] = arm; far = maxf(far, absf(arm))
		if absf(e.push.y) < 0.5 and e.dev.powered > 0.05: direct += absf(arm) * e.dev.rated() * 0.8; swing += e.dev.rated() * 0.12 * absf((e.at - _com).dot(e.push))
	var through := (structure.xform.basis.transposed() * (velocity - _current(c))).dot(_fwd)
	var fin := 0.5 * Defs.RHO * through * absf(through) * 0.02 * _area.y * maxf(ext.x, ext.z) * 0.5
	var turn := clampf(need / maxf(direct + swing + absf(fin), 1.0), -1.0, 1.0)
	m.y += turn * (swing + absf(fin))                                            # swivelling nozzles and rudders
	# depth
	var up_cap := 0.0; var down_cap := 0.0
	for e in _engines:
		if absf(e.push.y) < 0.5 or e.dev.powered < 0.05: continue
		up_cap += e.dev.rated(e.push.y > 0.0); down_cap += e.dev.rated(e.push.y < 0.0)
	var lift_ask := stick.y * most; var lean := Vector2.ZERO; var side := _fwd.cross(Vector3.UP)
	if bool(setting("depth_hold", true)):
		var vy := velocity.y; var alone := up_cap + down_cap <= 0.0                     # on ballast alone every shove costs air: go gently
		var rate := HEAVE * (1.5 if boost else (0.5 if quiet else 1.0)) * (0.65 if alone else 1.0); var goal := stick.y * rate
		if absf(stick.y) > 0.05: _diving = 7.0
		_diving -= dt
		if _diving > 0.0:
			if absf(stick.y) <= 0.05 and absf(vy) < 0.12: _diving = 0.0
			hold_y = c.y; helm.settings.depth = clampf(roundf(-hold_y), 1.0, 1100.0)
		else: goal = clampf((hold_y - c.y) * 0.4, -rate, rate)
		hold_y = minf(hold_y, _com.y - _hi.y + 0.7)
		if grounded and hold_y < c.y: hold_y = c.y; goal = maxf(goal, 0.0)
		var mv := mass + 0.8 * _vol * Defs.RHO
		var pull := mv * clampf((goal - vy) * 0.8, -0.2 if alone else -0.45, 0.2 if alone else 0.45) + 0.5 * Defs.RHO * CD.y * _area.y * goal * absf(goal)
		var rest := pull - balance; var cap := up_cap if rest > 0.0 else down_cap
		lift_ask = clampf(rest / cap, -1.0, 1.0) * maxf(most, 0.5) if cap > 0.0 else 0.0
		_dv = (balance - (pull - clampf(pull, -0.7 * down_cap, 0.7 * up_cap))) / (Defs.RHO_G * 1000.0)
		var planes := clampf(goal / maxf(absf(through), 1.2), -0.3, 0.3) * clampf(absf(through) - 0.6, 0.0, 1.0) * signf(through)
		lean = Vector2(side.x, side.z) * planes
	lean -= Vector2(_fwd.x, _fwd.z) * clampf(yaw_rate * through * 0.10, -0.12, 0.12)          # leans into a turn
	for i in _engines.size():
		var e := _engines[i]; var t := 0.0
		if absf(e.push.y) > 0.5: t = lift_ask * signf(e.push.y)
		else:
			var steer_ := turn * _arms[i] / far if far > 0.25 else 0.0; var go := ahead * e.push.dot(_fwd)
			t = clampf(go, -1.0 + absf(steer_) * 0.6, 1.0 - absf(steer_) * 0.6) + steer_
		e.dev.ask = move_toward(e.dev.ask, clampf(t, -1.0, 1.0) if e.dev.ready() else 0.0, dt * 1.8)
		if e.dev.powered > 0.02 and e.dev.ready():
			var a := e.dev.ask * minf(e.dev.powered, 1.0); var p := e.push * a * e.dev.rated(a >= 0.0)
			f += p; m += (e.at - _com).cross(p)
	_f = f; _m = m; _lean = lean

# ---- touching things
func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state if is_inside_tree() else null
## Our own plates and machines, which the hull must not bump into. Read again whenever the view gains or loses a node.
func _own_rids() -> Array[RID]:
	var v := structure.body
	if v != _rid_view or (v and v.get_child_count() != _rid_n):
		_rids.clear(); _rid_view = v; _rid_n = v.get_child_count() if v else 0
		if _rid_view: for n in _rid_view.find_children("*", "CollisionObject3D", true, false): _rids.append((n as CollisionObject3D).get_rid())
	return _rids

func _touch(_dt: float) -> void:
	grounded = false
	var push := Vector3.ZERO; var hit := Vector3.ZERO; var worst := 0.0; var way := Vector3.UP
	var sp := _space(); var tr := Game.sys("terrain"); var solid: bool = tr != null and tr.has_method("is_solid_at") and tr.call("is_solid_at", structure.xform * _com)
	if sp and (solid or altitude < 60.0 or tr == null):
		_query.collision_mask = Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE | Defs.L_RESOURCE; _query.exclude = _own_rids()
		for e: Array in _boxes:
			_query.shape = e[1]; _query.transform = structure.xform * (e[0] as Transform3D)
			var pts := sp.collide_shape(_query, 10)
			for i in range(0, pts.size() - 1, 2):
				var d := pts[i + 1] - pts[i]; var l := d.length()
				if l < 0.002: continue
				var n := d / l; var more := l - push.dot(n)
				if more > 0.0: push += n * more
				if l > worst: worst = l; hit = pts[i + 1]; way = n
	if not solid:                                             # no collider out here: ask the seabed itself
		for i in 5:
			var q := structure.xform * Vector3([_lo.x, _hi.x, _lo.x, _hi.x, _cob.x][i], _low, [_lo.z, _lo.z, _hi.z, _hi.z, _cob.z][i]); var g := WorldGen.height(q.x, q.z) - q.y
			if g > 0.0:
				if g - push.y > 0.0: push.y += g - push.y
				if g > worst: worst = g; hit = q; way = WorldGen.normal(q.x, q.z)
	if worst <= 0.0: return
	push = push.limit_length(0.25)
	structure.xform.origin += push; global_place()
	var n := push.normalized() if push.length() > 0.004 else way; var arm := hit - structure.xform * _com
	grounded = n.y > 0.6
	var spin := structure.xform.basis * Vector3(tilt_rate.x, 0, tilt_rate.y) + Vector3(0, yaw_rate, 0); var vn := (velocity + spin.cross(arm)).dot(n)
	if vn < 0.0:
		var into := velocity.dot(n)
		if into < 0.0: velocity -= n * into * 1.05
		var kick := arm.cross(n) * -vn; yaw_rate += clampf(kick.y * 0.03, -0.12, 0.12)
		var loc := structure.xform.basis.transposed() * kick; tilt_rate += Vector2(clampf(loc.x * 0.02, -0.08, 0.08), clampf(loc.z * 0.02, -0.08, 0.08))
		if -vn > BUMP and _bump_t <= 0.0: _bump_t = 0.4; _crash(hit, -vn)
	if grounded and pilot == null: velocity.x *= 0.94; velocity.z *= 0.94; yaw_rate *= 0.94

## Hard contact bends the plates that took it, on both sides.
func _crash(at: Vector3, v: float) -> void:
	var dmg := clampf((v - BUMP) * 0.12, 0.0, 0.9)
	for s: Structure in Sim.structures.values():
		if s != structure and s.panels.is_empty(): continue
		var l := s.to_local(at); var best := 1.9 if s != structure else INF; var key := Vector4i.MAX
		for k: Vector4i in s.panels:
			var f := Structure.face_cells(k)
			if s.cell_comp.has(f[0]) == s.cell_comp.has(f[1]): continue
			var d := Structure.face_center(k).distance_to(l)
			if d < best: best = d; key = k
		if key != Vector4i.MAX: s.damage_panel(key, dmg)
	Sfx.play("creak_big", at)
	if player_aboard() and Game.player.has_method("shake"): Game.player.shake(clampf(v * 0.12, 0.1, 0.7))
	if v > 2.4 and (player_aboard() or pilot): say("crash", "Hull hit at %.1f m/s." % v, "bad" if dmg > 0.35 else "warn", 1.5)

# ------------------------------------------------------------------------------------------------- docking
## Where the hull must be for `own` to sit on `other`, `gap` metres off.
static func mating_pose(own: Dock, other: Dock, gap := 0.0) -> Transform3D:
	var to := other.structure.xform * other.face() * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, gap))
	return to * own.face().affine_inverse()

func _look_for_docks() -> void:
	dock_view = {}
	if clamped or _dock or _docks.is_empty(): return
	var best := MAGNETS * 2.5
	for s: Structure in Sim.structures.values():
		if s == structure or s.compartments.is_empty(): continue
		var o := s.to_local(structure.xform * _cob)
		if o.distance_to(Structure.cell_center(s.compartments[0].cells[0])) > 400.0: continue
		for d: Device in s.devices.values():
			if not d is Dock or not (d as Dock).free_to_mate(): continue
			var w := s.xform * (d as Dock).face()
			for m in _docks:
				if not m.free_to_mate(): continue
				var mine := structure.xform * m.face(); var dist := mine.origin.distance_to(w.origin)
				if dist < best: best = dist; dock_view = {"own": m, "other": d, "distance": dist}
	if dock_view.is_empty(): return
	_aim_of_dock()

func _aim_of_dock() -> void:
	var w: Transform3D = dock_view.other.structure.xform * dock_view.other.face(); var mine: Transform3D = structure.xform * dock_view.own.face(); var l := w.affine_inverse() * mine.origin
	dock_view.distance = mine.origin.distance_to(w.origin); dock_view.side = l.x; dock_view.up = l.y; dock_view.out = l.z
	dock_view.angle = rad_to_deg(mine.basis.z.angle_to(-w.basis.z)); dock_view.pulling = false

## Collars that face each other pull the boat in, unless the pilot pulls harder. True while they have hold of it.
func _magnets(dt: float) -> bool:
	if dock_view.is_empty() or _away > 0.0 or not is_instance_valid(dock_view.other) or dock_view.other.structure == null or not dock_view.other.free_to_mate(): return false
	_aim_of_dock()
	if stick.length() > 0.35: _push_t = 1.0
	_push_t -= dt
	var reach := MAGNETS if dock_view.own.powered > 0.05 or dock_view.other.powered > 0.05 else 2.5
	if _push_t > 0.0 or dock_view.distance > reach or dock_view.angle > 75.0 or dock_view.out < -0.3 or velocity.length() > 2.2: return false
	dock_view.pulling = true; _quiet(); grounded = false; _anchor = Vector3.INF
	var side := Vector2(dock_view.side, dock_view.up).length()
	var gap := 0.04 if side < 0.12 and dock_view.angle < 2.5 else maxf(1.1, minf(dock_view.out, 2.0))
	var goal := mating_pose(dock_view.own, dock_view.other, gap); var c := structure.xform * _com; var to := goal * _com - c
	velocity = velocity.move_toward((to * 0.8).limit_length(0.8), 0.9 * dt)
	var g := goal.basis; var turn := angle_difference(yaw, atan2(g.z.x, g.z.z))
	yaw_rate = move_toward(yaw_rate, clampf(turn * 0.9, -0.3, 0.3), 0.35 * dt)
	tilt = tilt.move_toward(Vector2.ZERO, 0.06 * dt * (1.0 + tilt.length() * 20.0)); tilt_rate = Vector2.ZERO
	yaw = wrapf(yaw + yaw_rate * dt, -PI, PI); speed = 0.0; climb = velocity.y
	_put(c + velocity * dt); _touch(dt)
	if gap < 0.1 and to.length() < 0.07 and absf(turn) < 0.02: _mate(dock_view.own, dock_view.other)
	return true

func _mate(own: Dock, other: Dock) -> void:
	own.mate(other)
	_grip(own)
	Sfx.play("hatch", structure.xform * own.face().origin); Events.docked.emit(self, other.structure)
	say("docked", "Docked to %s." % other.structure.name, "good", 0.5)

func _grip(own: Dock) -> void:
	_dock = own; dock_view = {}; velocity = Vector3.ZERO; yaw_rate = 0.0; tilt_rate = Vector2.ZERO; _still()
	var o := own.partner(); _dock_rel = o.structure.xform.affine_inverse() * mating_pose(own, o, 0.02)
	_dock_from = o.structure.xform.affine_inverse() * structure.xform; _dock_ease = 0.0; _push_t = 0.0

## Moves with whatever it is docked to.
func _ride(dt: float) -> void:
	var o := _dock.partner()
	if o == null: _let_go(); return
	if _dock_ease < 1.0: _dock_ease = minf(1.0, _dock_ease + dt / 0.7)
	structure.xform = o.structure.xform * (_dock_from.interpolate_with(_dock_rel, smoothstep(0.0, 1.0, _dock_ease)) if _dock_ease < 1.0 else _dock_rel)
	lift = Defs.RHO_G * 1000.0 * _vol; balance = lift - mass * Defs.G; speed = 0.0; climb = 0.0
	if _dock_ease < 1.0: global_place(); _read_pose()
	elif o.structure.kind == "sub": global_place()
	if _dock.casting() and _dock.ready_to_part(): _let_go(); return
	# leaning on the stick for a moment casts off
	if stick.length() > 0.5 and not _dock.casting():
		_push_t += dt
		if _push_t > 1.2: _push_t = 0.0; cast_off()
	elif not _dock.casting(): _push_t = 0.0

func cast_off_progress() -> float: return clampf(_push_t / 1.2, 0.0, 1.0) if _dock and not _dock.casting() else 0.0

## Shuts both doors and lets go. Returns "" or the reason why not.
func cast_off() -> String:
	if _dock == null: return "Not docked"
	var why := _dock.cast_off()
	if why != "": say("cast", why + ".", "warn", 2.0)
	return why

func _let_go() -> void:
	var d := _dock; _dock = null
	var n := (structure.xform.basis * d.xform.basis.z) if d and d.structure else Vector3.ZERO
	if d: d.part()
	_read_pose(); velocity = -n * 0.7; yaw_rate = 0.0; tilt_rate = Vector2.ZERO; _away = 9.0; _push_t = 0.0; _anchor = Vector3.INF; hold_y = (structure.xform * _com).y
	Sfx.play("hatch", structure.xform.origin); Events.undocked.emit(self)

# ------------------------------------------------------------------------------------------------- drydock and saving
func clamp_to(marker: int) -> void:
	keel = marker
	if not clamped: clamped = true; _still(); _read_pose()
## Lowered gently into the clamps of a drydock.
func haul(to: Transform3D, marker: int) -> void: _haul_to = to; _haul_from = structure.xform; _haul_t = 0.0; keel = marker; clamped = true; stick = Vector3.ZERO
func launch() -> void:
	clamped = false; keel = 0; _dirty = true; survey(); _weigh(); _read_pose(); hold_heading = heading(); _anchor = Vector3.INF
	if helm: helm.settings.heading = roundf(rad_to_deg(hold_heading)); helm.settings.depth = clampf(roundf(depth()), 1.0, 1000.0)
	Events.built.emit("sub", structure.name, structure)
	Sfx.play("creak_2", structure.xform.origin)

func to_data() -> Dictionary:
	return {"haul": _haul_to if _haul_t < 1.0 else null, "v": velocity, "yaw": yaw, "tilt": tilt, "clamped": clamped, "keel": keel, "hold_y": hold_y, "heading": hold_heading, "dock": _dock.uid if _dock else 0}
func from_data(d: Dictionary) -> void:
	if d.get("haul") is Transform3D: structure.xform = d.haul; global_place()       # saved while being lowered: it has arrived
	survey(); _weigh(); _read_pose()
	velocity = d.get("v", Vector3.ZERO); clamped = d.get("clamped", false); keel = d.get("keel", 0); hold_y = d.get("hold_y", hold_y); hold_heading = d.get("heading", hold_heading)
	var own: Device = structure.devices.get(d.get("dock", 0))
	if own is Dock and (own as Dock).partner() != null: _grip(own); _dock_ease = 1.0; (own as Dock).relink()
