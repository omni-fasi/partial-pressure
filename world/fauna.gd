extends Node3D
## Who lives where. Keeps a bounded number of animals around the camera, lets them think, and decides when something dangerous turns up.
##   nearby(pos, radius) -> Array of Creature     noise_at(pos, loudness 0..1, seconds): anything loud may call this
##   heard(pos) used by the hunters               threats() -> Array of dangerous animals about
## Rules the player can learn: coursers (shelf) hate light in the face; harkers (deep) come to sound and lamps and avoid flares;
## the tenant (near KESTREL) puts its lights out before it strikes, and quiet makes it stop. Nothing dangerous near the base on day one.
## Hunters about when the game is saved come back after loading, calm and at a distance. In the dark, `light` (living_light.gd) adds
## plankton that sparks round anything moving and the odd light far off.
## The caves and the town have life of their own (`caves`: cave_life.gd, `town`: town_life.gd); inside a cave nothing from the
## open sea is added and no hunter is sent.
##   life_list() -> Array of {id, name, where, scanned} for the journal: every animal and plant, and whether it has been scanned.
const Models := preload("res://world/creatures/animal_models.gd")
const School := preload("res://world/creatures/school.gd")
const LivingLight := preload("res://world/creatures/living_light.gd")
const Swarm := preload("res://world/creatures/swarm.gd")
const CaveLife := preload("res://world/creatures/cave_life.gd")
const TownLife := preload("res://world/creatures/town_life.gd")
const Plants := preload("res://world/creatures/plant_models.gd")
const SCRIPTS := {"fish": preload("res://world/creatures/fish.gd"), "jelly": preload("res://world/creatures/jelly.gd"), "crab": preload("res://world/creatures/crab.gd"), "sitter": preload("res://world/creatures/sitter.gd"),
	"drover": preload("res://world/creatures/drover.gd"), "courser": preload("res://world/creatures/courser.gd"), "harker": preload("res://world/creatures/harker.gd"), "tenant": preload("res://world/creatures/tenant.gd"),
	"cave_eel": preload("res://world/creatures/cave_eel.gd"), "room_fish": preload("res://world/creatures/room_fish.gd"), "octopus": preload("res://world/creatures/octopus.gd"),
	"isopod": preload("res://world/creatures/isopod.gd"), "angler": preload("res://world/creatures/angler.gd"), "chain": preload("res://world/creatures/siphonophore.gd")}
## kind script, hp, r/l collider, food items, speed [calm, fast], low/high height above ground, shy = how easily it bolts, beat = tail speed
const INFO := {
	"bass": {"kind": "fish", "name": "Ledge bass", "note": "Keeps one ledge and patrols it. Comes over to look at lamps. Two meals on it.", "hp": 22.0, "r": 0.11, "l": 0.62, "food": 2, "speed": [0.55, 4.2], "low": 0.6, "high": 3.2, "shy": 0.9, "nosy": true, "beat": 4.0},
	"perch": {"kind": "fish", "name": "Rust perch", "note": "Lives in the weed. Trusts anything that moves slowly, which is a mistake.", "hp": 10.0, "r": 0.09, "l": 0.38, "food": 1, "speed": [0.45, 4.6], "low": 0.4, "high": 2.0, "shy": 0.75, "nosy": true, "beat": 5.0},
	"rattail": {"kind": "fish", "name": "Rattail", "note": "Hangs head down over the mud and waits for things to die. Watery, but food.", "hp": 14.0, "r": 0.09, "l": 0.6, "food": 1, "speed": [0.3, 2.8], "low": 0.35, "high": 1.6, "shy": 0.7, "nosy": true, "beat": 2.6},
	"ray": {"kind": "fish", "name": "Sail ray", "note": "Nearly three metres across and afraid of everything. Glides on the tide to save effort.", "hp": 70.0, "r": 0.30, "l": 1.4, "food": 3, "speed": [1.1, 4.4], "low": 1.4, "high": 6.0, "shy": 1.2, "beat": 1.6, "wing": 0.36},
	"crab": {"kind": "crab", "name": "Ballast crab", "note": "Wedges itself under rocks when the tide runs. Mostly shell. Not worth the work.", "hp": 18.0, "r": 0.2},
	"vent_crab": {"kind": "crab", "name": "Vent crab", "note": "Blind. Feels heat through its back and stays on the right side of boiling. Where it stops, so should you.", "hp": 14.0, "r": 0.2, "size": 0.85},
	"bell_jelly": {"kind": "jelly", "name": "Bell jelly", "note": "Drifts with the tide. Its sting does not reach through a suit.", "hp": 6.0, "r": 0.28, "shadow": false},
	"crown_jelly": {"kind": "jelly", "name": "Crown jelly", "note": "Flashes when something touches it, to call whatever eats the thing that touched it. Go around.", "hp": 8.0, "r": 0.24, "shadow": false},
	"sitter": {"kind": "sitter", "name": "Lantern sitter", "note": "Sits on the bottom and lets dinner come to the light. A small green light that does not move is not a lamp. Keep three metres off.", "hp": 60.0, "r": 0.24, "l": 0.7, "food": 1, "shadow": false},
	"drover": {"kind": "drover", "name": "Drover", "note": "Twenty-six metres of filter. Heard minutes before it is seen. Follows the slope between feeding grounds and does not mind company.", "hp": 5000.0, "r": 2.1},
	"courser": {"kind": "courser", "name": "Grey courser", "note": "Curious first, hungry second. Circles closer each round. Shine a lamp in its face or hit it, and it leaves.", "hp": 150.0, "r": 0.27, "l": 2.9, "food": 4, "threat": true},
	"harker": {"kind": "harker", "name": "Harker", "note": "No eyes. Two drums behind the jaw. Comes to tools, engines, running machines and warm lamps. A still diver in the dark is not there. Will not cross a burning flare.", "hp": 280.0, "r": 0.3, "food": 5, "threat": true, "balls": [[0, 0.24], [1, 0.27], [2, 0.29], [4, 0.28], [6, 0.24], [9, 0.20], [13, 0.15]]},
	"tenant": {"kind": "tenant", "name": "The tenant", "note": "Length not established. The lamps along its side go out before it strikes. Stopping the engines has worked. It was here before the station.", "hp": 6000.0, "r": 2.0, "threat": true, "balls": [[0, 1.2], [1, 1.8], [2, 2.0], [4, 2.0], [6, 1.9], [9, 1.6], [12, 1.4], [16, 1.0]]},
	"shiner": {"kind": "school", "name": "Shelf shiner", "note": "Swims in hundreds. When the school balls up and goes quiet, look behind you.", "hp": 1.0},
	"chromis": {"kind": "school", "name": "Reef chromis", "note": "Sleeps in the coral, argues all day.", "hp": 1.0},
	"lampfish": {"kind": "school", "name": "Lampfish", "note": "Each one carries its own light, so that from below there is no shadow.", "hp": 1.0},
	"cave_shrimp": {"kind": "swarm", "name": "Blind shrimp", "note": "White, eyeless, a few centimetres long. Hangs in the still water of caves by the thousand. A lamp means nothing to it; a kick in the water scatters it.", "hp": 1.0, "extent": Vector3(1.6, 0.7, 1.6), "drift": 0.10},
	"cave_fish": {"kind": "swarm", "name": "Ghostfish", "note": "No eyes and no colour. Feels the water move and keeps out of its way. Lives on what falls into the cave, and on the shrimp.", "hp": 1.0, "extent": Vector3(2.6, 0.9, 2.6), "drift": 0.16},
	"cave_eel": {"kind": "cave_eel", "name": "Crevice eel", "note": "Lives in a crack in the cave wall and never leaves it. Its eyes throw a lamp back: two green points in the rock. Do not pass within two metres of the crack.", "hp": 90.0, "r": 0.12, "l": 2.1, "food": 2},
	"grouper": {"kind": "room_fish", "name": "Haldane grouper", "note": "Moved into the flooded rooms after the town was left. Fat, slow and curious; comes to the door to look at a lamp. Three meals on it.", "hp": 60.0, "r": 0.16, "l": 1.1, "food": 3, "speed": [0.35, 2.4], "low": 0.8, "high": 3.0, "shy": 0.5, "nosy": true, "beat": 2.2},
	"octopus": {"kind": "octopus", "name": "Den octopus", "note": "Has taken a room in Haldane and filled it with whatever it could carry. Goes pale when watched and leaves by the far corner when reached for.", "hp": 30.0, "r": 0.16, "food": 1},
	"siphonophore": {"kind": "chain", "name": "Chain siphonophore", "note": "A colony, not an animal: twelve metres of bells, stomachs and lit lines drifting below three hundred metres. Its sting does not reach through a suit.", "hp": 40.0, "r": 0.25, "shadow": false, "balls": [[0, 0.3], [4, 0.18], [9, 0.15], [15, 0.15], [21, 0.12]]},
	"isopod": {"kind": "isopod", "name": "Giant isopod", "note": "A woodlouse as long as a forearm. Walks the trench floor looking for the dead. Raw fish left on the bottom brings them in from twenty metres.", "hp": 35.0, "r": 0.2},
	"angler": {"kind": "angler", "name": "Black angler", "note": "Thirty centimetres of mouth under a lit rod. Eats what comes to the light. Too small to matter to a diver, and the eeriest thing down here.", "hp": 8.0, "r": 0.09, "l": 0.3, "shadow": false, "low": 3.0, "high": 14.0},
}
## Where each kind lives, for the journal. Plants that grow only in one place are listed too.
const WHERE := {"bass": "Shelf and slope ledges", "perch": "Shelf weed", "rattail": "Mud of the slope and the plain", "ray": "Shelf and slope, open water",
	"crab": "Shelf and slope rocks", "vent_crab": "Vent field and warm lava tubes", "bell_jelly": "Shelf and slope, drifting", "crown_jelly": "Plain, wall and trench, drifting",
	"sitter": "Plain, wall and trench floor", "drover": "Slope and plain, passing through", "courser": "Shelf and slope", "harker": "Below 175 metres",
	"tenant": "Near KESTREL, below 640 metres", "shiner": "Shelf and slope", "chromis": "Shelf reefs", "lampfish": "Plain and deeper",
	"cave_shrimp": "Caves: the Sink, the lava tubes, the Fissure", "cave_fish": "Caves: the Sink and the Fissure", "cave_eel": "Cracks in the walls of the Sink and the Fissure",
	"grouper": "Flooded rooms of Haldane", "octopus": "A room in Haldane", "siphonophore": "Wall and trench, below 300 metres", "isopod": "Trench floor",
	"angler": "Plain, wall and trench, a few metres off the bottom",
	"kelp": "Shelf", "kelp_low": "Shelf and upper slope", "fan": "Shelf and slope reefs", "stag": "Shelf reefs", "plate": "Shelf reefs", "tubes": "Shelf and slope, and the roofs of Haldane",
	"barrel": "Shelf and slope, and the roofs of Haldane", "anemone": "Everywhere there is rock, and the hulls of Haldane", "grass": "Shelf sand", "weed": "Shelf and slope",
	"whip": "Slope", "lily": "Slope, plain and wall", "glass": "Slope to the trench", "pen": "Plain and trench mud", "stalk": "Plain, wall and trench",
	"worms": "Round the vents and in the warm lava tubes", "bone_fern": "Wall and trench", "glow_worms": "Cave roofs: the Sink and the Fissure",
	"bacteria": "Vents, warm lava tubes and cold seeps", "mussels": "Cold seeps on the plain", "glass_reef": "The wall, 330 to 760 metres", "plume": "Hulls of Haldane"}
## Most of each kind around the diver, per biome.
const AMBIENT := {
	&"shelf": {"shiner": 2, "chromis": 2, "bass": 4, "perch": 5, "bell_jelly": 5, "ray": 1, "crab": 5},
	&"slope": {"shiner": 1, "chromis": 1, "bass": 3, "ray": 2, "bell_jelly": 5, "crab": 3, "rattail": 2},
	&"plain": {"lampfish": 2, "rattail": 5, "crown_jelly": 6, "sitter": 2, "vent_crab": 1, "angler": 1},
	&"vents": {"vent_crab": 8, "rattail": 3, "lampfish": 2, "crown_jelly": 4, "angler": 1},
	&"wall": {"lampfish": 3, "crown_jelly": 7, "rattail": 2, "sitter": 2, "siphonophore": 1, "angler": 1},
	&"trench": {"lampfish": 2, "crown_jelly": 6, "sitter": 3, "rattail": 4, "siphonophore": 1, "angler": 2, "isopod": 3},
}
const MAX_CREATURES := 30                      ## hard cap, schools and hunters included
const SCHOOL_SIZE := {"shiner": 130, "chromis": 60, "lampfish": 90}
const SWARM_SIZE := {"cave_shrimp": 170, "cave_fish": 26}
const DAY_ONE_KEEP := 170.0                    ## no hunters while the diver is this close to the base on the first day
const HULL_KEEP := 34.0                        ## hunters never appear closer to a base than this

var creatures: Array = []                      ## every Creature and school alive
var eye := Vector3(0, -20, 0)
var sight := 40.0                              ## metres the diver can see in this water
var flow := Vector3.ZERO
var seen := {}                                 ## species met, saved
var _said := {}                                ## hints given, saved
var _diver: Node3D
var _frights: Array = []                       ## [position, radius]
var _hulls: Array = []                         ## [Structure, inverse transform, world centre, radius]
var _sounds: Array = []                        ## [position, loudness, kind, Structure or null]
var _events: Array = []                        ## [position, loudness, seconds left]
var _sub_was := {}                             ## uid -> [position, speed]
var _machines := {}                            ## uid -> [loudness, local position]
var _next := {"courser": 260.0, "harker": 90.0, "tenant": 0.0, "drover": 330.0}      ## Sim.time when the next one may come
var _biome := &"shelf"
var _pop_t := 0.0
var _sense_t := 0.0
var _slow_t := 0.0
var _scan := 0
var _frame := 0
var _halos := {}
var _kestrel := Vector3.INF
var _near_station := 0.0
var _haze_mats: Array[ShaderMaterial] = []
var cost_usec := 0.0                           ## smoothed time one frame of this system takes
var light: Node3D                              ## plankton sparks and far lights in the dark
var caves: Node                                ## cave_life.gd
var town: Node                                 ## town_life.gd
var scanning := false                          ## the diver has the scanner in hand: swarms and cave growth lend it something to hit
var scanned := {}                              ## id -> true, everything the scanner has named, saved
var in_cave := false                           ## the diver is inside a cave

func _ready() -> void:
	process_physics_priority = 10
	for id: String in INFO: Models.get_model(id)
	for id in ["bell_jelly", "crown_jelly"]: _haze_mats.append(Models.get_model(id).mat)
	light = LivingLight.new(); light.fauna = self; light.name = "LivingLight"; add_child(light)
	caves = CaveLife.new(); caves.fauna = self; caves.name = "CaveLife"; add_child(caves)
	town = TownLife.new(); town.fauna = self; town.name = "TownLife"; add_child(town)
	Events.game_saving.connect(_save); Events.game_loading.connect(_load); Events.scanned.connect(_on_scanned)
	Events.explosion.connect(func(p: Vector3, _e: float) -> void: noise_at(p, 1.0, 12.0))
	Events.panel_ruptured.connect(func(s: Structure, k: Vector4i) -> void: noise_at(s.to_world(Structure.face_center(k)), 0.9, 10.0))
func start(_is_new: bool) -> void:
	_read_world(0.0); eye = _viewpoint(); _slow(); _next.drover = randf_range(300.0, 420.0)
	for i in 26: _populate(true)

func _viewpoint() -> Vector3:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	if c: return c.global_position
	return Game.player.global_position if Game.player and is_instance_valid(Game.player) else eye

# ------------------------------------------------------------------------------------------------- every tick
func _physics_process(dt: float) -> void:
	if Game.state == Game.State.PAUSED: return
	var t0 := Time.get_ticks_usec(); _frame += 1
	eye = _viewpoint(); _read_world(dt); _slow_t -= dt
	if _slow_t <= 0.0: _slow_t = 0.8; _slow()
	_pop_t -= dt
	if _pop_t <= 0.0: _pop_t = 0.35; _populate(false)
	for i in range(creatures.size() - 1, -1, -1):
		var c = creatures[i]; c.debt += dt; c.skip -= 1
		if c.skip > 0: continue
		c.dist = c.global_position.distance_to(eye); var rate := 1 if c.dist < 24.0 else (2 if c.dist < 55.0 else 5); c.skip = rate
		c.tick(minf(c.debt, 0.15)); c.debt = 0.0
		c.set_solid(c.dist < 30.0)
		if c.leaving and c.fade <= 0.01: creatures.remove_at(i); c.queue_free()
	cost_usec = lerpf(cost_usec, Time.get_ticks_usec() - t0, 0.03)

func _read_world(dt: float) -> void:
	flow = flow.lerp(Ocean.current(eye, Sim.time), minf(1.0, dt * 0.5 + 0.001)); var p := Game.player; _diver = null; _frights.clear()
	if p and is_instance_valid(p) and not p.get("dead") and p.get("aboard") == null:
		var m: Medium = p.get("medium")
		if (m == null or (m.comp == null and m.wet)) and p.global_position.y < 1.0: _diver = p
	if _diver:
		var v: float = (_diver.velocity as Vector3).length() if "velocity" in _diver else 0.0; var n: float = _diver.get("noise") if _diver.get("noise") != null else 0.0
		var r := maxf((v - 1.9) * 2.2, (n - 0.30) * 12.0)
		if r > 0.0: _frights.append([_diver.global_position + Vector3.UP * 0.7, 1.4 + minf(r, 6.0)])
	scanning = _diver != null and _diver.has_method("held") and str((_diver.held() as Dictionary).get("id", "")) == "scanner"
	_hulls.clear()
	for s: Structure in Sim.structures.values():
		if s.cell_comp.is_empty(): continue
		var b: Vector4 = _bounds.get(s.uid, Vector4(0, 0, 0, 8)); var at := s.xform * Vector3(b.x, b.y, b.z)
		if at.distance_squared_to(eye) > 40000.0: continue
		_hulls.append([s, s.xform.affine_inverse(), at, b.w])
		if s.kind == "sub" and _sub_was.has(s.uid) and _sub_was[s.uid][1] > 0.8: _frights.append([at, b.w + 3.0])
	for c in creatures:
		if c is Creature and c.threat and not c.dead: _frights.append([c.global_position, 5.0 + float(c.model.len) * 0.25])
	_sense_t -= dt
	if _sense_t <= 0.0: _sense_t = 0.3; _listen(0.3)

var _bounds := {}                              ## uid -> local centre and radius of a structure
func _slow() -> void:
	_biome = WorldGen.biome(eye.x, eye.z); in_cave = caves != null and caves.inside(eye); var env := Game.env; sight = clampf(env.visibility(), 14.0, 70.0) if env and env.has_method("visibility") else 42.0
	for m in _haze_mats: m.set_shader_parameter(&"haze", 3.0 / sight)
	for s: Structure in Sim.structures.values():
		if s.cell_comp.is_empty(): continue
		var lo := Vector3.INF; var hi := -Vector3.INF
		for c: Vector3i in s.cell_comp: lo = lo.min(Vector3(c)); hi = hi.max(Vector3(c) + Vector3.ONE)
		var mid := (lo + hi) * 0.5 * Defs.CELL; _bounds[s.uid] = Vector4(mid.x, mid.y, mid.z, (hi - lo).length() * 0.5 * Defs.CELL)
		var loud := 0.0; var sum := Vector3.ZERO; var n := 0
		for d: Device in s.devices.values():
			if d.active: loud += 0.02 + minf(float(d.def.get("watts", 0.0)) * 0.00002, 0.06); sum += d.xform.origin; n += 1
		_machines[s.uid] = [minf(loud, 0.85), sum / n if n else mid]
	_first_sights(); _direct()

# ------------------------------------------------------------------------------------------------- sound and light, for the hunters
func noise_at(pos: Vector3, loudness: float, seconds := 6.0) -> void:
	if _events.size() < 12: _events.append([pos, loudness, seconds])
func _listen(dt: float) -> void:
	_sounds.clear()
	if _diver: _sounds.append([_diver.global_position + Vector3.UP * 0.8, float(_diver.get("noise") if _diver.get("noise") != null else 0.0) + (0.22 if _diver.get("lamp_on") else 0.0), "diver", null])
	for s: Structure in Sim.structures.values():
		var m: Array = _machines.get(s.uid, [0.0, Vector3.ZERO]); var loud: float = m[0]; var at: Vector3 = s.xform * (m[1] as Vector3)
		if s.kind == "sub":
			var was: Array = _sub_was.get(s.uid, [at, 0.0]); var v: float = lerpf(was[1], (at - was[0]).length() / dt, 0.4); _sub_was[s.uid] = [at, v]; loud = minf(1.0, loud + clampf(v / 7.0, 0.0, 0.75))
		if loud > 0.03: _sounds.append([at, loud, "hull", s])
	for i in range(_events.size() - 1, -1, -1):
		_events[i][2] -= dt
		if _events[i][2] <= 0.0: _events.remove_at(i)
		else: _sounds.append([_events[i][0], _events[i][1], "event", null])
## Loudest thing from here: [position, strength, kind, Structure]. A loudness of 1 carries 110 m times `ears`.
func heard(from: Vector3, ears := 1.0, with_base := true) -> Array:
	var best := [Vector3.ZERO, 0.0, "", null]
	for s: Array in _sounds:
		if not with_base and s[3] and (s[3] as Structure).kind == "base": continue
		var g: float = s[1] - from.distance_to(s[0]) / (110.0 * ears)
		if g > best[1]: best = [s[0], g, s[2], s[3]]
	return best
func flare_pos(p: Vector3, r: float) -> Vector3:
	for f in get_tree().get_nodes_in_group("flares"):
		if f is Node3D and not f.is_queued_for_deletion() and (f.get("left") == null or f.left > 0.0) and f.global_position.distance_squared_to(p) < r * r: return f.global_position
	return Vector3.ZERO
func flare_near(p: Vector3, r: float) -> bool: return flare_pos(p, r) != Vector3.ZERO

# ------------------------------------------------------------------------------------------------- services for the animals
func diver() -> Node3D: return _diver
## How hard bites are, by difficulty.
func harm() -> float: return {"relaxed": 0.6, "standard": 1.0, "hard": 1.3}.get(Game.difficulty, 1.0)
## Position of the nearest frightening thing within reach, or ZERO.
func fright(p: Vector3, shy: float, extra := 0.0) -> Vector3:
	for f: Array in _frights:
		var r: float = f[1] * shy + extra
		if p.distance_squared_to(f[0]) < r * r and p != f[0]: return f[0]
	return Vector3.ZERO
func hunter_near(p: Vector3, r: float) -> bool:
	for c in creatures:
		if c is Creature and c.threat and not c.dead and c.global_position.distance_squared_to(p) < r * r: return true
	return false
## Push away from sealed rooms closer than r, ZERO when clear.
func away_from_hulls(p: Vector3, r: float) -> Vector3:
	for h: Array in _hulls:
		var to: Vector3 = p - h[2]; var far: float = h[3] + r
		if to.length_squared() > far * far: continue
		var l: Vector3 = h[1] * p; var rooms: Dictionary = (h[0] as Structure).cell_comp; var c := Structure.cell_of(l)
		for o: Vector3i in [Vector3i.ZERO, Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			if not rooms.has(c + o): continue
			var q := (Vector3(c + o) + Vector3.ONE * 0.5) * Defs.CELL; var near := l.clamp(q - Vector3.ONE * 1.25, q + Vector3.ONE * 1.25); var gap := l.distance_to(near)
			if gap < r: return ((h[0] as Structure).xform.basis * (l - q)).normalized() * (1.6 - gap / r)
	return Vector3.ZERO
## Is this point inside a room of a base or a boat?
func in_room(p: Vector3) -> bool:
	for h: Array in _hulls:
		if p.distance_squared_to(h[2]) < float(h[3]) * float(h[3]) and (h[0] as Structure).cell_comp.has(Structure.cell_of((h[1] as Transform3D) * p)): return true
	return false
## World centre and radius of a structure's rooms, as of the last slow look round.
func hull_ball(s: Structure) -> Vector4:
	var b: Vector4 = _bounds.get(s.uid, Vector4(0, 0, 0, 4)); var at := s.xform * Vector3(b.x, b.y, b.z); return Vector4(at.x, at.y, at.z, b.w)
func hull_point(s: Structure, from: Vector3) -> Vector3:
	var k := _outer(s, from, 1); return s.to_world(Structure.face_center(k[0])) if not k.is_empty() else s.xform.origin
func _outer(s: Structure, from: Vector3, n: int) -> Array:
	var l := s.to_local(from); var list := []
	for k: Vector4i in s.panels:
		var c := Structure.face_cells(k)
		if s.cell_comp.has(c[0]) != s.cell_comp.has(c[1]) and not s.panels[k].ruptured: list.append([l.distance_squared_to(Structure.face_center(k)), k])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return list.slice(0, n).map(func(e: Array) -> Vector4i: return e[1])
## A hunter rams a hull: damages the nearest outer panels, one amount each, and gives a submarine `shove` (N s): a few tonnes at speed.
func strike_hull(s: Structure, from: Vector3, amounts: Array, shove := Vector3.ZERO) -> void:
	var keys := _outer(s, from, amounts.size()); var at := hull_point(s, from)
	if not Game.creative:
		for i in keys.size(): s.damage_panel(keys[i], float(amounts[i]) * harm())
	Sfx.play("far_boom", at, 4.0); Sfx.play("creak_big", at); var p := Game.player
	if p and is_instance_valid(p) and p.has_method("shake") and p.global_position.distance_to(at) < 25.0: p.shake(0.7)
	var boat := _boat(s) if s.kind == "sub" and shove != Vector3.ZERO else null
	if boat and boat.has_method("knock"): boat.knock(shove)
	Events.toast.emit("Something struck the hull.", "warn")
## The moving body of a submarine (vehicles/sub_body.gd), or null.
func _boat(s: Structure) -> Node:
	var subs := Game.sys("subs")
	if subs and subs.has_method("body_of"): return subs.body_of(s)
	if subs == null or not subs.has_method("list"): return null
	for b in subs.list():
		if is_instance_valid(b) and b.get("structure") == s: return b
	return null
func call_far(id: String, from: Vector3, reach: float, pitch := 1.0) -> void:        ## far voices: right direction, nearer source, honest loudness
	var to := from - eye; var d := to.length()
	if d < reach: Sfx.play(id, eye + to.limit_length(24.0), lerpf(2.0, -20.0, clampf((d - 20.0) / reach, 0.0, 1.0)), pitch)
func bleed(p: Vector3) -> void:
	var fx := Game.sys("fx")
	if fx and fx.has_method("burst"): fx.burst("blood", p, Vector3.UP, 1.0)
func drop_fish(p: Vector3, n: int) -> void:
	if ClassDB.class_exists("ItemDrop") or ResourceLoader.exists("res://world/item_drop.gd"): load("res://world/item_drop.gd").spawn("raw_fish", n, p)
func on_death(c: Node) -> void:
	if c.threat: rest_threat(c.creature_id, 2.5)
## True once per game for each hint.
func may_say(id: String) -> bool:
	if _said.has(id): return false
	_said[id] = true; return true
func make_halo(color: Color, size: float) -> MeshInstance3D:
	if not _halos.has(color): var m := ShaderMaterial.new(); m.shader = Models.shader("glow"); m.set_shader_parameter("glow_color", color); _halos[color] = m; _haze_mats.append(m)
	var h := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE; h.mesh = q; h.material_override = _halos[color]; h.scale = Vector3.ONE * size; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return h

# ------------------------------------------------------------------------------------------------- who is about
func nearby(pos: Vector3, radius: float) -> Array:
	return creatures.filter(func(c) -> bool: return c is Creature and not c.dead and c.global_position.distance_squared_to(pos) < radius * radius)
func threats() -> Array: return creatures.filter(func(c) -> bool: return c is Creature and c.threat and not c.dead)
func count_of(id: String) -> int:
	var n := 0
	for c in creatures:
		if c.creature_id == id and not c.leaving: n += 1
	return n
func spawn(id: String, pos: Vector3) -> Node:
	if creatures.size() >= MAX_CREATURES + 4: return null
	var c: Node3D
	if INFO[id].kind == "school": c = School.new(); c.setup(self, id, pos, SCHOOL_SIZE[id])
	elif INFO[id].kind == "swarm": c = Swarm.new(); c.setup(self, id, pos, SWARM_SIZE[id])
	else: c = SCRIPTS[INFO[id].kind].new(); c.setup(self, id, pos)
	c.dist = pos.distance_to(eye); creatures.append(c); return c

## Adds an ambient animal or two per call, where the diver is not looking or out where the haze hides its arrival; removes those
## left behind. Far below the usual number (after a fast trip or a load) it tries harder.
func _populate(first: bool) -> void:
	var want := 0
	for c in creatures:
		if not c.leaving and not (c is Creature and (c.threat or c.creature_id == "drover")) and c.dist > sight * 1.5 + 14.0: c.leaving = true
	if creatures.size() >= MAX_CREATURES or eye.y > 3.0 or in_cave: return
	for n: int in (AMBIENT[_biome] as Dictionary).values(): want += n
	for i in (1 if first or creatures.size() * 2 > mini(want, MAX_CREATURES) else 3): _add_one(first)
func _add_one(first: bool) -> void:
	var list: Dictionary = AMBIENT[_biome]; var ids := list.keys(); var id: String = ids[(_scan + (randi() if not first else 0)) % ids.size()]; _scan += 1
	if count_of(id) >= int(list[id]): return
	var a := randf() * TAU; var r := randf_range(9.0, sight * 0.85) if first else sight * randf_range(0.95, 1.25)
	if not first and light and light.dark > 0.6 and randf() < 0.6:                 # in the dark nothing is seen arriving behind the diver
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		var back := cam.global_basis.z if cam else Vector3.BACK; a = atan2(back.z, back.x) + randf_range(-1.6, 1.6); r = randf_range(12.0, sight * 0.9)
	var x := eye.x + cos(a) * r; var z := eye.z + sin(a) * r; var g := WorldGen.height(x, z)
	if not (AMBIENT[WorldGen.biome(x, z)] as Dictionary).has(id): return
	var kind: String = INFO[id].kind; var y := g
	match kind:
		"crab", "sitter": if WorldGen.normal(x, z).y < 0.62: return
		"isopod": if WorldGen.normal(x, z).y < 0.7: return
		"chain":
			y = minf(g + randf_range(7.0, 30.0), -300.0)
			if y < g + 6.0: return
		"jelly": y = maxf(g + 3.0, clampf(eye.y + randf_range(-6.0, 9.0), g + 3.0, -4.0)) if g < -8.0 else g + 3.0
		"school": y = minf(g + randf_range(3.0, 7.0), -4.0)
		_: y = minf(g + randf_range(INFO[id].low, INFO[id].high), -2.0)
	var p := Vector3(x, y, z)
	if y < g or away_from_hulls(p, 3.0) != Vector3.ZERO: return
	var c := spawn(id, p)
	if first and c: c.fade = 1.0

## Metres to the nearest base hull. Before anything is built, the building site counts.
func _base_gap(p: Vector3) -> float:
	var best := INF if Sim.base == null or _bounds.has(Sim.base.uid) else p.distance_to(Sim.base.xform.origin) - 10.0
	for uid: int in _bounds:
		var s: Structure = Sim.structures.get(uid)
		if s and s.kind == "base": var b: Vector4 = _bounds[uid]; best = minf(best, p.distance_to(s.xform * Vector3(b.x, b.y, b.z)) - b.w)
	return best
func rest_threat(id: String, times: float) -> void: _next[id] = maxf(_next[id], Sim.time + _pause(id) * times)
func _pause(id: String) -> float:
	var t: float = {"courser": randf_range(210.0, 380.0), "harker": randf_range(200.0, 360.0), "tenant": randf_range(480.0, 800.0), "drover": randf_range(700.0, 1100.0)}[id]
	return t * float({"relaxed": 1.7, "standard": 1.0, "hard": 0.7}.get(Game.difficulty, 1.0))
## True where and when hunters are allowed at all.
func hunters_allowed(at: Vector3) -> bool:
	if Game.creative or not Game.player: return false
	return Game.day() > 1 or _base_gap(at) > DAY_ONE_KEEP

func _direct() -> void:
	if in_cave: return                                                               # nothing big comes into a cave
	var now := Sim.time; var depth := -eye.y; var body := Game.player
	if now > float(_next.drover) and count_of("drover") == 0 and (_biome in [&"slope", &"plain", &"wall"]) and -WorldGen.height(eye.x, eye.z) > 48.0: _send_drover()
	elif now > float(_next.drover) + 60.0 and _biome == &"shelf": _next.drover = now + randf_range(150.0, 260.0); call_far("whale", eye + Vector3(randf_range(-90, 90), -20, 240), 420.0)       # far off, down the slope
	if body == null or not is_instance_valid(body) or not hunters_allowed(eye): return
	var out: bool = _diver != null; var riding: bool = body.get("aboard") != null
	if out and now > float(_next.courser) and (_biome == &"shelf" or _biome == &"slope") and count_of("courser") < (2 if Game.day() > 4 and Game.sun() < 0.2 else 1):
		if randf() < (0.030 if Game.sun() < 0.25 else 0.014): _send("courser")
	if (out or riding or _base_gap(eye) < 60.0) and now > float(_next.harker) and depth > 175.0 and _biome != &"slope" and count_of("harker") < (2 if depth > 520.0 else 1):
		var loud := 0.0
		for s: Array in _sounds: loud += float(s[1]) * clampf(1.2 - eye.distance_to(s[0]) / 90.0, 0.0, 1.0)
		if randf() < 0.008 + 0.045 * minf(loud, 1.5): _send("harker")
	if (out or riding) and count_of("tenant") == 0:
		if _kestrel == Vector3.INF: _find_kestrel()
		if eye.distance_to(_kestrel) < 340.0 and depth > 640.0:
			_near_station += 0.8
			if _near_station > 75.0 and now > float(_next.tenant): _send("tenant")
func _send(id: String) -> void:
	var far := sight * 1.15 + (10.0 if id != "tenant" else 55.0)
	for i in 14:
		var a := randf() * TAU; var p := eye + Vector3(cos(a), 0, sin(a)) * far; var g := WorldGen.height(p.x, p.z); p.y = maxf(eye.y + randf_range(-3.0, 6.0), g + (3.0 if id != "tenant" else 16.0))
		if p.y > -4.0 or _base_gap(p) < HULL_KEEP or away_from_hulls(p, 6.0) != Vector3.ZERO or not hunters_allowed(p): continue
		var c := spawn(id, p)
		if c == null: return
		var dir := (eye - p).normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)); dir.y = 0.0; dir = dir.normalized()
		if c.has_method("lay"): c.lay(p, dir)
		else: c.fwd = dir; c.want_dir = dir
		_next[id] = Sim.time + _pause(id); return
func _send_drover() -> void:
	var a := randf() * TAU; var best := Vector3.INF; var deep := -40.0
	for i in 10:                                                                     # comes from wherever the water is deep enough
		var p := eye + Vector3(cos(a + i * 0.63), 0, sin(a + i * 0.63)) * 210.0; var g := WorldGen.height(p.x, p.z)
		if g < deep and absf(g - WorldGen.height(eye.x, eye.z)) < 130.0: deep = g; best = p; best.y = minf(g + 12.0, -10.0); if randf() < 0.3: break
	_next.drover = Sim.time + 60.0
	if best == Vector3.INF: return
	var c := spawn("drover", best); if c == null: return
	c.aim(eye, randf_range(15.0, 24.0)); _next.drover = Sim.time + _pause("drover")
	var s := spawn("shiner" if _biome == &"slope" else "lampfish", best + Vector3(4, 5, 0)); if s: s.escort = c; s._off = Vector3(3.5, 3.2, 2.0)
func _find_kestrel() -> void:
	var sites := Game.sys("sites")
	if sites and sites.has_method("list"):
		for s in sites.list():
			if s is Dictionary and "kestrel" in str(s.get("id", "")).to_lower() + str(s.get("name", "")).to_lower() and s.get("pos") is Vector3: _kestrel = s.pos; return
	var c := WorldGen.canyon(1400.0); _kestrel = Vector3(c.x, WorldGen.height(c.x, 1450.0), 1450.0)

## Notes the first good look at every species.
func _first_sights() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for c in creatures:
		if seen.has(c.creature_id) or c.fade < 0.8: continue
		var to: Vector3 = c.global_position - eye; var d := to.length(); var size: float = 1.5 if not c is Creature else float(c.model.len)
		if d < minf(sight * 0.62, 7.0 + size * 5.0) and to.normalized().dot(-cam.global_basis.z) > 0.72: seen[c.creature_id] = Game.day(); Events.discovered.emit(c.creature_id)

func _save(data: Dictionary) -> void:
	var about := []
	for c in creatures:
		if c is Creature and (c.threat or c.creature_id == "drover") and not c.dead and not c.leaving:
			about.append({"id": c.creature_id, "pos": c.global_position, "fwd": c.fwd, "hp": c.hp, "keep": c.keep()})
	about.append_array(_about.duplicate(true))                                       # loaded but not back yet: saved straight after a load
	data["fauna"] = {"next": _next.duplicate(), "seen": seen.duplicate(), "said": _said.duplicate(), "station": _near_station, "about": about, "scanned": scanned.duplicate()}
func _load(data: Dictionary) -> void:
	var d: Dictionary = data.get("fauna", {})
	if d.is_empty(): return
	_next.merge(d.next, true); seen = d.seen.duplicate(); _said = d.said.duplicate(); _near_station = d.get("station", 0.0); scanned = (d.get("scanned", {}) as Dictionary).duplicate()
	for c in creatures.duplicate():                                                  # whatever hunted before the load belongs to another sea
		if c is Creature and (c.threat or c.creature_id == "drover"): creatures.erase(c); c.queue_free()
	_about = (d.get("about", []) as Array).duplicate(true)
	_after_load.call_deferred()                                                      # once the player has been put back
## The sea was filled round the spawn point before the save was read: fill it round the diver instead, and bring the hunters back.
func _after_load() -> void:
	var was := eye; eye = _viewpoint(); _slow(); _read_world(0.0)
	if was.distance_to(eye) > sight:
		for c in creatures.duplicate():
			if not (c is Creature and (c.threat or c.creature_id == "drover")): creatures.erase(c); c.queue_free()
		for i in 26: _populate(true)
	bring_back()

var _about: Array = []                         ## hunters saved with the game, waiting for the world to be loaded
## Hunters that were about when the game was saved come back, calm, and no nearer than they could be seen coming.
func bring_back() -> void:
	var list := _about; _about = []
	if Game.creative or list.is_empty(): return
	eye = _viewpoint(); _slow(); _read_world(0.0)
	var who: Vector3 = Game.player.global_position if Game.player and is_instance_valid(Game.player) else eye
	for e: Dictionary in list:
		var id: String = e.get("id", "")
		if not INFO.has(id) or count_of(id) >= (2 if id == "harker" else 1): continue
		var p := _clear_spot(e.get("pos", who) as Vector3, who, {"tenant": 60.0, "drover": 0.0}.get(id, 22.0), id)
		if p == Vector3.INF: continue
		var c := spawn(id, p)
		if c == null: return
		var dir: Vector3 = e.get("fwd", Vector3.FORWARD); dir.y = 0.0; dir = dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD
		if c.has_method("lay"): c.lay(p, dir)
		else: c.fwd = dir; c.want_dir = dir
		c.hp = minf(float(e.get("hp", c.hp)), c.hp); c.fade = 1.0; c.restore(e.get("keep", {}))
## A place round the diver at the bearing of `at`, at least `keep` metres out, in open water; INF when there is none.
func _clear_spot(at: Vector3, who: Vector3, keep: float, id: String) -> Vector3:
	var flat := Vector2(at.x - who.x, at.z - who.z); var r := maxf(flat.length(), keep); var lift := 16.0 if id == "tenant" else (6.0 if id == "drover" else 2.5)
	var out := Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.5 else Vector3.RIGHT
	for i in 9:
		var p := who + out.rotated(Vector3.UP, 0.55 * ceili(i / 2.0) * (1.0 if i % 2 else -1.0)) * r
		p.y = clampf(at.y, WorldGen.height(p.x, p.z) + lift, -4.0)
		if away_from_hulls(p, 6.0) == Vector3.ZERO: return p
	return Vector3.INF

# ------------------------------------------------------------------------------------------------- the journal
func _on_scanned(id: String) -> void:
	if INFO.has(id) or Plants.INFO.has(id): scanned[id] = true

## Every animal, then every plant, with where it lives and whether the scanner has named it.
func life_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []; var flagged: Dictionary = Game.flags.get("scanned", {}) if Game.flags.get("scanned") is Dictionary else {}
	for id: String in INFO: out.append({"id": id, "name": INFO[id].name, "where": WHERE.get(id, ""), "scanned": scanned.has(id) or flagged.has(id), "kind": "animal"})
	for id: String in Plants.INFO: out.append({"id": id, "name": Plants.INFO[id].name, "where": WHERE.get(id, ""), "scanned": scanned.has(id) or flagged.has(id), "kind": "plant"})
	return out
