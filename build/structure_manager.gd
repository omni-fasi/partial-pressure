extends Node3D
## Keeps one StructureView per Structure of the simulation.
var views := {}                                 ## uid -> StructureView
var _warm := PackedStringArray()                ## plate models still to make before anyone asks for them
const Art := preload("res://build/panel_art.gd")

func _ready() -> void:
	Events.structure_added.connect(_add); Events.structure_removed.connect(_remove)
	for s: Structure in Sim.structures.values(): _add(s)

func start(_is_new: bool) -> void:
	for uid: int in views.keys():                 # a loaded game replaced the structures without announcing the old ones
		if Sim.structures.get(uid) != views[uid].structure: _drop(uid)
	for s: Structure in Sim.structures.values():
		if not views.has(s.uid): _add(s)
		views[s.uid].flush()
	_warm = Art.usual()

func _process(_dt: float) -> void:                  # one model per frame, so building a new kind of plate never stalls
	while not _warm.is_empty():
		var id := _warm[_warm.size() - 1]; _warm.resize(_warm.size() - 1)
		if not Art.has(id): Art.mesh(id); return

func _add(s: Structure) -> void:
	if views.has(s.uid):
		if views[s.uid].structure == s: return
		_drop(s.uid)
	var v := StructureView.new(); v.setup(s); add_child(v); views[s.uid] = v; s.body = v
	if not s.panels.is_empty(): v.flush()

func _remove(s: Structure) -> void:
	if views.has(s.uid) and views[s.uid].structure == s: _drop(s.uid)

func _drop(uid: int) -> void:
	var v: StructureView = views[uid]; views.erase(uid)
	v.detach(); v.queue_free()
