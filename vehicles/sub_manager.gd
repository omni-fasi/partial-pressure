extends Node3D
## One SubBody per submarine: creates them, runs them before anything looks at the hull this frame, keeps them in the save.
const Start := preload("res://vehicles/boat_start.gd")
const Hud := preload("res://vehicles/helm_hud.gd")
var bodies := {}                              ## structure uid -> SubBody
var hud: CanvasLayer

func _init() -> void: process_physics_priority = -10

func _ready() -> void:
	Events.structure_added.connect(_add); Events.structure_removed.connect(_remove)
	Events.game_saving.connect(_save); Events.game_loading.connect(_load)
	Sim.stepped.connect(_on_step); Events.assembly_finished.connect(_on_finished)
	for s: Structure in Sim.structures.values(): _add(s)
	if DisplayServer.get_name() != "headless": hud = Hud.new(); add_child(hud)

func start(_is_new: bool) -> void:
	for uid: int in bodies.keys(): if Sim.structures.get(uid) != bodies[uid].structure: _drop(uid)
	for s: Structure in Sim.structures.values(): _add(s)

func list() -> Array: return bodies.values()
func body_of(s: Structure) -> SubBody: return SubBody.of(s)
## Nearest submarine to a point, or null.
func nearest(pos: Vector3, radius := INF) -> SubBody:
	var best: SubBody = null; var bd := radius
	for b: SubBody in bodies.values():
		var d := pos.distance_to(b.structure.xform * b._cob)
		if d < bd: bd = d; best = b
	return best

func _add(s: Structure) -> void:
	if s.kind != "sub": return
	if bodies.has(s.uid):
		if bodies[s.uid].structure == s: return
		_drop(s.uid)
	var b := SubBody.new(); b.setup(s); add_child(b); bodies[s.uid] = b
func _remove(s: Structure) -> void: if bodies.has(s.uid) and bodies[s.uid].structure == s: _drop(s.uid)
func _drop(uid: int) -> void:
	var b: SubBody = bodies[uid]; bodies.erase(uid); b.detach(); b.queue_free()

## A helm built into a boat that is already loose waits for its first start, like one that comes out of the yard.
func _on_finished(d: Device) -> void:
	var b := SubBody.of(d.structure) if d.def_id == "helm" else null
	if b and not b.clamped: b.survey(); b.helm = d; Start.put_to_sleep(b)

func _physics_process(dt: float) -> void: advance(dt)

## Boats first, then the boats that ride on them.
func advance(dt: float) -> void:
	for b: SubBody in bodies.values(): if not b.is_docked(): b.tick(dt)
	for b: SubBody in bodies.values(): if b.is_docked(): b.tick(dt)
func _on_step(dt: float) -> void: for b: SubBody in bodies.values(): b.sim_step(dt)

func _save(data: Dictionary) -> void:
	var d := {}
	for uid: int in bodies: d[uid] = bodies[uid].to_data()
	data["subs"] = d
func _load(data: Dictionary) -> void:
	start(false)
	var d: Dictionary = data.get("subs", {})
	for uid: int in bodies: bodies[uid].from_data(d.get(uid, {}))
